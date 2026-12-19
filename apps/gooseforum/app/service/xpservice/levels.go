package xpservice

// Level is derived from an account's current XP and participation eligibility.
// It is not persisted as authoritative account state.
type Level uint8

const (
	LevelSeedling  Level = iota // Lv0 茶苗：当前不具备参与资格
	LevelGreenTea               // Lv1 绿茶：0 XP
	LevelWhiteTea               // Lv2 白茶：250 XP
	LevelYellowTea              // Lv3 黄茶：1,750 XP
	LevelBlueTea                // Lv4 青茶：6,250 XP
	LevelRedTea                 // Lv5 红茶：15,000 XP
	LevelBlackTea               // Lv6 黑茶：30,000 XP
)

var thresholds = [...]int64{0, 0, 250, 1750, 6250, 15000, 30000}

// LevelForXP computes the current level without consulting account age or
// storing a level snapshot. Ineligible accounts are always Lv0; eligible
// accounts at or below zero XP are Lv1.
func LevelForXP(currentXP int64, eligible bool) Level {
	if !eligible {
		return LevelSeedling
	}
	for level := LevelBlackTea; level > LevelGreenTea; level-- {
		if currentXP >= thresholds[level] {
			return level
		}
	}
	return LevelGreenTea
}

// Range returns [floor, next). A zero next threshold means no progression.
func (l Level) Range() (int64, int64) {
	if l == LevelSeedling || l > LevelBlackTea {
		return 0, 0
	}
	if l == LevelBlackTea {
		return thresholds[l], 0
	}
	return thresholds[l], thresholds[l+1]
}

type Allowances struct {
	PlanLimit    int `json:"planLimit"`
	StickerLimit int `json:"stickerLimit"`
}

// The opt-in v1 policy only increases creation limits. Existing items do
// not require an allowance check for reads, updates or removal.
func (l Level) Limits() Allowances {
	bonus := max(0, min(int(l), int(LevelBlackTea))-1)
	return Allowances{PlanLimit: 10 + bonus, StickerLimit: 1000 + 100*bonus}
}
