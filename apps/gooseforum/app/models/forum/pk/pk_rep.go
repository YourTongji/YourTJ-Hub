package pk

import (
	"errors"
	"fmt"
	"time"

	db "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

// ErrFetchLogLeaseLost 表示 worker 已不再持有 fetchlog 租约，不能继续写入同步状态或数据。
var ErrFetchLogLeaseLost = errors.New("pk: fetch log lease lost")

// ---- 学期/日志 ----

// GetCalendarIdByI18n 按学期标记（如 "2025-2026-1"）反查一系统 calendarId。
func GetCalendarIdByI18n(i18n string) (uint64, bool) {
	return GetCalendarIdByAudienceI18n(AudienceUndergraduate, i18n)
}

// GetCalendarIdByAudienceI18n 按受众反查上游 calendar id，并返回外部 id。
func GetCalendarIdByAudienceI18n(audience Audience, i18n string) (uint64, bool) {
	var entity CalendarEntity
	err := calendarBuilder().Where("audience = ? AND calendar_id_i18n = ?", audience, i18n).First(&entity).Error
	if err != nil || entity.CalendarId == 0 {
		return 0, false
	}
	return ExternalID(audience, entity.CalendarId), true
}

// GetCalendarByID 按 calendarId 返回学期实体（P13 学期 → course_term 映射用）。
func GetCalendarByID(id uint64) (CalendarEntity, error) {
	return GetCalendarByAudienceID(AudienceUndergraduate, id)
}

// GetCalendarByAudienceID 按受众和上游 calendar id 返回学期实体。
func GetCalendarByAudienceID(audience Audience, id uint64) (CalendarEntity, error) {
	var entity CalendarEntity
	err := calendarBuilder().Where("audience = ? AND calendar_id = ?", audience, ScopeID(audience, id)).First(&entity).Error
	return entity, err
}

// GetCalendarByIDTx 事务内按 calendarId 返回学期实体（P13 学期 → course_term 映射用）。
// 物化链在事务中解析 term 时必须使用本函数：全局句柄在 PostgreSQL 单连接池下会与事务
// 互相等待（死锁）。
func GetCalendarByIDTx(tx *gorm.DB, id uint64) (CalendarEntity, error) {
	return GetCalendarByAudienceIDTx(tx, AudienceUndergraduate, id)
}

// GetCalendarByAudienceIDTx 事务内按受众和上游 calendar id 返回学期实体。
func GetCalendarByAudienceIDTx(tx *gorm.DB, audience Audience, id uint64) (CalendarEntity, error) {
	var entity CalendarEntity
	err := tx.Table(calendarTableName).Where("audience = ? AND calendar_id = ?", audience, ScopeID(audience, id)).First(&entity).Error
	return entity, err
}

// LatestFetchLogByCalendar 返回某学期最近一次同步日志（按 id 倒序取最新）。
func LatestFetchLogByCalendar(calendarId uint64) (FetchLogEntity, bool) {
	return LatestFetchLogByAudienceCalendar(AudienceUndergraduate, calendarId)
}

func LatestFetchLogByAudienceCalendar(audience Audience, calendarId uint64) (FetchLogEntity, bool) {
	var entity FetchLogEntity
	err := fetchLogBuilder().Where("audience = ? AND calendar_id = ?", audience, ScopeID(audience, calendarId)).Order("id DESC").First(&entity).Error
	if err != nil {
		return FetchLogEntity{}, false
	}
	return entity, true
}

// CreateFetchLog 新建同步日志（running 初始态），返回带主键的实体。
// 新建即占用 running_key 唯一索引（running_key=calendar_id），兜底「两进程同时读不到 running、
// 各自 Create」的 TOCTOU 竞态（见 FetchLogEntity 注释）。
func CreateFetchLog(calendarId uint64) (*FetchLogEntity, error) {
	return CreateFetchLogForAudience(AudienceUndergraduate, calendarId)
}

// CreateFetchLogForAudience 为指定受众创建同步日志，日志和 running key 与本科隔离。
func CreateFetchLogForAudience(audience Audience, calendarId uint64) (*FetchLogEntity, error) {
	if !audience.Valid() || !ValidExternalID(calendarId) {
		return nil, fmt.Errorf("invalid audience or calendar ID")
	}
	now := time.Now()
	scopedCalendarId := ScopeID(audience, calendarId)
	entity := &FetchLogEntity{
		Audience:      string(audience),
		CalendarId:    scopedCalendarId,
		RunningKey:    &scopedCalendarId,
		Status:        FetchStatusRunning,
		StartedAt:     &now,
		SchemaVersion: PKDataSchemaVersion,
		SyncedAt:      &now,
	}
	if err := fetchLogBuilder().Create(entity).Error; err != nil {
		return nil, fmt.Errorf("pk: create fetch log: %w", err)
	}
	return entity, nil
}

// SaveFetchLog 用当前 lease_version 围栏更新同步日志游标/状态。失效 worker 的更新必须失败，
// 以免在新的 owner 已接管后覆盖其游标或终态。
// running_key 由 status 派生：running 时置 calendar_id，其余（completed/failed）置 NULL——
// 调用方不可能写出行与 running_key 不一致的脏状态。
func SaveFetchLog(entity *FetchLogEntity) error {
	return SaveFetchLogTx(db.Connect(), entity)
}

func SaveFetchLogTx(tx *gorm.DB, entity *FetchLogEntity) error {
	if entity.Status == FetchStatusRunning {
		entity.RunningKey = &entity.CalendarId
		now := time.Now()
		entity.StartedAt = &now
	} else {
		entity.RunningKey = nil
	}
	res := tx.Model(&FetchLogEntity{}).Where("id = ? AND lease_version = ? AND status = ?", entity.Id, entity.LeaseVersion, FetchStatusRunning).Select(
		"stage", "status", "total_pages", "last_committed_page", "rows_written", "error_msg", "started_at", "finished_at", "running_key", "updated_at",
	).Updates(entity)
	if res.Error != nil {
		return fmt.Errorf("pk: save fetch log: %w", res.Error)
	}
	if res.RowsAffected != 1 {
		return ErrFetchLogLeaseLost
	}
	return nil
}

// RenewFetchLogLeaseTx 在同步数据变更的同一事务中续租。若已有新 owner 接管，更新不匹配且
// 当前事务会回滚，避免旧 worker 在失效后继续删除或写入数据。
func RenewFetchLogLeaseTx(tx *gorm.DB, entity *FetchLogEntity) error {
	now := time.Now()
	res := tx.Model(&FetchLogEntity{}).
		Where("id = ? AND lease_version = ? AND status = ?", entity.Id, entity.LeaseVersion, FetchStatusRunning).
		Updates(map[string]any{"started_at": now, "updated_at": now})
	if res.Error != nil {
		return fmt.Errorf("pk: renew fetch log lease: %w", res.Error)
	}
	if res.RowsAffected != 1 {
		return ErrFetchLogLeaseLost
	}
	entity.StartedAt = &now
	return nil
}

// ClaimFetchLog 原子认领一条可续跑日志：仅当其当前状态等于 expectedStatus 且 lease_version 等于
// expectedVersion 时，将其置为 running、刷新 started_at 并把 lease_version 加 1。返回是否认领成功
// （RowsAffected==1）。
//
// 用于消除「两进程同时读到同一条 stale-running / failed 日志并都续跑」的 double-delete 竞态
// （review HIGH「唯一/租约」的租约部分）。lease_version 是单调递增的精确 CAS/lease token：赢家把
// 它递增，并发者用旧 version 重试时 WHERE lease_version=<旧值> 不再匹配，RowsAffected==0，故只有
// 一个成功。不用 started_at 时间戳做 token——不同方言时间精度不一致，可能两进程读到同一值导致
// CAS 失效（review P1）。对 failed 也传当前 version：状态转换 failed→running 本身可串行化，
// 加上 version 匹配更精确。
func ClaimFetchLog(id uint64, expectedStatus string, expectedVersion int) (bool, error) {
	now := time.Now()
	res := fetchLogBuilder().
		Where("id = ? AND status = ? AND lease_version = ?", id, expectedStatus, expectedVersion).
		Updates(map[string]any{
			"status":        FetchStatusRunning,
			"lease_version": gorm.Expr("lease_version + 1"),
			"started_at":    now,
			"running_key":   gorm.Expr("calendar_id"), // 认领后即 running：占用 running 唯一索引。
		})
	if res.Error != nil {
		return false, fmt.Errorf("pk: claim fetch log: %w", res.Error)
	}
	return res.RowsAffected == 1, nil
}

// CleanupOldFetchLogs 清理 30 天未活动的同步日志。续跑复用旧行，因此
// 创建、最近启动（含续租）及完成时间都必须在保留窗口之外。
// 必须 Unscoped 物理删除：FetchLogEntity 带 gorm.DeletedAt，普通 Delete 是软删，
// stale running 行软删后仍占用 running_key 唯一索引（uniq_pk_fetch_log_running_key），
// 后续同 calendar 的 CreateFetchLog 会唯一冲突（与 DeleteCalendarDataTx 硬删理由一致）。
func CleanupOldFetchLogs() error {
	cutoff := time.Now().Add(-30 * 24 * time.Hour)
	if err := fetchLogBuilder().Unscoped().
		Where("created_at < ? AND (started_at IS NULL OR started_at < ?) AND (finished_at IS NULL OR finished_at < ?)", cutoff, cutoff, cutoff).
		Delete(&FetchLogEntity{}).Error; err != nil {
		return fmt.Errorf("pk: cleanup fetch logs: %w", err)
	}
	return nil
}

// ---- 批量删除 ----

// DeleteCalendarDataTx 事务内按学期清空排课数据：先按教学班 id 分块删除关联，
// 再删课程/学期/课程性质快照。幂等全量重写（每次同步删除后重插，避免残留陈旧数据）。
// 全部硬删除：软删行仍占据主键，后续 upsert 冲突会导致"更新了不可见的行"。
// 注意：必须用 tx 查询教学班 id，避免在事务内走独立连接造成连接池死锁。
func DeleteCalendarDataTx(tx *gorm.DB, calendarId uint64) error {
	return DeleteCalendarDataForAudienceTx(tx, AudienceUndergraduate, calendarId)
}

// DeleteCalendarDataForAudienceTx 只删除指定受众/学期的整组 PK 快照。
func DeleteCalendarDataForAudienceTx(tx *gorm.DB, audience Audience, calendarId uint64) error {
	scopedCalendarId := ScopeID(audience, calendarId)
	if err := tx.Unscoped().Where("audience = ? AND calendar_id = ?", audience, scopedCalendarId).Delete(&TeacherTimeslotEntity{}).Error; err != nil {
		return fmt.Errorf("pk: delete timeslots: %w", err)
	}
	var classIds []uint64
	if err := tx.Table(courseDetailTableName).Where("audience = ? AND calendar_id = ?", audience, scopedCalendarId).Pluck("id", &classIds).Error; err != nil {
		return fmt.Errorf("pk: list course detail ids: %w", err)
	}
	const chunkSize = 80
	for i := 0; i < len(classIds); i += chunkSize {
		end := i + chunkSize
		if end > len(classIds) {
			end = len(classIds)
		}
		chunk := classIds[i:end]
		if err := tx.Unscoped().Where("audience = ? AND teaching_class_id IN ?", audience, chunk).Delete(&TeacherEntity{}).Error; err != nil {
			return fmt.Errorf("pk: delete teachers: %w", err)
		}
		if err := tx.Unscoped().Where("audience = ? AND course_id IN ?", audience, chunk).Delete(&MajorCourseEntity{}).Error; err != nil {
			return fmt.Errorf("pk: delete major courses: %w", err)
		}
	}
	if err := tx.Unscoped().Where("audience = ? AND calendar_id = ?", audience, scopedCalendarId).Delete(&CourseDetailEntity{}).Error; err != nil {
		return fmt.Errorf("pk: delete course details: %w", err)
	}
	if err := tx.Unscoped().Where("audience = ? AND calendar_id = ?", audience, scopedCalendarId).Delete(&CalendarEntity{}).Error; err != nil {
		return fmt.Errorf("pk: delete calendar: %w", err)
	}
	if err := tx.Unscoped().Where("audience = ? AND calendar_id = ?", audience, scopedCalendarId).Delete(&CourseNatureByCalendarEntity{}).Error; err != nil {
		return fmt.Errorf("pk: delete course nature by calendar: %w", err)
	}
	return nil
}

// DeleteTeacherTimeslotsTx 事务内删除指定学期的时间片（重建前的清空步骤）。
func DeleteTeacherTimeslotsTx(tx *gorm.DB, calendarIds []uint64) error {
	return DeleteTeacherTimeslotsForAudienceTx(tx, AudienceUndergraduate, calendarIds)
}

func DeleteTeacherTimeslotsForAudienceTx(tx *gorm.DB, audience Audience, calendarIds []uint64) error {
	if len(calendarIds) == 0 {
		return nil
	}
	scoped := make([]uint64, 0, len(calendarIds))
	for _, id := range calendarIds {
		scoped = append(scoped, ScopeID(audience, id))
	}
	if err := tx.Where("audience = ? AND calendar_id IN ?", audience, scoped).Delete(&TeacherTimeslotEntity{}).Error; err != nil {
		return fmt.Errorf("pk: delete timeslots for calendars: %w", err)
	}
	return nil
}

// ---- 批量 upsert ----

// chunkedUpsertTx 分块执行带 OnConflict 的批量插入，避免单条 INSERT 参数超过数据库上限。
func chunkedUpsertTx[T any](tx *gorm.DB, rows []T, onConflict clause.OnConflict, chunkSize int) error {
	for i := 0; i < len(rows); i += chunkSize {
		end := i + chunkSize
		if end > len(rows) {
			end = len(rows)
		}
		if err := tx.Clauses(onConflict).Create(rows[i:end]).Error; err != nil {
			return err
		}
	}
	return nil
}

const upsertChunkSize = 500

func upsertSingleKeyTx(tx *gorm.DB, rows any, pkColumn string) error {
	onConflict := clause.OnConflict{Columns: []clause.Column{{Name: pkColumn}}, UpdateAll: true}
	switch v := rows.(type) {
	case []CourseDetailEntity:
		for i := range v {
			v[i].Audience = string(DefaultAudience(v[i].Audience))
		}
		return chunkedUpsertTx(tx, v, onConflict, upsertChunkSize)
	case []TeacherEntity:
		for i := range v {
			v[i].Audience = string(DefaultAudience(v[i].Audience))
		}
		return chunkedUpsertTx(tx, v, onConflict, upsertChunkSize)
	case []CalendarEntity:
		for i := range v {
			v[i].Audience = string(DefaultAudience(v[i].Audience))
		}
		return chunkedUpsertTx(tx, v, onConflict, upsertChunkSize)
	case []LanguageEntity:
		for i := range v {
			v[i].Audience = string(DefaultAudience(v[i].Audience))
		}
		return chunkedUpsertTx(tx, v, clause.OnConflict{Columns: []clause.Column{{Name: "audience"}, {Name: "teaching_language"}}, UpdateAll: true}, upsertChunkSize)
	case []CourseNatureEntity:
		for i := range v {
			v[i].Audience = string(DefaultAudience(v[i].Audience))
		}
		return chunkedUpsertTx(tx, v, clause.OnConflict{Columns: []clause.Column{{Name: "audience"}, {Name: "course_label_id"}}, UpdateAll: true}, upsertChunkSize)
	case []AssessmentEntity:
		for i := range v {
			v[i].Audience = string(DefaultAudience(v[i].Audience))
		}
		return chunkedUpsertTx(tx, v, clause.OnConflict{Columns: []clause.Column{{Name: "audience"}, {Name: "assessment_mode"}}, UpdateAll: true}, upsertChunkSize)
	case []CampusEntity:
		for i := range v {
			v[i].Audience = string(DefaultAudience(v[i].Audience))
		}
		return chunkedUpsertTx(tx, v, clause.OnConflict{Columns: []clause.Column{{Name: "audience"}, {Name: "campus"}}, UpdateAll: true}, upsertChunkSize)
	case []FacultyEntity:
		for i := range v {
			v[i].Audience = string(DefaultAudience(v[i].Audience))
		}
		return chunkedUpsertTx(tx, v, clause.OnConflict{Columns: []clause.Column{{Name: "audience"}, {Name: "faculty"}}, UpdateAll: true}, upsertChunkSize)
	case []MajorEntity:
		for i := range v {
			v[i].Audience = string(DefaultAudience(v[i].Audience))
		}
		return chunkedUpsertTx(tx, v, clause.OnConflict{Columns: []clause.Column{{Name: "audience"}, {Name: "name"}}, UpdateAll: true}, upsertChunkSize)
	default:
		return fmt.Errorf("pk: unsupported upsert type %T", rows)
	}
}

// UpsertCourseDetailsTx 按教学班 id upsert（INSERT ... ON CONFLICT DO UPDATE，等价上游 INSERT OR REPLACE）。
func UpsertCourseDetailsTx(tx *gorm.DB, rows []CourseDetailEntity) error {
	if len(rows) == 0 {
		return nil
	}
	return upsertSingleKeyTx(tx, rows, "id")
}

// UpsertTeachersTx 按教师 id upsert。
func UpsertTeachersTx(tx *gorm.DB, rows []TeacherEntity) error {
	if len(rows) == 0 {
		return nil
	}
	return upsertSingleKeyTx(tx, rows, "id")
}

// UpsertCalendarsTx 按 calendarId upsert。
func UpsertCalendarsTx(tx *gorm.DB, rows []CalendarEntity) error {
	if len(rows) == 0 {
		return nil
	}
	return upsertSingleKeyTx(tx, rows, "calendar_id")
}

// UpsertLanguagesTx 按 teaching_language upsert。
func UpsertLanguagesTx(tx *gorm.DB, rows []LanguageEntity) error {
	if len(rows) == 0 {
		return nil
	}
	return upsertSingleKeyTx(tx, rows, "teaching_language")
}

// UpsertCourseNaturesTx 按 course_label_id upsert 全局字典。
func UpsertCourseNaturesTx(tx *gorm.DB, rows []CourseNatureEntity) error {
	if len(rows) == 0 {
		return nil
	}
	return upsertSingleKeyTx(tx, rows, "course_label_id")
}

// UpsertCourseNatureByCalendarTx 按 (calendar_id, course_label_id) upsert 学期快照。
func UpsertCourseNatureByCalendarTx(tx *gorm.DB, rows []CourseNatureByCalendarEntity) error {
	if len(rows) == 0 {
		return nil
	}
	for i := range rows {
		rows[i].Audience = string(DefaultAudience(rows[i].Audience))
	}
	onConflict := clause.OnConflict{
		Columns:   []clause.Column{{Name: "audience"}, {Name: "calendar_id"}, {Name: "course_label_id"}},
		UpdateAll: true,
	}
	return chunkedUpsertTx(tx, rows, onConflict, upsertChunkSize)
}

// UpsertAssessmentsTx 按 assessment_mode upsert。
func UpsertAssessmentsTx(tx *gorm.DB, rows []AssessmentEntity) error {
	if len(rows) == 0 {
		return nil
	}
	return upsertSingleKeyTx(tx, rows, "assessment_mode")
}

// UpsertCampusesTx 按 campus upsert。
func UpsertCampusesTx(tx *gorm.DB, rows []CampusEntity) error {
	if len(rows) == 0 {
		return nil
	}
	return upsertSingleKeyTx(tx, rows, "campus")
}

// UpsertFacultiesTx 按 faculty upsert。
func UpsertFacultiesTx(tx *gorm.DB, rows []FacultyEntity) error {
	if len(rows) == 0 {
		return nil
	}
	return upsertSingleKeyTx(tx, rows, "faculty")
}

// UpsertMajorsTx 按 name upsert（专业字典）。
func UpsertMajorsTx(tx *gorm.DB, rows []MajorEntity) error {
	if len(rows) == 0 {
		return nil
	}
	return upsertSingleKeyTx(tx, rows, "name")
}

// GetMajorIdByNameTx 事务内按 name 查找专业 id。
func GetMajorIdByNameTx(tx *gorm.DB, name string) (uint64, error) {
	return GetMajorIdByAudienceNameTx(tx, AudienceUndergraduate, name)
}

// GetMajorIdByAudienceNameTx 事务内按受众和名称查找专业。
func GetMajorIdByAudienceNameTx(tx *gorm.DB, audience Audience, name string) (uint64, error) {
	var entity MajorEntity
	if err := tx.Where("audience = ? AND name = ?", audience, name).First(&entity).Error; err != nil {
		return 0, err
	}
	return entity.Id, nil
}

// UpsertMajorCoursesTx 按 (major_id, course_id) 忽略冲突插入（上游 INSERT OR IGNORE）。
func UpsertMajorCoursesTx(tx *gorm.DB, rows []MajorCourseEntity) error {
	if len(rows) == 0 {
		return nil
	}
	for i := range rows {
		rows[i].Audience = string(DefaultAudience(rows[i].Audience))
	}
	onConflict := clause.OnConflict{
		Columns:   []clause.Column{{Name: "audience"}, {Name: "major_id"}, {Name: "course_id"}},
		DoNothing: true,
	}
	if err := chunkedUpsertTx(tx, rows, onConflict, upsertChunkSize); err != nil {
		return fmt.Errorf("pk: upsert major courses: %w", err)
	}
	return nil
}

// ---- 时间片重建 ----

// TeacherTimeslotSourceRow 重建 teacher_timeslots 的源行（teacher JOIN coursedetail）。
type TeacherTimeslotSourceRow struct {
	Audience        string
	CalendarId      uint64
	TeachingClassId uint64
	TeacherCode     string
	TeacherName     string
	ArrangeInfoText string
}

// ListTeacherTimeslotSource 列出指定学期重建时间片所需的全部源行。
func ListTeacherTimeslotSource(calendarIds []uint64) ([]TeacherTimeslotSourceRow, error) {
	return ListTeacherTimeslotSourceForAudience(AudienceUndergraduate, calendarIds)
}

func ListTeacherTimeslotSourceForAudience(audience Audience, calendarIds []uint64) ([]TeacherTimeslotSourceRow, error) {
	return ListTeacherTimeslotSourceTx(db.Connect(), audience, calendarIds)
}

func ListTeacherTimeslotSourceTx(tx *gorm.DB, audience Audience, calendarIds []uint64) ([]TeacherTimeslotSourceRow, error) {
	var rows []TeacherTimeslotSourceRow
	b := tx.Table(teacherTableName+" AS t").
		Select("cd.audience AS audience, cd.calendar_id AS calendar_id, t.teaching_class_id AS teaching_class_id, t.teacher_code AS teacher_code, t.teacher_name AS teacher_name, t.arrange_info_text AS arrange_info_text").
		Joins("JOIN "+courseDetailTableName+" AS cd ON cd.audience = t.audience AND cd.id = t.teaching_class_id").
		Where("cd.audience = ?", audience)
	if len(calendarIds) > 0 {
		scoped := make([]uint64, 0, len(calendarIds))
		for _, id := range calendarIds {
			scoped = append(scoped, ScopeID(audience, id))
		}
		b = b.Where("cd.calendar_id IN ?", scoped)
	}
	if err := b.Scan(&rows).Error; err != nil {
		return nil, fmt.Errorf("pk: list timeslot source: %w", err)
	}
	return rows, nil
}

// ReplaceTeacherTimeslotsTx 事务内重建指定学期的时间片：先清空再批量 upsert（分块避免参数超限）。
func ReplaceTeacherTimeslotsTx(tx *gorm.DB, calendarIds []uint64, rows []TeacherTimeslotEntity) error {
	return ReplaceTeacherTimeslotsForAudienceTx(tx, AudienceUndergraduate, calendarIds, rows)
}

// ReplaceTeacherTimeslotsForAudienceTx 重建指定受众的时间片投影。
func ReplaceTeacherTimeslotsForAudienceTx(tx *gorm.DB, audience Audience, calendarIds []uint64, rows []TeacherTimeslotEntity) error {
	if err := DeleteTeacherTimeslotsForAudienceTx(tx, audience, calendarIds); err != nil {
		return err
	}
	if len(rows) == 0 {
		return nil
	}
	for i := range rows {
		rows[i].Audience = string(DefaultAudience(rows[i].Audience))
	}
	onConflict := clause.OnConflict{
		Columns:   []clause.Column{{Name: "audience"}, {Name: "calendar_id"}, {Name: "teaching_class_id"}, {Name: "occupy_day"}, {Name: "occupy_section"}, {Name: "teacher_code"}, {Name: "teacher_name"}},
		UpdateAll: true,
	}
	if err := chunkedUpsertTx(tx, rows, onConflict, upsertChunkSize); err != nil {
		return fmt.Errorf("pk: replace timeslots: %w", err)
	}
	return nil
}

// ---- 物化联动读取 ----

// ListCourseDetailsByCalendar 返回某学期全部教学班（按 id 升序，供物化/对账）。
func ListCourseDetailsByCalendar(calendarId uint64) ([]CourseDetailEntity, error) {
	return ListCourseDetailsByCalendarTx(db.Connect(), calendarId)
}

// ListCourseDetailsByCalendarTx reads a calendar in the caller's consistent snapshot.
func ListCourseDetailsByCalendarTx(tx *gorm.DB, calendarId uint64) ([]CourseDetailEntity, error) {
	return ListCourseDetailsByAudienceCalendarTx(tx, AudienceUndergraduate, calendarId)
}
func ListCourseDetailsByAudienceCalendar(audience Audience, calendarId uint64) ([]CourseDetailEntity, error) {
	return ListCourseDetailsByAudienceCalendarTx(db.Connect(), audience, calendarId)
}
func ListCourseDetailsByAudienceCalendarTx(tx *gorm.DB, audience Audience, calendarId uint64) ([]CourseDetailEntity, error) {
	var entities []CourseDetailEntity
	if err := tx.Model(&CourseDetailEntity{}).Where("audience = ? AND calendar_id = ?", audience, ScopeID(audience, calendarId)).Order("id ASC").Find(&entities).Error; err != nil {
		return nil, fmt.Errorf("pk: list course details: %w", err)
	}
	return entities, nil
}

// ListCourseDetailsByIDs 按教学班 id 批量返回课程详情（分块查询避免 IN 超限；
// 卡级沿革候选装配：course_offering.teaching_class_id → pk_course_detail 的一系统
// course_code / new_course_code，用于判定冗余卡共享课程码）。
func ListCourseDetailsByIDs(ids []uint64) ([]CourseDetailEntity, error) {
	return ListCourseDetailsByAudienceIDs(AudienceUndergraduate, ids)
}

func ListCourseDetailsByAudienceIDs(audience Audience, ids []uint64) ([]CourseDetailEntity, error) {
	var all []CourseDetailEntity
	const chunkSize = 80
	for i := 0; i < len(ids); i += chunkSize {
		end := i + chunkSize
		if end > len(ids) {
			end = len(ids)
		}
		var chunk []CourseDetailEntity
		scoped := make([]uint64, 0, end-i)
		for _, id := range ids[i:end] {
			scoped = append(scoped, ScopeID(audience, id))
		}
		if err := courseDetailBuilder().Where("audience = ? AND id IN ?", audience, scoped).Find(&chunk).Error; err != nil {
			return nil, fmt.Errorf("pk: list course details by ids: %w", err)
		}
		all = append(all, chunk...)
	}
	return all, nil
}

// ListTeachersByClassIds 返回一批教学班的教师（分块查询避免 IN 超限）。
func ListTeachersByClassIds(classIds []uint64) ([]TeacherEntity, error) {
	return ListTeachersByClassIdsTx(db.Connect(), classIds)
}

// ListTeachersByClassIdsTx returns a stable order independent of upstream row IDs.
func ListTeachersByClassIdsTx(tx *gorm.DB, classIds []uint64) ([]TeacherEntity, error) {
	return ListTeachersByAudienceClassIdsTx(tx, AudienceUndergraduate, classIds)
}
func ListTeachersByAudienceClassIds(audience Audience, classIds []uint64) ([]TeacherEntity, error) {
	return ListTeachersByAudienceClassIdsTx(db.Connect(), audience, classIds)
}
func ListTeachersByAudienceClassIdsTx(tx *gorm.DB, audience Audience, classIds []uint64) ([]TeacherEntity, error) {
	var all []TeacherEntity
	const chunkSize = 80
	for i := 0; i < len(classIds); i += chunkSize {
		end := i + chunkSize
		if end > len(classIds) {
			end = len(classIds)
		}
		scopedIDs := make([]uint64, end-i)
		for j, id := range classIds[i:end] {
			scopedIDs[j] = ScopeID(audience, id)
		}
		var chunk []TeacherEntity
		if err := tx.Model(&TeacherEntity{}).Where("audience = ? AND teaching_class_id IN ?", audience, scopedIDs).Order("teacher_code ASC, teacher_name ASC, id ASC").Find(&chunk).Error; err != nil {
			return nil, fmt.Errorf("pk: list teachers: %w", err)
		}
		all = append(all, chunk...)
	}
	return all, nil
}

// ListFacultiesTx 返回院系字典（faculty → faculty_i18n），供物化填充 department。
func ListFacultiesTx(tx *gorm.DB) ([]FacultyEntity, error) {
	return ListFacultiesForAudienceTx(tx, AudienceUndergraduate)
}

func ListFacultiesForAudienceTx(tx *gorm.DB, audience Audience) ([]FacultyEntity, error) {
	var entities []FacultyEntity
	if err := tx.Table(facultyTableName).Where("audience = ?", audience).Find(&entities).Error; err != nil {
		return nil, fmt.Errorf("pk: list faculties: %w", err)
	}
	return entities, nil
}
