package academyservice

import (
	"cmp"
	"context"
	"slices"
	"strings"
	"unicode/utf8"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/searchtext"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/academy"
	"gorm.io/gorm"
)

// CardHit keeps old deep links, bookmarks and API contracts intact. Card
// ratings remain card-scoped. Never copy a course aggregate onto one teacher.
type CardHit struct {
	ID                                  uint64
	Aliases, Instructors, Terms, Campus []string
}
type legacyCard struct {
	CardHit
	title, code    string
	keys, teachers []string
}

func parts(s string) []string {
	values := strings.FieldsFunc(s, func(r rune) bool { return r == 31 })
	slices.Sort(values)
	if len(values) == 0 {
		return []string{}
	}
	return slices.Compact(values)
}

func newCard(r academy.Card) legacyCard {
	c := legacyCard{CardHit: CardHit{r.ID, parts(r.Aliases), parts(r.Staff), parts(r.Terms), parts(r.Campuses)}, title: normalize(r.Name), code: normalize(r.Code)}
	full, short := searchtext.PinyinFields(r.Name)
	c.keys = []string{normalize(full), normalize(short)}
	for _, alias := range c.Aliases {
		c.keys = append(c.keys, normalize(alias))
	}
	for _, s := range c.Instructors {
		full, short = searchtext.PinyinFields(s)
		c.teachers = append(c.teachers, normalize(s), normalize(full), normalize(short))
	}
	return c
}

func (i *Index) Cards(ctx context.Context, db *gorm.DB, keyword string) ([]CardHit, error) {
	if utf8.RuneCountInString(keyword) > 100 {
		return nil, ErrInvalid
	}
	view, err := i.current(ctx, db)
	if err != nil {
		return nil, err
	}
	type match struct {
		card     *legacyCard
		priority int
	}
	found := []match{}
	w := normalize(keyword)
	for pos := range view.cards {
		if pos%256 == 0 && ctx.Err() != nil {
			return nil, ctx.Err()
		}
		c := &view.cards[pos]
		rank := max(fieldScore(w, c.title), fieldScore(w, c.code))
		if c.code == w {
			rank = 11
		}
		for _, key := range c.keys {
			rank = max(rank, fieldScore(w, key))
		}
		for _, teacher := range c.teachers {
			rank = max(rank, fieldScore(w, teacher))
			// Every pair must share at least one character with the teacher.
			if len(w) > 1 && (strings.Contains(teacher, w[:1]) || strings.Contains(teacher, w[len(w)-1:])) {
				rank = max(rank, pairScore(w, c.title, []string{teacher}), pairScore(w, c.code, []string{teacher}))
			}
		}
		if rank > 0 {
			found = append(found, match{c, rank})
		}
	}
	slices.SortStableFunc(found, func(a, b match) int { return cmp.Compare(b.priority, a.priority) })
	hits := make([]CardHit, len(found))
	for j, m := range found {
		hits[j] = m.card.CardHit
	}
	return hits, nil
}
