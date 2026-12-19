package economyservice

import (
	"context"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"regexp"
	"strings"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/economyconfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/rewardevent"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/permission"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/xpservice"
	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

var ErrOperator = errors.New("authorized rewards operator required")

// Operation is for the restricted Hub CLI only. This is never a wire DTO.
type Operation struct {
	Action, Key, Reason, PR, SKU, Digest string
	Actor, User, FactID, Before          uint64
	Amount                               int64
	At                                   time.Time
}

func (svc *Service) operator(ctx context.Context, id uint64) error {
	var actor users.EntityComplete
	db := svc.DB.WithContext(ctx)
	if id == 0 {
		return ErrOperator
	}
	if err := db.Where("id = ?", id).Take(&actor).Error; err != nil {
		return ErrOperator
	}
	if !xpservice.EligibleForXP(actor, svc.Security) || actor.RoleId == 0 || !permission.CheckRoleTx(db, actor.RoleId, permission.Admin) {
		return ErrOperator
	}
	return nil
}

func (svc *Service) Operate(ctx context.Context, op Operation) (any, error) {
	if !economyconfig.Enabled() {
		return nil, ErrInactive
	}
	if err := svc.operator(ctx, op.Actor); err != nil {
		return nil, err
	}
	switch op.Action {
	case "preview":
		return svc.Preview(ctx, op.At)
	case "stage":
		return nil, svc.Stage(ctx, op.At, op.Digest, op.Actor)
	case "resume":
		return nil, svc.Resume(ctx, op.Digest)
	case "reconcile":
		report, err := svc.Reconcile(ctx)
		return map[string]int64{"drift": report.Drift, "total": report.Total}, err
	case "audit":
		out, err := svc.Credit(ctx, s.CreditRequest{Action: s.Audit, ActorID: op.Actor, UserID: op.User, Before: op.Before})
		// An award key could identify the real owner of an anonymous publication.
		for i := range out.Records {
			switch out.Records[i].Action {
			case s.Reward, s.Withdraw, s.Heat, s.Refund:
				out.Records[i].Key = ""
			}
		}
		return out.Records, err
	case "orders":
		return svc.Mall(ctx, s.MallRequest{Action: s.Audit, ActorID: op.Actor, UserID: op.User, Before: op.Before})
	case "failures":
		var rows []struct {
			ID        uint64
			Status    string
			Attempts  int
			NextTry   time.Time
			LastError string
		}
		q := svc.DB.WithContext(ctx).Model(&rewardevent.Fact{}).Where("status = ? OR (status = ? AND attempts>0)", rewardevent.Failed, rewardevent.Pending)
		if op.Before > 0 {
			q = q.Where("id < ?", op.Before)
		}
		err := q.Order("id DESC").Limit(100).Find(&rows).Error
		return rows, err
	case "drain", "recover-orders", "heat", "daily":
		task := op.Action
		if task == "recover-orders" {
			task = "orders"
		}
		return nil, svc.Run(ctx, task)
	}
	batch, err := svc.ready(ctx)
	if err != nil {
		return nil, err
	}
	if strings.TrimSpace(op.Key) == "" || len(op.Key) > 128 || strings.TrimSpace(op.Reason) == "" || len(op.Reason) > 512 {
		return nil, s.ErrInvalid
	}
	switch op.Action {
	case "wiki-confirm", "wiki-withdraw", "replay", "withdraw":
		return nil, svc.decide(ctx, op, batch.Cutoff)
	case "grant", "adjustment", "ticket":
		var user users.EntityComplete
		if op.User == 0 {
			return nil, s.ErrInvalid
		}
		if err := svc.DB.WithContext(ctx).Where("id=?", op.User).Take(&user).Error; err != nil {
			return nil, err
		}
		if user.ActorType != users.ActorTypeHuman {
			return nil, s.ErrInvalid
		}
	}
	switch op.Action {
	case "grant":
		return svc.Grant(ctx, op.User, op.SKU, op.Key, op.Actor, op.Reason)
	case "refund":
		return nil, svc.Refund(ctx, op.User, op.Key, op.Actor, op.Reason)
	case s.Adjustment, s.Ticket, s.Resolve:
		result, err := svc.Credit(ctx, s.CreditRequest{Action: op.Action, Key: op.Key, ActorID: op.Actor, UserID: op.User, Amount: op.Amount, Reason: op.Reason})
		// Only a statement reports a balance. An acknowledgement must not
		// present unpopulated statement or reconciliation fields as zero.
		return map[string]string{"action": op.Action, "status": result.Status}, err
	default:
		return nil, s.ErrInvalid
	}
}

var wikiPR = regexp.MustCompile(`^https://github\.com/yourtongji/yourtj-wiki/pull/([1-9][0-9]{0,17})$`)

// Only the verified resource number is a reward key. Never infer account
// ownership from a GitHub login, a display name or a public Wiki projection.
func (svc *Service) decide(ctx context.Context, op Operation, cutoff time.Time) error {
	op.At = op.At.UTC()
	payload, err := json.Marshal(op)
	if err != nil {
		return err
	}
	hash := sha256.Sum256(payload)
	fingerprint := hex.EncodeToString(hash[:])
	return svc.DB.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		var done rewardevent.Decision
		if err := tx.Where("key=?", op.Key).Limit(1).Find(&done).Error; err != nil {
			return err
		}
		if done.Key != "" {
			if done.Fingerprint != fingerprint {
				return s.ErrConflict
			}
			return nil
		}
		var fact rewardevent.Fact
		switch op.Action {
		case "wiki-confirm", "wiki-withdraw":
			parts := wikiPR.FindStringSubmatch(strings.ToLower(op.PR))
			if len(parts) != 2 || op.User == 0 {
				return s.ErrInvalid
			}
			withdraw := op.Action == "wiki-withdraw"
			at := op.At
			if withdraw {
				at = time.Now().UTC()
			} else {
				if at.Before(cutoff) || at.After(time.Now()) {
					return s.ErrInvalid
				}
				reader := *svc
				reader.DB = tx
				if err := reader.eligible(ctx, op.User); err != nil {
					return err
				}
			}
			f := rewardevent.Fact{UserID: op.User, Source: parts[1], Kind: s.Wiki, OccurredAt: at}
			if err := rewardevent.RecordTx(tx, f, withdraw); err != nil {
				return err
			}
			if err := tx.Where("source=?", s.Wiki+":"+f.Source).Take(&fact).Error; err != nil {
				return err
			}
			if !withdraw && (!fact.OccurredAt.Equal(at) || fact.RevokedAt != nil) {
				return s.ErrConflict
			}
		case "withdraw", "replay":
			if op.FactID == 0 {
				return s.ErrInvalid
			}
			if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).Take(&fact, op.FactID).Error; err != nil {
				return err
			}
			if op.Action == "replay" {
				scoped := *svc
				scoped.DB = tx
				if err := scoped.Replay(ctx, fact.Source); err != nil {
					return err
				}
			} else {
				if err := rewardevent.WithdrawFactTx(tx, fact.ID); err != nil {
					return err
				}
			}
		default:
			return s.ErrInvalid
		}
		return tx.Create(&rewardevent.Decision{Key: op.Key, Fingerprint: fingerprint, ActorID: op.Actor, Action: op.Action, FactID: fact.ID, Reason: op.Reason}).Error
	})
}
