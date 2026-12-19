package forum

import (
	"strings"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/i18n"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/markdown2html"
)

// Only visible, already-authorized fields. The full payload remains the
// source for Vue, including impression tracking and per-viewer actions.
type initialHomeTopic struct {
	Label, Excerpt, URL, Activity string
	Replies, Views                uint64
	Pinned                        bool
}

// Match the SPA's relative time windows. Older dates keep the offset of
// the published timestamp until the browser can apply its own time zone.
func initialHomeActivity(lang, value string, now time.Time) string {
	updated, err := time.Parse(time.RFC3339, value)
	if err != nil {
		return ""
	}
	age := now.Sub(updated)
	switch {
	case age < time.Minute:
		return i18n.T(lang, "time.justNow")
	case age < time.Hour:
		minutes := int(age / time.Minute)
		if minutes == 1 {
			return i18n.T(lang, "time.oneMinuteAgo")
		}
		return i18n.T(lang, "time.minuteAgo", "count", minutes)
	case age < 24*time.Hour:
		hours := int(age / time.Hour)
		if hours == 1 {
			return i18n.T(lang, "time.oneHourAgo")
		}
		return i18n.T(lang, "time.hourAgo", "count", hours)
	case age < 48*time.Hour:
		return i18n.T(lang, "time.oneDayAgo")
	case age < 7*24*time.Hour:
		return i18n.T(lang, "time.dayAgo", "count", int(age/(24*time.Hour)))
	default:
		return updated.Format(time.DateOnly)
	}
}

func initialHomeTopics(lang, sort string, topics []TopicPayload) []initialHomeTopic {
	const limit = 12
	now := time.Now()
	rows := make([]initialHomeTopic, 0, min(limit, len(topics)))
	add := func(topic TopicPayload, pinned bool) {
		// Do not resolve stickers or fetch images again for transient HTML.
		text := joinStickerLabel(markdown2html.SplitStickerTokens(topic.Description), nil)
		label := strings.TrimSpace(topic.Title)
		if label == "" {
			label, text = text, ""
		}
		if label == "" {
			label = topicListLabel("", "")
		}
		rows = append(rows, initialHomeTopic{
			Label: label, Excerpt: text, URL: topic.URL,
			Activity: initialHomeActivity(lang, topic.LastUpdateTime, now),
			Replies:  topic.ReplyCount, Views: topic.ViewCount, Pinned: pinned,
		})
	}
	// Match TopicList's collapsed pin strip, without changing the feed order.
	compact := sort == "" || sort == "latest"
	if compact {
		for _, topic := range topics {
			if topic.PinWeight > 0 {
				add(topic, true)
				break
			}
		}
	}
	for _, topic := range topics {
		if compact && topic.PinWeight > 0 {
			continue
		}
		add(topic, false)
		if len(rows) == limit {
			break
		}
	}
	return rows
}
