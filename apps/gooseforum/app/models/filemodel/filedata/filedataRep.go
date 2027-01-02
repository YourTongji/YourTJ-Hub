package filedata

import (
	"bytes"
	"context"
	"errors"
	"fmt"
	"io"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/imagepolicy"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/queryopt"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/storageservice"

	"github.com/google/uuid"
	"gorm.io/gorm"
)

type FileResource struct {
	Id        uint64    `json:"id"`
	Name      string    `json:"name"`
	Type      string    `json:"type"`
	Size      int64     `json:"size"`
	UserId    uint64    `json:"userId"`
	CreatedAt time.Time `json:"createdAt"`
	URL       string    `json:"url"`
	Data      []byte    `json:"-"`
}

type FileResourcePageResult struct {
	List     []FileResource
	Page     int
	PageSize int
	MaxId    int64
}

func create(entity *Entity) int64 {
	result := builder().Create(entity)
	return result.RowsAffected
}

func GetByName(name string) (entity Entity) {
	builder().Where(queryopt.Eq(fieldName, name)).First(&entity)
	return
}

// GetFileMetadataByName returns a row's ownership and cache metadata without
// loading the content BLOB. A missing name reports (nil, nil), so callers can
// tell "absent" apart from a real query failure.
func GetFileMetadataByName(name string) (*Entity, error) {
	var entity Entity
	err := builder().
		Select("id", "name", "storage_status", "user_id", "file_size", "updated_at").
		Where(queryopt.Eq(fieldName, name)).
		Take(&entity).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return nil, nil
	}
	if err != nil {
		return nil, err
	}
	return &entity, nil
}

func SaveFile(userId uint64, name string, fileType string, data []byte) (*Entity, error) {
	if GetByName(name).Id != 0 {
		return nil, fmt.Errorf("file already exists: %s", name)
	}
	entity := &Entity{
		Name:          name,
		Type:          fileType,
		Data:          data,
		Size:          int64(len(data)),
		StorageStatus: StorageStatusReady,
		UserId:        userId,
	}
	if err := storeNewFile(entity); err != nil {
		return nil, err
	}
	return entity, nil
}

// Reserve the unique object key before the remote write. Readers cannot
// observe an incomplete upload. Crashed uploads use the pending-file reaper.
func storeNewFile(entity *Entity) error {
	if storageservice.IsLocalProvider() {
		return builder().Create(entity).Error
	}
	entity.StorageStatus = StorageStatusCopying
	if err := builder().Omit("Data").Create(entity).Error; err != nil {
		return err
	}
	return uploadReserved(entity)
}

// SaveDerivedFile is only for content-addressed assets or deterministic
// variants. An in-flight reservation cannot be reused by a second writer.
func SaveDerivedFile(entity *Entity) error {
	var old Entity
	err := builder().Omit("Data").Where("name=?", entity.Name).Take(&old).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return storeNewFile(entity)
	}
	if err != nil {
		return err
	}
	if old.ParentName != entity.ParentName || old.UserId != entity.UserId || old.Type != entity.Type || old.Size != entity.Size {
		return errors.New("derived asset collision")
	}
	if old.StorageStatus == StorageStatusReady {
		return nil
	}
	if old.StorageStatus != StorageStatusRetry || storageservice.IsLocalProvider() {
		return errors.New("derived asset not ready")
	}
	claim := builder().Where("id=? AND storage_status=?", old.Id, StorageStatusRetry).Updates(map[string]any{"storage_status": StorageStatusCopying, "created_at": time.Now()})
	if claim.Error != nil {
		return claim.Error
	}
	if claim.RowsAffected != 1 {
		return errors.New("derived asset retry already claimed")
	}
	entity.Id = old.Id
	return uploadReserved(entity)
}

func uploadReserved(entity *Entity) error {
	if err := storageservice.Current().Save(context.Background(), entity.Name, entity.Data, entity.Type); err != nil {
		reset := builder().Where("id=? AND storage_status=?", entity.Id, StorageStatusCopying).UpdateColumn("storage_status", StorageStatusRetry)
		return errors.Join(fmt.Errorf("save to storage provider: %w", err), reset.Error)
	}
	result := builder().Where("id = ? AND storage_status = ?", entity.Id, StorageStatusCopying).UpdateColumn("storage_status", StorageStatusReady)
	if result.Error != nil {
		return result.Error
	}
	if result.RowsAffected != 1 {
		return errors.New("upload reservation lost")
	}
	entity.StorageStatus = StorageStatusReady
	return nil
}

type bufferedContent struct{ *bytes.Reader }

func (bufferedContent) Close() error { return nil }

// OpenContent requires a previously authorized, ready metadata row. Never
// load the legacy bytea on an OSS hit or on an upstream transport error.
func OpenContent(ctx context.Context, meta *Entity) (io.ReadSeekCloser, error) {
	if meta == nil || meta.Id == 0 || meta.StorageStatus != StorageStatusReady {
		return nil, storageservice.ErrNotFound
	}
	provider := storageservice.Current()
	if stream, ok := provider.(interface {
		Open(context.Context, string) (io.ReadSeekCloser, error)
	}); ok {
		data, err := stream.Open(ctx, meta.Name)
		if !errors.Is(err, storageservice.ErrNotFound) {
			return data, err
		}
	} else if _, local := provider.(localProvider); !local {
		data, _, err := provider.Get(ctx, meta.Name)
		if err == nil {
			return bufferedContent{bytes.NewReader(data)}, nil
		}
		if !errors.Is(err, storageservice.ErrNotFound) {
			return nil, err
		}
	}
	var row Entity
	err := builder().WithContext(ctx).Select("content").Where("id=? AND name=? AND storage_status=?", meta.Id, meta.Name, StorageStatusReady).Take(&row).Error
	if err != nil {
		return nil, err
	}
	if len(row.Data) == 0 {
		return nil, storageservice.ErrNotFound
	}
	return bufferedContent{bytes.NewReader(row.Data)}, nil
}

func GetFileByName(name string) (*Entity, error) {
	entity := GetByName(name)
	if entity.Id == 0 || entity.StorageStatus != StorageStatusReady {
		return nil, errors.New("file not found")
	}
	if storageservice.IsLocalProvider() {
		return &entity, nil
	}
	data, contentType, err := storageservice.Current().Get(context.Background(), name)
	if err == nil {
		entity.Data = data
		entity.Type = contentType
		return &entity, nil
	}
	if !errors.Is(err, storageservice.ErrNotFound) {
		return nil, err
	}
	// Fall back to the BLOB column for legacy rows not yet migrated.
	if len(entity.Data) != 0 {
		return &entity, nil
	}
	return nil, errors.New("file not found")
}

// DeleteByName removes the file row and, in object storage mode, the object.
func DeleteByName(name string) error {
	if err := deleteDerivedFiles(name); err != nil {
		return err
	}
	return deleteStoredFile(name)
}

// DeleteByNameContext removes the file row only; the direct upload lifecycle
// deletes the provider object separately.
func DeleteByNameContext(ctx context.Context, name string) error {
	return builder().WithContext(ctx).Where(queryopt.Eq(fieldName, name)).Delete(&Entity{}).Error
}

// CreateFileMetadata inserts a pending metadata row for a direct upload. The
// row carries the expected size and content type so the complete step can
// verify the uploaded object before flipping it to ready.
func CreateFileMetadata(ctx context.Context, userId uint64, name string, fileType string, size int64) (*Entity, error) {
	return createFileMetadata(ctx, userId, name, fileType, size, StorageStatusPending)
}

// CreateFileCopyMetadata reserves an internal copy without charging another
// user upload. It cannot be completed through the browser pending-upload path.
func CreateFileCopyMetadata(ctx context.Context, userId uint64, name, fileType string, size int64) (*Entity, error) {
	return createFileMetadata(ctx, userId, name, fileType, size, StorageStatusCopying)
}

func createFileMetadata(ctx context.Context, userId uint64, name, fileType string, size int64, status string) (*Entity, error) {
	var count int64
	result := builder().WithContext(ctx).Where(queryopt.Eq(fieldName, name)).Count(&count)
	if result.Error != nil {
		return nil, result.Error
	}
	if count > 0 {
		return nil, fmt.Errorf("file already exists: %s", name)
	}
	entity := &Entity{Name: name, Type: fileType, Size: size, StorageStatus: status, UserId: userId}
	result = builder().WithContext(ctx).Create(entity)
	if result.Error != nil {
		return nil, result.Error
	}
	if result.RowsAffected == 0 {
		return nil, errors.New("failed to save file metadata, possibly duplicate name")
	}
	return entity, nil
}

// GetFileMetadataByNameContext returns the ready metadata row for name without
// loading the content BLOB.
func GetFileMetadataByNameContext(ctx context.Context, name string) (*Entity, error) {
	return getFileMetadataByNameAndStatus(ctx, name, StorageStatusReady)
}

// getCompletedDirectUploadMetadata resolves the final key or original init name.
// Only completion uses this alias; normal reads cannot serve the mutable source.
func getCompletedDirectUploadMetadata(ctx context.Context, name string) (*Entity, error) {
	if name == "" {
		return nil, gorm.ErrRecordNotFound
	}
	var entity Entity
	err := builder().WithContext(ctx).
		Select("id, name, assert_type, file_size, storage_status, user_id, created_at, updated_at").
		Where("storage_status = ? AND (name = ? OR direct_upload_source_name = ?)", StorageStatusReady, name, name).
		First(&entity).Error
	if err != nil {
		return nil, err
	}
	return &entity, nil
}

// GetPendingFileMetadataByNameContext returns the pending metadata row for name.
func GetPendingFileMetadataByNameContext(ctx context.Context, name string) (*Entity, error) {
	return getFileMetadataByNameAndStatus(ctx, name, StorageStatusPending)
}

func getFileMetadataByNameAndStatus(ctx context.Context, name string, status string) (*Entity, error) {
	var entity Entity
	err := builder().WithContext(ctx).
		Select("id, name, assert_type, file_size, storage_status, user_id, created_at, updated_at").
		Where(queryopt.Eq(fieldName, name)).Where("storage_status = ?", status).First(&entity).Error
	if err != nil || entity.Id == 0 {
		return nil, errors.New("file not found")
	}
	return &entity, nil
}

// PublishRenamedFileMetadata atomically publishes a reserved copy and leaves
// its source tracked for cleanup. A source can be consumed by only one copy;
// errors roll back both state changes, including an invalid copy owner.
func PublishRenamedFileMetadata(ctx context.Context, oldName, newName string) (*Entity, error) {
	var published Entity
	err := builder().WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		var source Entity
		if err := tx.Where("name = ? AND storage_status = ?", oldName, StorageStatusPending).Take(&source).Error; err != nil {
			return err
		}
		result := tx.Where("id = ? AND storage_status = ?", source.Id, StorageStatusPending).
			UpdateColumn("storage_status", StorageStatusCleanup)
		if result.Error != nil {
			return result.Error
		}
		if result.RowsAffected != 1 {
			return errors.New("pending source already consumed")
		}
		result = tx.Where("name = ? AND storage_status = ? AND user_id = ?", newName, StorageStatusCopying, source.UserId).
			UpdateColumns(map[string]any{
				"storage_status": StorageStatusReady, "created_at": source.CreatedAt,
				"direct_upload_source_name": oldName,
			})
		if result.Error != nil {
			return result.Error
		}
		if result.RowsAffected != 1 {
			return errors.New("reserved upload copy not found")
		}
		return tx.Where("name = ?", newName).Take(&published).Error
	})
	if err != nil {
		return nil, err
	}
	return &published, nil
}

// MarkFileReady flips a pending metadata row to ready after the uploaded
// object has been verified.
func MarkFileReady(ctx context.Context, name string) (*Entity, error) {
	result := builder().WithContext(ctx).Where(queryopt.Eq(fieldName, name)).UpdateColumn("storage_status", StorageStatusReady)
	if result.Error != nil {
		return nil, result.Error
	}
	if result.RowsAffected == 0 {
		return nil, errors.New("file metadata not found")
	}
	return GetFileMetadataByNameContext(ctx, name)
}

// ListPendingFilesBefore returns unpublished or retired metadata rows before the
// given time, oldest first, capped at limit. Used by the cleanup job to reap
// interrupted or expired direct uploads.
func ListPendingFilesBefore(ctx context.Context, before time.Time, limit int) ([]Entity, error) {
	if limit < 1 {
		limit = 100
	}
	if limit > 1000 {
		limit = 1000
	}
	var entities []Entity
	err := builder().WithContext(ctx).
		Select("id, name, assert_type, file_size, storage_status, user_id, created_at, updated_at").
		Where("storage_status IN ? AND created_at < ?", []string{StorageStatusPending, StorageStatusCopying, StorageStatusRetry, StorageStatusCleanup}, before).
		Order("id ASC").Limit(limit).Find(&entities).Error
	return entities, err
}

// ListReadyNamesCreatedBefore returns the subset of names that are ready rows
// created before the cutoff, without loading content. Used by the orphan upload
// cleanup to cross-check the (separate) file database.
func ListReadyNamesCreatedBefore(ctx context.Context, names []string, before time.Time) ([]string, error) {
	if len(names) == 0 {
		return nil, nil
	}
	var found []string
	err := builder().WithContext(ctx).
		Where("name IN ?", names).
		Where("storage_status = ? AND created_at < ?", StorageStatusReady, before).
		Pluck("name", &found).Error
	return found, err
}

// ListExistingNames returns the subset of names that still have a file_data row,
// without loading the content column. Used by the orphan upload cleanup to drop
// ownership rows whose bytes are gone (the file database can be restored or
// reset independently of the main database).
func ListExistingNames(ctx context.Context, names []string) ([]string, error) {
	if len(names) == 0 {
		return nil, nil
	}
	var found []string
	err := builder().WithContext(ctx).
		Where("name IN ?", names).
		Pluck("name", &found).Error
	return found, err
}

// QueryById returns rows with id greater than startId, ascending (migration cursor).
func QueryById(startId uint64, limit int) (entities []*Entity) {
	builder().Where(queryopt.Gt("id", startId)).Limit(limit).Order(queryopt.Asc("id")).Find(&entities)
	return
}

// CountFiles returns the total number of file rows.
func CountFiles() int64 {
	var count int64
	builder().Count(&count)
	return count
}

// CountFilesUpTo returns the number of file rows with id <= cursor. The
// migration cursor only advances past successfully migrated (or already empty)
// rows, so this is the task-level cumulative count of migrated objects. It is
// derived from the persisted cursor instead of per-run local counters, so a
// worker retry never overwrites the accumulated progress with a partial count.
func CountFilesUpTo(cursor uint64) int64 {
	var count int64
	builder().Where(queryopt.Le("id", cursor)).Count(&count)
	return count
}

// ClearContentByName clears the BLOB column after a successful migration.
func ClearContentByName(name string) error {
	return builder().Where(queryopt.Eq(fieldName, name)).Update("content", nil).Error
}

func FileResourcePage(page, pageSize int) FileResourcePageResult {
	if page < 1 {
		page = 1
	}
	if pageSize < 1 {
		pageSize = 20
	}
	if pageSize > 50 {
		pageSize = 50
	}

	var maxId int64
	builder().Model(&Entity{}).Where("parent_name = ''").Select("id").Order("id DESC").Limit(1).Scan(&maxId)
	var pageIDs []uint64
	builder().Model(&Entity{}).
		Where("parent_name = ''").Order("id DESC").Offset((page-1)*pageSize).Limit(pageSize).
		Pluck("id", &pageIDs)
	if len(pageIDs) == 0 {
		return FileResourcePageResult{List: []FileResource{}, Page: page, PageSize: pageSize, MaxId: maxId}
	}

	var list []FileResource
	builder().
		Where("id IN ?", pageIDs).
		Select("id, name, assert_type AS type, COALESCE(file_size, 0) AS size, user_id, created_at").
		Order("id DESC").
		Limit(pageSize).
		Scan(&list)
	for index := range list {
		list[index].URL = list[index].GetAccessPath()
	}
	return FileResourcePageResult{List: list, Page: page, PageSize: pageSize, MaxId: maxId}
}

func (itself FileResource) GetAccessPath() string {
	return accessPath(itself.Name)
}

// CountDailyUploads returns the number of files uploaded by a user today.
func CountDailyUploads(userId uint64) int64 {
	return CountUserUploadsToday(userId)
}

// SaveFileFromUpload 保存上传字节。对象名扩展名取自 contentType（调用方按字节判定的
// 真实类型），不再取客户端文件名的扩展名：声明与字节冲突时名字以真实类型为准。
func SaveFileFromUpload(userId uint64, fileData []byte, contentType, customPath string) (*Entity, error) {
	return SaveFileFromUploadWithLimit(userId, fileData, contentType, customPath, MaxFileSize)
}

// SaveFileFromUploadWithLimit 与 SaveFileFromUpload 相同，但允许调用方指定更小/更大的
// 字节上限（例如管理员上传的头像框动图，见 decorationassetservice）。
func SaveFileFromUploadWithLimit(userId uint64, fileData []byte, contentType, customPath string, maxBytes int) (*Entity, error) {
	if len(fileData) > maxBytes {
		return nil, fmt.Errorf("file size exceeds maximum limit of %dMB", maxBytes/(1024*1024))
	}

	ext, ok := imagepolicy.ExtForContentType(contentType)
	if !ok {
		return nil, fmt.Errorf("unsupported image type: %s", contentType)
	}

	return SaveFile(userId, fmt.Sprintf("%s/%s%s", customPath, uuid.New().String(), ext), contentType, fileData)
}

const (
	MaxFileSize = 4 * 1024 * 1024 // 4MB
	AvatarPath  = "avatars"
)

type AvatarUpload struct {
	ContentType string
	Data        []byte
}

// SaveAvatar stores an uploaded avatar file under its byte-detected type.
func SaveAvatar(userId uint64, fileData []byte, contentType string) (*Entity, error) {
	avatarPath := fmt.Sprintf("%s/avatar_%d_%d",
		AvatarPath,
		userId,
		time.Now().Unix())

	return SaveFileFromUpload(userId, fileData, contentType, avatarPath)
}

func SaveAvatarSet(userId uint64, uploads []AvatarUpload) ([]*Entity, error) {
	if len(uploads) == 0 {
		return nil, errors.New("avatar files are required")
	}
	if len(uploads) > 2 {
		return nil, errors.New("avatar files exceed maximum limit of 2")
	}

	avatarPath := fmt.Sprintf("%s/%d/%d", AvatarPath, userId, time.Now().UnixNano())
	avatarNames := []string{"avatar", "avatar_medium"}
	entities := make([]*Entity, 0, len(uploads))

	for index, upload := range uploads {
		if len(upload.Data) > MaxFileSize {
			return nil, fmt.Errorf("file size exceeds maximum limit of %dMB", MaxFileSize/(1024*1024))
		}

		fileExt, ok := imagepolicy.ExtForContentType(upload.ContentType)
		if !ok {
			return nil, fmt.Errorf("unsupported image type: %s", upload.ContentType)
		}

		entity, err := SaveFile(userId, fmt.Sprintf("%s/%s%s", avatarPath, avatarNames[index], fileExt), upload.ContentType, upload.Data)
		if err != nil {
			return nil, err
		}
		entities = append(entities, entity)
	}

	return entities, nil
}

// CountUserUploadsInTimeRange counts uploads for a user within a time range.
func CountUserUploadsInTimeRange(userId uint64, startTime, endTime time.Time) int64 {
	var count int64
	builder().Where("user_id = ? AND created_at >= ? AND created_at <= ?", userId, startTime, endTime).
		Where("storage_status NOT IN ?", []string{StorageStatusCopying, StorageStatusRetry, StorageStatusCleanup}).Count(&count)
	return count
}

// CountUserUploadsToday counts uploads for a user today.
func CountUserUploadsToday(userId uint64) int64 {
	now := time.Now()
	startOfDay := time.Date(now.Year(), now.Month(), now.Day(), 0, 0, 0, 0, now.Location())
	endOfDay := startOfDay.Add(24 * time.Hour).Add(-time.Nanosecond)
	return CountUserUploadsInTimeRange(userId, startOfDay, endOfDay)
}
