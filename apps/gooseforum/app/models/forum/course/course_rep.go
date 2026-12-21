package course

import (
	"context"
	"strings"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/queryopt"
	"gorm.io/gorm"
)

// ---- Course ----

// GetCourse 按主键读取课程（含 soft-delete 过滤）。
func GetCourse(id uint64) (entity Entity) {
	courseBuilder().First(&entity, id)
	return
}

// GetCourseByIdTx 事务内按主键读取课程（含 soft-delete 过滤），未命中返回零值。
func GetCourseByIdTx(tx *gorm.DB, id uint64) (entity Entity) {
	tx.Table(tableName).Where("id = ?", id).First(&entity)
	return
}

// GetCourseByPrimaryCode 按主课号精确查找（含 soft-delete 过滤）。
// 复合身份模型下同 code 多教师会产生多行；无教师参数时返回 id 最小的一行。
func GetCourseByPrimaryCode(code string) (entity Entity, err error) {
	return GetCourseByPrimaryCodeTx(courseBuilder(), code)
}

// GetCourseByPrimaryCodeTx 事务内按主课号精确查找，能看到同一事务内未提交的写入。
func GetCourseByPrimaryCodeTx(tx *gorm.DB, code string) (entity Entity, err error) {
	err = tx.Where(queryopt.Eq("primary_code", code)).Order("id ASC").First(&entity).Error
	return
}

// GetCourseByCodeTeacherTx 事务内按 (primary_code, teacher_id) 复合身份查找。
// teacherId 为 0 时匹配无教师行（teacher_id = 0）。
func GetCourseByCodeTeacherTx(tx *gorm.DB, code string, teacherId uint64) (entity Entity, err error) {
	err = tx.
		Where(queryopt.Eq("primary_code", code)).
		Where(queryopt.Eq("teacher_id", teacherId)).
		First(&entity).Error
	return
}

// ListCoursesByPrimaryCodes 按主课号批量查找可见课程（PK P13 课评摘要匹配用）。
// 与 ListCourses 一致过滤 StatusVisible：公开的课评摘要不得泄漏 CourseManager 隐藏的课程。
func ListCoursesByPrimaryCodes(codes []string) (entities []Entity, err error) {
	if len(codes) == 0 {
		return []Entity{}, nil
	}
	err = courseBuilder().
		Where(queryopt.Eq("status", StatusVisible)).
		Where(queryopt.In("primary_code", codes)).
		Find(&entities).Error
	return
}

// ListVisibleCoursesByTeamKey 返回同 team_key 的其他可见课程卡（team scope 读时聚合用）。
// 团队目标 = team_key 非空的若干 (code, teacher) 卡共享；排除自身，按 id 升序稳定排序。
func ListVisibleCoursesByTeamKey(teamKey string, excludeCourseId uint64) ([]Entity, error) {
	var entities []Entity
	if teamKey == "" {
		return entities, nil
	}
	err := courseBuilder().
		Where(queryopt.Eq("status", StatusVisible)).
		Where(queryopt.Eq("team_key", teamKey)).
		Where(queryopt.Ne("id", excludeCourseId)).
		Order("id ASC").
		Find(&entities).Error
	return entities, err
}

// ListCourseQuery 课程目录筛选条件。
type ListCourseQuery struct {
	// CandidateIDs narrows a Meilisearch match set. nil means no candidate filter; empty means no matches.
	CandidateIDs []uint64
	Keyword      string   // 名称/课号/别名/教师（归一化前缀或包含）
	Department   []string // 院系精确（多值取并集，任一命中）
	TermCode     []string // 学期（通过 offering 关联，多值取并集）
	Campus       []string // 校区（通过 offering 关联，多值取并集）
	Instructor   []string // 教师姓名包含（%v% LIKE course_instructor.name/归一化/拼音/首字母，多值取并集）
	HasReview    bool     // 仅看有评价（course_review_stats.review_count > 0）
	SortBy       string   // rating / reviewCount 降序，追加 Asc 升序；无评分的课程在评分排序时始终排末尾
	Page         int
	Size         int
	// IncludeHidden 为 true 时不过滤 status（管理端查看隐藏课程）；false 仅返回可见课程。
	IncludeHidden bool
}

// ListCourses 返回课程列表（canonical course 一页），并返回总条数。
// 前台默认排序：有可见评价的课程优先（仅排序不筛选，无评论课程仍排在后面），
// 组内保持 id 倒序；管理端（IncludeHidden=true）保持 id 倒序。两组排序键均为全序，
// 分页稳定（OFFSET 分页不因排序键重复产生抖动）。
func ListCourses(q ListCourseQuery) (entities []Entity, total int64, err error) {
	return ListCoursesContext(context.Background(), q)
}

func ListCoursesContext(ctx context.Context, q ListCourseQuery) (entities []Entity, total int64, err error) {
	if err = ctx.Err(); err != nil {
		return
	}
	if q.CandidateIDs != nil && len(q.CandidateIDs) == 0 {
		return []Entity{}, 0, nil
	}

	b := courseBuilder().WithContext(ctx).Where("course.deleted_at IS NULL")
	if q.CandidateIDs != nil {
		b = b.Where("course.id IN ?", q.CandidateIDs)
	}
	if !q.IncludeHidden {
		b = b.Where(queryopt.Eq("status", StatusVisible))
	}
	if len(q.Department) > 0 {
		b = b.Where(queryopt.In("department", q.Department))
	}
	if q.Keyword != "" {
		kw := "%" + q.Keyword + "%"
		b = b.Where(
			`(normalized_name LIKE ? OR primary_code LIKE ? OR name_pinyin LIKE ? OR name_initials LIKE ?
OR EXISTS (SELECT 1 FROM course_offering WHERE course_offering.course_id = course.id AND course_offering.deleted_at IS NULL AND course_offering.status = ? AND LOWER(course_offering.class_code) LIKE ?)
OR EXISTS (SELECT 1 FROM course_alias WHERE course_alias.course_id = course.id AND course_alias.deleted_at IS NULL AND (course_alias.value LIKE ? OR course_alias.normalized_value LIKE ?))
OR EXISTS (
	SELECT 1 FROM course_offering
	JOIN course_offering_instructor ON course_offering_instructor.offering_id = course_offering.id
	JOIN course_instructor ON course_instructor.id = course_offering_instructor.instructor_id AND course_instructor.deleted_at IS NULL
	WHERE course_offering.course_id = course.id AND course_offering.deleted_at IS NULL AND course_offering.status = ?
	  AND (course_instructor.name LIKE ? OR course_instructor.normalized_name LIKE ? OR course_instructor.name_pinyin LIKE ? OR course_instructor.name_initials LIKE ?)
))`,
			kw, kw, kw, kw, OfferingStatusVisible, kw, kw, kw, OfferingStatusVisible, kw, kw, kw, kw,
		)
	}
	if len(q.Instructor) > 0 {
		var conds []string
		var args []any
		for _, insName := range q.Instructor {
			ins := "%" + escapeLike(insName) + "%"
			conds = append(conds, `(course_instructor.name LIKE ? ESCAPE '!' OR course_instructor.normalized_name LIKE ? ESCAPE '!' OR course_instructor.name_pinyin LIKE ? ESCAPE '!' OR course_instructor.name_initials LIKE ? ESCAPE '!')`)
			args = append(args, ins, ins, ins, ins)
		}
		condSQL := "(" + strings.Join(conds, " OR ") + ")"
		baseArgs := append([]any{OfferingStatusVisible}, args...)
		b = b.Where(`EXISTS (
	SELECT 1 FROM course_offering
	JOIN course_offering_instructor ON course_offering_instructor.offering_id = course_offering.id
	JOIN course_instructor ON course_instructor.id = course_offering_instructor.instructor_id AND course_instructor.deleted_at IS NULL
	WHERE course_offering.course_id = course.id AND course_offering.deleted_at IS NULL AND course_offering.status = ?
	  AND `+condSQL+`
)`, baseArgs...)
	}
	if q.HasReview {
		b = b.Where(`EXISTS (SELECT 1 FROM course_review_stats WHERE course_review_stats.course_id = course.id AND course_review_stats.review_count > 0 AND course_review_stats.deleted_at IS NULL)`)
	}
	if len(q.TermCode) > 0 || len(q.Campus) > 0 {
		ob := offeringBuilder().WithContext(ctx)
		if len(q.TermCode) > 0 {
			ob = ob.Where("term_id IN (SELECT id FROM course_term WHERE code IN (?))", q.TermCode)
		}
		if len(q.Campus) > 0 {
			ob = ob.Where(queryopt.In("campus", q.Campus))
		}
		sub := ob.Select("course_id")
		b = b.Where("course.id IN (?)", sub)
	}
	if err = b.Count(&total).Error; err != nil {
		return
	}
	if q.Size <= 0 {
		q.Size = 20
	}
	if q.Size > 50 {
		q.Size = 50
	}
	if q.Page <= 0 {
		q.Page = 1
	}
	// 先排序再分页。统计表每门课只有一行，同值按 id 倒序保证分页稳定。
	// 仅使用固定排序表达式，未识别的参数回退到默认顺序。
	const statsJoin = "LEFT JOIN course_review_stats s ON s.course_id = course.id AND s.deleted_at IS NULL"
	const ratingOrder = "CASE WHEN s.rating_count > 0 THEN 0 ELSE 1 END ASC, s.rating_sum * 1.0 / NULLIF(s.rating_count, 0)"
	switch q.SortBy {
	case "rating":
		b = b.Joins(statsJoin).Order(ratingOrder + " DESC, course.id DESC")
	case "ratingAsc":
		b = b.Joins(statsJoin).Order(ratingOrder + " ASC, course.id DESC")
	case "reviewCount":
		b = b.Joins(statsJoin).Order("COALESCE(s.review_count, 0) DESC, course.id DESC")
	case "reviewCountAsc":
		b = b.Joins(statsJoin).Order("COALESCE(s.review_count, 0) ASC, course.id DESC")
	default:
		if q.IncludeHidden {
			b = b.Order("course.id DESC")
		} else {
			b = b.Joins(statsJoin).Order("CASE WHEN s.review_count > 0 THEN 0 ELSE 1 END ASC, course.id DESC")
		}
	}
	err = b.Offset((q.Page - 1) * q.Size).Limit(q.Size).Find(&entities).Error
	return
}

// escapeLike 转义 LIKE 模式中的通配符（%/_）与转义字符（!）本身，
// 配合 ESCAPE '!' 使输入按字面匹配，避免 %/_ 改变搜索语义。
// 用 '!' 而非 '\' 作转义字符，规避 MySQL/SQLite/PostgreSQL 三方言
// 对反斜杠字符串字面量的解析差异（MySQL 需 '\\'，SQLite/PG 需 '\'）。
func escapeLike(s string) string {
	return strings.NewReplacer("!", "!!", "%", "!%", "_", "!_").Replace(s)
}

// ListDistinctDepartments 返回所有可见课程的去重院系列表（非空、按字典序），供目录页筛选下拉。
func ListDistinctDepartments() ([]string, error) {
	return ListDistinctDepartmentsContext(context.Background())
}

func ListDistinctDepartmentsContext(ctx context.Context) ([]string, error) {
	var departments []string
	err := courseBuilder().WithContext(ctx).
		Where(queryopt.Eq("status", StatusVisible)).
		Where(queryopt.IsNull("deleted_at")).
		Where(queryopt.Ne("department", "")).
		Distinct().
		Order("department ASC").
		Pluck("department", &departments).Error
	return departments, err
}

// ListDistinctCampuses 返回所有可见课程关联开课实例的去重校区列表（非空、按字典序），
// 供目录页校区筛选下拉。与 ListCourses 的 campus 筛选一致，取 course_offering.campus 原始值，
// 保证 select 选项与筛选值域完全一致（不依赖 pk_campus 字典编码）。
func ListDistinctCampuses() ([]string, error) {
	return ListDistinctCampusesContext(context.Background())
}

func ListDistinctCampusesContext(ctx context.Context) ([]string, error) {
	var campuses []string
	err := offeringBuilder().WithContext(ctx).
		Joins("JOIN course ON course.id = course_offering.course_id AND course.deleted_at IS NULL AND course.status = ?", StatusVisible).
		Where(queryopt.Eq("course_offering.status", OfferingStatusVisible)).
		Where(queryopt.IsNull("course_offering.deleted_at")).
		Where(queryopt.Ne("course_offering.campus", "")).
		Distinct().
		Order("course_offering.campus ASC").
		Pluck("course_offering.campus", &campuses).Error
	return campuses, err
}

// ListAllCourses 按 id 升序 OFFSET 分页；在线索引刷新使用 ListCoursesAfterID。
func ListAllCourses(limit, offset int) (entities []Entity, err error) {
	if limit <= 0 {
		return []Entity{}, nil
	}
	err = courseBuilder().Order("id ASC").Offset(offset).Limit(limit).Find(&entities).Error
	return
}

// ListCoursesAfterID walks courses by primary key, so deletion of an earlier
// row cannot shift the next page. Hidden rows are included to keep scan progress
// independent of the search projection's visibility filter.
func ListCoursesAfterID(ctx context.Context, afterID uint64, limit int) (entities []Entity, err error) {
	if limit <= 0 {
		return []Entity{}, nil
	}
	err = courseBuilder().WithContext(ctx).Where("id > ?", afterID).Order("id ASC").Limit(limit).Find(&entities).Error
	return
}

// GetMapByIds 批量按 ID 查询课程，返回 id -> entity 映射（搜索 hydration 用）。
func GetMapByIds(ids []uint64) map[uint64]*Entity {
	result := make(map[uint64]*Entity, len(ids))
	if len(ids) == 0 {
		return result
	}
	var entities []Entity
	if err := courseBuilder().Where(queryopt.In("id", ids)).Find(&entities).Error; err != nil {
		return result
	}
	for i := range entities {
		result[entities[i].Id] = &entities[i]
	}
	return result
}

// ListCoursesByIDs 批量按 ID 查询课程并返回错误，供需要失败可见性的调用方使用
// （与静默吞错的 GetMapByIds 区分——管理端列表 hydration 在 DB 故障时应当报错
// 而非 200 + 全部 #id 降级，review P2）。
func ListCoursesByIDs(ids []uint64) ([]Entity, error) {
	if len(ids) == 0 {
		return []Entity{}, nil
	}
	var entities []Entity
	err := courseBuilder().Where(queryopt.In("id", ids)).Find(&entities).Error
	return entities, err
}

// ---- Alias ----

// GetAliasByNormalizedValue 按 (kind, normalized_value) 查找别名（跨课程冲突检测）。
func GetAliasByNormalizedValue(kind, value string) (entity AliasEntity, err error) {
	return GetAliasByNormalizedValueTx(aliasBuilder(), kind, value)
}

// GetAliasByNormalizedValueTx 事务内按 (kind, normalized_value) 查找别名。
func GetAliasByNormalizedValueTx(tx *gorm.DB, kind, value string) (entity AliasEntity, err error) {
	err = tx.
		Where(queryopt.Eq("kind", kind)).
		Where(queryopt.Eq("normalized_value", value)).
		First(&entity).Error
	return
}

func ListAliasesByCourse(courseId uint64) (entities []AliasEntity, err error) {
	err = aliasBuilder().Where(queryopt.Eq("course_id", courseId)).Order("id ASC").Find(&entities).Error
	return
}

// ListAliasesByCourseTx 事务内按课程返回别名（合并迁移用）。
func ListAliasesByCourseTx(tx *gorm.DB, courseId uint64) (entities []AliasEntity, err error) {
	err = tx.Table(aliasTableName).Where("course_id = ?", courseId).Order("id ASC").Find(&entities).Error
	return
}

// ListAliasesByCourses 批量返回多门课程的别名（避免列表页 N+1）。
func ListAliasesByCourses(courseIds []uint64) (entities []AliasEntity, err error) {
	return ListAliasesByCoursesContext(context.Background(), courseIds)
}

func ListAliasesByCoursesContext(ctx context.Context, courseIds []uint64) (entities []AliasEntity, err error) {
	if len(courseIds) == 0 {
		return []AliasEntity{}, nil
	}
	err = aliasBuilder().WithContext(ctx).
		Where(queryopt.In("course_id", courseIds)).
		Order("course_id ASC, id ASC").
		Find(&entities).Error
	return
}

// ---- Term ----

// GetTermByCode 按学期代码精确查找。
func GetTermByCode(code string) (entity TermEntity, err error) {
	return GetTermByCodeTx(termBuilder(), code)
}

// GetTermByCodeTx 事务内按学期代码精确查找，能看到同一事务内未提交的写入。
func GetTermByCodeTx(tx *gorm.DB, code string) (entity TermEntity, err error) {
	err = tx.Where(queryopt.Eq("code", code)).First(&entity).Error
	return
}

// ListTermsByIDs 批量返回学期（详情页 offering → term 名称）。
func ListTermsByIDs(ids []uint64) (entities []TermEntity, err error) {
	return ListTermsByIDsContext(context.Background(), ids)
}

func ListTermsByIDsContext(ctx context.Context, ids []uint64) (entities []TermEntity, err error) {
	if len(ids) == 0 {
		return []TermEntity{}, nil
	}
	err = termBuilder().WithContext(ctx).Where(queryopt.In("id", ids)).Find(&entities).Error
	return
}

// termDistinctColumns ListDistinctTerms 的投影与分组列。去重必须显式投影：SELECT *
// 会把 JOIN 表的列一并带入，而 PostgreSQL 要求 ORDER BY 表达式出现在投影中，且
// ORDER BY 为计算表达式时不允许 SELECT DISTINCT *（SQLite 宽松允许，因此该缺陷
// 只在 PostgreSQL 下暴露——生产用 PostgreSQL，本地与 CI 用 SQLite 时测不出来）。
const termDistinctColumns = "course_term.id, course_term.code, course_term.name, course_term.starts_on, course_term.ends_on, course_term.status, course_term.created_at, course_term.updated_at, course_term.deleted_at"

// termOrdering 学期排序表达式：标准学期码（数字开头）优先，组内按 starts_on 倒序
// （导入流程未写入 starts_on，生产全为 NULL，实际回退 code 字典序）；「其他」这类
// 上游同步无法解析的学期码排末尾。
// 目录页学期列表与开课实例查询必须共用同一表达式，否则同一门课在目录筛选与详情页
// 看到的学期先后不一致（ListDistinctTerms 的注释即承诺两者排序一致）。
// substr / BETWEEN 在 SQLite 与 PostgreSQL 下语义一致。
const termOrdering = "CASE WHEN substr(course_term.code, 1, 1) BETWEEN '0' AND '9' THEN 0 ELSE 1 END, COALESCE(CAST(course_term.starts_on AS TEXT), course_term.code) DESC"

// ListDistinctTerms 返回所有可见课程关联开课实例的去重学期列表，供目录页学期筛选下拉。
// 与 ListCourses 的 term 筛选（term_id 命中 course_term.code）同源：限定可见课程的可见 offering
// 及其 term_id，非空 code；按 starts_on 倒序（未设置时回退 code 字典序），与详情页开课列表的学期排序一致。
func ListDistinctTerms() ([]TermEntity, error) {
	return ListDistinctTermsContext(context.Background())
}

func ListDistinctTermsContext(ctx context.Context) ([]TermEntity, error) {
	return ListDistinctTermsTx(termBuilder().WithContext(ctx))
}

// ListDistinctTermsTx 与 ListDistinctTerms 同一条查询链，但接受指定连接/事务，
// 供 PostgreSQL 回归测试复用真实代码路径：本查询曾因 SELECT DISTINCT + 表达式排序
// 只在 PostgreSQL 下报错（SQLite 宽松通过，本地与 CI 的 SQLite 用例全绿），必须能
// 在真实 PostgreSQL 上回归，因此把它写成可注入连接的形态。
func ListDistinctTermsTx(tx *gorm.DB) ([]TermEntity, error) {
	var terms []TermEntity
	err := tx.
		Select(termDistinctColumns).
		Joins("JOIN course_offering ON course_offering.term_id = course_term.id AND course_offering.deleted_at IS NULL AND course_offering.status = ?", OfferingStatusVisible).
		Joins("JOIN course ON course.id = course_offering.course_id AND course.deleted_at IS NULL AND course.status = ?", StatusVisible).
		Where(queryopt.IsNull("course_term.deleted_at")).
		Where(queryopt.Ne("course_term.code", "")).
		Group(termDistinctColumns).
		Order(termOrdering).
		Find(&terms).Error
	return terms, err
}

// ---- Offering ----

// GetOffering 按 ID 读取开课实例（含软删除过滤）。
func GetOffering(id uint64) (entity OfferingEntity, err error) {
	err = offeringBuilder().Where("id = ?", id).First(&entity).Error
	return
}

// GetOfferingByTeachingClassIdTx 事务内按教学班 id 查找开课实例（含软删除过滤）。
// teaching_class_id 是物化链权威写入键（offering 权威源 = PK 物化链）。
func GetOfferingByTeachingClassIdTx(tx *gorm.DB, teachingClassId uint64) (entity OfferingEntity, err error) {
	err = tx.Table(offeringTableName).
		Where("teaching_class_id = ?", teachingClassId).
		Where("deleted_at IS NULL").
		First(&entity).Error
	return
}

// GetOfferingByTeachingClassId 按教学班 id 查找开课实例（含软删除过滤）。
func GetOfferingByTeachingClassId(teachingClassId uint64) (entity OfferingEntity, err error) {
	err = offeringBuilder().
		Where("teaching_class_id = ?", teachingClassId).
		First(&entity).Error
	return
}

// ListOfferingsByCourse 单课程的可见开课实例，按学期时间序（starts_on，回退 code）倒序。
func ListOfferingsByCourse(courseId uint64) (entities []OfferingEntity, err error) {
	err = offeringBuilder().
		Joins("LEFT JOIN course_term ON course_term.id = course_offering.term_id AND course_term.deleted_at IS NULL").
		Where(queryopt.Eq("course_offering.course_id", courseId)).
		Where(queryopt.Eq("course_offering.status", OfferingStatusVisible)).
		Order(termOrdering + ", course_offering.id ASC").
		Find(&entities).Error
	return
}

// ListOfferingIdsByCourseAllTx 事务内返回课程的全体开课实例 ID（含隐藏），级联删除用。
func ListOfferingIdsByCourseAllTx(tx *gorm.DB, courseId uint64) (ids []uint64, err error) {
	err = tx.Table(offeringTableName).
		Where(queryopt.Eq("course_id", courseId)).
		Where("deleted_at IS NULL").
		Pluck("id", &ids).Error
	return
}

// ListOfferingsByCourses 批量返回多门课程的开课实例（列表页避免 N+1）。
// 排序通过 term 的 starts_on（未设置时回退 code 字典序）保证学期时间序，不依赖自增 id。
func ListOfferingsByCourses(courseIds []uint64) (entities []OfferingEntity, err error) {
	return ListOfferingsByCoursesContext(context.Background(), courseIds)
}

func ListOfferingsByCoursesContext(ctx context.Context, courseIds []uint64) (entities []OfferingEntity, err error) {
	if len(courseIds) == 0 {
		return []OfferingEntity{}, nil
	}
	err = offeringBuilder().WithContext(ctx).
		Joins("LEFT JOIN course_term ON course_term.id = course_offering.term_id AND course_term.deleted_at IS NULL").
		Where(queryopt.In("course_offering.course_id", courseIds)).
		Where(queryopt.Eq("course_offering.status", OfferingStatusVisible)).
		Order("course_offering.course_id ASC, " + termOrdering + ", course_offering.id ASC").
		Find(&entities).Error
	return
}

// ListVisibleOfferingsByClassCodes 按班号批量查可见开课实例（P13 教学班级课评摘要用）。
// class_code 与 PK 教学班 code 对齐（如 11000101）；PK 侧可能带点（110001.01），
// 入参按去点归一化后匹配（与前端 normalizeClassCode 语义一致）；旧数据包导入的
// 班号可能为空，跳过。termId > 0 时只返回该学期（跨学期班号复用时 offering 不串学期）。
// 与其它公开 offering 查询一致 JOIN course 并过滤 course.status=Visible：
// 课程被 CourseManager 隐藏时其 offering 不得出现在公开响应。
func ListVisibleOfferingsByClassCodes(classCodes []string, termId uint64) (entities []OfferingEntity, err error) {
	unique := make([]string, 0, len(classCodes))
	seen := make(map[string]struct{}, len(classCodes))
	for _, code := range classCodes {
		code = strings.ReplaceAll(strings.TrimSpace(code), ".", "")
		if code == "" {
			continue
		}
		if _, ok := seen[code]; ok {
			continue
		}
		seen[code] = struct{}{}
		unique = append(unique, code)
	}
	if len(unique) == 0 {
		return []OfferingEntity{}, nil
	}
	b := offeringBuilder().
		Joins("JOIN course ON course.id = course_offering.course_id AND course.deleted_at IS NULL AND course.status = ?", StatusVisible).
		Joins("LEFT JOIN course_term ON course_term.id = course_offering.term_id AND course_term.deleted_at IS NULL").
		Where(queryopt.In("course_offering.class_code", unique)).
		Where(queryopt.Eq("course_offering.status", OfferingStatusVisible)).
		Where(queryopt.IsNull("course_offering.deleted_at"))
	if termId > 0 {
		b = b.Where(queryopt.Eq("course_offering.term_id", termId))
	}
	err = b.Order("course_offering.class_code ASC, " + termOrdering + ", course_offering.id ASC").
		Find(&entities).Error
	return
}

// ---- Instructor ----

// FindInstructorByNameDept 按 (normalized_name, department) 自然键查找教师。
func FindInstructorByNameDept(name, department string) (entity InstructorEntity, err error) {
	return FindInstructorByNameDeptTx(instructorBuilder(), name, department)
}

// FindInstructorByNameDeptTx 事务内按 (normalized_name, department) 自然键查找教师。
func FindInstructorByNameDeptTx(tx *gorm.DB, name, department string) (entity InstructorEntity, err error) {
	err = tx.
		Where(queryopt.Eq("normalized_name", name)).
		Where(queryopt.Eq("department", department)).
		First(&entity).Error
	return
}

// FindInstructorByCodeTx 事务内按 teacher_code（身份主锚）查找教师（过滤软删）。
// teacher_code 非唯一索引：多条重复时取 id 最小的一行保证确定性。
func FindInstructorByCodeTx(tx *gorm.DB, code string) (entity InstructorEntity, err error) {
	err = tx.
		Where(queryopt.Eq("teacher_code", code)).
		Where(queryopt.IsNull("deleted_at")).
		Order("id ASC").
		First(&entity).Error
	return
}

// ListInstructorsByOfferings 批量返回多个开课实例的教师（详情/列表页避免 N+1）。
func ListInstructorsByOfferings(offeringIds []uint64) (entities []InstructorEntity, err error) {
	return ListInstructorsByOfferingsContext(context.Background(), offeringIds)
}

func ListInstructorsByOfferingsContext(ctx context.Context, offeringIds []uint64) (entities []InstructorEntity, err error) {
	if len(offeringIds) == 0 {
		return []InstructorEntity{}, nil
	}
	err = instructorBuilder().WithContext(ctx).
		Joins("JOIN course_offering_instructor ON course_offering_instructor.instructor_id = course_instructor.id").
		Where(queryopt.In("course_offering_instructor.offering_id", offeringIds)).
		Order("course_offering_instructor.offering_id ASC, course_instructor.id ASC").
		Find(&entities).Error
	return
}

// ListInstructorsByIDs 批量按 ID 返回教师（课程卡 teacher_id → 姓名解析用）。
func ListInstructorsByIDs(ids []uint64) (entities []InstructorEntity, err error) {
	return ListInstructorsByIDsContext(context.Background(), ids)
}

func ListInstructorsByIDsContext(ctx context.Context, ids []uint64) (entities []InstructorEntity, err error) {
	if len(ids) == 0 {
		return []InstructorEntity{}, nil
	}
	err = instructorBuilder().WithContext(ctx).Where(queryopt.In("id", ids)).Find(&entities).Error
	return
}

// ---- OfferingInstructor ----

// ListOfferingInstructorLinks 批量返回多个开课实例的教师关联（用于按 offering 分组）。
func ListOfferingInstructorLinks(offeringIds []uint64) (entities []OfferingInstructorEntity, err error) {
	return ListOfferingInstructorLinksContext(context.Background(), offeringIds)
}

func ListOfferingInstructorLinksContext(ctx context.Context, offeringIds []uint64) (entities []OfferingInstructorEntity, err error) {
	if len(offeringIds) == 0 {
		return []OfferingInstructorEntity{}, nil
	}
	err = offeringInstructorBuilder().WithContext(ctx).
		Where(queryopt.In("offering_id", offeringIds)).
		Order("offering_id ASC, instructor_id ASC").
		Find(&entities).Error
	return
}

// ---- ImportRun ----

func CreateImportRun(entity *ImportRunEntity) error {
	return importRunBuilder().Create(entity).Error
}

func GetImportRunByManifestHash(hash, kind string) (entity ImportRunEntity, err error) {
	err = importRunBuilder().Where(queryopt.Eq("manifest_hash", hash)).Where(queryopt.Eq("kind", kind)).First(&entity).Error
	return
}

func SaveImportRun(entity *ImportRunEntity) error {
	return importRunBuilder().Save(entity).Error
}
