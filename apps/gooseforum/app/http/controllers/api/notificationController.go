package api

import (
	"errors"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/component"
	forumcontroller "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/forum"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/eventNotification"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/moderationservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/notificationservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/pushpolicy"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/realtimeservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/unreadservice"
)

// GetUnreadCountReq 获取未读数量请求
type GetUnreadCountReq struct{}

func GetUnreadStatus(req component.BetterRequest[GetUnreadCountReq]) component.Response {
	status := unreadservice.GetStatus(req.UserId)
	result := component.DataMap{
		"notifications":          status.Notifications,
		"messages":               status.Messages,
		"moderationReports":      moderationservice.HasOpenReports(req.UserId),
		"latestNotificationType": status.LatestNotificationType,
		"latestUnreadId":         status.LatestUnreadId,
		"badgeStyle":             status.BadgeStyle,
		"badgeCategories":        status.BadgeCategories,
	}
	if status.MailboxSignals != nil {
		result["inboxMail"] = status.InboxMail
		result["unreadCount"] = status.UnreadCount
		result["claimable"] = status.Claimable
	}
	if status.NotificationCount != nil {
		result["notificationCount"] = *status.NotificationCount
	}
	if status.MessageCount != nil {
		result["messageCount"] = *status.MessageCount
	}
	return component.SuccessResponse(result)
}

func GetNotificationPreferences(req component.BetterRequest[GetUnreadCountReq]) component.Response {
	prefs, err := unreadservice.GetPreferences(req.UserId)
	if err != nil {
		return component.FailResponseCode(component.MessageOperationFailed, nil)
	}
	return component.SuccessResponse(prefs)
}

type NotificationPreferencesUpdate struct {
	BadgeStyle      *string   `json:"badgeStyle"`
	BadgeCategories *[]string `json:"badgeCategories"`
}

func UpdateNotificationPreferences(req component.BetterRequest[NotificationPreferencesUpdate]) component.Response {
	prefs, err := unreadservice.UpdatePreferences(req.UserId, req.Params.BadgeStyle, req.Params.BadgeCategories)
	if errors.Is(err, users.ErrUnreadBadgeStyle) || errors.Is(err, users.ErrUnreadBadgeCategories) {
		return component.FailResponseCode(component.MessageRequestInvalidParams, nil)
	}
	if err != nil {
		return component.FailResponseCode(component.MessageOperationFailed, nil)
	}
	return component.SuccessResponse(prefs)
}

type NotificationListReq struct {
	Category string `form:"category"`
	Filter   string `form:"filter"`
	Cursor   uint64 `form:"cursor"`
	Limit    int    `form:"limit"`
}

type NotificationListResp struct {
	Items       []forumcontroller.NotificationPayload `json:"items"`
	NextCursor  uint64                                `json:"nextCursor"`
	HasNext     bool                                  `json:"hasNext"`
	UnreadCount int64                                 `json:"unreadCount"`
}

func NotificationList(req component.BetterRequest[NotificationListReq]) component.Response {
	if !eventNotification.ValidCategory(req.Params.Category) {
		return component.FailResponseCode(component.MessageRequestInvalidParams, nil)
	}
	unreadOnly := false
	switch req.Params.Filter {
	case "", "all":
	case "delivery":
		return browserDelivery(req)
	case "unread":
		unreadOnly = true
	default:
		return component.FailResponseCode(component.MessageRequestInvalidParams, nil)
	}

	notifications, nextCursor, hasNext, err := notificationservice.GetNotificationCursorList(
		req.UserId,
		req.Params.Limit,
		req.Params.Cursor,
		unreadOnly,
		req.Params.Category,
	)
	if err != nil {
		return component.FailResponseCode(component.MessageRequestParseFailed, component.MessageParams{"error": err.Error()})
	}

	unreadCount, _ := eventNotification.GetUnreadCount(req.UserId)
	return component.SuccessResponse(NotificationListResp{
		Items:       forumcontroller.BuildNotificationPayloads(notifications),
		NextCursor:  nextCursor,
		HasNext:     hasNext,
		UnreadCount: unreadCount,
	})
}

// MarkAsReadReq 标记通知已读请求
type MarkAsReadReq struct {
	NotificationId uint64 `json:"notificationId" validate:"required"`
}

// MarkAsRead 标记通知为已读
func MarkAsRead(req component.BetterRequest[MarkAsReadReq]) component.Response {
	err := eventNotification.MarkAsRead(req.Params.NotificationId, req.UserId)
	if err != nil {
		return component.FailResponseCode(component.MessageNotificationMarkReadFailed, nil)
	}
	unreadservice.Invalidate(req.UserId)
	realtimeservice.PublishNotificationsChanged(req.UserId, "read")

	return component.SuccessResponseCode("标记已读成功", component.MessageNotificationMarkReadSuccess, nil)
}

// MarkAllAsReadReq 标记所有通知已读请求
type MarkAllAsReadReq struct{}

// MarkAllAsRead 标记所有通知为已读
func MarkAllAsRead(req component.BetterRequest[MarkAllAsReadReq]) component.Response {
	err := eventNotification.MarkAllAsRead(req.UserId)
	if err != nil {
		return component.FailResponseCode(component.MessageNotificationMarkAllFailed, nil)
	}
	unreadservice.Invalidate(req.UserId)
	realtimeservice.PublishNotificationsChanged(req.UserId, "read-all")

	return component.SuccessResponseCode("标记全部已读成功", component.MessageNotificationMarkAllSuccess, nil)
}

// Browser polling must check the same exact source as queued delivery. A
// denied or missing source never falls through to an older inbox item.
func browserDelivery(req component.BetterRequest[NotificationListReq]) component.Response {
	q := req.Params
	if q.Cursor <= 1 || q.Limit != 1 || (q.Category != "" && q.Category != "all") {
		return component.FailResponseCode(component.MessageRequestInvalidParams, nil)
	}
	n, _, err := pushpolicy.Resolve(pushpolicy.Task{UserId: req.UserId, NotificationId: q.Cursor - 1})
	if err != nil {
		return component.FailResponseCode(component.MessageOperationFailed, nil)
	}
	resp := NotificationListResp{Items: []forumcontroller.NotificationPayload{}}
	if n.Id != 0 {
		page, err := notificationservice.HydrateNotifications([]*eventNotification.Entity{&n})
		if err != nil {
			return component.FailResponseCode(component.MessageOperationFailed, nil)
		}
		if !page.ContentUnavailable(&n) {
			resp.Items = append(resp.Items, forumcontroller.BuildBrowserNotification(n, page.Personas))
		}
	}
	resp.UnreadCount, _ = eventNotification.GetUnreadCount(req.UserId)
	return component.SuccessResponse(resp)
}
