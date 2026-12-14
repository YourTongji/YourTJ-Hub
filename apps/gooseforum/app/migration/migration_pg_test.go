package migration

import (
	"errors"
	"os"
	"testing"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/course"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/decoration"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/pk"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/pointsRecord"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/posts"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/taskQueue"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topicUserAction"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userOAuth"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	xpmodel "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/xp"
	"gorm.io/driver/postgres"
	"gorm.io/gorm"
)

// TestSchemaMigratesOnPostgreSQL 验证全部主库模型能在 PostgreSQL 上完成 AutoMigrate。
//
// 回归背景（issue #8）：user_sessions / user_totp / user_totp_recovery_codes 曾硬编码
// 方言专属类型（bigint unsigned / datetime / tinyint），在 PostgreSQL 上建表失败，
// 而迁移错误只记日志不退出，服务带着残缺 schema 启动，登录/注册接口运行期才报错。
//
// 通过环境变量 YOURTJ_TEST_PG_URL 提供 PostgreSQL DSN；未设置时跳过。
// 测试使用独立数据库，会重建 public schema，不会触碰业务数据。
func TestSchemaMigratesOnPostgreSQL(t *testing.T) {
	dsn := os.Getenv("YOURTJ_TEST_PG_URL")
	if dsn == "" {
		t.Skip("YOURTJ_TEST_PG_URL not set; skipping PostgreSQL migration test")
	}

	db, err := gorm.Open(postgres.Open(dsn), &gorm.Config{TranslateError: true})
	if err != nil {
		t.Fatalf("connect postgres: %v", err)
	}

	// 清空 schema 保证幂等，然后全量迁移
	if err := db.Exec(`DROP SCHEMA public CASCADE; CREATE SCHEMA public;`).Error; err != nil {
		t.Fatalf("reset schema: %v", err)
	}
	if err := validateUniqueUsernames(db); err != nil {
		t.Fatalf("username preflight on fresh postgres failed: %v", err)
	}
	if err := db.AutoMigrate(SchemaModels()...); err != nil {
		t.Fatalf("AutoMigrate on postgres failed: %v", err)
	}
	if err := xpmodel.EnsureAppendOnlyGuards(db); err != nil {
		t.Fatalf("install XP append-only guards on postgres: %v", err)
	}
	if err := db.AutoMigrate(SchemaModels()...); err != nil {
		t.Fatalf("repeat AutoMigrate on postgres: %v", err)
	}
	if err := xpmodel.EnsureAppendOnlyGuards(db); err != nil {
		t.Fatalf("repeat XP append-only guard installation on postgres: %v", err)
	}

	// 关键新表必须存在（issue #8 回归点；agents 为本仓库 Agent 模型新增表）
	for _, table := range []string{
		"feed_seen_state",
		"user_blocks",
		"user_privacy_settings",
		"user_sessions",
		"user_totp",
		"user_totp_recovery_codes",
		"user_totp_challenges",
		"user_o_auth",
		"oidc_auth_requests",
		"oidc_access_tokens",
		"users",
		"agents",
		"anonymous_personas", "anonymous_bindings", "anonymous_name_quotas", "anonymous_name_batches", "anonymous_reveal_audits",
		// PK 排课数据域（Issue #187 / #186）：13 表。
		"pk_calendar",
		"pk_campus",
		"pk_faculty",
		"pk_language",
		"pk_assessment",
		"pk_course_nature",
		"pk_course_nature_by_calendar",
		"pk_major",
		"pk_major_course",
		"pk_course_detail",
		"pk_teacher",
		"pk_teacher_timeslot",
		"pk_fetch_log",
		"pk_setting",
		"pk_schedule_snapshot",
		"push_subscriptions",
		"push_device",
		"sticker_library_owners",
		"user_stickers",
		"xp_balances", "xp_entries", "xp_rule_sets", "xp_rule_publication_locks", "xp_reward_rules", "xp_daily_usage", "xp_daily_rule_usage",
		// 站内信域（issue #770）：8 表。
		"inbox_message",
		"inbox_message_version",
		"inbox_campaign",
		"inbox_campaign_attachment",
		"inbox_campaign_run",
		"inbox_delivery",
		"inbox_claim",
		"inbox_popup_impression",
		"moderation_appeals",
	} {
		if !db.Migrator().HasTable(table) {
			t.Errorf("table %q missing after postgres migration", table)
		}
	}
	// Issue #83：users.email_changed_at 列必须存在（邮箱变更冷静期依赖此列）。
	if !db.Migrator().HasColumn(&users.EntityComplete{}, "email_changed_at") {
		t.Error("users.email_changed_at column missing after postgres migration")
	}
	if !db.Migrator().HasColumn(&users.EntityComplete{}, "actor_type") {
		t.Error("users.actor_type column missing after postgres migration")
	}
	if !db.Migrator().HasColumn(&xpmodel.Entry{}, "actor_user_id") || !db.Migrator().HasColumn(&xpmodel.RuleSet{}, "published_by") {
		t.Error("XP actor audit columns missing after postgres migration")
	}
	// Agent 评论策略（管理端按主题禁止 Agent 评论）：topics.agent_comment_disabled。
	if !db.Migrator().HasColumn(&topics.Entity{}, "agent_comment_disabled") {
		t.Error("topics.agent_comment_disabled column missing after postgres migration")
	}
	if !db.Migrator().HasColumn(&users.EntityComplete{}, "anonymous_governance_blocked") || !db.Migrator().HasColumn(&topics.Entity{}, "persona_uid") {
		t.Fatal("anonymous columns missing")
	}
	// Repost & Quote columns and indexes on fresh PostgreSQL schema.
	for _, column := range []string{"repost_count", "quote_topic_id"} {
		if !db.Migrator().HasColumn(&topics.Entity{}, column) {
			t.Errorf("topics.%s column missing after postgres migration", column)
		}
	}
	if !db.Migrator().HasIndex(&topics.Entity{}, "idx_topics_quote_topic") {
		t.Error("topics.idx_topics_quote_topic index missing after postgres migration")
	}
	var repostedAtType string
	if err := db.Raw(`SELECT data_type FROM information_schema.columns
		WHERE table_schema = current_schema() AND table_name = 'topic_user_action'
		AND column_name = 'reposted_at'`).Scan(&repostedAtType).Error; err != nil {
		t.Fatalf("read repost timestamp column type: %v", err)
	}
	if repostedAtType != "timestamp with time zone" {
		t.Errorf("topic_user_action.reposted_at type = %q, want timestamp with time zone", repostedAtType)
	}
	if !db.Migrator().HasIndex(&topicUserAction.Entity{}, "idx_tua_user_repost") {
		t.Error("topic_user_action.idx_tua_user_repost index missing after postgres migration")
	}
	assertUniqueUserEmailSchema(t, db)
	assertPkFetchLogLeaseSchema(t, db)
	assertPointsSourceKeySchema(t, db)
	assertCourseTeacherIdentitySchema(t, db)
	assertSearchMaintenanceSchema(t, db)
	assertCourseAggregationSchema(t, db)
	assertModerationAppealsSchema(t, db)
}

// TestSchemaUpgradeCreatesNewTablesOnPostgreSQL 模拟存量实例升级场景：
// 旧库（如 main 的 v0.0.6）没有 issue #8 新增的表，部署新二进制后
// AutoMigrate 必须自动补齐这些表。这是 main 未来自动部署不出问题的直接保障。
func TestSchemaUpgradeCreatesNewTablesOnPostgreSQL(t *testing.T) {
	dsn := os.Getenv("YOURTJ_TEST_PG_URL")
	if dsn == "" {
		t.Skip("YOURTJ_TEST_PG_URL not set; skipping PostgreSQL migration test")
	}

	db, err := gorm.Open(postgres.Open(dsn), &gorm.Config{TranslateError: true})
	if err != nil {
		t.Fatalf("connect postgres: %v", err)
	}

	// 先只迁移旧版已有的部分表，模拟 issue #8 之前的 main 库
	if err := db.Exec(`DROP SCHEMA public CASCADE; CREATE SCHEMA public;`).Error; err != nil {
		t.Fatalf("reset schema: %v", err)
	}
	legacy := []any{&users.EntityComplete{}, &userOAuth.Entity{}, &topics.Entity{}, &topicUserAction.Entity{}, &pointsRecord.Entity{}, &posts.Entity{}}
	if err := db.AutoMigrate(legacy...); err != nil {
		t.Fatalf("AutoMigrate legacy subset failed: %v", err)
	}
	// issue #1284 A1：posts 也要进入 legacy 集合。此前升级测试只覆盖
	// users/topics/points_record，而 posts 是最大的表：最近一次「迁移整表重建」
	// 之所以逃过 CI，就是因为即使它丢行或丢正文也没任何断言会红。
	// 先删掉 dev 新增的列模拟旧库，再插入存量行，升级后断言行与正文仍在、新列已补齐。
	for _, legacyMissingPostColumn := range []string{
		"latest_revision_id", "published_revision_id", "last_editor_id", "last_edited_at",
		"agent_event_depth", "wiki_synced_revision_no", "first_public_at",
	} {
		if err := db.Migrator().DropColumn(&posts.Entity{}, legacyMissingPostColumn); err != nil {
			t.Fatalf("drop legacy-missing posts.%s: %v", legacyMissingPostColumn, err)
		}
	}
	if err := db.Exec(`INSERT INTO posts (id, topic_id, post_no, user_id, content, rendered_html, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, NOW(), NOW())`,
		7, 1301, 1, 1, "legacy post body", "<p>legacy post body</p>").Error; err != nil {
		t.Fatalf("insert legacy post: %v", err)
	}
	if err := db.Migrator().DropColumn(&userOAuth.Entity{}, "apple_refresh_token"); err != nil {
		t.Fatal(err)
	}
	if err := db.Migrator().DropColumn(&users.EntityComplete{}, "anonymous_governance_blocked"); err != nil {
		t.Fatal(err)
	}
	// issue #1284 A1（补齐 topics 半边）：与 posts 同一口径——删掉 dev 新增列
	// 模拟旧库，插入存量行，升级后断言行与标题/摘要仍在、新列按默认值补齐。
	for _, legacyMissingTopicColumn := range []string{
		"persona_uid", "agent_replies_disabled", "agent_comment_disabled",
		"last_public_reply_at", "rank_due_at", "rank_score", "daily_score",
		"rank_engaged", "rank_components", "rank_source", "rank_ready",
		"rank_params_hash", "rank_scored_at", "first_public_at", "first_public_estimated",
		"repost_count", "quote_topic_id",
	} {
		if err := db.Migrator().DropColumn(&topics.Entity{}, legacyMissingTopicColumn); err != nil {
			t.Fatalf("drop legacy-missing topics.%s: %v", legacyMissingTopicColumn, err)
		}
	}
	if err := db.Exec(`INSERT INTO topics (id, title, category_id, user_id, excerpt, created_at, updated_at) VALUES (?, ?, ?, ?, ?, NOW(), NOW())`,
		1301, "legacy topic title", "[]", 1, "legacy topic excerpt").Error; err != nil {
		t.Fatalf("insert legacy topic: %v", err)
	}
	if err := db.Migrator().DropColumn(&topicUserAction.Entity{}, "reposted_at"); err != nil {
		t.Fatalf("drop legacy-missing topic_user_action.reposted_at: %v", err)
	}
	if err := db.Exec(`INSERT INTO topic_user_action (user_id, topic_id, liked_at, created_at, updated_at) VALUES (?, ?, NOW(), NOW(), NOW())`,
		1, 1301).Error; err != nil {
		t.Fatalf("insert legacy topic_user_action: %v", err)
	}
	// The current model includes actor_type, but a true legacy users table did
	// not. Remove it before the upgrade so this test exercises column addition.
	if err := db.Migrator().DropColumn(&users.EntityComplete{}, "actor_type"); err != nil {
		t.Fatalf("drop legacy-missing users.actor_type: %v", err)
	}
	if err := db.Migrator().DropColumn(&users.EntityComplete{}, "email_changed_at"); err != nil {
		t.Fatalf("drop legacy-missing users.email_changed_at: %v", err)
	}
	// 两阶段换绑（issue #678 review）：真实旧库没有 pending_email 列与部分
	// 唯一索引，先删除再由升级阶段补齐，验证存量库能获得该 schema。
	if err := db.Migrator().DropColumn(&users.EntityComplete{}, "pending_email"); err != nil {
		t.Fatalf("drop legacy-missing users.pending_email: %v", err)
	}
	if err := db.Migrator().DropColumn(&users.EntityComplete{}, "pending_email_at"); err != nil {
		t.Fatalf("drop legacy-missing users.pending_email_at: %v", err)
	}
	// The current model also includes the username unique index. Remove it so
	// the upgrade phase proves AutoMigrate creates the constraint for legacy DBs.
	if err := db.Migrator().DropIndex(&users.EntityComplete{}, "uniq_users_username"); err != nil {
		t.Fatalf("drop legacy-missing username index: %v", err)
	}
	if err := db.Migrator().DropIndex(&users.EntityComplete{}, "uniq_users_email_nonempty"); err != nil {
		t.Fatalf("drop legacy-missing email index: %v", err)
	}
	if err := db.Migrator().DropColumn(&pointsRecord.Entity{}, "source_key"); err != nil {
		t.Fatalf("drop legacy-missing points_record.source_key: %v", err)
	}
	if err := db.Exec("INSERT INTO points_record (user_id, action, points_change, created_at) VALUES (?, ?, ?, NOW())", 1, "init", 100).Error; err != nil {
		t.Fatalf("insert legacy points record: %v", err)
	}
	if db.Migrator().HasColumn(&users.EntityComplete{}, "actor_type") {
		t.Fatal("precondition failed: legacy users table should not have actor_type")
	}
	if db.Migrator().HasColumn(&users.EntityComplete{}, "email_changed_at") {
		t.Fatal("precondition failed: legacy users table should not have email_changed_at")
	}
	if db.Migrator().HasIndex(&users.EntityComplete{}, "uniq_users_username") {
		t.Fatal("precondition failed: legacy users table should not have username unique index")
	}
	if db.Migrator().HasIndex(&users.EntityComplete{}, "uniq_users_email_nonempty") {
		t.Fatal("precondition failed: legacy users table should not have email unique index")
	}
	if db.Migrator().HasColumn(&users.EntityComplete{}, "pending_email") {
		t.Fatal("precondition failed: legacy users table should not have pending_email")
	}
	if db.Migrator().HasIndex(&users.EntityComplete{}, "uniq_users_pending_email_nonempty") {
		t.Fatal("precondition failed: legacy users table should not have pending email unique index")
	}
	if db.Migrator().HasColumn(&pointsRecord.Entity{}, "source_key") {
		t.Fatal("precondition failed: legacy points_record table should not have source_key")
	}
	if db.Migrator().HasTable("user_sessions") {
		t.Fatal("precondition failed: legacy schema should not have user_sessions")
	}

	// 部署新二进制：全量 AutoMigrate 应补齐新表且不破坏旧表
	if err := validateUniqueUsernames(db); err != nil {
		t.Fatalf("username preflight on postgres upgrade failed: %v", err)
	}
	if err := validateUniqueUserEmails(db); err != nil {
		t.Fatalf("email preflight on postgres upgrade failed: %v", err)
	}
	if err := upgradeTopicRepostQuoteSchema(db); err != nil {
		t.Fatalf("repost/quote schema upgrade on postgres failed: %v", err)
	}
	if err := db.AutoMigrate(SchemaModels()...); err != nil {
		t.Fatalf("upgrade AutoMigrate on postgres failed: %v", err)
	}
	if err := xpmodel.EnsureAppendOnlyGuards(db); err != nil {
		t.Fatalf("install XP append-only guards on upgraded postgres: %v", err)
	}
	if err := upgradeTopicRepostQuoteSchema(db); err != nil {
		t.Fatalf("repeat repost/quote schema upgrade on postgres failed: %v", err)
	}
	if err := db.AutoMigrate(SchemaModels()...); err != nil {
		t.Fatalf("repeat AutoMigrate on upgraded postgres: %v", err)
	}
	if err := xpmodel.EnsureAppendOnlyGuards(db); err != nil {
		t.Fatalf("repeat XP append-only guard installation on upgraded postgres: %v", err)
	}
	if !db.Migrator().HasColumn(&userOAuth.Entity{}, "apple_refresh_token") {
		t.Fatal("Apple revocation column missing after upgrade")
	}
	for _, table := range []string{
		"feed_seen_state",
		"user_blocks",
		"user_privacy_settings",
		"user_sessions",
		"user_totp",
		"user_totp_recovery_codes",
		"user_totp_challenges",
		"user_o_auth",
		"oidc_auth_requests",
		"oidc_access_tokens",
		"users",
		"topics",
		"agents",
		// Issue #186：升级存量实例时同样需补齐 PK 域表。
		"pk_calendar",
		"pk_course_detail",
		"pk_teacher",
		"pk_teacher_timeslot",
		"pk_fetch_log",
		"pk_schedule_snapshot",
		"push_subscriptions",
		"push_device",
		"sticker_library_owners",
		"user_stickers",
		"xp_balances", "xp_entries", "xp_rule_sets", "xp_rule_publication_locks", "xp_reward_rules", "xp_daily_usage", "xp_daily_rule_usage",
		// 站内信域（issue #770）：存量库升级也必须补齐 8 表。
		"inbox_message",
		"inbox_message_version",
		"inbox_campaign",
		"inbox_campaign_attachment",
		"inbox_campaign_run",
		"inbox_delivery",
		"inbox_claim",
		"inbox_popup_impression",
		"moderation_appeals",
	} {
		if !db.Migrator().HasTable(table) {
			t.Errorf("table %q missing after upgrade migration", table)
		}
	}
	if !db.Migrator().HasColumn(&users.EntityComplete{}, "actor_type") {
		t.Error("users.actor_type column missing after upgrade migration")
	}
	if !db.Migrator().HasColumn(&xpmodel.Entry{}, "actor_user_id") || !db.Migrator().HasColumn(&xpmodel.RuleSet{}, "published_by") {
		t.Error("XP actor audit columns missing after postgres upgrade")
	}
	if !db.Migrator().HasColumn(&users.EntityComplete{}, "email_changed_at") {
		t.Error("users.email_changed_at column missing after upgrade migration")
	}
	if !db.Migrator().HasIndex(&users.EntityComplete{}, "uniq_users_username") {
		t.Error("users username unique index missing after upgrade migration")
	}
	if !db.Migrator().HasColumn(&users.EntityComplete{}, "anonymous_governance_blocked") || !db.Migrator().HasColumn(&topics.Entity{}, "persona_uid") {
		t.Fatal("anonymous columns missing")
	}
	assertModerationAppealsSchema(t, db)
	assertUniqueUserEmailSchema(t, db)
	assertPkFetchLogLeaseSchema(t, db)
	assertPointsSourceKeySchema(t, db)
	assertCourseTeacherIdentitySchema(t, db)
	assertSearchMaintenanceSchema(t, db)
	var legacyPointsCount int64
	if err := db.Model(&pointsRecord.Entity{}).Where("action = ? AND points_change = ?", "init", 100).Count(&legacyPointsCount).Error; err != nil {
		t.Fatalf("count legacy points records after upgrade: %v", err)
	}
	if legacyPointsCount != 1 {
		t.Errorf("legacy points record count after upgrade = %d, want 1", legacyPointsCount)
	}
	// issue #1284 A1：存量 posts 行必须存活且正文未变（整表重建会丢行或改内容），
	// 新增的发布指针/编辑列按默认值补齐。
	var legacyPost struct {
		Content             string
		LatestRevisionId    uint64
		PublishedRevisionId uint64
		LastEditorId        uint64
	}
	if err := db.Table("posts").Select("content, latest_revision_id, published_revision_id, last_editor_id").
		Where("id = ?", 7).Take(&legacyPost).Error; err != nil {
		t.Fatalf("legacy post missing after upgrade: %v", err)
	}
	if legacyPost.Content != "legacy post body" {
		t.Errorf("legacy post content after upgrade = %q, want it preserved", legacyPost.Content)
	}
	if legacyPost.LatestRevisionId != 0 || legacyPost.PublishedRevisionId != 0 || legacyPost.LastEditorId != 0 {
		t.Errorf("legacy post pointer columns = (%d, %d, %d), want zero defaults", legacyPost.LatestRevisionId, legacyPost.PublishedRevisionId, legacyPost.LastEditorId)
	}
	for _, column := range []string{"latest_revision_id", "published_revision_id", "last_editor_id", "last_edited_at", "agent_event_depth", "wiki_synced_revision_no", "first_public_at"} {
		if !db.Migrator().HasColumn(&posts.Entity{}, column) {
			t.Errorf("posts.%s column missing after upgrade migration", column)
		}
	}
	// 正文列必须是 PG 原生 text（曾经的方言专属类型会在这里暴露）。
	var contentType string
	if err := db.Raw(`SELECT data_type FROM information_schema.columns WHERE table_name = 'posts' AND column_name = 'content'`).Scan(&contentType).Error; err != nil {
		t.Fatalf("read posts.content data type: %v", err)
	}
	if contentType != "text" {
		t.Errorf("posts.content data type after upgrade = %q, want text", contentType)
	}
	// issue #1284 A1（topics 半边）：存量 topics 行必须存活且标题/摘要未变，
	// 新增的匿名/排序/Agent 列按默认值补齐。
	var legacyTopic struct {
		Title                string
		Excerpt              string
		PersonaUid           string
		RankScore            int64
		DailyScore           int64
		RankSource           string
		AgentRepliesDisabled bool
		AgentCommentDisabled bool
		RepostCount          uint64
		QuoteTopicId         uint64
	}
	if err := db.Table("topics").Select("title, excerpt, persona_uid, rank_score, daily_score, rank_source, agent_replies_disabled, agent_comment_disabled, repost_count, quote_topic_id").
		Where("id = ?", 1301).Take(&legacyTopic).Error; err != nil {
		t.Fatalf("legacy topic missing after upgrade: %v", err)
	}
	if legacyTopic.Title != "legacy topic title" || legacyTopic.Excerpt != "legacy topic excerpt" {
		t.Errorf("legacy topic content after upgrade = (%q, %q), want it preserved", legacyTopic.Title, legacyTopic.Excerpt)
	}
	if legacyTopic.PersonaUid != "" || legacyTopic.RankScore != 0 || legacyTopic.DailyScore != 0 || legacyTopic.RankSource != "" ||
		legacyTopic.AgentRepliesDisabled || legacyTopic.AgentCommentDisabled || legacyTopic.RepostCount != 0 || legacyTopic.QuoteTopicId != 0 {
		t.Errorf("legacy topic new columns = %+v, want zero defaults", legacyTopic)
	}
	for _, column := range []string{
		"persona_uid", "agent_replies_disabled", "agent_comment_disabled",
		"last_public_reply_at", "rank_due_at", "rank_score", "daily_score",
		"rank_engaged", "rank_components", "rank_source", "rank_ready",
		"rank_params_hash", "rank_scored_at", "first_public_at", "first_public_estimated",
		"repost_count", "quote_topic_id",
	} {
		if !db.Migrator().HasColumn(&topics.Entity{}, column) {
			t.Errorf("topics.%s column missing after upgrade migration", column)
		}
	}
	if !db.Migrator().HasIndex(&topics.Entity{}, "idx_topics_quote_topic") {
		t.Error("topics.idx_topics_quote_topic index missing after upgrade migration")
	}
	var repostedAtType string
	if err := db.Raw(`SELECT data_type FROM information_schema.columns
		WHERE table_schema = current_schema() AND table_name = 'topic_user_action'
		AND column_name = 'reposted_at'`).Scan(&repostedAtType).Error; err != nil {
		t.Fatalf("read repost timestamp column type: %v", err)
	}
	if repostedAtType != "timestamp with time zone" {
		t.Errorf("topic_user_action.reposted_at type = %q, want timestamp with time zone", repostedAtType)
	}
	if !db.Migrator().HasIndex(&topicUserAction.Entity{}, "idx_tua_user_repost") {
		t.Error("topic_user_action.idx_tua_user_repost index missing after upgrade migration")
	}
	var legacyAction topicUserAction.Entity
	if err := db.Where("user_id = ? AND topic_id = ?", 1, 1301).Take(&legacyAction).Error; err != nil {
		t.Fatalf("legacy topic_user_action missing after upgrade: %v", err)
	}
	if legacyAction.LikedAt == nil || legacyAction.RepostedAt != nil {
		t.Errorf("legacy topic_user_action after upgrade = (liked=%v, reposted=%v), want liked preserved and reposted nil", legacyAction.LikedAt, legacyAction.RepostedAt)
	}
	// 标题列必须保持 varchar(512)：整表重建或方言专属类型会在这里暴露。
	var titleType string
	var titleLength int
	if err := db.Raw(`SELECT data_type, character_maximum_length FROM information_schema.columns WHERE table_name = 'topics' AND column_name = 'title'`).
		Row().Scan(&titleType, &titleLength); err != nil {
		t.Fatalf("read topics.title data type: %v", err)
	}
	if titleType != "character varying" || titleLength != 512 {
		t.Errorf("topics.title type after upgrade = %q(%d), want character varying(512)", titleType, titleLength)
	}
}

// assertPkFetchLogLeaseSchema 校验 pk_fetch_log 的跨方言租约列/索引（issue #186 review P1）：
// lease_version（精确 CAS token）与 running_key 唯一索引（同一 calendar 至多一条 running，
// 不依赖 PG 专属 partial unique index）；旧 partial index idx_pk_fetch_log_running 不得再创建。
func assertPkFetchLogLeaseSchema(t *testing.T, db *gorm.DB) {
	t.Helper()
	if !db.Migrator().HasColumn(&pk.FetchLogEntity{}, "lease_version") {
		t.Error("pk_fetch_log.lease_version column missing after postgres migration")
	}
	if !db.Migrator().HasColumn(&pk.FetchLogEntity{}, "running_key") {
		t.Error("pk_fetch_log.running_key column missing after postgres migration")
	}
	if !db.Migrator().HasIndex(&pk.FetchLogEntity{}, "uniq_pk_fetch_log_running_key") {
		t.Error("pk_fetch_log.uniq_pk_fetch_log_running_key unique index missing after postgres migration")
	}
	if db.Migrator().HasIndex(&pk.FetchLogEntity{}, "idx_pk_fetch_log_running") {
		t.Error("stale partial index idx_pk_fetch_log_running must not be created after postgres migration")
	}
}

// assertCourseTeacherIdentitySchema 校验 course 的 (primary_code, teacher_id)
// 复合身份 schema（issue #326）：teacher_id 列存在、复合唯一索引
// uniq_course_code_teacher 已建、旧单列索引 uniq_course_primary_code 不再存在；
// 并做行为断言——同 code 不同 teacher 可插入、重复 (code, teacher) 被唯一约束
// 拦截（gorm.ErrDuplicatedKey）、无教师行（teacher_id=0）与有教师行共存。
func assertCourseTeacherIdentitySchema(t *testing.T, db *gorm.DB) {
	t.Helper()
	if !db.Migrator().HasColumn(&course.Entity{}, "teacher_id") {
		t.Error("course.teacher_id column missing after postgres migration")
	}
	if !db.Migrator().HasIndex(&course.Entity{}, "uniq_course_code_teacher") {
		t.Error("course.uniq_course_code_teacher composite unique index missing after postgres migration")
	}
	if db.Migrator().HasIndex(&course.Entity{}, "uniq_course_primary_code") {
		t.Error("stale course.uniq_course_primary_code single-column index must not exist after postgres migration")
	}
	// 行为断言：复合身份允许同 code 不同 teacher。
	if err := db.Create(&course.Entity{PrimaryCode: "326-pg-a", TeacherId: 1, Name: "PG 复合身份 A"}).Error; err != nil {
		t.Fatalf("insert same code different teacher: %v", err)
	}
	if err := db.Create(&course.Entity{PrimaryCode: "326-pg-a", TeacherId: 2, Name: "PG 复合身份 B"}).Error; err != nil {
		t.Fatalf("insert same code teacher B: %v", err)
	}
	// 重复 (code, teacher) 被唯一约束拦截。
	dup := course.Entity{PrimaryCode: "326-pg-a", TeacherId: 1, Name: "PG 复合身份 dup"}
	if err := db.Create(&dup).Error; !errors.Is(err, gorm.ErrDuplicatedKey) {
		t.Fatalf("duplicate (code, teacher) error = %v, want gorm.ErrDuplicatedKey", err)
	}
	// 无教师行（teacher_id=0）与有教师行共存。
	if err := db.Create(&course.Entity{PrimaryCode: "326-pg-no", Name: "PG 无教师"}).Error; err != nil {
		t.Fatalf("insert no-teacher course: %v", err)
	}
	if err := db.Create(&course.Entity{PrimaryCode: "326-pg-no", TeacherId: 3, Name: "PG 无教师旁"}).Error; err != nil {
		t.Fatalf("insert teacher course alongside no-teacher row: %v", err)
	}
}

// assertCourseAggregationSchema 校验课评聚合新增 schema（Blueprint 课评聚合 Phase 1）：
// course.review_scope/team_key、course_offering.teaching_class_id（partial unique）、
// course_instructor.teacher_code、course_relations 表；并做行为断言——同 teaching_class_id
// 重复插入被拦截、0 可多行、relations 唯一约束生效。
func assertCourseAggregationSchema(t *testing.T, db *gorm.DB) {
	t.Helper()
	if !db.Migrator().HasColumn(&course.Entity{}, "review_scope") {
		t.Error("course.review_scope column missing after postgres migration")
	}
	if !db.Migrator().HasColumn(&course.Entity{}, "team_key") {
		t.Error("course.team_key column missing after postgres migration")
	}
	if !db.Migrator().HasColumn(&course.OfferingEntity{}, "teaching_class_id") {
		t.Error("course_offering.teaching_class_id column missing after postgres migration")
	}
	if !db.Migrator().HasColumn(&course.InstructorEntity{}, "teacher_code") {
		t.Error("course_instructor.teacher_code column missing after postgres migration")
	}
	if !db.Migrator().HasTable(&course.RelationEntity{}) {
		t.Error("course_relations table missing after postgres migration")
	}
	// 行为断言：同 teaching_class_id 重复插入被拦；0 可多行。
	if err := db.Create(&course.OfferingEntity{CourseId: 9001, TermId: 1, TeachingClassId: 777001, Status: 0}).Error; err != nil {
		t.Fatalf("insert offering with teaching_class_id: %v", err)
	}
	if err := db.Create(&course.OfferingEntity{CourseId: 9001, TermId: 1, TeachingClassId: 777001, Status: 0}).Error; !errors.Is(err, gorm.ErrDuplicatedKey) {
		t.Fatalf("duplicate teaching_class_id error = %v, want gorm.ErrDuplicatedKey", err)
	}
	if err := db.Create(&course.OfferingEntity{CourseId: 9001, TermId: 1, Status: 0}).Error; err != nil {
		t.Fatalf("insert first zero teaching_class_id offering: %v", err)
	}
	if err := db.Create(&course.OfferingEntity{CourseId: 9001, TermId: 1, Status: 0}).Error; err != nil {
		t.Fatalf("insert second zero teaching_class_id offering: %v", err)
	}
	// 行为断言：relations 唯一约束 (from,to,type)。
	if err := db.Create(&course.RelationEntity{
		FromCourseId: 9001, ToCourseId: 9002, RelationType: string(course.RelationEquivalent),
		Source: course.RelationSourceRule, Status: string(course.RelationStatusPending),
	}).Error; err != nil {
		t.Fatalf("insert relation: %v", err)
	}
	if err := db.Create(&course.RelationEntity{
		FromCourseId: 9001, ToCourseId: 9002, RelationType: string(course.RelationEquivalent),
		Source: course.RelationSourceRule, Status: string(course.RelationStatusPending),
	}).Error; !errors.Is(err, gorm.ErrDuplicatedKey) {
		t.Fatalf("duplicate relation error = %v, want gorm.ErrDuplicatedKey", err)
	}
}
func assertPointsSourceKeySchema(t *testing.T, db *gorm.DB) {
	t.Helper()
	if !db.Migrator().HasColumn(&pointsRecord.Entity{}, "source_key") {
		t.Error("points_record.source_key column missing after postgres migration")
	}
	indexes, err := db.Migrator().GetIndexes(&pointsRecord.Entity{})
	if err != nil {
		t.Fatalf("list points_record indexes: %v", err)
	}
	uniqueSourceKey := false
	for _, index := range indexes {
		if index.Name() != "idx_points_record_source_key" {
			continue
		}
		unique, ok := index.Unique()
		uniqueSourceKey = ok && unique
		break
	}
	if !uniqueSourceKey {
		t.Error("points_record.source_key unique index missing after postgres migration")
	}

	if err := db.Create(&pointsRecord.Entity{UserId: 9001, Action: "legacy", PointsChange: 1}).Error; err != nil {
		t.Fatalf("insert first NULL source_key record: %v", err)
	}
	if err := db.Create(&pointsRecord.Entity{UserId: 9002, Action: "legacy", PointsChange: 1}).Error; err != nil {
		t.Fatalf("insert second NULL source_key record: %v", err)
	}
	key := "schema-test:unique"
	if err := db.Create(&pointsRecord.Entity{UserId: 9003, Action: "test", SourceKey: &key}).Error; err != nil {
		t.Fatalf("insert unique source_key record: %v", err)
	}
	if err := db.Create(&pointsRecord.Entity{UserId: 9004, Action: "test", SourceKey: &key}).Error; !errors.Is(err, gorm.ErrDuplicatedKey) {
		t.Fatalf("duplicate source_key error = %v, want gorm.ErrDuplicatedKey", err)
	}
}

// Exercise the actual pre-audience PK tables; a fresh AutoMigrate does not test
// primary-key replacement, legacy indexes, retained rows or repeated upgrades.
func TestSchemaPkAudienceUpgradeOnPostgreSQL(t *testing.T) {
	dsn := os.Getenv("YOURTJ_TEST_PG_URL")
	if dsn == "" {
		t.Skip("YOURTJ_TEST_PG_URL not set; skipping PostgreSQL migration test")
	}
	db, err := gorm.Open(postgres.Open(dsn), &gorm.Config{TranslateError: true})
	if err != nil {
		t.Fatalf("connect postgres: %v", err)
	}
	if err := db.Exec(`DROP SCHEMA public CASCADE; CREATE SCHEMA public;`).Error; err != nil {
		t.Fatalf("reset schema: %v", err)
	}
	assertPkAudienceLegacyDictionaryUpgrade(t, db)
	assertPkAudienceLegacyConflictKeysUpgrade(t, db)
	if err := upgradePkAudienceSchema(db); err != nil {
		t.Fatalf("repeat full PK audience upgrade: %v", err)
	}
}

func assertSearchMaintenanceSchema(t *testing.T, db *gorm.DB) {
	t.Helper()
	if !db.Migrator().HasIndex(&taskQueue.Entity{}, "idx_search_maintenance_active") || !db.Migrator().HasIndex(&taskQueue.Entity{}, "idx_search_maintenance_history") {
		t.Fatal("missing search maintenance indexes")
	}
	row := taskQueue.Entity{Type: taskQueue.SearchMaintenanceType, Status: taskQueue.StatusRunning}
	if err := db.Create(&row).Error; err != nil {
		t.Fatal(err)
	}
	defer db.Where("type = ?", taskQueue.SearchMaintenanceType).Delete(&taskQueue.Entity{})
	if err := db.Create(&taskQueue.Entity{Type: taskQueue.SearchMaintenanceType, Status: taskQueue.StatusPending}).Error; err == nil {
		t.Fatal("second active maintenance allowed")
	}
	if err := db.Model(&row).Update("status", taskQueue.StatusSuccess).Error; err != nil {
		t.Fatal(err)
	}
	if err := db.Create(&taskQueue.Entity{Type: taskQueue.SearchMaintenanceType, Status: taskQueue.StatusRetrying}).Error; err != nil {
		t.Fatalf("terminal job did not release slot: %v", err)
	}
}

func TestDecorationFrameScaleUpgradeOnPostgreSQL(t *testing.T) {
	dsn := os.Getenv("YOURTJ_TEST_PG_URL")
	if dsn == "" {
		t.Skip("YOURTJ_TEST_PG_URL not set; skipping PostgreSQL migration test")
	}
	db, err := gorm.Open(postgres.Open(dsn), &gorm.Config{TranslateError: true})
	if err != nil {
		t.Fatal(err)
	}
	if err := db.Migrator().DropTable(&decoration.Definition{}); err != nil {
		t.Fatal(err)
	}
	if err := db.AutoMigrate(&decoration.Definition{}); err != nil {
		t.Fatal(err)
	}
	if err := db.Migrator().DropColumn(&decoration.Definition{}, "asset_scale"); err != nil {
		t.Fatal(err)
	}
	if err := db.Exec(`INSERT INTO decoration_definitions (code, name, kind, light_colors, dark_colors, is_enabled, sort_order, asset_url)
		VALUES ('legacy-frame', 'Legacy frame', 'avatarFrame', '["#166534"]', '["#86EFAC"]', true, 1, '/static/decorations/tea-garden-v1.png')`).Error; err != nil {
		t.Fatal(err)
	}
	for range 2 {
		if err := db.AutoMigrate(&decoration.Definition{}); err != nil {
			t.Fatal(err)
		}
	}
	var frame decoration.Definition
	if err := db.First(&frame, "code = ?", "legacy-frame").Error; err != nil {
		t.Fatal(err)
	}
	if frame.AssetScale != 1.25 || frame.Name != "Legacy frame" || !frame.IsEnabled {
		t.Fatalf("upgrade changed existing appearance: %+v", frame)
	}
}

func assertModerationAppealsSchema(t *testing.T, conn *gorm.DB) {
	t.Helper()
	if !conn.Migrator().HasTable("moderation_appeals") {
		t.Fatal("appeal table missing")
	}
	for _, column := range []string{"post_id", "revision_id", "reason", "status", "review_reason", "review_actor_id", "reviewed_at", "original_review_reason", "original_review_actor_id", "original_reviewed_at"} {
		if !conn.Migrator().HasColumn("moderation_appeals", column) {
			t.Errorf("appeal column %s missing", column)
		}
	}
	if !conn.Migrator().HasIndex("moderation_appeals", "uniq_moderation_appeal_revision") {
		t.Fatal("one-appeal-per-revision constraint missing")
	}
}
