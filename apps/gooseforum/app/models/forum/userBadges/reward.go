package userBadges

import (
	"errors"
	"time"

	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

// InspectRewardTx distinguishes a source replay from ownership acquired
// elsewhere. Retain the recorded source even when an admin later revokes it.
func InspectRewardTx(tx *gorm.DB, userID uint64, code, sourceKey string) (same, owned bool, err error) {
	var row Entity
	err = tx.Where("user_id=? AND badge_code=?", userID, code).Take(&row).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return false, false, nil
	}
	if err != nil {
		return false, false, err
	}
	return sourceKey != "" && row.Metadata["sourceKey"] == sourceKey, row.RevokedAt == nil, nil
}

// GrantRewardTx uses the manual grant policy and a caller-owned transaction.
// An active badge is never overwritten. Repeating the same grant must not undo
// a later explicit revocation, even if a client replays the original request.
func GrantRewardTx(tx *gorm.DB, userID uint64, code, reason, sourceKey string, actor uint64) (bool, error) {
	if userID == 0 || code == "" || sourceKey == "" {
		return false, gorm.ErrInvalidData
	}
	row := Entity{UserId: userID, BadgeCode: code, Source: SourceManual, Reason: reason, GrantedBy: actor, GrantedAt: time.Now(), Metadata: Metadata{"sourceKey": sourceKey}}
	r := tx.Clauses(clause.OnConflict{Columns: []clause.Column{{Name: "user_id"}, {Name: "badge_code"}}, DoNothing: true}).Create(&row)
	if r.Error != nil || r.RowsAffected == 1 {
		return r.RowsAffected == 1, r.Error
	}
	same, owned, err := InspectRewardTx(tx.Clauses(clause.Locking{Strength: "UPDATE"}), userID, code, sourceKey)
	if err != nil || same || owned {
		return same, err
	}
	r = tx.Model(&Entity{}).Where("user_id=? AND badge_code=? AND revoked_at IS NOT NULL", userID, code).
		Select("source", "reason", "granted_by", "granted_at", "metadata", "revoked_at").Updates(&row)
	if r.Error == nil && r.RowsAffected != 1 {
		return false, gorm.ErrRecordNotFound
	}
	return r.RowsAffected == 1, r.Error
}

// UnlinkRewardSourcesTx forgets the origin of specific grants, not the badges.
// The source owner supplies a two-column (user_id, source_key) query while its
// records are locked. Matching both prevents stripping a different user's
// grant or a later re-grant. Keep revoked rows revoked and preserve metadata.
func UnlinkRewardSourcesTx(tx, sources *gorm.DB) error {
	if sources == nil {
		return gorm.ErrInvalidData
	}
	expression := "(metadata::jsonb - 'sourceKey')::json"
	if tx.Name() == "sqlite" {
		expression = "json_remove(metadata, '$.sourceKey')"
	}
	return tx.Model(&Entity{}).
		Where("(user_id, metadata ->> 'sourceKey') IN (?)", sources).
		UpdateColumn("metadata", gorm.Expr(expression)).Error
}
