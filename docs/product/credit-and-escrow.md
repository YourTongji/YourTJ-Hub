# Experience, Credit and Mall

> Doc type: product reference
>
> Status: Active
>
> Owner: Product owner, Platform maintainers
>
> Last verified: 2026-12-19

## Current boundary

`Current` by default — forum-local points. The first public ordinary topic (+10) or
reply (+2) commits its `points_record`, `user_points` and `users.prestige` changes with
the content. A reply deletion and the author's eligible restoration apply the
corresponding reversal and restoration. Legacy event replay uses the same source keys.
Automatic repair of missing historical rewards remains `Partial`. See the
[publication decision](../decisions/0132-transactional-publication-points.md).
The separate [daily XP command](../operations/xp-daily-settlement.md) uses the
seeded +5 daily rule.

`Partial` — version `v1-20261013` implements the opt-in behavior below. A normal
migration creates the Hub tables and leaves the current writer in place.
The [cutover procedure](../operations/rewards-cutover.md) requires an approved
snapshot and separate Credit and Mall processes. There is no dual-write period.
Hub remains responsible for eligibility, XP and anonymous identities. Credit
records contributions and spending. Mall owns its products and orders.

`Decision needed` — product and operations owners must review the amounts and
caps, historical baseline, promotion duration and split, quota increases, prices,
sponsorship verification and operating conditions before activation. Policy changes
require a distinct version and review. Deployment and approval cannot be inferred
from the presence of this code.

## Opt-in earning rules

One real numeric Hub account shares all daily allowances across personas, devices
and sessions. XP participation uses the same human, active, non-deleted and
configured verification criteria as the
[XP ledger](../decisions/0090-xp-ledger-and-dynamic-levels.md). Verified SSO
accounts use their Hub activation state. Registration awaits verification when
required. Bots do not participate. Trust and authorization stay independent.

| Qualifying event | XP | Credit | Scope |
| --- | ---: | ---: | --- |
| First registration | 0 | 100 | Once per new account. Migrated accounts already have an opening. |
| Daily base | 5 | 0 | Once per eligible day, regardless of activity |
| Active use | 10 | 2 | Once per day after 60 seconds |
| Like, bookmark or public reply | 5 | 2 per reply | One shared XP slot each day. Up to five replies earn Credit daily. Likes and bookmarks on one's own content are excluded. |
| Public ordinary topic | 10 | 10 | One XP slot and two Credit slots per day. Wiki projections are excluded. |
| Course review | 15 | 5 | One XP slot per day. One Credit award per account and offering. |
| Verified Wiki contribution | 20 | 10 | One XP slot per day. One Credit award per confirmed pull request. |
| Confirmed report | 0 | 5 | Once daily when an independent moderator resolves an open report with enforcement |

Hub accepts server-timed activity samples from authenticated foreground clients.
Clients normally sample every 15 seconds. Gaps over 25 seconds and the gap crossing
midnight add zero. Tabs share one counter. This measures foreground presence,
without proving continuous human attention.

Daily limits follow the event's Asia/Shanghai date. The published rule set caps
positive XP at 65 per day. Each fact has one durable identity. Deletion, rejection
of previously public content, removal of a qualifying interaction and reviewed
withdrawals reverse the original award. Removing and restoring an item never
creates a new allowance. A withdrawal delivered first blocks a late award.
XP and Credit settle independently and may become visible at different times.

## Levels and privacy

Eligibility determines Lv0 (茶苗). For an eligible account the current XP balance
determines the level immediately. No registration age or fixed level is stored.

| Level | Name | Minimum XP | Saved plans | Personal stickers |
| --- | --- | ---: | ---: | ---: |
| Lv1 | 绿茶 | 0 | 10 | 1,000 |
| Lv2 | 白茶 | 250 | 11 | 1,100 |
| Lv3 | 黄茶 | 1,750 | 12 | 1,200 |
| Lv4 | 青茶 | 6,250 | 13 | 1,300 |
| Lv5 | 红茶 | 15,000 | 14 | 1,400 |
| Lv6 | 黑茶 | 30,000 | 15 | 1,500 |

Only new plans through the item API and additions to the personal library consume
these allowances. A downgrade retains existing items. The legacy whole-plan
snapshot interface retains its original limit. The dashboard shows current XP,
progress, today's positive XP and up to 30 recent balance movements to the owner.
Ordinary XP changes generate no notification.

Profiles show a coarse level based on ledger entries committed before the current
Shanghai day and current eligibility. An anonymous post carries no owning account
or settlement receipt. The wallet omits exact times, source keys, order keys,
counterparties and staff evidence. After cutover old prestige stays in restricted
audit data, including the `legacyPrestige` archive field. Ordinary compatibility
fields carry zero. Imports cannot set new XP or balances.

## Spending and promotion

An ordinary purchase requires the full price on hand. Legitimate reward reversals
can make a balance negative. Credit and XP cannot be exchanged. Cash purchase,
cash withdrawal, red packets and direct transfers are outside this policy.

A member can promote their own or another member's public forum topic for 10, 50
or 100 credits. A tenth of the price goes to the author, including self-promotion.
The remainder goes to the system account. An unavailable or expired placement at
fulfilment is refunded, including the author share. For 24 hours from the request,
active amounts count toward a separate labelled home selection of up to six
visible topics, ordered by total spend then topic ID. This never changes vote counts
or organic ranking. Promotion does not guarantee a specific position.

## Cosmetic entitlement boundary

The Web and Flutter decoration settings expose the wallet, catalog and existing
outfit controls. Permanent frames cost 100 (`frame_basic`) and 500
(`frame_advanced`) credits. The supporter frame (`frame_sponsor`) is grant-only.
An active sponsor badge at the opening snapshot grants that frame and remains
intact. For subsequent grants staff verify the receipt outside the ledger and
associate it with the correct Hub account. Only a non-sensitive case reference
enters the audit.

One active order per account and SKU prevents repeat charges. A paid order can
be delivered on retry or revoked and refunded. Revocation removes that source
and clears an outfit that has lost its entitlement. See
[decoration ownership](profile-decorations.md#business-integration-boundary),
[settlement boundaries](../decisions/0139-rewards-settlement-boundaries.md)
and the [client contract](../../packages/api-contract/paths/rewards.yaml).
