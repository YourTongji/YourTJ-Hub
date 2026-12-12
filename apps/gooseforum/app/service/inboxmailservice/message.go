// Package inboxmailservice publishes official letters. Callers own authorization.
// Markdown stays source text here and must use the forum renderer at display time.
package inboxmailservice

import (
	"time"

	"gorm.io/gorm"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
)

// PublishMessage creates the logical message and its first immutable version
// atomically. A rejected version cannot reserve the message code.
func PublishMessage(db *gorm.DB, code, name string, content inboxmail.VersionContent, actorID uint64) (inboxmail.MessageVersionEntity, error) {
	if err := validateContent(content); err != nil {
		return inboxmail.MessageVersionEntity{}, err
	}
	var version inboxmail.MessageVersionEntity
	err := db.Transaction(func(tx *gorm.DB) error {
		message, err := inboxmail.CreateMessageTx(tx, code, name, actorID)
		if err != nil {
			return err
		}
		version, err = publishNewVersionTx(tx, message.Id, content, actorID)
		return err
	})
	if err != nil {
		return inboxmail.MessageVersionEntity{}, err
	}
	return version, nil
}

// PublishRevision appends a version to a previously published message.
// No fields on an earlier version or a historical delivery are rewritten.
func PublishRevision(db *gorm.DB, messageID uint64, content inboxmail.VersionContent, actorID uint64) (inboxmail.MessageVersionEntity, error) {
	if err := validateContent(content); err != nil {
		return inboxmail.MessageVersionEntity{}, err
	}
	var version inboxmail.MessageVersionEntity
	err := db.Transaction(func(tx *gorm.DB) error {
		if _, err := inboxmail.GetLatestPublishedVersionTx(tx, messageID); err != nil {
			return err
		}
		var err error
		version, err = publishNewVersionTx(tx, messageID, content, actorID)
		return err
	})
	if err != nil {
		return inboxmail.MessageVersionEntity{}, err
	}
	return version, nil
}

// A new draft is private to this transaction until frozen. Concurrent editors
// cannot replace the content between validation and publication.
func publishNewVersionTx(tx *gorm.DB, messageID uint64, content inboxmail.VersionContent, actorID uint64) (inboxmail.MessageVersionEntity, error) {
	draft, err := inboxmail.CreateDraftVersionTx(tx, messageID, content, actorID)
	if err != nil {
		return inboxmail.MessageVersionEntity{}, err
	}
	return inboxmail.PublishVersionTx(tx, draft.Id, actorID, time.Now())
}
