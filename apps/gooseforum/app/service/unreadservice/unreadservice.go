package unreadservice

import (
	"strconv"
	"time"

	db "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/localcache"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/cacheconfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/chat/imUserChatConfigs"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/eventNotification"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
)

const statusTTL = 2 * time.Minute

var statusCache = localcache.Cache[Status]{ReplicaSensitive: true, MaxEntries: cacheconfig.Current().UnreadStatus}

type Status struct {
	*inboxmail.MailboxSignals
	Notifications          bool   `json:"notifications"`
	Messages               bool   `json:"messages"`
	LatestNotificationType string `json:"latestNotificationType,omitempty"`
	// LatestUnreadId 最新一条未读通知的 id：新通知使其前移、已读清零后置 0。
	// 它是单调信号——轮询型浏览器通知据此识别「未读期间又来了一条新的」，
	// 而不是只看「无未读→有未读」布尔翻转（issue #444 review）。
	LatestUnreadId uint64 `json:"latestUnreadId,omitempty"`
	// Unknown counts are omitted, never replaced by an invented zero or one.
	NotificationCount *int64   `json:"notificationCount,omitempty"`
	MessageCount      *int64   `json:"messageCount,omitempty"`
	BadgeStyle        string   `json:"badgeStyle"`
	BadgeCategories   []string `json:"badgeCategories"`
}

func GetStatus(userID uint64) Status {
	if userID == 0 {
		return Status{BadgeStyle: users.UnreadBadgeNumber, BadgeCategories: users.DefaultUnreadBadgeCategories()}
	}
	status := statusCache.GetOrLoad(cacheKey(userID), func() (Status, error) {
		return loadStatus(userID), nil
	}, statusTTL)
	// Delivery, claim and expiry changes may happen on any replica. Combine
	// current SQL facts with a copy of the cached notification/chat status.
	if signals, err := inboxmail.Signals(db.Connect(), userID, time.Now()); err == nil {
		status.MailboxSignals = &signals
	}
	return status
}

func Invalidate(userID uint64) {
	if userID == 0 {
		return
	}
	statusCache.Delete(cacheKey(userID))
}

func loadStatus(userID uint64) Status {
	latest := eventNotification.GetLastUnread(userID)
	status := Status{
		Notifications:          latest.Id != 0,
		LatestNotificationType: latest.EventType,
		LatestUnreadId:         latest.Id,
		BadgeStyle:             users.UnreadBadgeNumber,
		BadgeCategories:        users.DefaultUnreadBadgeCategories(),
	}
	if prefs, err := GetPreferences(userID); err == nil {
		status.BadgeStyle = prefs.BadgeStyle
		status.BadgeCategories = prefs.BadgeCategories
		if count, err := eventNotification.GetUnreadBadgeCount(userID, prefs.BadgeCategories); err == nil {
			status.NotificationCount = &count
			status.Notifications = count > 0
		}
	}
	if count, err := imUserChatConfigs.TotalUnread(userID); err == nil {
		status.MessageCount = &count
		status.Messages = count > 0
	} else {
		status.Messages = imUserChatConfigs.HasUnread(userID)
	}
	return status
}

func cacheKey(userID uint64) string {
	return "user:unread:status:" + strconv.FormatUint(userID, 10)
}
