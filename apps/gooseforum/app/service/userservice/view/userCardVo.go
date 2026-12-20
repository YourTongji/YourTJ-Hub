package view

import (
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/decorationservice"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/badgeservice"
)

// UserCard is the compact public profile payload used by profile cards.
type UserCard struct {
	Decoration        *decorationservice.Display `json:"decoration,omitempty"`
	UserId            uint64                     `json:"userId"`
	Username          string                     `json:"username"`
	Nickname          string                     `json:"nickname"`
	AvatarUrl         string                     `json:"avatarUrl"`
	ProfileCoverUrl   string                     `json:"profileCoverUrl"`
	Bio               string                     `json:"bio"`
	Signature         string                     `json:"signature"`
	WebsiteName       string                     `json:"websiteName"`
	Website           string                     `json:"website"`
	Level             *uint8                     `json:"level,omitempty"`
	Prestige          int64                      `json:"prestige"`
	IsAdmin           bool                       `json:"isAdmin"`
	TopicCount        uint                       `json:"topicCount"`
	ReplyCount        uint                       `json:"replyCount"`
	LikeReceivedCount uint                       `json:"likeReceivedCount"`
	LikeGivenCount    uint                       `json:"likeGivenCount"`
	FollowerCount     uint                       `json:"followerCount"`
	FollowingCount    uint                       `json:"followingCount"`
	CollectionCount   uint                       `json:"collectionCount"`
	IsOnline          bool                       `json:"isOnline"`
	// IsFollowing and IsSelf are viewer-specific and filled by the controller.
	IsFollowing bool `json:"isFollowing"`
	// IsMutualFollowing 为 viewer 视角：true 仅当已登录的 viewer 关注该用户且对方也关注 viewer（双向）。
	IsMutualFollowing bool                      `json:"isMutualFollowing"`
	ExternalInfo      users.ExternalInformation `json:"externalInformation"`
	IsSelf            bool                      `json:"isSelf"`
	DisplayBadges     []badgeservice.UserBadge  `json:"displayBadges"`
	Badges            []badgeservice.UserBadge  `json:"badges"`
	WornBadge         *badgeservice.UserBadge   `json:"wornBadge,omitempty"`
	LastActiveTime    time.Time                 `json:"lastActiveTime"`
	CreatedAt         time.Time                 `json:"createdAt"`
	// IsAccountClosed 标识该账号已注销（软删），前端渲染专门的注销用户卡片。
	IsAccountClosed bool `json:"isAccountClosed"`
}
