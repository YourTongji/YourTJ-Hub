// Package academy owns stable course identities, versioned teaching facts and
// review attribution. The legacy course and scheduling tables remain the
// compatibility interfaces for existing clients during migration.
package academy

import (
	_ "embed"
	"errors"
	"fmt"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/pk"
	"gorm.io/gorm"
)

//go:embed schema.sql
var schema string

//go:embed projection.sql
var projection string

//go:embed publish.sql
var publish string

func Install(db *gorm.DB) error {
	return db.Transaction(func(tx *gorm.DB) error {
		if err := tx.Exec("SELECT pg_advisory_xact_lock(17980442)").Error; err != nil {
			return err
		}
		if err := pk.InstallArchive(tx); err != nil {
			return err
		}
		if err := tx.Exec(schema).Error; err != nil {
			return fmt.Errorf("academy schema: %w", err)
		}
		return tx.Exec(projection).Error
	})
}

type Batch struct {
	ID          uint64 `json:"id"`
	Audience    string `json:"audience"`
	CalendarID  uint64 `json:"calendarId"`
	RowCount    int    `json:"rows"`
	PageCount   int    `json:"pages"`
	Fingerprint string `json:"-"`
}

func Active(tx *gorm.DB, audience string, calendar uint64) (b Batch, err error) {
	err = tx.Table("academy_batch").Where("audience=? AND calendar_id=? AND active", audience, calendar).Limit(1).Find(&b).Error
	return
}

// PublishTx runs after the compatibility schedule and roster are complete,
// in the same transaction. An expired fetch must not replace a later import.
func PublishTx(tx *gorm.DB, audience pk.Audience, calendar uint64, pages, expectedRows int, previous uint64) (Batch, error) {
	b := Batch{Audience: string(audience), CalendarID: calendar, PageCount: pages}
	if !audience.Valid() || calendar == 0 || pages < 1 || expectedRows < 1 {
		return b, errors.New("invalid academic scope")
	}
	active, err := LockScope(tx, audience, calendar, previous)
	if err != nil {
		return b, err
	}
	digest, err := snapshotDigest(tx, audience, calendar, expectedRows)
	if err != nil {
		return b, err
	}
	if active.Fingerprint == digest {
		return active, pk.SaveArchiveTx(tx, audience, calendar, active.ID)
	}
	b.Fingerprint = digest
	b.RowCount = expectedRows
	err = tx.Raw(`INSERT INTO academy_batch(audience,calendar_id,source,fingerprint,parser_version,rule_version,page_count,row_count)
    VALUES(?,?,'onesystem',?,1,1,?,?) RETURNING id`, audience, calendar, b.Fingerprint, pages, b.RowCount).Scan(&b.ID).Error
	if err != nil {
		return b, err
	}
	if err = tx.Exec("CREATE TEMP TABLE academy_pending ON COMMIT DROP AS SELECT ?::bigint id,NULLIF(?::bigint,0) previous", b.ID, previous).Error; err != nil {
		return b, err
	}
	if err = tx.Exec(publish).Error; err != nil {
		return b, err
	}
	return b, pk.SaveArchiveTx(tx, audience, calendar, b.ID)
}

func Bootstrap(tx *gorm.DB) error {
	terms, err := pk.CatalogTerms(tx)
	if err != nil {
		return err
	}
	for _, term := range terms {
		active, err := Active(tx, term.Audience, term.ExternalId)
		if err != nil {
			return err
		}
		if active.ID != 0 {
			continue
		}
		rows, err := pk.ListCourseDetailsByAudienceCalendarTx(tx, pk.Audience(term.Audience), term.ExternalId)
		if err != nil {
			return err
		}
		if _, err := PublishTx(tx, pk.Audience(term.Audience), term.ExternalId, 1, len(rows), 0); err != nil {
			return err
		}
	}
	return nil
}

//go:embed align.sql
var align string

// Rebuild is an explicit offline command. Normal catalog refreshes never
// reassign a historical target or create a fictional section.
func Rebuild(db *gorm.DB) error {
	return db.Transaction(func(tx *gorm.DB) error {
		if err := tx.Exec("SELECT pg_advisory_xact_lock(17980442)").Error; err != nil {
			return err
		}
		var missingEvidence bool
		if err := tx.Raw(`SELECT EXISTS(SELECT FROM course_review WHERE source='legacy-import')
        AND NOT EXISTS(SELECT FROM academy_evidence WHERE source='jcourse')`).Scan(&missingEvidence).Error; err != nil {
			return err
		}
		if missingEvidence {
			return errors.New("import the original course evidence before rebuilding legacy reviews")
		}
		if err := Bootstrap(tx); err != nil {
			return err
		}
		if err := tx.Exec(align).Error; err != nil {
			return err
		}
		var missing int64
		if err := tx.Raw("SELECT count(*) FROM course_review r LEFT JOIN academy_review_target t ON r.id=t.review_id WHERE t.review_id IS NULL").Scan(&missing).Error; err != nil {
			return err
		}
		if missing != 0 {
			return errors.New("incomplete review attribution")
		}
		return nil
	})
}

// A failed staging run leaves the previous publication intact. Never trust
// partial legacy data without matching the complete sealed term.
func MatchesPublication(tx *gorm.DB, audience pk.Audience, calendar uint64) (bool, error) {
	var active Batch
	if err := tx.Table("academy_batch").Where("audience=? AND calendar_id=? AND active AND sealed_at IS NOT NULL", audience, calendar).Limit(1).Find(&active).Error; err != nil {
		return false, err
	}
	if active.ID == 0 {
		return false, nil
	}
	digest, err := snapshotDigest(tx, audience, calendar, active.RowCount)
	return digest == active.Fingerprint, err
}

func snapshotDigest(tx *gorm.DB, audience pk.Audience, calendar uint64, expectedRows int) (string, error) {
	if err := pk.StageCatalogTx(tx, audience, calendar); err != nil {
		return "", err
	}
	var check struct {
		N          int
		UniqueRows int
		Bad        int
		Digest     string
	}
	err := tx.Raw(`SELECT count(*) n,count(DISTINCT external_id) unique_rows,
    count(*) FILTER (WHERE external_id<=0 OR academy_key(title)='' OR credit<0 OR credit::numeric*10<>credit_x10) bad,
    encode(sha256(convert_to(string_agg(((to_jsonb(i)-'details')||jsonb_build_object('details',i.details-'capacity'-'enrolled'))::text,E'\n' ORDER BY external_id),'UTF8')),'hex') digest
    FROM academy_input i`).Scan(&check).Error
	if err != nil {
		return "", err
	}
	if check.N != expectedRows || check.N != check.UniqueRows || check.Bad > 0 {
		return "", fmt.Errorf("academic snapshot rejected: expected=%d rows=%d unique=%d invalid=%d", expectedRows, check.N, check.UniqueRows, check.Bad)
	}
	return check.Digest, nil
}

func RefreshCardsTx(tx *gorm.DB) error { return tx.Exec("SELECT academy_refresh('{}')").Error }
