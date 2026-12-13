package users

import (
	"context"
	"fmt"
	"gorm.io/gorm"

	db "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
)

// FilterEligibleFeedAuthors rechecks current account and both block directions.
// The returned map never discloses which direction caused an exclusion.
func FilterEligibleFeedAuthors(ctx context.Context, viewer uint64, ids []uint64) (map[uint64]bool, error) {
	allowed := map[uint64]bool{}
	if len(ids) == 0 {
		return allowed, nil
	}
	if len(ids) > 300 {
		return nil, fmt.Errorf("feed author batch exceeds bound")
	}
	var active []uint64
	err := FeedAuthorsQuery(db.ConnectContext(ctx), viewer).Where("users.id IN ?", ids).Find(&active).Error
	if err != nil {
		return nil, err
	}
	for _, id := range active {
		if id != viewer {
			allowed[id] = true
		}
	}
	return allowed, nil
}

// EligibleIDsQuery is the identity owner's scalar query for internal content
// projections. It contains no profile, credentials or relationship details.
func EligibleIDsQuery(ctx context.Context) *gorm.DB {
	return EligibleIDsQueryTx(db.ConnectContext(ctx))
}

// EligibleIDsQueryTx keeps the owner filter on the calling connection and
// dialect. Do not import the outer query's table, joins or conditions.
func EligibleIDsQueryTx(tx *gorm.DB) *gorm.DB {
	return tx.Session(&gorm.Session{NewDB: true}).Model(&EntityComplete{}).Select("id").Where("is_frozen = ?", StatusNormal)
}

// FeedActorEligibleTx checks the persistent identity state even after temporary
// feed deletion fences have expired. Retained content may still be moderated.
func FeedActorEligibleTx(tx *gorm.DB, uid uint64) (bool, error) {
	var ids []uint64
	err := tx.Model(&EntityComplete{}).Select("id").Where("id = ? AND is_frozen = ?", uid, StatusNormal).Limit(1).Find(&ids).Error
	return len(ids) == 1, err
}

// FeedAuthorsQuery composes the same scalar owner query on a transaction or dialect.
func FeedAuthorsQuery(conn *gorm.DB, viewer uint64) *gorm.DB {
	return conn.Session(&gorm.Session{NewDB: true}).Model(&EntityComplete{}).Select("users.id").Where("users.is_frozen = ?", StatusNormal).Where("users.id <> ?", viewer).Where("NOT EXISTS (SELECT 1 FROM user_blocks b WHERE (b.owner_id = ? AND b.target_user_id = users.id) OR (b.target_user_id = ? AND b.owner_id = users.id))", viewer, viewer)
}
