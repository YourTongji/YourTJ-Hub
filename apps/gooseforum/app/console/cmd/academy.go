package cmd

import (
	"fmt"
	"strconv"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/pkservice"

	db "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/academy"
	"github.com/spf13/cobra"
)

func init() {
	appendCommand(&cobra.Command{Use: "academy-rollback <expected-active-batch> <target-batch>", Args: cobra.ExactArgs(2),
		Short: "Restore a published term without rewinding its reviews",
		RunE: func(cmd *cobra.Command, args []string) error {
			current, err := strconv.ParseUint(args[0], 10, 63)
			if err != nil {
				return err
			}
			target, err := strconv.ParseUint(args[1], 10, 63)
			if err != nil {
				return err
			}
			return pkservice.RollbackCatalog(cmd.Context(), current, target)
		}})
	appendCommand(&cobra.Command{
		Use: "academy-replay <calendar> <page.json>...", Short: "Validate and publish an ordered set of undergraduate course pages",
		Args: cobra.MinimumNArgs(2),
		RunE: func(cmd *cobra.Command, args []string) error {
			id, err := strconv.ParseUint(args[0], 10, 63)
			if err != nil {
				return err
			}
			batch, err := pkservice.ReplayUndergraduate(cmd.Context(), id, args[1:])
			if err != nil {
				return err
			}
			_, err = fmt.Fprintf(cmd.OutOrStdout(), "batch=%d calendar=%d rows=%d pages=%d\n", batch.ID, id, batch.RowCount, batch.PageCount)
			return err
		},
	})

	appendCommand(&cobra.Command{
		Use:   "academy-rebuild",
		Short: "Build the Academy catalog and reconcile unassigned historical reviews on an offline database",
		Args:  cobra.NoArgs,
		RunE: func(cmd *cobra.Command, _ []string) error {
			conn := db.ConnectContext(cmd.Context())
			if err := academy.Rebuild(conn); err != nil {
				return err
			}
			var counts []struct {
				Scope  string
				Reason string
				N      int
			}
			if err := conn.Table("academy_review_target").Select("scope, reason, count(*) n").Group("scope,reason").Order("scope,reason").Scan(&counts).Error; err != nil {
				return err
			}
			for _, row := range counts {
				if _, err := fmt.Fprintf(cmd.OutOrStdout(), "%s %s %d\n", row.Scope, row.Reason, row.N); err != nil {
					return err
				}
			}
			return nil
		},
	})
}
