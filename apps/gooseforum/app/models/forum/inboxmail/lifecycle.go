package inboxmail

import (
	"fmt"

	"gorm.io/gorm"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userBadges"
)

// 用户生命周期和数据保留边界（#787，接入 userservice.CloseAccount）：
//
//   - DeleteUserDataTx：硬删除该用户的投递与领取事实（隐私优先，默认清理策略）；
//   - AnonymizeUserDataTx：保留投递/领取行（Campaign 统计分母不缩水），只剥离
//     用户身份并把唯一 key 轮换为匿名值。
//
// 两个函数都是幂等的，必须由调用方开启事务（与账号关闭的其它域写入同事务提交）。
// 内容侧（inbox_message / inbox_message_version / inbox_campaign*）不属于单个
// 用户，作为投递版本和操作审计的依据保留。

const (
	anonymizedDeliveryKeyPrefix = "anonymized:delivery:"
	anonymizedClaimKeyPrefix    = "anonymized:claim:"
)

// Call after locking the affected deliveries and before deleting or rotating
// claim keys. A failed unlink must roll back the entire privacy operation.
func unlinkRewards(tx, claims *gorm.DB) error {
	keys := claims.Select("user_id, source_key").Where("handler=?", "badge")
	return userBadges.UnlinkRewardSourcesTx(tx, keys)
}

// DeleteUserDataTx 物理删除 userID 名下的全部投递与领取行。
// userID 为 0（匿名化哨兵）时不执行任何操作，避免误删已匿名化的聚合行。
func DeleteUserDataTx(tx *gorm.DB, userID uint64) error {
	if userID == 0 {
		return nil
	}
	// Lock deliveries before claims, matching the grant path. A concurrent
	// grant either commits before these deletes or cannot find its delivery.
	if err := tx.Exec("DELETE FROM "+deliveryTableName+" WHERE user_id = ?", userID).Error; err != nil {
		return fmt.Errorf("inboxmail: delete user deliveries: %w", err)
	}
	if err := unlinkRewards(tx, tx.Model(&ClaimEntity{}).Where("user_id=?", userID)); err != nil {
		return fmt.Errorf("inboxmail: unlink user rewards: %w", err)
	}
	if err := tx.Exec("DELETE FROM "+claimTableName+" WHERE user_id = ?", userID).Error; err != nil {
		return fmt.Errorf("inboxmail: delete user claims: %w", err)
	}
	if err := tx.Where("user_id=?", userID).Delete(&PopupImpressionEntity{}).Error; err != nil {
		return fmt.Errorf("inboxmail: delete user popup history: %w", err)
	}
	return nil
}

// AnonymizeUserDataTx 保留 userID 的投递与领取行，把 user_id 置为 AnonymizedUserID
// 并轮换唯一 key（dedupe_key / source_key 含用户维度，必须同时改写才不会与新
// 用户的 key 冲突）。重复调用不会命中任何行，幂等。
//
// CAST(id AS TEXT) 与 || 在 PostgreSQL 与 SQLite 上语义一致；右侧显式转 text
// 保证绑定参数的文本类型推断无歧义。
func AnonymizeUserDataTx(tx *gorm.DB, userID uint64) error {
	if userID == 0 {
		return nil
	}
	if err := tx.Exec(
		"UPDATE "+deliveryTableName+" SET user_id = ?, trigger_event_id = '', suppression_reason = '', dedupe_key = ? || CAST(id AS TEXT), updated_at = CURRENT_TIMESTAMP WHERE user_id = ?",
		AnonymizedUserID, anonymizedDeliveryKeyPrefix, userID,
	).Error; err != nil {
		return fmt.Errorf("inboxmail: anonymize user deliveries: %w", err)
	}
	if err := unlinkRewards(tx, tx.Model(&ClaimEntity{}).Where("user_id=?", userID)); err != nil {
		return fmt.Errorf("inboxmail: unlink user rewards: %w", err)
	}
	if err := tx.Exec(
		"UPDATE "+claimTableName+" SET user_id = ?, last_error = '', source_key = ? || CAST(id AS TEXT), updated_at = CURRENT_TIMESTAMP WHERE user_id = ?",
		AnonymizedUserID, anonymizedClaimKeyPrefix, userID,
	).Error; err != nil {
		return fmt.Errorf("inboxmail: anonymize user claims: %w", err)
	}
	if err := tx.Where("user_id=?", userID).Delete(&PopupImpressionEntity{}).Error; err != nil {
		return fmt.Errorf("inboxmail: delete user popup history: %w", err)
	}
	return nil
}
