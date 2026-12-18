package pk

import (
	"testing"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
)

// review: CleanupOldFetchLogs 必须 Unscoped 物理删除，否则软删的 stale running 行
// 仍占用 running_key 唯一索引（uniq_pk_fetch_log_running_key），同 calendar 的
// 新 CreateFetchLog 会唯一冲突。
func TestCleanupOldFetchLogsPhysicallyRemovesStaleRunningRow(t *testing.T) {
	conn := dbconnect.Connect()
	if err := conn.AutoMigrate(&FetchLogEntity{}); err != nil {
		t.Fatalf("migrate fetch log: %v", err)
	}
	const calendarID = uint64(982001)

	created, err := CreateFetchLog(calendarID)
	if err != nil {
		t.Fatalf("CreateFetchLog: %v", err)
	}
	t.Cleanup(func() {
		if err := conn.Unscoped().Delete(&FetchLogEntity{Id: created.Id}).Error; err != nil {
			t.Errorf("remove test row: %v", err)
		}
	})
	// 回拨创建和开始时间，模拟长期未活动的运行。
	// 注意：created_at 带 `<-:create` 标签，gorm 会过滤对该列的 Update，
	// 必须走原始 SQL 才能回拨（review P2 测试修正）。
	past := time.Now().Add(-31 * 24 * time.Hour)
	if err := conn.Exec(
		"UPDATE "+fetchLogTableName+" SET created_at = ?, started_at = ? WHERE id = ?",
		past, past, created.Id,
	).Error; err != nil {
		t.Fatalf("backdate created_at: %v", err)
	}

	if err := CleanupOldFetchLogs(); err != nil {
		t.Fatalf("CleanupOldFetchLogs: %v", err)
	}

	// 物理删除：Unscoped 也查不到残留行。
	var remain int64
	if err := conn.Unscoped().Table(fetchLogTableName).Where("id = ?", created.Id).Count(&remain).Error; err != nil {
		t.Fatalf("count remaining: %v", err)
	}
	if remain != 0 {
		t.Fatalf("stale fetch log row still present after cleanup: %d rows", remain)
	}

	// running_key 唯一索引已释放：同一 calendar 可重新创建 running 日志。
	recreated, err := CreateFetchLog(calendarID)
	if err != nil {
		t.Fatalf("CreateFetchLog after cleanup: %v (running_key unique index still occupied?)", err)
	}
	t.Cleanup(func() {
		if err := conn.Unscoped().Delete(&FetchLogEntity{Id: recreated.Id}).Error; err != nil {
			t.Errorf("remove test row: %v", err)
		}
	})
}

// A reclaimed log keeps its old creation time but must survive cleanup both while
// the fresh lease is active and after the resumed sync records its result.
func TestCleanupOldFetchLogsKeepsRecentlyResumedRun(t *testing.T) {
	conn := dbconnect.Connect()
	if err := conn.AutoMigrate(&FetchLogEntity{}); err != nil {
		t.Fatalf("migrate fetch log: %v", err)
	}
	const calendarID = uint64(982002)
	run, err := CreateFetchLogForAudience(AudienceGraduate, calendarID)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() {
		if err := conn.Unscoped().Delete(&FetchLogEntity{Id: run.Id}).Error; err != nil {
			t.Errorf("remove test row: %v", err)
		}
	})
	past := time.Now().Add(-31 * 24 * time.Hour)
	if err := conn.Exec(
		"UPDATE "+fetchLogTableName+" SET created_at = ?, started_at = ?, finished_at = ?, status = ?, running_key = NULL WHERE id = ?",
		past, past, past, FetchStatusFailed, run.Id,
	).Error; err != nil {
		t.Fatal(err)
	}
	claimed, err := ClaimFetchLog(run.Id, FetchStatusFailed, run.LeaseVersion)
	if err != nil || !claimed {
		t.Fatalf("claim resumed run: claimed=%t err=%v", claimed, err)
	}
	if err := CleanupOldFetchLogs(); err != nil {
		t.Fatal(err)
	}
	resumed, ok := LatestFetchLogByAudienceCalendar(AudienceGraduate, calendarID)
	if !ok || resumed.Id != run.Id || resumed.Status != FetchStatusRunning {
		t.Fatalf("cleanup discarded active resumed run: ok=%t log=%+v", ok, resumed)
	}

	now := time.Now()
	resumed.Status = FetchStatusCompleted
	resumed.FinishedAt = &now
	resumed.RowsWritten = 7
	if err := SaveFetchLog(&resumed); err != nil {
		t.Fatal(err)
	}
	if err := CleanupOldFetchLogs(); err != nil {
		t.Fatal(err)
	}
	completed, ok := LatestFetchLogByAudienceCalendar(AudienceGraduate, calendarID)
	if !ok || completed.Status != FetchStatusCompleted || completed.RowsWritten != 7 {
		t.Fatalf("cleanup discarded completed resumed run: ok=%t log=%+v", ok, completed)
	}
}

func TestCleanupOldFetchLogsTerminalRows(t *testing.T) {
	conn := dbconnect.Connect()
	if err := conn.AutoMigrate(&FetchLogEntity{}); err != nil {
		t.Fatal(err)
	}

	now := time.Now()
	old := now.Add(-31 * 24 * time.Hour)
	recent := now.Add(-24 * time.Hour)
	for _, tc := range []struct {
		name       string
		finishedAt time.Time
		wantCount  int64
	}{
		{name: "recent finish is retained", finishedAt: recent, wantCount: 1},
		{name: "stale finish is physically deleted", finishedAt: old, wantCount: 0},
	} {
		t.Run(tc.name, func(t *testing.T) {
			// Seed the completed row directly so claiming a lease cannot refresh StartedAt.
			row := FetchLogEntity{
				Audience:   string(AudienceGraduate),
				CalendarId: 982003,
				Status:     FetchStatusCompleted,
				CreatedAt:  old,
				StartedAt:  &old,
				FinishedAt: &tc.finishedAt,
			}
			if err := conn.Create(&row).Error; err != nil {
				t.Fatal(err)
			}
			t.Cleanup(func() {
				if err := conn.Unscoped().Delete(&row).Error; err != nil {
					t.Errorf("remove test row: %v", err)
				}
			})

			if err := CleanupOldFetchLogs(); err != nil {
				t.Fatal(err)
			}
			var count int64
			if err := conn.Unscoped().Model(&FetchLogEntity{}).Where("id = ?", row.Id).Count(&count).Error; err != nil {
				t.Fatal(err)
			}
			if count != tc.wantCount {
				t.Fatalf("rows after cleanup = %d, want %d", count, tc.wantCount)
			}
		})
	}
}
