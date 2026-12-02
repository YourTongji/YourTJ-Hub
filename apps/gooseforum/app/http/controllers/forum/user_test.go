package forum

import (
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/postUserAction"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/posts"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userActivities"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/gin-gonic/gin"
)

func TestResolveUserProfileSection(t *testing.T) {
	tests := []struct {
		name string
		raw  string
		want string
	}{
		{name: "default summary", raw: "", want: userProfileSectionSummary},
		{name: "activity", raw: "activity", want: userProfileSectionActivity},
		{name: "badges", raw: "badges", want: userProfileSectionBadges},
		{name: "following", raw: "following", want: userProfileSectionFollowing},
		{name: "followers", raw: "followers", want: userProfileSectionFollowers},
		{name: "unknown falls back", raw: "topics", want: userProfileSectionSummary},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := resolveUserProfileSection(tt.raw); got != tt.want {
				t.Fatalf("resolveUserProfileSection(%q) = %q, want %q", tt.raw, got, tt.want)
			}
		})
	}
}

func TestResolveUserProfileActivitySection(t *testing.T) {
	tests := []struct {
		name string
		raw  string
		want string
	}{
		{name: "default timeline", raw: "", want: userProfileActivityTimeline},
		{name: "topics", raw: "topics", want: userProfileActivityTopics},
		{name: "replies", raw: "replies", want: userProfileActivityReplies},
		{name: "likes", raw: "likes", want: userProfileActivityLikes},
		{name: "following", raw: "following", want: userProfileActivityFollowing},
		{name: "followers", raw: "followers", want: userProfileActivityFollowers},
		{name: "unknown falls back", raw: "mentions", want: userProfileActivityTimeline},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := resolveUserProfileActivitySection(tt.raw); got != tt.want {
				t.Fatalf("resolveUserProfileActivitySection(%q) = %q, want %q", tt.raw, got, tt.want)
			}
		})
	}
}

func TestUserActivityURLForCommentUsesPostTopic(t *testing.T) {
	activity := &userActivities.Entity{
		Action:      int(userActivities.ActionComment),
		SubjectType: userActivities.SubjectPost,
		SubjectId:   456,
	}
	postByID := map[uint64]*posts.Entity{
		456: {Id: 456, TopicId: 123},
	}

	if got := userActivityURL(activity, postByID); got != "/p/post/123#post-456" {
		t.Fatalf("userActivityURL() = %q, want %q", got, "/p/post/123#post-456")
	}
}

func TestUserActivityURLForCommentPreservesFloor(t *testing.T) {
	activity := &userActivities.Entity{Action: int(userActivities.ActionComment), SubjectType: userActivities.SubjectPost, SubjectId: 456}
	if got := userActivityURL(activity, map[uint64]*posts.Entity{456: {Id: 456, TopicId: 123, PostNo: 7}}); got != "/p/post/123/7#post-456" {
		t.Fatalf("activity lost floor: %s", got)
	}
}

func TestUserActivityURLForTopicUsesSubjectID(t *testing.T) {
	activity := &userActivities.Entity{
		Action:      int(userActivities.ActionPost),
		SubjectType: userActivities.SubjectTopic,
		SubjectId:   123,
	}

	if got := userActivityURL(activity, nil); got != "/p/post/123" {
		t.Fatalf("userActivityURL() = %q, want %q", got, "/p/post/123")
	}
}

func TestBuildUserActivityTopicCursorURL(t *testing.T) {
	if got := buildUserActivityTopicCursorURL(123, 456); got != "/u/123/activity/topics?cursor=456" {
		t.Fatalf("buildUserActivityTopicCursorURL() = %q", got)
	}
}

func TestBuildUserActivityTimelineCursorURL(t *testing.T) {
	if got := buildUserActivityTimelineCursorURL(123, 456); got != "/u/123/activity?cursor=456" {
		t.Fatalf("buildUserActivityTimelineCursorURL() = %q", got)
	}
}

func TestBuildUserActivityLikeCursorURL(t *testing.T) {
	if got := buildUserActivityLikeCursorURL(123, "456"); got != "/u/123/activity/likes?cursor=456" {
		t.Fatalf("buildUserActivityLikeCursorURL() = %q", got)
	}
}

func TestBuildUserConnectionPagination(t *testing.T) {
	got := buildUserConnectionPagination(123, userProfileSectionFollowing, 2, true)
	if got.Page != 2 || got.NextPage != 3 || !got.HasNext || got.NextURL != "/u/123/following?page=3" {
		t.Fatalf("buildUserConnectionPagination() = %+v", got)
	}

	got = buildUserConnectionPagination(123, userProfileSectionFollowers, 3, false)
	if got.Page != 3 || got.NextPage != 0 || got.HasNext || got.NextURL != "" {
		t.Fatalf("buildUserConnectionPagination() without next = %+v", got)
	}
}

func TestBuildUserProfileActivityTabsExcludeConnections(t *testing.T) {
	tabs := buildUserProfileActivityTabs(123, userProfileSectionActivity, userProfileActivityTimeline)
	for _, tab := range tabs {
		if isUserConnectionSection(tab.Key) {
			t.Fatalf("activity tab %q should use a standalone section", tab.Key)
		}
	}
}

func TestBuildUserActivityReplyCursorURL(t *testing.T) {
	if got := buildUserActivityReplyCursorURL(123, 456); got != "/u/123/activity/replies?cursor=456" {
		t.Fatalf("buildUserActivityReplyCursorURL() = %q", got)
	}
	if got := buildUserActivityReplyCursorURL(123, 0); got != "" {
		t.Fatalf("buildUserActivityReplyCursorURL(zero) = %q", got)
	}
}

func TestBuildUserProfileRepliesIncludesParentContextAndFiltersPrivate(t *testing.T) {
	db := dbconnect.Connect()
	if err := db.AutoMigrate(&users.EntityComplete{}, &topics.Entity{}, &posts.Entity{}, &postUserAction.Entity{}, &users.PrivacySettingsEntity{}); err != nil {
		t.Fatal(err)
	}
	const (
		ownerID       = uint64(981101)
		topicAuthorID = uint64(981102)
		peerID        = uint64(981103)
		viewerID      = uint64(981104)
		topicID       = uint64(981201)
		firstPostID   = uint64(981301)
		peerPostID    = uint64(981302)
		replyToOpID   = uint64(981303)
		replyToPeerID = uint64(981304)
		anonReplyID   = uint64(981305)
		personaRepID  = uint64(981306)
		pendingRepID  = uint64(981307)
	)
	now := time.Now().UTC().Truncate(time.Second)
	owner := users.EntityComplete{Id: ownerID, Username: "reply_owner", Nickname: "Owner"}
	topicAuthor := users.EntityComplete{Id: topicAuthorID, Username: "op_author", Nickname: "Topic OP"}
	peer := users.EntityComplete{Id: peerID, Username: "peer_user", Nickname: "Peer"}
	viewer := users.EntityComplete{Id: viewerID, Username: "reply_viewer", Nickname: "Viewer"}
	topic := topics.Entity{
		Id:               topicID,
		Title:            "Campus Coffee Guide",
		Excerpt:          "Best places to get espresso near Siping",
		UserId:           topicAuthorID,
		Status:           1,
		ProcessStatus:    topics.ProcessStatusNormal,
		VisibilityStatus: topics.VisibilityActive,
		FirstPostId:      firstPostID,
		ReplyCount:       5,
		ViewCount:        120,
		CreatedAt:        now.Add(-2 * time.Hour),
	}
	rows := []any{
		&owner,
		&topicAuthor,
		&peer,
		&viewer,
		&topic,
		&posts.Entity{Id: firstPostID, TopicId: topicID, PostNo: 1, UserId: topicAuthorID, Content: "Opening post", CreatedAt: now.Add(-2 * time.Hour)},
		&posts.Entity{Id: peerPostID, TopicId: topicID, PostNo: 2, UserId: peerID, Content: "Try the library cafe!", CreatedAt: now.Add(-1 * time.Hour)},
		&posts.Entity{Id: replyToOpID, TopicId: topicID, PostNo: 3, UserId: ownerID, Content: "Love the south gate shop", CreatedAt: now.Add(-30 * time.Minute)},
		&posts.Entity{Id: replyToPeerID, TopicId: topicID, PostNo: 4, UserId: ownerID, ReplyToPostId: peerPostID, Content: "Totally agree on the library cafe", CreatedAt: now.Add(-10 * time.Minute)},
		&posts.Entity{Id: anonReplyID, TopicId: topicID, PostNo: 5, UserId: ownerID, IsAnonymous: true, Content: "Secret anon reply", CreatedAt: now.Add(-5 * time.Minute)},
		&posts.Entity{Id: personaRepID, TopicId: topicID, PostNo: 6, UserId: ownerID, PersonaUID: "p_hidden", Content: "Persona reply", CreatedAt: now.Add(-4 * time.Minute)},
		&posts.Entity{Id: pendingRepID, TopicId: topicID, PostNo: 7, UserId: ownerID, ProcessStatus: posts.ProcessStatusPending, Content: "Pending reply", CreatedAt: now.Add(-3 * time.Minute)},
	}
	for _, row := range rows {
		if err := db.Create(row).Error; err != nil {
			t.Fatal(err)
		}
		t.Cleanup(func() { db.Unscoped().Delete(row) })
	}
	t.Cleanup(func() {
		db.Where("user_id IN ?", []uint64{ownerID, viewerID}).Delete(&postUserAction.Entity{})
		db.Where("user_id = ?", ownerID).Delete(&users.PrivacySettingsEntity{})
	})

	postUserAction.SetLiked(viewerID, replyToPeerID, true)
	postUserAction.SetBookmarked(viewerID, replyToOpID, true)

	c, _ := gin.CreateTestContext(httptest.NewRecorder())
	c.Request = httptest.NewRequest(http.MethodGet, "/u/981101/activity/replies", nil)
	c.Set("userId", viewerID)

	props := buildUserProfileProps(c, owner, userProfileSectionActivity, userProfileActivityReplies)
	if props.ActivityTab != userProfileActivityReplies {
		t.Fatalf("activityTab = %q, want %q", props.ActivityTab, userProfileActivityReplies)
	}
	if len(props.Replies) != 2 {
		t.Fatalf("len(replies) = %d, want 2 (anon/persona/pending filtered); got %+v", len(props.Replies), props.Replies)
	}

	// Newest first: replyToPeerID (id 981304), then replyToOpID (id 981303).
	first := props.Replies[0]
	if first.ID != replyToPeerID || first.TopicTitle != "Campus Coffee Guide" || first.ParentPostNo != 2 {
		t.Fatalf("first reply = %+v", first)
	}
	if first.ParentAuthor == nil || first.ParentAuthor.Username != "peer_user" {
		t.Fatalf("first parentAuthor = %+v, want peer_user", first.ParentAuthor)
	}
	if first.ParentExcerpt != "Try the library cafe!" {
		t.Fatalf("first parentExcerpt = %q", first.ParentExcerpt)
	}
	if first.Liked == nil || !*first.Liked || first.Bookmarked == nil || *first.Bookmarked || first.LikeCount == nil || *first.LikeCount != 1 {
		t.Fatalf("first interaction state = liked:%v bookmarked:%v likeCount:%v", first.Liked, first.Bookmarked, first.LikeCount)
	}

	second := props.Replies[1]
	if second.ID != replyToOpID || second.ParentPostNo != 1 {
		t.Fatalf("second reply = %+v", second)
	}
	if second.ParentAuthor == nil || second.ParentAuthor.Username != "op_author" {
		t.Fatalf("second parentAuthor = %+v, want op_author", second.ParentAuthor)
	}
	if second.ParentExcerpt != "Best places to get espresso near Siping" {
		t.Fatalf("second parentExcerpt = %q", second.ParentExcerpt)
	}
	if second.Bookmarked == nil || !*second.Bookmarked {
		t.Fatalf("second bookmarked = %v, want true", second.Bookmarked)
	}

	// Privacy gate: private profileActivity hides replies from non-owner viewers.
	if err := db.Create(&users.PrivacySettingsEntity{UserID: ownerID, ProfileActivity: users.AudienceSelf}).Error; err != nil {
		t.Fatal(err)
	}
	hiddenProps := buildUserProfileProps(c, owner, userProfileSectionActivity, userProfileActivityReplies)
	if len(hiddenProps.Replies) != 0 {
		t.Fatalf("hidden profileActivity leaked %d replies", len(hiddenProps.Replies))
	}
}
