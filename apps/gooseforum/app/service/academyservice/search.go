package academyservice

import (
	"cmp"
	"context"
	"errors"
	"slices"
	"strings"
	"unicode/utf8"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/academy"
	"gorm.io/gorm"
)

type Query struct {
	Keyword         string `form:"keyword"`
	Audience        string `form:"audience"`
	CalendarID      uint64 `form:"calendarId"`
	CourseID        uint64 `form:"courseId"`
	TeachingClassID uint64 `form:"teachingClassId"`
	CardID          uint64 `form:"cardId"`
	Campus          string `form:"campus"`
	Faculty         string `form:"faculty"`
	WithHistory     bool   `form:"history"`
	WithReviews     bool   `form:"withReviews"`
	Sort            string `form:"sort"`
	Page            int    `form:"page"`
	Size            int    `form:"size"`
	Version         uint64 `form:"version"`
}
type Page struct {
	Version    uint64   `json:"version"`
	CalendarID uint64   `json:"calendarId"`
	Total      int      `json:"total"`
	Items      []Result `json:"items"`
}
type Option struct {
	ClassCount int      `json:"classCount"`
	Scope      string   `json:"scope"`
	Members    []Person `json:"members"`
	Stats      Stats    `json:"stats"`
	Classes    []Class  `json:"classes"`
	Historical bool     `json:"historical"`
}
type Result struct {
	Identity
	Stats   Stats      `json:"stats"`
	Options []Option   `json:"options"`
	Related []Identity `json:"related"`
}

var ErrInvalid = errors.New("invalid academic query")

func (index *Index) Search(ctx context.Context, db *gorm.DB, q Query) (Page, error) {
	if q.Audience == "" && q.CourseID == 0 && q.CardID == 0 && q.TeachingClassID == 0 {
		q.Audience = "undergraduate"
	}
	if (q.Audience != "" && q.Audience != "undergraduate" && q.Audience != "graduate") || utf8.RuneCountInString(q.Keyword) > 100 || utf8.RuneCountInString(q.Campus) > 200 || utf8.RuneCountInString(q.Faculty) > 200 || q.CardID != 0 && q.TeachingClassID != 0 || q.Page < 0 || q.Page > 100000 || q.Size < 0 || q.Size > 50 || (q.Sort != "" && q.Sort != "rating" && q.Sort != "reviews" && q.Sort != "name") {
		return Page{}, ErrInvalid
	}
	if q.Page == 0 {
		q.Page = 1
	}
	if q.Size == 0 {
		q.Size = 15
	}
	c, err := index.current(ctx, db)
	if err != nil {
		return Page{}, err
	}
	if q.Version != 0 && q.Version != c.version {
		return Page{}, academy.ErrChanged
	}
	out := c.search(ctx, q)
	return out, ctx.Err()
}

type hit struct {
	doc   *document
	rank  int
	stats *scoreSet
}

var noScores = scoreSet{}

func (c *catalog) search(ctx context.Context, q Query) Page {
	keyword := normalize(q.Keyword)
	ids := c.all
	for _, r := range keyword {
		if list := c.posting[r]; len(list) < len(ids) {
			ids = list
		}
	}
	if q.CalendarID == 0 && !q.WithHistory && q.Audience != "" {
		q.CalendarID = c.latest[q.Audience]
	}
	if q.TeachingClassID != 0 || q.CardID != 0 || q.CourseID != 0 {
		id := q.CourseID
		if q.TeachingClassID != 0 {
			id = c.byClass[q.TeachingClassID]
		}
		ids = []uint64{id}
		if q.CardID != 0 {
			ids = c.byCard[q.CardID]
		}
		if q.Audience == "" && len(ids) > 0 && c.docs[ids[0]] != nil && !q.WithHistory && q.CalendarID == 0 {
			q.CalendarID = c.latest[c.docs[ids[0]].Audience]
		}
	}
	out := Page{Version: c.version, CalendarID: q.CalendarID, Items: []Result{}}
	hits := make([]hit, 0, min(len(ids), 256))
	for i, id := range ids {
		if i%64 == 0 && ctx.Err() != nil {
			return Page{}
		}
		d := c.docs[id]
		if d == nil || q.Audience != "" && d.Audience != q.Audience || q.CourseID != 0 && id != q.CourseID {
			continue
		}
		scores := c.scores[id]
		if scores == nil {
			scores = &noScores
		}
		if q.WithReviews && scores.All.Reviews == 0 {
			continue
		}
		rank := d.rank(q, keyword, scores)
		if rank > 0 {
			hits = append(hits, hit{d, rank, scores})
		}
	}
	slices.SortFunc(hits, func(a, b hit) int {
		if n := cmp.Compare(b.rank, a.rank); n != 0 {
			return n
		}
		if q.Sort == "rating" {
			if n := cmp.Compare(b.stats.All.mean(), a.stats.All.mean()); n != 0 {
				return n
			}
		}
		if q.Sort != "name" {
			if n := cmp.Compare(b.stats.All.Reviews, a.stats.All.Reviews); n != 0 {
				return n
			}
		}
		if n := strings.Compare(a.doc.title, b.doc.title); n != 0 {
			return n
		}
		return cmp.Compare(a.doc.ID, b.doc.ID)
	})
	out.Total = len(hits)
	start := min((q.Page-1)*q.Size, len(hits))
	for _, h := range hits[start:min(start+q.Size, len(hits))] {
		out.Items = append(out.Items, c.result(q, keyword, h))
	}
	return out
}

func allowed(q Query, cl Class) bool {
	return (q.CalendarID == 0 || q.CalendarID == cl.CalendarID) &&
		(q.TeachingClassID == 0 || q.TeachingClassID == cl.TeachingClassID) &&
		(q.Campus == "" || q.Campus == cl.Campus) && (q.Faculty == "" || q.Faculty == cl.Faculty)
}

func fieldScore(word, value string) int {
	if value == "" || word == "" {
		return 0
	}
	if word == value {
		return 5
	}
	if strings.Contains(value, word) {
		return 2
	}
	return 0
}

// Validate combinations against one actual teaching assignment. Posting lists
// only narrow candidates and can never establish an identity.
func pairScore(word, title string, names []string) int {
	best := 0
	for _, name := range names {
		if name == "" || len(word) > len(title)+len(name) {
			continue
		}
		best = max(best, fieldScore(word, name))
		if len(word) == len(name)+len(title) && ((strings.HasPrefix(word, title) && strings.HasSuffix(word, name)) || (strings.HasPrefix(word, name) && strings.HasSuffix(word, title))) {
			return 10
		}
		if best >= 4 {
			continue
		}
		for pos := range word {
			if pos == 0 {
				continue
			}
			a, b := word[:pos], word[pos:]
			if (strings.Contains(title, a) && strings.Contains(name, b)) || (strings.Contains(title, b) && strings.Contains(name, a)) {
				best = 4
				break
			}
		}
	}
	return best
}

func (d *document) match(cl Class, word string) int {
	if word == "" {
		return 1
	}
	best := d.titleScore(word)
	for _, code := range cl.keys {
		if code != "" {
			if code == word {
				return 11
			}
			best = max(best, fieldScore(word, code))
		}
	}
	for _, p := range cl.Teachers {
		names := d.names[p.ID]
		best = max(best, pairScore(word, d.title, names))
		for _, code := range cl.keys {
			if code != "" {
				best = max(best, pairScore(word, code, names))
			}
		}
	}
	return best
}
func (d *document) rank(q Query, word string, scores *scoreSet) int {
	best := 0
	for _, cl := range d.classes {
		if !allowed(q, cl) {
			continue
		}
		best = max(best, d.match(cl, word))
		if word == "" {
			return best
		}
	}
	if q.WithHistory && q.CalendarID == 0 && q.Campus == "" && q.Faculty == "" && q.TeachingClassID == 0 {
		if word == "" {
			return 1
		}
		best = max(best, d.titleScore(word))
		for _, code := range d.codes {
			if code == word {
				return 11
			}
		}
		for id := range scores.ByTeacher {
			names := d.names[id]
			best = max(best, pairScore(word, d.title, names))
		}
	}
	return best
}

func (c *catalog) result(q Query, word string, h hit) Result {
	d := h.doc
	out := Result{Identity: d.Identity, Stats: h.stats.All, Options: []Option{}, Related: []Identity{}}
	groups := make(map[string]int)
	solo := make(map[uint64]bool)
	for _, cl := range d.classes {
		if !allowed(q, cl) || d.match(cl, word) == 0 {
			continue
		}
		pos, ok := groups[cl.group]
		if !ok {
			opt := Option{Scope: "team", Members: cl.Teachers, Stats: h.stats.ByTeam[cl.group]}
			switch len(cl.Teachers) {
			case 0:
				opt.Scope = "unknown"
			case 1:
				opt.Scope = "teacher"
				id := cl.Teachers[0].ID
				opt.Stats = h.stats.ByTeacher[id]
				solo[id] = true
			}
			pos = len(out.Options)
			groups[cl.group] = pos
			out.Options = append(out.Options, opt)
		}
		out.Options[pos].ClassCount++
		if q.CourseID != 0 || q.TeachingClassID != 0 || q.CardID != 0 {
			out.Options[pos].Classes = append(out.Options[pos].Classes, cl)
		} else {
			out.Options[pos].Classes = []Class{}
		}
	}
	if q.WithHistory && q.CalendarID == 0 && q.Campus == "" && q.Faculty == "" && q.TeachingClassID == 0 {
		for id, stats := range h.stats.ByTeacher {
			if solo[id] || d.people[id].ID == 0 {
				continue
			}
			if word != "" && d.titleScore(word) == 0 && pairScore(word, d.title, d.names[id]) == 0 && !slices.Contains(d.codes, word) {
				continue
			}
			out.Options = append(out.Options, Option{Scope: "teacher", Members: []Person{d.people[id]}, Stats: stats, Historical: true, Classes: []Class{}})
		}
	}
	slices.SortFunc(out.Options, func(a, b Option) int {
		if a.Historical != b.Historical {
			if a.Historical {
				return 1
			}
			return -1
		}
		if len(a.Members) == 0 || len(b.Members) == 0 {
			return cmp.Compare(len(b.Members), len(a.Members))
		}
		if a.Scope != b.Scope {
			return strings.Compare(a.Scope, b.Scope)
		}
		if n := cmp.Compare(b.Stats.mean(), a.Stats.mean()); n != 0 {
			return n
		}
		if n := cmp.Compare(b.Stats.Ratings, a.Stats.Ratings); n != 0 {
			return n
		}
		return strings.Compare(teamKey(a.Members), teamKey(b.Members))
	})
	for _, id := range d.related {
		out.Related = append(out.Related, c.docs[id].Identity)
	}
	return out
}
