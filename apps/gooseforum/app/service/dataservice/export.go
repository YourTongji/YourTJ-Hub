// Package dataservice provides admin data export/import for users, topics
// and posts. Export and import both run as taskQueue background tasks; import
// uses a staged, validated JSON body with idempotent replay.
package dataservice

import (
	"context"
	"encoding/csv"
	"encoding/json"
	"fmt"
	"log/slog"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/economyconfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/category"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/postRevisions"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/posts"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/taskQueue"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topicCategoryIndex"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topicUserStat"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/xpservice"
)

// TaskTypeExport is the taskQueue type prefix for export tasks.
const TaskTypeExport = "export"

// AllowedExportTables lists tables that can be exported/imported.
// topicCategoryIndex / topicUserStat 是话题的派生关联表，导出 topics 时一并携带，
// 保证导入后分类索引与参与者统计不丢失（issue #135）。
var AllowedExportTables = map[string]bool{
	"users": true, "topics": true, "posts": true, "postRevisions": true,
	"topicCategoryIndex": true, "topicUserStat": true,
}

// exportDir is where export files are written. Tests override it.
var exportDir = "data/export"

// SetExportDirForTest 覆盖导出目录（仅测试使用），返回恢复函数。
func SetExportDirForTest(dir string) func() {
	old := exportDir
	exportDir = dir
	return func() { exportDir = old }
}

const exportBatchSize = 200

// ExportTask is the payload stored in taskQueue.task_json for export tasks.
type ExportTask struct {
	Tables     []string `json:"tables"`
	Format     string   `json:"format"` // json | csv
	FileName   string   `json:"fileName"`
	Progress   int      `json:"progress"` // 0-100
	ErrorCount int      `json:"errorCount"`
}

// ExportData validates the request and enqueues an export task.
func ExportData(tables []string, format string) (uint64, error) {
	if len(tables) == 0 {
		return 0, fmt.Errorf("至少选择一张表")
	}
	seen := map[string]bool{}
	for _, t := range tables {
		if !AllowedExportTables[t] {
			return 0, fmt.Errorf("不支持的导出表: %s", t)
		}
		if seen[t] {
			return 0, fmt.Errorf("重复的导出表: %s", t)
		}
		seen[t] = true
	}
	if format != "json" && format != "csv" {
		return 0, fmt.Errorf("不支持的导出格式: %s", format)
	}
	payload := ExportTask{Tables: tables, Format: format}
	taskJSON, err := json.Marshal(payload)
	if err != nil {
		return 0, fmt.Errorf("编码导出任务失败: %w", err)
	}
	entity := &taskQueue.Entity{
		Type:     TaskTypeExport,
		Status:   taskQueue.StatusPending,
		TaskJson: string(taskJSON),
	}
	if err := taskQueue.Create(entity); err != nil {
		return 0, err
	}
	return entity.Id, nil
}

// ListExportTasks returns recent export tasks, newest first.
func ListExportTasks(limit int) ([]taskQueue.Entity, error) {
	if limit <= 0 || limit > 50 {
		limit = 20
	}
	var list []taskQueue.Entity
	if err := taskQueue.QueryByTypeDesc(TaskTypeExport, limit).Find(&list).Error; err != nil {
		return nil, err
	}
	return list, nil
}

// ExportFilePath resolves the file path for a finished export task.
// It validates the path stays inside the export directory.
func ExportFilePath(task *taskQueue.Entity) (string, error) {
	var payload ExportTask
	if err := json.Unmarshal([]byte(task.TaskJson), &payload); err != nil {
		return "", fmt.Errorf("解码导出任务失败: %w", err)
	}
	if payload.FileName == "" {
		return "", fmt.Errorf("导出文件不存在")
	}
	clean := filepath.Clean(filepath.Join(exportDir, payload.FileName))
	absBase, err := filepath.Abs(exportDir)
	if err != nil {
		return "", err
	}
	absPath, err := filepath.Abs(clean)
	if err != nil {
		return "", err
	}
	if !strings.HasPrefix(absPath, absBase+string(os.PathSeparator)) {
		return "", fmt.Errorf("非法的导出文件路径")
	}
	return absPath, nil
}

// RunExportTask is the background worker handler.
func RunExportTask(ctx context.Context, task *taskQueue.Entity) error {
	var payload ExportTask
	if err := json.Unmarshal([]byte(task.TaskJson), &payload); err != nil {
		return fmt.Errorf("解码导出任务失败: %w", err)
	}
	// 持有者 fencing token（ClaimTask 领取时生成）：进度写回必须是
	// status=Running AND lease_token=? 的 CAS，任务被回收重领后旧 worker
	// 的进度更新不再命中（fencing，review P1）。
	token := task.LeaseToken
	if err := os.MkdirAll(exportDir, 0o755); err != nil {
		return fmt.Errorf("创建导出目录失败: %w", err)
	}
	ext := "json"
	if payload.Format == "csv" {
		ext = "csv"
	}
	payload.FileName = fmt.Sprintf("export_%d_%s.%s", task.Id, time.Now().Format("20060102_150405"), ext)
	tmpFile := filepath.Join(exportDir, payload.FileName+".tmp")
	finalFile := filepath.Join(exportDir, payload.FileName)

	// 导出文件含用户 PII（email 等）：0600 仅属主可读写，避免同机其他用户可读
	// （issue #324 S4；os.Create 默认 0666&umask，不满足）。
	file, err := os.OpenFile(tmpFile, os.O_CREATE|os.O_WRONLY|os.O_TRUNC, 0o600)
	if err != nil {
		return fmt.Errorf("创建导出文件失败: %w", err)
	}
	defer func() { _ = file.Close() }()

	// 按外键依赖顺序导出：users → topics → posts → postRevisions → 派生关联表。
	// postRevisions 依赖 posts；topicCategoryIndex / topicUserStat 依赖 topics/posts，
	// 必须在话题与回复之后。
	order := []string{"users", "topics", "posts", "postRevisions", "topicCategoryIndex", "topicUserStat"}
	selected := map[string]bool{}
	for _, t := range payload.Tables {
		selected[t] = true
	}

	var total int64
	for _, table := range order {
		if !selected[table] {
			continue
		}
		count, err := countTable(table)
		if err != nil {
			return err
		}
		total += count
	}
	processed := int64(0)

	var writer *csv.Writer
	if payload.Format == "csv" {
		writer = csv.NewWriter(file)
	}
	jsonEncoder := json.NewEncoder(file)
	jsonEncoder.SetEscapeHTML(false)

	// JSON 模式输出与导入兼容的对象结构：{"users":[...],"topics":[...],"posts":[...]}
	firstTable := true
	if payload.Format == "json" {
		if _, err := file.WriteString("{"); err != nil {
			return fmt.Errorf("写入导出 JSON 失败: %w", err)
		}
	}

	for _, table := range order {
		if !selected[table] {
			continue
		}
		if payload.Format == "json" {
			if !firstTable {
				if _, err := file.WriteString(","); err != nil {
					return fmt.Errorf("写入导出 JSON 失败: %w", err)
				}
			}
			firstTable = false
			if _, err := fmt.Fprintf(file, "%q:[", table); err != nil {
				return fmt.Errorf("写入导出 JSON 失败: %w", err)
			}
		}
		if payload.Format == "csv" && writer != nil {
			if err := writer.Write(columnsForExport(table)); err != nil {
				return fmt.Errorf("写入 CSV 表头失败: %w", err)
			}
		}
		count, err := writeExportTable(ctx, file, writer, jsonEncoder, payload.Format, table, func(n int64) {
			processed += n
			if total > 0 {
				payload.Progress = int(processed * 100 / total)
				if payload.Progress > 100 {
					payload.Progress = 100
				}
				updateExportProgress(task.Id, token, payload)
			}
		})
		if err != nil {
			payload.ErrorCount++
			updateExportProgress(task.Id, token, payload)
			return err
		}
		processed += count
		if payload.Format == "json" {
			if _, err := file.WriteString("]"); err != nil {
				return fmt.Errorf("写入导出 JSON 失败: %w", err)
			}
		}
	}

	if payload.Format == "json" {
		if _, err := file.WriteString("}"); err != nil {
			return fmt.Errorf("写入导出 JSON 失败: %w", err)
		}
	}

	if writer != nil {
		writer.Flush()
		if err := writer.Error(); err != nil {
			return fmt.Errorf("写入 CSV 失败: %w", err)
		}
	}
	if err := file.Close(); err != nil {
		return err
	}
	if err := os.Rename(tmpFile, finalFile); err != nil {
		return fmt.Errorf("导出文件落盘失败: %w", err)
	}
	payload.Progress = 100
	updateExportProgress(task.Id, token, payload)
	return nil
}

func countTable(table string) (int64, error) {
	db := dbconnect.Connect()
	var count int64
	if err := db.Table(exportTableName(table)).Count(&count).Error; err != nil {
		return 0, fmt.Errorf("统计 %s 表行数失败: %w", table, err)
	}
	return count, nil
}

// exportTableName 将导出表名映射为真实数据库表名。
func exportTableName(table string) string {
	switch table {
	case "postRevisions":
		return "post_revisions"
	case "topicCategoryIndex":
		return "topic_category_index"
	case "topicUserStat":
		return "topic_user_stat"
	}
	return table
}

// writeExportTable streams one table to the file, returning rows written.
func writeExportTable(ctx context.Context, file *os.File, writer *csv.Writer, encoder *json.Encoder, format, table string, onBatch func(int64)) (int64, error) {
	var lastID uint64
	var total int64
	firstInTable := true
	for {
		if err := ctx.Err(); err != nil {
			return total, err
		}
		rows, err := fetchExportRows(table, lastID, exportBatchSize)
		if err != nil {
			return total, err
		}
		if len(rows) == 0 {
			break
		}
		lastID = rows[len(rows)-1].ID
		for _, row := range rows {
			if format == "csv" {
				if err := writeCSVRow(writer, table, row); err != nil {
					return total, err
				}
			} else {
				// JSON 数组内元素间加逗号分隔（跨批次连续，避免 }{ 非法 JSON）
				if !firstInTable {
					if _, err := file.WriteString(","); err != nil {
						return total, err
					}
				}
				firstInTable = false
				if err := encoder.Encode(row.Fields); err != nil {
					return total, err
				}
			}
		}
		total += int64(len(rows))
		onBatch(int64(len(rows)))
	}
	return total, nil
}

type exportRow struct {
	ID     uint64
	Fields map[string]any
}

func fetchExportRows(table string, lastID uint64, limit int) ([]exportRow, error) {
	db := dbconnect.Connect()
	switch table {
	case "users":
		var list []users.EntityComplete
		if err := db.Table("users").Where("id > ?", lastID).Order("id asc").Limit(limit).Find(&list).Error; err != nil {
			return nil, fmt.Errorf("查询 users 表失败: %w", err)
		}
		var levels map[uint64]xpservice.Level
		if economyconfig.Enabled() {
			var err error
			levels, err = xpservice.New(db).PublicLevels(context.Background(), list, time.Now())
			if err != nil {
				return nil, err
			}
		}
		rows := make([]exportRow, 0, len(list))
		for _, u := range list {
			rows = append(rows, exportRow{ID: u.Id, Fields: map[string]any{
				"id": u.Id, "username": u.Username, "email": u.Email,
				"nickname": u.Nickname, "bio": u.Bio, "signature": u.Signature,
				"prestige": u.Prestige, "isFrozen": u.IsFrozen, "isActivated": u.IsActivated,
				"roleId": u.RoleId, "avatarUrl": u.AvatarUrl, "website": u.Website,
				"createdAt": u.CreatedAt.Format(time.RFC3339), "updatedAt": u.UpdatedAt.Format(time.RFC3339),
			}})
			if economyconfig.Enabled() {
				fields := rows[len(rows)-1].Fields
				delete(fields, "prestige")
				fields["legacyPrestige"] = u.Prestige
				fields["level"] = levels[u.Id]
			}
		}
		return rows, nil
	case "topics":
		var list []topics.Entity
		if err := db.Table("topics").Where("id > ?", lastID).Order("id asc").Limit(limit).Find(&list).Error; err != nil {
			return nil, fmt.Errorf("查询 topics 表失败: %w", err)
		}
		rows := make([]exportRow, 0, len(list))
		for _, t := range list {
			if t.PersonaUID != "" {
				t.UserId = 0
			}
			cats, _ := json.Marshal(t.CategoryIds)
			posters, _ := json.Marshal(t.Posters)
			imageURLs, _ := json.Marshal(t.ImageUrls)
			lastPostedAt := ""
			if t.LastPostedAt != nil {
				lastPostedAt = t.LastPostedAt.Format(time.RFC3339Nano)
			}
			rows = append(rows, exportRow{ID: t.Id, Fields: map[string]any{
				"personaUid": t.PersonaUID, "id": t.Id, "title": t.Title, "categoryIds": string(cats), "userId": t.UserId,
				"status": t.Status, "processStatus": t.ProcessStatus,
				// 话题 invariants（issue #135）：缺失会导致导入后计数错误、
				// 首末帖指针丢失、post_seq=0 使下一次回复 post_no 与首帖冲突。
				"postCount": t.PostCount, "replyCount": t.ReplyCount,
				"postSeq": t.PostSeq, "firstPostId": t.FirstPostId, "lastPostId": t.LastPostId,
				"lastPostedAt": lastPostedAt,
				"likeCount":    t.LikeCount, "viewCount": t.ViewCount, "pinWeight": t.PinWeight,
				"posters": string(posters), "imageUrls": string(imageURLs),
				"excerpt": t.Excerpt, "firstImageUrl": t.FirstImageURL,
				"createdAt": t.CreatedAt.Format(time.RFC3339), "updatedAt": t.UpdatedAt.Format(time.RFC3339),
			}})
		}
		return rows, nil
	case "posts":
		var list []posts.Entity
		// Unscoped：删除/永久清除的帖子也必须随备份导出，否则 round-trip
		// 后丢失删除状态，导入会把墓碑态删除帖复活为 ACTIVE 公开可见
		// （删除生命周期语义，PR #217 review 发现）。
		if err := db.Table("posts").Unscoped().Where("id > ?", lastID).Order("id asc").Limit(limit).Find(&list).Error; err != nil {
			return nil, fmt.Errorf("查询 posts 表失败: %w", err)
		}
		rows := make([]exportRow, 0, len(list))
		for _, p := range list {
			if p.IsAnonymous {
				p.UserId = 0
				p.LastEditorId = 0
				p.DeletedBy = 0
			}
			lastEditedAt := ""
			if p.LastEditedAt != nil {
				lastEditedAt = p.LastEditedAt.Format(time.RFC3339Nano)
			}
			deletedAt := ""
			if p.DeletedAt.Valid {
				deletedAt = p.DeletedAt.Time.Format(time.RFC3339)
			}
			rows = append(rows, exportRow{ID: p.Id, Fields: map[string]any{
				"personaUid": p.PersonaUID, "isAnonymous": p.IsAnonymous, "id": p.Id, "topicId": p.TopicId, "postNo": p.PostNo, "userId": p.UserId,
				"replyToPostId": p.ReplyToPostId, "content": p.Content, "processStatus": p.ProcessStatus,
				"lastEditorId": p.LastEditorId, "lastEditedAt": lastEditedAt,
				"visibilityStatus": p.VisibilityStatus, "retentionStatus": p.RetentionStatus,
				"deletedAt": deletedAt, "deletedBy": p.DeletedBy, "deleteReason": p.DeleteReason,
				"createdAt": p.CreatedAt.Format(time.RFC3339), "updatedAt": p.UpdatedAt.Format(time.RFC3339),
			}})
		}
		return rows, nil
	case "postRevisions":
		var list []postRevisions.Entity
		if err := db.Table("post_revisions").Where("id > ?", lastID).Order("id asc").Limit(limit).Find(&list).Error; err != nil {
			return nil, fmt.Errorf("查询 post_revisions 表失败: %w", err)
		}
		postIDs := make([]uint64, 0, len(list))
		for _, r := range list {
			postIDs = append(postIDs, r.PostId)
		}
		var postRows []posts.Entity
		if len(postIDs) > 0 {
			if err := db.Unscoped().Select("id", "is_anonymous").Where("id IN ?", postIDs).Find(&postRows).Error; err != nil {
				return nil, err
			}
		}
		anonymous := make(map[uint64]bool, len(postRows))
		for _, post := range postRows {
			anonymous[post.Id] = post.IsAnonymous
		}
		rows := make([]exportRow, 0, len(list))
		for _, r := range list {
			// Missing content cannot justify disclosing a historical editor.
			isAnonymous, exists := anonymous[r.PostId]
			if !exists || isAnonymous {
				r.EditorId = 0
			}
			rows = append(rows, exportRow{ID: r.Id, Fields: map[string]any{
				"id": r.Id, "postId": r.PostId, "version": r.Version, "editorId": r.EditorId,
				"content": r.Content, "renderedHTML": r.RenderedHTML, "processStatus": r.ProcessStatus,
				"createdAt": r.CreatedAt.Format(time.RFC3339),
			}})
		}
		return rows, nil
	case "topicCategoryIndex":
		var list []topicCategoryIndex.Entity
		if err := db.Table("topic_category_index").Where("id > ?", lastID).Order("id asc").Limit(limit).Find(&list).Error; err != nil {
			return nil, fmt.Errorf("查询 topic_category_index 表失败: %w", err)
		}
		rows := make([]exportRow, 0, len(list))
		for _, e := range list {
			rows = append(rows, exportRow{ID: e.Id, Fields: map[string]any{
				"id": e.Id, "topicId": e.TopicId, "categoryId": e.CategoryId, "effective": e.Effective,
			}})
		}
		return rows, nil
	case "topicUserStat":
		var list []topicUserStat.Entity
		if err := db.Table("topic_user_stat").Where("id > ?", lastID).Order("id asc").Limit(limit).Find(&list).Error; err != nil {
			return nil, fmt.Errorf("查询 topic_user_stat 表失败: %w", err)
		}
		rows := make([]exportRow, 0, len(list))
		for _, e := range list {
			rows = append(rows, exportRow{ID: e.Id, Fields: map[string]any{
				"id": e.Id, "topicId": e.TopicId, "userId": e.UserId,
				"replyCount": e.ReplyCount, "lastReplyAt": e.LastReplyAt.Format(time.RFC3339Nano),
			}})
		}
		return rows, nil
	}
	return nil, fmt.Errorf("未知导出表: %s", table)
}

var exportCSVHeaders = map[string][]string{
	"users":              {"id", "username", "email", "nickname", "bio", "signature", "prestige", "isFrozen", "isActivated", "roleId", "avatarUrl", "website", "createdAt", "updatedAt"},
	"topics":             {"personaUid", "id", "title", "categoryIds", "userId", "status", "processStatus", "postCount", "replyCount", "postSeq", "firstPostId", "lastPostId", "lastPostedAt", "likeCount", "viewCount", "pinWeight", "posters", "imageUrls", "excerpt", "firstImageUrl", "createdAt", "updatedAt"},
	"posts":              {"personaUid", "isAnonymous", "id", "topicId", "postNo", "userId", "replyToPostId", "content", "processStatus", "lastEditorId", "lastEditedAt", "visibilityStatus", "retentionStatus", "deletedAt", "deletedBy", "deleteReason", "createdAt", "updatedAt"},
	"postRevisions":      {"id", "postId", "version", "editorId", "content", "renderedHTML", "processStatus", "createdAt"},
	"topicCategoryIndex": {"id", "topicId", "categoryId", "effective"},
	"topicUserStat":      {"id", "topicId", "userId", "replyCount", "lastReplyAt"},
}

func writeCSVRow(writer *csv.Writer, table string, row exportRow) error {
	headers := columnsForExport(table)
	record := make([]string, 0, len(headers))
	for _, h := range headers {
		record = append(record, csvValue(row.Fields[h]))
	}
	return writer.Write(record)
}

func csvValue(v any) string {
	switch val := v.(type) {
	case nil:
		return ""
	case string:
		// CSV 公式注入防护：以 = + - @ 开头的单元格加单引号前缀，
		// 防止 Excel/Sheets 打开导出文件时执行公式。
		if len(val) > 0 && strings.ContainsRune("=+-@", rune(val[0])) {
			return "'" + val
		}
		return val
	case int64:
		return strconv.FormatInt(val, 10)
	case int:
		return strconv.Itoa(val)
	case int8:
		return strconv.FormatInt(int64(val), 10)
	case uint64:
		return strconv.FormatUint(val, 10)
	case bool:
		return strconv.FormatBool(val)
	default:
		return fmt.Sprintf("%v", val)
	}
}

func updateExportProgress(taskID uint64, token string, payload ExportTask) {
	taskJSON, err := json.Marshal(payload)
	if err != nil {
		return
	}
	_ = taskQueue.UpdateTaskJsonOwned(taskID, token, string(taskJSON))
}

// categoryExists reports whether a category id exists.
func categoryExists(id uint64) bool {
	return category.Get(id).Id != 0
}

// exportRetentionDays 导出文件保留天数，超过后由定时任务清理。
const exportRetentionDays = 7

// CleanupExpiredExports 删除超过保留期的导出文件（任务记录保留）。
func CleanupExpiredExports() {
	entries, err := os.ReadDir(exportDir)
	if err != nil {
		if !os.IsNotExist(err) {
			slog.Warn("read export dir failed", "err", err)
		}
		return
	}
	cutoff := time.Now().AddDate(0, 0, -exportRetentionDays)
	for _, entry := range entries {
		if entry.IsDir() || strings.HasSuffix(entry.Name(), ".tmp") {
			continue
		}
		info, err := entry.Info()
		if err != nil {
			continue
		}
		if info.ModTime().Before(cutoff) {
			path := filepath.Join(exportDir, entry.Name())
			if err := os.Remove(path); err != nil {
				slog.Warn("remove expired export file failed", "path", path, "err", err)
			} else {
				slog.Info("removed expired export file", "path", path)
			}
		}
	}
}

// RecoverStaleTasks 启动时恢复数据导出 worker 类型前缀下崩溃遗留的 Running 任务。
func RecoverStaleTasks() error {
	return taskQueue.RecoverStaleRunning(TaskTypeExport, taskQueue.LeaseDuration)
}

func columnsForExport(table string) []string {
	headers := exportCSVHeaders[table]
	if table != "users" || !economyconfig.Enabled() {
		return headers
	}
	out := make([]string, 0, len(headers)+1)
	for _, h := range headers {
		if h == "prestige" {
			out = append(out, "legacyPrestige", "level")
		} else {
			out = append(out, h)
		}
	}
	return out
}
