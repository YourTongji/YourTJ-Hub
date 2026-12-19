package decorationservice

import (
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/decoration"
	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

// InstallMallStylesTx is called only during an approved cutover. Keep later
// administrator customizations and do not silently repurpose an existing code.
func InstallMallStylesTx(tx *gorm.DB) error {
	styles := []Style{
		{Code: s.Basic, Name: "清溪", Kind: AvatarFrame, IsEnabled: true, LightColors: []string{"#157F72", "#60C5AB"}, DarkColors: []string{"#86EFAC", "#2DD4BF"}, SortOrder: 100},
		{Code: s.Advanced, Name: "星河", Kind: AvatarFrame, IsEnabled: true, LightColors: []string{"#553CC9", "#3C8ADF"}, DarkColors: []string{"#C4B5FD", "#7DD3FC"}, SortOrder: 101},
		{Code: s.Supporter, Name: "社区支持纪念", Kind: AvatarFrame, IsEnabled: true, LightColors: []string{"#BD721E", "#DB4978"}, DarkColors: []string{"#F9CA71", "#FDA4AF"}, SortOrder: 102},
	}
	for _, style := range styles {
		if err := ValidateStyle(style); err != nil {
			return err
		}
		result := tx.Clauses(clause.OnConflict{DoNothing: true}).Create(&style)
		if result.Error != nil {
			return result.Error
		}
		key := "mall-definition:" + style.Code
		if result.RowsAffected == 0 {
			var n int64
			if err := tx.Model(&decoration.Audit{}).Where("request_key = ? AND code = ?", key, style.Code).Count(&n).Error; err != nil {
				return err
			}
			if n == 0 {
				return ErrConflict
			}
			continue
		}
		if err := tx.Create(&decoration.Audit{RequestKey: key, Code: style.Code, Source: "migration", Action: "definition", Reason: s.PolicyVersion, CreatedAt: time.Now()}).Error; err != nil {
			return err
		}
	}
	return nil
}

// MallState keeps catalogue validation, entitlement sources and any future
// decoration policy changes inside this service.
func MallState(tx *gorm.DB, userID uint64) (State, error) { return current(tx, userID) }

func reservedMallStyle(code string) bool {
	return code == s.Basic || code == s.Advanced || code == s.Supporter
}
