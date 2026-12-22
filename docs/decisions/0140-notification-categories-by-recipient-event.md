# Classify activity notifications by the recipient's event

## Status

Accepted
Class: feature

## Context and Problem Statement

A reply can mention its recipient automatically. If that mention determines the category, the
recipient has to look under Mentions to find a reply. The same post may also mention other people
who are not the target of the reply.

## Decision Drivers

- Keep one notification and one read state per recipient and interaction.
- Keep the list label, category filter and unread badge consistent across Web and mobile.
- Preserve the information used to alert a recipient outside the notification center.

## Considered Options

- Use the recipient's event type for the notification center.
- Give direct mentions priority on every surface.
- Show the same row in both categories.

## Decision Outcome

Use the stored event type for category filters, unread counts and list wording. A recipient with
a `post_reply` sees a reply even when `hasDirectMention` is true. Other recipients with a
`mention` event see a mention. This applies to historical rows without rewriting them or parsing
post bodies. Browser and push alerts can still use the flag to emphasize a direct mention.

This supersedes [0083](0083-notification-policy-and-private-chat-push.md). Its other decisions
remain in force, including the six categories, delivery defaults, consent and privacy rules,
private chat outbox and channel behavior.

## Pros and Cons of the Options

- Event type keeps counts and list text aligned. A person following only Mentions can miss a
  mention embedded in a direct reply when browsing that category.
- Mention priority highlights every explicit mention but moves ordinary replies out of Replies.
- Showing a row in both categories improves discovery but makes category totals overlap and
  requires both lists to reconcile a single read action.

## Links

- [Forum notification semantics](../product/forum.md#mentions-and-notifications)
- [Unread display preferences](0118-account-unread-display.md)
- [Recipient category predicates](https://github.com/YourTongji/YourTJ-Hub/blob/d431a908bff55310b29fb75e87349e37c95dc673/apps/gooseforum/app/models/forum/eventNotification/eventNotification_rep.go#L236-L241)
