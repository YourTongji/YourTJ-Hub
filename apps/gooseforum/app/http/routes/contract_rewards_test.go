package routes

import (
	"fmt"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/middleware"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/posts"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/rewardevent"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/xp"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/economyservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/credit"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/mall"
	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
	"github.com/glebarez/sqlite"
	"gorm.io/gorm"
)

func TestRewardsHTTPContract(t *testing.T) {
	db, r := setupDecorationHTTP(t)
	apiGroup := r.Group("/api", middleware.CSRFProtection, middleware.JWTAuthCheck)
	registerRewardsRoutes(apiGroup, apiGroup.Group("forum"))
	u := createHTTPContractUser(t, db, contractTestID())
	v := createHTTPContractUser(t, db, contractTestID())
	token, other := contractSessionToken(t, u), contractSessionToken(t, v)
	const wallet = "/api/user/rewards"
	const order = wallet + "/order"
	const activity = wallet + "/activity"
	const heat = "/api/forum/topics/heat"
	for _, p := range []string{wallet, order, activity, heat} {
		method := "POST"
		if p == wallet {
			method = "GET"
		}
		if rec := serveAuthSecurityJSON(r, method, p, "{}", ""); rec.Code != 401 {
			t.Fatalf("guest %s: %d", p, rec.Code)
		}
	}
	t.Setenv("YOURTJ_REWARDS_POLICY", "")
	if rec := serveAuthSecurityJSON(r, "GET", wallet, "", token); decodeContractEnvelope(t, rec).Code == 0 {
		t.Fatal("disabled service")
	}
	t.Setenv("YOURTJ_REWARDS_POLICY", s.PolicyVersion)
	t.Setenv("YOURTJ_REWARDS_PAUSED", "")
	if err := db.AutoMigrate(append(xp.Models(), &rewardevent.Activity{}, &rewardevent.Fact{}, &rewardevent.Boost{}, &rewardevent.Delivery{})...); err != nil {
		t.Fatal(err)
	}
	if err := economyservice.PrepareStyles(db); err != nil {
		t.Fatal(err)
	}
	isolated := func() *gorm.DB {
		conn, err := gorm.Open(sqlite.Open(":memory:"))
		if err != nil {
			t.Fatal(err)
		}
		raw, _ := conn.DB()
		raw.SetMaxOpenConns(1)
		t.Cleanup(func() {
			if err := raw.Close(); err != nil {
				t.Error(err)
			}
		})
		return conn
	}
	c, m := isolated(), isolated()
	if err := credit.Migrate(c); err != nil {
		t.Fatal(err)
	}
	if err := mall.Migrate(m); err != nil {
		t.Fatal(err)
	}
	for _, name := range []string{"credit", "mall"} {
		key := strings.Repeat(name, 10)
		handler := s.Handler("credit", key, credit.New(c).Do)
		if name == "mall" {
			handler = s.Handler("mall", key, mall.New(m).Do)
		}
		endpoint := httptest.NewServer(handler)
		t.Cleanup(endpoint.Close)
		t.Setenv("YOURTJ_"+strings.ToUpper(name)+"_KEY", key)
		t.Setenv("YOURTJ_"+strings.ToUpper(name)+"_URL", endpoint.URL)
	}
	call := func(path, body, secret, fixture string) {
		t.Helper()
		method := "POST"
		if path == wallet {
			method = "GET"
		}
		rec := serveAuthSecurityJSON(r, method, path, body, secret)
		if rec.Code != 200 || !strings.Contains(rec.Header().Get("Cache-Control"), "no-store") {
			t.Fatal(path, rec.Code, rec.Header(), rec.Body.String())
		}
		assertFixtureEnvelope(t, decodeContractEnvelope(t, rec), contractFixture(t, "rewards-"+fixture+".json"))
	}
	call(wallet, "", token, "wallet")
	call(activity, "{}", token, "active")
	for path, body := range map[string]string{
		activity: `{"seconds":60}`,
		order:    `{"sku":"frame_basic","requestId":"purchase-123","price":0}`,
		heat:     `{"topicId":123,"amount":10,"userId":7,"requestId":"heat-123456"}`,
	} {
		if rec := serveAuthSecurityJSON(r, "POST", path, body, token); rec.Code != 400 {
			t.Fatal("untrusted field", rec.Code, rec.Body.String())
		}
	}
	const buy = `{"sku":"frame_basic","requestId":"purchase-123"}`
	call(order, buy, other, "declined")
	if _, err := credit.New(c).Do(t.Context(), s.CreditRequest{Action: s.Opening, UserID: u.Id, Key: "migration", Reason: "batch", Amount: 150}); err != nil {
		t.Fatal(err)
	}
	topicID, postID := contractTestID(), contractTestID()
	if err := db.Create(&topics.Entity{Id: topicID, UserId: v.Id, Title: "Test", Status: 1, FirstPostId: postID, PersonaUID: "anonymous"}).Error; err != nil {
		t.Fatal(err)
	}
	if err := db.Create(&posts.Entity{Id: postID, UserId: v.Id, TopicId: topicID, PostNo: 1}).Error; err != nil {
		t.Fatal(err)
	}
	for range 2 {
		call(order, buy, token, "order")
		call(heat, fmt.Sprintf(`{"topicId":%d,"amount":50,"requestId":"heat-amount-50"}`, topicID), token, "heat")
	}
	for uid, want := range map[uint64]int64{u.Id: 0, v.Id: 5} {
		statement, err := credit.New(c).Do(t.Context(), s.CreditRequest{Action: s.Statement, UserID: uid})
		if err != nil || statement.Balance != want {
			t.Fatal(statement, err)
		}
	}
}
