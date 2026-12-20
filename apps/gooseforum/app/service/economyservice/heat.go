package economyservice

import (
	"context"
	"errors"
	"fmt"
	"strings"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/economyconfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/rewardevent"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

type PromotedTopic struct {
	ID    uint64 `json:"id"`
	Title string `json:"title"`
}

// A separate labelled shelf avoids inventing likes or changing organic ranks.
// The payload contains no purchaser or author ID, even for public profiles.
func visible(tx *gorm.DB) *gorm.DB {
	return tx.Table("topics AS t").Where(topics.PublicScopePredicate("t")).Where(topics.FirstPostVisiblePredicate("t")).
		Where("t.retention_status <> ? AND t.user_id IN (?)", topics.RetentionPurged, users.EligibleIDsQueryTx(tx))
}

func Spotlight(db *gorm.DB, now time.Time) ([]PromotedTopic, error) {
	var list []PromotedTopic
	err := visible(db).Joins("JOIN reward_boosts b ON b.topic_id=t.id").
		Select("t.id,t.title").Where("b.status = ? AND b.expires_at > ?", s.Booked, now.UTC()).
		Group("t.id,t.title").Order("SUM(b.amount) DESC,t.id DESC").Limit(6).Scan(&list).Error
	return list, err
}

func (svc *Service) Heat(ctx context.Context, uid, topicID uint64, amount int64, key string) (string, error) {
	if economyconfig.Paused() {
		return "", ErrInactive
	}
	if !s.ValidHeat(amount) || topicID == 0 || strings.TrimSpace(key) == "" || len(key) > 100 {
		return "", s.ErrInvalid
	}
	if err := svc.eligible(ctx, uid); err != nil {
		return "", err
	}
	db := svc.DB.WithContext(ctx)
	key = fmt.Sprintf("heat:%d:%s", uid, key)
	var row rewardevent.Boost
	if err := db.Where("key = ?", key).Limit(1).Find(&row).Error; err != nil {
		return "", err
	}
	if row.ID == 0 {
		var owner uint64
		if err := visible(db).Select("t.user_id").Where("t.id = ?", topicID).Scan(&owner).Error; err != nil {
			return "", err
		}
		if owner == 0 {
			return "", s.ErrInvalid
		}
		request := rewardevent.Boost{Key: key, UserID: uid, AuthorID: owner, TopicID: topicID, Amount: amount, Status: rewardevent.Pending, ExpiresAt: time.Now().UTC().Add(24 * time.Hour)}
		if err := db.Clauses(clause.OnConflict{DoNothing: true}).Create(&request).Error; err != nil {
			return "", err
		}
		if err := db.Where("key = ?", key).Take(&row).Error; err != nil {
			return "", err
		}
	}
	if row.UserID != uid || row.TopicID != topicID || row.Amount != amount {
		return "", s.ErrConflict
	}
	return svc.processHeat(ctx, row)
}

func (svc *Service) processHeat(ctx context.Context, row rewardevent.Boost) (string, error) {
	db := svc.DB.WithContext(ctx)
	if row.Status == rewardevent.Pending {
		payment, err := svc.Credit(ctx, s.CreditRequest{Action: s.Heat, Key: row.Key, UserID: row.UserID, AuthorID: row.AuthorID, Amount: row.Amount})
		if err != nil {
			return "", err
		}
		err = db.Transaction(func(tx *gorm.DB) error {
			if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).Take(&row, row.ID).Error; err != nil {
				return err
			}
			if row.Status != rewardevent.Pending {
				return nil
			}
			switch payment.Status {
			case s.Booked:
				var count int64
				if err := visible(tx).Where("t.id = ? AND t.user_id = ?", row.TopicID, row.AuthorID).Count(&count).Error; err != nil {
					return err
				}
				row.Status = s.Booked
				if count == 0 || !time.Now().Before(row.ExpiresAt) {
					row.Status = s.Refunding
				}
			case s.Declined:
				row.Status = s.Declined
			default:
				return s.ErrConflict
			}
			return tx.Model(&row).Update("status", row.Status).Error
		})
		if err != nil {
			return "", err
		}
	}
	if row.Status == s.Refunding {
		out, err := svc.Credit(ctx, s.CreditRequest{Action: s.Refund, Kind: s.Heat, Key: row.Key, UserID: row.UserID, Reason: "boost unavailable"})
		if err != nil {
			return "", err
		}
		if out.Status != s.Booked {
			return "", s.ErrConflict
		}
		row.Status = s.Refunded
		if err := db.Model(&row).Update("status", s.Refunded).Error; err != nil {
			return "", err
		}
	}
	return row.Status, nil
}

func (svc *Service) RecoverHeat(ctx context.Context) error {
	var failures []error
	var after uint64
	for {
		var rows []rewardevent.Boost
		if err := svc.DB.WithContext(ctx).Where("id > ? AND status IN ?", after, []string{rewardevent.Pending, s.Refunding}).Order("id").Limit(100).Find(&rows).Error; err != nil {
			return err
		}
		for _, row := range rows {
			if _, err := svc.processHeat(ctx, row); err != nil {
				failures = append(failures, err)
			}
			after = row.ID
		}
		if len(rows) < 100 {
			return errors.Join(failures...)
		}
	}
}
