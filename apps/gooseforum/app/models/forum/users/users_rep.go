package users

import (
	"context"
	"errors"
	"fmt"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/feed"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userPasskeys"
	"math/rand"
	"strings"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/algorithm"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/pageutil"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/queryopt"
	"github.com/samber/lo"
	"gorm.io/gorm"
)

// dummyHashForTiming is a fixed PBKDF2-SHA256 hash:salt value used to
// equalize password-verification timing when no usable credential row is
// present (unknown username/email, bot account, or an empty/malformed
// stored hash such as imported users without a password). It runs the same
// 10000-iteration cost as real hashes so username enumeration via response
// time is not possible.
const dummyHashForTiming = "BhHz/kgB9L+m25V1YC0SHSBS4njsDq8fyOaQvNTaX80=:eW91cnRqLXRpbWluZy1kdW1teS1zYWx0LTAxMjM0NTY="

// verifyEncryptPassword is the password verification entry point, held in a
// package-level variable so tests can spy on which stored hash each Verify
// path verifies against (the timing equalization calls return discarded
// errors and are otherwise unobservable).
var verifyEncryptPassword = algorithm.VerifyEncryptPassword

// ErrInvalidCredentials is the single error returned for every failed
// password verification (unknown user, bot account, or wrong password), so
// response bodies and logs never distinguish bot accounts from humans.
var ErrInvalidCredentials = errors.New("invalid username or password")

func Get(id any) (entity EntityComplete, err error) {
	err = builder().Where(pid, id).First(&entity).Error
	return
}

// GetActorTx reads account identity from the transaction, never request flags.
func GetActorTx(tx *gorm.DB, id uint64) (entity EntityComplete, err error) {
	err = tx.Table(tableName).Select("id", "actor_type").Where("id = ? AND deleted_at IS NULL", id).Take(&entity).Error
	return
}

// GetWithContext is the cancellable worker/request variant of Get.
func GetWithContext(ctx context.Context, id any) (entity EntityComplete, err error) {
	err = dbconnect.ConnectContext(ctx).Table(tableName).Where(pid, id).First(&entity).Error
	return
}

// GetSessionStateWithContext reads only the fields needed to revalidate an
// already-open stream, without loading private profile or credential columns.
func GetSessionStateWithContext(ctx context.Context, id uint64) (version uint64, actorType int8, err error) {
	var row struct {
		TokenVersion uint64 `gorm:"column:token_version"`
		ActorType    int8   `gorm:"column:actor_type"`
	}
	err = dbconnect.ConnectContext(ctx).Table(tableName).Select("token_version", "actor_type").Where(pid, id).First(&row).Error
	return row.TokenVersion, row.ActorType, err
}

func Verify(usernameOrEmail string, password string) (*EntityComplete, error) {
	var user EntityComplete
	var err error
	if strings.Contains(usernameOrEmail, "@") {
		err = builder().Where("email = ?", strings.ToLower(strings.TrimSpace(usernameOrEmail))).First(&user).Error
	} else {
		err = builder().Where("username = ?", usernameOrEmail).First(&user).Error
	}
	if err != nil {
		if errors.Is(err, gorm.ErrRecordNotFound) {
			// 账号不存在时也执行与真实校验等量的 PBKDF2，抹平响应时间差，
			// 避免通过登录响应时间枚举已注册账号（CWE-208）。
			_ = verifyEncryptPassword(dummyHashForTiming, password)
			return &EntityComplete{}, ErrInvalidCredentials
		}
		return &user, err
	}
	// 两类无法完成真实校验的账号同样先执行等量 PBKDF2 再返回统一错误：
	// bot 账号不参与密码登录（也无可用密码）；存储哈希为空或畸形的账号
	// （如数据导入未设密码）不可能校验通过，且 VerifyEncryptPassword 对
	// 畸形值会跳过 PBKDF2 直接报错。否则快速响应会确定性地区分
	// “账号不存在”与“账号已存在但无有效密码”，重开枚举侧信道。
	if user.IsBot() || !algorithm.IsWellFormedPasswordHash(user.Password) {
		_ = verifyEncryptPassword(dummyHashForTiming, password)
		return &EntityComplete{}, ErrInvalidCredentials
	}
	err = verifyEncryptPassword(user.Password, password)
	if err != nil {
		return &EntityComplete{}, ErrInvalidCredentials
	}
	return &user, nil
}

// GetByEmail 通过邮箱获取用户
func GetByEmail(email string) (entity EntityComplete, err error) {
	err = builder().Where("email = ?", strings.ToLower(strings.TrimSpace(email))).First(&entity).Error
	return
}

func GetByUsername(username string) (entity EntityComplete, err error) {
	err = builder().Where("username = ?", username).First(&entity).Error
	return
}

// GetByUsernameWithContext is the cancellable worker/request variant of GetByUsername.
func GetByUsernameWithContext(ctx context.Context, username string) (entity EntityComplete, err error) {
	err = dbconnect.ConnectContext(ctx).Table(tableName).Where("username = ?", username).First(&entity).Error
	return
}

func MakeUser(name string, password string, email string) *EntityComplete {
	user := EntityComplete{Username: name, Email: email}
	user.SetPassword(password)
	user.AvatarUrl = RandAvatarUrl()
	return &user
}

func RandAvatarUrl() string {
	randomNum := rand.Intn(12) + 1
	return fmt.Sprintf("/static/pic/%d.webp", randomNum)
}

func Create(entity *EntityComplete) error {
	return builder().Create(&entity).Error
}

func Save(entity *EntityComplete) error {
	result := builder().Save(entity)
	return result.Error
}

// UpdateFields writes only the columns owned by the caller. In particular, it
// must be used for request-scoped edits so a stale EntityComplete cannot
// overwrite a concurrent password change or token-version increment.
func UpdateFields(userID uint64, fields map[string]any) error {
	return dbconnect.Connect().Transaction(func(tx *gorm.DB) error {
		return UpdateFieldsTx(tx, userID, fields)
	})
}

// UpdateFieldsTx is UpdateFields inside the caller's transaction, so a profile
// edit and its side records commit or roll back together. The caller invalidates
// the user caches after commit.
func UpdateFieldsTx(tx *gorm.DB, userID uint64, fields map[string]any) error {
	if err := tx.Model(&EntityComplete{}).Where("id = ?", userID).Updates(fields).Error; err != nil {
		return err
	}
	if _, changes := fields["is_frozen"]; changes {
		return feed.MarkActorTx(tx, userID)
	}
	return nil
}

func UpdateWornBadgeCode(userID uint64, badgeCode string) error {
	return builder().
		Where(queryopt.Eq(pid, userID)).
		Update("worn_badge_code", badgeCode).Error
}

// UpdateEmailVerificationDisabled 写入验证禁用模式下的即时邮箱切换（issue #702）。
// 必须是定向列更新而非全行 Save：全行 Save 会把读取时快照的 password/token_version
// 一并回写，静默回滚读-写间隙内提交的并发改密 CAS（ApplyPasswordChange），已吊销的
// 会话随 token_version 回滚重新生效。调用方负责用户缓存失效（与 StagePendingEmail
// 相同的契约）。
func UpdateEmailVerificationDisabled(userID uint64, email string, changedAt time.Time) error {
	return builder().Where(queryopt.Eq(pid, userID)).Updates(map[string]any{
		"email":            email,
		"pending_email":    "",
		"pending_email_at": nil,
		"is_activated":     ActivationPending,
		"activated_at":     nil,
		"email_changed_at": changedAt,
	}).Error
}

// CloseAccount 注销账号（PRD R10）：软删用户并清空对外展示字段。
// 历史内容仍保留 userId 指向，渲染层因用户不可见而回退为「已注销用户」。
func CloseAccount(userID uint64) error {
	return dbconnect.Connect().Transaction(func(tx *gorm.DB) error { return CloseAccountTx(tx, userID) })
}

// CloseAccountTx lets the owning service coordinate account deletion and other
// required private-state cleanup in one primary-database transaction.
func CloseAccountTx(tx *gorm.DB, userID uint64) error {
	if err := userPasskeys.DeleteUserState(tx, userID); err != nil {
		return err
	}
	if err := feed.MarkActorTx(tx, userID); err != nil {
		return err
	}
	if err := tx.Unscoped().Model(&EntityComplete{}).Where("id = ?", userID).Updates(map[string]any{
		"deleted_at": time.Now(), "worn_badge_code": "",
	}).Error; err != nil {
		return err
	}
	if err := tx.Where("owner_id = ? OR target_user_id = ?", userID, userID).Delete(&PrivateNoteEntity{}).Error; err != nil {
		return err
	}
	// A closed profile is gone for every viewer, so its audiences are inert.
	if err := tx.Where("user_id = ?", userID).Delete(&PrivacySettingsEntity{}).Error; err != nil {
		return err
	}
	return tx.Where("owner_id = ? OR target_user_id = ?", userID, userID).Delete(&BlockEntity{}).Error
}

// IsAccountClosed 判断账号是否已注销（软删）。
func IsAccountClosed(userID uint64) bool {
	var entity EntityComplete
	err := builder().Unscoped().Where(queryopt.Eq(pid, userID)).First(&entity).Error
	if err != nil || entity.Id == 0 {
		return false
	}
	return entity.DeletedAt.Valid
}

func All() (entities []*EntityComplete) {
	builder().Find(&entities)
	return
}

func GetMaxId() uint64 {
	var entity EntityComplete
	builder().Order(queryopt.Desc(pid)).Limit(1).First(&entity)
	return entity.Id
}

type PageQuery struct {
	Page, PageSize int
	Username       string
	UserId         uint64
	Email          string
}

func Page(q PageQuery) struct {
	Page     int
	PageSize int
	Total    int64
	Data     []EntityComplete
} {
	var list []EntityComplete
	q.Page = max(q.Page-1, 0)
	q.PageSize = pageutil.BoundPageSize(q.PageSize)
	b := builder()
	cB := builder()
	if q.Username != "" {
		b.Where(queryopt.Like(fieldUsername, q.Username))
		cB.Where(queryopt.Like(fieldUsername, q.Username))
	}
	if q.Email != "" {
		b.Where(queryopt.Like(fieldEmail, q.Email))
		cB.Where(queryopt.Like(fieldEmail, q.Email))
	}
	if q.UserId != 0 {
		b.Where(queryopt.Eq(pid, q.UserId))
		cB.Where(queryopt.Eq(pid, q.UserId))
	}
	b.Limit(q.PageSize).Offset(q.PageSize * q.Page).Order(queryopt.Desc(pid)).Find(&list)

	var total int64
	cB.Count(&total)

	return struct {
		Page     int
		PageSize int
		Total    int64
		Data     []EntityComplete
	}{Page: q.Page, PageSize: q.PageSize, Data: list, Total: total}
}

func GetByIds(userIds []uint64) (entities []*EntityComplete) {
	if len(userIds) == 0 {
		return
	}
	builder().Where(queryopt.In(pid, userIds)).Find(&entities)
	return
}

// GetActiveUserIdsByRoleIds 返回指定角色下未注销（软删）的用户 id 列表。
// builder() 走 .Table() 原生查询不含 GORM 软删 scope（见 users_actor_test.go
// 中 setupUserIsolationTestDB 的注释），因此必须显式过滤 deleted_at。
func GetActiveUserIdsByRoleIds(roleIds []uint64) []uint64 {
	if len(roleIds) == 0 {
		return nil
	}
	var ids []uint64
	builder().
		Where(queryopt.In(fieldRoleId, roleIds)).
		Where(queryopt.IsNull(fieldDeletedAt)).
		Pluck(pid, &ids)
	return ids
}

func GetMapByIds(userIds []uint64) map[uint64]*EntityComplete {
	return GetMapByIdsContext(context.Background(), userIds)
}

func GetMapByIdsContext(ctx context.Context, userIds []uint64) map[uint64]*EntityComplete {
	var entities []*EntityComplete
	if len(userIds) > 0 {
		builder().WithContext(ctx).Where(queryopt.In(pid, userIds)).Find(&entities)
	}
	return lo.KeyBy(entities, func(v *EntityComplete) uint64 {
		return v.Id
	})
}

// GetMapByIdsWithError 是 GetMapByIdsContext 的可报错变体，供需要失败可见性的调用方
// 使用（与静默吞错的 GetMapByIdsContext 区分——统计排行身份回填在 DB 故障时应当报错
// 而不是返回空身份，issue #1166）。
func GetMapByIdsWithError(ctx context.Context, userIds []uint64) (map[uint64]*EntityComplete, error) {
	var entities []*EntityComplete
	if len(userIds) > 0 {
		if err := builder().WithContext(ctx).Where(queryopt.In(pid, userIds)).Find(&entities).Error; err != nil {
			return nil, err
		}
	}
	return lo.KeyBy(entities, func(v *EntityComplete) uint64 {
		return v.Id
	}), nil
}

// GetMentionTargetIds 批量解析 @mention 目标用户（username → userId）。
// 仅返回可作为正常交互对象的有效用户：未冻结、未删除（软删默认过滤）、
// 非机器人（Agent）；未知 username 不会出现在结果中。
// 单次 IN 查询批量解析，避免逐用户名查库造成 N+1。
func GetMentionTargetIds(usernames []string) map[string]uint64 {
	result := make(map[string]uint64)
	// User-authored content can contain more names than the database bind limit.
	for start := 0; start < len(usernames); start += 500 {
		var entities []*EntityComplete
		end := min(start+500, len(usernames))
		builder().Where("username IN ?", usernames[start:end]).
			Where(queryopt.Eq(fieldIsFrozen, StatusNormal)).
			Where(queryopt.Eq("actor_type", ActorTypeHuman)).Find(&entities)
		for _, entity := range entities {
			if entity != nil && entity.Id != 0 {
				result[entity.Username] = entity.Id
			}
		}
	}
	return result
}

// ExistUsername 检查用户名是否已存在
func ExistUsername(username string) bool {
	var id uint64
	return builder().Select("1").Where("username = ?", username).Limit(1).Scan(&id).RowsAffected > 0
}

// ExistEmail 检查邮箱是否已存在
func ExistEmail(email string) bool {
	var id uint64
	return builder().Select("1").Where("email = ?", email).Limit(1).Scan(&id).RowsAffected > 0
}

// CountCreatedToday 返回当天新建用户数量，用于注册软限额。
func CountCreatedToday() int64 {
	count, _ := CountCreatedTodayWithError()
	return count
}

// CountCreatedTodayWithError lets advisory availability fail closed instead of
// presenting a failed count as zero. Closed accounts still consume the quota.
func CountCreatedTodayWithError() (int64, error) {
	var count int64
	now := time.Now()
	start := time.Date(now.Year(), now.Month(), now.Day(), 0, 0, 0, 0, now.Location())
	err := builder().Where("created_at >= ?", start).Count(&count).Error
	return count, err
}

// IncrementTokenVersionWithDB increments token_version through the supplied database handle.
// A missing user is an error so callers can roll back any coupled changes.
func IncrementTokenVersionWithDB(conn *gorm.DB, userId uint64) error {
	result := conn.Exec("UPDATE users SET token_version = token_version + 1 where id = ?", userId)
	if result.Error != nil {
		return result.Error
	}
	if result.RowsAffected != 1 {
		return gorm.ErrRecordNotFound
	}
	return nil
}

type PublicChatIdentity struct {
	Name      string
	AvatarURL string
}

// ChatIdentitiesByIDs reads public display fields inside the caller's transaction.
// It does not expose account details or viewer-private notes.
func ChatIdentitiesByIDs(tx *gorm.DB, ids []uint64) (map[uint64]PublicChatIdentity, error) {
	var records []EntityComplete
	if err := tx.Select("id", "username", "nickname", "avatar_url", "is_frozen").Where("id IN ?", ids).Find(&records).Error; err != nil {
		return nil, err
	}
	result := make(map[uint64]PublicChatIdentity, len(records))
	for _, user := range records {
		name := strings.TrimSpace(user.Nickname)
		if name == "" {
			name = user.Username
		}
		result[user.Id] = PublicChatIdentity{Name: name, AvatarURL: user.GetWebAvatarUrl()}
	}
	return result, nil
}

// WearRobotBadgeIfEmptyTx never replaces an explicit badge selection.
func WearRobotBadgeIfEmptyTx(tx *gorm.DB, userID uint64) error {
	return tx.Model(&EntityComplete{}).Where("id = ? AND actor_type = ? AND worn_badge_code = ''", userID, ActorTypeBot).Update("worn_badge_code", "robot").Error
}
func BotBadgeBackfillBatch(after uint64, limit int) ([]EntityComplete, error) {
	var rows []EntityComplete
	err := builder().Where("id > ? AND actor_type = ? AND worn_badge_code = ''", after, ActorTypeBot).Order("id asc").Limit(limit).Find(&rows).Error
	return rows, err
}

// PushAccounts checks both parties in one query. Closed accounts are absent;
// callers may still deliver a public anonymous persona after account closure.
func PushAccounts(recipient, actor uint64) (allowed, actorPresent bool, err error) {
	var accounts []EntityComplete
	if err := builder().Select("id", fieldIsFrozen).Where("id IN ?", []uint64{recipient, actor}).Find(&accounts).Error; err != nil {
		return false, false, err
	}
	for _, account := range accounts {
		if account.IsFrozen == StatusFrozen {
			return false, false, nil
		}
		allowed = allowed || account.Id == recipient
		actorPresent = actorPresent || account.Id == actor
	}
	return allowed, actorPresent, nil
}
