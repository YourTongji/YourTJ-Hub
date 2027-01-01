package routes

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"strconv"
	"strings"
	"testing"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/ratelimit"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/api"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/forum"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/middleware"
	identity "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/anonymousIdentity"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/eventNotification"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/posts"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topicUserAction"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/contentdeleteservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/notificationservice"
	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

func setupRepostQuoteTest(t *testing.T) (*gorm.DB, *gin.Engine) {
	t.Helper()
	conn, router := setupForumInteractionContractTest(t)
	if err := ensureContractTables(conn,
		&eventNotification.Entity{},
		&identity.Persona{},
		&users.PrivacySettingsEntity{},
		&users.BlockEntity{},
	); err != nil {
		t.Fatalf("migrate repost/quote tables: %v", err)
	}
	view := router.Group("")
	view.Use(middleware.JWTAuth)
	view.GET("/", forum.Home)
	view.GET("/p/post/:id", forum.TopicDetail)
	view.GET("/publish", middleware.CheckLogin, forum.Publish)
	view.GET("/u/:userId", forum.UserProfile)
	view.GET("/u/:userId/:section", forum.UserProfile)
	view.GET("/u/:userId/:section/:subsection", forum.UserProfile)

	loginAPI := router.Group("/api/forum", middleware.JWTAuthCheck)
	loginAPI.POST("/moderation/topic-status", middleware.CheckWritableAccount, UpButterReq(forum.UpdateModerationTopicStatus))
	return conn, router
}

func servePageJSON(router *gin.Engine, path string, token string) *httptest.ResponseRecorder {
	req := httptest.NewRequest(http.MethodGet, path, nil)
	req.Header.Set("X-Goose-Page", "true")
	if token != "" {
		req.Header.Set("Authorization", "Bearer "+token)
	}
	rec := httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	return rec
}

func decodeRepostResult(t *testing.T, rec *httptest.ResponseRecorder) api.RepostTopicResult {
	t.Helper()
	env := decodeContractEnvelope(t, rec)
	if env.Code != 0 {
		t.Fatalf("unexpected failure envelope: code=%d messageCode=%q body=%s", env.Code, env.MessageCode, rec.Body.String())
	}
	raw, err := json.Marshal(env.Result)
	if err != nil {
		t.Fatalf("marshal result: %v", err)
	}
	var res api.RepostTopicResult
	if err := json.Unmarshal(raw, &res); err != nil {
		t.Fatalf("unmarshal repost result: %v (raw=%s)", err, string(raw))
	}
	return res
}

func TestRepostToggleIdempotencyWikiRejectAndHiddenUndo(t *testing.T) {
	conn, router := setupRepostQuoteTest(t)
	author := createHTTPContractUser(t, conn, contractTestID())
	viewer := createHTTPContractUser(t, conn, contractTestID())
	other := createHTTPContractUser(t, conn, contractTestID())

	base := contractTestID()
	topicID, firstPostID := base, base+1
	createContractPublishedTopic(t, conn, topicID, firstPostID, author.Id)

	// 1. Repost + idempotent repeat repost
	token := contractSessionToken(t, viewer)
	rec := serveJSON(router, "/api/forum/topics/repost", fmt.Sprintf(`{"topicId":%d,"action":1}`, topicID), token)
	res := decodeRepostResult(t, rec)
	if !res.Reposted || res.RepostCount != 1 {
		t.Fatalf("first repost = %+v, want reposted=true count=1", res)
	}
	rec = serveJSON(router, "/api/forum/topics/repost", fmt.Sprintf(`{"topicId":%d,"action":1}`, topicID), token)
	res = decodeRepostResult(t, rec)
	if !res.Reposted || res.RepostCount != 1 {
		t.Fatalf("duplicate repost = %+v, want idempotent count=1", res)
	}

	// 2. Self-repost is allowed
	authorToken := contractSessionToken(t, author)
	rec = serveJSON(router, "/api/forum/topics/repost", fmt.Sprintf(`{"topicId":%d,"action":1}`, topicID), authorToken)
	res = decodeRepostResult(t, rec)
	if !res.Reposted || res.RepostCount != 2 {
		t.Fatalf("self repost = %+v, want reposted=true count=2", res)
	}

	// 3. Hide topic: new user cannot repost, but existing reposter can undo without stuck counter
	if err := conn.Model(&topics.Entity{}).Where("id = ?", topicID).Update("status", 0).Error; err != nil {
		t.Fatalf("hide topic: %v", err)
	}
	otherToken := contractSessionToken(t, other)
	rec = serveJSON(router, "/api/forum/topics/repost", fmt.Sprintf(`{"topicId":%d,"action":1}`, topicID), otherToken)
	if got := decodeContractEnvelope(t, rec).MessageCode; got != "topic.notFound" {
		t.Fatalf("repost hidden topic messageCode = %q, want topic.notFound", got)
	}

	rec = serveJSON(router, "/api/forum/topics/repost", fmt.Sprintf(`{"topicId":%d,"action":2}`, topicID), token)
	res = decodeRepostResult(t, rec)
	if res.Reposted || res.RepostCount != 1 {
		t.Fatalf("undo on hidden topic = %+v, want reposted=false count=1", res)
	}
	// Repeat undo never underflows or double-decrements
	rec = serveJSON(router, "/api/forum/topics/repost", fmt.Sprintf(`{"topicId":%d,"action":2}`, topicID), token)
	res = decodeRepostResult(t, rec)
	if res.Reposted || res.RepostCount != 1 {
		t.Fatalf("repeat undo = %+v, want reposted=false count=1", res)
	}

	// 4. Wiki topic rejects repost with topic.operationDenied
	wikiBase := contractTestID()
	wikiID, wikiPostID := wikiBase, wikiBase+1
	createContractPublishedTopic(t, conn, wikiID, wikiPostID, author.Id)
	if err := conn.Model(&topics.Entity{}).Where("id = ?", wikiID).Update("topic_type", topics.TopicTypeWiki).Error; err != nil {
		t.Fatalf("mark wiki topic: %v", err)
	}
	rec = serveJSON(router, "/api/forum/topics/repost", fmt.Sprintf(`{"topicId":%d,"action":1}`, wikiID), token)
	if got := decodeContractEnvelope(t, rec).MessageCode; got != "topic.operationDenied" {
		t.Fatalf("wiki repost messageCode = %q, want topic.operationDenied", got)
	}
}

func TestRepostCounterWriteFailureRollsBackState(t *testing.T) {
	conn, router := setupRepostQuoteTest(t)
	author := createHTTPContractUser(t, conn, contractTestID())
	viewer := createHTTPContractUser(t, conn, contractTestID())
	topicID := contractTestID()
	createContractPublishedTopic(t, conn, topicID, topicID+1, author.Id)
	if err := conn.Exec(fmt.Sprintf(`CREATE OR REPLACE FUNCTION fail_repost_count_fn() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN RAISE EXCEPTION 'fixture: counter update failed'; END $$; CREATE TRIGGER fail_repost_count BEFORE UPDATE OF repost_count ON topics FOR EACH ROW WHEN (OLD.id = %d) EXECUTE FUNCTION fail_repost_count_fn()`, topicID)).Error; err != nil {
		t.Fatalf("install counter error fixture: %v", err)
	}
	t.Cleanup(func() { conn.Exec("DROP TRIGGER IF EXISTS fail_repost_count ON topics") })

	token := contractSessionToken(t, viewer)
	body := fmt.Sprintf(`{"topicId":%d,"action":1}`, topicID)
	if env := decodeContractEnvelope(t, serveJSON(router, "/api/forum/topics/repost", body, token)); env.Code == 0 {
		t.Fatal("repost should fail when its counter cannot be written")
	}
	if state := topicUserAction.GetByTopicId(viewer.Id, topicID); state.RepostedAt != nil {
		t.Fatal("failed counter write left a committed repost")
	}
	if err := conn.Exec("DROP TRIGGER fail_repost_count ON topics").Error; err != nil {
		t.Fatalf("remove counter error fixture: %v", err)
	}
	res := decodeRepostResult(t, serveJSON(router, "/api/forum/topics/repost", body, token))
	if !res.Reposted || res.RepostCount != 1 {
		t.Fatalf("retry = %+v, want one active repost", res)
	}
}

func TestQuotePublishValidationImmutabilityAndCounterSync(t *testing.T) {
	conn, router := setupRepostQuoteTest(t)
	author := createHTTPContractUser(t, conn, contractTestID())
	quoter := createHTTPContractUser(t, conn, contractTestID())

	targetBase := contractTestID()
	targetID, targetPostID := targetBase, targetBase+1
	createContractPublishedTopic(t, conn, targetID, targetPostID, author.Id)

	draftBase := contractTestID()
	draftID, draftPostID := draftBase, draftBase+1
	createContractPublishedTopic(t, conn, draftID, draftPostID, author.Id)
	if err := conn.Model(&topics.Entity{}).Where("id = ?", draftID).Update("status", 0).Error; err != nil {
		t.Fatalf("mark draft: %v", err)
	}

	wikiBase := contractTestID()
	wikiID, wikiPostID := wikiBase, wikiBase+1
	createContractPublishedTopic(t, conn, wikiID, wikiPostID, author.Id)
	if err := conn.Model(&topics.Entity{}).Where("id = ?", wikiID).Update("topic_type", topics.TopicTypeWiki).Error; err != nil {
		t.Fatalf("mark wiki: %v", err)
	}

	quoterToken := contractSessionToken(t, quoter)

	// Reject quoting missing, draft, or wiki topic
	for _, badID := range []uint64{999999991, draftID, wikiID} {
		body := fmt.Sprintf(`{"content":"Commenting on a target topic with enough characters.","categoryId":[1],"topicStatus":1,"contentType":2,"quoteTopicId":%d}`, badID)
		rec := serveJSON(router, "/api/forum/topics/write", body, quoterToken)
		if got := decodeContractEnvelope(t, rec).MessageCode; got != "topic.notFound" {
			t.Fatalf("quote bad target %d messageCode = %q, want topic.notFound", badID, got)
		}
	}

	// Publish public thought quoting targetID -> increments target repost_count to 1
	body := fmt.Sprintf(`{"content":"My quote commentary with plenty of visible text.","categoryId":[1],"topicStatus":1,"contentType":2,"quoteTopicId":%d}`, targetID)
	rec := serveJSON(router, "/api/forum/topics/write", body, quoterToken)
	env := decodeContractEnvelope(t, rec)
	if env.Code != 0 {
		t.Fatalf("create quote topic failed: %s", rec.Body.String())
	}
	var quoteID uint64
	if err := json.Unmarshal(env.Result, &quoteID); err != nil {
		t.Fatalf("unmarshal quote topic id: %v (raw=%s)", err, string(env.Result))
	}
	storedQuote := topics.Get(quoteID)
	if storedQuote.QuoteTopicId != targetID {
		t.Fatalf("stored quote_topic_id = %d, want %d", storedQuote.QuoteTopicId, targetID)
	}
	if got := topics.Get(targetID).RepostCount; got != 1 {
		t.Fatalf("target repost_count after quote publish = %d, want 1", got)
	}

	// Immutable quote_topic_id on edit: retargeting fails with topic.operationDenied
	otherBase := contractTestID()
	otherID, otherPostID := otherBase, otherBase+1
	createContractPublishedTopic(t, conn, otherID, otherPostID, author.Id)
	editRetarget := fmt.Sprintf(`{"topicId":%d,"content":"Attempt retarget quote commentary text.","categoryId":[1],"topicStatus":1,"contentType":2,"quoteTopicId":%d}`, quoteID, otherID)
	rec = serveJSON(router, "/api/forum/topics/write", editRetarget, quoterToken)
	if got := decodeContractEnvelope(t, rec).MessageCode; got != "topic.operationDenied" {
		t.Fatalf("retarget quote messageCode = %q, want topic.operationDenied", got)
	}

	// Normal edit preserves quote_topic_id and keeps repost_count == 1
	ratelimit.Default().ResetAll()
	editSame := fmt.Sprintf(`{"topicId":%d,"content":"Updated quote commentary with plenty of text.","categoryId":[1],"topicStatus":1,"contentType":2}`, quoteID)
	rec = serveJSON(router, "/api/forum/topics/write", editSame, quoterToken)
	if decodeContractEnvelope(t, rec).Code != 0 {
		t.Fatalf("edit quote failed: %s", rec.Body.String())
	}
	if topics.Get(quoteID).QuoteTopicId != targetID || topics.Get(targetID).RepostCount != 1 {
		t.Fatalf("edit mutated quote state: quoteTopicId=%d repostCount=%d", topics.Get(quoteID).QuoteTopicId, topics.Get(targetID).RepostCount)
	}

	// Unlist quote (status=0) -> target repost_count decrements to 0
	rec = serveJSON(router, "/api/forum/topics/status", fmt.Sprintf(`{"topicId":%d,"topicStatus":0}`, quoteID), quoterToken)
	if decodeContractEnvelope(t, rec).Code != 0 {
		t.Fatalf("unlist quote failed: %s", rec.Body.String())
	}
	if got := topics.Get(targetID).RepostCount; got != 0 {
		t.Fatalf("target repost_count after unlist = %d, want 0", got)
	}

	// Republish quote (status=1) -> target repost_count increments back to 1
	rec = serveJSON(router, "/api/forum/topics/status", fmt.Sprintf(`{"topicId":%d,"topicStatus":1}`, quoteID), quoterToken)
	if decodeContractEnvelope(t, rec).Code != 0 {
		t.Fatalf("republish quote failed: %s", rec.Body.String())
	}
	if got := topics.Get(targetID).RepostCount; got != 1 {
		t.Fatalf("target repost_count after republish = %d, want 1", got)
	}

	// Soft-delete quote -> decrements to 0; restore quote -> increments back to 1
	if err := contentdeleteservice.DeleteTopicByUser(quoter.Id, quoteID); err != nil {
		t.Fatalf("delete quote topic: %v", err)
	}
	if got := topics.Get(targetID).RepostCount; got != 0 {
		t.Fatalf("target repost_count after delete = %d, want 0", got)
	}
	if err := contentdeleteservice.RestoreContent(quoter.Id, contentdeleteservice.ContentTypeTopic, quoteID); err != nil {
		t.Fatalf("restore quote topic: %v", err)
	}
	if got := topics.Get(targetID).RepostCount; got != 1 {
		t.Fatalf("target repost_count after restore = %d, want 1", got)
	}
}

func TestQuotedTopicHydrationAnonymousPrivacyTombstoneAndPublishProps(t *testing.T) {
	conn, router := setupRepostQuoteTest(t)
	anonOwner := createHTTPContractUser(t, conn, contractTestID())
	quoter := createHTTPContractUser(t, conn, contractTestID())
	viewer := createHTTPContractUser(t, conn, contractTestID())

	// Create an anonymous target topic
	const personaUID = "0123456789abcdef0123456789abcdef"
	t.Cleanup(func() {
		conn.Delete(&identity.Persona{}, "uid = ?", personaUID)
	})
	if err := conn.Create(&identity.Persona{UID: personaUID, Name: "同济匿名鹅", AvatarSeed: "secret-seed-xyz"}).Error; err != nil {
		t.Fatalf("create persona: %v", err)
	}
	anonBase := contractTestID()
	anonTopicID, anonPostID := anonBase, anonBase+1
	createContractPublishedTopic(t, conn, anonTopicID, anonPostID, anonOwner.Id)
	if err := conn.Model(&topics.Entity{}).Where("id = ?", anonTopicID).Updates(map[string]any{
		"persona_uid": personaUID,
		"title":       "Anonymous original post",
		"excerpt":     "Original anonymous excerpt",
	}).Error; err != nil {
		t.Fatalf("mark anonymous topic: %v", err)
	}
	if err := conn.Model(&posts.Entity{}).Where("id = ?", anonPostID).Updates(map[string]any{
		"persona_uid":  personaUID,
		"is_anonymous": true,
	}).Error; err != nil {
		t.Fatalf("mark anonymous first post: %v", err)
	}

	// Publish page with ?quoteTopicId=anonTopicID defaults contentType=2 and hydrates persona safely
	quoterToken := contractSessionToken(t, quoter)
	rec := servePageJSON(router, fmt.Sprintf("/publish?quoteTopicId=%d", anonTopicID), quoterToken)
	if rec.Code != http.StatusOK {
		t.Fatalf("publish page status = %d: %s", rec.Code, rec.Body.String())
	}
	var pubPage struct {
		Props forum.PublishPageProps `json:"props"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &pubPage); err != nil {
		t.Fatalf("decode publish page: %v", err)
	}
	if pubPage.Props.Topic.QuoteTopicId != anonTopicID || pubPage.Props.Topic.ContentType != posts.ContentTypeThought {
		t.Fatalf("publish props topic = %+v, want quoteTopicId=%d contentType=2", pubPage.Props.Topic, anonTopicID)
	}
	if pubPage.Props.QuotedTopic == nil || pubPage.Props.QuotedTopic.Unavailable {
		t.Fatalf("publish props quotedTopic missing or unavailable: %+v", pubPage.Props.QuotedTopic)
	}
	if pubPage.Props.QuotedTopic.Author == nil || pubPage.Props.QuotedTopic.Author.ID != 0 || pubPage.Props.QuotedTopic.Author.Kind != "persona" || pubPage.Props.QuotedTopic.Author.Username != "同济匿名鹅" {
		t.Fatalf("publish quotedTopic leaked or misprojected anonymous author: %+v", pubPage.Props.QuotedTopic.Author)
	}
	if strings.Contains(rec.Body.String(), anonOwner.Username) {
		t.Fatalf("publish page leaked real username %q of anonymous quoted author", anonOwner.Username)
	}

	// Create a quoting topic referencing anonTopicID
	createBody := fmt.Sprintf(`{"content":"Quoting an anonymous topic safely.","categoryId":[1],"topicStatus":1,"contentType":2,"quoteTopicId":%d}`, anonTopicID)
	rec = serveJSON(router, "/api/forum/topics/write", createBody, quoterToken)
	var quoteID uint64
	if err := json.Unmarshal(decodeContractEnvelope(t, rec).Result, &quoteID); err != nil {
		t.Fatalf("unmarshal quote topic id: %v", err)
	}

	// Check TopicDetail hydration: shows quotedTopic with persona author, never real owner
	viewerToken := contractSessionToken(t, viewer)
	rec = servePageJSON(router, fmt.Sprintf("/p/post/%d", quoteID), viewerToken)
	if rec.Code != http.StatusOK {
		t.Fatalf("detail status = %d: %s", rec.Code, rec.Body.String())
	}
	var detailPage struct {
		Props forum.TopicDetailProps `json:"props"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &detailPage); err != nil {
		t.Fatalf("decode detail page: %v", err)
	}
	if detailPage.Props.Topic.QuotedTopic == nil || detailPage.Props.Topic.QuotedTopic.ID != anonTopicID || detailPage.Props.Topic.QuotedTopic.Unavailable {
		t.Fatalf("detail quotedTopic = %+v, want visible quoted topic %d", detailPage.Props.Topic.QuotedTopic, anonTopicID)
	}
	if detailPage.Props.Topic.QuotedTopic.Author == nil || detailPage.Props.Topic.QuotedTopic.Author.ID != 0 || detailPage.Props.Topic.QuotedTopic.Author.Kind != "persona" {
		t.Fatalf("detail quotedTopic leaked anonymous author: %+v", detailPage.Props.Topic.QuotedTopic.Author)
	}
	if strings.Contains(rec.Body.String(), anonOwner.Username) {
		t.Fatalf("detail page leaked real username %q", anonOwner.Username)
	}

	// Hide quoted topic -> detail degrades to unavailable tombstone with zero title/excerpt/author
	if err := conn.Model(&topics.Entity{}).Where("id = ?", anonTopicID).Update("status", 0).Error; err != nil {
		t.Fatalf("hide quoted topic: %v", err)
	}
	rec = servePageJSON(router, fmt.Sprintf("/p/post/%d", quoteID), viewerToken)
	var tombstonePage struct {
		Props forum.TopicDetailProps `json:"props"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &tombstonePage); err != nil {
		t.Fatalf("decode tombstone detail: %v", err)
	}
	qt := tombstonePage.Props.Topic.QuotedTopic
	if qt == nil || !qt.Unavailable || qt.ID != anonTopicID || qt.Title != "" || qt.Description != "" || qt.Author != nil {
		t.Fatalf("tombstone quotedTopic = %+v, want unavailable tombstone with no content/author", qt)
	}
}

func TestProfileRepostsTabOrderingPaginationAndPrivacy(t *testing.T) {
	conn, router := setupRepostQuoteTest(t)
	author := createHTTPContractUser(t, conn, contractTestID())
	reposter := createHTTPContractUser(t, conn, contractTestID())
	otherViewer := createHTTPContractUser(t, conn, contractTestID())

	base1 := contractTestID()
	topic1ID, post1ID := base1, base1+1
	createContractPublishedTopic(t, conn, topic1ID, post1ID, author.Id)

	base2 := contractTestID()
	topic2ID, post2ID := base2, base2+1
	createContractPublishedTopic(t, conn, topic2ID, post2ID, author.Id)

	// Insert two reposts with distinct timestamps (topic2 newer than topic1)
	t1 := time.Now().Add(-2 * time.Hour)
	t2 := time.Now().Add(-1 * time.Hour)
	if !topicUserAction.SetRepostedAt(reposter.Id, topic1ID, &t1) {
		t.Fatal("set reposted_at for topic1")
	}
	if !topicUserAction.SetRepostedAt(reposter.Id, topic2ID, &t2) {
		t.Fatal("set reposted_at for topic2")
	}

	// Verify /u/:id/activity/reposts returns topic2 then topic1 + activityTabs contains reposts
	viewerToken := contractSessionToken(t, otherViewer)
	rec := servePageJSON(router, "/u/"+strconv.FormatUint(reposter.Id, 10)+"/activity/reposts", viewerToken)
	if rec.Code != http.StatusOK {
		t.Fatalf("profile reposts status = %d: %s", rec.Code, rec.Body.String())
	}
	var profilePage struct {
		Props forum.UserProfileProps `json:"props"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &profilePage); err != nil {
		t.Fatalf("decode profile reposts: %v", err)
	}
	if profilePage.Props.ActivityTab != "reposts" {
		t.Fatalf("activityTab = %q, want reposts", profilePage.Props.ActivityTab)
	}
	if len(profilePage.Props.Reposts) != 2 || profilePage.Props.Reposts[0].Topic.ID != topic2ID || profilePage.Props.Reposts[1].Topic.ID != topic1ID {
		t.Fatalf("profile reposts order = %+v, want [%d, %d]", profilePage.Props.Reposts, topic2ID, topic1ID)
	}
	hasRepostsTab := false
	for _, tab := range profilePage.Props.ActivityTabs {
		if tab.Key == "reposts" && tab.Active {
			hasRepostsTab = true
		}
	}
	if !hasRepostsTab {
		t.Fatalf("activityTabs missing active reposts tab: %+v", profilePage.Props.ActivityTabs)
	}

	// Cursor query returns strictly next page without duplicates
	firstPage, cursor := topicUserAction.ListRepostedTopicRefsBefore(reposter.Id, "", 1)
	if len(firstPage) != 1 || firstPage[0].TopicID != topic2ID || cursor == "" {
		t.Fatalf("first repost page = %+v cursor=%q", firstPage, cursor)
	}
	secondPage, cursor2 := topicUserAction.ListRepostedTopicRefsBefore(reposter.Id, cursor, 1)
	if len(secondPage) != 1 || secondPage[0].TopicID != topic1ID || cursor2 != "" {
		t.Fatalf("second repost page = %+v cursor=%q", secondPage, cursor2)
	}

	// Privacy guard: setting profile_topics=self hides reposts from other viewers, keeps visible for owner
	if err := conn.Create(&users.PrivacySettingsEntity{
		UserID:        reposter.Id,
		ProfileTopics: users.AudienceSelf,
	}).Error; err != nil {
		t.Fatalf("set privacy settings: %v", err)
	}
	rec = servePageJSON(router, "/u/"+strconv.FormatUint(reposter.Id, 10)+"/activity/reposts", viewerToken)
	if err := json.Unmarshal(rec.Body.Bytes(), &profilePage); err != nil {
		t.Fatalf("decode private profile reposts: %v", err)
	}
	if len(profilePage.Props.Reposts) != 0 {
		t.Fatalf("private profile leaked reposts to stranger: %+v", profilePage.Props.Reposts)
	}

	ownerToken := contractSessionToken(t, reposter)
	rec = servePageJSON(router, "/u/"+strconv.FormatUint(reposter.Id, 10)+"/activity/reposts", ownerToken)
	if err := json.Unmarshal(rec.Body.Bytes(), &profilePage); err != nil {
		t.Fatalf("decode own private profile reposts: %v", err)
	}
	if len(profilePage.Props.Reposts) != 2 {
		t.Fatalf("owner should still see own reposts, got %d", len(profilePage.Props.Reposts))
	}
}

func TestRepostAndQuoteNotificationAnonymousSafety(t *testing.T) {
	conn, _ := setupRepostQuoteTest(t)
	targetAuthor := createHTTPContractUser(t, conn, contractTestID())
	actor := createHTTPContractUser(t, conn, contractTestID())

	// 1. Anonymous quote notification redacts real quoter identity to persona
	const personaUID = "fedcba9876543210fedcba9876543210"
	t.Cleanup(func() {
		conn.Delete(&identity.Persona{}, "uid = ?", personaUID)
		conn.Where("user_id = ?", targetAuthor.Id).Delete(&eventNotification.Entity{})
	})
	if err := conn.Create(&identity.Persona{UID: personaUID, Name: "匿名引用者", AvatarSeed: "seed-quote-anon"}).Error; err != nil {
		t.Fatalf("create persona: %v", err)
	}
	quoteBase := contractTestID()
	quoteTopicID, quotePostID := quoteBase, quoteBase+1
	createContractPublishedTopic(t, conn, quoteTopicID, quotePostID, actor.Id)
	if err := conn.Model(&posts.Entity{}).Where("id = ?", quotePostID).Updates(map[string]any{
		"persona_uid":  personaUID,
		"is_anonymous": true,
	}).Error; err != nil {
		t.Fatalf("mark anonymous quote post: %v", err)
	}

	if err := notificationservice.SendQuoteNotification(targetAuthor.Id, quoteTopicID, quotePostID, "Quote Title", "Quote preview", actor.Id); err != nil {
		t.Fatalf("SendQuoteNotification: %v", err)
	}
	var quoteNotice eventNotification.Entity
	if err := conn.Where("user_id = ? AND event_type = ?", targetAuthor.Id, eventNotification.EventTypeQuote).First(&quoteNotice).Error; err != nil {
		t.Fatalf("load quote notification: %v", err)
	}
	if quoteNotice.Payload.ActorId != 0 || quoteNotice.Payload.ActorPersonaUID != personaUID || quoteNotice.Payload.ActorName != "匿名引用者" {
		t.Fatalf("anonymous quote notification leaked actor: %+v", quoteNotice.Payload)
	}

	// 2. Repost notification on anonymous topic redacts reposter id/name
	anonTopicBase := contractTestID()
	anonTopicID, anonPostID := anonTopicBase, anonTopicBase+1
	createContractPublishedTopic(t, conn, anonTopicID, anonPostID, targetAuthor.Id)
	if err := conn.Model(&topics.Entity{}).Where("id = ?", anonTopicID).Update("persona_uid", personaUID).Error; err != nil {
		t.Fatalf("mark anon topic: %v", err)
	}
	if err := notificationservice.SendRepostNotification(targetAuthor.Id, anonTopicID, "Anon Topic", actor.Id); err != nil {
		t.Fatalf("SendRepostNotification: %v", err)
	}
	if err := notificationservice.SendRepostNotification(targetAuthor.Id, anonTopicID, "Anon Topic", actor.Id); err != nil {
		t.Fatalf("duplicate SendRepostNotification: %v", err)
	}
	var repostNotice eventNotification.Entity
	if err := conn.Where("user_id = ? AND event_type = ?", targetAuthor.Id, eventNotification.EventTypeRepost).First(&repostNotice).Error; err != nil {
		t.Fatalf("load repost notification: %v", err)
	}
	if repostNotice.Payload.ActorId != 0 || repostNotice.Payload.ActorName != "" {
		t.Fatalf("repost on anonymous topic leaked actor: %+v", repostNotice.Payload)
	}

	// 3. Category filter checks: quote -> replies, repost -> likes, neither in system
	repliesList, err := eventNotification.QueryByUserId(targetAuthor.Id, 10, 0, false, "replies")
	if err != nil || len(repliesList) != 1 || repliesList[0].EventType != eventNotification.EventTypeQuote {
		t.Fatalf("replies category = %+v (err=%v), want quote notification", repliesList, err)
	}
	likesList, err := eventNotification.QueryByUserId(targetAuthor.Id, 10, 0, false, "likes")
	if err != nil || len(likesList) != 1 || likesList[0].EventType != eventNotification.EventTypeRepost {
		t.Fatalf("likes category = %+v (err=%v), want repost notification", likesList, err)
	}
	systemList, err := eventNotification.QueryByUserId(targetAuthor.Id, 10, 0, false, "system")
	if err != nil || len(systemList) != 0 {
		t.Fatalf("system category = %+v (err=%v), want empty", systemList, err)
	}
	_ = context.Background()
}
