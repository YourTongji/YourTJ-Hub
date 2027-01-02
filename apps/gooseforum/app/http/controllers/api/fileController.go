package api

import (
	"bytes"
	"errors"
	"fmt"
	"io"
	"log/slog"
	"mime"
	"net/http"
	"path"
	"strings"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/storageservice"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/imagepolicy"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/jwtopt"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/component"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/filemodel/filedata"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/fileUsage"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/postRevisions"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/posts"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/authsessionservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/fileusageservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/moderationservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/permission"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/stickerservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/userservice"
	"github.com/gin-gonic/gin"
)

// Bound active upstream bodies independently from page and API traffic.
var imageReads = make(chan struct{}, 32)

func GetFileByFileName(c *gin.Context) {
	c.Header("Cache-Control", "no-store")
	filename := c.Param("filename")
	if filename == "" {
		c.JSON(http.StatusBadRequest, gin.H{
			"error":       "Invalid filename",
			"messageCode": component.MessageRequestInvalidParams,
		})
		return
	}
	filename = strings.TrimPrefix(filename, "/")
	// Reads must be reauthorized after publication, withdrawal or deletion.
	referenceName := filedata.ReferenceName(filename)
	access, err := fileusageservice.ResolveReadAccess(referenceName)
	if err != nil {
		c.Status(http.StatusServiceUnavailable)
		return
	}
	// 只有已登记 usage、又不构成公开授权的文件才判权。完全没有 usage 行的历史文件
	// （迁移前的帖子图片等）没有 upload_owner 行，保持公开可读；头像、官方贴纸、装扮／
	// 徽章资源有各自的公开引用，个人贴纸在审核通过前是 PENDING（同样不公开）。
	if access.Tracked && !access.Public {
		c.Header("Cache-Control", "private, no-store")
		privatePreview := false
		if access.Pending {
			privatePreview = canPreviewPendingFile(c, referenceName)
		} else if !access.Content && access.UploadOwnerID != 0 {
			// 已上传但从未被任何内容引用（issue #1365）：只对上传者本人可见。
			privatePreview = previewUserID(c) == access.UploadOwnerID
		}
		if !privatePreview {
			c.JSON(http.StatusNotFound, gin.H{"error": "File not found", "messageCode": component.MessagePageNotFound})
			return
		}
	}

	// 响应类型由存储对象名的规范化扩展名权威决定（issue #408）：对象名在入库时已按
	// 文件头判定的真实类型改写（issue #1393），因此名字扩展名即真实类型，无需嗅探。
	contentType, ok := imagepolicy.ContentTypeForFilename(filename)
	publicRead := !access.Tracked || access.Public
	var etag string
	meta, metaErr := filedata.GetFileMetadataByName(filename)
	if metaErr != nil {
		c.Status(http.StatusServiceUnavailable)
		return
	}
	if meta == nil || meta.StorageStatus != filedata.StorageStatusReady {
		c.JSON(http.StatusNotFound, gin.H{"error": "File not found", "messageCode": component.MessagePageNotFound})
		return
	}
	if publicRead && ok {
		etag = fmt.Sprintf(`"f-%d-%d-%d"`, meta.Id, meta.Size, meta.UpdatedAt.UnixNano())
		if etagMatches(c.GetHeader("If-None-Match"), etag) {
			if setPublicImageHeaders(c, access, referenceName, etag) {
				c.Header("X-Content-Type-Options", "nosniff")
				c.Status(http.StatusNotModified)
			}
			return
		}
	}

	select {
	case imageReads <- struct{}{}:
		defer func() { <-imageReads }()
	default:
		c.Header("Retry-After", "1")
		c.Status(http.StatusServiceUnavailable)
		return
	}
	stream, err := filedata.OpenContent(c.Request.Context(), meta)
	if err != nil {
		if !errors.Is(err, storageservice.ErrNotFound) {
			c.Status(http.StatusServiceUnavailable)
			return
		}
		c.JSON(http.StatusNotFound, gin.H{
			"error":       "File not found",
			"messageCode": component.MessagePageNotFound,
		})
		return
	}
	defer func() { _ = stream.Close() }()
	if etag != "" && !setPublicImageHeaders(c, access, referenceName, etag) {
		return
	}
	if !ok {
		// 未知/危险对象（历史残留、无扩展名等）：octet-stream + 附件下载，
		// 绝不按行内类型内联渲染；nosniff 兜底防类型混淆。
		contentType = "application/octet-stream"
	}
	c.Header("Content-Type", contentType)
	c.Header("X-Content-Type-Options", "nosniff")
	if strings.HasPrefix(contentType, "image/") {
		c.Header("Content-Disposition", "inline")
	} else {
		base := path.Base(filename)
		if base == "." || base == "/" {
			base = "download"
		}
		c.Header("Content-Disposition", mime.FormatMediaType("attachment", map[string]string{"filename": base}))
	}
	request := c.Request
	// A preview has no public validator. Ignore multipart requests rather
	// than amplify a single client request into many upstream seeks.
	if etag == "" || strings.Contains(request.Header.Get("Range"), ",") {
		request = request.Clone(request.Context())
		if etag == "" {
			request.Header.Del("If-None-Match")
		}
		if strings.Contains(request.Header.Get("Range"), ",") {
			request.Header.Del("Range")
		}
	}
	http.ServeContent(c.Writer, request, filename, time.Time{}, stream)
}

// Set freshness at response time, including after a potentially slow object read.
// Limit both cache tiers to the last live public reference on 200 and 304.
// stickers/market/ assets are content-addressed and may have no usage row (pack
// cover thumbnails), so the prefix alone selects the one-day tier.
func setPublicImageHeaders(c *gin.Context, access fileusageservice.ReadAccess, referenceName, etag string) bool {
	maxAge := 300
	if access.PublicAvatar || access.PublicSticker || strings.HasPrefix(referenceName, stickerservice.MarketAssetPrefix) {
		maxAge = 86400
	}
	suffix := ""
	if access.PublicUntil != nil {
		remaining := time.Until(*access.PublicUntil)
		if remaining <= 0 {
			c.Header("Cache-Control", "private, no-store")
			c.JSON(http.StatusNotFound, gin.H{"error": "File not found", "messageCode": component.MessagePageNotFound})
			return false
		}
		maxAge = min(maxAge, int(remaining/time.Second))
		suffix = ", must-revalidate"
	}
	c.Header("Cache-Control", fmt.Sprintf("public, max-age=%d%s", maxAge, suffix))
	c.Header("ETag", etag)
	return true
}

func etagMatches(ifNoneMatch, etag string) bool {
	if ifNoneMatch == "" || etag == "" {
		return false
	}
	target := strings.TrimPrefix(strings.TrimSpace(etag), "W/")
	for _, part := range strings.Split(ifNoneMatch, ",") {
		candidate := strings.TrimSpace(part)
		if candidate == "*" {
			return true
		}
		if strings.TrimPrefix(candidate, "W/") == target {
			return true
		}
	}
	return false
}

// previewUserID 解析授权预览的会话用户，匿名或无效令牌返回 0。只在私有读取
// 分支调用（不刷新令牌、不记活跃），普通公开图片读取路径不受影响。
func previewUserID(c *gin.Context) uint64 {
	userID, _, _, ok := authsessionservice.ValidateToken(jwtopt.GetGinAccessToken(c))
	if !ok {
		return 0
	}
	return userID
}

// canPreviewPendingFile 待审图片的授权预览：仅在有权限的会话下放行。
func canPreviewPendingFile(c *gin.Context, referenceName string) bool {
	userID := previewUserID(c)
	if userID == 0 {
		return false
	}
	if owner := filedata.GetByName(referenceName); owner.Id != 0 && owner.UserId == userID {
		return true
	}
	roleID, ok := userservice.GetUserRoleId(userID)
	if ok && permission.CheckRole(roleID, permission.SiteManager) {
		return true
	}
	if moderationservice.IsAdmin(userID) {
		return true
	}
	// 前台版主工作台同样审核待审内容（issue #975）：版主只能预览管辖分类内的
	// 待审图片，沿待审引用回溯到所属主题的分类逐一校验。
	for _, usage := range fileusageservice.ListPendingReferences(referenceName) {
		if canPreviewPendingUsage(userID, usage) {
			return true
		}
	}
	return false
}

// PENDING only marks a private file reference; drafts use it too. Moderator
// access additionally requires a submitted topic and a review-backed reference.
func canPreviewPendingUsage(userID uint64, usage fileUsage.Entity) bool {
	topicID := usage.TargetId
	var post posts.Entity
	var revision postRevisions.Entity
	switch usage.TargetType {
	case fileUsage.TargetTopic:
	case fileUsage.TargetPostRevision:
		revision = postRevisions.Get(usage.TargetId)
		if revision.Id == 0 {
			return false
		}
		post = posts.Get(revision.PostId)
		topicID = post.TopicId
	case fileUsage.TargetPost:
		post = posts.Get(usage.TargetId)
		topicID = post.TopicId
	default:
		return false
	}
	if topicID == 0 {
		return false
	}
	topic := topics.Get(topicID)
	if topic.Id == 0 || topic.Status != 1 || topic.VisibilityStatus != topics.VisibilityActive {
		return false
	}
	if !moderationservice.CanModerateAnyCategory(userID, topic.CategoryIds) {
		return false
	}
	if usage.TargetType == fileUsage.TargetTopic {
		post = posts.Get(topic.FirstPostId)
	}
	if post.Id == 0 || post.VisibilityStatus != posts.VisibilityActive {
		return false
	}
	if revision.Id != 0 {
		if post.PostNo == 1 {
			// Category edits require authority over both the current topic and the
			// candidate. A match in either category group alone is insufficient.
			return moderationservice.CanModerateAnyCategory(userID, revision.CategoryIds)
		}
		return true
	}
	// Versioned submissions authorize their own image snapshot above. Legacy
	// topic/post refs can retain draft images omitted from that snapshot.
	if post.LatestRevisionId != 0 {
		return false
	}
	return usage.TargetType == fileUsage.TargetTopic && topic.ProcessStatus != topics.ProcessStatusNormal ||
		usage.TargetType == fileUsage.TargetPost && post.ProcessStatus != posts.ProcessStatusNormal
}

// SaveImgByGinContext handles image uploads with size and content checks.
func SaveImgByGinContext(c *gin.Context) {
	saveImgByGinContext(c, false)
}

func SaveAdminImgByGinContext(c *gin.Context) {
	saveImgByGinContext(c, true)
}

func saveImgByGinContext(c *gin.Context, adminUpload bool) {
	userId := c.GetUint64(`userId`)
	policy, failure := resolveImageUploadPolicy(userId)
	if failure != nil {
		c.JSON(failure.Status, failure.Data)
		return
	}

	file, err := c.FormFile("file")
	if err != nil {
		c.JSON(http.StatusBadRequest, component.FailDataCode(component.MessageUploadFileMissing, nil))
		return
	}

	if failure := policy.validateDeclaredFilename(file.Filename, file.Size); failure != nil {
		c.JSON(failure.Status, failure.Data)
		return
	}
	if failure := policy.validateDeclaredExtension(file.Filename); failure != nil {
		c.JSON(failure.Status, failure.Data)
		return
	}

	src, err := file.Open()
	if err != nil {
		c.JSON(http.StatusInternalServerError, component.FailDataCode(component.MessageUploadReadFailed, nil))
		return
	}
	defer func() { _ = src.Close() }()

	fileData, err := io.ReadAll(io.LimitReader(src, policy.MaxSize+1))
	if err != nil {
		c.JSON(http.StatusInternalServerError, component.FailDataCode(component.MessageUploadContentReadFailed, nil))
		return
	}
	if int64(len(fileData)) > policy.MaxSize {
		c.JSON(http.StatusBadRequest, component.FailDataCode(
			component.MessageUploadFileTooLarge,
			component.MessageParams{"maxSizeKb": policy.MaxSize / 1024}))
		return
	}
	// 内容校验与直传完成同口径（issue #1393）：真实类型只由文件头决定，与声明扩展名
	// 冲突时以真实类型入库/命名；错误只回稳定 messageCode，不回解析细节。
	contentType, err := detectUploadedImageContent(bytes.NewReader(fileData))
	if err != nil {
		c.JSON(http.StatusBadRequest, component.FailDataCode(imageContentFailureCode(err), nil))
		return
	}
	if failure := policy.validateDetectedContentType(contentType); failure != nil {
		c.JSON(failure.Status, failure.Data)
		return
	}

	folderName := time.Now().Format("2006/01/02")

	entity, err := filedata.SaveFileFromUpload(userId, fileData, contentType, folderName)
	if err != nil {
		c.JSON(http.StatusInternalServerError, component.FailDataCode(
			component.MessageUploadSaveFailed,

			component.MessageParams{"error": err.Error()}))
		return
	}
	if err := fileusageservice.AddUploadOwner(userId, entity.Name); err != nil {
		if cleanupErr := filedata.DeleteByName(entity.Name); cleanupErr != nil {
			slog.Error("clean up image after ownership registration failure")
		}
		c.JSON(http.StatusInternalServerError, component.FailDataCode(component.MessageUploadSaveFailed, nil))
		return
	}
	media, mediaErr := filedata.ProcessUploadedImage(entity.Name, fileData)
	if mediaErr != nil {
		slog.Warn("process uploaded image variants failed", "fileName", entity.Name, "error", mediaErr)
	}
	if adminUpload {
		fileusageservice.AddAdminUpload(userId, entity.Name)
	}

	result := map[string]any{
		"url":      entity.GetAccessPath(),
		"filename": file.Filename,
		"size":     len(fileData),
	}
	if media.Width > 0 && media.Height > 0 {
		result["imageMetadata"] = media
	}
	c.JSON(http.StatusOK, component.SuccessDataCode(result, component.MessageUploadSuccess, nil))
}
