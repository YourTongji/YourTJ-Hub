package cmd

import (
	"encoding/json"
	"fmt"
	"os"
	"os/signal"
	"syscall"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/economyservice"
	"github.com/spf13/cobra"
)

func init() { appendCommand(rewardsCommand()) }

func rewardsCommand() *cobra.Command {
	var op economyservice.Operation
	var at string
	c := &cobra.Command{
		Use: "rewards ACTION", Short: "Preview, reconcile or operate the private rewards system",
		Long: `Restricted operator command. Keep output private. Normal startup migrations
still run before preview. Stop all writers before preview, stage and resume.
See docs/operations/rewards-cutover.md for approval and recovery procedures.`,
		ValidArgs: []string{"preview", "stage", "resume", "reconcile", "audit", "orders", "failures", "daily", "drain", "recover-orders", "heat", "replay", "withdraw", "ticket", "resolve", "adjustment", "grant", "refund", "wiki-confirm", "wiki-withdraw"},
		Args:      cobra.MatchAll(cobra.ExactArgs(1), cobra.OnlyValidArgs),
		RunE: func(c *cobra.Command, args []string) error {
			op.Action = args[0]
			switch op.Action {
			case "preview", "stage", "wiki-confirm":
				instant, err := time.Parse(time.RFC3339, at)
				if err != nil || instant.Nanosecond() != 0 || instant.After(time.Now()) {
					return fmt.Errorf("--at requires a past RFC3339 timestamp in whole seconds")
				}
				op.At = instant.UTC()
			}
			ctx, stop := signal.NotifyContext(c.Context(), os.Interrupt, syscall.SIGTERM)
			defer stop()
			svc, err := economyservice.New(dbconnect.ConnectContext(ctx))
			if err != nil {
				return err
			}
			result, err := svc.Operate(ctx, op)
			if err != nil {
				return err
			}
			if result == nil {
				result = map[string]string{"action": op.Action, "status": "completed"}
			}
			return json.NewEncoder(c.OutOrStdout()).Encode(result)
		},
	}
	flags := c.Flags()
	flags.Uint64Var(&op.Actor, "actor", 0, "Named operator's active Hub admin ID")
	flags.Uint64Var(&op.User, "user", 0, "Verified numerical Hub account ID")
	flags.Uint64Var(&op.FactID, "fact", 0, "Restricted event ID for replay/withdraw")
	flags.Uint64Var(&op.Before, "before", 0, "Exclusive cursor for newest-first audit pages")
	flags.StringVar(&at, "at", "", "Snapshot cutoff or verified PR occurrence, RFC3339 whole seconds")
	flags.StringVar(&op.Digest, "approve", "", "Reviewed preview digest for stage/resume")
	flags.StringVar(&op.Key, "key", "", "Unique operation ID, prior ticket key or original Mall order key")
	flags.StringVar(&op.Reason, "reason", "", "Non-sensitive evidence or case reference, never a payment record")
	flags.StringVar(&op.PR, "pr", "", "Verified YourTJ-Wiki pull request URL")
	flags.StringVar(&op.SKU, "sku", "", "Permanent frame code to grant")
	flags.Int64Var(&op.Amount, "amount", 0, "Signed adjustment in integer credits")
	_ = c.MarkFlagRequired("actor")
	return c
}
