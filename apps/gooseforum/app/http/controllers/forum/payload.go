package forum

import (
	"cmp"
	"context"
	"errors"
	"fmt"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/anonymousidentityservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/decorationservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/feedservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/publicationservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/registrationservice"
	"log/slog"
	"maps"
	"math"
	"net/url"
	"slices"
	"strconv"
	"strings"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/feedconfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/headmarkup"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/i18n"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/markdown2html"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/setting"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/urlutil"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/component"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/transform"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/vo"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/defaultconfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/filemodel/filedata"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/category"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/eventNotification"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/pageConfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/postRevisions"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/postUserAction"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/posts"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topicUserAction"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userActivities"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userFollow"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userStatistics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/hotdataserve"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/agentservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/appleauthservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/badgeservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/campusservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/chatservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/fileusageservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/moderationservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/notificationservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/oauthservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/permission"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/postservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/profileprivacyservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/searchservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/themeservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/topicpolicyservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/topicunseenservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/unreadservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/urlconfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/userservice"
	"github.com/gin-gonic/gin"
	"github.com/samber/lo"
)

const payloadVersion = "1.0"

func siteTitle() string {
	siteConfig := hotdataserve.GetSiteSettingsConfigCache()
	if siteConfig.SiteName != "" {
		return siteConfig.SiteName
	}
	return "YourTJHub"
}

func pageTitle(title string) string {
	siteName := siteTitle()
	if title == "" || title == siteName {
		return siteName
	}
	return title + " - " + siteName
}

type PagePayload struct {
	Component PageComponent `json:"component"`
	Props     any           `json:"props"`
	Meta      PageMeta      `json:"meta"`
	Layout    LayoutPayload `json:"layout"`
	URL       string        `json:"url"`
	Version   string        `json:"version"`
}

type PageMeta struct {
	Title       string         `json:"title"`
	Description string         `json:"description,omitempty"`
	Canonical   string         `json:"canonical,omitempty"`
	PrevURL     string         `json:"prevUrl,omitempty"`
	NextURL     string         `json:"nextUrl,omitempty"`
	Robots      string         `json:"robots,omitempty"`
	OpenGraph   *OpenGraphMeta `json:"openGraph,omitempty"`
	Twitter     *TwitterMeta   `json:"twitter,omitempty"`
	JSONLD      any            `json:"jsonLd,omitempty"`
}

type OpenGraphMeta struct {
	Title         string   `json:"title,omitempty"`
	Description   string   `json:"description,omitempty"`
	Type          string   `json:"type,omitempty"`
	URL           string   `json:"url,omitempty"`
	SiteName      string   `json:"siteName,omitempty"`
	Image         string   `json:"image,omitempty"`
	PublishedTime string   `json:"publishedTime,omitempty"`
	ModifiedTime  string   `json:"modifiedTime,omitempty"`
	Author        string   `json:"author,omitempty"`
	Section       string   `json:"section,omitempty"`
	Tags          []string `json:"tags,omitempty"`
}

type TwitterMeta struct {
	Card        string `json:"card,omitempty"`
	Title       string `json:"title,omitempty"`
	Description string `json:"description,omitempty"`
	Image       string `json:"image,omitempty"`
}

type ErrorPageProps struct {
	Code        string                  `json:"code"`
	Title       string                  `json:"title"`
	MessageCode component.MessageCode   `json:"messageCode,omitempty"`
	Params      component.MessageParams `json:"params,omitempty"`
}

type LoginPageProps struct {
	PasswordSignupState   string   `json:"passwordSignupState"`
	TongjiRegistration    bool     `json:"tongjiRegistration,omitempty"`
	InitialMode           string   `json:"initialMode"`
	RedirectURL           string   `json:"redirectUrl"`
	GitHubURL             string   `json:"githubUrl"`
	GitHubReady           bool     `json:"githubReady"`
	GoogleURL             string   `json:"googleUrl"`
	AppleReady            bool     `json:"appleReady"`
	GoogleReady           bool     `json:"googleReady"`
	TongjiReady           bool     `json:"tongjiReady"`
	TongjiURL             string   `json:"tongjiUrl"`
	TongjiNotice          string   `json:"tongjiNotice"`
	TermsOfServiceEnabled bool     `json:"termsOfServiceEnabled"`
	PrivacyPolicyEnabled  bool     `json:"privacyPolicyEnabled"`
	AllowedDomains        []string `json:"allowedDomains"`
	// CaptchaRequired 站点安全设置（issue #1278）：关闭时前端不渲染验证码、
	// 不做必填校验；服务端 checkCaptchaForRequest 对 !required 也直接放行。
	CaptchaRequired bool `json:"captchaRequired"`
	// OAuthNotice 标记本次到达注册页来自 OAuth 回调（纯新号改道，issue #531），
	// 前端在注册表单上方渲染「先注册、后绑定」提示。
	OAuthNotice bool `json:"oauthNotice"`
}

type ResetPasswordPageProps struct {
	Token string `json:"token"`
}

type LayoutPayload struct {
	DailyRanking bool                `json:"dailyRanking,omitempty"`
	Site         SitePayload         `json:"site"`
	Viewer       ViewerPayload       `json:"viewer"`
	Header       []NavItemPayload    `json:"header,omitempty"`
	Sidebar      SidebarPayload      `json:"sidebar"`
	Footer       FooterPayload       `json:"footer"`
	Unread       UnreadStatusPayload `json:"unread"`
	Posting      PostingPayload      `json:"posting"`
	Theme        ThemePayload        `json:"theme"`
	UmamiEnabled bool                `json:"umamiEnabled"`
}

type PostingPayload struct {
	MaxTitleLength int `json:"maxTitleLength"`
}

type ThemePayload struct {
	Enabled    bool              `json:"enabled"`
	Href       string            `json:"href,omitempty"`
	Colors     map[string]string `json:"colors,omitempty"`
	Current    string            `json:"current"`
	ThemeColor string            `json:"themeColor"`
}

type UnreadStatusPayload struct {
	*inboxmail.MailboxSignals
	Notifications          bool     `json:"notifications"`
	Messages               bool     `json:"messages"`
	ModerationReports      bool     `json:"moderationReports"`
	LatestNotificationType string   `json:"latestNotificationType,omitempty"`
	LatestUnreadId         uint64   `json:"latestUnreadId,omitempty"`
	NotificationCount      *int64   `json:"notificationCount,omitempty"`
	MessageCount           *int64   `json:"messageCount,omitempty"`
	BadgeStyle             string   `json:"badgeStyle"`
	BadgeCategories        []string `json:"badgeCategories"`
}

type SitePayload struct {
	Name        string `json:"name"`
	Description string `json:"description"`
	URL         string `json:"url,omitempty"`
	Logo        string `json:"logo"`
	Favicon     string `json:"favicon"`
	// ExternalLinks is server-only: the HTML template consumes it, but clients
	// never render custom head markup and must not receive a duplicate in JSON.
	ExternalLinks string `json:"-"`
	BrandType     string `json:"brandType"`
	BrandText     string `json:"brandText"`
	BrandImage    string `json:"brandImage"`
	// TrustedExternalDomains 外链免确认白名单（issue #1200）：小写主机名清单，
	// 条目覆盖其全部子域；客户端仅对 normal_external 风险豁免确认弹层。
	TrustedExternalDomains []string `json:"trustedExternalDomains"`
}

type ViewerPayload struct {
	Decoration                *decorationservice.Display `json:"decoration,omitempty"`
	ID                        uint64                     `json:"id"`
	Username                  string                     `json:"username"`
	Email                     string                     `json:"email"`
	AvatarURL                 string                     `json:"avatarUrl"`
	IsAuthenticated           bool                       `json:"isAuthenticated"`
	CanAccessAdmin            bool                       `json:"canAccessAdmin"`
	CanManageAgents           bool                       `json:"canManageAgents"`
	IsModerator               bool                       `json:"isModerator"`
	RequiresEmailVerification bool                       `json:"requiresEmailVerification"`
	AdminPermissions          []uint64                   `json:"adminPermissions"`
}

type NavItemPayload struct {
	Key       string `json:"key"`
	Label     string `json:"label"`
	I18nLabel string `json:"i18nLabel,omitempty"`
	URL       string `json:"url"`
}

type CategoryNavPayload struct {
	ID    uint64 `json:"id"`
	Label string `json:"label"`
	URL   string `json:"url"`
	Icon  string `json:"icon,omitempty"`
	Color string `json:"color"`
}

type SidebarGroupPayload struct {
	Key       string           `json:"key"`
	Title     string           `json:"title"`
	I18nLabel string           `json:"i18nLabel,omitempty"`
	Items     []NavItemPayload `json:"items"`
}

type SidebarPayload struct {
	Main       []NavItemPayload      `json:"main,omitempty"`
	Resources  []NavItemPayload      `json:"resources,omitempty"`
	Groups     []SidebarGroupPayload `json:"groups,omitempty"`
	Categories []CategoryNavPayload  `json:"categories"`
	ActiveKey  string                `json:"activeKey"`
	// Mode 指示当前视图：forum（默认）/ wiki。
	Mode string `json:"mode,omitempty"`
	// WikiTree 在 wiki 模式下填充（左栏导航树）。
	WikiTree []WikiTreeNamespacePayload `json:"wikiTree,omitempty"`
}

// WikiTreeNamespacePayload wiki 导航树的 namespace 分组。
type WikiTreeNamespacePayload struct {
	Name  string                `json:"name"`
	Label string                `json:"label"`
	Nodes []WikiTreeNodePayload `json:"nodes"`
}

// WikiTreeNodePayload wiki 导航树的递归节点。
type WikiTreeNodePayload struct {
	Kind     string                `json:"kind"`
	PageId   uint64                `json:"pageId"`
	Path     string                `json:"path"`
	Title    string                `json:"title"`
	Active   bool                  `json:"active"`
	Children []WikiTreeNodePayload `json:"children"`
}

type FooterPayload struct {
	Links   []pageConfig.FooterItem `json:"links"`
	Primary []string                `json:"primary"`
}

type HomeProps struct {
	SnapshotID    string                  `json:"snapshotId,omitempty"`
	SeenProofs    []feedservice.SeenProof `json:"seenProofs,omitempty"`
	ActualSort    string                  `json:"actualSort,omitempty"`
	DegradeReason string                  `json:"degradeReason,omitempty"`
	FeedTrace     string                  `json:"feedTrace,omitempty"`
	Sort          string                  `json:"sort"`
	Tabs          []TabPayload            `json:"tabs"`
	Topics        []TopicPayload          `json:"topics"`
	Pagination    PaginationPayload       `json:"pagination"`
	Announcement  AnnouncementPayload     `json:"announcement"`
}

type TabPayload struct {
	Key    string `json:"key"`
	Label  string `json:"label"`
	URL    string `json:"url"`
	Active bool   `json:"active"`
}

type PaginationPayload struct {
	Page     int    `json:"page"`
	NextPage int    `json:"nextPage"`
	HasNext  bool   `json:"hasNext"`
	NextURL  string `json:"nextUrl"`
}

type AnnouncementPayload struct {
	Enabled     bool                      `json:"enabled"`
	HTML        string                    `json:"html"`
	PublishedAt string                    `json:"publishedAt,omitempty"`
	Items       []AnnouncementItemPayload `json:"items,omitempty"`
}

type AnnouncementItemPayload struct {
	ID    string `json:"id"`
	Title string `json:"title"`
	HTML  string `json:"html"`
}

type QuotedTopicPayload struct {
	Solved      bool                `json:"solved,omitempty"`
	ID          uint64              `json:"id"`
	Title       string              `json:"title,omitempty"`
	Description string              `json:"description,omitempty"`
	URL         string              `json:"url,omitempty"`
	Author      *TopicAuthorPayload `json:"author,omitempty"`
	Images      []string            `json:"images,omitempty"`
	CreatedAt   string              `json:"createdAt,omitempty"`
	ContentType int8                `json:"contentType,omitempty"`
	Unavailable bool                `json:"unavailable,omitempty"`
}

type TopicPayload struct {
	Solved         bool                     `json:"solved"`
	FeedTrace      string                   `json:"feedTrace,omitempty"`
	FeedPosition   *int                     `json:"feedPosition,omitempty"`
	FeedReason     string                   `json:"feedReason,omitempty"`
	ID             uint64                   `json:"id"`
	Title          string                   `json:"title"`
	Description    string                   `json:"description"`
	FirstImageURL  string                   `json:"firstImageUrl,omitempty"`
	Images         []string                 `json:"images,omitempty"`
	ImageMetadata  []filedata.ImageMetadata `json:"imageMetadata,omitempty"`
	URL            string                   `json:"url"`
	PinWeight      int                      `json:"pinWeight"`
	ProcessStatus  int8                     `json:"processStatus"`
	Author         TopicAuthorPayload       `json:"author"`
	Participants   []TopicAuthorPayload     `json:"participants"`
	Categories     []TopicCategoryPayload   `json:"categories"`
	ReplyCount     uint64                   `json:"replyCount"`
	ViewCount      uint64                   `json:"viewCount"`
	LikeCount      uint64                   `json:"likeCount"`
	RepostCount    uint64                   `json:"repostCount"`
	ActivityText   string                   `json:"activityText"`
	LastUpdateTime string                   `json:"lastUpdateTime"`
	Unseen         bool                     `json:"unseen,omitempty"`
	ContentType    int8                     `json:"contentType"`
	// Nil means personal state is unavailable, never an assumed false value.
	Liked       *bool               `json:"liked,omitempty"`
	Bookmarked  *bool               `json:"bookmarked,omitempty"`
	Reposted    *bool               `json:"reposted,omitempty"`
	QuotedTopic *QuotedTopicPayload `json:"quotedTopic,omitempty"`
}

type TopicAuthorPayload struct {
	Decoration *decorationservice.Display `json:"decoration,omitempty"`
	Kind       string                     `json:"kind,omitempty"`
	PublicUID  string                     `json:"publicUid,omitempty"`
	ProfileURL string                     `json:"profileUrl,omitempty"`
	ID         uint64                     `json:"id"`
	Username   string                     `json:"username"`
	Nickname   string                     `json:"nickname,omitempty"`
	AvatarURL  string                     `json:"avatarUrl"`
	WornBadge  *badgeservice.UserBadge    `json:"wornBadge,omitempty"`
}

type TopicCategoryPayload struct {
	ID    uint64 `json:"id"`
	Name  string `json:"name"`
	URL   string `json:"url"`
	Color string `json:"color"`
}

type TopicDetailProps struct {
	Topic       TopicDetailPayload `json:"topic"`
	PostStream  PostWindowPayload  `json:"postStream"`
	HotTopics   []TopicPayload     `json:"hotTopics"`
	Permissions TopicPermissions   `json:"permissions"`
}

type TopicDetailPayload struct {
	Solved               bool                   `json:"solved"`
	AgentRepliesDisabled bool                   `json:"agentRepliesDisabled"`
	ID                   uint64                 `json:"id"`
	Title                string                 `json:"title"`
	Description          string                 `json:"description"`
	FirstImageURL        string                 `json:"firstImageUrl,omitempty"`
	Images               []string               `json:"images,omitempty"`
	URL                  string                 `json:"url"`
	TopicStatus          int8                   `json:"topicStatus"`
	ProcessStatus        int8                   `json:"processStatus"`
	AuthorDeleted        bool                   `json:"authorDeleted"`
	ModeratorRemoved     bool                   `json:"moderatorRemoved"`
	Author               TopicAuthorPayload     `json:"author"`
	Participants         []TopicAuthorPayload   `json:"participants"`
	Categories           []TopicCategoryPayload `json:"categories"`
	ReplyCount           uint64                 `json:"replyCount"`
	MaxPostNo            uint64                 `json:"maxPostNo"`
	ViewCount            uint64                 `json:"viewCount"`
	LikeCount            uint64                 `json:"likeCount"`
	RepostCount          uint64                 `json:"repostCount"`
	IsLiked              bool                   `json:"isLiked"`
	IsBookmarked         bool                   `json:"isBookmarked"`
	IsWatched            bool                   `json:"isWatched"`
	IsReposted           bool                   `json:"isReposted"`
	QuotedTopic          *QuotedTopicPayload    `json:"quotedTopic,omitempty"`
	CreatedAt            string                 `json:"createdAt"`
	UpdatedAt            string                 `json:"updatedAt"`
	ContentType          int8                   `json:"contentType"`
}

type PostPayload struct {
	Mentions           []postservice.PostMention `json:"mentions"`
	ID                 uint64                    `json:"id"`
	TopicID            uint64                    `json:"topicId"`
	PostNo             uint64                    `json:"postNo"`
	Content            string                    `json:"content"`
	RenderedContent    string                    `json:"renderedContent"`
	ProcessStatus      int8                      `json:"processStatus"`
	IsHidden           bool                      `json:"isHidden"`
	IsAuthorDeleted    bool                      `json:"isAuthorDeleted"`
	IsModeratorRemoved bool                      `json:"isModeratorRemoved"`
	CanModerate        bool                      `json:"canModerate"`
	Author             TopicAuthorPayload        `json:"author"`
	IsAnonymous        bool                      `json:"isAnonymous"`
	CreatedAt          string                    `json:"createdAt"`
	ReplyToPostID      uint64                    `json:"replyToPostId,omitempty"`
	ReplyToUserID      uint64                    `json:"replyToUserId,omitempty"`
	ReplyToUsername    string                    `json:"replyToUsername,omitempty"`
	IsOwnPost          bool                      `json:"isOwnPost"`
	UpdatedAt          string                    `json:"updatedAt"`
	LastEditor         *TopicAuthorPayload       `json:"lastEditor,omitempty"`
	LastEditedAt       string                    `json:"lastEditedAt,omitempty"`
	RevisionCount      int64                     `json:"revisionCount"`
	LikeCount          uint64                    `json:"likeCount"`
	IsLiked            bool                      `json:"isLiked"`
	IsBookmarked       bool                      `json:"isBookmarked"`
	IsAnswer           bool                      `json:"isAnswer"`
	// IsSolution marks a reply floor the question owner selected as a solution.
	IsSolution bool `json:"isSolution"`
	// CanMarkSolution is true only for the question owner on a public reply
	// written by another account.
	CanMarkSolution bool `json:"canMarkSolution"`
	// Images is the topic gallery (topics.Entity.PublicGallery), only on the visible first
	// post (postNo 1) of a post window; omitted for replies and for a hidden,
	// author-deleted or moderator-removed first post (issue #1228).
	Images []string `json:"images,omitempty"`
}

// attachFirstPostGallery copies the topic gallery onto the first post of a
// window, following the same visibility as the first post's content.
func attachFirstPostGallery(items []PostPayload, gallery []string) {
	if len(gallery) == 0 {
		return
	}
	for i := range items {
		item := &items[i]
		if item.PostNo != 1 || item.IsHidden || item.IsAuthorDeleted || item.IsModeratorRemoved {
			continue
		}
		item.Images = append([]string{}, gallery...)
	}
}

type ReplyTargetPayload struct {
	ID                 uint64             `json:"id"`
	PostNo             uint64             `json:"postNo,omitempty"`
	Author             TopicAuthorPayload `json:"author"`
	IsAnonymous        bool               `json:"isAnonymous"`
	RenderedContent    string             `json:"renderedContent,omitempty"`
	IsAuthorDeleted    bool               `json:"isAuthorDeleted,omitempty"`
	IsModeratorRemoved bool               `json:"isModeratorRemoved,omitempty"`
	Unavailable        bool               `json:"unavailable,omitempty"`
}

type PostWindowPayload struct {
	Posts        []PostPayload        `json:"posts"`
	ReplyTargets []ReplyTargetPayload `json:"replyTargets"`
	AnchorPostID uint64               `json:"anchorPostId,omitempty"`
	BeforePostNo uint64               `json:"beforePostNo,omitempty"`
	AfterPostNo  uint64               `json:"afterPostNo,omitempty"`
	HasBefore    bool                 `json:"hasBefore"`
	HasAfter     bool                 `json:"hasAfter"`
	Total        int64                `json:"total"`
	MaxPostNo    uint64               `json:"maxPostNo"`
}

type TopicPermissions struct {
	CanManageAgentReplies bool `json:"canManageAgentReplies"`
	IsOwnTopic            bool `json:"isOwnTopic"`
	CanPost               bool `json:"canPost"`
	CanModerateTopic      bool `json:"canModerateTopic"`
}

type UserProfileProps struct {
	User           *vo.UserCard             `json:"user"`
	Section        string                   `json:"section"`
	ActivityTab    string                   `json:"activityTab"`
	Tabs           []TabPayload             `json:"tabs"`
	ActivityTabs   []TabPayload             `json:"activityTabs"`
	Pagination     PaginationPayload        `json:"pagination"`
	Badges         []badgeservice.UserBadge `json:"badges"`
	Topics         []TopicPayload           `json:"topics"`
	Reposts        []UserRepostPayload      `json:"reposts"`
	Activities     []UserActivityPayload    `json:"activities"`
	Replies        []UserReplyPayload       `json:"replies"`
	Likes          []UserLikePayload        `json:"likes"`
	Bookmarks      []UserBookmarkPayload    `json:"bookmarks"`
	Following      []UserConnectionPayload  `json:"following"`
	Followers      []UserConnectionPayload  `json:"followers"`
	IsOwnProfile   bool                     `json:"isOwnProfile"`
	CanManageAgent bool                     `json:"canManageAgent"`
	CanMessage     bool                     `json:"canMessage"`
	CanFollow      bool                     `json:"canFollow"`
	MessageURL     string                   `json:"messageUrl"`
	SettingsURL    string                   `json:"settingsUrl"`
	// Visibility reports which profile sections this viewer may see.
	Visibility UserProfileVisibilityPayload `json:"visibility"`
}

// UserProfileVisibilityPayload mirrors the owner's profile privacy settings
// as resolved for the current viewer (issue #1124).
type UserProfileVisibilityPayload struct {
	ProfileTopics   ProfileSectionVisibilityPayload `json:"profileTopics"`
	ProfileActivity ProfileSectionVisibilityPayload `json:"profileActivity"`
	ProfileLikes    ProfileSectionVisibilityPayload `json:"profileLikes"`
	FollowingList   ProfileSectionVisibilityPayload `json:"followingList"`
	FollowersList   ProfileSectionVisibilityPayload `json:"followersList"`
}

type ProfileSectionVisibilityPayload struct {
	Visible bool `json:"visible"`
	// Reason is present only for hidden sections: signin | followers | mutual | private.
	Reason string `json:"reason,omitempty"`
	// Audience is present only on the owner's own profile.
	Audience string `json:"audience,omitempty"`
}

type UserActivityPayload struct {
	// Viewer state is absent for guests, unavailable targets and older servers.
	Liked          *bool  `json:"liked,omitempty"`
	Bookmarked     *bool  `json:"bookmarked,omitempty"`
	LikeCount      *int64 `json:"likeCount,omitempty"`
	ID             uint64 `json:"id"`
	Action         int    `json:"action"`
	SubjectType    string `json:"subjectType"`
	SubjectID      uint64 `json:"subjectId"`
	ContentPreview string `json:"contentPreview"`
	URL            string `json:"url"`
	Label          string `json:"label"`
	CreatedAt      string `json:"createdAt"`
}

type UserReplyPayload struct {
	// Viewer interaction state is absent for guests, unavailable targets and older servers.
	Liked           *bool               `json:"liked,omitempty"`
	Bookmarked      *bool               `json:"bookmarked,omitempty"`
	LikeCount       *int64              `json:"likeCount,omitempty"`
	ParentAuthor    *TopicAuthorPayload `json:"parentAuthor,omitempty"`
	URL             string              `json:"url"`
	Excerpt         string              `json:"excerpt"`
	CreatedAt       string              `json:"createdAt"`
	TopicTitle      string              `json:"topicTitle"`
	ParentExcerpt   string              `json:"parentExcerpt,omitempty"`
	ParentCreatedAt string              `json:"parentCreatedAt,omitempty"`
	ID              uint64              `json:"id"`
	TopicID         uint64              `json:"topicId"`
	PostNo          uint64              `json:"postNo"`
	ParentPostNo    uint64              `json:"parentPostNo,omitempty"`
	TopicReplyCount uint64              `json:"topicReplyCount"`
	TopicViewCount  uint64              `json:"topicViewCount"`
}

type UserLikePayload struct {
	Author       *TopicAuthorPayload `json:"author,omitempty"`
	Excerpt      string              `json:"excerpt,omitempty"`
	ThumbnailURL string              `json:"thumbnailUrl,omitempty"`
	ID           uint64              `json:"id"`
	TopicID      uint64              `json:"topicId"`
	Title        string              `json:"title"`
	URL          string              `json:"url"`
	LikedAt      string              `json:"likedAt"`
}

type UserRepostPayload struct {
	ID         uint64       `json:"id"`
	Topic      TopicPayload `json:"topic"`
	RepostedAt string       `json:"repostedAt"`
}

type UserBookmarkPayload struct {
	Author       *TopicAuthorPayload `json:"author,omitempty"`
	ThumbnailURL string              `json:"thumbnailUrl,omitempty"`
	ID           uint64              `json:"id"`
	Type         string              `json:"type"` // topic | post
	TopicID      uint64              `json:"topicId"`
	PostID       uint64              `json:"postId,omitempty"`
	PostNo       uint64              `json:"postNo,omitempty"`
	Title        string              `json:"title"`
	Excerpt      string              `json:"excerpt,omitempty"`
	URL          string              `json:"url"`
	BookmarkedAt string              `json:"bookmarkedAt"`
}

type UserConnectionPayload struct {
	Decoration  *decorationservice.Display `json:"decoration,omitempty"`
	ID          uint64                     `json:"id"`
	Username    string                     `json:"username"`
	Nickname    string                     `json:"nickname"`
	AvatarURL   string                     `json:"avatarUrl"`
	Bio         string                     `json:"bio"`
	URL         string                     `json:"url"`
	IsFollowing bool                       `json:"isFollowing"`
	// IsMutualFollowing 为 viewer 视角：双向关注（viewer 关注该用户且对方也关注 viewer）。
	IsMutualFollowing bool `json:"isMutualFollowing"`
	IsSelf            bool `json:"isSelf"`
}

type CategoryPageProps struct {
	Category   CategoryHeaderPayload `json:"category"`
	Sort       string                `json:"sort"`
	Tabs       []TabPayload          `json:"tabs"`
	Topics     []TopicPayload        `json:"topics"`
	Pagination PaginationPayload     `json:"pagination"`
}

type CategoryHeaderPayload struct {
	ID          uint64 `json:"id"`
	Name        string `json:"name"`
	Description string `json:"description"`
	Icon        string `json:"icon"`
	Color       string `json:"color"`
	URL         string `json:"url"`
}

type LinksPageProps struct {
	Groups     []LinkGroupPayload `json:"groups"`
	TotalCount int                `json:"totalCount"`
}

type LinkGroupPayload struct {
	Name  string              `json:"name"`
	Emoji string              `json:"emoji"`
	Color string              `json:"color"`
	Links []FriendLinkPayload `json:"links"`
}

type FriendLinkPayload struct {
	Name    string `json:"name"`
	Desc    string `json:"desc"`
	URL     string `json:"url"`
	LogoURL string `json:"logoUrl"`
}

type SponsorsPageProps struct {
	Sections   []SponsorSectionPayload  `json:"sections"`
	TotalCount int                      `json:"totalCount"`
	Content    SponsorsPageIntroPayload `json:"content"`
	Contact    SponsorsContactPayload   `json:"contact"`
	Rules      []SponsorsRulePayload    `json:"rules"`
}

type SponsorSectionPayload struct {
	Key      string           `json:"key"`
	Label    string           `json:"label"`
	Tone     string           `json:"tone"`
	Sponsors []SponsorPayload `json:"sponsors"`
}

type SponsorPayload struct {
	Name      string `json:"name"`
	Message   string `json:"message"`
	Link      string `json:"link"`
	AvatarURL string `json:"avatarUrl"`
}

type SponsorsPageIntroPayload = pageConfig.SponsorsPageIntro

type SponsorsContactPayload = pageConfig.SponsorsContact

type SponsorsRulePayload = pageConfig.SponsorsRule

type NotificationsPageProps struct {
	Category      string                `json:"category"`
	Filter        string                `json:"filter"`
	Total         int64                 `json:"total"`
	UnreadCount   int64                 `json:"unreadCount"`
	Notifications []NotificationPayload `json:"notifications"`
	Pagination    PaginationPayload     `json:"pagination"`
}

type DraftsPageProps struct {
	Total      int64             `json:"total"`
	Drafts     []DraftPayload    `json:"drafts"`
	Pagination PaginationPayload `json:"pagination"`
}

type DraftPayload struct {
	ID            uint64                 `json:"id"`
	Title         string                 `json:"title"`
	Description   string                 `json:"description"`
	EditURL       string                 `json:"editUrl"`
	ReplyCount    uint64                 `json:"replyCount"`
	ViewCount     uint64                 `json:"viewCount"`
	ProcessStatus int8                   `json:"processStatus"`
	UpdatedAt     string                 `json:"updatedAt"`
	CreatedAt     string                 `json:"createdAt"`
	Categories    []TopicCategoryPayload `json:"categories"`
}

type NotificationPayload struct {
	ID        uint64                                `json:"id"`
	EventType string                                `json:"eventType"`
	IsRead    bool                                  `json:"isRead"`
	CreatedAt string                                `json:"createdAt"`
	Title     string                                `json:"title"`
	Content   string                                `json:"content"`
	Actor     TopicAuthorPayload                    `json:"actor"`
	Topic     *NotificationTopicPayload             `json:"topic,omitempty"`
	Payload   eventNotification.NotificationPayload `json:"payload"`
}

type NotificationTopicPayload struct {
	ID    uint64 `json:"id"`
	Title string `json:"title"`
	URL   string `json:"url"`
}

type MessagesPageProps struct {
	Conversations  []*vo.ChatItemVo        `json:"conversations"`
	SuggestedUsers []UserConnectionPayload `json:"suggestedUsers"`
}

type SettingsPageProps struct {
	User             *vo.UserDetailedVo   `json:"user"`
	Stats            SettingsStatsPayload `json:"stats"`
	Tabs             []TabPayload         `json:"tabs"`
	AppleOAuthReady  bool                 `json:"appleOAuthReady"`
	GoogleOAuthReady bool                 `json:"googleOAuthReady"`
	// CanSetPassword 标记当前用户可走 set-password 首次设密（issue #530：
	// 无邮箱 OAuth 绑定账号）。服务端按同一资格门禁计算，前端据此切换
	// 「设置密码 / 修改密码」表单，不向前端暴露密码状态。
	CanSetPassword bool `json:"canSetPassword"`
}

type SettingsStatsPayload struct {
	TopicCount        uint   `json:"topicCount"`
	ReplyCount        uint   `json:"replyCount"`
	FollowerCount     uint   `json:"followerCount"`
	FollowingCount    uint   `json:"followingCount"`
	LikeReceivedCount uint   `json:"likeReceivedCount"`
	LikeGivenCount    uint   `json:"likeGivenCount"`
	CollectionCount   uint   `json:"collectionCount"`
	CreatedAt         string `json:"createdAt"`
}

type PublishPageProps struct {
	TopicID     uint64                   `json:"topicId"`
	IsEditing   bool                     `json:"isEditing"`
	Categories  []PublishCategoryPayload `json:"categories"`
	Topic       PublishTopicPayload      `json:"topic"`
	QuotedTopic *QuotedTopicPayload      `json:"quotedTopic,omitempty"`
}

type PublishCategoryPayload struct {
	ID    uint64 `json:"id"`
	Name  string `json:"name"`
	Color string `json:"color"`
}

type ModerationPageProps struct {
	CategoryTabs []TabPayload      `json:"categoryTabs"`
	Topics       []TopicPayload    `json:"topics"`
	Pagination   PaginationPayload `json:"pagination"`
}

type PublishTopicPayload struct {
	AgentRepliesDisabled bool     `json:"agentRepliesDisabled"`
	Identity             string   `json:"identity"`
	Images               []string `json:"images"`
	Title                string   `json:"title"`
	Content              string   `json:"content"`
	CategoryIDs          []uint64 `json:"categoryIds"`
	TopicStatus          int8     `json:"topicStatus"`
	ContentType          int8     `json:"contentType"`
	QuoteTopicId         uint64   `json:"quoteTopicId,omitempty"`
}

type SearchPageProps struct {
	Query             string                  `json:"query"`
	Scope             string                  `json:"scope"`
	Topics            []TopicPayload          `json:"topics"`
	Users             []UserSearchPayload     `json:"users"`
	Categories        []CategorySearchPayload `json:"categories"`
	Courses           []CourseSearchPayload   `json:"courses"`
	Total             int64                   `json:"total"`
	UsersTotal        int64                   `json:"usersTotal"`
	CategoriesTotal   int64                   `json:"categoriesTotal"`
	CoursesTotal      int64                   `json:"coursesTotal"`
	TotalPages        int                     `json:"totalPages"`
	Pagination        PaginationPayload       `json:"pagination"`
	FailedScopes      []string                `json:"failedScopes,omitempty"`
	SearchUnavailable bool                    `json:"searchUnavailable,omitempty"`
}

// CourseSearchPayload 课程搜索结果展示数据（由 PG 重构填充）。
// TeacherId/TeacherName 为 (code, teacher) 复合身份下的卡片身份教师（无教师时省略）。
type CourseSearchPayload struct {
	ID          uint64   `json:"id"`
	PrimaryCode string   `json:"primaryCode"`
	Name        string   `json:"name"`
	Department  string   `json:"department"`
	CreditX10   int      `json:"creditX10"`
	Aliases     []string `json:"aliases"`
	TeacherId   uint64   `json:"teacherId,omitempty"`
	TeacherName string   `json:"teacherName,omitempty"`
	Instructors []string `json:"instructors"`
	Terms       []string `json:"terms"`
	Campus      []string `json:"campus"`
}

// UserSearchPayload 用户搜索结果展示数据（由 DB 重构填充）
type UserSearchPayload struct {
	Decoration *decorationservice.Display `json:"decoration,omitempty"`
	ID         uint64                     `json:"id"`
	Username   string                     `json:"username"`
	Nickname   string                     `json:"nickname"`
	AvatarURL  string                     `json:"avatarUrl"`
	Bio        string                     `json:"bio"`
}

// CategorySearchPayload 分类搜索结果展示数据（由 DB 重构填充）
type CategorySearchPayload struct {
	ID    uint64 `json:"id"`
	Name  string `json:"name"`
	Slug  string `json:"slug"`
	Icon  string `json:"icon"`
	Color string `json:"color"`
	Desc  string `json:"desc"`
}

func buildLayout(c *gin.Context, activeKey string) LayoutPayload {
	siteConfig := hotdataserve.GetSiteSettingsConfigCache()
	chrome := hotdataserve.GetSiteChromeConfigCache()
	currentUser := component.GetLoginUser(c)
	viewer := ViewerPayload{}
	if currentUser != nil {
		securityConfig := hotdataserve.GetSecuritySettingsConfigCache()
		viewer = ViewerPayload{
			ID:                        currentUser.UserId,
			Username:                  currentUser.Username,
			Email:                     currentUser.Email,
			AvatarURL:                 currentUser.AvatarUrl,
			Decoration:                currentUser.Decoration,
			IsAuthenticated:           currentUser.UserId > 0,
			CanAccessAdmin:            currentUser.CanAccessAdmin,
			CanManageAgents:           agentservice.CanAccessManagement(currentUser.UserId),
			IsModerator:               moderationservice.CanAccessModeration(currentUser.UserId),
			RequiresEmailVerification: currentUser.UserId > 0 && securityConfig.EnableEmailVerification && currentUser.IsActivated == users.ActivationPending,
			AdminPermissions:          buildAdminPermissions(currentUser.UserId),
		}
	}
	unread := buildUnreadStatus(viewer.ID)

	footerInfo := chrome.FooterInfo
	footerPrimary := make([]string, 0, len(footerInfo.Primary))
	for _, item := range footerInfo.Primary {
		footerPrimary = append(footerPrimary, item.Content)
	}
	// 渲染防线（issue #409）：历史脏配置不进入前台 href/src，SSR 与 SPA
	// payload 一律用净化后的副本（不 mutate 共享 chrome 缓存）。
	footerLinks := make([]pageConfig.FooterItem, 0, len(footerInfo.List))
	for _, item := range footerInfo.List {
		item.Url = urlutil.Clean(urlutil.SiteLink, item.Url)
		footerLinks = append(footerLinks, item)
	}
	brandType := chrome.BrandType
	brandText := chrome.BrandText
	brandImage := urlutil.Clean(urlutil.Image, chrome.BrandImage)

	// 渲染防线（issue #1244）：站点设置里的整段 <head> 与重复
	// viewport/title/description 不进入 SSR 模板，也不进入客户端 payload。
	return LayoutPayload{
		UmamiEnabled: !viewer.IsAuthenticated && setting.IsProduction() && hotdataserve.GetPrivacyPolicyConfigCache().Enabled,
		Site: SitePayload{
			Name:          siteConfig.SiteName,
			Description:   siteConfig.SiteDescription,
			URL:           urlutil.Clean(urlutil.External, siteConfig.SiteUrl),
			Logo:          urlutil.Clean(urlutil.Image, siteConfig.SiteLogo),
			Favicon:       urlutil.Clean(urlutil.Image, siteConfig.SiteLogo),
			ExternalLinks: publicLayoutScripts(viewer.IsAuthenticated, siteConfig.ExternalLinks),
			BrandType:     brandType,
			BrandText:     brandText,
			BrandImage:    brandImage,
			// 读取路径已由 GetSiteSettingsConfig 归一化并保证非 nil（issue #1200）。
			TrustedExternalDomains: siteConfig.TrustedExternalDomains,
		},
		Viewer:       viewer,
		DailyRanking: feedconfig.RankReady(),
		Header:       buildChromeNavItems(chrome.Header),
		Sidebar: buildSidebarPayload(
			hotdataserve.GetCategory(),
			activeKey,
		),
		Footer: FooterPayload{
			Links:   footerLinks,
			Primary: footerPrimary,
		},
		Unread: unread,
		Posting: PostingPayload{
			MaxTitleLength: hotdataserve.GetPostingSettingsConfigCache().TextControl.MaxTitleLength,
		},
		Theme: buildThemePayload(c),
	}
}

func buildThemePayload(c *gin.Context) ThemePayload {
	runtimeTheme := themeservice.Runtime()
	colors := runtimeTheme.Colors.Payload()
	current := currentThemeFromCookie(c)
	return ThemePayload{
		Enabled:    runtimeTheme.Enabled,
		Href:       runtimeTheme.Href,
		Colors:     colors,
		Current:    current,
		ThemeColor: themeColor(colors, current),
	}
}

func currentThemeFromCookie(c *gin.Context) string {
	if c != nil {
		if value, err := c.Cookie("goose-site-theme"); err == nil && isSiteTheme(value) {
			return value
		}
	}
	return themeservice.LightName
}

func isSiteTheme(value string) bool {
	return value == themeservice.LightName || value == themeservice.DarkName
}

func themeColor(colors map[string]string, current string) string {
	if color := colors[current]; color != "" {
		return color
	}
	if color := colors[themeservice.LightName]; color != "" {
		return color
	}
	if current == themeservice.DarkName {
		return "#101010"
	}
	return "#fbfdff"
}

func buildAdminPermissions(userID uint64) []uint64 {
	roleID, ok := userservice.GetUserRoleId(userID)
	if !ok || roleID == 0 {
		return []uint64{}
	}
	granted := permission.GetPermissionByRoleId(roleID)
	admin := slices.Contains(granted, permission.Admin)
	items := lo.Filter(permission.All(), func(item permission.Enum, _ int) bool {
		return slices.Contains(granted, item) || (admin && item != permission.RevealAnonymousIdentity)
	})
	return lo.Map(items, func(item permission.Enum, _ int) uint64 {
		return item.Id()
	})
}

func buildUnreadStatus(userID uint64) UnreadStatusPayload {
	status := unreadservice.GetStatus(userID)
	return UnreadStatusPayload{
		MailboxSignals:         status.MailboxSignals,
		Notifications:          status.Notifications,
		Messages:               status.Messages,
		ModerationReports:      moderationservice.HasOpenReports(userID),
		LatestNotificationType: status.LatestNotificationType,
		LatestUnreadId:         status.LatestUnreadId,
		NotificationCount:      status.NotificationCount,
		MessageCount:           status.MessageCount,
		BadgeStyle:             status.BadgeStyle,
		BadgeCategories:        status.BadgeCategories,
	}
}

func buildSidebarPayload(categories []*category.Entity, activeKey string) SidebarPayload {
	chrome := hotdataserve.GetSiteChromeConfigCache()
	categoryItems := make([]CategoryNavPayload, 0, len(categories))
	for _, category := range categories {
		if category == nil {
			continue
		}
		categoryItems = append(categoryItems, CategoryNavPayload{
			ID:    category.Id,
			Label: category.Name,
			URL:   categoryURL(category),
			Icon:  category.Icon,
			Color: category.Color,
		})
	}

	return SidebarPayload{
		Main:       buildChromeNavItems(chrome.MainMenu),
		Resources:  buildChromeNavItems(chrome.Resources),
		Groups:     buildChromeSidebarGroups(chrome.SidebarGroups),
		Categories: categoryItems,
		ActiveKey:  activeKey,
	}
}

func buildChromeSidebarGroups(groups []pageConfig.ChromeGroup) []SidebarGroupPayload {
	result := make([]SidebarGroupPayload, 0, len(groups))
	for _, group := range groups {
		items := buildChromeNavItems(group.Items)
		if (group.Title == "" && group.I18nLabel == "") || len(items) == 0 {
			continue
		}
		result = append(result, SidebarGroupPayload{
			Key:       group.ID,
			Title:     group.Title,
			I18nLabel: group.I18nLabel,
			Items:     items,
		})
	}
	return result
}

func buildChromeNavItems(items []pageConfig.ChromeItem) []NavItemPayload {
	result := make([]NavItemPayload, 0, len(items))
	for _, item := range items {
		if !item.Enabled || (item.Label == "" && item.I18nLabel == "") {
			continue
		}
		url := urlutil.Clean(urlutil.SiteLink, item.URL)
		if url == "" {
			url = "#"
		}
		result = append(result, NavItemPayload{
			Key:       item.ID,
			Label:     item.Label,
			I18nLabel: item.I18nLabel,
			URL:       url,
		})
	}
	return result
}

func buildHomeProps(c *gin.Context, page int, sort string, topics []*vo.TopicsSimpleVo, hasNext bool) HomeProps {
	userID := component.LoginUserId(c)
	nextPage := 0
	if hasNext {
		nextPage = page + 1
	}

	announcement := hotdataserve.GetAnnouncementConfigCache()
	activeItems := announcement.GetActiveItems()
	return HomeProps{
		Sort:   sort,
		Tabs:   buildHomeTabs(sort, userID, requestLang(c)),
		Topics: buildTrackedTopicPayloadsContext(c.Request.Context(), userID, topics),
		Pagination: PaginationPayload{
			Page:     page,
			NextPage: nextPage,
			HasNext:  nextPage > 0,
			NextURL:  buildHomePageURL(sort, nextPage),
		},
		Announcement: AnnouncementPayload{
			Enabled:     announcement.Enabled,
			HTML:        announcement.GetHtmlContent(),
			PublishedAt: announcement.PublishedAt,
			Items: lo.Map(activeItems, func(item pageConfig.AnnouncementItem, _ int) AnnouncementItemPayload {
				return AnnouncementItemPayload{
					ID:    item.ID,
					Title: item.Title,
					HTML:  markdown2html.MarkdownToHTML(item.Content),
				}
			}),
		},
	}
}

func buildTrackedTopicPayloads(userID uint64, topics []*vo.TopicsSimpleVo) []TopicPayload {
	return buildTrackedTopicPayloadsContext(context.Background(), userID, topics)
}

func buildTrackedTopicPayloadsContext(ctx context.Context, userID uint64, topics []*vo.TopicsSimpleVo) []TopicPayload {
	payloads := buildTopicPayloadsContext(ctx, topics)
	if userID == 0 || len(payloads) == 0 {
		return payloads
	}
	topicIDs := make([]uint64, 0, len(payloads))
	for _, topic := range payloads {
		topicIDs = append(topicIDs, topic.ID)
	}
	states, stateErr := topicUserAction.GetByTopicIDsContext(ctx, userID, topicIDs)
	if stateErr != nil {
		slog.Warn("resolve topic interaction state failed", "userId", userID, "error", stateErr)
	} else {
		for i := range payloads {
			state := states[payloads[i].ID]
			liked, bookmarked, reposted := state.LikedAt != nil, state.BookmarkedAt != nil, state.RepostedAt != nil
			payloads[i].Liked, payloads[i].Bookmarked, payloads[i].Reposted = &liked, &bookmarked, &reposted
		}
	}
	activities := make([]topicunseenservice.TopicActivity, 0, len(topics))
	for _, topic := range topics {
		if topic == nil || topic.Id == 0 {
			continue
		}
		activities = append(activities, topicunseenservice.TopicActivity{
			TopicID:      topic.Id,
			LastPostID:   topic.LastPostId,
			LastPostedAt: topic.LastPostedAt,
		})
	}
	unseen, err := topicunseenservice.Resolve(userID, activities, time.Now())
	if err != nil {
		slog.Warn("resolve topic unseen state failed", "userId", userID, "error", err)
		return payloads
	}
	for i := range payloads {
		payloads[i].Unseen = unseen[payloads[i].ID]
	}
	return payloads
}

// IsSafeRedirect 仅允许站内相对路径，拒绝 javascript:、//host、\host、/\host 等危险值。
// 规则实现在 urlconfig.IsSafeRedirect，供 service 层（OAuth 续跳）复用同一份校验。
// 导出供 api 层 OAuth 回调透传 redirect 复用（issue #531，与登录页 props 同规则）。
func IsSafeRedirect(value string) bool {
	return urlconfig.IsSafeRedirect(value)
}

func buildLoginPageProps(c *gin.Context) LoginPageProps {
	mode := "login"
	if c.Query("register") == "true" || c.Query("model") == "register" {
		mode = "register"
	}
	redirectURL := c.Query("redirect")
	if !IsSafeRedirect(redirectURL) {
		redirectURL = ""
	}
	githubReady := oauthservice.IsOAuthProviderReady(oauthservice.ProviderGitHub)
	googleReady := oauthservice.IsOAuthProviderReady(oauthservice.ProviderGoogle)
	githubURL := ""
	googleURL := ""
	if githubReady {
		githubURL = "/api/auth/github"
	}
	if googleReady {
		googleURL = "/api/auth/google"
	}
	tongjiURL := "/api/auth/tongji"
	_, campusErr := campusservice.Configured()
	tongjiNotice := c.Query("tongjiNotice")
	switch tongjiNotice {
	case "failed", "unavailable", "accountExists", "signupDisabled", "accountUnavailable":
	default:
		tongjiNotice = ""
	}
	if redirectURL != "" {
		if githubReady {
			githubURL += "?redirect=" + url.QueryEscape(redirectURL)
		}
		if googleReady {
			googleURL += "?redirect=" + url.QueryEscape(redirectURL)
		}
		tongjiURL += "?redirect=" + url.QueryEscape(redirectURL)
	}
	return LoginPageProps{
		PasswordSignupState:   registrationservice.PasswordAvailability(hotdataserve.GetSecuritySettingsConfigCache()),
		InitialMode:           mode,
		RedirectURL:           redirectURL,
		GitHubURL:             githubURL,
		GitHubReady:           githubReady,
		GoogleURL:             googleURL,
		AppleReady:            appleauthservice.Ready(),
		GoogleReady:           googleReady,
		TongjiReady:           campusErr == nil,
		TongjiURL:             tongjiURL,
		TongjiNotice:          tongjiNotice,
		TermsOfServiceEnabled: hotdataserve.GetTermsOfServiceConfigCache().Enabled,
		PrivacyPolicyEnabled:  hotdataserve.GetPrivacyPolicyConfigCache().Enabled,
		AllowedDomains:        hotdataserve.GetSecuritySettingsConfigCache().AllowedDomains,
		CaptchaRequired:       hotdataserve.GetSecuritySettingsConfigCache().CaptchaRequired,
		OAuthNotice:           c.Query("oauthNotice") == "1",
	}
}

func buildHomeTabs(sort string, userID uint64, lang string) []TabPayload {
	tabs := []TabPayload{
		{Key: "latest", URL: "/", Active: sort == "latest" || sort == ""},
	}
	if userID != 0 {
		tabs = append(tabs, TabPayload{Key: "following", Label: i18n.T(lang, "followingFeed"), URL: "/?sort=following", Active: sort == "following"})
	}
	return append(tabs,
		TabPayload{Key: "hot", URL: "/?sort=hot", Active: sort == "hot"},
		TabPayload{Key: "popular", Label: dailyTabLabel(lang), URL: "/?sort=popular", Active: sort == "popular"},
		TabPayload{Key: topics.SortUnsolved, URL: buildHomePageURL(topics.SortUnsolved, 1), Active: sort == topics.SortUnsolved},
		TabPayload{Key: topics.SortSolved, URL: buildHomePageURL(topics.SortSolved, 1), Active: sort == topics.SortSolved},
	)
}

func buildTopicPayloads(topics []*vo.TopicsSimpleVo) []TopicPayload {
	return buildTopicPayloadsContext(context.Background(), topics)
}

func buildTopicPayloadsContext(ctx context.Context, topics []*vo.TopicsSimpleVo) []TopicPayload {
	categoryMap := hotdataserve.CategoryMap()
	res := make([]TopicPayload, 0, len(topics))
	imageNames := make([]string, 0, len(topics)*2)
	topicIDs := make([]uint64, 0, len(topics))
	quoteIDs := make([]uint64, 0)
	uids := make([]string, 0, len(topics))
	for _, topic := range topics {
		if topic == nil {
			continue
		}
		topicIDs = append(topicIDs, topic.Id)
		if topic.QuoteTopicId > 0 {
			quoteIDs = append(quoteIDs, topic.QuoteTopicId)
		}
		if topic.PersonaUID != "" {
			uids = append(uids, topic.PersonaUID)
		}
		imageURLs := topic.ImageUrls
		if len(imageURLs) == 0 && topic.FirstImageURL != "" {
			imageURLs = []string{topic.FirstImageURL}
		}
		for _, imageURL := range imageURLs {
			imageNames = append(imageNames, fileusageservice.FileNameFromURL(imageURL))
		}
	}
	quotedMap := buildQuotedTopicPayloadsContext(ctx, quoteIDs)
	publicRows, _ := posts.PersonaParticipants(dbconnect.ConnectContext(ctx), topicIDs)
	for _, p := range publicRows {
		uids = append(uids, p.PersonaUID)
	}
	personaMap := anonymousidentityservice.LookupContext(ctx, uids)
	imageMetadata, err := filedata.ImageMetadataByNamesContext(ctx, imageNames)
	if err != nil {
		slog.Warn("resolve feed image metadata failed", "error", err)
		imageMetadata = nil
	}
	for _, topic := range topics {
		if topic == nil {
			continue
		}
		categories := make([]TopicCategoryPayload, 0, len(topic.CategoriesId))
		for i, categoryID := range topic.CategoriesId {
			name := ""
			color := "#9ca3af"
			categoryPath := ""
			if i < len(topic.Categories) {
				name = topic.Categories[i]
			}
			if category, ok := categoryMap[categoryID]; ok && category != nil {
				name = category.Name
				color = category.Color
				categoryPath = categoryURL(category)
			}
			if name == "" {
				continue
			}
			if categoryPath == "" {
				categoryPath = urlconfig.Category(name, categoryID)
			}
			categories = append(categories, TopicCategoryPayload{
				ID:    categoryID,
				Name:  name,
				URL:   categoryPath,
				Color: color,
			})
		}
		imageURLs := topic.ImageUrls
		if len(imageURLs) == 0 && topic.FirstImageURL != "" {
			imageURLs = []string{topic.FirstImageURL}
		}
		images := make([]filedata.ImageMetadata, 0, len(imageURLs))
		for _, imageURL := range imageURLs {
			name := fileusageservice.FileNameFromURL(imageURL)
			if metadata, ok := imageMetadata[name]; ok {
				metadata.URL = imageURL
				images = append(images, metadata)
			}
		}

		author := TopicAuthorPayload{Kind: "member", ID: topic.AuthorId, Username: topic.Username, Nickname: topic.Nickname, AvatarURL: topic.AvatarUrl}
		if topic.PersonaUID != "" {
			// Public boundaries project from the persona row independently of
			// upstream transforms, including when that public row is missing.
			author = personaAuthorPayload(topic.PersonaUID, personaMap[topic.PersonaUID])
		}
		res = append(res, TopicPayload{
			ID:             topic.Id,
			Title:          topic.Title,
			Description:    topic.Description,
			FirstImageURL:  topic.FirstImageURL,
			Images:         topic.ImageUrls,
			ImageMetadata:  images,
			URL:            urlconfig.PostDetail(topic.Id),
			PinWeight:      topic.PinWeight,
			ProcessStatus:  topic.ProcessStatus,
			Author:         author,
			Participants:   buildParticipants(topic),
			Categories:     categories,
			ReplyCount:     topic.CommentCount,
			ViewCount:      topic.ViewCount,
			LikeCount:      topic.LikeCount,
			RepostCount:    topic.RepostCount,
			QuotedTopic:    quotedMap[topic.QuoteTopicId],
			ActivityText:   topic.LastUpdateTime,
			LastUpdateTime: topic.LastUpdateTime,
			ContentType:    topic.ContentType,
			Solved:         topic.Solved,
		})
	}
	byTopic := map[uint64][]TopicAuthorPayload{}
	for _, p := range publicRows {
		byTopic[p.TopicID] = append(byTopic[p.TopicID], personaAuthorPayload(p.PersonaUID, personaMap[p.PersonaUID]))
	}
	for i := range res {
		res[i].Participants = append(res[i].Participants, byTopic[res[i].ID]...)
		if len(res[i].Participants) > 4 {
			res[i].Participants = res[i].Participants[:4]
		}
	}
	var displayAuthors []*TopicAuthorPayload
	for i := range res {
		displayAuthors = append(displayAuthors, &res[i].Author)
		for j := range res[i].Participants {
			displayAuthors = append(displayAuthors, &res[i].Participants[j])
		}
	}
	fillAuthorDecorations(ctx, displayAuthors)
	return res
}

func buildParticipants(topic *vo.TopicsSimpleVo) []TopicAuthorPayload {
	participants := make([]TopicAuthorPayload, 0, len(topic.Posters)+1)
	seen := map[uint64]bool{}
	add := func(user TopicAuthorPayload) {
		if user.ID == 0 || seen[user.ID] {
			return
		}
		seen[user.ID] = true
		participants = append(participants, user)
	}
	for _, poster := range topic.Posters {
		if poster.PersonaUID != "" {
			continue // Persona participants are projected from public post rows above.
		}
		add(TopicAuthorPayload{ID: poster.Id, Username: poster.Username, Nickname: poster.Nickname, AvatarURL: poster.AvatarUrl})
	}
	if topic.PersonaUID == "" {
		add(TopicAuthorPayload{ID: topic.AuthorId, Username: topic.Username, Nickname: topic.Nickname, AvatarURL: topic.AvatarUrl})
	}
	if len(participants) > 4 {
		return participants[:4]
	}
	return participants
}

func buildHomePageURL(sort string, page int) string {
	if page <= 0 {
		return ""
	}
	if page == 1 {
		if sort != "" && sort != "latest" {
			values := url.Values{}
			values.Set("sort", sort)
			return "/?" + values.Encode()
		}
		return "/"
	}
	values := url.Values{}
	if sort != "" && sort != "latest" {
		values.Set("sort", sort)
	}
	values.Set("page", strconv.Itoa(page))
	return "/?" + values.Encode()
}

func categoryURL(category *category.Entity) string {
	slug := category.Slug
	if slug == "" {
		slug = category.Name
	}
	return urlconfig.Category(slug, category.Id)
}

func activeKeyForHome(sort string) string {
	switch sort {
	case "hot":
		return "hot"
	case "popular":
		return "popular"
	default:
		return "topics"
	}
}

func buildPageURL(c *gin.Context) string {
	return component.GetBaseUri(c) + c.Request.URL.String()
}

func buildHomeMeta(c *gin.Context, page int, sort string, hasNext bool) PageMeta {
	siteConfig := hotdataserve.GetSiteSettingsConfigCache()
	canonicalPath := "/"
	if sort == "latest" && page > 1 {
		canonicalPath = buildHomePageURL(sort, page)
	}
	meta := PageMeta{
		Title:       siteTitle(),
		Description: siteConfig.SiteDescription,
		Canonical:   component.GetBaseUri(c) + canonicalPath,
	}
	if page > 1 {
		meta.PrevURL = buildHomePageURL(sort, page-1)
	}
	if hasNext {
		meta.NextURL = buildHomePageURL(sort, page+1)
	}
	return meta
}

func buildTopicDetailProps(c *gin.Context, topic *topics.Entity, firstPost *posts.Entity, liveTopic *topics.Entity, liveFirstPost *posts.Entity, anchorPostNo uint64) TopicDetailProps {
	currentUserID := component.LoginUserId(c)
	canModerate := moderationservice.CanModerateAnyCategory(currentUserID, topic.CategoryIds)
	if liveTopic == nil {
		liveTopic = topic
	}
	if liveFirstPost == nil {
		liveFirstPost = firstPost
	}
	questionOwnerID := uint64(0)
	if topicpolicyservice.IsMarkableQuestion(liveTopic, liveFirstPost) {
		questionOwnerID = liveTopic.UserId
	}
	postEntities, hasBefore, hasAfter := topicInitialPosts(topic, anchorPostNo, posts.WindowViewer{UserID: currentUserID, CanModerate: canModerate})
	if anchorPostNo <= 1 && len(postEntities) == 0 && firstPost != nil && firstPost.Id != 0 {
		postEntities = append(postEntities, firstPost)
	}
	if anchorPostNo <= 1 && firstPost != nil && firstPost.Id != 0 && topic.VisibilityStatus != topics.VisibilityActive {
		firstPostLoaded := false
		for _, item := range postEntities {
			if item != nil && item.Id == firstPost.Id {
				firstPostLoaded = true
				break
			}
		}
		if !firstPostLoaded {
			postEntities = append([]*posts.Entity{firstPost}, postEntities...)
		}
	}
	userIDs := make([]uint64, 0, len(postEntities)+1)
	seenUserIDs := make(map[uint64]struct{}, len(postEntities)+1)
	if topic.UserId > 0 && topic.PersonaUID == "" {
		seenUserIDs[topic.UserId] = struct{}{}
		userIDs = append(userIDs, topic.UserId)
	}
	for _, item := range postEntities {
		if item == nil {
			continue
		}
		// 匿名楼层作者不进 userMap：不进入 participants 身份表面（issue #524）。
		// IsOwnPost 是 currentUserID == item.UserId 的直接比较，不依赖 userMap。
		if item.IsAnonymous {
			continue
		}
		if _, seen := seenUserIDs[item.UserId]; seen {
			continue
		}
		seenUserIDs[item.UserId] = struct{}{}
		userIDs = append(userIDs, item.UserId)
	}
	userMap := users.GetMapByIds(userIDs)

	return TopicDetailProps{
		Topic: buildTopicDetailPayload(c, topic, firstPost, userMap),
		PostStream: buildPostWindowPayloadFromEntities(
			postEntities,
			userMap,
			currentUserID,
			canModerate,
			hasBefore,
			hasAfter,
			int64(topic.PostSeq),
			topic.PostSeq,
			0,
			firstPost,
			questionOwnerID,
		),
		HotTopics: buildTopicHotTopics(currentUserID, topic.Id),
		Permissions: TopicPermissions{
			CanManageAgentReplies: currentUserID != 0 && currentUserID == topic.UserId && topic.TopicType == topics.TopicTypeForum && topic.VisibilityStatus == topics.VisibilityActive,
			IsOwnTopic:            currentUserID == topic.UserId,
			// 待审话题只有作者与审核员能看到：通过前不开放回复（回复接口同样拒绝）。
			CanPost:          canPostTopic(currentUserID, topic, firstPost, canModerate),
			CanModerateTopic: canModerate,
		},
	}
}

// canPostTopic mirrors the reply gate on the topic's published state: a
// pending revision is only a preview and does not block replies.
func canPostTopic(currentUserID uint64, topic *topics.Entity, firstPost *posts.Entity, canModerate bool) bool {
	return currentUserID > 0 && (topic.ProcessStatus == topics.ProcessStatusNormal || canModerate) &&
		(firstPost.ContentType == posts.ContentTypeRegular || firstPost.ContentType == posts.ContentTypeQuestion || firstPost.ContentType == posts.ContentTypeThought || firstPost.ContentType == posts.ContentTypeArticle)
}

func topicInitialPosts(topic *topics.Entity, anchorPostNo uint64, viewer posts.WindowViewer) ([]*posts.Entity, bool, bool) {
	after := uint64(0)
	if anchorPostNo > 1 {
		after = anchorPostNo - 1
	}
	items := posts.GetByTopicPostNoAfter(topic.Id, after, postWindowLimit+1, viewer)
	hasAfter := len(items) > postWindowLimit
	if hasAfter {
		items = items[:postWindowLimit]
	}
	return items, anchorPostNo > 1, hasAfter
}

func buildPostWindowPayloadFromEntities(postEntities []*posts.Entity, userMap map[uint64]*users.EntityComplete, currentUserID uint64, canModerate bool, hasBefore bool, hasAfter bool, total int64, maxPostNo uint64, anchorPostID uint64, firstPost *posts.Entity, questionOwnerID uint64) PostWindowPayload {
	// 对非版主过滤待审（ProcessStatus=2）帖子：待审内容不应出现在普通用户流中，
	// 避免渲染为空占位；作者自己的待审帖保留（issue #975：作者能看到自己审核中的
	// 内容）。封禁帖（ProcessStatus=1）保留现有"已处理"占位语义。
	if !canModerate {
		filtered := make([]*posts.Entity, 0, len(postEntities))
		for _, item := range postEntities {
			if item == nil || (item.ProcessStatus == posts.ProcessStatusPending && !ownPendingPost(item, currentUserID)) {
				continue
			}
			filtered = append(filtered, item)
		}
		postEntities = filtered
	}
	payloadPosts, replyTargets := buildPostPayloads(postEntities, userMap, currentUserID, canModerate, firstPost, questionOwnerID)
	var beforePostNo uint64
	var afterPostNo uint64
	if len(postEntities) > 0 {
		beforePostNo = postEntities[0].PostNo
		afterPostNo = postEntities[len(postEntities)-1].PostNo
	}
	return PostWindowPayload{
		Posts:        payloadPosts,
		ReplyTargets: replyTargets,
		AnchorPostID: anchorPostID,
		BeforePostNo: beforePostNo,
		AfterPostNo:  afterPostNo,
		HasBefore:    hasBefore,
		HasAfter:     hasAfter,
		Total:        total,
		MaxPostNo:    maxPostNo,
	}
}

func buildPostPayloads(postEntities []*posts.Entity, userMap map[uint64]*users.EntityComplete, currentUserID uint64, canModerate bool, firstPost *posts.Entity, questionOwnerID uint64) ([]PostPayload, []ReplyTargetPayload) {
	// Eligibility is decided from the persisted public rows before pending
	// owner revisions are projected onto the display copies below.
	canMarkSolution := make(map[uint64]bool, len(postEntities))
	if questionOwnerID != 0 && currentUserID == questionOwnerID {
		for _, item := range postEntities {
			if topicpolicyservice.CanMarkSolution(currentUserID, questionOwnerID, item) {
				canMarkSolution[item.Id] = true
			}
		}
	}
	// A hidden, removed, blocked or purged floor must not keep showing the
	// solution stamp after the topic-level mirror has cleared.
	visibleSolution := make(map[uint64]bool, len(postEntities))
	for _, item := range postEntities {
		if item != nil && item.IsSolution && item.PostNo > 1 && !item.DeletedAt.Valid &&
			item.ProcessStatus == posts.ProcessStatusNormal && item.VisibilityStatus == posts.VisibilityActive &&
			item.RetentionStatus != posts.RetentionPurged {
			visibleSolution[item.Id] = true
		}
	}
	owned := make([]*posts.Entity, 0, len(postEntities))
	for _, item := range postEntities {
		if item == nil {
			continue
		}
		copy := *item
		dummy := topics.Entity{VisibilityStatus: topics.VisibilityActive}
		publicationservice.OwnerSnapshot(&dummy, &copy, currentUserID, false)
		owned = append(owned, &copy)
	}
	postEntities = owned
	postMap := make(map[uint64]*posts.Entity, len(postEntities))
	for _, item := range postEntities {
		if item != nil {
			postMap[item.Id] = item
		}
	}

	missingParentIDs := make([]uint64, 0)
	seenMissingParentIDs := make(map[uint64]struct{})
	for _, item := range postEntities {
		if item == nil || item.ReplyToPostId == 0 {
			continue
		}
		if _, ok := postMap[item.ReplyToPostId]; !ok {
			if _, seen := seenMissingParentIDs[item.ReplyToPostId]; seen {
				continue
			}
			seenMissingParentIDs[item.ReplyToPostId] = struct{}{}
			missingParentIDs = append(missingParentIDs, item.ReplyToPostId)
		}
	}
	for _, parent := range posts.GetByIds(missingParentIDs) {
		if parent != nil {
			postMap[parent.Id] = parent
		}
	}

	personaUIDs := make([]string, 0, len(postMap))
	for _, post := range postMap {
		if post.PersonaUID != "" {
			personaUIDs = append(personaUIDs, post.PersonaUID)
		}
	}
	personaMap := anonymousidentityservice.Lookup(personaUIDs)
	personaAuthor := func(uid string) TopicAuthorPayload { return personaAuthorPayload(uid, personaMap[uid]) }
	missingUserIDs := make([]uint64, 0, len(postMap))
	seenMissingUserIDs := make(map[uint64]struct{}, len(postMap))
	for _, parent := range postMap {
		if parent == nil {
			continue
		}
		if _, loaded := userMap[parent.UserId]; loaded {
			continue
		}
		if _, seen := seenMissingUserIDs[parent.UserId]; !seen {
			seenMissingUserIDs[parent.UserId] = struct{}{}
			missingUserIDs = append(missingUserIDs, parent.UserId)
		}
		// 最后编辑者也要进 userMap，供 lastEditor 卡片构建
		if parent.LastEditorId > 0 {
			if _, seen := seenMissingUserIDs[parent.LastEditorId]; !seen {
				seenMissingUserIDs[parent.LastEditorId] = struct{}{}
				missingUserIDs = append(missingUserIDs, parent.LastEditorId)
			}
		}
	}
	maps.Copy(userMap, users.GetMapByIds(missingUserIDs))
	wornBadges := badgeservice.GetWornBadges(selectedWornBadges(userMap))
	decorations := decorationservice.EffectiveBatch(context.Background(), lo.Keys(userMap))
	authorPayload := func(userID uint64) TopicAuthorPayload {
		author := userPayloadWithWornBadge(userID, userMap, wornBadges[userID])
		applyAuthorDecoration(&author, decorations[userID])
		return author
	}

	// Determine if this is a question topic
	isQuestionTopic := firstPost != nil && firstPost.ContentType == posts.ContentTypeQuestion

	res := make([]PostPayload, 0, len(postEntities))
	// postMap 以全部非空楼层指针初始化并补充缺失父帖，取其值渲染即为整页
	// 全量且不重复，避免同一贴纸帖进入队列两次被重复渲染。
	renderEntities := make([]*posts.Entity, 0, len(postMap))
	for _, parent := range postMap {
		renderEntities = append(renderEntities, parent)
	}
	postservice.EnsureRenderedHTMLBatch(renderEntities)
	replyTargets := make([]ReplyTargetPayload, 0, len(seenMissingParentIDs))
	seenReplyTargets := make(map[uint64]struct{}, len(seenMissingParentIDs))
	for _, item := range postEntities {
		if item == nil {
			continue
		}
		var author TopicAuthorPayload
		if item.PersonaUID != "" {
			author = personaAuthor(item.PersonaUID)
		} else if item.IsAnonymous {
			author = anonymousPostAuthor()
		} else {
			author = authorPayload(item.UserId)
		}
		replyToName, replyToUserID := "", uint64(0)
		if item.ReplyToPostId > 0 {
			if parent, ok := postMap[item.ReplyToPostId]; ok && parent != nil && parent.TopicId == item.TopicId && (parent.ProcessStatus == 0 || canModerate) {
				// 回复对象为匿名楼层时，不暴露其真实作者（issue #524）。
				if parent.IsAnonymous {
					replyToName = "匿名同学"
					if parent.PersonaUID != "" {
						replyToName = personaAuthor(parent.PersonaUID).Username
					}
				} else {
					parentAuthor := authorPayload(parent.UserId)
					replyToName = parentAuthor.Username
					replyToUserID = parentAuthor.ID
				}
			}
			if _, seen := seenReplyTargets[item.ReplyToPostId]; !seen {
				seenReplyTargets[item.ReplyToPostId] = struct{}{}
				replyTargets = append(replyTargets, buildReplyTargetPayload(item.TopicId, item.ReplyToPostId, postMap, userMap, wornBadges, canModerate))
			}
		}
		content := item.Content
		renderedContent := item.RenderedHTML
		isHidden := item.ProcessStatus != 0
		isAuthorDeleted := isAuthorDeletedVisibility(item.VisibilityStatus)
		isModeratorRemoved := isModeratorRemovedVisibility(item.VisibilityStatus)
		if isHidden && !canModerate && !ownPendingPost(item, currentUserID) {
			content = ""
			renderedContent = ""
		}
		if isAuthorDeleted || isModeratorRemoved {
			content = ""
			renderedContent = ""
		}
		var lastEditor *TopicAuthorPayload
		lastEditedAt := ""
		if item.PersonaUID != "" && item.LastEditorId > 0 {
			editor := personaAuthor(item.PersonaUID)
			lastEditor = &editor
			if item.LastEditedAt != nil {
				lastEditedAt = item.LastEditedAt.Format(time.RFC3339)
			}
		}
		// 匿名楼层（issue #524）：last_editor_id 即真实作者（一次自编辑即暴露），
		// 公开载荷不回显编辑者身份；编辑事实仍可经 updatedAt/revisionCount 感知。
		if item.LastEditorId > 0 && !item.IsAnonymous {
			editor := authorPayload(item.LastEditorId)
			lastEditor = &editor
			if item.LastEditedAt != nil {
				lastEditedAt = item.LastEditedAt.Format(time.RFC3339)
			}
		}

		// Determine if this post is an answer
		isAnswer := isQuestionTopic && item.PostNo > 1 && item.ReplyToPostId == firstPost.Id

		res = append(res, PostPayload{
			ID:                 item.Id,
			TopicID:            item.TopicId,
			PostNo:             item.PostNo,
			Content:            content,
			RenderedContent:    renderedContent,
			ProcessStatus:      item.ProcessStatus,
			IsHidden:           isHidden,
			IsAuthorDeleted:    isAuthorDeleted,
			IsModeratorRemoved: isModeratorRemoved,
			CanModerate:        canModerate,
			Author:             author,
			IsAnonymous:        item.IsAnonymous,
			CreatedAt:          item.CreatedAt.Format(time.RFC3339),
			ReplyToPostID:      item.ReplyToPostId,
			ReplyToUserID:      replyToUserID,
			ReplyToUsername:    replyToName,
			IsOwnPost:          currentUserID == item.UserId,
			UpdatedAt:          item.UpdatedAt.Format(time.RFC3339),
			LastEditor:         lastEditor,
			LastEditedAt:       lastEditedAt,
			IsAnswer:           isAnswer,
			IsSolution:         visibleSolution[item.Id],
			CanMarkSolution:    canMarkSolution[item.Id],
		})
	}

	// 楼层点赞计数与当前用户状态：聚合查询一次补齐
	postIDs := make([]uint64, 0, len(res))
	for _, item := range postEntities {
		if item != nil {
			postIDs = append(postIDs, item.Id)
		}
	}
	revisionCounts := postRevisions.CountByPostIds(postIDs)
	likeCounts := postUserAction.CountLikesByPostIds(postIDs)
	userPostStates := postUserAction.GetStateMapByUserAndPostIds(currentUserID, postIDs)
	for i := range res {
		res[i].LikeCount = likeCounts[res[i].ID]
		res[i].RevisionCount = revisionCounts[res[i].ID]
		if state, ok := userPostStates[res[i].ID]; ok {
			res[i].IsLiked = state.LikedAt != nil
			res[i].IsBookmarked = state.BookmarkedAt != nil
		}
	}
	// Resolve only the bodies this viewer may read, never hidden/deleted text.
	contents := make([]string, len(res))
	for i := range res {
		contents[i] = res[i].Content
	}
	mentions := postservice.ResolvePostMentions(contents)
	for i := range res {
		res[i].Mentions = mentions[i]
	}
	for i := range replyTargets {
		applyAuthorDecoration(&replyTargets[i].Author, decorations[replyTargets[i].Author.ID])
	}
	return res, replyTargets
}

func buildReplyTargetPayload(topicID, postID uint64, postMap map[uint64]*posts.Entity, userMap map[uint64]*users.EntityComplete, wornBadges map[uint64]*badgeservice.UserBadge, canModerate bool) ReplyTargetPayload {
	target := ReplyTargetPayload{ID: postID, Unavailable: true}
	parent, ok := postMap[postID]
	if !ok || parent == nil || parent.TopicId != topicID {
		return target
	}
	if parent.RetentionStatus == posts.RetentionPurged {
		return target
	}
	if parent.ProcessStatus != 0 && !canModerate {
		return target
	}
	target.PostNo = parent.PostNo
	if parent.IsAnonymous {
		target.Author = anonymousPostAuthor()
		if parent.PersonaUID != "" {
			target.Author = personaAuthor(parent.PersonaUID)
		}
		target.IsAnonymous = true
	} else {
		target.Author = userPayloadWithWornBadge(parent.UserId, userMap, wornBadges[parent.UserId])
	}
	target.IsAuthorDeleted = isAuthorDeletedVisibility(parent.VisibilityStatus)
	target.IsModeratorRemoved = isModeratorRemovedVisibility(parent.VisibilityStatus)
	if !target.IsAuthorDeleted && !target.IsModeratorRemoved {
		// buildPostPayloads 已对 postMap 全量执行 EnsureRenderedHTMLBatch（含读时
		// 贴纸解析），这里直接复用就地结果，避免每个引用目标再各查一次贴纸表。
		target.RenderedContent = parent.RenderedHTML
	}
	target.Unavailable = false
	return target
}

func buildTopicHotTopics(viewerID, currentTopicID uint64) []TopicPayload {
	topicPage := hotdataserve.GetLatestTopicsSimpleVoPaginated(viewerID, 1, "hot")
	filtered := make([]*vo.TopicsSimpleVo, 0, 6)
	for _, topic := range topicPage.Topics {
		if topic == nil || topic.Id == currentTopicID {
			continue
		}
		filtered = append(filtered, topic)
		if len(filtered) >= 6 {
			break
		}
	}
	return buildTopicPayloads(filtered)
}

func buildTopicDetailPayload(c *gin.Context, topic *topics.Entity, firstPost *posts.Entity, userMap map[uint64]*users.EntityComplete) TopicDetailPayload {
	wornBadges := badgeservice.GetWornBadges(selectedWornBadges(userMap))
	decorations := decorationservice.EffectiveBatch(context.Background(), lo.Keys(userMap))
	authorPayload := func(userID uint64) TopicAuthorPayload {
		author := userPayloadWithWornBadge(userID, userMap, wornBadges[userID])
		applyAuthorDecoration(&author, decorations[userID])
		return author
	}
	participants := make([]TopicAuthorPayload, 0, len(userMap))
	seen := map[uint64]bool{}
	addParticipant := func(userID uint64) {
		if userID == 0 || seen[userID] {
			return
		}
		seen[userID] = true
		participants = append(participants, authorPayload(userID))
	}
	if topic.PersonaUID == "" {
		addParticipant(topic.UserId)
	} else {
		participants = append(participants, personaAuthor(topic.PersonaUID))
	}
	for userID := range userMap {
		addParticipant(userID)
	}
	publicRows, _ := posts.PersonaParticipants(dbconnect.Connect(), []uint64{topic.Id})
	uids := []string{}
	for _, p := range publicRows {
		if p.PersonaUID != topic.PersonaUID {
			uids = append(uids, p.PersonaUID)
		}
	}
	for _, p := range anonymousidentityservice.Lookup(uids) {
		participants = append(participants, personaAuthorPayload(p.PublicUID, p))
	}
	if len(participants) > 12 {
		participants = participants[:12]
	}

	currentUserID := component.LoginUserId(c)
	isLiked := false
	isBookmarked := false
	isWatched := false
	isReposted := false
	if currentUserID > 0 {
		state := topicUserAction.GetByTopicId(currentUserID, topic.Id)
		isLiked = state.LikedAt != nil
		isBookmarked = state.BookmarkedAt != nil
		isWatched = state.WatchedAt != nil
		isReposted = state.RepostedAt != nil
	}
	var quotedTopic *QuotedTopicPayload
	if topic.QuoteTopicId > 0 {
		ctx := context.Background()
		if c != nil && c.Request != nil {
			ctx = c.Request.Context()
		}
		quotedTopic = buildQuotedTopicPayloadsContext(ctx, []uint64{topic.QuoteTopicId})[topic.QuoteTopicId]
	}

	createdAt := topic.CreatedAt
	updatedAt := topic.UpdatedAt
	if firstPost != nil {
		createdAt = firstPost.CreatedAt
		updatedAt = firstPost.UpdatedAt
	}
	// Detail metadata must follow the first-post gallery policy used by post
	// windows. A reply used as a fallback cannot authorize the stored gallery.
	firstImageURL := ""
	var images []string
	if firstPost != nil && firstPost.Id == topic.FirstPostId && firstPost.TopicId == topic.Id &&
		firstPost.PostNo == 1 && firstPost.ProcessStatus == posts.ProcessStatusNormal &&
		!isAuthorDeletedVisibility(firstPost.VisibilityStatus) && !isModeratorRemovedVisibility(firstPost.VisibilityStatus) &&
		!isAuthorDeletedVisibility(topic.VisibilityStatus) && !isModeratorRemovedVisibility(topic.VisibilityStatus) {
		firstImageURL = topic.FirstImageURL
		images = topic.PublicGallery()
	}

	return TopicDetailPayload{
		AgentRepliesDisabled: topic.AgentRepliesDisabled,
		ID:                   topic.Id,
		Title:                topic.Title,
		Description:          topic.Excerpt,
		FirstImageURL:        firstImageURL,
		Images:               images,
		URL:                  urlconfig.PostDetail(topic.Id),
		TopicStatus:          topic.Status,
		ProcessStatus:        topic.ProcessStatus,
		AuthorDeleted:        isAuthorDeletedVisibility(topic.VisibilityStatus),
		ModeratorRemoved:     isModeratorRemovedVisibility(topic.VisibilityStatus),
		Author: func() TopicAuthorPayload {
			if topic.PersonaUID != "" {
				return personaAuthor(topic.PersonaUID)
			}
			return authorPayload(topic.UserId)
		}(),
		Participants: participants,
		Categories:   categoryPayloads(topic.CategoryIds),
		ReplyCount:   topic.ReplyCount,
		MaxPostNo:    topic.PostSeq,
		ViewCount:    topic.ViewCount,
		LikeCount:    topic.LikeCount,
		RepostCount:  topic.RepostCount,
		IsLiked:      isLiked,
		IsBookmarked: isBookmarked,
		IsWatched:    isWatched,
		IsReposted:   isReposted,
		QuotedTopic:  quotedTopic,
		CreatedAt:    createdAt.Format(time.RFC3339),
		UpdatedAt:    updatedAt.Format(time.RFC3339),
		ContentType:  resolveTopicContentType(firstPost.ContentType),
		Solved:       topic.Solved && topic.TopicType == topics.TopicTypeForum && firstPost.ContentType == posts.ContentTypeQuestion,
	}
}

// resolveTopicContentType 将未设置或存量 0（默认/常规）统一归为文章类型（ContentTypeArticle = 3）。
func resolveTopicContentType(contentType int8) int8 {
	if contentType == posts.ContentTypeRegular {
		return posts.ContentTypeArticle
	}
	return contentType
}

// isAuthorDeletedVisibility 判断内容是否由作者删除或因账号匿名化而进入用户删除态。
func isAuthorDeletedVisibility(visibility string) bool {
	return visibility == posts.VisibilityUserDeleted || visibility == posts.VisibilityAccountAnonymized
}

// isModeratorRemovedVisibility 判断内容是否由管理端治理删除。
func isModeratorRemovedVisibility(visibility string) bool {
	return visibility == posts.VisibilityModeratorRemoved
}

func categoryPayloads(ids []uint64) []TopicCategoryPayload {
	categoryMap := hotdataserve.CategoryMap()
	res := make([]TopicCategoryPayload, 0, len(ids))
	for _, id := range ids {
		category, ok := categoryMap[id]
		if !ok || category == nil {
			continue
		}
		res = append(res, TopicCategoryPayload{
			ID:    category.Id,
			Name:  category.Name,
			URL:   categoryURL(category),
			Color: category.Color,
		})
	}
	return res
}

func userPayload(userID uint64, userMap map[uint64]*users.EntityComplete) TopicAuthorPayload {
	user, ok := userMap[userID]
	if !ok || user == nil {
		if userID == 0 {
			// 无关联（如未分配的 handler）回退为「匿名用户」。
			return TopicAuthorPayload{ID: userID, Username: "匿名用户", AvatarURL: urlconfig.GetDefaultAvatar()}
		}
		// 用户不存在或已注销（软删）时回退为「已注销用户」（PRD R10）。
		return TopicAuthorPayload{ID: userID, Username: "已注销用户", AvatarURL: urlconfig.GetDefaultAvatar()}
	}
	author := userPayloadWithWornBadge(userID, userMap, badgeservice.GetWornBadge(userID, user.WornBadgeCode))
	return author
}

// anonymousPostAuthor 返回匿名楼层（issue #524）的公开作者占位：隐藏真实
// user_id/用户名/头像，前端按 isAnonymous 渲染本地化占位；作者管理仍走 IsOwnPost。
func anonymousPostAuthor() TopicAuthorPayload {
	return TopicAuthorPayload{ID: 0, Username: "匿名同学", AvatarURL: ""}
}

func selectedWornBadges(userMap map[uint64]*users.EntityComplete) map[uint64]string {
	selected := make(map[uint64]string, len(userMap))
	for userID, user := range userMap {
		if user != nil && user.WornBadgeCode != "" {
			selected[userID] = user.WornBadgeCode
		}
	}
	return selected
}

func userPayloadWithWornBadge(userID uint64, userMap map[uint64]*users.EntityComplete, wornBadge *badgeservice.UserBadge) TopicAuthorPayload {
	user, ok := userMap[userID]
	if !ok || user == nil {
		if userID == 0 {
			return TopicAuthorPayload{ID: userID, Username: "匿名用户", AvatarURL: urlconfig.GetDefaultAvatar()}
		}
		return TopicAuthorPayload{ID: userID, Username: "已注销用户", AvatarURL: urlconfig.GetDefaultAvatar()}
	}
	return TopicAuthorPayload{ID: userID, Username: user.Username, Nickname: user.Nickname, AvatarURL: user.GetWebAvatarUrl(), WornBadge: wornBadge}
}

func buildTopicMeta(c *gin.Context, topic TopicDetailPayload, postStream ...[]PostPayload) PageMeta {
	baseURL := component.GetBaseUri(c)
	canonical := baseURL + topic.URL
	// meta/OG/Twitter/JSON-LD 是纯文本落点：贴纸 token 在此只表现为文字，一律去掉。
	description := markdown2html.StripStickerTokens(topic.Description)
	if description == "" {
		description = i18n.T(requestLang(c), "meta.topicDesc", "title", topic.Title, "site", siteTitle())
	}
	// 无标题瞬间的结构化数据用摘要作 headline，避免导出空 headline。
	headline := topic.Title
	if headline == "" {
		headline = description
	}
	inlineImages := topicImageURLs(topic, baseURL)
	categoryNames := lo.Map(topic.Categories, func(item TopicCategoryPayload, _ int) string { return item.Name })
	section := ""
	if len(categoryNames) > 0 {
		section = categoryNames[0]
	}
	publishedAt := parsePayloadTime(topic.CreatedAt)
	modifiedAt := parsePayloadTime(topic.UpdatedAt)
	publishedTime := ""
	modifiedTime := ""
	if !publishedAt.IsZero() {
		publishedTime = publishedAt.Format(time.RFC3339)
	}
	if !modifiedAt.IsZero() {
		modifiedTime = modifiedAt.Format(time.RFC3339)
	}
	jsonLD := vo.ArticleJSONLD{
		Context:          "https://schema.org",
		Type:             "DiscussionForumPosting",
		Headline:         headline,
		Description:      description,
		Text:             topicPlainText(requestLang(c), topic),
		Image:            inlineImages,
		Author:           vo.Person{Type: "Person", Name: topic.Author.Username, URL: baseURL + publicAuthorProfilePath(topic.Author)},
		Publisher:        vo.Organization{Type: "Organization", Name: siteTitle(), URL: baseURL},
		DatePublished:    publishedTime,
		DateModified:     modifiedTime,
		URL:              canonical,
		MainEntityOfPage: canonical,
		ArticleSection:   section,
		Keywords:         categoryNames,
		CommentCount:     topic.ReplyCount,
		InteractionStatistic: []vo.InteractionCounter{
			{Type: "InteractionCounter", InteractionType: "https://schema.org/CommentAction", UserInteractionCount: topic.ReplyCount},
			{Type: "InteractionCounter", InteractionType: "https://schema.org/LikeAction", UserInteractionCount: topic.LikeCount},
			{Type: "InteractionCounter", InteractionType: "https://schema.org/ViewAction", UserInteractionCount: topic.ViewCount},
		},
	}
	if len(postStream) > 0 {
		jsonLD.Comment = buildTopicJSONLDComments(postStream[0], canonical)
	}
	return PageMeta{
		Title:       pageTitle(topic.Title),
		Description: description,
		Canonical:   canonical,
		OpenGraph: &OpenGraphMeta{
			Title:         headline,
			Description:   description,
			Type:          "article",
			URL:           canonical,
			SiteName:      siteTitle(),
			PublishedTime: publishedTime,
			ModifiedTime:  modifiedTime,
			Author:        topic.Author.Username,
			Section:       section,
			Tags:          categoryNames,
			Image:         firstString(inlineImages),
		},
		Twitter: &TwitterMeta{
			Card:        "summary",
			Title:       headline,
			Description: description,
			Image:       firstString(inlineImages),
		},
		JSONLD: jsonLD,
	}
}

const (
	topicJSONLDCommentLimit     = 5
	topicJSONLDCommentTextLimit = 300
)

func buildTopicJSONLDComments(posts []PostPayload, canonical string) []vo.Comment {
	comments := make([]vo.Comment, 0, min(len(posts), topicJSONLDCommentLimit))
	for _, post := range posts {
		if post.PostNo <= 1 || post.IsHidden || post.ProcessStatus != 0 {
			continue
		}
		text := truncateSEOText(post.Content, topicJSONLDCommentTextLimit)
		if text == "" {
			continue
		}
		publishedAt := parsePayloadTime(post.CreatedAt)
		publishedTime := ""
		if !publishedAt.IsZero() {
			publishedTime = publishedAt.Format(time.RFC3339)
		}
		comments = append(comments, vo.Comment{
			Type:          "Comment",
			Text:          text,
			Author:        vo.Person{Type: "Person", Name: post.Author.Username, URL: post.Author.ProfileURL},
			DatePublished: publishedTime,
			URL:           canonical + "#post-" + strconv.FormatUint(post.ID, 10),
		})
		if len(comments) >= topicJSONLDCommentLimit {
			break
		}
	}
	return comments
}

func topicPlainText(lang string, topic TopicDetailPayload) string {
	text := truncateSEOText(markdown2html.StripStickerTokens(topic.Description), 1000)
	if text != "" {
		return text
	}
	if topic.Title != "" {
		return i18n.T(lang, "meta.topicDesc", "title", topic.Title, "site", siteTitle())
	}
	return i18n.T(lang, "meta.communityDesc", "site", siteTitle())
}

func topicImageURLs(topic TopicDetailPayload, baseURL string) []string {
	if imageURL := absolutePublicURL(topic.FirstImageURL, baseURL); imageURL != "" {
		return []string{imageURL}
	}
	return nil
}

func absolutePublicURL(value string, baseURL string) string {
	if value == "" || strings.HasPrefix(value, "data:") || strings.HasPrefix(value, "blob:") {
		return ""
	}
	parsed, err := url.Parse(value)
	if err != nil {
		return ""
	}
	if parsed.IsAbs() {
		if parsed.Scheme == "http" || parsed.Scheme == "https" {
			return parsed.String()
		}
		return ""
	}
	base, err := url.Parse(strings.TrimRight(baseURL, "/") + "/")
	if err != nil {
		return ""
	}
	return base.ResolveReference(parsed).String()
}

func firstString(values []string) string {
	if len(values) == 0 {
		return ""
	}
	return values[0]
}

func truncateSEOText(value string, limit int) string {
	runes := []rune(strings.TrimSpace(value))
	if len(runes) <= limit {
		return string(runes)
	}
	return string(runes[:limit])
}

func parsePayloadTime(value string) time.Time {
	if value == "" {
		return time.Time{}
	}
	parsed, err := time.ParseInLocation(time.DateTime, value, time.Local)
	if err == nil {
		return parsed
	}
	parsed, err = time.Parse(time.RFC3339, value)
	if err == nil {
		return parsed
	}
	return time.Time{}
}

const (
	userProfileTopicPageSize     = 20
	userProfileTimelinePageSize  = 20
	userProfileConnectionLimit   = 24
	userProfileBookmarksPageSize = 20
)

func buildUserProfileProps(c *gin.Context, user users.EntityComplete, section string, activityTab string) UserProfileProps {
	currentUserID := component.LoginUserId(c)
	// 本人卡片不算「已关注」：存量自关注行（#594 carve-out）也能自愈，
	// 与 UserCard 契约「own card 恒 false」一致。
	isFollowing := currentUserID > 0 && currentUserID != user.Id && userFollow.IsFollowing(currentUserID, user.Id)
	userCard, ok := userservice.GetUserCard(user.Id)
	if !ok {
		userCard = &vo.UserCard{}
	}
	userBadges := userCard.Badges
	if userBadges == nil {
		// 空切片而非 nil：契约（payload.ts）声明非空数组，nil 会序列化为 JSON null。
		userBadges = []badgeservice.UserBadge{}
	}
	card := *userCard
	userCard = &card
	// 空切片而非 nil：契约（payload.ts UserCardPayload.badges）声明非空数组，
	// Go nil 切片会序列化为 JSON null，移动端非空镜像解析失败（2026-09-06 生产回归）。
	userCard.Badges = []badgeservice.UserBadge{}
	userCard.IsFollowing = isFollowing
	// 互关以「已关注」为前提，直接短路，不依赖 MutualFollowingMap 的过滤。
	userCard.IsMutualFollowing = isFollowing && userFollow.MutualFollowingMap(currentUserID, []uint64{user.Id})[user.Id]
	userCard.IsSelf = currentUserID == user.Id
	// Resolve visibility before any section query so hidden sections never
	// load rows, counts or cursors (issue #1124).
	privacy := profileprivacyservice.Evaluate(user.Id, currentUserID)

	badges := []badgeservice.UserBadge{}
	topicPayloads := []TopicPayload{}
	reposts := []UserRepostPayload{}
	activities := []UserActivityPayload{}
	replies := []UserReplyPayload{}
	likes := []UserLikePayload{}
	bookmarks := []UserBookmarkPayload{}
	following := []UserConnectionPayload{}
	followers := []UserConnectionPayload{}
	pagination := PaginationPayload{Page: 1}

	switch section {
	case userProfileSectionBookmarks:
		// 收藏列表仅对本人可见：他人访问时返回空数据（前端也不展示该 Tab）
		if currentUserID == user.Id {
			var nextCursor string
			bookmarks, nextCursor = buildUserBookmarksMerged(user.Id, c.Query("cursor"))
			pagination = buildUserBookmarkPagination(user.Id, nextCursor)
		}
	case userProfileSectionActivity:
		switch activityTab {
		case userProfileActivityTopics:
			if !privacy.Visible(profileprivacyservice.SectionTopics) {
				break
			}
			cursor := positiveUint(c.Query("cursor"))
			topicPage, _ := topics.GetProfileTopicsBeforeID(user.Id, cursor, userProfileTopicPageSize+1, currentUserID == user.Id)
			hasNext := len(topicPage) > userProfileTopicPageSize
			if hasNext {
				topicPage = topicPage[:userProfileTopicPageSize]
			}
			topicViews := transform.Topics2Vo(topicPage, hotdataserve.CategoryMap())
			if currentUserID == user.Id {
				topicViews = ownerTopicViews(topicPage, currentUserID)
			}
			topicPayloads = buildTrackedTopicPayloads(currentUserID, topicViews)
			pagination = buildUserActivityTopicPagination(user.Id, topicPage, hasNext)
		case userProfileActivityReposts:
			if !privacy.Visible(profileprivacyservice.SectionTopics) {
				break
			}
			ctx := context.Background()
			if c != nil && c.Request != nil {
				ctx = c.Request.Context()
			}
			refs, nextCursor := topicUserAction.ListRepostedTopicRefsBefore(user.Id, c.Query("cursor"), userProfileTimelinePageSize)
			reposts = buildUserReposts(ctx, refs, currentUserID)
			pagination = buildUserActivityRepostPagination(user.Id, nextCursor)
		case userProfileActivityReplies:
			if !privacy.Visible(profileprivacyservice.SectionActivity) {
				break
			}
			cursor := positiveUint(c.Query("cursor"))
			replyPage, _ := posts.GetPublicRepliesByUserBeforeID(user.Id, cursor, userProfileTimelinePageSize+1)
			hasNext := len(replyPage) > userProfileTimelinePageSize
			if hasNext {
				replyPage = replyPage[:userProfileTimelinePageSize]
			}
			replies = buildUserReplies(replyPage, currentUserID)
			pagination = buildUserActivityReplyPagination(user.Id, replyPage, hasNext)
		case userProfileActivityLikes:
			if !privacy.Visible(profileprivacyservice.SectionLikes) {
				break
			}
			refs, nextCursor := topicUserAction.ListLikedTopicRefsBefore(user.Id, c.Query("cursor"), userProfileTimelinePageSize)
			likes = buildUserLikes(refs)
			pagination = buildUserActivityLikePagination(user.Id, nextCursor)
		case userProfileActivityFollowing:
			if !privacy.Visible(profileprivacyservice.SectionFollowing) {
				break
			}
			following = buildUserConnectionsForViewer(userFollow.GetFollowingList(user.Id, 1, userProfileConnectionLimit), currentUserID)
		case userProfileActivityFollowers:
			if !privacy.Visible(profileprivacyservice.SectionFollowers) {
				break
			}
			followers = buildUserConnectionsForViewer(userFollow.GetFollowerList(user.Id, 1, userProfileConnectionLimit), currentUserID)
		default:
			cursor := positiveUint(c.Query("cursor"))
			timeline, _ := userActivities.GetUserTimelineActions(user.Id, cursor, userProfileTimelinePageSize+1, privacy.TimelineActions())
			hasNext := len(timeline) > userProfileTimelinePageSize
			if hasNext {
				timeline = timeline[:userProfileTimelinePageSize]
			}
			activities = buildUserActivities(timeline, currentUserID)
			pagination = buildUserActivityTimelinePagination(user.Id, timeline, hasNext)
		}
	case userProfileSectionFollowing, userProfileSectionFollowers:
		listSection := profileprivacyservice.SectionFollowing
		if section == userProfileSectionFollowers {
			listSection = profileprivacyservice.SectionFollowers
		}
		if !privacy.Visible(listSection) {
			break
		}
		page := positivePage(c.Query("page"))
		pageSize := userProfileConnectionLimit
		var connections []*users.EntityComplete
		if section == userProfileSectionFollowing {
			connections = userFollow.GetFollowingList(user.Id, page, pageSize+1)
		} else {
			connections = userFollow.GetFollowerList(user.Id, page, pageSize+1)
		}
		hasNext := len(connections) > pageSize
		if hasNext {
			connections = connections[:pageSize]
		}
		connectionPayloads := buildUserConnectionsForViewer(connections, currentUserID)
		if section == userProfileSectionFollowing {
			following = connectionPayloads
		} else {
			followers = connectionPayloads
		}
		pagination = buildUserConnectionPagination(user.Id, section, page, hasNext)
	case userProfileSectionBadges:
		badges = userBadges
	default:
		badges = userBadges
		if privacy.Visible(profileprivacyservice.SectionTopics) {
			latestTopics, _ := topics.GetLatestPublishedByUserId(user.Id, 8)
			topicPayloads = buildTrackedTopicPayloads(currentUserID, transform.Topics2Vo(latestTopics, hotdataserve.CategoryMap()))
		}
		timeline, _ := userActivities.GetUserTimelineActions(user.Id, 0, 5, privacy.TimelineActions())
		activities = buildUserActivities(timeline, currentUserID)
	}

	return UserProfileProps{
		User:           userCard,
		Section:        section,
		ActivityTab:    activityTab,
		Tabs:           buildUserProfileTabs(user.Id, section, currentUserID == user.Id),
		ActivityTabs:   buildUserProfileActivityTabs(user.Id, section, activityTab),
		Pagination:     pagination,
		Badges:         badges,
		Topics:         topicPayloads,
		Reposts:        reposts,
		Activities:     activities,
		Replies:        replies,
		Likes:          likes,
		Bookmarks:      bookmarks,
		Following:      following,
		Followers:      followers,
		IsOwnProfile:   currentUserID == user.Id,
		CanManageAgent: user.IsBot() && agentservice.CanManage(currentUserID, user.Id),
		CanMessage:     currentUserID > 0 && currentUserID != user.Id,
		CanFollow:      currentUserID > 0 && currentUserID != user.Id,
		MessageURL:     "/messages?userId=" + strconv.FormatUint(user.Id, 10) + "&username=" + url.QueryEscape(userCard.Nickname) + "&avatar=" + url.QueryEscape(userCard.AvatarUrl),
		SettingsURL:    "/settings",
		Visibility:     buildUserProfileVisibility(privacy),
	}
}

func buildUserProfileVisibility(view profileprivacyservice.View) UserProfileVisibilityPayload {
	section := func(key string) ProfileSectionVisibilityPayload {
		decision := view.Section(key)
		return ProfileSectionVisibilityPayload{Visible: decision.Visible, Reason: decision.Reason, Audience: decision.Audience}
	}
	return UserProfileVisibilityPayload{
		ProfileTopics:   section(profileprivacyservice.SectionTopics),
		ProfileActivity: section(profileprivacyservice.SectionActivity),
		ProfileLikes:    section(profileprivacyservice.SectionLikes),
		FollowingList:   section(profileprivacyservice.SectionFollowing),
		FollowersList:   section(profileprivacyservice.SectionFollowers),
	}
}

func positiveUint(raw string) uint64 {
	value, err := strconv.ParseUint(raw, 10, 64)
	if err != nil {
		return 0
	}
	return value
}

func positivePage(raw string) int {
	page, err := strconv.Atoi(raw)
	if err != nil || page < 1 {
		return 1
	}
	return page
}

func buildUserActivityTopicPagination(userID uint64, topics []*topics.Entity, hasNext bool) PaginationPayload {
	nextCursor := uint64(0)
	if hasNext && len(topics) > 0 {
		nextCursor = topics[len(topics)-1].Id
	}
	return PaginationPayload{
		Page:     1,
		NextPage: 0,
		HasNext:  nextCursor > 0,
		NextURL:  buildUserActivityTopicCursorURL(userID, nextCursor),
	}
}

func buildUserActivityReplyPagination(userID uint64, replies []*posts.Entity, hasNext bool) PaginationPayload {
	nextCursor := uint64(0)
	if hasNext && len(replies) > 0 {
		nextCursor = replies[len(replies)-1].Id
	}
	return PaginationPayload{
		Page:     1,
		NextPage: 0,
		HasNext:  nextCursor > 0,
		NextURL:  buildUserActivityReplyCursorURL(userID, nextCursor),
	}
}

func buildUserActivityLikePagination(userID uint64, nextCursor string) PaginationPayload {
	return PaginationPayload{
		Page:     1,
		NextPage: 0,
		HasNext:  nextCursor != "",
		NextURL:  buildUserActivityLikeCursorURL(userID, nextCursor),
	}
}

func buildUserActivityRepostPagination(userID uint64, nextCursor string) PaginationPayload {
	return PaginationPayload{
		Page:     1,
		NextPage: 0,
		HasNext:  nextCursor != "",
		NextURL:  buildUserActivityRepostCursorURL(userID, nextCursor),
	}
}

func buildUserActivityTimelinePagination(userID uint64, activities []*userActivities.Entity, hasNext bool) PaginationPayload {
	nextCursor := uint64(0)
	if hasNext && len(activities) > 0 {
		nextCursor = activities[len(activities)-1].Id
	}
	return PaginationPayload{
		Page:     1,
		NextPage: 0,
		HasNext:  nextCursor > 0,
		NextURL:  buildUserActivityTimelineCursorURL(userID, nextCursor),
	}
}

func buildUserConnectionPagination(userID uint64, section string, page int, hasNext bool) PaginationPayload {
	nextPage := 0
	if hasNext {
		nextPage = page + 1
	}
	nextURL := ""
	if nextPage > 0 {
		nextURL = fmt.Sprintf("/u/%d/%s?page=%d", userID, section, nextPage)
	}
	return PaginationPayload{
		Page:     page,
		NextPage: nextPage,
		HasNext:  nextPage > 0,
		NextURL:  nextURL,
	}
}

func buildUserActivityTopicCursorURL(userID uint64, cursor uint64) string {
	if cursor == 0 {
		return ""
	}
	return fmt.Sprintf("/u/%d/%s/%s?cursor=%d", userID, userProfileSectionActivity, userProfileActivityTopics, cursor)
}

func buildUserActivityReplyCursorURL(userID uint64, cursor uint64) string {
	if cursor == 0 {
		return ""
	}
	return fmt.Sprintf("/u/%d/%s/%s?cursor=%d", userID, userProfileSectionActivity, userProfileActivityReplies, cursor)
}

func buildUserActivityLikeCursorURL(userID uint64, cursor string) string {
	if cursor == "" {
		return ""
	}
	return fmt.Sprintf("/u/%d/%s/%s?cursor=%s", userID, userProfileSectionActivity, userProfileActivityLikes, url.QueryEscape(cursor))
}

func buildUserActivityRepostCursorURL(userID uint64, cursor string) string {
	if cursor == "" {
		return ""
	}
	return fmt.Sprintf("/u/%d/%s/%s?cursor=%s", userID, userProfileSectionActivity, userProfileActivityReposts, url.QueryEscape(cursor))
}

// buildUserBookmarkCursorURL 一级收藏页的下一页链接
func buildUserBookmarkCursorURL(userID uint64, cursor string) string {
	if cursor == "" {
		return ""
	}
	return fmt.Sprintf("/u/%d/%s?cursor=%s", userID, userProfileSectionBookmarks, url.QueryEscape(cursor))
}

// buildUserBookmarkPagination 一级收藏页分页（时间游标）
func buildUserBookmarkPagination(userID uint64, nextCursor string) PaginationPayload {
	nextURL := buildUserBookmarkCursorURL(userID, nextCursor)
	return PaginationPayload{
		Page:     1,
		NextPage: 0,
		HasNext:  nextURL != "",
		NextURL:  nextURL,
	}
}

func buildUserActivityTimelineCursorURL(userID uint64, cursor uint64) string {
	if cursor == 0 {
		return ""
	}
	return fmt.Sprintf("/u/%d/%s?cursor=%d", userID, userProfileSectionActivity, cursor)
}

func buildUserProfileTabs(userID uint64, active string, isOwnProfile bool) []TabPayload {
	baseURL := "/u/" + strconv.FormatUint(userID, 10)
	tabs := []TabPayload{
		{Key: userProfileSectionSummary, URL: baseURL, Active: active == userProfileSectionSummary},
		{Key: userProfileSectionActivity, URL: baseURL + "/" + userProfileSectionActivity, Active: active == userProfileSectionActivity},
		{Key: userProfileSectionBadges, URL: baseURL + "/" + userProfileSectionBadges, Active: active == userProfileSectionBadges},
	}
	if isOwnProfile {
		// 收藏列表仅对本人可见，他人主页不展示该 Tab
		tabs = append(tabs, TabPayload{Key: userProfileSectionBookmarks, URL: baseURL + "/" + userProfileSectionBookmarks, Active: active == userProfileSectionBookmarks})
	}
	return tabs
}

func buildUserProfileActivityTabs(userID uint64, section string, active string) []TabPayload {
	if section != userProfileSectionActivity {
		// 空切片而非 nil：契约（payload.ts UserProfileProps.activityTabs）声明
		// 非空数组，nil 会序列化为 JSON null，移动端非空镜像解析失败
		// （2026-09-06 生产回归：Profile 页「Failed to parse page data」）。
		return []TabPayload{}
	}
	baseURL := "/u/" + strconv.FormatUint(userID, 10) + "/" + userProfileSectionActivity
	return []TabPayload{
		{Key: userProfileActivityTimeline, URL: baseURL, Active: active == userProfileActivityTimeline},
		{Key: userProfileActivityTopics, URL: baseURL + "/" + userProfileActivityTopics, Active: active == userProfileActivityTopics},
		{Key: userProfileActivityReposts, URL: baseURL + "/" + userProfileActivityReposts, Active: active == userProfileActivityReposts},
		{Key: userProfileActivityLikes, URL: baseURL + "/" + userProfileActivityLikes, Active: active == userProfileActivityLikes},
	}
}

// publicPreviewTopics applies public-topic visibility before exposing cached
// summaries or author information. First posts are resolved in one batch so the
// same rule also protects notification and reply-bookmark parent topics.
func publicPreviewTopics(ids []uint64) map[uint64]*topics.Entity {
	return filterPublicPreviewTopics(topics.GetPointerMapByIds(ids), nil)
}

// When supplied, visit receives only verified public first posts, once per topic.
func filterPublicPreviewTopics(topicMap map[uint64]*topics.Entity, visit func(*topics.Entity, *posts.Entity)) map[uint64]*topics.Entity {
	firstIDs := make([]uint64, 0, len(topicMap))
	for id, topic := range topicMap {
		if topic.Status != 1 || topic.ProcessStatus != topics.ProcessStatusNormal || topic.VisibilityStatus != topics.VisibilityActive || topic.DeletedAt.Valid {
			delete(topicMap, id)
			continue
		}
		firstIDs = append(firstIDs, topic.FirstPostId)
	}
	firstPosts := posts.GetMapByIds(firstIDs)
	for id, topic := range topicMap {
		first := firstPosts[topic.FirstPostId]
		if !publicPreviewPost(first) || first.TopicId != topic.Id {
			delete(topicMap, id)
			continue
		}
		if visit != nil {
			visit(topic, first)
		}
	}
	return topicMap
}

func publicPreviewPost(post *posts.Entity) bool {
	// User-deleted replies with children remain as unscoped tombstones, including
	// their original body; process_status alone does not make that body public.
	return post != nil && post.ProcessStatus == posts.ProcessStatusNormal && post.VisibilityStatus == posts.VisibilityActive && !post.DeletedAt.Valid
}

// buildQuotedTopicPayloadsContext batch-hydrates embedded quoted topic cards at
// depth=1. Anonymous authors are projected via personaAuthorPayload (never
// leaking real user IDs); missing/hidden/deleted/non-forum targets degrade to a
// safe unavailable tombstone with zero content fields.
func buildQuotedTopicPayloadsContext(ctx context.Context, quoteIDs []uint64) map[uint64]*QuotedTopicPayload {
	uniqueIDs := make([]uint64, 0, len(quoteIDs))
	seen := make(map[uint64]struct{}, len(quoteIDs))
	for _, id := range quoteIDs {
		if id == 0 {
			continue
		}
		if _, ok := seen[id]; ok {
			continue
		}
		seen[id] = struct{}{}
		uniqueIDs = append(uniqueIDs, id)
	}
	if len(uniqueIDs) == 0 {
		return nil
	}

	visibleTopics := publicPreviewTopics(uniqueIDs)
	firstPostIDs := make([]uint64, 0, len(visibleTopics))
	userIDs := make([]uint64, 0, len(visibleTopics))
	personaUIDs := make([]string, 0)
	for _, quoted := range visibleTopics {
		if quoted == nil || quoted.TopicType != topics.TopicTypeForum {
			continue
		}
		if quoted.FirstPostId > 0 {
			firstPostIDs = append(firstPostIDs, quoted.FirstPostId)
		}
		if quoted.PersonaUID != "" {
			personaUIDs = append(personaUIDs, quoted.PersonaUID)
		} else if quoted.UserId > 0 {
			userIDs = append(userIDs, quoted.UserId)
		}
	}

	firstPostMap := posts.GetMapByIdsContext(ctx, firstPostIDs)
	userMap := users.GetMapByIdsContext(ctx, userIDs)
	personaMap := anonymousidentityservice.LookupContext(ctx, personaUIDs)
	wornBadges := badgeservice.GetWornBadges(selectedWornBadges(userMap))
	decorations := decorationservice.EffectiveBatch(ctx, userIDs)

	out := make(map[uint64]*QuotedTopicPayload, len(uniqueIDs))
	for _, qid := range uniqueIDs {
		quoted, ok := visibleTopics[qid]
		if !ok || quoted == nil || quoted.TopicType != topics.TopicTypeForum {
			out[qid] = &QuotedTopicPayload{
				ID:          qid,
				Unavailable: true,
			}
			continue
		}
		var author TopicAuthorPayload
		if quoted.PersonaUID != "" {
			author = personaAuthorPayload(quoted.PersonaUID, personaMap[quoted.PersonaUID])
		} else {
			author = userPayloadWithWornBadge(quoted.UserId, userMap, wornBadges[quoted.UserId])
			applyAuthorDecoration(&author, decorations[quoted.UserId])
		}
		contentType := posts.ContentTypeArticle
		if fp := firstPostMap[quoted.FirstPostId]; fp != nil && fp.ContentType != posts.ContentTypeRegular {
			contentType = fp.ContentType
		}
		gallery := quoted.PublicGallery()
		if len(gallery) > 3 {
			gallery = gallery[:3]
		}
		out[qid] = &QuotedTopicPayload{
			ID:          quoted.Id,
			Title:       quoted.Title,
			Description: quoted.Excerpt,
			URL:         urlconfig.PostDetail(quoted.Id),
			Author:      &author,
			Images:      gallery,
			CreatedAt:   quoted.CreatedAt.Format(time.RFC3339),
			ContentType: contentType,
			Solved:      quoted.Solved && contentType == posts.ContentTypeQuestion,
		}
	}
	return out
}

func buildUserReposts(ctx context.Context, refs []topicUserAction.RepostedTopicRef, viewerID uint64) []UserRepostPayload {
	res := make([]UserRepostPayload, 0, len(refs))
	if len(refs) == 0 {
		return res
	}
	ids := make([]uint64, 0, len(refs))
	for _, ref := range refs {
		if ref.TopicID > 0 {
			ids = append(ids, ref.TopicID)
		}
	}
	topicMap := publicPreviewTopics(ids)
	orderedTopics := make([]*topics.Entity, 0, len(refs))
	seenTopic := make(map[uint64]struct{}, len(refs))
	for _, ref := range refs {
		topic := topicMap[ref.TopicID]
		if topic == nil || topic.TopicType != topics.TopicTypeForum {
			continue
		}
		if _, ok := seenTopic[topic.Id]; ok {
			continue
		}
		seenTopic[topic.Id] = struct{}{}
		orderedTopics = append(orderedTopics, topic)
	}
	if len(orderedTopics) == 0 {
		return res
	}
	topicViews := transform.Topics2VoContext(ctx, orderedTopics, hotdataserve.CategoryMap())
	payloads := buildTrackedTopicPayloadsContext(ctx, viewerID, topicViews)
	byTopicID := make(map[uint64]TopicPayload, len(payloads))
	for _, p := range payloads {
		byTopicID[p.ID] = p
	}
	for _, ref := range refs {
		tp, ok := byTopicID[ref.TopicID]
		if !ok {
			continue
		}
		res = append(res, UserRepostPayload{
			ID:         ref.ID,
			Topic:      tp,
			RepostedAt: ref.RepostedAt.Format(time.RFC3339),
		})
	}
	return res
}

func buildUserLikes(refs []topicUserAction.LikedTopicRef) []UserLikePayload {
	ids := make([]uint64, 0, len(refs))
	for _, ref := range refs {
		if ref.TopicID > 0 {
			ids = append(ids, ref.TopicID)
		}
	}
	topicMap := publicPreviewTopics(ids)
	authors := profilePreviewAuthors(topicMap, nil)
	res := make([]UserLikePayload, 0, len(refs))
	for _, ref := range refs {
		topic := topicMap[ref.TopicID]
		if topic == nil || topic.PersonaUID != "" {
			continue
		}
		res = append(res, UserLikePayload{
			ID:           ref.ID,
			TopicID:      ref.TopicID,
			Title:        topic.Title,
			Author:       previewTopicAuthor(topic, authors),
			Excerpt:      markdown2html.StripStickerTokens(topic.Excerpt),
			ThumbnailURL: urlutil.Clean(urlutil.Image, topic.FirstImageURL),
			URL:          urlconfig.PostDetail(ref.TopicID),
			LikedAt:      ref.LikedAt.Format(time.RFC3339),
		})
	}
	return res
}

func buildUserBookmarks(refs []topicUserAction.BookmarkedTopicRef) []UserBookmarkPayload {
	ids := make([]uint64, 0, len(refs))
	for _, ref := range refs {
		if ref.TopicID > 0 {
			ids = append(ids, ref.TopicID)
		}
	}
	topicMap := publicPreviewTopics(ids)
	authors := profilePreviewAuthors(topicMap, nil)
	res := make([]UserBookmarkPayload, 0, len(refs))
	for _, ref := range refs {
		topic := topicMap[ref.TopicID]
		if topic == nil {
			continue
		}
		res = append(res, UserBookmarkPayload{
			ID:           ref.ID,
			Type:         "topic",
			TopicID:      ref.TopicID,
			Title:        topic.Title,
			Author:       previewTopicAuthor(topic, authors),
			Excerpt:      markdown2html.StripStickerTokens(topic.Excerpt),
			ThumbnailURL: urlutil.Clean(urlutil.Image, topic.FirstImageURL),
			URL:          urlconfig.PostDetail(ref.TopicID),
			BookmarkedAt: ref.BookmarkedAt.Format(time.RFC3339),
		})
	}
	return res
}

// bookmarkKindRank 跨表合并的全局排序键：bookmarked_at desc → kindRank asc → refID desc
const (
	bookmarkKindRankTopic = 1
	bookmarkKindRankPost  = 2
)

// mergedBookmarkRef 主题/楼层收藏的统一引用，用于跨表按收藏时间合并排序
type mergedBookmarkRef struct {
	kind         string
	kindRank     int
	refID        uint64
	topicID      uint64
	postID       uint64
	bookmarkedAt time.Time
}

// bookmarkCursor 跨表收藏分页游标：无损时间（unix 纳秒）+ 最后一条的 kindRank 与主键。
// 排序键 (bookmarked_at desc, kindRank asc, id desc) 全局一致，两表续页谓词相同，
// 子秒精度不丢边界记录，跨表同刻记录不重不漏。
type bookmarkCursor struct {
	before   time.Time
	kindRank int
	beforeID uint64
}

// buildUserBookmarksMerged 合并用户收藏的主题与楼层（按收藏时间倒序分页）。
func buildUserBookmarksMerged(userID uint64, cursor string) ([]UserBookmarkPayload, string) {
	limit := userProfileBookmarksPageSize
	cur := parseBookmarkCursor(cursor)

	topicRefs := topicUserAction.ListBookmarkedTopicRefsBeforeTime(userID, cur.before, cur.kindRank, cur.beforeID, limit+1)
	postRefs := postUserAction.ListBookmarkedPostRefsBeforeTime(userID, cur.before, cur.kindRank, cur.beforeID, limit+1)

	merged := make([]mergedBookmarkRef, 0, len(topicRefs)+len(postRefs))
	for _, ref := range topicRefs {
		merged = append(merged, mergedBookmarkRef{kind: "topic", kindRank: bookmarkKindRankTopic, refID: ref.ID, topicID: ref.TopicID, bookmarkedAt: ref.BookmarkedAt})
	}
	for _, ref := range postRefs {
		merged = append(merged, mergedBookmarkRef{kind: "post", kindRank: bookmarkKindRankPost, refID: ref.ID, postID: ref.PostID, bookmarkedAt: ref.BookmarkedAt})
	}
	// 全局排序键：bookmarked_at desc → kindRank asc → refID desc（与两表续页谓词一致）
	slices.SortFunc(merged, func(a, b mergedBookmarkRef) int {
		if !a.bookmarkedAt.Equal(b.bookmarkedAt) {
			if a.bookmarkedAt.After(b.bookmarkedAt) {
				return -1
			}
			return 1
		}
		if a.kindRank != b.kindRank {
			return cmp.Compare(a.kindRank, b.kindRank)
		}
		return cmp.Compare(b.refID, a.refID)
	})

	hasNext := len(merged) > limit
	if hasNext {
		merged = merged[:limit]
	}
	payloads := buildBookmarkPayloads(merged)
	nextCursor := ""
	if hasNext && len(merged) > 0 {
		last := merged[len(merged)-1]
		nextCursor = formatBookmarkCursor(last.bookmarkedAt, last.kindRank, last.refID)
	}
	return payloads, nextCursor
}

func parseBookmarkCursor(raw string) bookmarkCursor {
	if raw == "" {
		return bookmarkCursor{}
	}
	parts := strings.Split(raw, "|")
	if len(parts) != 3 {
		return bookmarkCursor{}
	}
	nanos, err := strconv.ParseInt(parts[0], 10, 64)
	kindRank, rankErr := strconv.Atoi(parts[1])
	refID, idErr := strconv.ParseUint(parts[2], 10, 64)
	if err != nil || rankErr != nil || idErr != nil || nanos <= 0 || refID <= 0 ||
		(kindRank != bookmarkKindRankTopic && kindRank != bookmarkKindRankPost) {
		return bookmarkCursor{}
	}
	return bookmarkCursor{before: time.Unix(0, nanos), kindRank: kindRank, beforeID: refID}
}

func formatBookmarkCursor(t time.Time, kindRank int, refID uint64) string {
	return fmt.Sprintf("%d|%d|%d", t.UnixNano(), kindRank, refID)
}

func buildBookmarkPayloads(refs []mergedBookmarkRef) []UserBookmarkPayload {
	payloads := make([]UserBookmarkPayload, 0, len(refs))
	if len(refs) == 0 {
		return payloads
	}

	topicIDs := make([]uint64, 0, len(refs))
	postIDs := make([]uint64, 0, len(refs))
	for _, ref := range refs {
		if ref.kind == "topic" {
			topicIDs = append(topicIDs, ref.topicID)
		} else {
			postIDs = append(postIDs, ref.postID)
		}
	}
	topicMap := publicPreviewTopics(topicIDs)
	postEntities := posts.GetByIds(postIDs)

	postMap := make(map[uint64]*posts.Entity, len(postEntities))
	postTopicIDs := make([]uint64, 0, len(postEntities))
	for _, post := range postEntities {
		if post == nil || post.Id == 0 {
			continue
		}
		postMap[post.Id] = post
		postTopicIDs = append(postTopicIDs, post.TopicId)
	}
	postTopicMap := publicPreviewTopics(postTopicIDs)
	authors := profilePreviewAuthors(topicMap, postEntities)

	for _, ref := range refs {
		switch ref.kind {
		case "topic":
			topic := topicMap[ref.topicID]
			if topic == nil {
				continue
			}
			payloads = append(payloads, UserBookmarkPayload{
				ID:           ref.refID,
				Type:         "topic",
				TopicID:      ref.topicID,
				Title:        topic.Title,
				Author:       previewTopicAuthor(topic, authors),
				Excerpt:      markdown2html.StripStickerTokens(topic.Excerpt),
				ThumbnailURL: urlutil.Clean(urlutil.Image, topic.FirstImageURL),
				URL:          urlconfig.PostDetail(ref.topicID),
				BookmarkedAt: ref.bookmarkedAt.Format(time.RFC3339),
			})
		case "post":
			post := postMap[ref.postID]
			if !publicPreviewPost(post) {
				continue
			}
			topic := postTopicMap[post.TopicId]
			if topic == nil {
				continue
			}
			author := authors[post.UserId]
			if post.IsAnonymous {
				author = nil
				if post.PersonaUID != "" {
					p := personaAuthor(post.PersonaUID)
					author = &p
				}
			}
			payloads = append(payloads, UserBookmarkPayload{
				Author:       author,
				ThumbnailURL: markdown2html.ExtractFirstImageURL(post.Content),
				ID:           ref.refID,
				Type:         "post",
				TopicID:      post.TopicId,
				PostID:       post.Id,
				PostNo:       post.PostNo,
				Title:        topic.Title,
				Excerpt:      bookmarkExcerpt(post.Content),
				URL:          buildPostAnchorURL(post.TopicId, post.PostNo, post.Id),
				BookmarkedAt: ref.bookmarkedAt.Format(time.RFC3339),
			})
		}
	}
	return payloads
}

// profilePreviewAuthors batches public author presentation; callers must mask anonymous posts.
func profilePreviewAuthors(topicMap map[uint64]*topics.Entity, replies []*posts.Entity) map[uint64]*TopicAuthorPayload {
	ids := make([]uint64, 0, len(topicMap)+len(replies))
	for _, topic := range topicMap {
		if topic != nil && topic.PersonaUID == "" {
			ids = append(ids, topic.UserId)
		}
	}
	for _, post := range replies {
		if post != nil && !post.IsAnonymous && post.PersonaUID == "" {
			ids = append(ids, post.UserId)
		}
	}
	result := make(map[uint64]*TopicAuthorPayload)
	decorations := decorationservice.EffectiveBatch(context.Background(), ids)
	for id, user := range users.GetMapByIds(ids) {
		if user != nil {
			result[id] = &TopicAuthorPayload{Decoration: decorations[id], ID: id, Username: user.Username, Nickname: user.Nickname, AvatarURL: user.GetWebAvatarUrl()}
		}
	}
	return result
}

// bookmarkExcerpt renders Markdown as readable text before truncation.
func bookmarkExcerpt(content string) string { return markdown2html.ExtractPreview(content, 160) }

// buildPostAnchorURL 楼层锚点链接：/p/post/{topicId}/{postNo}#post-{postId}
func buildPostAnchorURL(topicID, postNo, postID uint64) string {
	return fmt.Sprintf("/p/post/%d/%d#post-%d", topicID, postNo, postID)
}

func buildUserReplies(list []*posts.Entity, viewerID uint64) []UserReplyPayload {
	if len(list) == 0 {
		return []UserReplyPayload{}
	}
	topicIDs := make([]uint64, 0, len(list))
	parentIDs := make([]uint64, 0, len(list))
	seenTopics := make(map[uint64]struct{}, len(list))
	seenParents := make(map[uint64]struct{}, len(list))
	for _, post := range list {
		if post == nil || !publicPreviewPost(post) || post.IsAnonymous || post.PersonaUID != "" {
			continue
		}
		if post.TopicId > 0 {
			if _, ok := seenTopics[post.TopicId]; !ok {
				seenTopics[post.TopicId] = struct{}{}
				topicIDs = append(topicIDs, post.TopicId)
			}
		}
		if post.ReplyToPostId > 0 {
			if _, ok := seenParents[post.ReplyToPostId]; !ok {
				seenParents[post.ReplyToPostId] = struct{}{}
				parentIDs = append(parentIDs, post.ReplyToPostId)
			}
		}
	}
	topicMap := publicPreviewTopics(topicIDs)
	parentPostMap := posts.GetMapByIds(parentIDs)

	validParents := make([]*posts.Entity, 0, len(parentPostMap))
	visiblePostIDs := make([]uint64, 0, len(list))
	for _, post := range list {
		if post == nil || !publicPreviewPost(post) || post.IsAnonymous || post.PersonaUID != "" {
			continue
		}
		if topicMap[post.TopicId] == nil {
			continue
		}
		visiblePostIDs = append(visiblePostIDs, post.Id)
		if post.ReplyToPostId > 0 {
			if parent := parentPostMap[post.ReplyToPostId]; publicPreviewPost(parent) && parent.TopicId == post.TopicId {
				validParents = append(validParents, parent)
			}
		}
	}

	authors := profilePreviewAuthors(topicMap, validParents)
	likeCounts := postUserAction.CountLikesByPostIds(visiblePostIDs)
	var postStates map[uint64]postUserAction.Entity
	if viewerID > 0 {
		postStates = postUserAction.GetStateMapByUserAndPostIds(viewerID, visiblePostIDs)
	}

	res := make([]UserReplyPayload, 0, len(visiblePostIDs))
	for _, post := range list {
		if post == nil || !publicPreviewPost(post) || post.IsAnonymous || post.PersonaUID != "" {
			continue
		}
		topic := topicMap[post.TopicId]
		if topic == nil {
			continue
		}

		var parentAuthor *TopicAuthorPayload
		var parentExcerpt string
		var parentCreatedAt string
		var parentPostNo uint64

		parent := parentPostMap[post.ReplyToPostId]
		if post.ReplyToPostId > 0 && publicPreviewPost(parent) && parent.TopicId == post.TopicId {
			if parent.PersonaUID != "" {
				p := personaAuthor(parent.PersonaUID)
				parentAuthor = &p
			} else if !parent.IsAnonymous {
				parentAuthor = authors[parent.UserId]
			}
			parentExcerpt = bookmarkExcerpt(parent.Content)
			parentCreatedAt = parent.CreatedAt.Format(time.RFC3339)
			parentPostNo = parent.PostNo
		} else {
			parentAuthor = previewTopicAuthor(topic, authors)
			parentExcerpt = markdown2html.StripStickerTokens(topic.Excerpt)
			parentCreatedAt = topic.CreatedAt.Format(time.RFC3339)
			parentPostNo = 1
		}

		likeCount := int64(likeCounts[post.Id])
		item := UserReplyPayload{
			ID:              post.Id,
			TopicID:         post.TopicId,
			PostNo:          post.PostNo,
			URL:             buildPostAnchorURL(post.TopicId, post.PostNo, post.Id),
			Excerpt:         bookmarkExcerpt(post.Content),
			CreatedAt:       post.CreatedAt.Format(time.RFC3339),
			LikeCount:       &likeCount,
			TopicTitle:      topic.Title,
			ParentAuthor:    parentAuthor,
			ParentExcerpt:   parentExcerpt,
			ParentCreatedAt: parentCreatedAt,
			ParentPostNo:    parentPostNo,
			TopicReplyCount: topic.ReplyCount,
			TopicViewCount:  topic.ViewCount,
		}
		if viewerID > 0 {
			state := postStates[post.Id]
			liked := state.LikedAt != nil
			bookmarked := state.BookmarkedAt != nil
			item.Liked = &liked
			item.Bookmarked = &bookmarked
		}
		res = append(res, item)
	}
	return res
}

func buildUserActivities(activities []*userActivities.Entity, viewerID uint64) []UserActivityPayload {
	res := make([]UserActivityPayload, 0, len(activities))
	replyByID := userActivityReplyMap(activities)
	followNames := activityFollowNames(activities)
	for _, activity := range activities {
		if activity == nil {
			continue
		}
		contentPreview := activity.ContentPreview
		switch userActivities.ActionType(activity.Action) {
		case userActivities.ActionSignUp:
			contentPreview = ""
		case userActivities.ActionFollow:
			// 预览取被关注者展示名，不信任写入时的占位文本（issue #1292）。
			contentPreview = followNames[activity.SubjectId]
		}
		res = append(res, UserActivityPayload{
			ID:             activity.Id,
			Action:         activity.Action,
			SubjectType:    activity.SubjectType,
			SubjectID:      activity.SubjectId,
			ContentPreview: contentPreview,
			URL:            userActivityURL(activity, replyByID),
			Label:          userActivityLabel(activity.Action),
			CreatedAt:      activity.CreatedAt.Format(time.RFC3339),
		})
	}
	fillActivityInteractions(res, replyByID, viewerID)
	return res
}

// Activity actions describe history; interaction state always belongs to the
// current viewer and to the actual topic/reply, never to the profile owner.
func fillActivityInteractions(rows []UserActivityPayload, replies map[uint64]*posts.Entity, viewerID uint64) {
	if viewerID == 0 {
		return
	}
	topicIDs, postIDs := []uint64{}, []uint64{}
	for _, row := range rows {
		if row.Action == int(userActivities.ActionComment) && row.SubjectType == userActivities.SubjectPost {
			if post := replies[row.SubjectID]; publicPreviewPost(post) {
				postIDs = append(postIDs, post.Id)
				topicIDs = append(topicIDs, post.TopicId)
			}
		} else if (row.Action == int(userActivities.ActionPost) || row.Action == int(userActivities.ActionLike)) && (row.SubjectType == userActivities.SubjectTopic || row.SubjectType == userActivities.SubjectPost) {
			topicIDs = append(topicIDs, row.SubjectID)
		}
	}
	visible := publicPreviewTopics(topicIDs)
	topicStates, err := topicUserAction.GetByTopicIDs(viewerID, topicIDs)
	if err != nil {
		slog.Warn("resolve profile interaction state failed", "error", err)
		return
	}
	postStates := postUserAction.GetStateMapByUserAndPostIds(viewerID, postIDs)
	counts := postUserAction.CountLikesByPostIds(postIDs)
	for i := range rows {
		row := &rows[i]
		var liked, bookmarked bool
		var count int64
		if row.Action == int(userActivities.ActionComment) && row.SubjectType == userActivities.SubjectPost {
			post := replies[row.SubjectID]
			if !publicPreviewPost(post) || visible[post.TopicId] == nil {
				continue
			}
			state := postStates[post.Id]
			liked = state.LikedAt != nil
			bookmarked = state.BookmarkedAt != nil
			count = int64(counts[post.Id])
		} else if (row.Action == int(userActivities.ActionPost) || row.Action == int(userActivities.ActionLike)) && (row.SubjectType == userActivities.SubjectTopic || row.SubjectType == userActivities.SubjectPost) {
			topic := visible[row.SubjectID]
			if topic == nil {
				continue
			}
			state := topicStates[topic.Id]
			liked = state.LikedAt != nil
			bookmarked = state.BookmarkedAt != nil
			count = int64(topic.LikeCount)
		} else {
			continue
		}
		row.Liked = &liked
		row.Bookmarked = &bookmarked
		row.LikeCount = &count
	}
}

// activityFollowNames 批量解析关注动态的被关注者展示名：nickname 去空白后非空
// 则用 nickname，否则 username；用户不存在（或已注销）时缺省，预览保持空字符串。
func activityFollowNames(activities []*userActivities.Entity) map[uint64]string {
	ids := make([]uint64, 0)
	seen := make(map[uint64]struct{})
	for _, activity := range activities {
		if activity == nil ||
			userActivities.ActionType(activity.Action) != userActivities.ActionFollow ||
			activity.SubjectType != userActivities.SubjectUser ||
			activity.SubjectId == 0 {
			continue
		}
		if _, ok := seen[activity.SubjectId]; ok {
			continue
		}
		seen[activity.SubjectId] = struct{}{}
		ids = append(ids, activity.SubjectId)
	}
	names := make(map[uint64]string, len(ids))
	for id, user := range users.GetMapByIds(ids) {
		if user == nil {
			continue
		}
		name := strings.TrimSpace(user.Nickname)
		if name == "" {
			name = user.Username
		}
		names[id] = name
	}
	return names
}

func userActivityReplyMap(activities []*userActivities.Entity) map[uint64]*posts.Entity {
	ids := make([]uint64, 0)
	seen := map[uint64]struct{}{}
	for _, activity := range activities {
		if activity == nil ||
			userActivities.ActionType(activity.Action) != userActivities.ActionComment ||
			activity.SubjectType != userActivities.SubjectPost ||
			activity.SubjectId == 0 {
			continue
		}
		if _, ok := seen[activity.SubjectId]; ok {
			continue
		}
		seen[activity.SubjectId] = struct{}{}
		ids = append(ids, activity.SubjectId)
	}

	rows := posts.GetByIds(ids)
	res := make(map[uint64]*posts.Entity, len(rows))
	for _, row := range rows {
		if row != nil && row.Id > 0 {
			res[row.Id] = row
		}
	}
	return res
}

func userActivityURL(activity *userActivities.Entity, replyByID map[uint64]*posts.Entity) string {
	if userActivities.ActionType(activity.Action) == userActivities.ActionComment && activity.SubjectType == userActivities.SubjectPost {
		if activity.SubjectId == 0 {
			return ""
		}
		post := replyByID[activity.SubjectId]
		if post == nil || post.TopicId == 0 {
			return ""
		}
		if post.PostNo > 0 {
			return buildPostAnchorURL(post.TopicId, post.PostNo, post.Id)
		}
		return urlconfig.PostDetail(post.TopicId) + "#post-" + strconv.FormatUint(post.Id, 10)
	}

	switch activity.SubjectType {
	case userActivities.SubjectTopic, userActivities.SubjectPost:
		if activity.SubjectId > 0 {
			return urlconfig.PostDetail(activity.SubjectId)
		}
	case userActivities.SubjectUser:
		if activity.SubjectId > 0 {
			return "/u/" + strconv.FormatUint(activity.SubjectId, 10)
		}
	}
	return ""
}

func userActivityLabel(action int) string {
	switch userActivities.ActionType(action) {
	case userActivities.ActionSignUp:
		return "signup"
	case userActivities.ActionPost:
		return "post"
	case userActivities.ActionLike:
		return "like"
	case userActivities.ActionFollow:
		return "follow"
	case userActivities.ActionComment:
		return "comment"
	default:
		return "default"
	}
}

func buildUserConnections(list []*users.EntityComplete) []UserConnectionPayload {
	return buildUserConnectionsForViewer(list, 0)
}

func buildUserConnectionsForViewer(list []*users.EntityComplete, currentUserID uint64) []UserConnectionPayload {
	ids := make([]uint64, 0, len(list))
	for _, u := range list {
		if u != nil {
			ids = append(ids, u.Id)
		}
	}
	decorations := decorationservice.EffectiveBatch(context.Background(), ids)
	// 一次批量查询填充关注与互关态，避免逐行查库。
	following, mutual := userFollow.FollowingAndMutualMaps(currentUserID, ids)
	res := make([]UserConnectionPayload, 0, len(list))
	for _, user := range list {
		if user == nil || user.Id == 0 {
			continue
		}
		isSelf := currentUserID > 0 && currentUserID == user.Id
		// 本人条目不可关注自己：存量自关注行（status=1）也不能得出「与自己互关」。
		isFollowing := !isSelf && following[user.Id]
		res = append(res, UserConnectionPayload{
			Decoration:        decorations[user.Id],
			ID:                user.Id,
			Username:          user.Username,
			Nickname:          user.Nickname,
			AvatarURL:         user.GetWebAvatarUrl(),
			Bio:               user.Bio,
			URL:               "/u/" + strconv.FormatUint(user.Id, 10),
			IsFollowing:       isFollowing,
			IsMutualFollowing: isFollowing && mutual[user.Id],
			IsSelf:            isSelf,
		})
	}
	return res
}

func buildUserMeta(c *gin.Context, user *vo.UserCard) PageMeta {
	description := user.Bio
	if description == "" {
		description = user.Signature
	}
	if description == "" {
		description = i18n.T(requestLang(c), "meta.userDesc", "username", user.Username, "site", siteTitle())
	}
	meta := PageMeta{
		Title:       pageTitle(user.Username),
		Description: description,
		Canonical:   component.GetBaseUri(c) + "/u/" + strconv.FormatUint(user.UserId, 10),
	}
	return meta
}

func buildCategoryPageProps(userID uint64, category *category.Entity, page int, sort string, topics []*vo.TopicsSimpleVo, hasNext bool) CategoryPageProps {
	nextPage := 0
	if hasNext {
		nextPage = page + 1
	}
	return CategoryPageProps{
		Category: CategoryHeaderPayload{
			ID:          category.Id,
			Name:        category.Name,
			Description: category.Desc,
			Icon:        category.Icon,
			Color:       category.Color,
			URL:         categoryURL(category),
		},
		Sort:   sort,
		Tabs:   buildCategoryTabs(category, sort),
		Topics: buildTrackedTopicPayloads(userID, topics),
		Pagination: PaginationPayload{
			Page:     page,
			NextPage: nextPage,
			HasNext:  nextPage > 0,
			NextURL:  buildCategoryPageURL(category, sort, nextPage),
		},
	}
}

func buildCategoryTabs(category *category.Entity, sort string) []TabPayload {
	return []TabPayload{
		{Key: "latest", URL: categorySortURL(category, "latest"), Active: sort == "" || sort == "latest"},
		{Key: "new", URL: categorySortURL(category, "new"), Active: sort == "new"},
		{Key: topics.SortUnsolved, URL: categorySortURL(category, topics.SortUnsolved), Active: sort == topics.SortUnsolved},
		{Key: topics.SortSolved, URL: categorySortURL(category, topics.SortSolved), Active: sort == topics.SortSolved},
	}
}

func categorySortURL(category *category.Entity, sort string) string {
	if sort == "" || sort == "latest" {
		return categoryURL(category)
	}
	return categoryURL(category) + "/l/" + url.PathEscape(sort)
}

func buildCategoryPageURL(category *category.Entity, sort string, page int) string {
	if page <= 0 {
		return ""
	}
	if page == 1 {
		return categorySortURL(category, sort)
	}
	values := url.Values{}
	values.Set("page", strconv.Itoa(page))
	return categorySortURL(category, sort) + "?" + values.Encode()
}

func buildCategoryMeta(c *gin.Context, category *category.Entity, page int, sort string, hasNext bool) PageMeta {
	description := category.Desc
	if description == "" {
		description = i18n.T(requestLang(c), "meta.categoryDesc", "category", category.Name)
	}
	canonicalPath := categoryURL(category)
	if sort == "latest" && page > 1 {
		canonicalPath = buildCategoryPageURL(category, sort, page)
	}
	meta := PageMeta{
		Title:       pageTitle(category.Name),
		Description: description,
		Canonical:   component.GetBaseUri(c) + canonicalPath,
	}
	if page > 1 {
		meta.PrevURL = buildCategoryPageURL(category, sort, page-1)
	}
	if hasNext {
		meta.NextURL = buildCategoryPageURL(category, sort, page+1)
	}
	return meta
}

func buildLinksPageProps(groups []pageConfig.FriendLinksGroup) LinksPageProps {
	res := make([]LinkGroupPayload, 0, len(groups))
	total := 0
	for _, group := range groups {
		links := make([]FriendLinkPayload, 0, len(group.Links))
		for _, link := range group.Links {
			if link.Status != 1 {
				continue
			}
			links = append(links, FriendLinkPayload{
				Name:    link.Name,
				Desc:    link.Desc,
				URL:     urlutil.Clean(urlutil.External, link.Url),
				LogoURL: urlutil.Clean(urlutil.Image, link.LogoUrl),
			})
		}
		if len(links) == 0 {
			continue
		}
		total += len(links)
		res = append(res, LinkGroupPayload{
			Name:  group.Name,
			Emoji: group.Emoji,
			Color: group.Color,
			Links: links,
		})
	}
	return LinksPageProps{Groups: res, TotalCount: total}
}

func buildLinksMeta(c *gin.Context) PageMeta {
	lang := requestLang(c)
	return PageMeta{
		Title:       pageTitle(i18n.T(lang, "friendLinks")),
		Description: i18n.T(lang, "meta.friendLinksDesc", "site", siteTitle()),
		Canonical:   component.GetBaseUri(c) + "/links",
	}
}

func buildSponsorsPageProps(config pageConfig.SponsorsConfig) SponsorsPageProps {
	defaultConfig := defaultconfig.GetDefaultSponsorsConfig()
	sections := []SponsorSectionPayload{
		{Key: "diamond", Label: "Diamond Partners", Tone: "diamond", Sponsors: buildSponsorPayloads(config.Sponsors.Level0)},
		{Key: "gold", Label: "Gold Sponsors", Tone: "gold", Sponsors: buildSponsorPayloads(config.Sponsors.Level1)},
		{Key: "silver", Label: "Silver Sponsors", Tone: "silver", Sponsors: buildSponsorPayloads(config.Sponsors.Level2)},
		{Key: "supporter", Label: "Supporters", Tone: "supporter", Sponsors: buildSponsorPayloads(config.Sponsors.Level3)},
	}
	visibleSections := make([]SponsorSectionPayload, 0, len(sections))
	total := 0
	for _, section := range sections {
		if len(section.Sponsors) == 0 {
			continue
		}
		total += len(section.Sponsors)
		visibleSections = append(visibleSections, section)
	}
	return SponsorsPageProps{
		Sections:   visibleSections,
		TotalCount: total,
		Content: SponsorsPageIntroPayload{
			Title:       sponsorText(config.Content.Title, defaultConfig.Content.Title),
			Description: sponsorText(config.Content.Description, defaultConfig.Content.Description),
		},
		Contact: SponsorsContactPayload{
			Title:       sponsorText(config.Contact.Title, defaultConfig.Contact.Title),
			Description: sponsorText(config.Contact.Description, defaultConfig.Contact.Description),
			ButtonText:  sponsorText(config.Contact.ButtonText, defaultConfig.Contact.ButtonText),
			ButtonLink:  urlutil.Clean(urlutil.Contact, sponsorText(config.Contact.ButtonLink, defaultConfig.Contact.ButtonLink)),
		},
		Rules: buildSponsorsRules(config.Rules),
	}
}

func sponsorText(value string, fallback string) string {
	if value != "" {
		return value
	}
	return fallback
}

func buildSponsorsRules(items []pageConfig.SponsorsRule) []SponsorsRulePayload {
	if len(items) == 0 {
		items = defaultconfig.GetDefaultSponsorsConfig().Rules
	}
	res := make([]SponsorsRulePayload, 0, len(items))
	for _, item := range items {
		if item.Content == "" {
			continue
		}
		res = append(res, SponsorsRulePayload{Content: item.Content})
	}
	return res
}

func buildSponsorPayloads(items []pageConfig.SponsorItem) []SponsorPayload {
	res := make([]SponsorPayload, 0, len(items))
	for _, item := range items {
		if item.Name == "" {
			continue
		}
		res = append(res, SponsorPayload{
			Name:      item.Name,
			Message:   item.Message,
			Link:      urlutil.Clean(urlutil.External, item.Link),
			AvatarURL: sponsorAvatar(item.AvatarUrl),
		})
	}
	return res
}

func sponsorAvatar(avatar string) string {
	if cleaned := urlutil.Clean(urlutil.Image, avatar); cleaned != "" {
		return cleaned
	}
	return "/static/pic/default-avatar.webp"
}

func buildSponsorsMeta(c *gin.Context) PageMeta {
	lang := requestLang(c)
	return PageMeta{
		Title:       pageTitle(i18n.T(lang, "sponsors")),
		Description: i18n.T(lang, "meta.sponsorsDesc", "site", siteTitle()),
		Canonical:   component.GetBaseUri(c) + "/sponsors",
	}
}

func buildNotificationsPageProps(c *gin.Context) NotificationsPageProps {
	userID := component.LoginUserId(c)
	category := c.Query("category")
	if category == "" || !eventNotification.ValidCategory(category) {
		category = "all"
	}
	filter := "all"
	if c.Query("filter") == "unread" {
		filter = "unread"
	}
	notifications, nextCursor, hasNext, _ := notificationservice.GetNotificationCursorList(userID, notificationservice.DefaultNotificationPageSize, 0, filter == "unread", category)
	unreadCount, _ := eventNotification.GetUnreadCount(userID)
	items := BuildNotificationPayloads(notifications)
	nextPage := 0
	if hasNext {
		nextPage = 2
	}
	return NotificationsPageProps{
		Category: category, Filter: filter,
		Total:         int64(len(items)),
		UnreadCount:   unreadCount,
		Notifications: items,
		Pagination: PaginationPayload{
			Page:     1,
			NextPage: nextPage,
			HasNext:  hasNext,
			NextURL:  fmt.Sprintf("/api/forum/notifications?category=%s&filter=%s&cursor=%d&limit=%d", category, filter, nextCursor, notificationservice.DefaultNotificationPageSize),
		},
	}
}

func buildDraftPayloads(entities []*topics.Entity) []DraftPayload {
	categoryMap := hotdataserve.CategoryMap()
	items := make([]DraftPayload, 0, len(entities))
	for _, entity := range entities {
		if entity == nil {
			continue
		}
		categories := make([]TopicCategoryPayload, 0, len(entity.CategoryIds))
		for _, categoryID := range entity.CategoryIds {
			category, ok := categoryMap[categoryID]
			if !ok || category == nil {
				continue
			}
			categories = append(categories, TopicCategoryPayload{
				ID:    categoryID,
				Name:  category.Name,
				URL:   categoryURL(category),
				Color: category.Color,
			})
		}
		items = append(items, DraftPayload{
			ID:            entity.Id,
			Title:         entity.Title,
			Description:   markdown2html.StripStickerTokens(entity.Excerpt),
			EditURL:       urlconfig.Publish() + "?id=" + strconv.FormatUint(entity.Id, 10),
			ReplyCount:    entity.ReplyCount,
			ViewCount:     entity.ViewCount,
			ProcessStatus: entity.ProcessStatus,
			UpdatedAt:     entity.UpdatedAt.Format(time.RFC3339),
			CreatedAt:     entity.CreatedAt.Format(time.RFC3339),
			Categories:    categories,
		})
	}
	return items
}

func buildDraftsPageProps(c *gin.Context) DraftsPageProps {
	userID := component.LoginUserId(c)
	drafts, _ := topics.GetDraftsByUserId(userID, 100)
	return DraftsPageProps{
		Total:  int64(len(drafts)),
		Drafts: buildDraftPayloads(drafts),
		Pagination: PaginationPayload{
			Page:     1,
			NextPage: 0,
			HasNext:  false,
			NextURL:  "",
		},
	}
}

func needsNotificationPreview(event string, payload eventNotification.NotificationPayload) bool {
	if payload.TopicId == 0 || strings.TrimSpace(payload.TopicTitle) != "" {
		return false
	}
	switch event {
	case eventNotification.EventTypeLike, eventNotification.EventTypePostReply, eventNotification.EventTypeMention,
		eventNotification.EventTypeComment, eventNotification.EventTypeTopicPost, eventNotification.EventTypeRepost, eventNotification.EventTypeQuote:
		return true
	}
	return false
}

func notificationTopicPreview(topic *topics.Entity, first *posts.Entity) string {
	const limit = 20
	// ExtractPreview counts the ellipsis in its limit. A body of exactly
	// limit+1 runes also needs its last rune replaced with an ellipsis.
	preview := markdown2html.ExtractPreview(first.Content, limit+1)
	if preview == "" && len(topic.PublicGallery()) > 0 {
		return "[图片]"
	}
	if runes := []rune(preview); len(runes) > limit {
		return strings.TrimSpace(string(runes[:limit])) + "…"
	}
	return preview
}

func BuildNotificationPayloads(page notificationservice.Page) []NotificationPayload {
	var postIDs []uint64
	parents := make(map[uint64]*topics.Entity)
	for _, notification := range page.Items {
		p := notification.Payload
		needsReply := notification.EventType == eventNotification.EventTypeLike && p.Content == "" && p.TemplateParams.Preview == "" && p.PostId > 0
		if needsReply {
			postIDs = append(postIDs, p.PostId)
		}
		if needsReply || needsNotificationPreview(notification.EventType, p) {
			if topic, ok := page.Topics[p.TopicId]; ok {
				parents[p.TopicId] = &topic
			}
		}
	}
	decorations := decorationservice.EffectiveBatch(context.Background(), lo.Keys(page.Authors))
	replies := posts.GetMapByIds(postIDs)
	previews := make(map[uint64]string)
	filterPublicPreviewTopics(parents, func(topic *topics.Entity, first *posts.Entity) {
		if topic.TopicType == topics.TopicTypeForum && strings.TrimSpace(topic.Title) == "" {
			previews[topic.Id] = notificationTopicPreview(topic, first)
		}
	})
	items := make([]NotificationPayload, 0, len(page.Items))
	for _, notification := range page.Items {
		item := buildNotificationPayload(notification, page.Personas)
		if item.Topic != nil && needsNotificationPreview(item.EventType, item.Payload) {
			item.Topic.Title = previews[item.Topic.ID]
		}
		if author := page.Authors[item.Actor.ID]; author != nil {
			item.Actor.AvatarURL = author.GetWebAvatarUrl()
			applyAuthorDecoration(&item.Actor, decorations[item.Actor.ID])
			// 昵称同样以当前用户行为准（备注名显示 note(display name) 需要）。
			item.Actor.Nickname = author.Nickname
		}
		if notification.EventType == eventNotification.EventTypeLike && item.Content == "" && item.Payload.TemplateParams.Preview == "" {
			post := replies[notification.Payload.PostId]
			topic := parents[notification.Payload.TopicId]
			if publicPreviewPost(post) && topic != nil && post.TopicId == topic.Id {
				item.Content = bookmarkExcerpt(post.Content)
			}
		}
		items = append(items, item)
	}
	return items
}

func buildNotificationPayload(notification *eventNotification.Entity, personas map[string]anonymousidentityservice.PublicPersona) NotificationPayload {
	payload := notification.Payload
	if notification.EventType == eventNotification.EventTypeReviewRejected {
		payload = eventNotification.RedactReviewRejectedPayload(payload)
	}
	item := NotificationPayload{
		ID:        notification.Id,
		EventType: notification.EventType,
		IsRead:    notification.IsRead,
		CreatedAt: notification.CreatedAt.Format(time.RFC3339),
		Title:     payload.Title,
		Content:   payload.Content,
		Actor:     TopicAuthorPayload{ID: payload.ActorId, Username: payload.ActorName, ProfileURL: payload.Extra.ProfileURL},
		Payload:   payload,
	}
	if uid := payload.ActorPersonaUID; uid != "" {
		item.Actor = personaAuthorPayload(uid, personas[uid])
	}
	if item.Actor.Username == "" && payload.Extra.FollowerName != "" {
		item.Actor.Username = payload.Extra.FollowerName
	}
	if payload.TopicId > 0 {
		topicURL := urlconfig.PostDetail(payload.TopicId)
		// wiki 页面更新通知：目标 URL 为 wiki 页面而非帖子详情（review P2）。
		if notification.EventType == eventNotification.EventTypeReviewRejected {
			topicURL = "/settings?tab=content"
		} else if notification.EventType == eventNotification.EventTypeWikiUpdated && payload.Extra.ProfileURL != "" {
			topicURL = payload.Extra.ProfileURL
		} else if payload.PostNo > 0 {
			// 楼层号链接：删除/重建索引后仍稳定落到正确楼层，不依赖 post ID。
			topicURL = fmt.Sprintf("%s/%d", topicURL, payload.PostNo)
		} else if payload.PostId > 0 {
			// 历史通知缺楼层号时保留 post ID 锚点 fallback。
			topicURL = fmt.Sprintf("%s#post-%d", topicURL, payload.PostId)
		}
		item.Topic = &NotificationTopicPayload{
			ID:    payload.TopicId,
			Title: payload.TopicTitle,
			URL:   topicURL,
		}
	}
	return item
}

func buildMessagesPageProps(c *gin.Context) MessagesPageProps {
	userID := component.LoginUserId(c)
	list, _ := chatservice.GetChatList(userID)
	return MessagesPageProps{
		Conversations:  list,
		SuggestedUsers: buildUserConnections(userFollow.GetFollowingList(userID, 1, 12)),
	}
}

func buildSettingsPageProps(user users.EntityComplete) SettingsPageProps {
	stats := userStatistics.Get(user.Id)
	return SettingsPageProps{
		User:             transform.User2UserDetailedVo(user),
		AppleOAuthReady:  appleauthservice.Ready(),
		GoogleOAuthReady: oauthservice.IsGoogleOAuthReady(),
		// 与 SetPassword 控制器同门禁（issue #530）：无邮箱 + 有 OAuth 绑定
		// + 非 bot 才能免旧密码设密。
		CanSetPassword: !user.IsBot() && user.Email == "" && oauthservice.HasOAuthBinding(user.Id),
		Stats: SettingsStatsPayload{
			TopicCount:        stats.TopicCount,
			ReplyCount:        stats.ReplyCount,
			FollowerCount:     stats.FollowerCount,
			FollowingCount:    stats.FollowingCount,
			LikeReceivedCount: stats.LikeReceivedCount,
			LikeGivenCount:    stats.LikeGivenCount,
			CollectionCount:   stats.CollectionCount,
			CreatedAt:         user.CreatedAt.Format(time.RFC3339),
		},
		Tabs: settingsTabs(),
	}
}

func settingsTabs() []TabPayload {
	return []TabPayload{
		{Key: "profile", URL: "/settings", Active: true},
		{Key: "account", URL: "/settings?tab=account"},
		{Key: "privacy", URL: "/settings?tab=privacy"},
		{Key: "notifications", URL: "/settings?tab=notifications"},
		{Key: "binding", URL: "/settings?tab=binding"},
		{Key: "security", URL: "/settings?tab=security"},
		{Key: "content", URL: "/settings?tab=content"},
		{Key: "stickers", URL: "/settings?tab=stickers"},
		{Key: "deleted", URL: "/settings?tab=deleted"},
		{Key: "general", URL: "/settings?tab=general"},
	}
}

func buildPublishPageProps(c *gin.Context, topicID uint64) (PublishPageProps, error) {
	ctx := context.Background()
	if c != nil && c.Request != nil {
		ctx = c.Request.Context()
	}
	props := PublishPageProps{
		TopicID:    topicID,
		IsEditing:  topicID > 0,
		Categories: buildPublishCategories(),
		Topic:      PublishTopicPayload{},
	}
	if topicID == 0 {
		typeParam := c.Query("type")
		if typeParam == "" {
			typeParam = c.Query("contentType")
		}
		props.Topic.ContentType = parsePublishContentType(typeParam)
		if quoteTopicID := positiveUint(c.Query("quoteTopicId")); quoteTopicID > 0 {
			if quoted := buildQuotedTopicPayloadsContext(ctx, []uint64{quoteTopicID})[quoteTopicID]; quoted != nil && !quoted.Unavailable {
				props.QuotedTopic = quoted
				props.Topic.QuoteTopicId = quoteTopicID
				if typeParam == "" {
					props.Topic.ContentType = posts.ContentTypeThought
				}
			}
		}
		return props, nil
	}

	topic := topics.Get(topicID)
	if topic.Id == 0 || topic.UserId != component.LoginUserId(c) || topic.VisibilityStatus != topics.VisibilityActive {
		return props, errors.New("topic not found")
	}
	firstPost := posts.Get(topic.FirstPostId)
	if firstPost.Id == 0 {
		firstPost, _ = posts.GetByTopicPostNoAtOrAfter(topic.Id, 1)
	}
	publicationservice.OwnerSnapshot(&topic, &firstPost, component.LoginUserId(c), true)
	props.Topic = PublishTopicPayload{
		AgentRepliesDisabled: topic.AgentRepliesDisabled,
		Identity: func() string {
			if topic.PersonaUID != "" {
				return "persona"
			}
			return "member"
		}(),
		Images:       append([]string{}, topic.ImageUrls...),
		Title:        topic.Title,
		Content:      firstPost.Content,
		CategoryIDs:  topic.CategoryIds,
		TopicStatus:  topic.Status,
		ContentType:  firstPost.ContentType,
		QuoteTopicId: topic.QuoteTopicId,
	}
	if topic.QuoteTopicId > 0 {
		props.QuotedTopic = buildQuotedTopicPayloadsContext(ctx, []uint64{topic.QuoteTopicId})[topic.QuoteTopicId]
	}
	return props, nil
}

func parsePublishContentType(raw string) int8 {
	switch strings.ToLower(strings.TrimSpace(raw)) {
	case "1", "question":
		return 1
	case "2", "thought":
		return 2
	case "3", "article":
		return 3
	default:
		return 0
	}
}

func buildPublishCategories() []PublishCategoryPayload {
	categories := hotdataserve.GetCategory()
	res := make([]PublishCategoryPayload, 0, len(categories))
	for _, category := range categories {
		if category == nil {
			continue
		}
		res = append(res, PublishCategoryPayload{
			ID:    category.Id,
			Name:  category.Name,
			Color: category.Color,
		})
	}
	return res
}

var searchPageAggregate = searchservice.AggregateSearch

func buildSearchPageProps(query string, scope string, page int) SearchPageProps {
	const pageSize = 10
	// Bound the entire offset + limit window before multiplying the requested page.
	page = max(1, min(page, math.MaxInt/pageSize))
	normalizedScope := searchservice.NormalizeScope(scope)
	props := SearchPageProps{
		Query:      query,
		Scope:      normalizedScope,
		Topics:     []TopicPayload{},
		Users:      []UserSearchPayload{},
		Categories: []CategorySearchPayload{},
		Courses:    []CourseSearchPayload{},
		Pagination: PaginationPayload{
			Page: page,
		},
	}
	if query == "" {
		return props
	}

	// topics（含 all 视图中的 topics 部分）按 pageSize 分页；
	// users/categories/courses 一期单页（上限 MaxAggregateLimit），无分页 UI。
	limit := pageSize
	if normalizedScope == searchservice.ScopeUsers || normalizedScope == searchservice.ScopeCategories || normalizedScope == searchservice.ScopeCourses {
		limit = searchservice.MaxAggregateLimit
	}
	offset := 0
	if normalizedScope == searchservice.ScopeTopics || normalizedScope == searchservice.ScopeAll {
		offset = (page - 1) * pageSize
	}
	result, err := searchPageAggregate(searchservice.AggregateSearchRequest{
		Query:     query,
		Scope:     normalizedScope,
		Limit:     limit,
		Offset:    offset,
		TopicType: topics.TopicTypePtr(topics.TopicTypeForum),
	})
	if errors.Is(err, searchservice.ErrSearchUnavailable) {
		props.SearchUnavailable = true
		return props
	}
	if err != nil || result == nil {
		props.FailedScopes = failedScopesOf(err, result)
		return props
	}
	props.FailedScopes = result.FailedScopes

	topicMap := topics.GetPointerMapByIds(lo.Map(result.Topics, func(item searchservice.SearchResult, _ int) uint64 { return item.ID }))
	orderedTopics := lo.FilterMap(result.Topics, func(item searchservice.SearchResult, _ int) (*topics.Entity, bool) {
		topic, ok := topicMap[item.ID]
		return topic, ok && topic != nil
	})
	totalPageCount := totalPages(result.Total, pageSize)
	nextPage := 0
	if (normalizedScope == searchservice.ScopeTopics || normalizedScope == searchservice.ScopeAll) && page < totalPageCount {
		nextPage = page + 1
	}

	props.Topics = buildTopicPayloads(transform.Topics2Vo(orderedTopics, hotdataserve.CategoryMap()))
	userDecorations := decorationservice.EffectiveBatch(context.Background(), lo.Map(result.Users, func(u searchservice.UserSearchResult, _ int) uint64 { return u.ID }))
	props.Users = lo.Map(result.Users, func(item searchservice.UserSearchResult, _ int) UserSearchPayload {
		return UserSearchPayload{
			Decoration: userDecorations[item.ID],
			ID:         item.ID,
			Username:   item.Username,
			Nickname:   item.Nickname,
			AvatarURL:  item.AvatarURL,
			Bio:        item.Bio,
		}
	})
	props.Categories = lo.Map(result.Categories, func(item searchservice.CategorySearchResult, _ int) CategorySearchPayload {
		return CategorySearchPayload{
			ID:    item.ID,
			Name:  item.Name,
			Slug:  item.Slug,
			Icon:  item.Icon,
			Color: item.Color,
			Desc:  item.Desc,
		}
	})
	props.Courses = lo.Map(result.Courses, func(item searchservice.CourseSearchResult, _ int) CourseSearchPayload {
		return CourseSearchPayload{
			ID:          item.ID,
			PrimaryCode: item.PrimaryCode,
			Name:        item.Name,
			Department:  item.Department,
			CreditX10:   item.CreditX10,
			Aliases:     item.Aliases,
			TeacherId:   item.TeacherId,
			TeacherName: item.TeacherName,
			Instructors: item.Instructors,
			Terms:       item.Terms,
			Campus:      item.Campus,
		}
	})
	props.Total = result.Total
	props.TotalPages = totalPageCount
	props.UsersTotal = result.UsersTotal
	props.CategoriesTotal = result.CategoriesTotal
	props.CoursesTotal = result.CoursesTotal
	props.Pagination = PaginationPayload{
		Page:     page,
		NextPage: nextPage,
		HasNext:  nextPage > 0,
		NextURL:  buildSearchURL(query, normalizedScope, nextPage),
	}
	return props
}

func failedScopesOf(err error, result *searchservice.AggregateSearchResponse) []string {
	if result != nil {
		return result.FailedScopes
	}
	return nil
}

func buildSearchURL(query string, scope string, page int) string {
	values := url.Values{}
	if query != "" {
		values.Set("q", query)
	}
	if scope != "" && scope != searchservice.ScopeAll {
		values.Set("scope", scope)
	}
	if page > 1 {
		values.Set("page", strconv.Itoa(page))
	}
	encoded := values.Encode()
	if encoded == "" {
		return "/search"
	}
	return "/search?" + encoded
}

func parsePositiveInt(value string, fallback int) int {
	n, err := strconv.Atoi(value)
	if err != nil || n < 1 {
		return fallback
	}
	return n
}

// ownPendingPost 作者本人的待审楼层：作者可以看到自己审核中的正文（issue #975），
// 其他非版主读者仍看不到。被拒（封禁）的楼层不在此列。
func ownPendingPost(item *posts.Entity, currentUserID uint64) bool {
	return item != nil && currentUserID != 0 && item.UserId == currentUserID && item.ProcessStatus == posts.ProcessStatusPending
}

func previewTopicAuthor(topic *topics.Entity, authors map[uint64]*TopicAuthorPayload) *TopicAuthorPayload {
	if topic.PersonaUID != "" {
		p := personaAuthor(topic.PersonaUID)
		return &p
	}
	return authors[topic.UserId]
}

// Authenticated composers and settings contain private persona choices. Never
// send them to analytics, session replay or administrator-injected markup.
// Anonymous shells get the administrator markup after headmarkup.Sanitize:
// saving normalizes the stored value too, but a stale row must not reach the
// page on its own (issue #1244).
func publicLayoutScripts(authenticated bool, markup string) string {
	if authenticated {
		return ""
	}
	return headmarkup.Sanitize(markup)
}

func dailyTabLabel(lang string) string {
	if feedconfig.RankReady() {
		return i18n.T(lang, "dailyFeed")
	}
	return ""
}

// Resolve public account cosmetics only after anonymous identity masking.
func fillAuthorDecorations(ctx context.Context, authors []*TopicAuthorPayload) {
	ids := make([]uint64, 0, len(authors))
	for _, a := range authors {
		if a != nil && a.ID > 0 && a.PublicUID == "" && a.Kind != "persona" {
			ids = append(ids, a.ID)
		}
	}
	displays := decorationservice.EffectiveBatch(ctx, ids)
	for _, a := range authors {
		if a != nil {
			applyAuthorDecoration(a, displays[a.ID])
		}
	}
}

// Anonymous appearance is independent even if an upstream identity supplies an ID.
func applyAuthorDecoration(author *TopicAuthorPayload, display *decorationservice.Display) {
	author.Decoration = nil
	if author.ID > 0 && author.PublicUID == "" && author.Kind != "persona" && author.Kind != "anonymous" && author.Kind != "legacy" {
		author.Decoration = display
	}
}
