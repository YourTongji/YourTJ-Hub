package migration

import (
	_ "embed"
	"fmt"
	"log/slog"
	"strconv"
	"strings"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/feedservice"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/kvstore"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/captchaOpt"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/ratelimit"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/academy"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/setting"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/chat/imConversations"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/chat/imUserChatConfigs"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/chat/messages"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/filemodel/filedata"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/agentEvents"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/agentWebhook"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/agentWrites"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/agents"
	identity "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/anonymousIdentity"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/badges"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/campus"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/category"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/contentDeleteEvent"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/course"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/dailyStats"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/decoration"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/eventNotification"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/feed"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/fileUsage"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/migrationMapping"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/moderationAppeals"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/moderationDecision"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/moderationLog"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/moderators"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/networkAccessLog"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/oidcAccessTokens"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/oidcAuthRequests"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/optRecord"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/pageConfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/pk"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/pointsRecord"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/postRevisions"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/postUserAction"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/posts"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/pushDevice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/pushSubscription"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/reports"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/role"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/rolePermissionRs"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/sticker"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/taskQueue"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topicCategoryIndex"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topicUserAction"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topicUserStat"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userActivities"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userBadges"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userFollow"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userOAuth"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userPasskeys"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userPoints"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userSessions"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userStatistics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userTotp"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userTotpChallenges"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userTotpRecoveryCodes"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/wikiNamespaceEditors"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/wikiNamespaces"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/wikiPageRevisions"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/wikiPages"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/wikiSyncRuns"
	xpmodel "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/xp"
	"gorm.io/gorm"
)

// M runs the schema migration and versioned data migration, returning an
// error on any failure. It does not decide process policy: callers choose
// whether a returned error is fatal (serve via the startup gate, the standalone
// migrate command) or tolerated (other CLI commands). Sentinels let callers
// distinguish "deferred, retry later" (ErrRetryLater) and
// "another instance holds the migration lock" (ErrLockUnavailable) from a hard
// failure.
func M() error {
	if !setting.UseMigration() {
		return nil
	}
	// PostgreSQL CREATE OR REPLACE FUNCTION and trigger DDL race across
	// concurrent Web and worker startups. Never serve an unverified schema
	// after a lock acquisition failure, even if optional data work can defer.
	unlock, err := acquireVersionedMigrationLock()
	if err != nil {
		return fmt.Errorf("acquire startup schema lock: %w", err)
	}
	defer unlock()
	if err := migrateSchema(); err != nil {
		return err
	}
	return runVersionedDataMigrations()
}

//go:embed coordination.sql
var coordinationDDL string

func migrateSchema() error {
	var err error

	db := dbconnect.Connect()
	if err = validateUniqueUserEmails(db); err != nil {
		return fmt.Errorf("dbconnect migration email uniqueness preflight failed: %w", err)
	}
	if err = validateUniqueUsernames(db); err != nil {
		return fmt.Errorf("dbconnect migration preflight failed: %w", err)
	}
	if err = dedupeWikiRevisionNumbers(db); err != nil {
		return fmt.Errorf("dbconnect wiki revision dedupe failed: %w", err)
	}
	if err = upgradeImportRunCompositeIndex(db); err != nil {
		return fmt.Errorf("dbconnect course_import_run index upgrade failed: %w", err)
	}
	if err = upgradeCourseTeacherIdentity(db); err != nil {
		return fmt.Errorf("dbconnect course teacher identity upgrade failed: %w", err)
	}
	if err = upgradeCourseAggregation(db); err != nil {
		return fmt.Errorf("dbconnect course aggregation upgrade failed: %w", err)
	}
	if err = upgradeCourseAiSummaryStatusIndex(db); err != nil {
		return fmt.Errorf("dbconnect course_ai_summary status index upgrade failed: %w", err)
	}
	if err = upgradePkAudienceSchema(db); err != nil {
		return fmt.Errorf("dbconnect pk audience schema upgrade failed: %w", err)
	}
	if err = upgradeTopicSolution(db); err != nil {
		return fmt.Errorf("dbconnect topic solution upgrade failed: %w", err)
	}
	if err = upgradePostSolution(db); err != nil {
		return fmt.Errorf("dbconnect post solution upgrade failed: %w", err)
	}
	if err = upgradeTopicAgentCommentPolicy(db); err != nil {
		return fmt.Errorf("dbconnect topic agent comment policy upgrade failed: %w", err)
	}
	if err = upgradePostAgentEventDepth(db); err != nil {
		return err
	}
	if err = upgradeAnonymousProfilePrivacy(db); err != nil {
		return err
	}
	if err = upgradeTopicRepostQuoteSchema(db); err != nil {
		return fmt.Errorf("dbconnect topic repost/quote schema upgrade failed: %w", err)
	}
	if err = db.AutoMigrate(SchemaModels()...); err != nil {
		// 迁移失败必须上层按非零码退出，否则服务会带着残缺 schema 继续启动，
		// 登录/注册等依赖新表的接口在运行期才会报错，故障被发现时已影响线上。
		// 进程管理器会因此把实例标记为启动失败，触发回滚或告警。
		return fmt.Errorf("dbconnect migration err: %w", err)
	}
	if err = db.Exec(ratelimit.Schema + ";" + captchaOpt.Schema + ";" + kvstore.Schema + ";" + feedservice.SessionSchema).Error; err != nil {
		return err
	}
	if err = db.Exec(coordinationDDL).Error; err != nil {
		return err
	}
	if err = academy.Install(db); err != nil {
		return fmt.Errorf("academy migration: %w", err)
	}
	if err = xpmodel.EnsureAppendOnlyGuards(db); err != nil {
		return fmt.Errorf("dbconnect XP append-only guard migration failed: %w", err)
	}
	slog.Info("dbconnect migration end")
	if err = campus.BackfillIdentityReservations(db); err != nil {
		return fmt.Errorf("dbconnect campus identity reservation backfill failed: %w", err)
	}

	return nil
}

// upgradePkAudienceSchema upgrades the original undergraduate-only PK tables
// without changing the shared table layout. Calendar/course/teacher IDs are
// scoped by pk.ScopeID at write time, while external_id keeps the upstream
// value for cross-audience reconciliation. Natural-key dictionaries need a
// table rebuild because PostgreSQL
// AutoMigrate does not replace an existing primary-key constraint. This applies
// to natural-key dictionaries and the audience-scoped relation/projection tables.
func upgradePkAudienceSchema(db *gorm.DB) error {
	// Columns and index cleanup form one upgrade: a failed attempt must not leave
	// the audience column behind and make a retry skip the legacy index removal.
	return db.Transaction(upgradePkAudienceSchemaTx)
}
func upgradePkAudienceSchemaTx(db *gorm.DB) error {
	legacyMajorSchema := db.Migrator().HasTable("pk_major") && !db.Migrator().HasColumn(&pk.MajorEntity{}, "audience")
	legacyFetchLogSchema := db.Migrator().HasTable("pk_fetch_log") && !db.Migrator().HasColumn(&pk.FetchLogEntity{}, "audience")

	dictionaryTables := []struct {
		name    string
		model   any
		columns []string
	}{
		{name: "pk_campus", model: &pk.CampusEntity{}, columns: []string{"campus", "campus_i18n", "calendar_id", "schema_version", "synced_at", "created_at", "updated_at", "deleted_at"}},
		{name: "pk_faculty", model: &pk.FacultyEntity{}, columns: []string{"faculty", "faculty_i18n", "calendar_id", "schema_version", "synced_at", "created_at", "updated_at", "deleted_at"}},
		{name: "pk_language", model: &pk.LanguageEntity{}, columns: []string{"teaching_language", "teaching_language_i18n", "calendar_id", "schema_version", "synced_at", "created_at", "updated_at", "deleted_at"}},
		{name: "pk_assessment", model: &pk.AssessmentEntity{}, columns: []string{"assessment_mode", "assessment_mode_i18n", "calendar_id", "schema_version", "synced_at", "created_at", "updated_at", "deleted_at"}},
		{name: "pk_course_nature", model: &pk.CourseNatureEntity{}, columns: []string{"course_label_id", "course_label_name", "calendar_id", "schema_version", "synced_at", "created_at", "updated_at", "deleted_at"}},
		{name: "pk_course_nature_by_calendar", model: &pk.CourseNatureByCalendarEntity{}, columns: []string{"calendar_id", "course_label_id", "course_label_name", "schema_version", "synced_at", "created_at", "updated_at"}},
		{name: "pk_teacher_timeslot", model: &pk.TeacherTimeslotEntity{}, columns: []string{"calendar_id", "teaching_class_id", "occupy_day", "occupy_section", "teacher_code", "teacher_name", "schema_version", "synced_at"}},
		{name: "pk_major_course", model: &pk.MajorCourseEntity{}, columns: []string{"major_id", "course_id", "schema_version", "synced_at", "created_at", "updated_at"}},
	}
	for _, table := range dictionaryTables {
		if !db.Migrator().HasTable(table.name) || db.Migrator().HasColumn(table.model, "audience") {
			continue
		}
		if err := rebuildPkAudienceDictionary(db, table.name, table.model, table.columns); err != nil {
			return err
		}
	}

	columns := []struct {
		table  string
		model  any
		column string
	}{
		{table: "pk_calendar", model: &pk.CalendarEntity{}, column: "audience"},
		{table: "pk_calendar", model: &pk.CalendarEntity{}, column: "external_id"},
		{table: "pk_course_detail", model: &pk.CourseDetailEntity{}, column: "audience"},
		{table: "pk_course_detail", model: &pk.CourseDetailEntity{}, column: "external_id"},
		{table: "pk_teacher", model: &pk.TeacherEntity{}, column: "audience"},
		{table: "pk_teacher", model: &pk.TeacherEntity{}, column: "external_id"},
		{table: "pk_teacher_timeslot", model: &pk.TeacherTimeslotEntity{}, column: "audience"},
		{table: "pk_fetch_log", model: &pk.FetchLogEntity{}, column: "audience"},
		{table: "pk_major", model: &pk.MajorEntity{}, column: "audience"},
		{table: "pk_major_course", model: &pk.MajorCourseEntity{}, column: "audience"},
	}
	for _, column := range columns {
		if !db.Migrator().HasTable(column.table) || db.Migrator().HasColumn(column.model, column.column) {
			continue
		}
		if err := db.Migrator().AddColumn(column.model, column.column); err != nil {
			return fmt.Errorf("add %s.%s: %w", column.table, column.column, err)
		}
	}

	// These indexes used to enforce an undergraduate-only natural key. Drop
	// them before AutoMigrate recreates the audience-aware definitions.
	for _, index := range []struct {
		model  any
		name   string
		legacy bool
	}{
		{model: &pk.MajorEntity{}, name: "uniq_pk_major_name", legacy: legacyMajorSchema},
		{model: &pk.FetchLogEntity{}, name: "uniq_pk_fetch_log_running_key", legacy: legacyFetchLogSchema},
		{model: &pk.FetchLogEntity{}, name: "idx_pk_fetch_log_running", legacy: legacyFetchLogSchema},
	} {
		if index.legacy && db.Migrator().HasIndex(index.model, index.name) {
			if err := db.Migrator().DropIndex(index.model, index.name); err != nil {
				return fmt.Errorf("drop legacy %s: %w", index.name, err)
			}
		}
	}

	for _, update := range []struct {
		table string
		id    string
	}{
		{table: "pk_calendar", id: "calendar_id"},
		{table: "pk_course_detail", id: "id"},
		{table: "pk_teacher", id: "id"},
	} {
		if !db.Migrator().HasTable(update.table) {
			continue
		}
		if err := db.Table(update.table).Where("external_id = 0").Update("external_id", gorm.Expr(update.id)).Error; err != nil {
			return fmt.Errorf("backfill %s.external_id: %w", update.table, err)
		}
	}
	return nil
}

func rebuildPkAudienceDictionary(db *gorm.DB, tableName string, model any, columns []string) error {
	tempTable := tableName + "__audience_upgrade"
	return db.Transaction(func(tx *gorm.DB) error {
		if tx.Migrator().HasTable(tempTable) {
			if err := tx.Migrator().DropTable(tempTable); err != nil {
				return fmt.Errorf("drop stale %s: %w", tempTable, err)
			}
		}
		// PostgreSQL keep index names at schema scope, so the
		// indexes on the legacy table would collide with the model-driven
		// indexes created on the temporary table. Drop only the legacy
		// indexes; the recreated table will get the same definitions back.
		if err := dropLegacyPkIndexes(tx, tableName, model); err != nil {
			return err
		}
		if err := tx.Table(tempTable).Migrator().CreateTable(model); err != nil {
			return fmt.Errorf("create %s: %w", tempTable, err)
		}
		columnList := strings.Join(columns, ", ")
		query := fmt.Sprintf(
			"INSERT INTO %s (audience, %s) SELECT ?, %s FROM %s",
			tempTable, columnList, columnList, tableName,
		)
		if err := tx.Exec(query, pk.AudienceUndergraduate).Error; err != nil {
			return fmt.Errorf("copy %s: %w", tableName, err)
		}
		if err := tx.Migrator().DropTable(tableName); err != nil {
			return fmt.Errorf("drop %s: %w", tableName, err)
		}
		if err := tx.Exec(fmt.Sprintf("ALTER TABLE %s RENAME TO %s", tempTable, tableName)).Error; err != nil {
			return fmt.Errorf("rename %s to %s: %w", tempTable, tableName, err)
		}
		return nil
	})
}

func dropLegacyPkIndexes(db *gorm.DB, tableName string, model any) error {
	indexes, err := db.Migrator().GetIndexes(model)
	if err != nil {
		return fmt.Errorf("list legacy %s indexes: %w", tableName, err)
	}
	for _, index := range indexes {
		if primary, ok := index.PrimaryKey(); ok && primary {
			continue
		}
		if err := db.Migrator().DropIndex(model, index.Name()); err != nil {
			return fmt.Errorf("drop legacy %s index %s: %w", tableName, index.Name(), err)
		}
	}
	return nil
}

type duplicateUsername struct {
	Username string
	Count    int64
}

type duplicateUserEmail struct {
	Email string
	Count int64
}

// validateUniqueUserEmails fails before AutoMigrate attempts to add the
// partial unique index for non-empty user emails. Empty emails are valid for
// bot/OAuth accounts and are intentionally excluded from the index. Identity
// rows are never rewritten automatically: legacy duplicate non-empty emails
// require an operator to resolve the conflicting accounts before startup.
func validateUniqueUserEmails(db *gorm.DB) error {
	if !db.Migrator().HasTable("users") {
		return nil
	}

	var duplicates []duplicateUserEmail
	if err := db.Table("users").
		Select("email, COUNT(*) AS count").
		Where("email IS NOT NULL AND email <> ?", "").
		Group("email").
		Having("COUNT(*) > 1").
		Order("email ASC").
		Limit(10).
		Scan(&duplicates).Error; err != nil {
		return fmt.Errorf("inspect duplicate user emails: %w", err)
	}
	if len(duplicates) == 0 {
		return nil
	}
	return fmt.Errorf(
		"cannot create uniq_users_email_nonempty: found duplicate non-empty user emails %v; resolve each conflicting account before restarting",
		duplicates,
	)
}

// validateUniqueUsernames fails before AutoMigrate attempts to add the global
// username unique index. Identity rows are never rewritten automatically; an
// operator must resolve blank or duplicate legacy usernames deliberately.
// upgradeImportRunCompositeIndex 升级 course_import_run 的幂等唯一索引（issue #183）：
// 旧版本为 manifest_hash 单列唯一（uniq_course_import_run_manifest），新模型声明
// (kind, manifest_hash) 复合唯一、索引名不变。两个必须显式处理的坑：
//  1. GORM AutoMigrate 按索引名判重，同名旧索引不会被重建——不删旧索引，存量库上
//     同一 manifest 包的 catalog/reviews 两次导入（相同 manifest_hash）会撞旧唯一约束。
//  2. 升级时保留已有 kind 值。
//     必须显式 ALTER TABLE ADD COLUMN（带默认值，保留存量数据）。
func upgradeImportRunCompositeIndex(db *gorm.DB) error {
	if !db.Migrator().HasTable("course_import_run") {
		return nil // 全新库：AutoMigrate 直接建全表 + 复合索引。
	}
	if !db.Migrator().HasColumn(&course.ImportRunEntity{}, "kind") {
		if err := db.Exec("ALTER TABLE course_import_run ADD COLUMN kind VARCHAR(32) NOT NULL DEFAULT 'catalog'").Error; err != nil {
			return fmt.Errorf("add course_import_run.kind column: %w", err)
		}
		slog.Info("dbconnect course_import_run.kind column added (default 'catalog')")
	}
	if db.Migrator().HasIndex(&course.ImportRunEntity{}, "uniq_course_import_run_manifest") {
		if err := db.Migrator().DropIndex(&course.ImportRunEntity{}, "uniq_course_import_run_manifest"); err != nil {
			return fmt.Errorf("drop legacy course_import_run unique index: %w", err)
		}
		slog.Info("dbconnect course_import_run legacy unique index dropped, will be recreated as (kind, manifest_hash)")
	}
	return nil
}

// upgradeTopicAgentCommentPolicy 为存量库补 topics.agent_comment_disabled 列
// （管理端「Agent 评论策略」按主题禁止 Agent 评论）。全新库由 AutoMigrate 建列；
// 存量库显式 ALTER TABLE，保留已有设置。
// 默认 false（允许 Agent 评论），存量行语义不变。
func upgradeTopicAgentCommentPolicy(db *gorm.DB) error {
	if !db.Migrator().HasTable(&topics.Entity{}) {
		return nil
	}
	if db.Migrator().HasColumn(&topics.Entity{}, "agent_comment_disabled") {
		return nil
	}
	if err := db.Exec("ALTER TABLE topics ADD COLUMN agent_comment_disabled BOOLEAN NOT NULL DEFAULT FALSE").Error; err != nil {
		return fmt.Errorf("add topics.agent_comment_disabled column: %w", err)
	}
	slog.Info("dbconnect topics.agent_comment_disabled column added (default false)")
	return nil
}

// Add the preference without rebuilding the retained persona table.
// Existing personas keep their public history until the owner explicitly hides it.
func upgradeAnonymousProfilePrivacy(db *gorm.DB) error {
	if !db.Migrator().HasTable(&identity.Persona{}) || db.Migrator().HasColumn(&identity.Persona{}, "show_content") {
		return nil
	}
	if err := db.Exec("ALTER TABLE anonymous_personas ADD COLUMN show_content BOOLEAN NOT NULL DEFAULT TRUE").Error; err != nil {
		return fmt.Errorf("add anonymous_personas.show_content: %w", err)
	}
	return nil
}

// upgradeTopicRepostQuoteSchema adds repost_count and quote_topic_id to topics
// and reposted_at to topic_user_action via explicit ALTER TABLE before
// AutoMigrate to preserve existing rows. Indexes (idx_topics_quote_topic, idx_tua_user_repost) are created
// immediately afterward by AutoMigrate on both fresh and upgraded schemas.
func upgradeTopicRepostQuoteSchema(db *gorm.DB) error {
	if db.Migrator().HasTable(&topics.Entity{}) {
		if !db.Migrator().HasColumn(&topics.Entity{}, "repost_count") {
			if err := db.Exec("ALTER TABLE topics ADD COLUMN repost_count BIGINT NOT NULL DEFAULT 0").Error; err != nil {
				return fmt.Errorf("add topics.repost_count column: %w", err)
			}
			slog.Info("dbconnect topics.repost_count column added (default 0)")
		}
		if !db.Migrator().HasColumn(&topics.Entity{}, "quote_topic_id") {
			if err := db.Exec("ALTER TABLE topics ADD COLUMN quote_topic_id BIGINT NOT NULL DEFAULT 0").Error; err != nil {
				return fmt.Errorf("add topics.quote_topic_id column: %w", err)
			}
			slog.Info("dbconnect topics.quote_topic_id column added (default 0)")
		}
	}
	if db.Migrator().HasTable(&topicUserAction.Entity{}) {
		if !db.Migrator().HasColumn(&topicUserAction.Entity{}, "reposted_at") {
			columnType := "TIMESTAMPTZ"
			if err := db.Exec("ALTER TABLE topic_user_action ADD COLUMN reposted_at " + columnType + " NULL").Error; err != nil {
				return fmt.Errorf("add topic_user_action.reposted_at column: %w", err)
			}
			slog.Info("dbconnect topic_user_action.reposted_at column added")
		}
	}
	return nil
}

// upgradeCourseTeacherIdentity 把 course 身份从「一门课一个 primary_code」
// 升级为「(primary_code, teacher_id) 复合身份」（issue #326）：
//  1. teacher_id 列：存量库显式 ALTER TABLE ADD COLUMN（NOT NULL DEFAULT 0，
//     0 = 无教师哨兵值），保留存量数据。
//  2. 唯一索引 uniq_course_primary_code（单列）→ uniq_course_code_teacher
//     (primary_code, teacher_id) 复合：GORM AutoMigrate 按索引名判重，
//     同名旧索引不会被重建，必须先显式 DropIndex 旧索引。
func upgradeCourseTeacherIdentity(db *gorm.DB) error {
	if !db.Migrator().HasTable(courseTableName) {
		return nil // 全新库：AutoMigrate 直接建全表 + 复合索引。
	}
	if !db.Migrator().HasColumn(&course.Entity{}, "teacher_id") {
		// 带默认值 0（无教师）的 NOT NULL 列：存量行回填 0，符合新模型。
		if err := db.Exec("ALTER TABLE course ADD COLUMN teacher_id BIGINT NOT NULL DEFAULT 0").Error; err != nil {
			return fmt.Errorf("add course.teacher_id column: %w", err)
		}
		slog.Info("dbconnect course.teacher_id column added (default 0)")
		// 回填身份教师：存量库从 offering 教师关联取每门课的首位教师
		// （id 最小可见 offering 的 id 最小 instructor），与物化/导入的
		// "教学班首位教师"语义一致；无 offering 或教师关联的课程保持 0。
		// 旧模型 primary_code 单列唯一 → 每 code 只有一行，回填不会造成
		// (code, teacher_id) 复合唯一冲突。
		if err := backfillCourseTeacherIdentity(db); err != nil {
			return fmt.Errorf("backfill course.teacher_id: %w", err)
		}
	}
	if db.Migrator().HasIndex(&course.Entity{}, "uniq_course_primary_code") {
		if err := db.Migrator().DropIndex(&course.Entity{}, "uniq_course_primary_code"); err != nil {
			return fmt.Errorf("drop legacy course primary_code unique index: %w", err)
		}
		slog.Info("dbconnect course legacy unique index dropped, will be recreated as (primary_code, teacher_id)")
	}
	return nil
}

// upgradeCourseAiSummaryStatusIndex 删除 course_ai_summary.status 列的冗余索引
// （#342/#343 review）：status 低基数（2 值）且查询全部按 course_id 主键访问。
// 只移除模型上的 index tag 不够——GORM AutoMigrate 按索引名判重，不会删除模型
// 上已不再声明的索引；存量库（#342 合入时建出了 idx_course_ai_summary_status）
// 必须显式 DropIndex，全新库无此索引直接跳过。
func upgradeCourseAiSummaryStatusIndex(db *gorm.DB) error {
	if !db.Migrator().HasTable("course_ai_summary") {
		return nil // 全新库：AutoMigrate 按新模型建表（无 status 索引）。
	}
	if db.Migrator().HasIndex(&course.CourseAiSummaryEntity{}, "idx_course_ai_summary_status") {
		if err := db.Migrator().DropIndex(&course.CourseAiSummaryEntity{}, "idx_course_ai_summary_status"); err != nil {
			return fmt.Errorf("drop legacy course_ai_summary status index: %w", err)
		}
		slog.Info("dbconnect course_ai_summary legacy status index dropped")
	}
	return nil
}

// upgradeCourseAggregation 为课评聚合新增列（Blueprint 课评聚合 Phase 1）：
//   - course.review_scope / course.team_key：三档课评范围（teacher/team/course）与团队键；
//   - course_offering.teaching_class_id：教学班持久关联（offering 权威写入源 = PK 物化链）；
//   - course_instructor.teacher_code：教师身份主锚（替代仅有 (name, department) 自然键）。
//
// 存量库显式 ALTER TABLE ADD COLUMN（带默认值），保留已有值。
// 回填（一次性，双方言）：
//   - offering.teaching_class_id ← course_source_ref.external_id 首段（"{class_id}-{course_ext}"，
//     EntityTypeOffering；other-* 虚拟班非数字首段保持 0）；
//   - instructor.teacher_code ← course_source_ref.external_id（EntityTypeInstructor；
//     syn-{id} 合成工号原样保留，作为稳定身份键）。
func upgradeCourseAggregation(db *gorm.DB) error {
	if !db.Migrator().HasTable(courseTableName) {
		return nil // 全新库：AutoMigrate 直接建全表 + 索引。
	}
	if !db.Migrator().HasColumn(&course.Entity{}, "review_scope") {
		if err := db.Exec("ALTER TABLE course ADD COLUMN review_scope VARCHAR(16) NOT NULL DEFAULT 'teacher'").Error; err != nil {
			return fmt.Errorf("add course.review_scope column: %w", err)
		}
		slog.Info("dbconnect course.review_scope column added (default 'teacher')")
	}
	if !db.Migrator().HasColumn(&course.Entity{}, "team_key") {
		if err := db.Exec("ALTER TABLE course ADD COLUMN team_key VARCHAR(64) NOT NULL DEFAULT ''").Error; err != nil {
			return fmt.Errorf("add course.team_key column: %w", err)
		}
		slog.Info("dbconnect course.team_key column added (default '')")
	}
	if db.Migrator().HasTable(&course.OfferingEntity{}) {
		if !db.Migrator().HasColumn(&course.OfferingEntity{}, "teaching_class_id") {
			if err := db.Exec("ALTER TABLE course_offering ADD COLUMN teaching_class_id BIGINT NOT NULL DEFAULT 0").Error; err != nil {
				return fmt.Errorf("add course_offering.teaching_class_id column: %w", err)
			}
			slog.Info("dbconnect course_offering.teaching_class_id column added (default 0)")
		}
		if err := backfillOfferingTeachingClass(db); err != nil {
			return fmt.Errorf("backfill course_offering.teaching_class_id: %w", err)
		}
	}
	if db.Migrator().HasTable(&course.InstructorEntity{}) {
		if !db.Migrator().HasColumn(&course.InstructorEntity{}, "teacher_code") {
			if err := db.Exec("ALTER TABLE course_instructor ADD COLUMN teacher_code VARCHAR(64) NOT NULL DEFAULT ''").Error; err != nil {
				return fmt.Errorf("add course_instructor.teacher_code column: %w", err)
			}
			slog.Info("dbconnect course_instructor.teacher_code column added (default '')")
		}
		if err := backfillInstructorTeacherCode(db); err != nil {
			return fmt.Errorf("backfill course_instructor.teacher_code: %w", err)
		}
	}
	return nil
}

// backfillOfferingTeachingClass 从 course_source_ref 回填 offering.teaching_class_id：
// external_id 格式 "{class_id}-{course_ext}"（converter 生成），首段即一系统教学班 id。
// other-* 虚拟班（非数字首段）与无 source_ref 的 offering 保持 0。
func backfillOfferingTeachingClass(db *gorm.DB) error {
	if !db.Migrator().HasTable("course_source_ref") {
		return nil
	}
	type refRow struct {
		Id         uint64 `gorm:"primaryKey"`
		ExternalId string
		LocalId    uint64
	}
	var rows []refRow
	backfilled := 0
	// 分批处理（review nit：整表全量读入内存后逐行 UPDATE → FindInBatches 分批，
	// 课程域量级上涨时不占峰值内存）。refRow 必须声明主键: GORM FindInBatches
	// 在批次打满后按主键 keyset 分页, 无主键结构体报 ErrPrimaryKeyRequired
	// （真实库 course_source_ref 行数 > 批大小 500 时触发, dev 部署事故根因）。
	if err := db.Table("course_source_ref").
		Select("id, external_id, local_id").
		Where("entity_type = ?", course.EntityTypeOffering).
		Where("external_id <> ''").
		Order("id ASC").
		FindInBatches(&rows, 500, func(tx *gorm.DB, batch int) error {
			for _, r := range rows {
				classID, ok := parseTeachingClassID(r.ExternalId)
				if !ok {
					continue
				}
				res := tx.Table("course_offering").
					Where("id = ? AND teaching_class_id = 0", r.LocalId).
					Update("teaching_class_id", classID)
				if res.Error != nil {
					return res.Error
				}
				if res.RowsAffected > 0 {
					backfilled++
				}
			}
			return nil
		}).Error; err != nil {
		return err
	}
	if backfilled > 0 {
		slog.Info("dbconnect course_offering.teaching_class_id backfilled from source_ref", "offerings", backfilled)
	}
	return nil
}

// parseTeachingClassID 从 offering external_id（"{class_id}-{course_ext}"）解析教学班 id；
// 非数字首段（如 other-* 虚拟班）返回 false。
func parseTeachingClassID(externalID string) (uint64, bool) {
	head, _, _ := strings.Cut(externalID, "-")
	id, err := strconv.ParseUint(strings.TrimSpace(head), 10, 64)
	if err != nil || id == 0 {
		return 0, false
	}
	return id, true
}

// backfillInstructorTeacherCode 从 course_source_ref 回填 course_instructor.teacher_code：
// instructor 的 external id 即 teacherCode（或合成 "syn-{teacher_id}"，原样保留作稳定身份键）。
func backfillInstructorTeacherCode(db *gorm.DB) error {
	if !db.Migrator().HasTable("course_source_ref") {
		return nil
	}
	type refRow struct {
		Id         uint64 `gorm:"primaryKey"`
		ExternalId string
		LocalId    uint64
	}
	var rows []refRow
	backfilled := 0
	// 同 backfillOfferingTeachingClass: FindInBatches keyset 分页要求 dest 声明主键。
	if err := db.Table("course_source_ref").
		Select("id, external_id, local_id").
		Where("entity_type = ?", course.EntityTypeInstructor).
		Where("external_id <> ''").
		Order("id ASC").
		FindInBatches(&rows, 500, func(tx *gorm.DB, batch int) error {
			for _, r := range rows {
				code := strings.TrimSpace(r.ExternalId)
				if code == "" {
					continue
				}
				res := tx.Table("course_instructor").
					Where("id = ? AND teacher_code = ''", r.LocalId).
					Update("teacher_code", code)
				if res.Error != nil {
					return res.Error
				}
				if res.RowsAffected > 0 {
					backfilled++
				}
			}
			return nil
		}).Error; err != nil {
		return err
	}
	if backfilled > 0 {
		slog.Info("dbconnect course_instructor.teacher_code backfilled from source_ref", "instructors", backfilled)
	}
	return nil
}

func backfillCourseTeacherIdentity(db *gorm.DB) error {
	if !db.Migrator().HasTable("course_offering") || !db.Migrator().HasTable("course_offering_instructor") {
		return nil // 全新库/无课程域：AutoMigrate 随后建表，无需回填。
	}
	type offeringTeacher struct {
		CourseId     uint64
		OfferingId   uint64
		InstructorId uint64
	}
	var rows []offeringTeacher
	if err := db.Table("course_offering o").
		Select("o.course_id, o.id AS offering_id, oi.instructor_id").
		Joins("JOIN course_offering_instructor oi ON oi.offering_id = o.id").
		Where("o.deleted_at IS NULL").
		Order("o.course_id ASC, o.id ASC, oi.instructor_id ASC").
		Scan(&rows).Error; err != nil {
		return err
	}
	seen := make(map[uint64]struct{}, len(rows))
	for _, r := range rows {
		if _, ok := seen[r.CourseId]; ok {
			continue
		}
		seen[r.CourseId] = struct{}{}
		if err := db.Table(courseTableName).
			Where("id = ? AND teacher_id = 0", r.CourseId).
			Update("teacher_id", r.InstructorId).Error; err != nil {
			return err
		}
	}
	if len(seen) > 0 {
		slog.Info("dbconnect course.teacher_id backfilled from offering instructors", "courses", len(seen))
	}
	return nil
}

func validateUniqueUsernames(db *gorm.DB) error {
	if !db.Migrator().HasTable("users") {
		return nil
	}

	var blankCount int64
	if err := db.Table("users").Where("username = ?", "").Count(&blankCount).Error; err != nil {
		return fmt.Errorf("inspect blank usernames: %w", err)
	}
	var duplicates []duplicateUsername
	if err := db.Table("users").
		Select("username, COUNT(*) AS count").
		Where("username <> ?", "").
		Group("username").
		Having("COUNT(*) > 1").
		Limit(10).
		Scan(&duplicates).Error; err != nil {
		return fmt.Errorf("inspect duplicate usernames: %w", err)
	}
	if blankCount == 0 && len(duplicates) == 0 {
		return nil
	}
	return fmt.Errorf(
		"cannot create uniq_users_username: found %d blank username row(s) and duplicate usernames %v; assign every user a non-empty globally unique username before restarting",
		blankCount,
		duplicates,
	)
}

// SchemaModels 返回主库（db.default）的全部迁移模型。
// 迁移与 PostgreSQL 兼容性测试共用同一份清单，避免两处维护漂移。
func SchemaModels() []any {
	return append(feed.Models(), []any{
		&identity.Persona{}, &identity.Binding{}, &identity.Quota{}, &identity.Batch{}, &identity.RevealAudit{},
		&badges.Entity{},
		&decoration.Definition{}, &decoration.Entitlement{}, &decoration.Equipment{}, &decoration.Audit{},
		&sticker.Entity{},
		&sticker.LibraryOwner{},
		&sticker.LibraryEntry{},
		&sticker.Alias{}, &sticker.OfficialPack{},
		&sticker.MarketTopic{}, &sticker.MarketPack{}, &sticker.MarketItem{}, &sticker.PackSubscription{},
		&campus.Binding{},
		&campus.IdentityReservation{},
		&course.Entity{},
		&course.AliasEntity{},
		&course.TermEntity{},
		&course.OfferingEntity{},
		&course.InstructorEntity{},
		&course.OfferingInstructorEntity{},
		&course.ImportRunEntity{},
		&course.SourceRefEntity{},
		&course.ReviewEntity{},
		&course.HelpfulEntity{},
		&course.DislikeEntity{},
		&course.CourseStatsEntity{},
		&course.OfferingStatsEntity{},
		&course.CourseAiSummaryEntity{},
		&course.CourseUserActionEntity{},
		&course.RelationEntity{},
		// PK 排课数据域（Issue #187 / #186）：13 表。
		&pk.CalendarEntity{},
		&pk.CampusEntity{},
		&pk.FacultyEntity{},
		&pk.LanguageEntity{},
		&pk.AssessmentEntity{},
		&pk.CourseNatureEntity{},
		&pk.CourseNatureByCalendarEntity{},
		&pk.MajorEntity{},
		&pk.MajorCourseEntity{},
		&pk.CourseDetailEntity{},
		&pk.TeacherEntity{},
		&pk.TeacherTimeslotEntity{},
		&pk.FetchLogEntity{},
		&pk.SettingEntity{},
		&pk.ScheduleSnapshotEntity{},
		&pk.PlanSyncOwner{},
		&pk.PlanItem{},
		&eventNotification.Entity{},
		&filedata.Entity{},
		&fileUsage.Entity{},
		&moderationLog.Entity{},
		&moderationDecision.Entity{},
		&moderationAppeals.Entity{},
		&migrationMapping.Entity{},
		&moderators.Entity{},
		&optRecord.Entity{},
		&pageConfig.Entity{},
		&pointsRecord.Entity{},
		&reports.Entity{},
		&agents.Entity{},
		&agentEvents.ReplayState{}, &agentEvents.Publication{}, &agentEvents.Intent{}, &agentEvents.Entity{}, &agentWrites.Entry{}, &agentWebhook.Delivery{}, &agentWebhook.Attempt{},
		&topics.Entity{},
		&posts.Entity{},
		&postRevisions.Entity{},
		&pushDevice.Entity{},
		&pushSubscription.Entity{},
		&category.Entity{},
		&topicCategoryIndex.Entity{},
		&topicUserAction.Entity{},
		&postUserAction.Entity{},
		&wikiNamespaces.Entity{},
		&wikiNamespaceEditors.Entity{},
		&wikiPages.Entity{},
		&wikiPageRevisions.Entity{},
		&wikiSyncRuns.Entity{},
		&topicUserStat.Entity{},
		&topicUserStat.RankParticipant{},
		&contentDeleteEvent.Entity{},
		&role.Entity{},
		&networkAccessLog.Entity{},
		&rolePermissionRs.Entity{},
		&taskQueue.Entity{},
		&userFollow.Entity{},
		&users.PrivateNoteEntity{},
		&users.BlockEntity{},
		&users.PrivacySettingsEntity{},
		&userBadges.Entity{},
		&oidcAuthRequests.Entity{},
		&oidcAccessTokens.Entity{},
		&userOAuth.Entity{},
		&userPoints.Entity{},
		&xpmodel.Balance{},
		&xpmodel.Entry{},
		&xpmodel.RuleSet{},
		&xpmodel.RulePublicationLock{},
		&xpmodel.RewardRule{},
		&xpmodel.DailyUsage{},
		&xpmodel.DailyRuleUsage{},
		&userSessions.Entity{},
		&userPasskeys.CredentialEntity{},
		&userPasskeys.ChallengeEntity{},
		&userTotp.Entity{},
		&userTotpRecoveryCodes.Entity{},
		&userTotpChallenges.Entity{},
		&users.EntityComplete{},
		&userStatistics.Entity{},
		&imConversations.Entity{},
		&imUserChatConfigs.Entity{},
		&messages.Entity{},
		&dailyStats.Entity{},
		&userActivities.Entity{},
		// 站内信域（issue #770）：Message → Message Version → Campaign →
		// Campaign Run → Delivery → Claim，另含弹窗频控表。清单与
		// inboxmail.AllModels() 保持一致（模型测试用后者迁移）。
		&inboxmail.MessageEntity{},
		&inboxmail.MessageVersionEntity{},
		&inboxmail.CampaignEntity{},
		&inboxmail.CampaignAttachmentEntity{},
		&inboxmail.CampaignRunEntity{},
		&inboxmail.DeliveryEntity{},
		&inboxmail.ClaimEntity{},
		&inboxmail.PopupImpressionEntity{},
	}...)
}

const courseTableName = "course"

// dedupeWikiRevisionNumbers 在 AutoMigrate 创建 uniq_wiki_rev_page_no 唯一索引前，
// 清理存量 wiki_page_revisions 中 (page_id, revision_no) 重复的行（旧版并发写入
// 或回滚残留可能产生同号修订；唯一索引不区分 deleted_at，软删行同样占用索引槽，
// 因此对全部行含软删去重）。每组保留 id 最大（最新写入）的一行，其余物理删除。
func dedupeWikiRevisionNumbers(db *gorm.DB) error {
	if !db.Migrator().HasTable("wiki_page_revisions") {
		return nil
	}
	var dups []struct {
		PageId     uint64
		RevisionNo int
		Cnt        int64
	}
	if err := db.Table("wiki_page_revisions").Unscoped().
		Select("page_id, revision_no, COUNT(*) AS cnt").
		Group("page_id, revision_no").
		Having("COUNT(*) > 1").
		Scan(&dups).Error; err != nil {
		return fmt.Errorf("inspect duplicate wiki revisions: %w", err)
	}
	if len(dups) == 0 {
		return nil
	}
	slog.Warn("migration: found duplicate wiki revision numbers", "groups", len(dups))
	for _, d := range dups {
		var keepID uint64
		if err := db.Table("wiki_page_revisions").Unscoped().
			Where("page_id = ?", d.PageId).
			Where("revision_no = ?", d.RevisionNo).
			Order("id DESC").
			Limit(1).
			Pluck("id", &keepID).Error; err != nil {
			return fmt.Errorf("find keep wiki revision: %w", err)
		}
		// Unscoped + Delete = 物理删除：软删行仍占用唯一索引，必须真正删除。
		if err := db.Table("wiki_page_revisions").Unscoped().
			Where("page_id = ?", d.PageId).
			Where("revision_no = ?", d.RevisionNo).
			Where("id <> ?", keepID).
			Delete(&wikiPageRevisions.Entity{}).Error; err != nil {
			return fmt.Errorf("dedupe wiki revisions (page=%d rev=%d): %w", d.PageId, d.RevisionNo, err)
		}
	}
	slog.Info("migration: wiki revision dedupe done", "groups", len(dups))
	return nil
}

// Preserve legacy PostgreSQL rows when adding immutable Agent causal metadata.
func upgradePostAgentEventDepth(db *gorm.DB) error {
	if !db.Migrator().HasTable(&posts.Entity{}) || db.Migrator().HasColumn(&posts.Entity{}, "agent_event_depth") {
		return nil
	}
	return db.Exec("ALTER TABLE posts ADD COLUMN agent_event_depth INTEGER NOT NULL DEFAULT 0").Error
}

// Add the per-floor solution flag before AutoMigrate creates its partial index.
// The earlier topic-level solved flag has no floor to point at, so any legacy
// solved topics return to unsolved. Both statements share one transaction so a
// failed reset cannot leave the column behind and let a retry skip it.
func upgradePostSolution(db *gorm.DB) error {
	if !db.Migrator().HasTable(&posts.Entity{}) || db.Migrator().HasColumn(&posts.Entity{}, "is_solution") {
		return nil
	}
	return db.Transaction(func(tx *gorm.DB) error {
		if err := tx.Exec("ALTER TABLE posts ADD COLUMN is_solution BOOLEAN NOT NULL DEFAULT FALSE").Error; err != nil {
			return err
		}
		if tx.Migrator().HasTable(&topics.Entity{}) && tx.Migrator().HasColumn(&topics.Entity{}, "solved") {
			return tx.Exec("UPDATE topics SET solved = FALSE WHERE solved = TRUE").Error
		}
		return nil
	})
}

// Add the column before AutoMigrate creates the solution list index. Existing
// topics remain unsolved without a table rebuild or a data backfill.
func upgradeTopicSolution(db *gorm.DB) error {
	if !db.Migrator().HasTable(&topics.Entity{}) || db.Migrator().HasColumn(&topics.Entity{}, "solved") {
		return nil
	}
	return db.Exec("ALTER TABLE topics ADD COLUMN solved BOOLEAN NOT NULL DEFAULT FALSE").Error
}
