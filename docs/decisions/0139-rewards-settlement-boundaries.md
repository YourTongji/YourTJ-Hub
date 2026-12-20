# Settlement boundaries for XP, Credit and Mall

## Status

Proposed
Class: architecture

## Context and Problem Statement

The forum can award points atomically with publication. Separate credit and order
stores cannot participate in that local transaction. A crash after charging an
account can leave an undelivered order. A late success can arrive after a refund.
The product also needs a single identity for quotas while keeping anonymous
publication activity private.

## Decision Drivers

- Preserve the existing forum writer until an operator approves a complete opening snapshot.
- Retain the ability to reverse an award without restoring its daily allowance.
- Keep one account per numeric Hub user and one owner for each business record.
- Keep balances, evidence and exact activity times out of public profile responses.
- Permit independent service restarts and recovery with no direct cross-schema writes.

## Considered Options

- Keep points, orders, experience and inventory in one Hub database.
- Move settlement and all decoration inventory to Mall and Credit at the same time.
- Separate the payment and order stores while retaining Hub ownership of identity, XP and equipment.

## Decision Outcome

Propose the third option under an explicit, versioned policy. The default deployment
retains [local transactional points](0132-transactional-publication-points.md).
Enabling the new writer requires a reviewed Hub batch, a reconciled Credit opening
and the same approved policy in all three processes. A mismatch stops startup.
The policy's rollout and values require a separate product and operations decision.

Hub commits each qualifying fact in the transaction that changes the business
record. A leased worker settles XP locally and sends an authenticated command to
Credit. Each owner stores a durable receipt keyed by the business event. A
withdrawal supersedes a pending delivery, including one that already crossed the
network. The two balances can temporarily differ in freshness. A retry cannot
issue the same award twice. A failed fact remains available to an audited operator.

Credit owns the double-entry journal, balances and refunds. Mall owns product
prices, order state, grant decisions and order history. Hub coordinates payment,
delivery and compensation without holding a database transaction across services.
Following [the decoration decision](0082-hub-decoration-entitlement-ownership.md),
Hub remains the sole authority on wearable inventory and the selected outfit.
A Hub delivery receipt fences out stale grants after revocation. The numeric actor
is resolved inside Hub. Clients cannot nominate a recipient, a payment price for
a frame, a reward source or a payment counterparty.

## Pros and Cons of the Options

### Single store

- Local commits are simple and support the default forum installation.
- The payment ledger and catalog share the forum's database privileges and deployment cycle.

### Replace the decoration owner

- Mall would implement the whole shopping experience.
- Existing manual entitlements, revocations, equip operations and rendering would
  need a coordinated ownership migration. Two authoritative inventories can diverge.

### Independent settlement with Hub fulfilment

- The order can be retried after a lost response, compensated after payment and
  reconciled against the payment journal. Existing outfit behavior remains compatible.
- Operators must isolate service credentials, observe pending work, and back up and
  recover three related stores together. Users can see an order awaiting fulfilment.

## Links

- [Product rules and outstanding decisions](../product/credit-and-escrow.md)
- [Cutover and recovery](../operations/rewards-cutover.md)
- [XP policy and levels](0090-xp-ledger-and-dynamic-levels.md)
- [Hub coordinator](../../apps/gooseforum/app/service/economyservice/service.go)
- [Credit ledger](../../apps/gooseforum/internal/credit/ledger.go)
- [Mall orders](../../apps/gooseforum/internal/mall/orders.go)
- [Private command protocol](../../apps/gooseforum/internal/settlement/protocol.go)
