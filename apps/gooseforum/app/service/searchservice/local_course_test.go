package searchservice

import "testing"

func TestLocalCourseSearchNeedsNoOutbox(t *testing.T) {
	SetLocalCourseSearch(true)
	t.Cleanup(func() { SetLocalCourseSearch(false) })
	if err := EnqueueCourseSearchTask(nil, 1); err != nil {
		t.Fatal(err)
	}
	if err := RunCourseSearchTask(t.Context(), nil); err != nil {
		t.Fatal(err)
	}
}
