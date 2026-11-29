# Mobile release channel extension

## Status

Accepted
Class: process

## Context and Problem Statement

Android, iOS and HarmonyOS share a marketing version and structured mobile changelog, but their
native builds and store reviews can finish independently. A release may therefore publish one
platform before another is ready. Rebuilding all platforms under a new marketing version wastes
distribution work and makes the same product change appear as multiple releases.

## Decision Drivers

- Add a missing platform to the already published marketing version without rebuilding other
  channels.
- Reuse the reviewed structured changelog while excluding platform-specific entries from the new
  channel.
- Preserve the original source, immutable tag, release receipts and signed artifacts.
- Keep the ordinary RC, Confirm, publication, recovery and catalog checks.

## Considered Options

1. Add a controlled `extend` operation for a missing HarmonyOS channel.
2. Rebuild every platform under a new marketing version.
3. Mutate the merged original release request after one channel has published.

## Decision Outcome

Choose option 1. `extend` accepts a completed original release candidate without
`harmony-apptest`. It resolves the original source and marketing version, allocates one new native
build number, and creates a new RC request. Shared changelog entries are copied to the HarmonyOS
note; platform-specific entries and wording are omitted. The original immutable version tag remains
the shared marketing identity, while a new `mobile-build-*` reservation identifies the added binary.

The extension still requires a production RC, exact operator Confirm and original-artifact
publication. It cannot add a channel already present, change the source or version, replace the
original tag, or publish an existing channel again.

The display-only release catalog keys records by version and native build number. A channel extension
therefore appears as a second build row under the same marketing version. Channel-filtered clients
and status endpoints select only the row carrying their channel, so the shared version name does not
create a cross-channel overwrite.

## Pros and Cons of the Options

### Channel extension

- Good, because already published channels are not rebuilt.
- Good, because the marketing version and reviewed shared copy stay aligned.
- Bad, because the release protocol gains one operation and must distinguish shared from
  platform-specific changelog evidence.

### New marketing version for all channels

- Good, because it uses the ordinary release path without another operation.
- Bad, because it repeats Android/iOS distribution and presents the same feature set as a newer
  product release.

### Mutate the original request

- Good, because it superficially keeps one candidate.
- Bad, because merged candidate bytes and receipts would stop matching the immutable approval.

## Links

- [Release operations](../operations/releases.md)
- [Mobile releases](../operations/mobile-releases.md)
- [Reviewed release pipeline](0055-reviewed-release-pipeline.md)
