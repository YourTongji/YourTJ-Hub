package forum

import (
	"strings"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/markdown2html"
)

// Only visible, already-authorized fields. The full payload remains the
// source for Vue, including impression tracking and per-viewer actions.
type initialHomeTopic struct {
	Label, Excerpt, URL, Activity string
	Replies, Views                uint64
	Pinned                        bool
}

func initialHomeTopics(sort string, topics []TopicPayload) []initialHomeTopic {
	const limit = 12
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
			Label: label, Excerpt: text, URL: topic.URL, Activity: topic.ActivityText,
			Replies: topic.ReplyCount, Views: topic.ViewCount, Pinned: pinned,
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
