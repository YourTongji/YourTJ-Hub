package notificationservice

import (
	"fmt"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/eventNotification"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/anonymousidentityservice"
)

const (
	DefaultNotificationPageSize = 20
	MaxNotificationPageSize     = 50
)

// Page keeps batch lookups local to one request. Only the rendered items go on the wire.
type Page struct {
	Items    []*eventNotification.Entity                       `json:"-"`
	Authors  map[uint64]*users.EntityComplete                  `json:"-"`
	Personas map[string]anonymousidentityservice.PublicPersona `json:"-"`
	Topics   map[uint64]topics.Entity                          `json:"-"`
}

func GetNotificationCursorList(userId uint64, pageSize int, cursor uint64, unreadOnly bool, category ...string) (Page, uint64, bool, error) {
	pageSize = normalizePageSize(pageSize)
	notifications, err := eventNotification.QueryByUserId(userId, pageSize+1, cursor, unreadOnly, category...)
	if err != nil {
		return Page{}, 0, false, err
	}

	hasNext := len(notifications) > pageSize
	if hasNext {
		notifications = notifications[:pageSize]
	}
	page, err := HydrateNotifications(notifications)
	if err != nil {
		return Page{}, 0, false, err
	}

	nextCursor := uint64(0)
	if hasNext && len(notifications) > 0 {
		nextCursor = notifications[len(notifications)-1].Id
	}
	return page, nextCursor, hasNext, nil
}

func normalizePageSize(pageSize int) int {
	if pageSize <= 0 {
		return DefaultNotificationPageSize
	}
	if pageSize > MaxNotificationPageSize {
		return MaxNotificationPageSize
	}
	return pageSize
}

// HydrateNotifications refreshes the public actor and subject without per-item queries.
func HydrateNotifications(rows []*eventNotification.Entity) (Page, error) {
	page := Page{Items: make([]*eventNotification.Entity, 0, len(rows))}
	var userIDs, topicIDs []uint64
	var uids []string
	for _, n := range rows {
		if n == nil {
			continue
		}
		page.Items = append(page.Items, n)
		p := &n.Payload
		if p.ActorPersonaUID != "" {
			uids = append(uids, p.ActorPersonaUID)
		} else if p.ActorId != 0 {
			userIDs = append(userIDs, p.ActorId)
		}
		if p.TopicId != 0 {
			topicIDs = append(topicIDs, p.TopicId)
		}
	}
	topicMap, err := topics.GetPublishedMapByIds(topicIDs)
	if err != nil {
		return Page{}, fmt.Errorf("load notification topic titles: %w", err)
	}
	page.Topics = topicMap
	page.Authors = users.GetMapByIds(userIDs)
	page.Personas = anonymousidentityservice.Lookup(uids)
	for _, n := range page.Items {
		p := &n.Payload
		if p.ActorPersonaUID != "" {
			public := page.Personas[p.ActorPersonaUID]
			p.ActorId, p.ActorName, p.Extra.ProfileURL = 0, public.Name, public.ProfileURL
		} else if user := page.Authors[p.ActorId]; user != nil {
			p.ActorName = user.Username
		}
		// Review subjects describe the reviewed version, not the live topic.
		switch n.EventType {
		case eventNotification.EventTypeReviewPending, eventNotification.EventTypeReviewApproved, eventNotification.EventTypeReviewRejected:
			continue
		}
		if topic, ok := page.Topics[p.TopicId]; ok {
			p.TopicTitle = topic.Title
		} else if p.TopicId != 0 && n.EventType != eventNotification.EventTypeSystem && n.EventType != eventNotification.EventTypeWikiUpdated {
			// Missing and non-public topics must never fall back to an old snapshot.
			p.ClearTopicSnapshot()
		}
	}
	return page, nil
}
