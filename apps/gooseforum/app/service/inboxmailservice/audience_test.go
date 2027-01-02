package inboxmailservice

import (
	"encoding/json"
	"errors"
	"fmt"
	"net/url"
	"os"
	"slices"
	"strings"
	"testing"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/pgtest"

	"gorm.io/driver/postgres"
	"gorm.io/gorm"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userBadges"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userPoints"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userStatistics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
)

func filter(node string) inboxmail.AudienceSpec {
	return inboxmail.AudienceSpec{Kind: "filter", Payload: json.RawMessage(`{"where":` + node + `}`)}
}

func TestAudienceRejectsUnknownAndExcessiveFilters(t *testing.T) {
	at := time.Now()
	condition := `{"field":"user_id","op":"eq","value":1}`
	tooDeep := condition
	for range 5 {
		tooDeep = `{"all":[` + tooDeep + `]}`
	}
	for _, node := range []string{
		`{}`, `{"any":[]}`, `{"any":[{}],"all":[{}]}`, tooDeep,
		`{"field":"password","op":"eq","value":true}`,
		`{"field":"user_id","op":"raw","value":1}`,
		`{"field":"user_id","op":"eq","value":"1"}`,
		`{"field":"user_id","op":"in","value":[0,1]}`,
		`{"field":"user_id","op":"in","value":[` + strings.Repeat("1,", 100) + `2]}`,
		`{"field":"role","op":"eq","value":null}`,
		`{"field":"locale","op":"eq","value":"zh","field":"user_id"}`,
		`{"field":"account.actor_type","op":"eq","value":"admin"}`,
		`{"field":"auth.has_password","op":"eq","value":0}`,
		`{"field":"registered_at","op":"within_days","value":0}`,
		`{"field":"last_active","op":"gte","value":"today"}`,
		`{"field":"badge.has","op":"eq","value":"a b"}`,
		`{"all":[` + strings.Repeat(condition+",", 24) + condition + `]}`,
	} {
		if _, err := CompileAudience(filter(node), at); !errors.Is(err, ErrInvalidAudience) {
			t.Errorf("accepted %s: %v", node, err)
		}
	}
	for _, spec := range []inboxmail.AudienceSpec{{Kind: "all", Payload: json.RawMessage("{}")}, {Kind: "unknown"}, {Kind: "filter", Payload: json.RawMessage(`{"where":` + condition + `,"unknown":true}`)}} {
		if _, err := CompileAudience(spec, at); !errors.Is(err, ErrInvalidAudience) {
			t.Errorf("accepted %#v", spec)
		}
	}
	fields := AudienceFields()
	if len(fields) != 19 {
		t.Fatalf("review every new field before making it queryable: %d", len(fields))
	}
	for _, f := range fields {
		if f.Source == "" || f.Privacy == "" || len(f.Operators) == 0 || strings.ContainsAny(f.Key, " ;") || strings.Contains(f.Key, "private") || strings.Contains(f.Key, "message") || strings.Contains(f.Key, "email") || strings.Contains(f.Key, "note") {
			t.Fatalf("unreviewed field %+v", f)
		}
	}
}

func migrateAudience(t testing.TB, db *gorm.DB) {
	t.Helper()
	if err := db.AutoMigrate(&users.EntityComplete{}, &userStatistics.Entity{}, &userPoints.Entity{}, &userBadges.Entity{}); err != nil {
		t.Fatal(err)
	}
}

func TestAudiencePreviewAndBatchAgree(t *testing.T) {
	testAudience(t, openDB(t))
}

func TestPostgreSQLAudiencePreviewAndBatchAgree(t *testing.T) {
	db := openInboxPostgres(t)
	testAudience(t, db)
}

func openInboxPostgres(t testing.TB) *gorm.DB {
	t.Helper()
	dsn := os.Getenv("YOURTJ_TEST_PG_URL")
	if dsn == "" {
		t.Skip("PostgreSQL DSN not configured")
	}
	db, err := gorm.Open(postgres.Open(dsn), &gorm.Config{TranslateError: true})
	if err != nil {
		t.Fatal(err)
	}
	pool, err := db.DB()
	if err != nil {
		t.Fatal(err)
	}
	closeFixtureDB(t, pool)
	schema := fmt.Sprintf("inbox_test_%d", time.Now().UnixNano())
	if err = db.Exec("CREATE SCHEMA " + schema).Error; err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() {
		if err := db.Exec("DROP SCHEMA " + schema + " CASCADE").Error; err != nil {
			t.Error(err)
		}
	})
	return connectInboxSchema(t, dsn, schema)
}

func connectInboxSchema(t testing.TB, dsn, schema string) *gorm.DB {
	t.Helper()
	if parsed, err := url.Parse(dsn); err == nil && (parsed.Scheme == "postgres" || parsed.Scheme == "postgresql") {
		q := parsed.Query()
		q.Set("search_path", schema)
		parsed.RawQuery = q.Encode()
		dsn = parsed.String()
	} else {
		dsn += " search_path=" + schema
	}
	conn, err := gorm.Open(postgres.Open(dsn), &gorm.Config{TranslateError: true})
	if err != nil {
		t.Fatal(err)
	}
	testPool, err := conn.DB()
	if err != nil {
		t.Fatal(err)
	}
	closeFixtureDB(t, testPool)
	return conn
}

func testAudience(t *testing.T, db *gorm.DB) {
	t.Helper()
	migrateAudience(t, db)
	at := time.Date(2026, 3, 1, 12, 0, 0, 0, time.UTC)
	records := []users.EntityComplete{
		{Id: 1, Username: "alice", IsActivated: 1, RoleId: 5, Locale: "zh", Prestige: 2},
		{Id: 2, Username: "bob", Password: "stored", IsFrozen: 1},
		{Id: 3, Username: "agent", ActorType: users.ActorTypeBot},
		{Id: 4, Username: "deleted", DeletedAt: gorm.DeletedAt{Time: at, Valid: true}},
		{Id: 5, Username: "no-stats"},
		{Id: 6, Username: "future"},
	}
	for i := range records {
		records[i].CreatedAt = at.Add(-time.Hour)
	}
	records[5].CreatedAt = at.Add(time.Hour)
	for _, item := range []any{&records, &userStatistics.Entity{UserId: 1, TopicCount: 3, LastActiveTime: at.Add(-24 * time.Hour)}, &userPoints.Entity{UserId: 1, CurrentPoints: 10}, &userBadges.Entity{UserId: 1, BadgeCode: "welcome", GrantedAt: at.Add(-time.Minute)}, &userBadges.Entity{UserId: 2, BadgeCode: "welcome", GrantedAt: at.Add(-time.Hour), RevokedAt: &at}} {
		if err := db.Create(item).Error; err != nil {
			t.Fatal(err)
		}
	}
	all := inboxmail.AudienceSpec{Kind: "all"}
	complex := filter(`{"all":[{"field":"registered_at","op":"within_days","value":1},{"field":"last_active","op":"within_days","value":1},{"field":"badge.has","op":"eq","value":"welcome"},{"field":"points.current","op":"gte","value":10},{"field":"stats.topics","op":"gte","value":2},{"field":"prestige","op":"gte","value":1},{"any":[{"field":"role","op":"in","value":[4,5]},{"field":"locale","op":"eq","value":"de"}]}]}`)
	for _, tc := range []struct {
		spec inboxmail.AudienceSpec
		want []uint64
	}{
		{all, []uint64{1, 2, 5}},
		{filter(`{"field":"auth.has_password","op":"eq","value":false}`), []uint64{1, 5}},
		{filter(`{"field":"account.frozen","op":"eq","value":true}`), []uint64{2}},
		{filter(`{"field":"account.activated","op":"eq","value":true}`), []uint64{1}},
		{filter(`{"field":"user_id","op":"in","value":[2,3,4,5]}`), []uint64{2, 5}},
		{filter(`{"field":"points.current","op":"eq","value":0}`), []uint64{2, 5}},
		{filter(`{"field":"badge.has","op":"ne","value":"welcome"}`), []uint64{2, 5}},
		{filter(`{"field":"locale","op":"eq","value":"zh"}`), []uint64{1}},
		{complex, []uint64{1}},
		{inboxmail.AudienceSpec{Kind: "filter", Payload: json.RawMessage(`{"includeBots":true,"where":{"field":"account.actor_type","op":"eq","value":"bot"}}`)}, []uint64{3}},
	} {
		plan, err := CompileAudience(tc.spec, at)
		if err != nil {
			t.Fatal(err)
		}
		preview, err := plan.Preview(db)
		if err != nil {
			t.Fatal(err)
		}
		if !preview.EvaluationAt.Equal(at) || !slices.Equal(preview.Sample, tc.want) || preview.Count != int64(len(tc.want)) {
			t.Fatalf("%s: preview %+v want %v", tc.spec.Payload, preview, tc.want)
		}
		count, err := plan.Count(db)
		if err != nil || count != preview.Count {
			t.Fatalf("matching count %d, preview %d, error %v", count, preview.Count, err)
		}
		if tc.spec.Kind == "all" && (preview.Excluded.Bots != 1 || preview.Excluded.Deleted != 1) {
			t.Fatal(preview)
		}
		var ids []uint64
		for cursor := uint64(0); ; {
			next, err := plan.Batch(db, cursor, 1)
			if err != nil {
				t.Fatal(err)
			}
			if len(next) == 0 {
				break
			}
			if next[0] <= cursor {
				t.Fatal("cursor did not advance")
			}
			cursor = next[0]
			ids = append(ids, cursor)
		}
		if !slices.Equal(ids, tc.want) {
			t.Fatalf("batch %v want %v", ids, tc.want)
		}
	}
}

func BenchmarkAudienceIndexedBatch(b *testing.B) {
	db, err := gorm.Open(pgtest.Dialector(b), &gorm.Config{})
	if err != nil {
		b.Fatal(err)
	}
	pool, err := db.DB()
	if err != nil {
		b.Fatal(err)
	}
	closeFixtureDB(b, pool)
	migrateAudience(b, db)
	if err := db.Exec(`WITH RECURSIVE seq(n) AS (SELECT 1 UNION ALL SELECT n+1 FROM seq WHERE n<100000)
 INSERT INTO users (id, username,created_at) SELECT n, 'member'||n, CURRENT_TIMESTAMP FROM seq`).Error; err != nil {
		b.Fatal(err)
	}
	plan, err := CompileAudience(filter(`{"all":[{"field":"stats.replies","op":"lte","value":1},{"field":"points.current","op":"gte","value":0},{"field":"badge.has","op":"ne","value":"welcome"}]}`), time.Now().UTC().Add(time.Minute))
	if err != nil {
		b.Fatal(err)
	}
	b.ResetTimer()
	for i := 0; i < b.N; i++ {
		ids, err := plan.Batch(db, 90000, 500)
		if err != nil || len(ids) != 500 || ids[0] != 90001 {
			b.Fatalf("ids=%d err=%v", len(ids), err)
		}
	}
}

func TestAudienceKeysetUsesIndexedLookups(t *testing.T) {
	db := openDB(t)
	migrateAudience(t, db)
	p, err := CompileAudience(filter(`{"all":[{"field":"stats.replies","op":"lte","value":1},{"field":"points.current","op":"gte","value":0},{"field":"badge.has","op":"ne","value":"welcome"}]}`), time.Now())
	if err != nil {
		t.Fatal(err)
	}
	var dest []uint64
	stmt := p.eligible(db.Session(&gorm.Session{DryRun: true})).Where("u.id > ?", 90000).Order("u.id ASC").Limit(500).Pluck("u.id", &dest).Statement
	// Empty fixtures need a planner hint to exercise the available index paths.
	tx := db.Begin()
	defer tx.Rollback()
	if err := tx.Exec("SET LOCAL enable_seqscan=off; SET LOCAL enable_bitmapscan=off").Error; err != nil {
		t.Fatal(err)
	}
	var plan []string
	rows, err := tx.Statement.ConnPool.QueryContext(t.Context(), "EXPLAIN "+stmt.SQL.String(), stmt.Vars...)
	if err != nil {
		t.Fatal(err)
	}
	defer func() {
		if err := rows.Close(); err != nil {
			t.Error(err)
		}
	}()
	for rows.Next() {
		var step string
		if err := rows.Scan(&step); err != nil {
			t.Fatal(err)
		}
		plan = append(plan, step)
	}
	if err := rows.Err(); err != nil {
		t.Fatal(err)
	}
	for _, alias := range []string{"u", "s", "p", "b"} {
		found := false
		for _, step := range plan {
			if strings.Contains(step, "Index") && strings.Contains(step, " "+alias+" ") {
				found = true
			}
		}
		if !found {
			t.Errorf("expected index lookup for %s, plan %v", alias, plan)
		}
	}
	for _, size := range []int{0, MaxAudienceBatch + 1} {
		if _, err := p.Batch(db, 0, size); !errors.Is(err, ErrInvalidAudience) {
			t.Errorf("accepted size %d", size)
		}
	}
}

func TestAudienceDBTimeZones(t *testing.T) {
	db := openDB(t)
	migrateAudience(t, db)
	local := time.FixedZone("east", 8*3600)
	now := time.Date(2026, 1, 15, 14, 0, 0, 0, local)
	earlier := now.Add(-time.Hour)
	for _, row := range []any{&users.EntityComplete{Id: 1, Username: "early", CreatedAt: earlier},
		&users.EntityComplete{Id: 2, Username: "later", CreatedAt: now.Add(time.Minute)},
		&userStatistics.Entity{UserId: 1, LastActiveTime: earlier},
		&userBadges.Entity{UserId: 1, BadgeCode: "ok", GrantedAt: earlier}} {
		if err := db.Create(row).Error; err != nil {
			t.Fatal(err)
		}
	}
	for _, s := range []inboxmail.AudienceSpec{{Kind: "all"}, filter(`{"all":[{"field":"last_active","op":"within_days","value":1},{"field":"registered_at","op":"lte","value":"2026-01-15T06:00:00Z"},{"field":"badge.has","op":"eq","value":"ok"}]}`)} {
		p, err := CompileAudience(s, now.UTC())
		if err != nil {
			t.Fatal(err)
		}
		ids, err := p.Batch(db, 0, 10)
		if err != nil || !slices.Equal(ids, []uint64{1}) {
			t.Fatalf("same instant must work for offset timestamps: %v %v", ids, err)
		}
	}
}
