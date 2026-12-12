package inboxmailservice

import (
	"errors"

	"gorm.io/gorm"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/markdown2html"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
)

// MessageView excludes internal author IDs, hashes and reward handler payloads.
// The client displays the blocks in order, after the Markdown body.
type MessageView struct {
	SchemaVersion int               `json:"schemaVersion"`
	Title         string            `json:"title"`
	Summary       string            `json:"summary"`
	BodyMarkdown  string            `json:"bodyMarkdown"`
	RenderedHTML  string            `json:"renderedHTML"`
	Blocks        []inboxmail.Block `json:"blocks"`
}

// Preview applies the same checks as publication without creating a draft,
// resolving an audience or initiating a reward.
func Preview(content inboxmail.VersionContent) (MessageView, error) {
	if err := validateContent(content); err != nil {
		return MessageView{}, err
	}
	if content.SchemaVersion == 0 {
		content.SchemaVersion = inboxmail.DefaultContentSchemaVersion
	}
	return renderContent(content), nil
}

// ReadVersion must be called after checking ownership of the referring
// delivery. Never substitute the latest revision for the version it pins.
func ReadVersion(db *gorm.DB, versionID uint64) (MessageView, error) {
	v, err := inboxmail.GetVersionByIDTx(db, versionID)
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return MessageView{}, inboxmail.ErrVersionNotFound
	}
	if err != nil {
		return MessageView{}, err
	}
	if v.Status != inboxmail.StatusPublished {
		return MessageView{}, inboxmail.ErrVersionNotFound
	}
	return renderContent(v.Content()), nil
}

func renderContent(c inboxmail.VersionContent) MessageView {
	blocks := make([]inboxmail.Block, len(c.Blocks))
	for i, b := range c.Blocks {
		// An older backend may encounter a later schema after a rollback. Keep
		// the rest of the letter readable without forwarding unfamiliar payloads.
		if c.SchemaVersion != inboxmail.DefaultContentSchemaVersion || !validBlock(b) {
			blocks[i] = inboxmail.Block{Type: "unsupported"}
			continue
		}
		blocks[i] = b
	}
	return MessageView{SchemaVersion: c.SchemaVersion, Title: c.Title, Summary: c.Summary,
		BodyMarkdown: c.BodyMarkdown, RenderedHTML: markdown2html.PostMarkdownToHTML(c.BodyMarkdown), Blocks: blocks}
}
