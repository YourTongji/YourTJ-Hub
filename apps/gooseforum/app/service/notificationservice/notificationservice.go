package notificationservice

import (
	"context"
	"fmt"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/markdown2html"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/eventNotification"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/posts"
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
	Posts    map[uint64]*posts.Entity                          `json:"-"`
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
	var postIDs, topicIDs, wikiIDs []uint64
	for _, n := range rows {
		if n == nil {
			continue
		}
		page.Items = append(page.Items, n)
		p := &n.Payload
		if eventNotification.IsPostInteraction(n.EventType) && p.PostId != 0 {
			postIDs = append(postIDs, p.PostId)
		}
		if p.TopicId != 0 {
			if n.EventType == eventNotification.EventTypeWikiUpdated {
				wikiIDs = append(wikiIDs, p.TopicId)
			} else {
				topicIDs = append(topicIDs, p.TopicId)
			}
		}
	}
	wikiSources, err := topics.GetWikiNotificationSources(wikiIDs)
	if err != nil {
		return Page{}, fmt.Errorf("load wiki notification sources: %w", err)
	}
	topicMap, err := topics.GetPublishedMapByIds(topicIDs)
	if err != nil {
		return Page{}, fmt.Errorf("load notification topic titles: %w", err)
	}
	page.Topics = topicMap
	ctx := context.Background()
	page.Posts, err = posts.GetMapByIdsWithError(ctx, postIDs)
	if err != nil {
		return Page{}, fmt.Errorf("load notification posts: %w", err)
	}
	var userIDs []uint64
	var uids []string
	for _, n := range page.Items {
		p := &n.Payload
		if eventNotification.IsPostInteraction(n.EventType) {
			page.checkInteraction(n)
		} else if n.PrivateActorID != 0 || p.ActorPersonaUID != "" {
			p.ClearActor()
		}
		if p.ActorPersonaUID != "" {
			uids = append(uids, p.ActorPersonaUID)
		} else if p.ActorId != 0 {
			userIDs = append(userIDs, p.ActorId)
		}
	}
	page.Authors, err = users.GetMapByIdsWithError(ctx, userIDs)
	if err != nil {
		return Page{}, fmt.Errorf("load notification authors: %w", err)
	}
	page.Personas = anonymousidentityservice.Lookup(uids)
	for _, n := range page.Items {
		p := &n.Payload
		if p.ActorPersonaUID != "" {
			public := page.Personas[p.ActorPersonaUID]
			p.ActorId, p.ActorName, p.Extra.ProfileURL = 0, public.Name, public.ProfileURL
		} else if user := page.Authors[p.ActorId]; user != nil {
			p.ActorName = user.Username
			p.Extra.FollowerName = ""
		} else if p.ActorId != 0 || n.EventType == eventNotification.EventTypeFollow {
			p.ClearActor()
			if n.EventType == eventNotification.EventTypeFollow {
				p.ClearTopicSnapshot()
			}
			p.ActorName = "已注销用户"
		}
		// Review subjects describe the reviewed version, not the live topic.
		switch n.EventType {
		case eventNotification.EventTypeWikiUpdated:
			source := wikiSources[p.TopicId]
			p.SetWikiSource(source.ID, source.Title, source.Path)
			continue
		case eventNotification.EventTypeReviewPending, eventNotification.EventTypeReviewApproved, eventNotification.EventTypeReviewRejected:
			continue
		}
		if topic, ok := page.Topics[p.TopicId]; ok {
			p.TopicTitle = topic.Title
		} else if p.TopicId != 0 && n.EventType != eventNotification.EventTypeSystem {
			// Missing and non-public topics must never fall back to an old snapshot.
			p.ClearTopicSnapshot()
		}
	}
	return page, nil
}

// ContentUnavailable is derived at read time, independent of the read flag.
func (page Page) ContentUnavailable(n *eventNotification.Entity) bool {
	if n.EventType == eventNotification.EventTypeWikiUpdated {
		return n.Payload.TopicId == 0
	}
	if !eventNotification.IsPostInteraction(n.EventType) {
		return false
	}
	p := n.Payload
	if _, ok := page.Topics[p.TopicId]; !ok && p.TopicId != 0 {
		return true
	}
	if p.PostId == 0 {
		return !n.IsReaction() || p.PostNo != 0 || p.TopicId == 0
	}
	post := page.Posts[p.PostId]
	return !post.PublicForPreview() || post.TopicId != p.TopicId
}

func (page Page) checkInteraction(n *eventNotification.Entity) {
	p := &n.Payload
	p.ClearTopicSnapshot()
	if page.ContentUnavailable(n) {
		p.ClearActor()
		p.ActorPersonaUID = ""
		return
	}
	if p.PostId == 0 {
		n.ProjectActor(false, page.Topics[p.TopicId].PersonaUID)
		return
	}
	post := page.Posts[p.PostId]
	n.ProjectActor(post.IsAnonymous, post.PersonaUID)
	if p.TopicId != 0 {
		p.Content = markdown2html.ExtractPreview(post.Content, 64)
		p.TemplateParams.Preview = p.Content
	}
}
