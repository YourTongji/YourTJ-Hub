package inboxmailservice

import (
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"slices"
	"sync"
	"testing"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/posts"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/taskQueue"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userBadges"
	"gorm.io/gorm"
	"gorm.io/gorm/logger"
)

// Opt-in only: the fixture owns a fresh PostgreSQL schema. Neither the
// deliveries nor the badge grants can target real accounts.
func TestPostgreSQLInboxForumLoad(t *testing.T) {
	if os.Getenv("YOURTJ_INBOX_STRESS") != "1" {
		t.Skip("set YOURTJ_INBOX_STRESS=1 with YOURTJ_TEST_PG_URL")
	}
	t.Run("parallel10k", func(t *testing.T) { testForumLoad(t, 10_000, 2, 8) })
	t.Run("single100k", func(t *testing.T) { testForumLoad(t, 100_000, 1, 2) })
}

// Use a loopback HTTP adapter over the actual public feed projection and
// unread query on the same pool. No reverse proxy, cache or DB stubs.
func forumReadServer(t *testing.T, db *gorm.DB) *httptest.Server {
	t.Helper()
	if err := db.AutoMigrate(&topics.Entity{}, &posts.Entity{}); err != nil {
		t.Fatal(err)
	}
	ids := make([]uint64, 20)
	for i := range ids {
		ids[i] = uint64(i + 1)
		if err := db.Create(&topics.Entity{Id: ids[i], UserId: 42, FirstPostId: ids[i], Status: 1, Title: fmt.Sprintf("topic %d", i)}).Error; err != nil {
			t.Fatal(err)
		}
		if err := db.Create(&posts.Entity{Id: ids[i], TopicId: ids[i], UserId: 42, PostNo: 1}).Error; err != nil {
			t.Fatal(err)
		}
	}
	if rows, err := topics.NewTopicFactsTx(db, ids); err != nil || len(rows) != 20 {
		t.Fatalf("preflight topic query: %d %v", len(rows), err)
	}
	if _, err := inboxmail.Signals(db, 42, time.Now().UTC()); err != nil {
		t.Fatal(err)
	}
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		ctx, cancel := context.WithTimeout(r.Context(), 2*time.Second)
		defer cancel()
		rows, err := topics.NewTopicFactsTx(db.WithContext(ctx), ids)
		if err != nil || len(rows) != len(ids) {
			if ctx.Err() == context.DeadlineExceeded {
				w.WriteHeader(http.StatusGatewayTimeout)
			} else {
				w.WriteHeader(http.StatusInternalServerError)
			}
			return
		}
		flags, err := inboxmail.Signals(db.WithContext(ctx), 42, time.Now().UTC())
		if err != nil {
			if ctx.Err() == context.DeadlineExceeded {
				w.WriteHeader(http.StatusGatewayTimeout)
			} else {
				w.WriteHeader(http.StatusInternalServerError)
			}
			return
		}
		_ = json.NewEncoder(w).Encode(struct {
			Topics []topics.Entity
			Inbox  inboxmail.MailboxSignals
		}{rows, flags})
	}))
	t.Cleanup(server.Close)
	return server
}

func testForumLoad(t *testing.T, people, parallel, connections int) {
	db := openInboxPostgres(t).Session(&gorm.Session{Logger: logger.Discard})
	migrateCampaigns(t, db)
	pool, err := db.DB()
	if err != nil {
		t.Fatal(err)
	}
	pool.SetMaxOpenConns(connections)
	pool.SetMaxIdleConns(connections)
	if err := db.Exec(`INSERT INTO users(id,username,created_at)
 SELECT n,'test-'||n,CURRENT_TIMESTAMP - interval '1 hour' FROM generate_series(1,?) AS n`, people).Error; err != nil {
		t.Fatal(err)
	}
	server := forumReadServer(t, db)
	now := time.Now().UTC().Add(-time.Second)
	campaigns := make([]CampaignReceipt, parallel)
	tasks := make([]taskQueue.Entity, parallel)
	for i := range campaigns {
		spec := basicCampaign()
		if parallel > 1 && i == 0 {
			seedBadge(t, db, "loadgift")
			spec.Attachments = []AttachmentInput{badgeInput(t, "first", "loadgift")}
		}
		c := act(t, db, ActionPublish, createCampaign(t, db, fmt.Sprintf("load-%d", i), spec, now), now)
		if c.EstimatedRecipients != uint64(people) {
			t.Fatalf("estimate %d", c.EstimatedRecipients)
		}
		campaigns[i] = c
		_, tasks[i] = readRunTask(t, db, c.ID)
	}
	start := time.Now()
	before := pool.Stats()
	stop := make(chan struct{})
	finished := make(chan struct{})
	var samples, claims []time.Duration
	timeouts := 0
	go func() {
		defer close(finished)
		ticker := time.NewTicker(5 * time.Millisecond)
		defer ticker.Stop()
		client := server.Client()
		client.Timeout = 3 * time.Second
		for {
			select {
			case <-stop:
				return
			case <-ticker.C:
				began := time.Now()
				res, err := client.Get(server.URL)
				if err != nil {
					t.Errorf("foreground: %v", err)
					return
				}
				_, err = io.Copy(io.Discard, res.Body)
				if closeErr := res.Body.Close(); closeErr != nil {
					t.Error(closeErr)
				}
				if res.StatusCode == http.StatusGatewayTimeout {
					timeouts++
				}
				if err != nil || res.StatusCode != http.StatusOK {
					t.Errorf("foreground %d: %v", res.StatusCode, err)
					return
				}
				samples = append(samples, time.Since(began))
			}
		}
	}()
	func() {
		defer func() { close(stop); <-finished }()
		var wg sync.WaitGroup
		ready := make(chan struct{})
		var once sync.Once
		for i, task := range tasks {
			wg.Add(1)
			go func() {
				defer wg.Done()
				if i == 0 {
					defer once.Do(func() { close(ready) })
				}
				for n := 0; n < people/(DefaultDispatchBatch*batchesPerClaim)+3; n++ {
					owned, ok, err := taskQueue.ClaimTaskWithDB(db, task.Id)
					if err != nil || !ok {
						t.Errorf("claim task %d: %v", task.Id, err)
						return
					}
					if err := Dispatch(t.Context(), db, &owned, DefaultDispatchBatch); err != nil {
						t.Error(err)
						return
					}
					if i == 0 {
						once.Do(func() { close(ready) })
					}
					var status taskQueue.Entity
					if err := db.Select("status").First(&status, task.Id).Error; err != nil {
						t.Error(err)
						return
					}
					if status.Status == taskQueue.StatusSuccess {
						return
					}
				}
				t.Error("worker did not finish")
			}()
		}
		if parallel > 1 {
			<-ready
			claims = claimBurst(t, db, campaigns[0].ID)
		}
		wg.Wait()
	}()
	elapsed := time.Since(start)
	waits := pool.Stats().WaitCount - before.WaitCount
	for _, c := range campaigns {
		run, task := readRunTask(t, db, c.ID)
		if task.Status != taskQueue.StatusSuccess || run.DeliveredCount != int64(people) || run.SkippedCount != 0 {
			t.Fatal("incomplete worker", c.ID)
		}
		var totals struct{ Rows, Recipients, Keys int64 }
		err := db.Model(&inboxmail.DeliveryEntity{}).Where("campaign_id=?", c.ID).
			Select("COUNT(*) AS rows, COUNT(DISTINCT user_id) AS recipients, COUNT(DISTINCT dedupe_key) AS keys").Scan(&totals).Error
		if err != nil || totals.Rows != int64(people) || totals.Recipients != totals.Rows || totals.Keys != totals.Rows {
			t.Fatalf("distinct delivery counts %+v %v", totals, err)
		}
	}
	if len(samples) == 0 {
		t.Fatal("no simultaneous HTTP reads")
	}
	slices.Sort(samples)
	p95 := samples[(len(samples)*95-1)/100]
	t.Logf("LOAD people=%d campaigns=%d pool=%d elapsed=%s HTTP=%d p95=%s max=%s 504=%d waits=%d duplicate_deliveries=0",
		people, parallel, connections, elapsed, len(samples), p95, samples[len(samples)-1], timeouts, waits)
	if timeouts != 0 || p95 >= time.Second {
		t.Fatal("foreground headroom exhausted")
	}
	if len(claims) > 0 {
		slices.Sort(claims)
		t.Logf("BURST requests=%d p95=%s max=%s distinct_grants=64 duplicate_rewards=0", len(claims), claims[(len(claims)*95-1)/100], claims[len(claims)-1])
	}
}

func claimBurst(t *testing.T, db *gorm.DB, campaignID uint64) []time.Duration {
	t.Helper()
	const recipients = 64
	const repeats = 4
	var deliveries []inboxmail.DeliveryEntity
	if err := db.Where("campaign_id=?", campaignID).Order("id").Limit(recipients).Find(&deliveries).Error; err != nil || len(deliveries) != recipients {
		t.Errorf("missing burst recipients: %v", err)
		return nil
	}
	samples := make([]time.Duration, recipients*repeats)
	var wg sync.WaitGroup
	// Adjacent work items deliberately contend on the same delivery.
	jobs := make(chan int, len(samples))
	for i := range samples {
		jobs <- i
	}
	close(jobs)
	for range 12 {
		wg.Add(1)
		go func() {
			defer wg.Done()
			for j := range jobs {
				d := deliveries[j/repeats]
				began := time.Now()
				result, err := ClaimAll(db, d.UserId, d.Id)
				samples[j] = time.Since(began)
				if err != nil || result.ClaimState != "claimed" {
					t.Errorf("grant %d: %v %s", j, err, result.ClaimState)
					return
				}
			}
		}()
	}
	wg.Wait()
	for _, row := range []any{&inboxmail.ClaimEntity{}, &userBadges.Entity{}} {
		var counts struct{ Rows, Recipients int64 }
		if err := db.Model(row).Select("COUNT(*) AS rows, COUNT(DISTINCT user_id) AS recipients").Scan(&counts).Error; err != nil || counts.Rows != recipients || counts.Recipients != recipients {
			t.Errorf("grant totals %+v %v", counts, err)
		}
	}
	return samples
}
