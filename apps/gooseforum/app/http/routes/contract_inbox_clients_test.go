package routes

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"sync"
	"sync/atomic"
	"testing"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/middleware"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/badges"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userBadges"
	"gorm.io/gorm"
)

type devicePair struct {
	Web       string `json:"web"`
	App       string `json:"app"`
	ID        uint64 `json:"id"`
	Direction string `json:"direction"`
	Action    string `json:"action"`
}

type inboxScenario struct {
	URL      string       `json:"url"`
	Pairs    []devicePair `json:"pairs"`
	db       *gorm.DB
	campaign uint64
	arrived  atomic.Int32
}

func newInboxScenario(t *testing.T) *inboxScenario {
	t.Helper()
	db, router := setupInboxMailContract(t)
	registerInboxMailRoutes(router.Group("/api", middleware.CSRFProtection, middleware.JWTAuthCheck))
	if err := ensureContractTables(db, append(inboxmail.AllModels(), &badges.Entity{}, &userBadges.Entity{})...); err != nil {
		t.Fatal(err)
	}
	suffix := fmt.Sprint(contractTestID())
	msg, err := inboxmail.CreateMessageTx(db, "cross-"+suffix, "Guide", 1)
	if err != nil {
		t.Fatal(err)
	}
	version, err := inboxmail.CreateDraftVersionTx(db, msg.Id, inboxmail.VersionContent{
		Title: "Campus guide", BodyMarkdown: "**Welcome**", SchemaVersion: 1,
		Blocks: []inboxmail.Block{{Type: "future", Payload: json.RawMessage(`{"secret":"inert-payload"}`)}},
	}, 1)
	if err != nil {
		t.Fatal(err)
	}
	if _, err := inboxmail.PublishVersionTx(db, version.Id, 1, version.CreatedAt); err != nil {
		t.Fatal(err)
	}
	campaign := inboxmail.CampaignEntity{MessageId: msg.Id, MessageVersionId: version.Id, CreatedBy: 1, Status: "completed", Presentation: inboxmail.PresentationSpec{PopupEnabled: true}}
	if err := db.Create(&campaign).Error; err != nil {
		t.Fatal(err)
	}
	code := "test" + suffix
	if err := db.Create(&badges.Entity{Code: code, Name: "Campus", Type: badges.TypeCustom, GrantMode: badges.GrantModeManual, IsEnabled: true}).Error; err != nil {
		t.Fatal(err)
	}
	payload, err := json.Marshal(map[string]string{"badgeCode": code})
	if err != nil {
		t.Fatal(err)
	}
	expired := time.Now().UTC().Add(-time.Hour)
	for i, key := range []string{"gift", "old"} {
		a := inboxmail.CampaignAttachmentEntity{CampaignId: campaign.Id, SortOrder: i, AttachmentKey: key, Name: key, Handler: "badge", Payload: payload}
		if i == 1 {
			a.ExpiresAt = &expired
		}
		if err := db.Create(&a).Error; err != nil {
			t.Fatal(err)
		}
	}
	s := &inboxScenario{db: db, campaign: campaign.Id}
	for _, direction := range []string{"web", "app"} {
		for _, action := range []string{"snooze_1d", "never_show"} {
			user := createHTTPContractUser(t, db, contractTestID())
			d := inboxmail.DeliveryEntity{Id: 1_000_000_000 + contractTestID()%1_000_000_000_000, UserId: user.Id, CampaignId: campaign.Id, MessageVersionId: version.Id, DedupeKey: fmt.Sprintf("e2e-%d", user.Id), ClaimState: "unclaimed"}
			if err := db.Create(&d).Error; err != nil {
				t.Fatal(err)
			}
			s.Pairs = append(s.Pairs, devicePair{Web: contractSessionToken(t, user), App: contractSessionToken(t, user), ID: d.Id, Direction: direction, Action: action})
		}
	}
	// Exercise all ownership checks with a different registered account, not
	// just an unauthenticated request or an invalid resource.
	body := fmt.Sprintf(`{"deliveryId":%d}`, s.Pairs[0].ID)
	other := s.Pairs[1].Web
	for path, want := range map[string]int{"detail": 404, "read": 404, "archive": 404, "claim-all": 403} {
		got := serveJSON(router, "/api/inbox-mail/"+path, body, other)
		if got.Code != want {
			t.Fatalf("foreign %s returned %d", path, got.Code)
		}
	}
	for _, path := range []string{"campaigns/list", "campaigns/report", "campaigns/recipient", "campaigns/publish"} {
		if got := serveJSON(router, "/api/admin/inbox-mail/"+path, "{}", other); got.Code != 403 {
			t.Fatalf("unauthorized %s: %d", path, got.Code)
		}
	}
	// Hold the first HTTP claim at the handler boundary until both sessions
	// have arrived, regardless of Dart VM or browser startup time.
	gate := make(chan struct{})
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == "/api/inbox-mail/claim-all" {
			if s.arrived.Add(1) == 2 {
				close(gate)
			}
			select {
			case <-gate:
			case <-r.Context().Done():
				return
			case <-time.After(15 * time.Second):
				w.WriteHeader(http.StatusGatewayTimeout)
				return
			}
		}
		router.ServeHTTP(w, r)
	}))
	t.Cleanup(server.Close)
	s.URL = server.URL
	return s
}

func (s *inboxScenario) verify(t *testing.T) {
	t.Helper()
	if s.arrived.Load() != 2 {
		t.Fatal("expected two claim requests at the HTTP barrier")
	}
	for i, p := range s.Pairs {
		var d inboxmail.DeliveryEntity
		if err := s.db.First(&d, p.ID).Error; err != nil {
			t.Fatal(err)
		}
		want := "muted"
		if p.Action == "snooze_1d" {
			want = "snoozed"
		}
		if !d.IsRead || d.IsArchived || d.PopupCount != 1 || d.PopupState != want || (d.PopupSnoozeUntil != nil) != (want == "snoozed") {
			t.Fatalf("cross-session flags pair %d: %s", i, d.PopupState)
		}
		var n, wantBadges int64
		if i == 0 {
			wantBadges = 1
		}
		if err := s.db.Model(&userBadges.Entity{}).Where("user_id=?", d.UserId).Count(&n).Error; err != nil || n != wantBadges {
			t.Fatalf("pair %d badges %d err %v", i, n, err)
		}
	}
	var claims []inboxmail.ClaimEntity
	if err := s.db.Where("campaign_id=?", s.campaign).Order("attachment_id").Find(&claims).Error; err != nil || len(claims) != 2 || claims[0].Status != "granted" || claims[1].Status != "expired" {
		t.Fatalf("unexpected grant/expired outcomes: %d %v", len(claims), err)
	}
}

func TestInboxCrossSession(t *testing.T) {
	s := newInboxScenario(t)
	client := &http.Client{Timeout: 20 * time.Second}
	call := func(token, op, body string) map[string]any {
		t.Helper()
		req, err := http.NewRequestWithContext(t.Context(), http.MethodPost, s.URL+"/api/inbox-mail/"+op, strings.NewReader(body))
		if err != nil {
			t.Error(err)
			return nil
		}
		req.Header.Set("Content-Type", "application/json")
		req.Header.Set("Authorization", "Bearer "+token)
		response, err := client.Do(req)
		if err != nil {
			t.Error(err)
			return nil
		}
		b, err := io.ReadAll(response.Body)
		if closeErr := response.Body.Close(); closeErr != nil {
			t.Error(closeErr)
		}
		var out struct {
			Result map[string]any `json:"result"`
		}
		if err != nil || response.StatusCode != http.StatusOK || bytes.Contains(b, []byte("inert-payload")) || json.Unmarshal(b, &out) != nil || out.Result == nil {
			t.Errorf("%s returned %d or invalid content", op, response.StatusCode)
			return nil
		}
		return out.Result
	}
	for _, p := range s.Pairs {
		first, other := p.Web, p.App
		if p.Direction == "app" {
			first, other = other, first
		}
		query := `{"session":"source_session_1234"}`
		if got := call(first, "popup-candidate", query); got["deliveryId"] != float64(p.ID) {
			t.Fatal("missing initial popup")
		}
		for _, op := range []string{"impression", p.Action} {
			got := call(first, "popup-action", fmt.Sprintf(`{"session":"source_session_1234","action":"%s","deliveryId":%d}`, op, p.ID))
			if got["changed"] != true {
				t.Fatalf("failed %s", op)
			}
		}
		if call(other, "popup-candidate", `{"session":"second_session_5678"}`)["available"] != false {
			t.Fatal("suppression not shared")
		}
		delivery := fmt.Sprintf(`{"deliveryId":%d}`, p.ID)
		if call(first, "read", delivery)["changed"] != float64(1) {
			t.Fatal("read not independent")
		}
		detail := call(other, "detail", delivery)
		item, ok := detail["item"].(map[string]any)
		if !ok || item["isRead"] != true {
			t.Fatal("read not shared")
		}
	}
	p := s.Pairs[0]
	delivery := fmt.Sprintf(`{"deliveryId":%d}`, p.ID)
	var both sync.WaitGroup
	for _, token := range []string{p.Web, p.App} {
		both.Add(1)
		go func() {
			defer both.Done()
			got := call(token, "claim-all", delivery)
			if got["claimState"] != "partial" || got["claimable"] != false {
				t.Error("claim response diverged")
			}
		}()
	}
	both.Wait()
	s.verify(t)
}

// Opt-in external client test uses only temporary local test sessions. The
// default HTTP test coordinates requests on single-connection PostgreSQL.
// TestPostgreSQLInboxCrossSession separately observes concurrent SQL locks.
func TestInboxBrowserAndDart(t *testing.T) {
	if os.Getenv("YOURTJ_INBOX_CLIENTS") != "1" {
		t.Skip("enable the local browser and Dart harness explicitly")
	}
	s := newInboxScenario(t)
	payload, err := json.Marshal(s)
	if err != nil {
		t.Fatal(err)
	}
	ctx, cancel := context.WithTimeout(t.Context(), 2*time.Minute)
	defer cancel()
	cmd := exec.CommandContext(ctx, "node", "test/inbox-clients.mjs")
	cmd.Dir = filepath.Join("..", "..", "..", "resource")
	cmd.Stdin = bytes.NewReader(payload)
	output, err := cmd.CombinedOutput()
	for _, p := range s.Pairs {
		for _, token := range []string{p.Web, p.App} {
			output = bytes.ReplaceAll(output, []byte(token), []byte("[redacted]"))
		}
	}
	if err != nil {
		t.Fatalf("client harness %v: %.1500s", err, output)
	}
	t.Logf("clients: %.500s", output)
	s.verify(t)
}
