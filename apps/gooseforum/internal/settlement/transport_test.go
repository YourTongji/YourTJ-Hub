package settlement

import (
	"context"
	"errors"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"
)

func TestPrivateServiceBoundary(t *testing.T) {
	key := strings.Repeat("k", 32)
	calls := 0
	handler := Handler("credit", key, func(_ context.Context, r CreditRequest) (CreditResult, error) {
		calls++
		if r.UserID == 7 {
			return CreditResult{Balance: 120}, nil
		}
		return CreditResult{}, ErrConflict
	})
	server := httptest.NewServer(handler)
	defer server.Close()
	call := Client[CreditRequest, CreditResult](server.URL, "credit", key)
	result, err := call(context.Background(), CreditRequest{UserID: 7})
	if err != nil || result.Balance != 120 {
		t.Fatal(result, err)
	}
	if _, err := call(context.Background(), CreditRequest{UserID: 9}); !errors.Is(err, ErrConflict) {
		t.Fatal(err)
	}
	for _, wrong := range []struct{ service, key string }{{"mall", key}, {"credit", ""}, {"credit", strings.Repeat("b", 32)}} {
		if _, err := Client[CreditRequest, CreditResult](server.URL, wrong.service, wrong.key)(context.Background(), CreditRequest{UserID: 7}); err == nil {
			t.Fatal("accepted wrong service or key")
		}
	}
	for _, delta := range []time.Duration{-10 * time.Minute, 12 * time.Minute, 0} {
		req := httptest.NewRequest(http.MethodPost, "/internal/v1/credit", strings.NewReader(`{"userId":7}`))
		body := []byte(`{"userId":7}`)
		if delta == 0 {
			body = []byte(`{"userId":8}`)
		}
		sign(req, key, body, time.Now().Add(delta))
		recorder := httptest.NewRecorder()
		handler.ServeHTTP(recorder, req)
		if recorder.Code != 401 {
			t.Fatal(recorder.Code)
		}
	}
	if calls != 2 {
		t.Fatalf("unexpected calls %d", calls)
	}
	if ValidEndpoint("http://example.test") || ValidEndpoint("https://user:pw@example.test") || !ValidEndpoint("https://credit.example.test") {
		t.Fatal("private endpoint transport")
	}
}
