package badgeservice

import (
	"cmp"
	"errors"
	"slices"
	"time"

	"gorm.io/gorm"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/localcache"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/cacheconfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/badges"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userBadges"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/notificationservice"
	"github.com/samber/lo"
)

const definitionsTTL = 10 * time.Minute

var adminBadgesCache = localcache.Cache[[]AdminBadge]{ReplicaSensitive: true, MaxEntries: cacheconfig.Current().BadgeDefinitions}

type Badge struct {
	Code        string `json:"code"`
	Type        string `json:"type"`
	GrantMode   string `json:"grantMode"`
	Name        string `json:"name"`
	Description string `json:"description"`
	IconType    string `json:"iconType"`
	IconKey     string `json:"iconKey"`
	IconURL     string `json:"iconUrl"`
	Color       string `json:"color"`
	Level       string `json:"level"`
	IsEnabled   bool   `json:"isEnabled"`
	IsWearable  bool   `json:"isWearable"`
	SortOrder   int    `json:"sortOrder"`
}

type AdminBadge struct {
	Badge
	IsSystem  bool `json:"isSystem"`
	CanDelete bool `json:"canDelete"`
}

type UserBadge struct {
	Badge
	Source    string `json:"source"`
	Reason    string `json:"reason"`
	GrantedAt string `json:"grantedAt"`
}

func AllForAdmin() []AdminBadge {
	items := adminBadgesCache.GetOrLoad("adminBadges", func() ([]AdminBadge, error) {
		return buildAllForAdmin(), nil
	}, definitionsTTL)
	return cloneAdminBadges(items)
}

func InvalidateDefinitions() {
	adminBadgesCache.Clear()
}

func buildAllForAdmin() []AdminBadge {
	systemDefs := systemDefinitions()
	overrides := lo.KeyBy(badges.All(), func(item *badges.Entity) string { return item.Code })
	seen := map[string]bool{}
	result := make([]AdminBadge, 0, len(systemDefs)+len(overrides))

	for _, def := range systemDefs {
		seen[def.Code] = true
		badge := applyOverride(def, overrides[def.Code])
		badge.IconURL = versionedBadgeIconURL(badge.IconURL)
		result = append(result, AdminBadge{Badge: badge, IsSystem: true, CanDelete: false})
	}

	for _, entity := range overrides {
		if entity == nil || seen[entity.Code] || entity.Type != badges.TypeCustom {
			continue
		}
		badge := fromEntity(entity)
		badge.IconURL = versionedBadgeIconURL(badge.IconURL)
		result = append(result, AdminBadge{Badge: badge, IsSystem: false, CanDelete: true})
	}

	slices.SortStableFunc(result, func(a, b AdminBadge) int {
		return cmp.Or(cmp.Compare(a.SortOrder, b.SortOrder), cmp.Compare(a.Code, b.Code))
	})
	return result
}

func cloneAdminBadges(items []AdminBadge) []AdminBadge {
	if len(items) == 0 {
		return []AdminBadge{}
	}
	result := make([]AdminBadge, len(items))
	copy(result, items)
	return result
}

func ManualGrantBadgesForAdmin() []Badge {
	items := AllForAdmin()
	result := make([]Badge, 0, len(items))
	for _, item := range items {
		if !item.IsEnabled || item.GrantMode != badges.GrantModeManual {
			continue
		}
		result = append(result, item.Badge)
	}
	return result
}

func GetUserBadges(userID uint64) []UserBadge {
	records := userBadges.GetActiveByUserID(userID)
	if len(records) == 0 {
		return []UserBadge{}
	}
	codes := lo.Map(records, func(item *userBadges.Entity, _ int) string { return item.BadgeCode })
	badgeMap := lo.KeyBy(ResolveByCodes(codes), func(item Badge) string { return item.Code })

	result := make([]UserBadge, 0, len(records))
	for _, record := range records {
		if record == nil {
			continue
		}
		badge, ok := badgeMap[record.BadgeCode]
		if !ok || !badge.IsEnabled {
			continue
		}
		// 已获得（授予）的徽章一律可佩戴；IsWearable 仅作为徽章定义/管理端
		// 的「默认允许佩戴」标记，不再拦截已获得的徽章。
		badge.IsWearable = true
		result = append(result, UserBadge{
			Badge:     badge,
			Source:    record.Source,
			Reason:    record.Reason,
			GrantedAt: record.GrantedAt.Format(time.RFC3339),
		})
	}
	slices.SortStableFunc(result, func(a, b UserBadge) int {
		return cmp.Or(cmp.Compare(a.SortOrder, b.SortOrder), cmp.Compare(b.GrantedAt, a.GrantedAt))
	})
	return result
}

func GetWearableUserBadges(userID uint64) []UserBadge {
	return WearableBadgesFromList(GetUserBadges(userID))
}

func WearableBadgesFromList(items []UserBadge) []UserBadge {
	return lo.Filter(items, func(item UserBadge, _ int) bool {
		return item.IsWearable
	})
}

func GetWornBadge(userID uint64, badgeCode string) *UserBadge {
	if userID == 0 || badgeCode == "" {
		return nil
	}
	return WornBadgeFromList(GetUserBadges(userID), badgeCode)
}

func GetWornBadges(selected map[uint64]string) map[uint64]*UserBadge {
	userIDs := make([]uint64, 0, len(selected))
	badgeCodes := make([]string, 0, len(selected))
	for userID, badgeCode := range selected {
		if userID == 0 || badgeCode == "" {
			continue
		}
		userIDs = append(userIDs, userID)
		badgeCodes = append(badgeCodes, badgeCode)
	}
	if len(userIDs) == 0 {
		return map[uint64]*UserBadge{}
	}

	records := userBadges.GetActiveByUserIDsAndCodes(lo.Uniq(userIDs), lo.Uniq(badgeCodes))
	definitions := lo.KeyBy(ResolveByCodes(badgeCodes), func(item Badge) string { return item.Code })
	return wornBadgesFromRecords(selected, records, definitions)
}

func wornBadgesFromRecords(selected map[uint64]string, records []*userBadges.Entity, definitions map[string]Badge) map[uint64]*UserBadge {
	result := make(map[uint64]*UserBadge, len(records))
	for _, record := range records {
		if record == nil || selected[record.UserId] != record.BadgeCode {
			continue
		}
		badge, ok := definitions[record.BadgeCode]
		if !ok || !badge.IsEnabled {
			continue
		}
		result[record.UserId] = &UserBadge{
			Badge:     badge,
			Source:    record.Source,
			Reason:    record.Reason,
			GrantedAt: record.GrantedAt.Format(time.RFC3339),
		}
	}
	return result
}

func WornBadgeFromList(items []UserBadge, badgeCode string) *UserBadge {
	if badgeCode == "" {
		return nil
	}
	for _, item := range items {
		if item.Code == badgeCode && item.IsEnabled {
			return &item
		}
	}
	return nil
}

func ResolveByCodes(codes []string) []Badge {
	if len(codes) == 0 {
		return []Badge{}
	}
	uniqueCodes := lo.Uniq(codes)
	allBadges := lo.KeyBy(AllForAdmin(), func(item AdminBadge) string { return item.Code })

	result := make([]Badge, 0, len(uniqueCodes))
	for _, code := range uniqueCodes {
		if item, ok := allBadges[code]; ok {
			result = append(result, item.Badge)
		}
	}
	return result
}

func Grant(userID uint64, code string, source string, reason string, grantedBy uint64) (bool, error) {
	badge := ResolveOne(code)
	if badge.Code == "" || !badge.IsEnabled {
		return false, nil
	}
	if source == "" {
		source = userBadges.SourceAuto
	}
	if reason == "" {
		reason = badge.Name
	}
	hadRecord := userBadges.Exists(userID, code)
	granted, err := userBadges.Grant(userID, code, source, reason, grantedBy, nil)
	if err == nil && granted && !hadRecord && source != userBadges.SourceMigration {
		_ = notificationservice.SendBadgeNotification(userID, badge.Code, badge.Name, badge.IconURL)
	}
	return granted, err
}

func ResolveOne(code string) Badge {
	items := ResolveByCodes([]string{code})
	if len(items) == 0 {
		return Badge{}
	}
	return items[0]
}

func applyOverride(def Badge, override *badges.Entity) Badge {
	item := def
	if override == nil {
		return item
	}
	if override.Name != "" {
		item.Name = override.Name
	}
	if override.Description != "" {
		item.Description = override.Description
	}
	if override.IconType != "" {
		item.IconType = override.IconType
	}
	if override.IconKey != "" {
		item.IconKey = override.IconKey
	}
	if override.IconURL != "" {
		item.IconURL = override.IconURL
	}
	if override.Color != "" {
		item.Color = override.Color
	}
	if override.Level != "" {
		item.Level = override.Level
	}
	item.IsEnabled = override.IsEnabled
	item.IsWearable = override.IsWearable
	if override.SortOrder != 0 {
		item.SortOrder = override.SortOrder
	}
	return item
}

func fromEntity(entity *badges.Entity) Badge {
	return Badge{
		Code:        entity.Code,
		Type:        entity.Type,
		GrantMode:   entity.GrantMode,
		Name:        entity.Name,
		Description: entity.Description,
		IconType:    entity.IconType,
		IconKey:     entity.IconKey,
		IconURL:     entity.IconURL,
		Color:       entity.Color,
		Level:       entity.Level,
		IsEnabled:   entity.IsEnabled,
		IsWearable:  entity.IsWearable,
		SortOrder:   entity.SortOrder,
	}
}

// GrantRobotTx reuses the effective system definition and owner repositories.
func GrantRobotTx(tx *gorm.DB, userID, grantedBy uint64) error {
	row, err := badges.GetByCodeTx(tx, CodeRobot)
	if err != nil && !errors.Is(err, gorm.ErrRecordNotFound) {
		return err
	}
	if err == nil && !row.IsEnabled {
		return errors.New("robot badge disabled")
	}
	return userBadges.GrantTx(tx, userID, CodeRobot, grantedBy)
}
