package userservice

import (
	"context"
	"errors"
	"strconv"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/economyconfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/localcache"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/cacheconfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userStatistics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/badgeservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/decorationservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/permission"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/userservice/view"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/xpservice"
	"gorm.io/gorm"
)

const (
	userInfoTTL          = 2 * time.Minute
	userPublicProfileTTL = 2 * time.Minute
	userOnlineWindow     = 120 * time.Second
)

var errUserNotFound = errors.New("user not found")

// UserInfo is the sanitized user snapshot cached by userservice.
// It intentionally excludes password hashes and model-only deletion metadata.
type UserInfo struct {
	AnonymousGovernanceBlocked bool
	Id                         uint64
	Username                   string
	Email                      string
	Locale                     string
	TokenVersion               uint64
	IsFrozen                   int8
	IsActivated                int8
	ActivatedAt                *time.Time
	ActorType                  int8
	Nickname                   string
	RoleId                     uint64
	Prestige                   int64
	AvatarUrl                  string
	ProfileCoverUrl            string
	Bio                        string
	Signature                  string
	WebsiteName                string
	Website                    string
	ExternalInformation        users.ExternalInformation
	DisplayBadgeCodes          string
	WornBadgeCode              string
	CreatedAt                  time.Time
	UpdatedAt                  time.Time
}

// UserPublicInfo contains only fields needed by public display surfaces.
type UserPublicInfo struct {
	Id                  uint64
	Username            string
	Nickname            string
	IsFrozen            int8
	RoleId              uint64
	Prestige            int64
	AvatarUrl           string
	ProfileCoverUrl     string
	Bio                 string
	Signature           string
	WebsiteName         string
	Website             string
	ExternalInformation users.ExternalInformation
	DisplayBadgeCodes   string
	WornBadgeCode       string
	CreatedAt           time.Time
}

type UserPublicProfile struct {
	User          UserPublicInfo
	Stats         userStatistics.Entity
	DisplayBadges []badgeservice.UserBadge
	Badges        []badgeservice.UserBadge
	WornBadge     *badgeservice.UserBadge
}

var (
	userInfoCache          = localcache.Cache[UserInfo]{MaxEntries: cacheconfig.Current().UserInfo}
	userPublicProfileCache = localcache.Cache[UserPublicProfile]{MaxEntries: cacheconfig.Current().UserPublicProfile}
)

// GetUserInfo returns the cached account snapshot for one user, loading it on
// demand. Invalidation (see InvalidateUserInfoCache) also drops any in-flight
// load, so a stale row is never written back into the cache.
func GetUserInfo(userID uint64) (UserInfo, bool) {
	user, found, err := LookupSessionUser(context.Background(), userID)
	return user, found && err == nil
}

// LookupSessionUser uses the shared account cache without classifying a
// temporary read failure as a missing account.
func LookupSessionUser(ctx context.Context, userID uint64) (UserInfo, bool, error) {
	if userID == 0 {
		return UserInfo{}, false, nil
	}
	user, err := userInfoCache.GetOrLoadE(userInfoKey(userID), func() (UserInfo, error) {
		// Cache misses share one query. A cancelled caller must not fail its peers.
		loadCtx, cancel := context.WithTimeout(context.WithoutCancel(ctx), 3*time.Second)
		defer cancel()
		entity, err := users.GetWithContext(loadCtx, userID)
		if errors.Is(err, gorm.ErrRecordNotFound) || (err == nil && entity.Id == 0) {
			return UserInfo{}, errUserNotFound
		}
		if err != nil {
			return UserInfo{}, err
		}
		return userInfoFromEntity(entity), nil
	}, userInfoTTL)
	if errors.Is(err, errUserNotFound) {
		return UserInfo{}, false, nil
	}
	return user, err == nil, err
}

func GetUserRoleId(userID uint64) (uint64, bool) {
	user, ok := GetUserInfo(userID)
	if !ok {
		return 0, false
	}
	return user.RoleId, true
}

func GetUserCard(userID uint64) (*view.UserCard, bool) {
	profile, ok := GetUserPublicProfile(userID)
	if !ok {
		return nil, false
	}
	card := buildUserCard(profile)
	if economyconfig.Enabled() {
		level, err := xpservice.New(dbconnect.Connect()).PublicLevel(context.Background(), userID, time.Now())
		if err == nil {
			n := uint8(level)
			card.Level = &n
		}
	}
	return &card, true
}

func GetUserShow(userID uint64) *view.UserInfoShow {
	if userID == 0 {
		return &view.UserInfoShow{}
	}
	user, ok := GetUserInfo(userID)
	if !ok {
		return &view.UserInfoShow{}
	}
	return view.BuildUserShow(user.toEntity())
}

func GetUserPublicProfile(userID uint64) (UserPublicProfile, bool) {
	if userID == 0 {
		return UserPublicProfile{}, false
	}
	profile, err := userPublicProfileCache.GetOrLoadE(userPublicProfileKey(userID), func() (UserPublicProfile, error) {
		user, ok := GetUserInfo(userID)
		if !ok {
			return UserPublicProfile{}, errUserNotFound
		}
		badges := badgeservice.GetUserBadges(userID)
		return UserPublicProfile{
			User:          user.toPublicInfo(),
			Stats:         userStatistics.Get(userID),
			Badges:        badges,
			DisplayBadges: badgeservice.DisplayBadgesFromList(badges, user.DisplayBadgeCodes),
			WornBadge:     badgeservice.WornBadgeFromList(badges, user.WornBadgeCode),
		}, nil
	}, userPublicProfileTTL)
	if err != nil {
		return UserPublicProfile{}, false
	}
	profile.DisplayBadges = cloneUserBadges(profile.DisplayBadges)
	profile.Badges = cloneUserBadges(profile.Badges)
	profile.WornBadge = cloneUserBadgePtr(profile.WornBadge)
	return profile, true
}

// InvalidateUserInfoCache removes the cached account snapshot for one user.
func InvalidateUserInfoCache(userID uint64) {
	if userID == 0 {
		return
	}
	userInfoCache.Delete(userInfoKey(userID))
}

func InvalidateUserPublicProfileCache(userID uint64) {
	if userID == 0 {
		return
	}
	userPublicProfileCache.Delete(userPublicProfileKey(userID))
}

func ClearUserPublicProfileCache() {
	userPublicProfileCache.Clear()
}

func touchUserPublicProfileActivity(userID uint64, lastActiveTime time.Time) {
	if userID == 0 || lastActiveTime.IsZero() {
		return
	}
	userPublicProfileCache.UpdateIfPresent(userPublicProfileKey(userID), func(profile UserPublicProfile) UserPublicProfile {
		if lastActiveTime.After(profile.Stats.LastActiveTime) {
			profile.Stats.LastActiveTime = lastActiveTime
		}
		return profile
	}, userPublicProfileTTL)
}

func effectiveLastActiveTime(userID uint64, stored time.Time) time.Time {
	recent, ok := recentUserActivity(userID)
	if ok && recent.After(stored) {
		return recent
	}
	return stored
}

func refreshUserInfo(user users.EntityComplete) {
	if user.Id == 0 {
		return
	}
	info := userInfoFromEntity(user)
	userInfoCache.Set(userInfoKey(user.Id), info, userInfoTTL)
	InvalidateUserPublicProfileCache(user.Id)
}

func userInfoFromEntity(user users.EntityComplete) UserInfo {
	return UserInfo{
		Id:                         user.Id,
		Username:                   user.Username,
		Email:                      user.Email,
		Locale:                     user.Locale,
		TokenVersion:               user.TokenVersion,
		IsFrozen:                   user.IsFrozen,
		AnonymousGovernanceBlocked: user.AnonymousGovernanceBlocked,
		IsActivated:                user.IsActivated,
		ActivatedAt:                user.ActivatedAt,
		ActorType:                  user.ActorType,
		Nickname:                   user.Nickname,
		RoleId:                     user.RoleId,
		Prestige:                   user.Prestige,
		AvatarUrl:                  user.AvatarUrl,
		ProfileCoverUrl:            user.ProfileCoverUrl,
		Bio:                        user.Bio,
		Signature:                  user.Signature,
		WebsiteName:                user.WebsiteName,
		Website:                    user.Website,
		ExternalInformation:        user.ExternalInformation,
		WornBadgeCode:              user.WornBadgeCode,
		DisplayBadgeCodes:          user.DisplayBadgeCodes,
		CreatedAt:                  user.CreatedAt,
		UpdatedAt:                  user.UpdatedAt,
	}
}

func (user UserInfo) toPublicInfo() UserPublicInfo {
	return UserPublicInfo{
		Id:                  user.Id,
		Username:            user.Username,
		Nickname:            user.Nickname,
		IsFrozen:            user.IsFrozen,
		RoleId:              user.RoleId,
		Prestige:            user.Prestige,
		AvatarUrl:           user.AvatarUrl,
		ProfileCoverUrl:     user.ProfileCoverUrl,
		Bio:                 user.Bio,
		Signature:           user.Signature,
		WebsiteName:         user.WebsiteName,
		Website:             user.Website,
		ExternalInformation: user.ExternalInformation,
		WornBadgeCode:       user.WornBadgeCode,
		DisplayBadgeCodes:   user.DisplayBadgeCodes,
		CreatedAt:           user.CreatedAt,
	}
}

func (user UserInfo) toEntity() users.EntityComplete {
	return users.EntityComplete{
		Id:                         user.Id,
		Username:                   user.Username,
		Email:                      user.Email,
		Locale:                     user.Locale,
		TokenVersion:               user.TokenVersion,
		IsFrozen:                   user.IsFrozen,
		AnonymousGovernanceBlocked: user.AnonymousGovernanceBlocked,
		IsActivated:                user.IsActivated,
		ActivatedAt:                user.ActivatedAt,
		ActorType:                  user.ActorType,
		Nickname:                   user.Nickname,
		RoleId:                     user.RoleId,
		Prestige:                   user.Prestige,
		AvatarUrl:                  user.AvatarUrl,
		ProfileCoverUrl:            user.ProfileCoverUrl,
		Bio:                        user.Bio,
		Signature:                  user.Signature,
		WebsiteName:                user.WebsiteName,
		Website:                    user.Website,
		ExternalInformation:        user.ExternalInformation,
		WornBadgeCode:              user.WornBadgeCode,
		DisplayBadgeCodes:          user.DisplayBadgeCodes,
		CreatedAt:                  user.CreatedAt,
		UpdatedAt:                  user.UpdatedAt,
	}
}

func (user UserPublicInfo) webAvatarURL() string {
	entity := users.EntityComplete{
		Id:        user.Id,
		Username:  user.Username,
		Nickname:  user.Nickname,
		IsFrozen:  user.IsFrozen,
		AvatarUrl: user.AvatarUrl,
	}
	return entity.GetWebAvatarUrl()
}

func buildUserCard(profile UserPublicProfile) view.UserCard {
	user := profile.User
	stats := profile.Stats
	lastActiveTime := effectiveLastActiveTime(user.Id, stats.LastActiveTime)
	return view.UserCard{
		Decoration:        decorationservice.Effective(context.Background(), user.Id),
		UserId:            user.Id,
		Username:          user.Username,
		Nickname:          user.Nickname,
		AvatarUrl:         user.webAvatarURL(),
		ProfileCoverUrl:   user.ProfileCoverUrl,
		Bio:               user.Bio,
		Signature:         user.Signature,
		WebsiteName:       user.WebsiteName,
		Website:           user.Website,
		Prestige:          economyconfig.LegacyPrestige(user.Prestige),
		ExternalInfo:      user.ExternalInformation,
		IsAdmin:           userIsAdmin(user.RoleId),
		TopicCount:        stats.TopicCount,
		ReplyCount:        stats.ReplyCount,
		LikeReceivedCount: stats.LikeReceivedCount,
		LikeGivenCount:    stats.LikeGivenCount,
		FollowerCount:     stats.FollowerCount,
		FollowingCount:    stats.FollowingCount,
		CollectionCount:   stats.CollectionCount,
		IsOnline:          time.Since(lastActiveTime) < userOnlineWindow,
		Badges:            cloneUserBadges(profile.Badges),
		DisplayBadges:     cloneUserBadges(profile.DisplayBadges),
		WornBadge:         cloneUserBadgePtr(profile.WornBadge),
		LastActiveTime:    lastActiveTime,
		CreatedAt:         user.CreatedAt,
	}
}

func userIsAdmin(roleID uint64) bool {
	return roleID > 0 && permission.CheckRole(roleID, permission.Admin)
}

func cloneUserBadges(items []badgeservice.UserBadge) []badgeservice.UserBadge {
	if len(items) == 0 {
		return []badgeservice.UserBadge{}
	}
	result := make([]badgeservice.UserBadge, len(items))
	copy(result, items)
	return result
}

func SetWornBadge(userID uint64, badgeCode string) bool {
	if userID == 0 {
		return false
	}
	if badgeCode != "" && badgeservice.GetWornBadge(userID, badgeCode) == nil {
		return false
	}
	if err := users.UpdateWornBadgeCode(userID, badgeCode); err != nil {
		return false
	}
	userInfoCache.UpdateIfPresent(userInfoKey(userID), func(user UserInfo) UserInfo {
		user.WornBadgeCode = badgeCode
		return user
	}, userInfoTTL)
	InvalidateUserPublicProfileCache(userID)
	return true
}

func cloneUserBadgePtr(item *badgeservice.UserBadge) *badgeservice.UserBadge {
	if item == nil {
		return nil
	}
	clone := *item
	return &clone
}

func userInfoKey(userID uint64) string {
	return "user:info:" + strconv.FormatUint(userID, 10)
}

func userPublicProfileKey(userID uint64) string {
	return "user:public-profile:" + strconv.FormatUint(userID, 10)
}
