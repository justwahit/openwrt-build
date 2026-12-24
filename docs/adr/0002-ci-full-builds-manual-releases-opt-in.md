# Full firmware builds run manually in CI; releases are opt-in

Full OpenWrt compilations run in GitHub Actions only on manual `workflow_dispatch` (pushes to `main` run the minutes-long verify path), and a GitHub Release is published only when the operator opts in at dispatch, because push-triggered full builds would burn hours of runner time on every commit for an image that only changes when a dispatch is intentional (see ADR-0003 for how the OpenWrt ref is resolved). Firmware otherwise lives as a 7-day build artifact, so the Release — not the artifact — is the durable publication path, and the write-capable token is confined to a separate release job that runs only when opted in.

## Considered Options

- Push-triggered full builds: rejected, they would burn hours of runner time on every commit.
- Artifact-only publication: rejected as the sole path, artifacts expire after 7 days and count against account storage quota.
- Caching the whole build tree: rejected for now, it risks the 10 GB per-repo cache cap and stale-tree bugs; only `dl/` downloads and ccache are cached.

## Consequences

Building firmware requires an explicit manual dispatch in the Actions tab; anything meant to be kept must be published as a Release at dispatch time.
