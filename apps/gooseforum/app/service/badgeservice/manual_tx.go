package badgeservice

import (
	"errors"

	"gorm.io/gorm"
	"gorm.io/gorm/clause"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/badges"
)

// ManualDefinitionTx reads the live override instead of the admin preview
// cache. A missing custom definition or a disabled/automatic badge cannot be
// granted manually. System definitions still work without an override.
func ManualDefinitionTx(tx *gorm.DB, code string) (Badge, error) {
	override, err := badges.GetByCodeTx(tx.Clauses(clause.Locking{Strength: "SHARE"}), code)
	if err != nil && !errors.Is(err, gorm.ErrRecordNotFound) {
		return Badge{}, err
	}
	var value Badge
	if err == nil && override.Type == badges.TypeCustom {
		value = fromEntity(&override)
	}
	for _, def := range systemDefinitions() {
		if def.Code != code {
			continue
		}
		value = def
		if err == nil {
			value = applyOverride(def, &override)
		}
		break
	}
	if !value.IsEnabled || value.GrantMode != badges.GrantModeManual || value.Name == "" {
		return Badge{}, gorm.ErrRecordNotFound
	}
	value.IconURL = versionedBadgeIconURL(value.IconURL)
	return value, nil
}
