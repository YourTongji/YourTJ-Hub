package routes

import (
	"fmt"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/preferences"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/fileUsage"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/fileusageservice"
	"github.com/gin-gonic/gin"
)

func getImageWithHeaders(router http.Handler, path, token string, headers map[string]string) *httptest.ResponseRecorder {
	req := httptest.NewRequest(http.MethodGet, path, nil)
	if token != "" {
		req.Header.Set("Authorization", "Bearer "+token)
	}
	for k, v := range headers {
		req.Header.Set(k, v)
	}
	rec := httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	return rec
}

func TestFileImageETagAndNotModified(t *testing.T) {
	conn, router, _ := setupAIModerationContractTest(t, nil)
	owner := createHTTPContractUser(t, conn, contractTestID())
	ownerToken := contractSessionToken(t, owner)
	image, name := saveContractImage(t, owner.Id)
	if err := fileusageservice.AddUploadOwner(owner.Id, name); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { conn.Where("file_name = ?", name).Delete(&fileUsage.Entity{}) })

	// Private orphan upload: owner preview never exposes ETag and ignores If-None-Match.
	priv := getImageWithHeaders(router, image, ownerToken, map[string]string{"If-None-Match": "*"})
	if priv.Code != http.StatusOK || priv.Header().Get("Cache-Control") != "private, no-store" || priv.Header().Get("ETag") != "" {
		t.Fatalf("private preview = %d cache=%q etag=%q, want 200 private, no-store without ETag",
			priv.Code, priv.Header().Get("Cache-Control"), priv.Header().Get("ETag"))
	}

	denied := getImageWithHeaders(router, image, "", map[string]string{"Range": "bytes=1-3"})
	if denied.Code != http.StatusNotFound {
		t.Fatalf("private range leaked: %d", denied.Code)
	}
	part := getImageWithHeaders(router, image, ownerToken, map[string]string{"Range": "bytes=1-3"})
	if part.Code != http.StatusPartialContent || part.Body.String() != priv.Body.String()[1:4] || part.Header().Get("Cache-Control") != "private, no-store" {
		t.Fatalf("private range status=%d size=%d", part.Code, part.Body.Len())
	}
	// Publish the image into a topic => public, max-age=300 + ETag.
	ref := fileUsage.Entity{
		FileName:   name,
		TargetType: fileUsage.TargetTopic,
		TargetId:   contractTestID(),
		UserId:     owner.Id,
		UsageType:  fileUsage.UsageInlineImage,
		Status:     fileUsage.UsageStatusActive,
	}
	if err := conn.Create(&ref).Error; err != nil {
		t.Fatal(err)
	}
	first := getImage(router, image, "")
	if first.Code != http.StatusOK {
		t.Fatalf("first public read = %d, want 200", first.Code)
	}
	etag := first.Header().Get("ETag")
	for _, tc := range []struct {
		value, ifRange string
		status         int
	}{{"bytes=0-1", etag, 206}, {"bytes=0-1", "\"stale\"", 200}, {"bytes=999999999-", etag, 416}, {"bytes=0-1,2-3", etag, 200}} {
		r := getImageWithHeaders(router, image, "", map[string]string{"Range": tc.value, "If-Range": tc.ifRange})
		if r.Code != tc.status || (tc.status == 206 && (r.Body.String() != first.Body.String()[:2] || r.Header().Get("ETag") != etag)) {
			t.Fatalf("range %s got %d", tc.value, r.Code)
		}
	}
	if etag == "" || first.Header().Get("Cache-Control") != "public, max-age=300" {
		t.Fatalf("first public headers: Cache-Control=%q ETag=%q", first.Header().Get("Cache-Control"), etag)
	}

	// Strong match, weak match, and comma-separated list all return 304 without body.
	for _, header := range []string{etag, "W/" + etag, `"other", ` + etag} {
		reval := getImageWithHeaders(router, image, "", map[string]string{"If-None-Match": header})
		if reval.Code != http.StatusNotModified || reval.Body.Len() != 0 {
			t.Errorf("If-None-Match=%s: status=%d bodyLen=%d, want 304 empty", header, reval.Code, reval.Body.Len())
		}
		if reval.Header().Get("Cache-Control") != "public, max-age=300" || reval.Header().Get("ETag") != etag {
			t.Errorf("If-None-Match=%s: Cache-Control=%q ETag=%q", header, reval.Header().Get("Cache-Control"), reval.Header().Get("ETag"))
		}
	}

	// Mismatched ETag returns full 200.
	miss := getImageWithHeaders(router, image, "", map[string]string{"If-None-Match": `"f-0-0-0"`})
	if miss.Code != http.StatusOK || miss.Body.Len() == 0 {
		t.Fatalf("mismatched ETag: status=%d bodyLen=%d, want 200 with body", miss.Code, miss.Body.Len())
	}

	// Once withdrawn, revalidation with the old ETag must fail with 404 private, no-store.
	if err := conn.Model(&ref).Update("status", fileUsage.UsageStatusRecovering).Error; err != nil {
		t.Fatal(err)
	}
	revoked := getImageWithHeaders(router, image, "", map[string]string{"If-None-Match": etag})
	if revoked.Code != http.StatusNotFound || revoked.Header().Get("Cache-Control") != "private, no-store" || revoked.Header().Get("ETag") != "" {
		t.Fatalf("withdrawn revalidation: status=%d cache=%q etag=%q", revoked.Code, revoked.Header().Get("Cache-Control"), revoked.Header().Get("ETag"))
	}
}

func TestPostImageCacheEndsWithLastPublicReference(t *testing.T) {
	conn, router, _ := setupAIModerationContractTest(t, nil)
	owner := createHTTPContractUser(t, conn, contractTestID())
	image, name := saveContractImage(t, owner.Id)
	t.Cleanup(func() { conn.Where("file_name = ?", name).Delete(&fileUsage.Entity{}) })
	if err := fileusageservice.AddUploadOwner(owner.Id, name); err != nil {
		t.Fatal(err)
	}
	add := func(target, status string, expires *time.Time) *fileUsage.Entity {
		t.Helper()
		ref := &fileUsage.Entity{
			FileName: name, TargetType: target, TargetId: contractTestID(), UserId: owner.Id,
			UsageType: fileUsage.UsageInlineImage, Status: status, ExpiresAt: expires,
		}
		if err := conn.Create(ref).Error; err != nil {
			t.Fatal(err)
		}
		return ref
	}
	short := time.Now().Add(30 * time.Second)
	long := short.Add(time.Minute)
	expired := time.Now().Add(-time.Hour)
	add(fileUsage.TargetPost, fileUsage.UsageStatusPending, nil)
	add(fileUsage.TargetPost, fileUsage.UsageStatusRecovering, nil)
	add(fileUsage.TargetPost, fileUsage.UsageStatusActive, &expired)
	post := add(fileUsage.TargetPost, fileUsage.UsageStatusActive, &long)
	topic := add(fileUsage.TargetTopic, fileUsage.UsageStatusActive, &short)
	check := func(t *testing.T, etag string, want int, until time.Time) string {
		t.Helper()
		latest := int(time.Until(until) / time.Second)
		rec := getImageWithHeaders(router, image, "", map[string]string{"If-None-Match": etag})
		cache := rec.Header().Get("Cache-Control")
		var ttl int
		if _, err := fmt.Sscanf(cache, "public, max-age=%d, must-revalidate", &ttl); err != nil ||
			ttl < int(time.Until(until)/time.Second) || ttl > latest || rec.Code != want ||
			rec.Header().Get("ETag") == "" {
			t.Fatalf("status=%d cache=%q etag=%q, want %d bounded by %s", rec.Code, cache, rec.Header().Get("ETag"), want, until)
		}
		return rec.Header().Get("ETag")
	}
	etag := check(t, "", http.StatusOK, long)
	if err := conn.Model(post).Update("status", fileUsage.UsageStatusRecovering).Error; err != nil {
		t.Fatal(err)
	}
	check(t, etag, http.StatusNotModified, short)
	if err := conn.Model(topic).Update("expires_at", expired).Error; err != nil {
		t.Fatal(err)
	}
	denied := getImageWithHeaders(router, image, "", map[string]string{"If-None-Match": etag})
	if denied.Code != http.StatusNotFound || denied.Header().Get("ETag") != "" || denied.Header().Get("Cache-Control") != "private, no-store" {
		t.Fatalf("expired reference: %d %v", denied.Code, denied.Header())
	}
	// Long-lived assets must still respect a finite deadline, including
	// when refreshing an existing copy with a 304. Their cap is one day.
	for _, tc := range []struct{ target, usage string }{
		{fileUsage.TargetUser, fileUsage.UsageAvatar},
		{fileUsage.TargetSticker, fileUsage.UsageSticker},
	} {
		t.Run(tc.usage, func(t *testing.T) {
			until := time.Now().Add(time.Hour)
			ref := &fileUsage.Entity{
				FileName: name, TargetType: tc.target, TargetId: contractTestID(), UserId: owner.Id,
				UsageType: tc.usage, Status: fileUsage.UsageStatusActive, ExpiresAt: &until,
			}
			if err := conn.Create(ref).Error; err != nil {
				t.Fatal(err)
			}
			t.Cleanup(func() { conn.Delete(ref) })
			tag := check(t, "", http.StatusOK, until)
			check(t, tag, http.StatusNotModified, until)
			if err := conn.Model(ref).Update("expires_at", time.Now().Add(48*time.Hour)).Error; err != nil {
				t.Fatal(err)
			}
			if rec := getImage(router, image, ""); rec.Code != http.StatusOK || rec.Header().Get("Cache-Control") != "public, max-age=86400, must-revalidate" {
				t.Fatalf("long-lived asset: %d %v", rec.Code, rec.Header())
			}
		})
	}
	add(fileUsage.TargetTopic, fileUsage.UsageStatusActive, nil)
	add(fileUsage.TargetPost, fileUsage.UsageStatusActive, &short)
	if rec := getImage(router, image, ""); rec.Code != http.StatusOK || rec.Header().Get("Cache-Control") != "public, max-age=300" {
		t.Fatalf("permanent reference: %d %v", rec.Code, rec.Header())
	}
}

func TestStaticWebPExcludedFromGzipAndVary(t *testing.T) {
	gin.SetMode(gin.TestMode)
	oldEnv := preferences.GetString("app.env", "production")
	oldGzip := preferences.GetBool("server.gzip", true)
	preferences.Set("app.env", "production")
	preferences.Set("server.gzip", true)
	t.Cleanup(func() {
		preferences.Set("app.env", oldEnv)
		preferences.Set("server.gzip", oldGzip)
	})

	router := gin.New()
	assertRouter(router)

	req := httptest.NewRequest(http.MethodGet, "/static/pic/default-avatar.webp", nil)
	req.Header.Set("Accept-Encoding", "gzip")
	rec := httptest.NewRecorder()
	router.ServeHTTP(rec, req)

	if rec.Code != http.StatusOK {
		t.Fatalf("GET /static/pic/default-avatar.webp status = %d, want 200", rec.Code)
	}
	if ce := rec.Header().Get("Content-Encoding"); ce != "" {
		t.Errorf("webp Content-Encoding = %q, want empty (already compressed)", ce)
	}
	if vary := rec.Header().Get("Vary"); vary != "" {
		t.Errorf("webp Vary = %q, want empty", vary)
	}
	if cc := rec.Header().Get("Cache-Control"); cc != "public, max-age=18144000" {
		t.Errorf("webp Cache-Control = %q, want public, max-age=18144000", cc)
	}
}
