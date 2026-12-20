// Package economyconfig keeps the proposed economy opt-in. Setting the policy
// is an operator decision, never an HTTP parameter or a migration side effect.
package economyconfig

import (
	"os"

	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
)

func Enabled() bool { return os.Getenv("YOURTJ_REWARDS_POLICY") == s.PolicyVersion }

// Pausing settlement preserves the single-writer cutover and outbox capture.
func Paused() bool { return os.Getenv("YOURTJ_REWARDS_PAUSED") == "1" }

// LegacyPrestige preserves the required numeric wire field for old clients.
func LegacyPrestige(old int64) int64 {
	if Enabled() {
		return 0
	}
	return old
}
