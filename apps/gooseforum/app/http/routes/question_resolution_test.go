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

func TestQuestionResolutionHTTP(t *testing.T) {
	setupHTTPContractTest(t)
	conn := setupAgentForumTestDB(t)
	router := agentForumRouter()
	router.GET("/p/post/:id", middleware.JWTAuth, forum.TopicDetail)
	owner := createHTTPContractUser(t, conn, contractTestID())
	peer := createHTTPContractUser(t, conn, contractTestID())
	token := contractSessionToken(t, owner)
	other := contractSessionToken(t, peer)
	id := contractTestID()
	createContractPublishedTopic(t, conn, id, id+1, owner.Id)
	update := func(table string, key uint64, changes map[string]any) {
		t.Helper()
		if err := conn.Table(table).Where("id = ?", key).Updates(changes).Error; err != nil {
			t.Fatal(err)
		}
	}
	const path = "/api/forum/topics/solution"
	set := func(user string, value bool, want string) {
		t.Helper()
		rec := serveJSON(router, path, fmt.Sprintf(`{"topicId":%d,"solved":%t}`, id, value), user)
		if rec.Code != http.StatusOK {
			t.Fatalf("status=%d %s", rec.Code, rec.Body.String())
		}
		env := decodeContractEnvelope(t, rec)
		if want != "" {
			assertFixtureEnvelope(t, env, contractFixture(t, "admin-topic-delete-operation-denied.json"))
			if env.Code == 0 || env.MessageCode != want {
				t.Fatalf("expected %s: %s", want, rec.Body.String())
			}
		} else if env.Code != 0 || string(env.Result) != "true" {
			t.Fatalf("expected successful mutation: %s", rec.Body.String())
		} else {
			assertFixtureEnvelope(t, env, contractFixture(t, "result-true.json"))
		}
	}
	detail := func(user string, solved, allowed bool) {
		t.Helper()
		rec := getTopicPage(router, id, user)
		var page struct {
			Props struct {
				Topic       struct{ Solved *bool }
				Permissions struct{ CanSetSolved *bool }
			}
		}
		if err := json.Unmarshal(rec.Body.Bytes(), &page); err != nil || rec.Code != 200 || page.Props.Topic.Solved == nil || *page.Props.Topic.Solved != solved || page.Props.Permissions.CanSetSolved == nil || *page.Props.Permissions.CanSetSolved != allowed {
			t.Fatalf("detail want solved=%v allowed=%v, got %d %.500s", solved, allowed, rec.Code, rec.Body.String())
		}
	}
	const denied = "topic.operationDenied"
	if rec := serveJSON(router, path, fmt.Sprintf(`{"topicId":%d,"solved":true}`, id), ""); rec.Code != 401 {
		t.Fatalf("guest=%d", rec.Code)
	}
	if rec := serveJSON(router, path, fmt.Sprintf(`{"topicId":%d}`, id), token); decodeContractEnvelope(t, rec).MessageCode != "common.request.invalidParams" {
		t.Fatalf("missing flag: %s", rec.Body.String())
	}
	set(token, true, denied) // not a question
	update("posts", id+1, map[string]any{"content_type": posts.ContentTypeQuestion})
	detail(token, false, false)
	set(token, true, denied)
	createContractReplyPost(t, conn, id+2, id, owner.Id)
	set(token, true, denied) // self reply
	update("posts", id+2, map[string]any{"user_id": peer.Id, "process_status": posts.ProcessStatusPending})
	set(token, true, denied)
	update("posts", id+2, map[string]any{"process_status": 0, "visibility_status": posts.VisibilityUserDeleted})
	set(token, true, denied)
	update("posts", id+2, map[string]any{"visibility_status": posts.VisibilityActive})
	set(other, true, denied)
	detail(other, false, false)
	detail(token, false, true)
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
		set(token, true, denied)
		update("topics", id, map[string]any{tc.column: tc.good})
	}
	update("posts", id+1, map[string]any{"process_status": posts.ProcessStatusPending})
	set(token, true, denied)
	update("posts", id+1, map[string]any{"process_status": posts.ProcessStatusNormal})
	before := topics.Get(id)
	set(token, true, "")
	set(token, true, "")
	detail(token, true, true)
	detail(other, true, false)
	if !topics.Get(id).UpdatedAt.Equal(before.UpdatedAt) {
		t.Fatal("changing resolution must not bump the topic")
	}
	// A withdrawn answer cannot trap the author in the solved state.
	update("posts", id+2, map[string]any{"deleted_at": contractInteractionTime})
	detail(token, true, true)
	set(token, false, "")
	set(token, false, "")
	set(token, true, denied)
	detail(token, false, false)
	// A persona is display-only, not a new owner. A regular reply or an
	// answer explicitly targeting the first post both qualify.
	update("topics", id, map[string]any{"persona_uid": "anon-question"})
	update("posts", id+1, map[string]any{"persona_uid": "anon-question", "is_anonymous": true})
	update("posts", id+2, map[string]any{"deleted_at": nil, "reply_to_post_id": id + 1})
	set(other, true, denied)
	set(token, true, "")
	set(token, false, "")
}

func TestQuestionResolutionPendingRevisionHTTP(t *testing.T) {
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
	// while the published row (and SetSolved) stays on the normal row.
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
	type detailPage struct {
		Props struct {
			Topic struct {
				Title  string
				Solved *bool
			}
			Permissions struct {
				CanSetSolved *bool
				CanPost      *bool
			}
		}
	}
	checkDetail := func(wantSolved, wantAllowed bool) {
		t.Helper()
		rec := getTopicPage(router, id, token)
		var page detailPage
		if err := json.Unmarshal(rec.Body.Bytes(), &page); err != nil || rec.Code != 200 || page.Props.Topic.Title != "Pending title" || page.Props.Topic.Solved == nil || *page.Props.Topic.Solved != wantSolved || page.Props.Permissions.CanSetSolved == nil || *page.Props.Permissions.CanSetSolved != wantAllowed || page.Props.Permissions.CanPost == nil || !*page.Props.Permissions.CanPost {
			t.Fatalf("pending revision detail want solved=%v allowed=%v canPost=true, got %d %.500s", wantSolved, wantAllowed, rec.Code, rec.Body.String())
		}
	}
	checkDetail(false, true)
	rec := serveJSON(router, "/api/forum/topics/solution", fmt.Sprintf(`{"topicId":%d,"solved":true}`, id), token)
	env := decodeContractEnvelope(t, rec)
	if rec.Code != http.StatusOK || env.Code != 0 || string(env.Result) != "true" {
		t.Fatalf("set solved during pending revision: %d %s", rec.Code, rec.Body.String())
	}
	checkDetail(true, true)
	rec = serveJSON(router, "/api/forum/topics/solution", fmt.Sprintf(`{"topicId":%d,"solved":false}`, id), token)
	env = decodeContractEnvelope(t, rec)
	if rec.Code != http.StatusOK || env.Code != 0 || string(env.Result) != "true" {
		t.Fatalf("reopen during pending revision: %d %s", rec.Code, rec.Body.String())
	}
	checkDetail(false, true)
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
	if rec := serveJSON(router, "/api/forum/topics/solution", fmt.Sprintf(`{"topicId":%d,"solved":true}`, id), contractSessionToken(t, owner)); rec.Code != 200 || decodeContractEnvelope(t, rec).Code != 0 {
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
