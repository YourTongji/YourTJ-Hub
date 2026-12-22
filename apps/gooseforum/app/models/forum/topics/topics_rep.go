package topics

import (
	"context"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/feedconfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/jsonopt"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/pageutil"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/queryopt"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/feed"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

func SaveOrCreateById(entity *Entity) int64 {
	if entity.Id == 0 {
		return builder().Create(entity).RowsAffected
	}

	return builder().Save(entity).RowsAffected
}

func Create(entity *Entity) error {
	return builder().Create(entity).Error
}

// CreateTx 事务内创建话题。
func CreateTx(tx *gorm.DB, entity *Entity) error {
	return tx.Table(tableName).Create(entity).Error
}

func Delete(entity *Entity) int64 {
	return builder().Delete(entity).RowsAffected
}

func Save(entity *Entity) error {
	return builder().Save(entity).Error
}

// UpdateImageURLs updates only the derived image list during backfill.
// The command reads topic snapshots before users may reply/react; never Save
// those snapshots, or post_seq and concurrent counts could be rolled back.
// This derived-data repair intentionally leaves updated_at unchanged so that
// old topics are not moved to the top of the default feed.
func UpdateImageURLs(id uint64, imageURLs []string) error {
	return builder().Where(queryopt.Eq("id", id)).Updates(map[string]any{
		"image_urls": jsonopt.Encode(imageURLs),
	}).Error
}

// SaveTx 事务内保存话题（含首帖/末帖指针字段回写）。
func SaveTx(tx *gorm.DB, entity *Entity) error {
	return tx.Table(tableName).Save(entity).Error
}

// UpdateFirstPostDerivedTx 事务内只更新由首楼正文派生的字段
// （摘要/首图/图片列表/待审状态）。首楼编辑不得整行保存事务外读取的
// 话题对象——整行 Save 会把并发回复刚写入的 post_count/post_seq/
// posters/last_post_id/last_posted_at 回写为旧值，导致统计倒退或
// post_seq 复写后新回复撞 post_no 唯一约束。
func UpdateFirstPostDerivedTx(tx *gorm.DB, entity *Entity) error {
	return tx.Table(tableName).Where(queryopt.Eq("id", entity.Id)).
		Updates(map[string]any{
			"excerpt":         entity.Excerpt,
			"first_image_url": entity.FirstImageURL,
			"image_urls":      jsonopt.Encode(entity.ImageUrls),
			"process_status":  entity.ProcessStatus,
		}).Error
}

// UpdateTopicEditableTx 事务内只更新话题编辑者可写的字段（标题/分类/
// 上下架状态/待审状态/摘要/首图/图片列表）。不触碰由并发回复/点赞/浏览
// 维护的统计与指针字段（post_count/post_seq/posters/last_post_id/
// last_posted_at/like_count/view_count/pin_weight/first_post_id）。
// writeTopic 编辑分支同样不得整行保存事务外读取的 topic——整行 Save 会
// 把并发写入的统计回写成旧值，与 UpdateFirstPostDerivedTx 同源问题。
func UpdateTopicEditableTx(tx *gorm.DB, entity *Entity) error {
	return tx.Table(tableName).Where(queryopt.Eq("id", entity.Id)).
		Updates(map[string]any{
			"title":           entity.Title,
			"category_id":     jsonopt.Encode(entity.CategoryIds),
			"status":          entity.Status,
			"process_status":  entity.ProcessStatus,
			"excerpt":         entity.Excerpt,
			"first_image_url": entity.FirstImageURL,
			"image_urls":      jsonopt.Encode(entity.ImageUrls),
			"updated_at":      time.Now(),
		}).Error
}

// UpdateCategoryIDsTx changes only the topic category payload inside a
// caller-owned transaction.
func UpdateCategoryIDsTx(tx *gorm.DB, id uint64, categoryIDs []uint64) error {
	return tx.Table(tableName).Where(queryopt.Eq("id", id)).Updates(map[string]any{
		"category_id": jsonopt.Encode(categoryIDs),
		"updated_at":  time.Now(),
	}).Error
}

// UpdateWikiSyncedMetaTx 事务内只更新由 wiki 修订派生的话题字段
// （标题/摘要/首图/水印/更新时间）。不触碰并发回复/点赞/浏览维护的统计与
// 指针字段——整行 Save 会把 post_count/post_seq/posters/last_post_id/
// last_posted_at 回写成事务外旧值（与 UpdateFirstPostDerivedTx 同源问题）。
func UpdateWikiSyncedMetaTx(tx *gorm.DB, entity *Entity) error {
	return tx.Table(tableName).Where(queryopt.Eq("id", entity.Id)).
		Updates(map[string]any{
			"title":                   entity.Title,
			"excerpt":                 entity.Excerpt,
			"first_image_url":         entity.FirstImageURL,
			"wiki_synced_revision_no": entity.WikiSyncedRevisionNo,
			"updated_at":              time.Now(),
		}).Error
}

func SaveNoUpdate(entity *Entity) error {
	return builder().Omit("updated_at").Save(entity).Error
}

func Get(id uint64) (entity Entity) {
	builder().First(&entity, id)
	return
}

// GetWithError 返回实体与查询错误，供需要区分“记录不存在”与“查询失败”的调用方使用。
func GetWithError(id uint64) (entity Entity, err error) {
	err = builder().First(&entity, id).Error
	return
}

// GetWithContext is the cancellable worker/request variant of GetWithError.
func GetWithContext(ctx context.Context, id uint64) (entity Entity, err error) {
	err = dbconnect.ConnectContext(ctx).Table(tableName).First(&entity, id).Error
	return
}

func GetSimple(id any) (entity Entity) {
	builder().Where(queryopt.Eq("id", id)).First(&entity)
	return
}

// GetForUpdateTx serializes reply publication and immediate topic settings.
func GetForUpdateTx(tx *gorm.DB, id uint64) (entity Entity, err error) {
	err = tx.Table(tableName).Clauses(clause.Locking{Strength: "UPDATE"}).Where("id = ? AND deleted_at IS NULL", id).Take(&entity).Error
	return
}

func UpdateAgentRepliesDisabledTx(tx *gorm.DB, id uint64, disabled bool) error {
	return tx.Table(tableName).Where("id = ?", id).Updates(map[string]any{
		"agent_replies_disabled": disabled,
		"updated_at":             time.Now(),
	}).Error
}

func GetMaxId() uint64 {
	var entity Entity
	builder().Order(queryopt.Desc("id")).Limit(1).First(&entity)
	return entity.Id
}

func QueryById(startId uint64, limit int) (entities []*Entity) {
	builder().Where(queryopt.Gt("id", startId)).Limit(limit).Order(queryopt.Asc("id")).Find(&entities)
	return
}

// GetMapByIds 返回 id 集合对应的主题 map。
// 显式返回查询错误：wiki 读路径（filterPublicPages）必须区分 DB 故障与空结果，
// 不能把 topics 查询失败伪装成空 wiki（issue #287）。
func GetMapByIds(ids []uint64) (map[uint64]Entity, error) {
	return getMapByIDs(builder(), ids)
}

// GetPublishedMapByIds only exposes titles of public topics and wiki pages with a visible first post.
func GetPublishedMapByIds(ids []uint64) (map[uint64]Entity, error) {
	return getMapByIDs(builder().Where(ExportScopePredicate(tableName)).Where(FirstPostVisiblePredicate(tableName)), ids)
}

func getMapByIDs(query *gorm.DB, ids []uint64) (map[uint64]Entity, error) {
	var list []Entity
	if len(ids) == 0 {
		return map[uint64]Entity{}, nil
	}
	err := query.Where("id in ?", ids).Find(&list).Error
	result := make(map[uint64]Entity, len(list))
	for _, item := range list {
		result[item.Id] = item
	}
	return result, err
}

func GetPointerMapByIds(ids []uint64) map[uint64]*Entity {
	// 展示层 hydration 保持 best-effort 语义：查询失败返回空 map（与历史行为一致）。
	valueMap, _ := GetMapByIds(ids)
	result := make(map[uint64]*Entity, len(valueMap))
	for id, item := range valueMap {
		entity := item
		result[id] = &entity
	}
	return result
}

// GetMapByIdsUnscoped 返回含已删除（软删）在内的主题 map。
// 举报审核需要基于快照继续处理已被作者删除的目标，不能因软删过滤而丢失。
func GetMapByIdsUnscoped(ids []uint64) map[uint64]Entity {
	var list []Entity
	if len(ids) == 0 {
		return map[uint64]Entity{}
	}
	builder().Unscoped().Where("id in ?", ids).Find(&list)
	result := make(map[uint64]Entity, len(list))
	for _, item := range list {
		result[item.Id] = item
	}
	return result
}

func GetLatestPublished(limit int) (entities []*Entity, err error) {
	err = builder().
		Where(PublicScopePredicate(tableName)).
		Where(FirstPostVisiblePredicate(tableName)).
		Order(queryopt.Desc("updated_at")).
		Order(queryopt.Desc("id")).
		Limit(limit).
		Find(&entities).Error
	return
}

// GetPublishedBeforeID 按 id 倒序分页返回已发布主题（游标 id < beforeID）。
// 用于需要"最新优先"的全量遍历（如 llms 导出，超限时保留最新内容而非最旧）。
func GetPublishedBeforeID(beforeID uint64, limit int) (entities []*Entity, err error) {
	if limit <= 0 {
		return []*Entity{}, nil
	}
	err = builder().
		Where(queryopt.Lt("id", beforeID)).
		Where(PublicScopePredicate(tableName)).
		Where(FirstPostVisiblePredicate(tableName)).
		Order(queryopt.Desc("id")).
		Limit(limit).
		Find(&entities).Error
	return
}

// GetPublishedForExport 读取单篇可导出主题（llms 单篇 Markdown 导出入口）：
// issue #1166 决定恢复 wiki 页面单篇导出，因此用不限制 topic_type 的 ExportScopePredicate，
// 其余条件与公开口径一致（含首楼可见，首楼被删/未过审时同样不导出）。
func GetPublishedForExport(id uint64) (entity Entity, err error) {
	err = builder().
		Where(queryopt.Eq("id", id)).
		Where(ExportScopePredicate(tableName)).
		Where(FirstPostVisiblePredicate(tableName)).
		First(&entity).Error
	return
}

func GetLatestPublishedByUserId(userId uint64, limit int) ([]*Entity, error) {
	var entities []*Entity
	err := builder().
		Where(queryopt.Eq("user_id", userId)).Where("persona_uid = ?", "").
		Where(PublicScopePredicate(tableName)).
		Where(FirstPostVisiblePredicate(tableName)).
		Order(queryopt.Desc("updated_at")).
		Order(queryopt.Desc("id")).
		Limit(limit).
		Find(&entities).Error
	return entities, err
}

// GetProfileTopicsBeforeID includes private pending topics only for the author.
// Filter before applying the cursor/limit so private entries paginate normally.
func GetProfileTopicsBeforeID(userId uint64, beforeId uint64, limit int, includePending bool) ([]*Entity, error) {
	var entities []*Entity
	query := builder().
		Where(queryopt.Eq("user_id", userId)).Where("persona_uid = ?", "").
		Where(queryopt.Eq("status", 1)).
		Where(queryopt.Eq("visibility_status", VisibilityActive)).
		Where(queryopt.Eq("topic_type", TopicTypeForum))
	if includePending {
		query = query.Where("process_status IN ?", []int8{ProcessStatusNormal, ProcessStatusPending}).
			Where("EXISTS (SELECT 1 FROM posts WHERE posts.id = topics.first_post_id AND posts.topic_id = topics.id AND posts.process_status IN ? AND posts.deleted_at IS NULL)", []int8{ProcessStatusNormal, ProcessStatusPending})
	} else {
		query = query.Where("process_status = ?", ProcessStatusNormal).Where(FirstPostVisiblePredicate(tableName))
	}
	if beforeId > 0 {
		query = query.Where(queryopt.Lt("id", beforeId))
	}
	err := query.Order(queryopt.Desc("id")).Limit(limit).Find(&entities).Error
	return entities, err
}

func GetDraftsByUserId(userId uint64, limit int) ([]*Entity, error) {
	var entities []*Entity
	err := builder().
		Where(queryopt.Eq("user_id", userId)).
		Where(queryopt.Eq("status", 0)).
		Order(queryopt.Desc("updated_at")).
		Order(queryopt.Desc("id")).
		Limit(limit).
		Find(&entities).Error
	return entities, err
}

// GetActiveByUserPage 分页返回本人仍公开（status=1 且 ACTIVE）的话题（PRD R9）。
func GetActiveByUserPage(userId uint64, cursorID uint64, limit int) (entities []Entity) {
	b := builder().
		Where(queryopt.Eq("user_id", userId)).
		Where(queryopt.Eq("status", 1)).
		Where(queryopt.Eq("visibility_status", VisibilityActive)).
		Where(queryopt.Eq("topic_type", TopicTypeForum))
	if cursorID != 0 {
		b = b.Where(queryopt.Lt("id", cursorID))
	}
	b.Order(queryopt.Desc("id")).
		Limit(pageutil.BoundPageSize(limit) + 1).
		Find(&entities)
	return
}

// GetActiveWikiByUserPage 分页返回本人仍公开（status=1 且 ACTIVE）的 wiki 分站页面话题
// （topic_type=wiki）。注销账号删除全部内容时与论坛话题分开遍历（review P1：
// GetActiveByUserPage 的 topic_type=forum 过滤会导致 wiki 页面漏删）。
func GetActiveWikiByUserPage(userId uint64, cursorID uint64, limit int) (entities []Entity) {
	b := builder().
		Where(queryopt.Eq("user_id", userId)).
		Where(queryopt.Eq("status", 1)).
		Where(queryopt.Eq("visibility_status", VisibilityActive)).
		Where(queryopt.Eq("topic_type", TopicTypeWiki))
	if cursorID != 0 {
		b = b.Where(queryopt.Lt("id", cursorID))
	}
	b.Order(queryopt.Desc("id")).
		Limit(pageutil.BoundPageSize(limit) + 1).
		Find(&entities)
	return
}

// CantWriteNew 判断用户当日是否已达到新主题创建上限（issue #369，上游 c47cff94）。
// 达到上限（count >= maxCount）即拒绝；maxCount <= 0 表示不限额（调用方守卫，
// 本函数不重复判断）。
//
// 语义与边界（验收记录）：
//   - "当日"按服务器本地时区（time.Now().Format("2006-01-02")）划分，非 UTC、非可
//     配置时区；与既有上传每日限制（filedata.CountUserUploadsToday）同为本地时区口径。
//   - 计数范围为 topics 表该用户当日全部行：含软删主题（builder() 用 Table 无模型，
//     Count 不应用 GORM 软删 scope）、待审/封禁/草稿主题与 wiki 页面。即"创建过即
//     计数"，删除或转审核不释放当日额度——按最保守口径设计的防滥用护栏。
//   - 并发：count 后 insert 非原子（TOCTOU），并发请求可能同时通过检查并各自创建，
//     实际数量可能略超上限；本限制是软性防滥用护栏，不承担强一致语义。
//   - 成本：每次主题创建执行一次 COUNT(user_id, created_at > 当日)，
//     命中 user_id 索引（idx_topics_user_status 前缀），对写路径开销可忽略。
func CantWriteNew(userId uint64, maxCount int64) bool {
	var count int64
	builder().Where(queryopt.Eq("user_id", userId)).Where(queryopt.Gt("created_at", time.Now().Format("2006-01-02"))).Count(&count)
	return count >= maxCount
}

const (
	SortSolved   = "solved"
	SortUnsolved = "unsolved"
)

func IsQuestionSort(sort string) bool {
	return sort == SortSolved || sort == SortUnsolved
}

type PageQuery struct {
	Page, PageSize int
	Search         string
	UserId         uint64
	PersonaUID     string
	FilterStatus   bool
	CategoryId     uint64
	Sort           string
	// TopicType 按话题类型过滤；nil=不过滤（兼容既有调用）。
	TopicType *int8
	// ExcludeBlockedViewerID 非零时排除与观看者存在任一方向屏蔽关系的作者。
	// 过滤下沉到 SQL 以保证分页正确；其结果只属于该观看者，调用方不得
	// 复用无用户维度的公开列表缓存（见 hotdataserve 的绕过策略）。
	ExcludeBlockedViewerID uint64
}

type AdminPageQuery struct {
	Page, PageSize int
	Search         string
	UserId         uint64
	// AgentCommentDisabled 非空时按「Agent 评论策略」标记过滤（管理面板用）。
	AgentCommentDisabled *bool
}

type ModerationPageQuery struct {
	Page, PageSize      int
	FilterProcessStatus bool
	ProcessStatus       int8
	CategoryIDs         []uint64
}

func Page(q PageQuery) struct {
	Page     int
	PageSize int
	HasNext  bool
	Data     []Entity
} {
	var list []Entity
	q.Page = max(q.Page-1, 0)
	q.PageSize = pageutil.BoundPageSize(q.PageSize)
	queryLimit := q.PageSize + 1
	b := builder()
	if q.Search != "" {
		b.Where(queryopt.Like("title", q.Search))
	}
	if q.UserId != 0 {
		b.Where(queryopt.Eq("user_id", q.UserId))
	}
	if q.ExcludeBlockedViewerID != 0 {
		b.Where("user_id NOT IN (?)", users.BlockedPeerIDsQuery(q.ExcludeBlockedViewerID))
	}
	if q.PersonaUID != "" {
		b.Where("persona_uid = ?", q.PersonaUID).Where("retention_status <> ?", RetentionPurged).Where("EXISTS (SELECT 1 FROM posts p WHERE p.id=topics.first_post_id AND p.topic_id=topics.id AND p.visibility_status=? AND p.retention_status<>?)", VisibilityActive, RetentionPurged)
	}
	if q.UserId != 0 && q.FilterStatus {
		b.Where("persona_uid = ?", "")
	}
	if q.TopicType != nil {
		b.Where(queryopt.Eq("topic_type", *q.TopicType))
	}
	if q.FilterStatus {
		b.Where(queryopt.Eq("status", 1))
		b.Where(queryopt.Eq("process_status", 0))
		// 公开列表只展示可见性正常的主题；作者删除（USER_DELETED）与管理端
		// 删除（MODERATOR_REMOVED）的话题一律不进首页/分类/Agent 列表，
		// 避免删除后仍公开泄露标题与正文摘录。
		b.Where(queryopt.Eq("visibility_status", VisibilityActive))
		// 且首楼仍可见（与 GetPublishedForExport/GetPublishedBeforeID 口径一致）：首楼被
		// 删除/擦除后主题无正文，继续展示会产生「有标题无正文」的孤儿条目（issue #492）。
		if !IsQuestionSort(q.Sort) {
			b.Where(FirstPostVisiblePredicate(tableName))
		}
	}
	if q.CategoryId != 0 {
		b.Where(
			`EXISTS (SELECT 1 FROM topic_category_index idx WHERE idx.topic_id = topics.id AND idx.category_id = ? AND idx.effective = ?)`,
			q.CategoryId,
			1,
		)
	}
	if IsQuestionSort(q.Sort) {
		// A literal posts.ContentTypeQuestion (1) lets both databases match
		// idx_posts_questions even with a generic prepared plan.
		const first = `p.post_no = 1 AND p.content_type = 1 AND p.deleted_at IS NULL
			AND p.process_status = ? AND p.visibility_status = ? AND p.retention_status <> ?`
		// Almost every non-question is also unsolved. Start with question
		// first posts, matching both IDs so a stale pointer cannot qualify.
		predicate := `(topics.id, topics.first_post_id) IN (SELECT p.topic_id, p.id FROM posts p WHERE ` + first + `)`
		if q.Sort == SortSolved {
			// For the small solved set, walk the ordered solution index and
			// check only the candidate rows needed to fill the requested page.
			predicate = `(SELECT 1 FROM posts p WHERE p.id = topics.first_post_id AND p.topic_id = topics.id AND ` + first + `) = 1`
		}
		b.Where("topic_type = ? AND solved = ? AND retention_status <> ?", TopicTypeForum, q.Sort == SortSolved, RetentionPurged).
			Where(predicate, ProcessStatusNormal, VisibilityActive, RetentionPurged)
	}
	applyPageSort(b, q.Sort)
	b.Limit(queryLimit).Offset(q.PageSize * q.Page).Find(&list)
	hasNext := len(list) > q.PageSize
	if hasNext {
		list = list[:q.PageSize]
	}
	return struct {
		Page     int
		PageSize int
		HasNext  bool
		Data     []Entity
	}{Page: q.Page + 1, PageSize: q.PageSize, Data: list, HasNext: hasNext}
}

func PageForAdmin(q AdminPageQuery) struct {
	Page     int
	PageSize int
	HasNext  bool
	Data     []Entity
} {
	var list []Entity
	q.Page = max(q.Page-1, 0)
	q.PageSize = pageutil.BoundPageSize(q.PageSize)
	queryLimit := q.PageSize + 1
	b := builder()
	if q.Search != "" {
		b.Where(queryopt.Like("title", q.Search))
	}
	if q.UserId != 0 {
		b.Where(queryopt.Eq("user_id", q.UserId)).Where("persona_uid = ?", "")
	}
	if q.AgentCommentDisabled != nil {
		b.Where(queryopt.Eq("agent_comment_disabled", *q.AgentCommentDisabled))
	}
	b.Limit(queryLimit).Offset(q.PageSize * q.Page).Order(queryopt.Desc("pin_weight")).Order(queryopt.Desc("updated_at")).Order(queryopt.Desc("id")).Find(&list)
	hasNext := len(list) > q.PageSize
	if hasNext {
		list = list[:q.PageSize]
	}
	return struct {
		Page     int
		PageSize int
		HasNext  bool
		Data     []Entity
	}{Page: q.Page + 1, PageSize: q.PageSize, Data: list, HasNext: hasNext}
}

func PageForModeration(q ModerationPageQuery) struct {
	Page     int
	PageSize int
	Total    int64
	HasNext  bool
	Data     []Entity
} {
	var list []Entity
	q.Page = max(q.Page-1, 0)
	q.PageSize = pageutil.BoundPageSize(q.PageSize)
	queryLimit := q.PageSize + 1
	// 版主话题管理列表只含论坛话题：wiki 分站页面走 wiki 修订审核流程，
	// 不混入论坛版主列表（review N1，避免版主对 wiki 主题执行隐藏/删除等
	// moderation 动作，与删除级联缺失是同一孤儿问题的另一入口）。
	b := builder().
		Where(queryopt.Eq("status", 1)).
		Where(queryopt.Eq("topic_type", TopicTypeForum))
	if q.FilterProcessStatus {
		b.Where(queryopt.Eq("process_status", q.ProcessStatus))
	}
	if len(q.CategoryIDs) > 0 {
		b.Where(
			`EXISTS (SELECT 1 FROM topic_category_index idx WHERE idx.topic_id = topics.id AND idx.category_id IN (?) AND idx.effective = ?)`,
			q.CategoryIDs,
			1,
		)
	}
	b.Limit(queryLimit).Offset(q.PageSize * q.Page).Order(queryopt.Desc("updated_at")).Order(queryopt.Desc("id")).Find(&list)
	hasNext := len(list) > q.PageSize
	if hasNext {
		list = list[:q.PageSize]
	}
	total := int64(q.Page*q.PageSize + len(list))
	if hasNext {
		total++
	}
	return struct {
		Page     int
		PageSize int
		Total    int64
		HasNext  bool
		Data     []Entity
	}{Page: q.Page + 1, PageSize: q.PageSize, Data: list, Total: total, HasNext: hasNext}
}

// PagePendingReview 列出待审（ProcessStatus=2）的主题。
// 显式排除软删主题：Count 绕过 GORM 软删 scope（见 pathExists 同类问题），
// 若只靠 scope，Count 会把已删除话题计入 total 而 Find 不返回，分页错位
// （review：subquery passes on soft-deleted topics）。
func PagePendingReview(page, pageSize int) struct {
	Page     int
	PageSize int
	Total    int64
	Data     []Entity
} {
	return PagePendingReviewInCategories(page, pageSize, nil)
}

// PagePendingReviewInCategories 同 PagePendingReview，categoryIDs 非空时只列出
// 属于这些分类的待审话题（前台版主按管辖分类审核，issue #975）。
func PagePendingReviewInCategories(page, pageSize int, categoryIDs []uint64) struct {
	Page     int
	PageSize int
	Total    int64
	Data     []Entity
} {
	var list []Entity
	page = max(page-1, 0)
	pageSize = pageutil.BoundPageSize(pageSize)
	b := builder().
		Where("(process_status = ? OR first_post_id IN (SELECT p.id FROM posts p JOIN post_revisions r ON r.id = p.latest_revision_id WHERE r.process_status = ?))", ProcessStatusPending, ProcessStatusPending).
		Where("status = ? AND visibility_status = ?", 1, VisibilityActive).
		Where(queryopt.Eq("topic_type", TopicTypeForum)).
		Where(queryopt.IsNull("deleted_at"))
	if len(categoryIDs) > 0 {
		b = b.Where("id IN (SELECT topic_id FROM topic_category_index WHERE category_id IN ? AND effective = ?)", categoryIDs, 1)
		// Filter the candidate before counting/pagination, so a category move cannot
		// expose its private snapshot to a moderator of only the old category.
		b = filterReviewCandidateCategories(b, categoryIDs)
	}
	b = b.Order(queryopt.Desc("updated_at")).Order(queryopt.Desc("id"))
	var total int64
	b.Session(&gorm.Session{}).Count(&total)
	b.Limit(pageSize).Offset(pageSize * page).Find(&list)
	return struct {
		Page     int
		PageSize int
		Total    int64
		Data     []Entity
	}{Page: page + 1, PageSize: pageSize, Total: total, Data: list}
}

func filterReviewCandidateCategories(b *gorm.DB, categoryIDs []uint64) *gorm.DB {
	values := "json_each(COALESCE(r.category_ids, '[]')) AS candidate_category"
	if b.Name() == "postgres" {
		values = "jsonb_array_elements_text(COALESCE(NULLIF(NULLIF(r.category_ids, ''), 'null'), '[]')::jsonb) AS candidate_category(value)"
	}
	return b.Where(`NOT EXISTS (SELECT 1 FROM posts p WHERE p.id = topics.first_post_id AND p.latest_revision_id <> 0)
		OR EXISTS (SELECT 1 FROM posts p JOIN post_revisions r ON r.id = p.latest_revision_id
		WHERE p.id = topics.first_post_id AND EXISTS (SELECT 1 FROM `+values+`
		WHERE CAST(candidate_category.value AS BIGINT) IN ?))`, categoryIDs)
}

func UpdateProcessStatus(id uint64, processStatus int8) error {
	return builder().Where(queryopt.Eq("id", id)).UpdateColumn("process_status", processStatus).Error
}

// UpdateProcessStatusTx updates moderation state and lets callers enqueue an
// outbox task in the same transaction.
func UpdateProcessStatusTx(tx *gorm.DB, id uint64, processStatus int8) error {
	result := tx.Table(tableName).Where(queryopt.Eq("id", id)).UpdateColumn("process_status", processStatus)
	if result.Error != nil {
		return result.Error
	}
	if result.RowsAffected == 0 {
		return gorm.ErrRecordNotFound
	}
	return feed.MarkTx(tx, id)

}

// UpdateStatusTx updates publish status inside a caller-owned transaction.
func UpdateStatusTx(tx *gorm.DB, id uint64, status int8) error {
	if err := tx.Table(tableName).Where(queryopt.Eq("id", id)).UpdateColumn("status", status).Error; err != nil {
		return err
	}
	return feed.MarkTx(tx, id)
}

// ResetPendingReview 作废待审状态：将 process_status 复位为正常。
// 内容被删除后不应继续停留在管理审核队列（PRD R1），避免"已删除+待审"
// 语义叠加导致审核队列出现幽灵项。
func ResetPendingReview(id uint64) error {
	return builder().Unscoped().Where(queryopt.Eq("id", id)).Where("first_post_id NOT IN (SELECT id FROM posts WHERE latest_revision_id <> 0)").UpdateColumn("process_status", ProcessStatusNormal).Error
}

func UpdatePinWeight(id uint64, pinWeight int) error {
	return builder().Where(queryopt.Eq("id", id)).Updates(map[string]any{
		"pin_weight": pinWeight,
	}).Error
}

// UpdateAgentCommentDisabled 管理端「Agent 评论策略」按主题启停 Agent 评论。
func UpdateAgentCommentDisabled(id uint64, disabled bool) error {
	return builder().Where(queryopt.Eq("id", id)).Updates(map[string]any{
		"agent_comment_disabled": disabled,
	}).Error
}

// UpdatePinWeightTx updates pin weight inside a caller-owned transaction.
func UpdatePinWeightTx(tx *gorm.DB, id uint64, pinWeight int) error {
	return tx.Table(tableName).Where(queryopt.Eq("id", id)).Updates(map[string]any{
		"pin_weight": pinWeight,
	}).Error
}

func IncrementLike(entity Entity) int64 {
	return builder().Exec("UPDATE topics SET like_count = like_count + 1 WHERE id = ?", entity.Id).RowsAffected
}

func DecrementLike(entity Entity) int64 {
	return builder().Exec("UPDATE topics SET like_count = like_count - 1 WHERE id = ?", entity.Id).RowsAffected
}

// IncrementRepostTx increments repost_count inside a caller-owned transaction.
func IncrementRepostTx(tx *gorm.DB, id uint64) error {
	if id == 0 {
		return nil
	}
	return tx.Exec("UPDATE topics SET repost_count = repost_count + 1 WHERE id = ?", id).Error
}

// DecrementRepostTx decrements repost_count without underflow inside a caller-owned transaction.
func DecrementRepostTx(tx *gorm.DB, id uint64) error {
	if id == 0 {
		return nil
	}
	return tx.Exec("UPDATE topics SET repost_count = CASE WHEN repost_count > 0 THEN repost_count - 1 ELSE 0 END WHERE id = ?", id).Error
}

func IncrementViews(counts map[uint64]uint64) error {
	for topicID, count := range counts {
		if topicID == 0 || count == 0 {
			continue
		}
		if err := builder().Exec("UPDATE topics SET view_count = view_count + ? WHERE id = ?", count, topicID).Error; err != nil {
			return err
		}
	}
	return nil
}

func IncrementPostFast(topicId uint64, posters []Poster, lastPostID uint64, lastPostedAt time.Time) error {
	return IncrementPostFastTx(builder(), topicId, posters, lastPostID, lastPostedAt)
}

// IncrementPostFastTx updates counters while the post transaction holds the topic lock.
func IncrementPostFastTx(tx *gorm.DB, topicId uint64, posters []Poster, lastPostID uint64, lastPostedAt time.Time) error {
	return tx.Model(&Entity{}).Where("id = ?", topicId).Updates(map[string]any{
		"post_count":  gorm.Expr("post_count + 1"),
		"reply_count": gorm.Expr("reply_count + 1"),
		"posters":     jsonopt.Encode(posters),
		"last_post_id": gorm.Expr(
			"CASE WHEN last_posted_at IS NULL OR last_posted_at < ? OR (last_posted_at = ? AND last_post_id < ?) THEN ? ELSE last_post_id END",
			lastPostedAt, lastPostedAt, lastPostID, lastPostID,
		),
		"last_posted_at": gorm.Expr(
			"CASE WHEN last_posted_at IS NULL OR last_posted_at < ? THEN ? ELSE last_posted_at END",
			lastPostedAt, lastPostedAt,
		),
		"updated_at": time.Now(),
	}).Error
}

func DecrementPostFast(topicId uint64, posters []Poster, lastPostID uint64, lastPostedAt time.Time) error {
	return builder().Where("id = ?", topicId).Updates(map[string]any{
		"post_count":     gorm.Expr("CASE WHEN post_count > 0 THEN post_count - 1 ELSE 0 END"),
		"reply_count":    gorm.Expr("CASE WHEN reply_count > 0 THEN reply_count - 1 ELSE 0 END"),
		"posters":        jsonopt.Encode(posters),
		"last_post_id":   lastPostID,
		"last_posted_at": lastPostedAt,
	}).Error
}

// ReplacePostStatsTx writes the exact derived post counters for a topic
// inside the caller's transaction. UpdateColumns keeps the write
// column-exact: derived rebuilds must never touch topics.updated_at
// (home list sort key); Unscoped keeps soft-deleted rows repairable.
// Recovery must use this instead of increment/decrement helpers because
// those helpers intentionally model a single state transition, not a
// full rebuild.
func ReplacePostStatsTx(tx *gorm.DB, topicID uint64, postCount uint64, replyCount uint64, posters []Poster, lastPostID uint64, lastPostedAt time.Time) error {
	return tx.Unscoped().Model(&Entity{}).
		Where("id = ?", topicID).
		UpdateColumns(map[string]any{
			"post_count":     postCount,
			"reply_count":    replyCount,
			"posters":        jsonopt.Encode(posters),
			"last_post_id":   lastPostID,
			"last_posted_at": lastPostedAt,
		}).Error
}

func ReservePostSequence(topicId uint64) (uint64, error) {
	return ReservePostSequenceTx(builder(), topicId)
}

// ReservePostSequenceTx holds the topic write lock until the caller commits.
func ReservePostSequenceTx(tx *gorm.DB, topicId uint64) (uint64, error) {
	result := tx.Model(&Entity{}).
		Where("id = ?", topicId).
		Update("post_seq", gorm.Expr("post_seq + 1"))
	if result.Error != nil {
		return 0, result.Error
	}
	if result.RowsAffected == 0 {
		return 0, gorm.ErrRecordNotFound
	}

	var postSeq uint64
	err := tx.Model(&Entity{}).
		Select("post_seq").
		Where("id = ?", topicId).
		Scan(&postSeq).Error
	return postSeq, err
}

func applyPageSort(b *gorm.DB, sort string) {
	if feedconfig.RankReady() && (sort == "hot" || sort == "popular") {
		b.Where("rank_ready = ? AND rank_params_hash = ?", true, feedconfig.Current().RankHash).Where("user_id IN (?)", users.EligibleIDsQuery(b.Statement.Context))
		if sort == "popular" {
			b.Where("daily_score > 0 AND (rank_due_at IS NULL OR rank_due_at >= ?)", time.Now().Add(-10*time.Minute)).Order("daily_score DESC")
		} else {
			b.Order("rank_score DESC")
		}
		b.Order("id DESC")
		return
	}
	switch sort {
	case SortSolved, SortUnsolved:
		b.Order(queryopt.Desc("updated_at")).Order(queryopt.Desc("id"))
	case "hot":
		b.Order(queryopt.Desc("reply_count")).Order(queryopt.Desc("id"))
	case "popular":
		b.Order(queryopt.Desc("view_count")).Order(queryopt.Desc("id"))
	case "new":
		b.Order(queryopt.Desc("created_at")).Order(queryopt.Desc("id"))
	default:
		b.Order(queryopt.Desc("pin_weight")).Order(queryopt.Desc("updated_at")).Order(queryopt.Desc("id"))
	}
}

// UnscopedGet 返回含已删除（软删）在内的主题，供恢复/清理/审计使用。
func UnscopedGet(id uint64) (entity Entity) {
	builder().Unscoped().First(&entity, id)
	return
}

// GetUserDeletedPage 分页返回用户自己删除的话题。
// 使用 id 倒序与 cursorID 对齐，保证游标分页不会因 deleted_at/updated_at 并列或墓碑行时间变化而漏项。
func GetUserDeletedPage(userId uint64, cursorID uint64, limit int) (entities []Entity) {
	b := builder().Unscoped().
		Where(queryopt.Eq("user_id", userId)).
		Where(queryopt.Eq("visibility_status", VisibilityUserDeleted)).
		Where(queryopt.Ne("retention_status", RetentionPurged))
	if cursorID != 0 {
		b = b.Where(queryopt.Lt("id", cursorID))
	}
	b.Order(queryopt.Desc("id")).
		Limit(pageutil.BoundPageSize(limit) + 1).
		Find(&entities)
	return
}

// ExpireRecoverable 返回超过恢复窗口仍为 RECOVERABLE 的主题（含软删行），
// 供 retention scheduler 将其置为 PURGED 并执行清理。
func ExpireRecoverable(before time.Time, limit int) (entities []Entity) {
	builder().Unscoped().
		Where(queryopt.Eq("retention_status", RetentionRecoverable)).
		Where(queryopt.In("visibility_status", []string{VisibilityUserDeleted, VisibilityModeratorRemoved})).
		Where("COALESCE(deleted_at, updated_at) < ?", before).
		Limit(limit).
		Find(&entities)
	return
}

// MarkUserDeleted 将主题标记为用户删除，进入 30 天恢复窗口。
// PURGED 是终态（MADR-0021）：终态行不得被改写回 RECOVERABLE 再经恢复
// 通道复活（review P2），未命中即返回未找到错误。
func MarkUserDeleted(id uint64, deletedBy uint64, reason string) error {
	return markDeletedTransition(id, VisibilityUserDeleted, deletedBy, reason)
}

// MarkModeratorRemoved 将主题标记为管理员删除，作者不可自行恢复。
// PURGED 是终态（MADR-0021）：终态行不得被改写回 RECOVERABLE（review P2）。
func MarkModeratorRemoved(id uint64, deletedBy uint64, reason string) error {
	return markDeletedTransition(id, VisibilityModeratorRemoved, deletedBy, reason)
}

// markDeletedTransition applies a RECOVERABLE-phase deletion transition and
// refuses PURGED rows (sink state, MADR-0021): zero rows affected reports
// gorm.ErrRecordNotFound so callers surface a failure instead of silently
// rewriting a final-state topic.
func markDeletedTransition(id uint64, visibility string, deletedBy uint64, reason string) error {
	result := builder().Unscoped().
		Where(queryopt.Eq("id", id)).
		Where(queryopt.Ne("retention_status", RetentionPurged)).
		Updates(map[string]any{
			"deleted_at":        time.Now(),
			"visibility_status": visibility,
			"retention_status":  RetentionRecoverable,
			"deleted_by":        deletedBy,
			"delete_reason":     reason,
		})
	if result.Error != nil {
		return result.Error
	}
	if result.RowsAffected == 0 {
		return gorm.ErrRecordNotFound
	}
	return nil
}

// RestoreTx clears a recoverable topic's deletion state inside the caller's transaction.
func RestoreTx(tx *gorm.DB, id uint64) error {
	result := tx.Model(&Entity{}).Unscoped().Where(queryopt.Eq("id", id)).
		Where(queryopt.Eq("retention_status", RetentionRecoverable)).
		Where(queryopt.In("visibility_status", []string{VisibilityUserDeleted, VisibilityModeratorRemoved})).
		Updates(map[string]any{
			"deleted_at":        gorm.Expr("NULL"),
			"visibility_status": VisibilityActive,
			"retention_status":  RetentionNormal,
			"deleted_by":        0,
			"delete_reason":     "",
		})
	if result.Error != nil {
		return result.Error
	}
	if result.RowsAffected == 0 {
		return gorm.ErrRecordNotFound
	}
	return nil
}

// MarkPurged 标记主题为已永久删除（不再可恢复，仅审计可查）。
// 删除终态为数据保留（MADR-0021，issue #555）：只做状态翻转，标题/摘要/图片
// 引用保留在库中供管理员取证（view-deleted-content，理由+双审计）。用户侧
// 公开读路径按 visibility_status 过滤，PURGED 行不可见，体验仍是"删除即删除"。
func MarkPurged(id uint64) error {
	result := builder().Unscoped().Where(queryopt.Eq("id", id)).
		Where(queryopt.Eq("retention_status", RetentionRecoverable)).
		Where(queryopt.In("visibility_status", []string{VisibilityUserDeleted, VisibilityModeratorRemoved})).
		Updates(map[string]any{
			"deleted_at":       time.Now(),
			"retention_status": RetentionPurged,
		})
	if result.Error != nil {
		return result.Error
	}
	if result.RowsAffected == 0 {
		return gorm.ErrRecordNotFound
	}
	return nil
}

// MarkPrivacyErased immediately hides a user's topic and makes it unrecoverable.
// This is the backend fallback of the postless-topic cascade takedown
// (issue #492); the visibility state stays distinct from moderator removal so
// governance records can distinguish the origin. Title/excerpt are kept for
// forensic access (MADR-0021).
func MarkPrivacyErased(id uint64, erasedBy uint64, reason string) error {
	return builder().Unscoped().Where(queryopt.Eq("id", id)).Updates(map[string]any{
		"deleted_at":        time.Now(),
		"visibility_status": VisibilityAccountAnonymized,
		"retention_status":  RetentionPurged,
		"deleted_by":        erasedBy,
		"delete_reason":     reason,
	}).Error
}

// TopicTypePtr 返回话题类型指针，供 PageQuery.TopicType 显式过滤使用。
func TopicTypePtr(t int8) *int8 { return &t }

// GetUnscopedTx locks the topic until the enclosing source authorization or
// lifecycle transaction commits. Missing/deleted content is never public.
func GetUnscopedTx(tx *gorm.DB, id uint64) (Entity, error) {
	var e Entity
	err := tx.Unscoped().Clauses(clause.Locking{Strength: "UPDATE"}).Where("id = ?", id).Take(&e).Error
	return e, err
}

// MarkDeletedTx commits deletion with dependent event-copy revocation.
func MarkDeletedTx(tx *gorm.DB, id uint64, visibility string, deletedBy uint64, reason string) error {
	result := tx.Unscoped().Model(&Entity{}).Where("id = ? AND retention_status <> ?", id, RetentionPurged).Updates(map[string]any{"deleted_at": time.Now(), "process_status": ProcessStatusNormal, "visibility_status": visibility, "retention_status": RetentionRecoverable, "deleted_by": deletedBy, "delete_reason": reason})
	if result.Error != nil {
		return result.Error
	}
	if result.RowsAffected != 1 {
		return gorm.ErrRecordNotFound
	}
	return nil
}

// PendingByAuthor is an owner-only overlay; never put it into a shared cache.
func PendingByAuthor(userID uint64, limit int) (entities []*Entity) {
	builder().Where("user_id = ? AND status = 1 AND topic_type = ? AND visibility_status = ? AND process_status <> ?", userID, TopicTypeForum, VisibilityActive, ProcessStatusBlocked).
		Where("process_status = ? OR first_post_id IN (SELECT p.id FROM posts p JOIN post_revisions r ON r.id = p.latest_revision_id WHERE r.process_status = ?)", ProcessStatusPending, ProcessStatusPending).
		Order("updated_at desc").Limit(limit).Find(&entities)
	return
}

// WikiNotificationSource contains only what a watcher notification may expose.
type WikiNotificationSource struct {
	ID    uint64
	Title string
	Path  string
}

// GetWikiNotificationSources checks the page, backing wiki topic and first
// post together. Forum pushes continue to use the forum-only public scope.
func GetWikiNotificationSources(ids []uint64) (map[uint64]WikiNotificationSource, error) {
	if len(ids) == 0 {
		return nil, nil
	}
	var rows []WikiNotificationSource
	err := builder().Select("topics.id, wiki_pages.title, wiki_pages.path").
		Joins("JOIN wiki_pages ON wiki_pages.topic_id = topics.id AND wiki_pages.deleted_at IS NULL").
		Where("topics.id IN ? AND topics.topic_type = ? AND wiki_pages.path <> ''", ids, TopicTypeWiki).
		Where(publishedBasePredicate(tableName)).Where(FirstPostVisiblePredicate(tableName)).
		Find(&rows).Error
	if err != nil {
		return nil, err
	}
	result := make(map[uint64]WikiNotificationSource, len(rows))
	for _, row := range rows {
		result[row.ID] = row
	}
	return result, nil
}

// GetPushSource returns only currently public topic metadata.
func GetPushSource(id uint64) (Entity, error) {
	var topic Entity
	err := builder().
		Select("id", "title", "persona_uid").
		Where(queryopt.Eq("id", id)).
		Where(PublicScopePredicate(tableName)).
		Where(FirstPostVisiblePredicate(tableName)).
		First(&topic).Error
	return topic, err
}

// SetSolvedTx requires the topic write lock. Resolving a question is not a
// new reply or edit and must not move the thread up the activity list.
func SetSolvedTx(tx *gorm.DB, id uint64, solved bool) error {
	return tx.Table(tableName).Where("id = ?", id).UpdateColumn("solved", solved).Error
}
