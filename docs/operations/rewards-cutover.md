# Rewards cutover and recovery

> Doc type: operations tutorial
>
> Status: Draft
>
> Owner: Platform maintainers
>
> Last verified: 2026-12-19

## Before enabling the policy

`Partial` — these commands implement a gated switch. The normal deployment
continues to serve local points. Rehearse the full procedure against an isolated,
sanitized copy. Require product approval of the [policy](../product/credit-and-escrow.md),
the snapshot report, service isolation, retention, restore rehearsal and sponsor
verification process. Keep the policy variables absent from the serving environment
until step 4. No provisioning or payment provider is part of the normal deployment.

Keep each forum environment separate. Restrict the operator shell to authorized
staff. Log who accessed it and bind each invocation to their own active, verified
Hub admin ID. The CLI verifies eligibility and the Admin permission on the
specified ID. Shell access and the organization's operator audit are the trust
boundary for the caller's identity. Protect command output and backups as private
data. Never put payment details, tokens, names of anonymous authors or raw evidence
in command flags, issue comments, or logs.

## 1. Prepare the three processes

Build the normal Hub with its [embedded resources](deployment.md) and build the
private binaries from the same revision in `apps/gooseforum`.

```sh
go build -o credit ./cmd/credit
go build -o mall ./cmd/mall
```

Use an empty, private PostgreSQL database for settlement, separate from Hub.
The following example uses one database with two schemas and four new roles.
Run the SQL as the database administrator. Provision separate login credentials
through the deployment secret store. No role should inherit another service's
privileges or have access to Hub data. Disallow public schema creation and
cross-service role membership.

```sql
CREATE ROLE yourtj_credit_owner LOGIN NOINHERIT;
CREATE ROLE yourtj_mall_owner LOGIN NOINHERIT;
CREATE ROLE yourtj_credit LOGIN NOINHERIT;
CREATE ROLE yourtj_mall LOGIN NOINHERIT;
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
CREATE SCHEMA yourtj_credit AUTHORIZATION yourtj_credit_owner;
CREATE SCHEMA yourtj_mall AUTHORIZATION yourtj_mall_owner;
REVOKE ALL ON SCHEMA yourtj_credit, yourtj_mall FROM PUBLIC;
GRANT USAGE ON SCHEMA yourtj_credit TO yourtj_credit;
GRANT USAGE ON SCHEMA yourtj_mall TO yourtj_mall;
ALTER ROLE yourtj_credit_owner SET search_path = yourtj_credit;
ALTER ROLE yourtj_credit SET search_path = yourtj_credit;
ALTER ROLE yourtj_mall_owner SET search_path = yourtj_mall;
ALTER ROLE yourtj_mall SET search_path = yourtj_mall;
```

Inject only the named service's connection string and explicit policy into its
migration process. Use the `_owner` login, service-specific search path, and a
verified PostgreSQL TLS connection outside an isolated local rehearsal.

| Process | Database | Policy | Runtime key | Default private listener |
| --- | --- | --- | --- | --- |
| Credit | `YOURTJ_CREDIT_DSN` | `YOURTJ_CREDIT_POLICY=v1-20261013` | `YOURTJ_CREDIT_KEY` | `127.0.0.1:7251` |
| Mall | `YOURTJ_MALL_DSN` | `YOURTJ_MALL_POLICY=v1-20261013` | `YOURTJ_MALL_KEY` | `127.0.0.1:7252` |

Run `./credit -migrate` and `./mall -migrate` separately. They initialize their own
schema and exit. The following runtime grants apply after migrations. Recheck
them whenever tables change.

```sql
GRANT SELECT, INSERT ON ALL TABLES IN SCHEMA yourtj_credit TO yourtj_credit;
GRANT UPDATE ON yourtj_credit.credit_accounts TO yourtj_credit;
GRANT USAGE ON ALL SEQUENCES IN SCHEMA yourtj_credit TO yourtj_credit;
GRANT SELECT ON ALL TABLES IN SCHEMA yourtj_mall TO yourtj_mall;
GRANT INSERT ON yourtj_mall.mall_audits TO yourtj_mall;
GRANT INSERT, UPDATE ON yourtj_mall.mall_orders, yourtj_mall.mall_slots TO yourtj_mall;
GRANT USAGE ON ALL SEQUENCES IN SCHEMA yourtj_mall TO yourtj_mall;
```

Launch `./credit` and `./mall` with their unprivileged runtime roles and different
random secrets of at least 32 bytes. Use a supervisor. Restrict network access
to Hub. For remote processes terminate HTTPS on a private proxy in front of
each loopback listener. Keep clocks synchronized to within one minute.
Match the two keys in the Hub operator environment, with
`YOURTJ_CREDIT_URL=http://127.0.0.1:7251` and
`YOURTJ_MALL_URL=http://127.0.0.1:7252` for colocated processes. Only HTTPS
origins and numeric loopback HTTP origins are accepted. Omit trailing slash,
credentials, paths, query and fragment. Hub needs neither private database DSN.

## 2. Quiesce writers and review the opening

1. Put Hub behind maintenance, drain requests and stop the serving process,
   CLI writers, import jobs and daily XP runs. Record the current revision.
   Confirm the legacy ledger is consistent and the new services have empty
   business tables. Take and test a coordinated
   [backup](backup-and-recovery.md) of Hub, Credit and Mall including role
   grants. Check that no schema is excluded by the backup configuration.
2. Run the ordinary Hub `gooseforum migrate` first. The Hub CLI also runs normal
   startup migrations when configured. Preview never posts an opening or an XP
   award. Treat even preview as a privileged process.
3. In the **operator shell only**, inject the service URLs, keys and
   `YOURTJ_REWARDS_POLICY=v1-20261013`. Set `ADMIN_ID` to the operator's Hub ID.
   Record a UTC cutoff in whole seconds after the last write, using exactly the
   same value for every attempt.

```sh
CUTOFF=$(date -u +%Y-%m-%dT%H:%M:%SZ)
gooseforum rewards preview --actor "$ADMIN_ID" --at "$CUTOFF"
```

Review the aggregate JSON and store its `Digest` and cutoff with the approval.

| Output | Review |
| --- | --- |
| `Accounts`, `Bots`, `Sponsors` | Reconcile non-deleted human accounts, excluded non-human accounts and active sponsor badges. |
| `Initial`, `Compensation` | Compare the sum of per-account maxima with the source extract. Compensation is the amount above legacy points. |
| `Negative`, `MissingPoints` | Inspect negative balances and missing rows. Missing points contribute zero. For points −5 and prestige 0 the opening posts −5 and a separate +5. |
| `SkippedDates`, `AfterCutoff` | Check missing or estimated publication dates. Stop on any post-cutoff activity, creation or publication. Recheck writer isolation and preview a new cutoff. |
| `XP`, `Levels` | Check total backfill and level distribution including pre-existing XP. Lv0 is ineligible. Review outliers and data completeness with maintainers. |

The preview reads a consistent snapshot. Each eligible account receives the
proposed +250 baseline once if there is recent activity evidence within 90 days.
Only actual first-public times on still-visible, ordinary forum content provide
daily backfill. Compare actual publication instants across time zones. The earliest
qualifying topic earns +10 and reply +5 per Shanghai day. Equal instants use the
smaller post ID. Later qualifying posts still count toward recent activity, even
if only the later post falls within the 90-day window. No past heartbeat, like,
check-in, Wiki contribution or registration duration
is inferred. Old prestige affects only the Credit opening. Hub retains restricted
source keys, rule version and account attribution for reversals. Preserve the
original legacy rows and backup for audit.

## 3. Stage and resume

Set `DIGEST` to the reviewed value. Recheck the cutoff, target database and admin.
Leave every writer stopped.

```sh
gooseforum rewards stage --actor "$ADMIN_ID" --at "$CUTOFF" --approve "$DIGEST"
gooseforum rewards resume --actor "$ADMIN_ID" --approve "$DIGEST"
gooseforum rewards reconcile --actor "$ADMIN_ID"
```

Stage checks the digest again in the transaction that binds batch 1, publishes
the XP policy, installs the frame definitions, stores snapshots and imports XP.
A conflicting style or digest aborts the transaction. If the command loses its
response, rerun with the same arguments. Never edit the batch to accept a second
opening.

Resume records legacy points and any positive difference from
`max(points, prestige)` separately. It grants the supporter frame to each
snapshot sponsor, verifies each balance, then checks the journal and projections.
A failed response may follow a committed remote action. Fix the cause and run
resume again with the same digest. Only a successful reconciliation sets the
ready flag. Confirm both `drift` and `total` are zero.

## 4. Start and observe Hub

Inject the approved Hub environment into the single serving process and run
`gooseforum serve` behind maintenance. Keep `cron.enabled` on, or arrange
supervised execution of the equivalent operator commands. A staged but incomplete
batch, missing policy after cutover, or invalid client settings stop startup.
Run the following checks before opening traffic.

- Check the private wallet as a controlled, eligible user. Compare Credit with
  the approved opening. Check the level and the supporter frame if applicable.
- Verify the public account omits amounts and that anonymous posts still omit
  their owners. Only the owner should receive an exact XP total and daily gain.
- Review worker errors, run reconciliation and check the failure queue. Keep the
  provider keys, DSNs and audit responses out of public logs.

With cron enabled the scheduler starts these jobs at the indicated minute in
its local clock. XP day selection always uses Asia/Shanghai.

| Schedule | `gooseforum rewards` action | Effect |
| --- | --- | --- |
| Every minute | `drain` | Claims up to 500 due facts with one-minute leases. Errors back off, permanent failures remain queryable. |
| Every minute | `recover-orders` | Continues payment, delivery, revocation and refunds using the original order. |
| Every minute | `heat` | Completes or refunds pending promotions. |
| Minute 5 each hour | `daily` | Runs the existing daily-base settlement for today, starting on the cutover date. |
| Minute 37 each hour | `reconcile` | Checks total balance, account projections, unbalanced postings and missing journal records. |

Only the current day is scheduled. Review the [single-date XP guide](xp-daily-settlement.md)
before repairing a missed day. Check eligibility history and the approved start
date. Replays retain their original Shanghai day.

## 5. Investigate and recover

For an incident, set `YOURTJ_REWARDS_PAUSED=1` and restart Hub with the same
approved policy. This blocks new user purchases and boosts and suspends
automatic delivery and daily jobs. Hub still records business facts.
Reconciliation and manual corrections remain available. To stop every write,
including running requests and operator commands, use maintenance and quiesce
all three processes. Removing the policy after staging is unsafe and fails
the startup check.

```sh
gooseforum rewards failures --actor "$ADMIN_ID"
gooseforum rewards audit --actor "$ADMIN_ID" --user "$USER_ID"
gooseforum rewards orders --actor "$ADMIN_ID" --user "$USER_ID"
gooseforum rewards reconcile --actor "$ADMIN_ID"
```

Read at most 100 rows per page. Pass `--before` with the oldest ID on the current
page. Credit audit with a user filter includes that user's signed change,
including author revenue and refunds. Without a filter it shows the initiating
account's movement. Public activity source keys are withheld. Use only the
restricted store and an authorized investigation to correlate an event ID
with its evidence. Never share account-to-persona mappings.

Each mutation below requires `--actor`, `--key` and `--reason`. Record a unique,
non-sensitive case identifier and a short reason. Reuse the identical arguments
on a timeout. A conflicting payload under an existing key indicates an operator
error. Keys for ticket closure and order refunds must match the original record.

| Action | Additional input and handling |
| --- | --- |
| `ticket`, `resolve` | Provide `--user`. Open a case for a discrepancy and resolve it with the same key after checking the repair. |
| `replay` | Provide `--fact` from the failure queue after fixing the cause. An active lease cannot be stolen. |
| `withdraw` | Provide the verified `--fact` to void an event or reverse an original award, including historical XP. |
| `adjustment` | Supply `--user` and a nonzero signed integer `--amount` for a reviewed correction. Retain both the original and the adjustment. |
| `grant` | Supply the verified `--user` and `--sku` for a manual replacement or verified supporter grant. No cash data enters Credit. |
| `refund` | Use `--user` and the Mall order key from `orders`. A paid or delivered order is revoked before reimbursement. A zero-price grant is only revoked. |
| `wiki-confirm` | Verify an accepted YourTongji/YourTJ-Wiki PR and its Hub author. Supply `--user`, the canonical HTTPS GitHub PR URL in `--pr` and the actual timestamp in `--at`. A public login alone is insufficient. |
| `wiki-withdraw` | Supply `--user`, `--pr` and a fresh case key to retract that PR's award. |

Ticket, resolution and adjustment receipts report only the action and status.
Use the filtered audit to check the signed movement and the wallet for a balance.
Reconciliation reports the drift count and system-wide total.

An unavailable style may leave a paid order awaiting fulfilment. Restore the
approved style and retry the same order or refund it. For an ambiguous payment
response recover the pending order before attempting a manual correction.
Avoid parallel manual credits. Remove the pause once the cause is fixed,
restart Hub, drain the backlog and recheck the statements, failure queue,
orders and reconciliation.

For a failed rehearsal before traffic, restore **all three** coordinated backups
and matching binaries and environment together while offline. A pre-cutover
restore after new writes would discard real activity. Keep traffic stopped,
preserve evidence and reconcile or compensate those writes under a reviewed
recovery plan first. Never clear a ready flag, edit append-only tables, or start
the legacy points writer against a partially restored database.

See the [ownership decision](../decisions/0139-rewards-settlement-boundaries.md),
[operator authorization](../../apps/gooseforum/app/service/economyservice/operations.go)
and [services](../../apps/gooseforum/internal/settlementserver/server.go).
