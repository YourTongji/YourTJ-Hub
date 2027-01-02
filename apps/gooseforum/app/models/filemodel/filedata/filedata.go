package filedata

import (
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/storageservice"
)

const tableName = "file_data"
const pid = "id"
const fieldName = "name"
const fieldType = "type"
const fieldCreateTime = "create_time"
const fieldUpdateTime = "update_time"

// StorageStatus values for the direct upload lifecycle (issue #366): rows are
// created pending before the browser uploads to S3, then flipped to ready once
// the object is verified. Internal copies use copying; their consumed source
// stays cleanup until expiry. The column defaults to ready so existing rows remain
// visible without a backfill.
const (
	StorageStatusPending = "pending"
	StorageStatusReady   = "ready"
	StorageStatusCleanup = "cleanup"
	StorageStatusCopying = "copying"
	StorageStatusRetry   = "retry"
)

type Entity struct {
	// DirectUploadSourceName preserves completion recovery after temporary-key cleanup.
	DirectUploadSourceName string `gorm:"column:direct_upload_source_name;type:varchar(256);not null;default:'';index:idx_file_data_direct_upload_source" json:"-"`

	Id            uint64               `gorm:"primaryKey;column:id;autoIncrement;not null;" json:"id"`          // 主键
	Name          string               `gorm:"column:name;uniqueIndex;type:varchar(256);not null;" json:"name"` // 添加唯一索引
	Type          string               `gorm:"column:assert_type;index;type:varchar(64);not null;" json:"type"` //
	Data          []byte               `gorm:"column:content;" json:"data"`                                     // 内容
	Size          int64                `gorm:"column:file_size;not null;default:0;" json:"size"`                // 期望大小（直接上传校验用）
	Width         int                  `gorm:"column:image_width;not null;default:0;" json:"width,omitempty"`
	Height        int                  `gorm:"column:image_height;not null;default:0;" json:"height,omitempty"`
	Variants      []storedImageVariant `gorm:"column:image_variants;type:text;serializer:json" json:"-"`
	ParentName    string               `gorm:"column:parent_name;type:varchar(256);not null;default:'';index:idx_file_data_parent_name" json:"-"`
	StorageStatus string               `gorm:"column:storage_status;type:varchar(32);not null;default:'ready';index;" json:"storageStatus"`                    // pending | copying | retry | ready | cleanup
	UserId        uint64               `gorm:"column:user_id;index;not null;default:0;index:idx_file_data_user_created,priority:1;" json:"userId"`             //
	CreatedAt     time.Time            `gorm:"column:created_at;index;autoCreateTime;<-:create;index:idx_file_data_user_created,priority:2;" json:"createdAt"` //
	UpdatedAt     time.Time            `gorm:"column:updated_at;autoUpdateTime;" json:"updatedAt"`
}

// func (itself *Entity) BeforeSave(tx *gorm.DB) (err error) {}
// func (itself *Entity) BeforeCreate(tx *gorm.DB) (err error) {}
// func (itself *Entity) AfterCreate(tx *gorm.DB) (err error) {}
// func (itself *Entity) BeforeUpdate(tx *gorm.DB) (err error) {}
// func (itself *Entity) AfterUpdate(tx *gorm.DB) (err error) {}
// func (itself *Entity) AfterSave(tx *gorm.DB) (err error) {}
// func (itself *Entity) BeforeDelete(tx *gorm.DB) (err error) {}
// func (itself *Entity) AfterDelete(tx *gorm.DB) (err error) {}
// func (itself *Entity) AfterFind(tx *gorm.DB) (err error) {}

func (itself *Entity) TableName() string {
	return tableName
}

func (itself *Entity) GetAccessPath() string {
	return accessPath(itself.Name)
}

func accessPath(name string) string {
	return storageservice.PublicAccessPath(name)
}
