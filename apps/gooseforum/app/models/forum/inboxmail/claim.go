package inboxmail

import "time"

// Claim 行状态：pending 已受理待 handler 执行；granted 奖励已发放；
// already_owned 用户已拥有该奖励——成功终态，不得重复创建（徽章场景）；
// failed 可在有效期内由用户重试；expired 已过截止时间，永不再次授予。
const (
	ClaimStatusPending      = "pending"
	ClaimStatusGranted      = "granted"
	ClaimStatusAlreadyOwned = "already_owned"
	ClaimStatusFailed       = "failed"
	ClaimStatusExpired      = "expired"
)

// IsSuccessfulClaimStatus 报告 claim 是否已达成目的（granted / already_owned）。
func IsSuccessfulClaimStatus(status string) bool {
	switch status {
	case ClaimStatusGranted, ClaimStatusAlreadyOwned:
		return true
	default:
		return false
	}
}

// IsRetryableClaimStatus 仅表示状态允许重试，领取时还须校验身份、撤回状态与截止时间。
// 过期或未知状态不可触发授予。
func IsRetryableClaimStatus(status string) bool {
	switch status {
	case ClaimStatusPending, ClaimStatusFailed:
		return true
	default:
		return false
	}
}

// ClaimEntity 是一次附件领取事实，受双重幂等保护：
//   - UNIQUE (delivery_id, attachment_id)：同一次投递的同一附件只能有一行；
//   - UNIQUE source_key：与前者同粒度（key = inbox:<delivery>:attachment:<attachment>，见
//     ClaimSourceKey），跨重试/跨端并发可直接 upsert；source_key 非空由
//     chk_inbox_claim_source_key 兜底（空串不是合法的领取事实）。
//
// handler 与 campaign_id 冗余存放：前者供重试调度直接分发，后者供 Campaign
// 领取率统计，避免额外的 join。
//
// status 是逐 claim 的真实状态（pending/granted/already_owned/failed/expired）；
// DeliveryEntity.claim_state 是按 Delivery 聚合的展示投影，两者独立更新。
type ClaimEntity struct {
	Id           uint64     `gorm:"primaryKey;column:id;autoIncrement;not null;index:idx_inbox_claim_user_id,priority:2" json:"id"`
	DeliveryId   uint64     `gorm:"column:delivery_id;not null;default:0;uniqueIndex:uniq_inbox_claim_delivery_attachment,priority:1" json:"deliveryId"`
	AttachmentId uint64     `gorm:"column:attachment_id;not null;default:0;uniqueIndex:uniq_inbox_claim_delivery_attachment,priority:2" json:"attachmentId"`
	UserId       uint64     `gorm:"column:user_id;not null;default:0;index:idx_inbox_claim_user_id,priority:1" json:"userId"`
	CampaignId   uint64     `gorm:"column:campaign_id;not null;default:0;index:idx_inbox_claim_campaign" json:"campaignId"`
	Handler      string     `gorm:"column:handler;type:varchar(32);not null;default:''" json:"handler"`
	SourceKey    string     `gorm:"column:source_key;type:varchar(255);not null;uniqueIndex:uniq_inbox_claim_source_key;check:chk_inbox_claim_source_key,source_key <> ''" json:"sourceKey"`
	Status       string     `gorm:"column:status;type:varchar(16);not null;default:'pending';index:idx_inbox_claim_status" json:"status"`
	ClaimedAt    time.Time  `gorm:"column:claimed_at;autoCreateTime;<-:create" json:"claimedAt"`
	GrantedAt    *time.Time `gorm:"column:granted_at;type:timestamp" json:"grantedAt,omitempty"`
	RetryCount   int        `gorm:"column:retry_count;not null;default:0" json:"retryCount"`
	LastError    string     `gorm:"column:last_error;type:varchar(512);not null;default:''" json:"lastError"`
	CreatedAt    time.Time  `gorm:"column:created_at;autoCreateTime;<-:create" json:"createdAt"`
	UpdatedAt    time.Time  `gorm:"column:updated_at;autoUpdateTime" json:"updatedAt"`
}

func (itself *ClaimEntity) TableName() string {
	return claimTableName
}
