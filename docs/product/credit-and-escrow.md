# Points & Cross-Platform Settlement

> Doc type: product spec
>
> Status: Active (implementation `Partial`: forum-local publication rewards are `Current`, while historical
> reward recovery remains `Partial`; the XP ledger and
> controlled single-date daily-base service/CLI are `Current`, while scheduled settlement and event delivery are not
> connected; cross-platform credit is `Planned`)
>
> Owner: Product owner, Platform maintainers
>
> Last verified: 2026-11-12

## Positioning

Points (credit, linux-do) is a **cross-platform settlement center**, not a forum side feature. The forum,
Web, mobile and campus services are intended **merchants/consumers** of that planned system,
sharing the forum identity (numeric users.id). The current forum-local ledger is described below.

- The target cross-platform ledger's only source = credit (PostgreSQL): balances, transactions, transfers, red packets, orders,
  and merchant settlement all live in credit.
- After integration, the forum produces points **events** (post, reply, interact), settled via credit's
  merchant distribution API.
- credit ships a merchant model: API Key + signature (MD5/Ed25519), `/pay/distribute` for issuing,
  `/pay/submit.php` for collecting, transfers, leaderboards, gamification tasks.
- Points are a closed-loop virtual entitlement from contribution — **not a rechargeable, withdrawable,
  or freely transferable currency**.

## Key constraints (confirmed from source)

- credit is an OAuth2/OIDC **client**: it validates that the id_token `sub` is a numeric uint64.
  → The numeric-ID constraint comes from here (see identity-and-access.md).
- credit deployment: PostgreSQL 18+ / Redis 6+ / Go 1.26, `api`+`scheduler`+`worker` processes +
  Next.js frontend; it upserts a copy of users into its own DB (by IdP ID) — it is not a read-only proxy.
- Ban semantics: credit checks `active` at login; the forum server propagates its frozen/ban state.

## Planned integration

```
Forum built-in OIDC Provider (numeric sub = users.id)
   ├── apps/gooseforum (forum)──┐
   ├── apps/mobile ─────────────┼──→ credit (points ledger)
   └── future campus services ──┘        ↑
                                  merchant distribution API (API Key + signature)
```

- Forum post/reply rewards → server calls `POST /pay/distribute` as a merchant → user `BalanceAdd`.
- User-to-user transfers → credit's own `POST /api/v1/payment/transfer`.
- In-service spending (badges/pins) → merchant creates an order → user pays → merchant receives.
- Reconciliation: credit read-only reconcile + per-wallet drift metrics (per YourTJ points ops experience).

## Current boundary

- **Legacy forum-local publication rewards are `Current`**: first publication of a forum topic (+10)
  or reply (+2) commits `points_record`, `user_points`, and visible `users.prestige` in the same database
  transaction as the content. This covers direct publication, draft publication, revision approval,
  and legacy approval. A retry with the same ledger source key leaves the balance unchanged.
  Other ledger errors, including a primary key collision, roll back publication.
  Pending/rejected content, bot authors, and wiki first posts do not earn these rewards. Anonymous
  replies credit their numeric owning account. Reply deletion reverses its reward in the delete
  transaction. An author restoring a recoverable reply reverses the recorded debit in the restore
  transaction; restoration does not grant a new first-publication reward. Migration v14 reconstructs
  missing legacy balance rows.
- **Legacy reward recovery remains `Partial`**: event handlers remain compatible with queued events
  and deduplicate against the same source keys. New publication does not depend on their delivery,
  but no job reconstructs rewards lost before transactional publication or repairs historical
  restoration discrepancies. See the [transaction decision](../decisions/0132-transactional-publication-points.md).
- **Forum XP end-to-end delivery is `Partial`**: `xp_balances` is a projection of the append-only `xp_entries` ledger;
  versioned reward rules track per-event, per-rule daily, and optional per-user daily positive XP limits
  on Asia/Shanghai dates from event time. XP levels are derived from the current balance and account eligibility. The
  confirmed daily base rule is +5 XP and does not depend on activity. A controlled service and CLI can
  preview or apply one explicit date; no automatic schedule or business-event integration is connected.
  The product-approved 65 XP daily positive-reward ceiling is not active in the currently seeded rule set;
  publishing a new immutable rule version with that limit is required before it governs awards. Reversals append a negative entry
  and do not restore consumed daily quota. XP uses the numeric forum `users.id` and does not modify the
  legacy points or prestige path. Trusted business-event adapters must map anonymous personas to
  their owning account before settlement; manual reversals and rule publications carry the actor from
  authenticated server context, while automated awards use the system actor. See the [XP ledger and
  dynamic-level decision](../decisions/0090-xp-ledger-and-dynamic-levels.md).
  Operators use the [daily XP settlement guide](../operations/xp-daily-settlement.md); past-date runs
  report historical qualification limits and must stay within the operator-supplied start date.
- **Cross-platform credit is `Planned`**: services/credit is a deployment placeholder; it is
  not deployed or wired, and the local ledger is not presented as the future settlement source.
- No top-up/withdrawal/fiat exchange/free transfers.
- Cross-platform settlement events are designed after the forum business stabilizes, to avoid early coupling.

## Cosmetic entitlement boundary

`Current`: Hub owns administrator-granted avatar-frame and nickname-style entitlements and equipment.
`Planned`: Credit/Mall can use that owner boundary for purchase/refund fulfillment; no cosmetic
payment or price is enabled. Mall does not introduce a competing equipment state. See
[profile decorations](profile-decorations.md) and the
[ownership decision](../decisions/0082-hub-decoration-entitlement-ownership.md).
