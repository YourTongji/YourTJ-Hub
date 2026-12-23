# Status collection source timeouts

## Status

Accepted
Class: architecture

## Context and Problem Statement

The status collector applied one eight-second fetch budget to every source, with a fifteen-second
budget for the authenticated Umami device report ([0046](0046-status-device-aggregates.md)).
Umami now runs on a small self-hosted NAS where 7d/30d aggregates take 5–19 seconds, so normal
queries exceed the old budget and every scheduled collection fails (`umami 30d/7d` and
`umami devices-7d/30d`), even though the collector job allows five minutes and the other sources
respond well within eight seconds.

## Decision Drivers

- Let slow but healthy Umami queries finish without failing the whole collection.
- Keep bounded budgets so a stuck upstream cannot hold the job indefinitely.
- Keep fast providers (Komari, Uptime Kuma) on the tight eight-second budget.
- Stay inside the five-minute collector job timeout, including runner setup and R2 writes.

## Considered Options

1. Give Umami traffic and device reports separate, longer bounded budgets.
2. Raise one global budget for all providers.
3. Fix only the NAS Umami query latency without changing collector budgets.

## Decision Outcome

Choose option 1. Umami traffic collection keeps a 45-second budget per range; the authenticated
device report (login plus 24h/7d/30d reports) shares a 90-second budget. Komari and Uptime Kuma
retain the eight-second default. A source that exceeds its budget still fails and keeps its
previous snapshot timestamp, as before.

This supersedes the timeout budget stated in [0046](0046-status-device-aggregates.md); the
device-aggregate design in that record otherwise remains in effect.

## Pros and Cons of the Options

### Separate source budgets

- Good, because slow Umami queries succeed while fast providers stay strict.
- Good, because the worst case remains well inside the five-minute job timeout.
- Bad, because the budgets must be revisited if data volume changes again.

### One global budget

- Good, because there is one value to maintain.
- Bad, because a stuck fast provider can hold the job longer and slow sources are no longer
  distinguishable.

### Query-only fix

- Good, because it addresses the immediate NAS latency.
- Bad, because the collector stays brittle against normal slow queries on a small NAS.

## Links

- [0046 Status device aggregates](0046-status-device-aggregates.md)
- [Status product semantics](../product/server-status.md)
- [Status collection configuration](../operations/status-cloudflare.md)
