package settlement

import (
	"bytes"
	"context"
	"crypto/hmac"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"io"
	"net"
	"net/http"
	"net/url"
	"strconv"
	"strings"
	"time"
)

const bodyLimit = 1 << 20

func ValidEndpoint(raw string) bool {
	u, err := url.Parse(raw)
	if err != nil || u.Hostname() == "" || u.User != nil || u.RawQuery != "" || u.Fragment != "" || u.Path != "" {
		return false
	}
	return u.Scheme == "https" || (u.Scheme == "http" && net.ParseIP(u.Hostname()).IsLoopback())
}

func signature(req *http.Request, key string, body []byte) []byte {
	mac := hmac.New(sha256.New, []byte(key))
	_, _ = io.WriteString(mac, req.Method+"\n"+req.URL.RequestURI()+"\n"+req.Header.Get("X-Hub-Time")+"\n")
	_, _ = mac.Write(body)
	return mac.Sum(nil)
}

func sign(req *http.Request, key string, body []byte, at time.Time) {
	req.Header.Set("X-Hub-Time", strconv.FormatInt(at.Unix(), 10))
	req.Header.Set("X-Hub-Signature", hex.EncodeToString(signature(req, key, body)))
	req.Header.Set("Content-Type", "application/json")
}

// Each mutation carries its own durable idempotency key. A valid retry within
// the transport window can only replay the same operation.
func Handler[I, O any](service, key string, run func(context.Context, I) (O, error)) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Cache-Control", "no-store")
		if r.Method != http.MethodPost || r.URL.RequestURI() != "/internal/v1/"+service {
			w.WriteHeader(http.StatusNotFound)
			return
		}
		msg, err := io.ReadAll(http.MaxBytesReader(w, r.Body, bodyLimit))
		sig, decodeErr := hex.DecodeString(r.Header.Get("X-Hub-Signature"))
		sec, timeErr := strconv.ParseInt(r.Header.Get("X-Hub-Time"), 10, 64)
		age := time.Since(time.Unix(sec, 0))
		if len(key) < 32 || err != nil || decodeErr != nil || timeErr != nil || age > time.Minute || age < -time.Minute || !hmac.Equal(sig, signature(r, key, msg)) {
			w.WriteHeader(http.StatusUnauthorized)
			return
		}
		var req I
		d := json.NewDecoder(bytes.NewReader(msg))
		d.DisallowUnknownFields()
		if d.Decode(&req) != nil || d.Decode(&struct{}{}) != io.EOF {
			w.WriteHeader(http.StatusBadRequest)
			return
		}
		result, err := run(r.Context(), req)
		switch {
		case errors.Is(err, ErrInvalid):
			w.WriteHeader(http.StatusBadRequest)
		case errors.Is(err, ErrConflict):
			w.WriteHeader(http.StatusConflict)
		case err != nil:
			w.WriteHeader(http.StatusServiceUnavailable)
		default:
			encoded, err := json.Marshal(result)
			if err != nil || len(encoded) > bodyLimit {
				w.WriteHeader(http.StatusInternalServerError)
				return
			}
			w.Header().Set("Content-Type", "application/json")
			_, _ = w.Write(encoded)
		}
	})
}

func Client[I, O any](origin, service, key string) func(context.Context, I) (O, error) {
	client := http.Client{Timeout: 8 * time.Second, CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }}
	return func(ctx context.Context, input I) (result O, err error) {
		if len(strings.TrimSpace(key)) < 32 || !ValidEndpoint(origin) {
			return result, ErrUnavailable
		}
		msg, err := json.Marshal(input)
		if err != nil {
			return result, ErrInvalid
		}
		req, err := http.NewRequestWithContext(ctx, http.MethodPost, origin+"/internal/v1/"+service, bytes.NewReader(msg))
		if err != nil {
			return result, ErrUnavailable
		}
		sign(req, key, msg, time.Now())
		resp, err := client.Do(req)
		if err != nil {
			return result, ErrUnavailable
		}
		defer func() { _ = resp.Body.Close() }()
		switch resp.StatusCode {
		case http.StatusBadRequest:
			return result, ErrInvalid
		case http.StatusConflict:
			return result, ErrConflict
		case http.StatusOK:
			b, err := io.ReadAll(io.LimitReader(resp.Body, bodyLimit+1))
			if err != nil || len(b) > bodyLimit || json.Unmarshal(b, &result) != nil {
				return result, ErrUnavailable
			}
			return result, nil
		default:
			return result, ErrUnavailable
		}
	}
}
