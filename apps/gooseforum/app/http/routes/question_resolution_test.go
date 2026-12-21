package routes

import (
	"encoding/json"
	"fmt"
	"net/http"
	"testing"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/forum"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/middleware"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/category"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/postRevisions"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/posts"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topicCategoryIndex"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/hotdataserve"
	"gorm.io/gorm"
)

func TestAgentTopicSortContract(t *testing.T) {
	conn := setupAgentForumTestDB(t)
	_, token := createAgentForumAgent(t, conn, "question-sort-agent")
	router := agentForumRouter()
	for _, sort := range []string{"solved", "unsolved", "unsupported"} {
		rec, result := agentRequest(t, router, http.MethodGet, "/api/v1/agent/topics?sort="+sort, "", token)
		if rec.Code != http.StatusBadRequest || result.MessageCode != "common.request.parseFailed" {
			t.Fatalf("undeclared Agent sort %q: status %d, message %q", sort, rec.Code, result.MessageCode)
		}
	}
	for _, sort := range []string{"", "latest", "hot", "popular", "new"} {
		rec, result := agentRequest(t, router, http.MethodGet, "/api/v1/agent/topics?sort="+sort, "", token)
		if rec.Code != http.StatusOK || result.Code != 0 {
			t.Fatalf("declared Agent sort %q: %s", sort, rec.Body)
		}
	}
}

type solutionResult struct {
	TopicId uint64 `json:"topicId"`
	Solved  bool   `json:"solved"`
}

type solutionDetailPost struct {
	ID              uint64 `json:"id"`
	PostNo          uint64 `json:"postNo"`
	IsSolution      bool   `json:"isSolution"`
	CanMarkSolution bool   `json:"canMarkSolution"`
}

type solutionDetailPage struct {
	Props struct {
		Topic struct {
			Title  string `json:"title"`
			Solved bool   `json:"solved"`
		} `json:"topic"`
		Permissions struct {
			CanPost bool `json:"canPost"`
		} `json:"permissions"`
		PostStream struct {
			Posts []solutionDetailPost `json:"posts"`
		} `json:"postStream"`
	} `json:"props"`
}

func (p solutionDetailPage) post(id uint64) solutionDetailPost {
	for _, item := range p.Props.PostStream.Posts {
		if item.ID == id {
			return item
		}
	}
	return solutionDetailPost{}
}

func decodeSolutionDetail(t *testing.T, body []byte, status int) solutionDetailPage {
	t.Helper()
	var page solutionDetailPage
	if err := json.Unmarshal(body, &page); err != nil || status != 200 {
		t.Fatalf("detail status=%d err=%v body=%.500s", status, err, body)
	}
	return page
}

func TestPostSolutionHTTP(t *testing.T) {
	setupHTTPContractTest(t)
	conn := setupAgentForumTestDB(t)
	router := agentForumRouter()
	router.GET("/p/post/:id", middleware.JWTAuth, forum.TopicDetail)
	owner := createHTTPContractUser(t, conn, contractTestID())
	peer := createHTTPContractUser(t, conn, contractTestID())
	other := createHTTPContractUser(t, conn, contractTestID())
	token := contractSessionToken(t, owner)
	peerToken := contractSessionToken(t, peer)
	otherToken := contractSessionToken(t, other)
	id := contractTestID()
	firstPostID := id + 1
	replyA := id + 2
	replyB := id + 3
	ownReply := id + 4
	createContractPublishedTopic(t, conn, id, firstPostID, owner.Id)
	update := func(table string, key uint64, changes map[string]any) {
		t.Helper()
		if err := conn.Table(table).Where("id = ?", key).Updates(changes).Error; err != nil {
			t.Fatal(err)
		}
	}
	// createContractReplyPost inserts post_no=2; park each earlier reply out of
	// the (topic_id, post_no) unique index until the next one is created.
	createContractReplyPost(t, conn, replyA, id, peer.Id)
	update("posts", replyA, map[string]any{"post_no": 10})
	createContractReplyPost(t, conn, replyB, id, other.Id)
	update("posts", replyB, map[string]any{"post_no": 3})
	createContractReplyPost(t, conn, ownReply, id, owner.Id)
	update("posts", ownReply, map[string]any{"post_no": 4})
	update("posts", replyA, map[string]any{"post_no": 2})

	// Another owner's question: marking its reply must stay denied.
	foreignTopic := contractTestID()
	foreignFirst := foreignTopic + 1
	foreignReply := foreignTopic + 2
	createContractPublishedTopic(t, conn, foreignTopic, foreignFirst, peer.Id)
	createContractReplyPost(t, conn, foreignReply, foreignTopic, other.Id)
	update("posts", foreignFirst, map[string]any{"content_type": posts.ContentTypeQuestion})

	const path = "/api/forum/posts/solution"
	set := func(user string, postID uint64, value bool) contractEnvelope {
		t.Helper()
		rec := serveJSON(router, path, fmt.Sprintf(`{"postId":%d,"solved":%t}`, postID, value), user)
		if rec.Code != http.StatusOK {
			t.Fatalf("status=%d %s", rec.Code, rec.Body.String())
		}
		return decodeContractEnvelope(t, rec)
	}
	expectOK := func(env contractEnvelope, wantTopic uint64, wantSolved bool) {
		t.Helper()
		if env.Code != 0 {
			t.Fatalf("expected success: %+v", env)
		}
		var result solutionResult
		if err := json.Unmarshal(env.Result, &result); err != nil || result.TopicId != wantTopic || result.Solved != wantSolved {
			t.Fatalf("want topic=%d solved=%v, got %s (%v)", wantTopic, wantSolved, env.Result, err)
		}
	}
	expectDenied := func(env contractEnvelope, want string) {
		t.Helper()
		if env.Code == 0 || env.MessageCode != want {
			t.Fatalf("expected %s: %+v", want, env)
		}
	}
	detail := func(user string) solutionDetailPage {
		t.Helper()
		rec := getTopicPage(router, id, user)
		return decodeSolutionDetail(t, rec.Body.Bytes(), rec.Code)
	}
	const denied = "topic.operationDenied"

	if rec := serveJSON(router, path, fmt.Sprintf(`{"postId":%d,"solved":true}`, replyA), ""); rec.Code != http.StatusUnauthorized {
		t.Fatalf("guest=%d", rec.Code)
	}
	if rec := serveJSON(router, path, fmt.Sprintf(`{"postId":%d}`, replyA), token); decodeContractEnvelope(t, rec).MessageCode != "common.request.invalidParams" {
		t.Fatalf("missing flag: %s", rec.Body.String())
	}
	if rec := serveJSON(router, path, `{"postId":0,"solved":true}`, token); decodeContractEnvelope(t, rec).MessageCode != "common.request.invalidParams" {
		t.Fatalf("missing post: %s", rec.Body.String())
	}
	expectDenied(set(token, contractTestID()+500, true), "post.notFound")
	expectDenied(set(token, replyA, true), denied) // not a question yet

	update("posts", firstPostID, map[string]any{"content_type": posts.ContentTypeQuestion})
	page := detail(token)
	if page.Props.Topic.Solved || !page.post(replyA).CanMarkSolution || !page.post(replyB).CanMarkSolution ||
		page.post(ownReply).CanMarkSolution || page.post(firstPostID).CanMarkSolution || page.post(replyA).IsSolution {
		t.Fatalf("owner detail permissions wrong: %+v", page.Props.PostStream.Posts)
	}
	peerPage := detail(peerToken)
	if peerPage.post(replyA).CanMarkSolution || peerPage.post(replyB).CanMarkSolution {
		t.Fatalf("non-owner must not see checkboxes: %+v", peerPage.Props.PostStream.Posts)
	}
	windowPosts := func(user string) []solutionDetailPost {
		t.Helper()
		rec := getImageWithHeaders(router, fmt.Sprintf("/api/forum/posts/window?topicId=%d", id), user, nil)
		var env struct {
			Result struct {
				Posts []solutionDetailPost `json:"posts"`
			} `json:"result"`
		}
		if rec.Code != 200 || json.Unmarshal(rec.Body.Bytes(), &env) != nil {
			t.Fatalf("post window status=%d body=%.300s", rec.Code, rec.Body.String())
		}
		return env.Result.Posts
	}
	windowMarks := func(posts []solutionDetailPost) map[uint64]bool {
		out := map[uint64]bool{}
		for _, item := range posts {
			out[item.ID] = item.CanMarkSolution
		}
		return out
	}
	if marks := windowMarks(windowPosts(token)); !marks[replyA] || !marks[replyB] || marks[firstPostID] {
		t.Fatalf("owner post window permissions wrong: %+v", marks)
	}
	if marks := windowMarks(windowPosts(peerToken)); marks[replyA] || marks[replyB] {
		t.Fatalf("non-owner post window permissions wrong: %+v", marks)
	}
	expectDenied(set(peerToken, replyA, true), denied)
	expectDenied(set(otherToken, replyA, true), denied)
	expectDenied(set(token, firstPostID, true), denied)  // first post is not a reply floor
	expectDenied(set(token, ownReply, true), denied)     // own reply cannot be a solution
	expectDenied(set(token, foreignReply, true), denied) // another owner's question

	update("posts", replyA, map[string]any{"process_status": posts.ProcessStatusPending})
	expectDenied(set(token, replyA, true), denied)
	update("posts", replyA, map[string]any{"process_status": posts.ProcessStatusNormal})
	update("posts", replyA, map[string]any{"visibility_status": posts.VisibilityUserDeleted})
	expectDenied(set(token, replyA, true), denied)
	update("posts", replyA, map[string]any{"visibility_status": posts.VisibilityActive})
	update("posts", replyA, map[string]any{"retention_status": posts.RetentionPurged})
	expectDenied(set(token, replyA, true), denied)
	update("posts", replyA, map[string]any{"retention_status": posts.RetentionNormal})
	update("posts", replyA, map[string]any{"deleted_at": contractInteractionTime})
	expectDenied(set(token, replyA, true), denied)
	update("posts", replyA, map[string]any{"deleted_at": nil})

	for _, tc := range []struct {
		column    string
		bad, good any
	}{
		{"topic_type", topics.TopicTypeWiki, topics.TopicTypeForum},
		{"process_status", topics.ProcessStatusBlocked, topics.ProcessStatusNormal},
		{"visibility_status", topics.VisibilityUserDeleted, topics.VisibilityActive},
		{"status", 0, 1},
	} {
		update("topics", id, map[string]any{tc.column: tc.bad})
		expectDenied(set(token, replyA, true), denied)
		update("topics", id, map[string]any{tc.column: tc.good})
	}
	update("posts", firstPostID, map[string]any{"process_status": posts.ProcessStatusPending})
	expectDenied(set(token, replyA, true), denied)
	update("posts", firstPostID, map[string]any{"process_status": posts.ProcessStatusNormal})

	before := topics.Get(id)
	expectOK(set(token, replyA, true), id, true)
	expectOK(set(token, replyA, true), id, true) // idempotent retry
	if !topics.Get(id).UpdatedAt.Equal(before.UpdatedAt) {
		t.Fatal("changing resolution must not bump the topic")
	}
	page = detail(token)
	if !page.Props.Topic.Solved || !page.post(replyA).IsSolution || !page.post(replyA).CanMarkSolution {
		t.Fatalf("marked floor not reflected: %+v", page.Props)
	}
	if peerPage = detail(peerToken); !peerPage.Props.Topic.Solved || !peerPage.post(replyA).IsSolution || peerPage.post(replyA).CanMarkSolution {
		t.Fatalf("reader view wrong: %+v", peerPage.Props)
	}

	// Several answers can be solutions; clearing one keeps the topic solved.
	expectOK(set(token, replyB, true), id, true)
	expectOK(set(token, replyA, false), id, true)
	page = detail(token)
	if !page.Props.Topic.Solved || page.post(replyA).IsSolution || !page.post(replyB).IsSolution {
		t.Fatalf("multiple solutions wrong: %+v", page.Props)
	}
	expectOK(set(token, replyB, false), id, false)
	page = detail(token)
	if page.Props.Topic.Solved || page.post(replyB).IsSolution {
		t.Fatalf("clearing the last solution must reopen: %+v", page.Props)
	}

	// A deleted or moderated solution floor no longer keeps the topic solved.
	expectOK(set(token, replyA, true), id, true)
	if err := posts.MarkUserDeleted(replyA, peer.Id, ""); err != nil {
		t.Fatal(err)
	}
	if topics.Get(id).Solved {
		t.Fatal("deleting the solution floor must clear the solved mirror")
	}
	expectDenied(set(token, replyA, false), denied)
	if err := posts.Restore(replyA); err != nil {
		t.Fatal(err)
	}
	if !topics.Get(id).Solved {
		t.Fatal("restoring the solution floor must restore the solved mirror")
	}
	page = detail(token)
	if !page.post(replyA).IsSolution || !page.post(replyA).CanMarkSolution {
		t.Fatalf("restored floor should be marked again: %+v", page.Props.PostStream.Posts)
	}
	expectOK(set(token, replyA, false), id, false)
	staleReplyB := posts.Get(replyB)
	staleRender := staleReplyB
	expectOK(set(token, replyB, true), id, true)
	// A stale full-row save (e.g. an edit in flight while the owner marks the
	// floor) must not overwrite the solution column owned by SetSolutionTx.
	staleReplyB.Content = "edited while marked"
	if err := conn.Transaction(func(tx *gorm.DB) error {
		return posts.SaveTx(tx, &staleReplyB)
	}); err != nil {
		t.Fatal(err)
	}
	if !posts.Get(replyB).IsSolution || !topics.Get(id).Solved {
		t.Fatal("a stale full-row save must not clear a concurrent solution mark")
	}
	// A read-time cache rebuild must persist only rendered columns: a stale
	// snapshot must neither touch a concurrent content edit nor clear the mark.
	if err := conn.Model(&posts.Entity{}).Where("id = ?", replyB).
		UpdateColumn("content", "edited concurrently").Error; err != nil {
		t.Fatal(err)
	}
	updatedBeforeCache := posts.Get(replyB).UpdatedAt
	staleRender.RenderedHTML = ""
	staleRender.RenderedVersion = 0
	if err := posts.SaveNoUpdate(&staleRender); err != nil {
		t.Fatal(err)
	}
	current := posts.Get(replyB)
	if !current.IsSolution || !topics.Get(id).Solved {
		t.Fatal("a stale rendered-html cache save must not clear a concurrent solution mark")
	}
	if current.Content != "edited concurrently" {
		t.Fatalf("SaveNoUpdate must not overwrite content: %q", current.Content)
	}
	if current.RenderedHTML != "" || current.RenderedVersion != 0 {
		t.Fatalf("SaveNoUpdate must persist rendered cache columns: %+v", current)
	}
	if !current.UpdatedAt.Equal(updatedBeforeCache) {
		t.Fatal("SaveNoUpdate must not touch updated_at")
	}
	// The <-:create field permission protects is_solution even without Omit.
	staleModel := posts.Get(replyB)
	staleModel.IsSolution = false
	if err := posts.Save(&staleModel); err != nil {
		t.Fatal(err)
	}
	if !posts.Get(replyB).IsSolution || !topics.Get(id).Solved {
		t.Fatal("<-:create must protect is_solution from a struct Save")
	}
	if err := conn.Transaction(func(tx *gorm.DB) error {
		return posts.UpdateProcessStatusTx(tx, replyB, posts.ProcessStatusBlocked)
	}); err != nil {
		t.Fatal(err)
	}
	if topics.Get(id).Solved {
		t.Fatal("blocking the solution floor must clear the solved mirror")
	}
	if page = detail(token); page.post(replyB).IsSolution {
		t.Fatalf("blocked solution floor must not render the stamp: %+v", page.Props.PostStream.Posts)
	}
	if err := conn.Transaction(func(tx *gorm.DB) error {
		return posts.UpdateProcessStatusTx(tx, replyB, posts.ProcessStatusNormal)
	}); err != nil {
		t.Fatal(err)
	}
	if !topics.Get(id).Solved {
		t.Fatal("restoring the solution floor must restore the solved mirror")
	}
	if page = detail(token); !page.post(replyB).IsSolution {
		t.Fatalf("restored solution floor must render the stamp: %+v", page.Props.PostStream.Posts)
	}
	if err := posts.MarkModeratorRemoved(replyB, owner.Id, "review"); err != nil {
		t.Fatal(err)
	}
	if topics.Get(id).Solved {
		t.Fatal("moderator removal must clear the solved mirror")
	}
	if err := posts.Restore(replyB); err != nil {
		t.Fatal(err)
	}
	if !topics.Get(id).Solved {
		t.Fatal("moderator restore must restore the solved mirror")
	}
	expectOK(set(token, replyB, false), id, false)

	// A persona is display-only, not a new owner.
	update("topics", id, map[string]any{"persona_uid": "anon-question"})
	update("posts", firstPostID, map[string]any{"persona_uid": "anon-question", "is_anonymous": true})
	update("posts", replyB, map[string]any{"reply_to_post_id": firstPostID})
	expectDenied(set(otherToken, replyB, true), denied)
	expectOK(set(token, replyB, true), id, true)
	expectOK(set(token, replyB, false), id, false)
}

func TestPostSolutionPendingRevisionHTTP(t *testing.T) {
	setupHTTPContractTest(t)
	conn := setupAgentForumTestDB(t)
	router := agentForumRouter()
	router.GET("/p/post/:id", middleware.JWTAuth, forum.TopicDetail)
	owner := createHTTPContractUser(t, conn, contractTestID())
	peer := createHTTPContractUser(t, conn, contractTestID())
	token := contractSessionToken(t, owner)
	id := contractTestID()
	createContractPublishedTopic(t, conn, id, id+1, owner.Id)
	createContractReplyPost(t, conn, id+2, id, peer.Id)
	if err := conn.Table("posts").Where("id = ?", id+1).Update("content_type", posts.ContentTypeQuestion).Error; err != nil {
		t.Fatal(err)
	}
	// A pending first-post edit is projected onto the owner's detail preview,
	// while the published rows (and SetPostSolution) stay on the normal row.
	published := postRevisions.Entity{PostId: id + 1, Version: 1, EditorId: owner.Id, Title: "Published title", Content: "published", RenderedHTML: "<p>published</p>", ContentType: posts.ContentTypeQuestion, ProcessStatus: posts.ProcessStatusNormal}
	if err := conn.Create(&published).Error; err != nil {
		t.Fatal(err)
	}
	pending := postRevisions.Entity{PostId: id + 1, Version: 2, EditorId: owner.Id, Title: "Pending title", Content: "pending edit", RenderedHTML: "<p>pending edit</p>", ContentType: posts.ContentTypeQuestion, ProcessStatus: posts.ProcessStatusPending}
	if err := conn.Create(&pending).Error; err != nil {
		t.Fatal(err)
	}
	if err := conn.Table("posts").Where("id = ?", id+1).Updates(map[string]any{
		"latest_revision_id":    pending.Id,
		"published_revision_id": published.Id,
	}).Error; err != nil {
		t.Fatal(err)
	}
	checkDetail := func(wantSolved, wantMarked bool) {
		t.Helper()
		rec := getTopicPage(router, id, token)
		page := decodeSolutionDetail(t, rec.Body.Bytes(), rec.Code)
		reply := page.post(id + 2)
		if page.Props.Topic.Title != "Pending title" || page.Props.Topic.Solved != wantSolved ||
			!page.Props.Permissions.CanPost || !reply.CanMarkSolution || reply.IsSolution != wantMarked {
			t.Fatalf("pending revision detail want solved=%v marked=%v, got %+v", wantSolved, wantMarked, page.Props)
		}
	}
	checkDetail(false, false)
	rec := serveJSON(router, "/api/forum/posts/solution", fmt.Sprintf(`{"postId":%d,"solved":true}`, id+2), token)
	env := decodeContractEnvelope(t, rec)
	var result solutionResult
	if rec.Code != http.StatusOK || env.Code != 0 || json.Unmarshal(env.Result, &result) != nil || result.TopicId != id || !result.Solved {
		t.Fatalf("mark solution during pending revision: %d %s", rec.Code, rec.Body.String())
	}
	checkDetail(true, true)
	rec = serveJSON(router, "/api/forum/posts/solution", fmt.Sprintf(`{"postId":%d,"solved":false}`, id+2), token)
	env = decodeContractEnvelope(t, rec)
	if rec.Code != http.StatusOK || env.Code != 0 || json.Unmarshal(env.Result, &result) != nil || result.Solved {
		t.Fatalf("clear solution during pending revision: %d %s", rec.Code, rec.Body.String())
	}
	checkDetail(false, false)
}

func TestQuestionResolutionFeedHTTP(t *testing.T) {
	setupHTTPContractTest(t)
	conn := setupAgentForumTestDB(t)
	router := agentForumRouter()
	router.GET("/", middleware.JWTAuth, forum.Home)
	owner := createHTTPContractUser(t, conn, contractTestID())
	peer := createHTTPContractUser(t, conn, contractTestID())
	id := contractTestID()
	article := contractTestID()
	createContractPublishedTopic(t, conn, id, id+1, owner.Id)
	createContractPublishedTopic(t, conn, article, article+1, peer.Id)
	createContractReplyPost(t, conn, id+2, id, peer.Id)
	if err := conn.Table("posts").Where("id = ?", id+1).Update("content_type", posts.ContentTypeQuestion).Error; err != nil {
		t.Fatal(err)
	}
	hotdataserve.ClearTopicListCache()
	t.Cleanup(hotdataserve.ClearTopicListCache)
	check := func(sort string, want, solved bool) {
		t.Helper()
		rec := getImageWithHeaders(router, "/?sort="+sort, "", map[string]string{"X-Goose-Page": "true"})
		var page struct {
			Props struct {
				Topics []struct {
					ID     uint64
					Solved bool
				}
				Tabs []struct {
					Key    string
					Active bool
				}
			}
		}
		if err := json.Unmarshal(rec.Body.Bytes(), &page); err != nil || rec.Code != 200 {
			t.Fatalf("home=%d %.300s", rec.Code, rec.Body.String())
		}
		found, active := false, false
		for _, tab := range page.Props.Tabs {
			if tab.Key == sort && tab.Active {
				active = true
			}
		}
		for _, item := range page.Props.Topics {
			if item.ID == article && sort != "latest" {
				t.Fatalf("article leaked into %s", sort)
			}
			if item.ID == id {
				found = true
				if item.Solved != solved {
					t.Errorf("sort %s solved=%v", sort, item.Solved)
				}
			}
		}
		if !active || found != want {
			t.Fatalf("sort=%s active=%v found=%v want=%v", sort, active, found, want)
		}
	}
	check("latest", true, false)
	check("unsolved", true, false)
	check("solved", false, false)
	if rec := serveJSON(router, "/api/forum/posts/solution", fmt.Sprintf(`{"postId":%d,"solved":true}`, id+2), contractSessionToken(t, owner)); rec.Code != 200 || decodeContractEnvelope(t, rec).Code != 0 {
		t.Fatalf("update=%d %s", rec.Code, rec.Body.String())
	}
	check("latest", true, true)
	check("unsolved", false, false)
	check("solved", true, true)
}

func TestQuestionResolutionCategoryPagination(t *testing.T) {
	setupHTTPContractTest(t)
	conn := setupAgentForumTestDB(t)
	router := agentForumRouter()
	router.GET("/c/:slug/:id/l/:sort", middleware.JWTAuth, forum.Category)
	owner := createHTTPContractUser(t, conn, contractTestID())
	catID := contractTestID()
	if err := conn.Create(&category.Entity{Id: catID, Name: "Questions", Slug: "questions"}).Error; err != nil {
		t.Fatal(err)
	}
	hotdataserve.ClearCategoryCache()
	hotdataserve.ClearTopicListCache()
	t.Cleanup(hotdataserve.ClearTopicListCache)
	t.Cleanup(hotdataserve.ClearCategoryCache)
	for i := 0; i < 26; i++ {
		id := contractTestID()
		createContractPublishedTopic(t, conn, id, id+1, owner.Id)
		if i != 21 {
			if err := conn.Table("posts").Where("id = ?", id+1).Update("content_type", posts.ContentTypeQuestion).Error; err != nil {
				t.Fatal(err)
			}
		}
		if i == 22 {
			if err := topics.SetSolvedTx(conn, id, true); err != nil {
				t.Fatal(err)
			}
		}
		if i == 23 {
			if err := conn.Table("posts").Where("id = ?", id+1).Update("visibility_status", posts.VisibilityUserDeleted).Error; err != nil {
				t.Fatal(err)
			}
		}
		if i == 24 {
			if err := conn.Table("topics").Where("id = ?", id).Update("topic_type", topics.TopicTypeWiki).Error; err != nil {
				t.Fatal(err)
			}
		}
		if i != 25 {
			if err := conn.Create(&topicCategoryIndex.Entity{TopicId: id, CategoryId: catID, Effective: 1}).Error; err != nil {
				t.Fatal(err)
			}
		}
	}
	path := fmt.Sprintf("/c/questions/%d/l/unsolved", catID)
	seen := map[uint64]bool{}
	for page, size := range []int{20, 1} {
		rec := getImageWithHeaders(router, path, "", map[string]string{"X-Goose-Page": "true"})
		var data struct{ Props forum.CategoryPageProps }
		if err := json.Unmarshal(rec.Body.Bytes(), &data); err != nil || rec.Code != 200 {
			t.Fatalf("category %d %.200s", rec.Code, rec.Body.String())
		}
		props := data.Props
		if len(props.Topics) != size || props.Pagination.HasNext != (page == 0) || props.Sort != "unsolved" {
			t.Fatalf("page=%d count=%d pagination=%#v", page, len(props.Topics), props.Pagination)
		}
		for _, item := range props.Topics {
			if item.Solved || item.ContentType != posts.ContentTypeQuestion || seen[item.ID] {
				t.Fatalf("wrong category row %d", item.ID)
			}
			seen[item.ID] = true
		}
		if page == 0 && props.Pagination.NextURL != path+"?page=2" {
			t.Fatalf("next=%s", props.Pagination.NextURL)
		}
		path = props.Pagination.NextURL
	}
}

func TestQuestionResolutionFirstPostIdentity(t *testing.T) {
	setupHTTPContractTest(t)
	conn := setupAgentForumTestDB(t)
	owner := createHTTPContractUser(t, conn, contractTestID())
	for _, sort := range []string{topics.SortUnsolved, topics.SortSolved} {
		validID := contractTestID()
		for i := 0; i < 7; i++ {
			id := contractTestID()
			if i == 0 {
				id = validID
			}
			createContractPublishedTopic(t, conn, id, id+1, owner.Id)
			values := map[string]any{"content_type": posts.ContentTypeQuestion}
			switch i {
			case 1:
				// Both IDs occur in the question index, but not as this pair.
				if err := conn.Table("topics").Where("id = ?", id).Update("first_post_id", validID+1).Error; err != nil {
					t.Fatal(err)
				}
			case 2:
				values["post_no"] = 2
			case 3:
				values["deleted_at"] = contractInteractionTime
			case 4:
				values["process_status"] = posts.ProcessStatusPending
			case 5:
				values["retention_status"] = posts.RetentionPurged
			case 6:
				values["visibility_status"] = posts.VisibilityUserDeleted
			}
			if err := conn.Table("posts").Where("id = ?", id+1).Updates(values).Error; err != nil {
				t.Fatal(err)
			}
			if sort == topics.SortSolved {
				if err := topics.SetSolvedTx(conn, id, true); err != nil {
					t.Fatal(err)
				}
			}
		}
		page := topics.Page(topics.PageQuery{FilterStatus: true, UserId: owner.Id, Page: 1, PageSize: 1, Sort: sort})
		if len(page.Data) != 1 || page.Data[0].Id != validID || page.HasNext {
			t.Fatalf("%s: only the matching, visible first post should qualify", sort)
		}
	}
}
