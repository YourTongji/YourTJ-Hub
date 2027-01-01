# yourtj-hub Docs Center

> Doc type: documentation index
>
> Status: Active
>
> Owner: Platform maintainers
>
> Last verified: 2026-12-11

This is the single entry point for yourtj-hub product, architecture, development, and operations specs.
Docs describe only the currently supported model; stale phase plans, PR delivery checklists, and
duplicate API/DDL snapshots are not kept long-term in the current doc tree (git history owns archival).

## How to decide the fact source

Different questions are owned by different sources; no single "goal vs. current state" ordering:

| Question | Authoritative source |
|---|---|
| How the product should work | `docs/product/` |
| Security, privacy, compliance hard constraints | `AGENTS.md` and `docs/security/` (until then, AGENTS.md) |
| HTTP request/response structure | `apps/gooseforum/app/http/controllers`; for OpenAPI-covered operations, `packages/api-contract/openapi.yaml` |
| Deployed database structure | Migrations under `apps/gooseforum/app/migration` |
| Current code behavior | Source, automated tests, and the deployed version |
| Development, test, and PR process | `docs/development/` |
| Deployment and incident handling | `docs/operations/` |

When these sources disagree, do not pick a convenient version and keep going. Treat the difference as a
defect and fix the contract, implementation, tests, and related docs in the same PR, or record it
explicitly as `Partial`.

## Implementation status words

Product docs use only these four implementation states:

- `Current`: the user-reachable required chain, backend constraints, and corresponding verification all exist.
- `Partial`: only some layers are done; must state which of Web, API, schema, worker, ops process, or tests is missing.
- `Planned`: the target business rules are formed but not delivered; must not be claimed usable in UI or marketing.
- `Decision needed`: data model, permissions, or product direction still need an owner decision; must not be
  implemented by default before the decision.

Status words apply to concrete, verifiable behavior, not to whole domains. A domain can have a `Current`
backend base and a `Partial` end-to-end product chain; the former must not be used to claim the whole
feature is complete.

Docs themselves use `Active`, `Draft`, `Deprecated` for lifecycle. That is separate from implementation
status. Do not use PR-relative "shipped this / later" labels as long-term status.

## Index

### Product

- [Vision & principles](product/vision-and-principles.md)
- [Current state & gaps](product/current-state.md)
- [Forum experience](product/forum.md)
- [Persistent anonymous identity and restricted administration](product/anonymous-identity.md)
- [Feed ranking, measurement and admin statistics](product/feed-ranking.md)
- [Courses, reviews & scheduling](product/courses-and-scheduling.md)
- [Mobile experience](product/mobile-experience.md)
- [Mobile interaction and layout standard](product/mobile-design-system.md)
- [Emoji rendering](product/emoji-rendering.md)
- [Wiki authoring](product/wiki-authoring.md)
- [My campus & official identity](product/campus.md)
- [Campus map](product/campus-map.md)
- [Server status](product/server-status.md)
- [Identity, login & account lifecycle](product/identity-and-access.md)
- [Avatar frames & nickname styles](product/profile-decorations.md)
- [Avatar frame artwork generation](product/avatar-frame-generation.md)
- [Points & cross-platform settlement](product/credit-and-escrow.md)

### Architecture

- [System overview & domain boundaries](architecture/system-overview.md)
- [Contracts, data & derived projections](architecture/contracts-and-data.md)
- [Mobile state, events and cache boundaries](architecture/mobile-state-and-cache.md)

### Development

- [Development entry](development/README.md)
- [Local environment](development/local-development.md)
- [Testing strategy & commands](development/testing.md)
- [Issues, requirements, review & pull requests](development/pull-requests.md)
- [Documentation governance](development/documentation.md)
- [Licensing](development/licensing.md)
- [Newcomer orientation (repo-seed)](development.md)
- [Go dependency vulnerability scanning](development/dependency-scanning.md)

### Operations

- [RC and confirmed releases](operations/releases.md)
- [Continuous dev delivery](operations/release-cycles.md)
- [Academy and attachment migration](operations/academy.md)
- [Deployment & release](operations/deployment.md)
- [Database backup, WAL archiving & disaster recovery (Cloudflare R2)](operations/backup-and-recovery.md)
- [Host security maintenance](operations/host-security.md)
- [1Panel OpenResty security maintenance](operations/proxy-security.md)
- [Agent events and external runners](operations/agents.md)
- [Anonymous identity permissions and recovery](operations/anonymous-identity.md)
- [Feed ranking operations](operations/feed-ranking.md)
- [Inbox regression and load tests](operations/inbox-regression.md)
- [Campus connection operations](operations/campus.md)
- [Daily XP settlement operations](operations/xp-daily-settlement.md)
- [Independent status site on Cloudflare](operations/status-cloudflare.md)
- [Mobile releases and signing](operations/mobile-releases.md)
- [Object storage](operations/object-storage.md)
- [Oryn repository maintenance](operations/oryn.md)

### Governance

- [Governance layer & upgrade channel](../.repo-seed/update-strategy.md) — repo-seed manifest,
  gates (`node scripts/run-gates.mjs`), and capability state
- [Specs (external pointer)](specs/README.md)
- [Postmortems](postmortems/README.md)

### Decision records

- MADR decision log lives in [decisions/](decisions/) — in git, append-only numbering,
  supersede instead of rewrite, enforced by `node scripts/verify-decisions.mjs`
  (gate in `node scripts/run-gates.mjs`). The legacy host-note ADR archive is frozen:
  read-only history, no new records.
