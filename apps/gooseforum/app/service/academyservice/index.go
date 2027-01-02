// Package academyservice serves immutable public teaching facts from a
// rebuildable in-process index. All private fields are loaded per request.
package academyservice

import (
	"context"
	"encoding/json"
	"errors"
	"regexp"
	"slices"
	"strconv"
	"strings"
	"sync/atomic"
	"time"
	"unicode"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/searchtext"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/academy"
	"golang.org/x/sync/singleflight"
	"golang.org/x/text/unicode/norm"
	"gorm.io/gorm"
)

type Person struct {
	ID   uint64 `json:"id"`
	Name string `json:"name"`
}
type Stats struct {
	Reviews int `json:"reviews"`
	Ratings int `json:"ratings"`
	Sum     int `json:"sum"`
}

func (s Stats) mean() float64 {
	if s.Ratings == 0 {
		return 0
	}
	return float64(s.Sum) / float64(s.Ratings)
}

type Class struct {
	SectionID       uint64   `json:"sectionId"`
	BatchID         uint64   `json:"batchId"`
	CalendarID      uint64   `json:"calendarId"`
	TeachingClassID uint64   `json:"teachingClassId"`
	OfferingID      uint64   `json:"offeringId"`
	CardID          uint64   `json:"cardId"`
	Code            string   `json:"code"`
	NewCode         string   `json:"newCode"`
	ClassCode       string   `json:"classCode"`
	DisplayCode     string   `json:"displayCode"`
	Campus          string   `json:"campus"`
	Faculty         string   `json:"faculty"`
	Term            string   `json:"term"`
	Assessment      string   `json:"assessment"`
	Language        string   `json:"language"`
	Schedule        string   `json:"schedule"`
	Teachers        []Person `json:"teachers"`
	keys            []string
	group           string
}

type Identity struct {
	ID        uint64 `json:"id"`
	Title     string `json:"title"`
	CreditX10 *int   `json:"creditX10"`
	Audience  string `json:"audience"`
}

type document struct {
	Identity
	title    string
	phonetic [2]string
	codes    []string
	people   map[uint64]Person
	names    map[uint64][]string
	classes  []Class
	related  []uint64
}
type scoreSet struct {
	All       Stats
	ByTeacher map[uint64]Stats
	ByTeam    map[string]Stats
}
type catalog struct {
	cards   []legacyCard
	version uint64
	docs    map[uint64]*document
	scores  map[uint64]*scoreSet
	byCard  map[uint64][]uint64
	byClass map[uint64]uint64
	latest  map[string]uint64
	posting map[rune][]uint64
	all     []uint64
}
type Index struct {
	view    atomic.Pointer[catalog]
	loading singleflight.Group
	builds  atomic.Uint64
}

var Default Index

func (index *Index) Ready() bool { return index.view.Load() != nil }

func (index *Index) Version() uint64 {
	if c := index.view.Load(); c != nil {
		return c.version
	}
	return 0
}
func (index *Index) Builds() uint64 { return index.builds.Load() }

// Every request observes at least the revision committed when its lightweight
// primary read started. A failed refresh must never reveal a withdrawn record.
func (index *Index) current(ctx context.Context, db *gorm.DB) (*catalog, error) {
	version, err := academy.Revision(db.WithContext(ctx))
	if err != nil {
		return nil, err
	}
	for {
		c := index.view.Load()
		if c != nil && c.version >= version {
			return c, nil
		}
		if err = index.refresh(ctx, db, false); err != nil {
			return nil, err
		}
	}
}

func (index *Index) Rebuild(ctx context.Context, db *gorm.DB) error {
	return index.refresh(ctx, db, true)
}

func (index *Index) refresh(ctx context.Context, db *gorm.DB, force bool) error {
	done := index.loading.DoChan("snapshot", func() (any, error) {
		// One canceled request must not abort every other caller's catch-up.
		work, cancel := context.WithTimeout(context.WithoutCancel(ctx), 20*time.Second)
		defer cancel()
		old := index.view.Load()
		var after uint64
		if old != nil && !force {
			after = old.version
		}
		rows, err := academy.Snapshot(db.WithContext(work), after)
		if err != nil {
			return nil, err
		}
		// Scores normally change independently of the roster. Visibility
		// changes can also introduce or retire a history-only identity.
		if !rows.Full && old.historyChanged(rows) {
			rows, err = academy.Snapshot(db.WithContext(work), 0)
			if err != nil {
				return nil, err
			}
		}
		next, err := assemble(old, rows)
		if err != nil {
			return nil, err
		}
		if old == nil || old.version <= next.version {
			index.view.Store(next)
			if rows.Full {
				index.builds.Add(1)
			}
		}
		return nil, nil
	})
	select {
	case <-ctx.Done():
		return ctx.Err()
	case result := <-done:
		return result.Err
	}
}

func normalize(s string) string {
	return strings.Map(func(r rune) rune {
		if unicode.IsSpace(r) {
			return -1
		}
		return unicode.ToLower(r)
	}, norm.NFKC.String(s))
}

var staffNumber = regexp.MustCompile(`[（(][A-Za-z0-9_.-]{4,}[)）]`)

func (c *catalog) doc(id uint64, title, audience string, credits *int) *document {
	d := c.docs[id]
	if d == nil {
		d = &document{Identity: Identity{id, title, credits, audience}, title: normalize(title), people: map[uint64]Person{}, names: map[uint64][]string{}}
		full, short := searchtext.PinyinFields(title)
		d.phonetic = [2]string{normalize(full), normalize(short)}
		c.docs[id] = d
	}
	return d
}
func (d *document) person(p Person) {
	if p.ID == 0 || p.Name == "" {
		return
	}
	name := normalize(p.Name)
	if slices.Contains(d.names[p.ID], name) {
		return
	}
	if _, ok := d.people[p.ID]; !ok {
		d.people[p.ID] = p
	}
	full, short := searchtext.PinyinFields(p.Name)
	d.names[p.ID] = append(d.names[p.ID], name, normalize(full), normalize(short))
}
func teamKey(teachers []Person) string {
	ids := make([]string, 0, len(teachers))
	for _, p := range teachers {
		ids = append(ids, strconv.FormatUint(p.ID, 10))
	}
	return strings.Join(ids, ",")
}

func assemble(old *catalog, rows academy.CatalogRows) (*catalog, error) {
	c := &catalog{version: rows.Version, docs: map[uint64]*document{}, byCard: map[uint64][]uint64{}, byClass: map[uint64]uint64{}, latest: map[string]uint64{}, posting: map[rune][]uint64{}, scores: map[uint64]*scoreSet{}}
	if !rows.Full {
		if old == nil {
			return nil, errors.New("missing base snapshot")
		}
		c.cards = old.cards
		c.docs = old.docs
		c.byCard = old.byCard
		c.byClass = old.byClass
		c.latest = old.latest
		c.posting = old.posting
		c.all = old.all
		for id, s := range old.scores {
			c.scores[id] = s
		}
		for _, id := range rows.Changed {
			delete(c.scores, id)
		}
	} else {
		for _, r := range rows.Cards {
			c.cards = append(c.cards, newCard(r))
		}
		for _, r := range rows.Sections {
			d := c.doc(r.CourseID, r.Title, r.Audience, r.CreditX10)
			var teachers []Person
			if err := json.Unmarshal([]byte(r.Members), &teachers); err != nil {
				return nil, err
			}
			for _, p := range teachers {
				d.person(p)
			}
			cl := Class{SectionID: r.SectionID, BatchID: r.BatchID, CalendarID: r.CalendarID, TeachingClassID: r.TeachingClassID, OfferingID: r.OfferingID, CardID: r.CardID, Code: r.RawCode, NewCode: r.NewCode, ClassCode: r.ClassCode, DisplayCode: r.DisplayCode, Campus: r.Campus, Faculty: r.Faculty, Term: r.Term, Assessment: r.Assessment, Language: r.Language, Schedule: staffNumber.ReplaceAllString(r.Schedule, ""), Teachers: teachers, group: teamKey(teachers)}
			cl.keys = []string{normalize(cl.Code), normalize(cl.NewCode), normalize(cl.ClassCode), normalize(cl.DisplayCode)}
			d.classes = append(d.classes, cl)
			c.byClass[cl.TeachingClassID] = d.ID
			if cl.CardID != 0 {
				c.bind(cl.CardID, d.ID)
			}
			c.latest[r.Audience] = max(c.latest[r.Audience], cl.CalendarID)
		}
		for _, r := range rows.History {
			d := c.doc(r.CourseID, r.Title, r.Audience, r.CreditX10)
			d.person(Person{r.TeacherID, r.Teacher})
			if r.CardID != 0 {
				c.bind(r.CardID, r.CourseID)
			}
			if code := normalize(r.Code); code != "" && !slices.Contains(d.codes, code) {
				d.codes = append(d.codes, code)
			}
		}
		for _, e := range rows.Edges {
			a, b := c.docs[e.Source], c.docs[e.Destination]
			if a != nil && b != nil {
				a.related = append(a.related, b.ID)
				b.related = append(b.related, a.ID)
			}
		}
		for id, d := range c.docs {
			c.all = append(c.all, id)
			seen := map[rune]bool{}
			add := func(keys ...string) {
				for _, key := range keys {
					for _, r := range key {
						if !seen[r] {
							seen[r] = true
							c.posting[r] = append(c.posting[r], id)
						}
					}
				}
			}
			add(d.title)
			add(d.phonetic[:]...)
			add(d.codes...)
			for _, names := range d.names {
				add(names...)
			}
			for _, class := range d.classes {
				add(class.keys...)
			}
			slices.Sort(d.related)
			d.related = slices.Compact(d.related)
		}
	}
	for _, r := range rows.Scores {
		group := c.scores[r.CourseID]
		if group == nil {
			group = &scoreSet{ByTeacher: map[uint64]Stats{}, ByTeam: map[string]Stats{}}
			c.scores[r.CourseID] = group
		}
		s := Stats{r.Reviews, r.Ratings, r.RatingSum}
		group.All.Reviews += s.Reviews
		group.All.Ratings += s.Ratings
		group.All.Sum += s.Sum
		switch r.Scope {
		case "teacher":
			group.ByTeacher[r.TeacherID] = s
		case "team":
			group.ByTeam[r.Team] = s
		}
	}
	return c, nil
}

func (index *Index) CatchUp(ctx context.Context, db *gorm.DB) error {
	_, err := index.current(ctx, db)
	return err
}

func (c *catalog) bind(card, id uint64) {
	if !slices.Contains(c.byCard[card], id) {
		c.byCard[card] = append(c.byCard[card], id)
	}
}

func (c *catalog) historyChanged(rows academy.CatalogRows) bool {
	for _, id := range rows.Changed {
		if d := c.docs[id]; d == nil || len(d.classes) == 0 {
			return true
		}
	}
	for _, r := range rows.Scores {
		if d := c.docs[r.CourseID]; r.Scope == "teacher" && (d == nil || d.people[r.TeacherID].ID == 0) {
			return true
		}
	}
	return false
}

func (d *document) titleScore(word string) int {
	return max(fieldScore(word, d.title), fieldScore(word, d.phonetic[0]), fieldScore(word, d.phonetic[1]))
}
