# Credit service deployment

`Partial` — the optional [Credit binary](../../apps/gooseforum/cmd/credit/main.go)
and [Mall binary](../../apps/gooseforum/cmd/mall/main.go) share a source tree with
Hub. Each runs under its own PostgreSQL role. This directory holds no live
credentials or automatic deployment.

Review the [product rules](../../docs/product/credit-and-escrow.md) and follow
the [cutover and recovery tutorial](../../docs/operations/rewards-cutover.md)
before enabling the services.
