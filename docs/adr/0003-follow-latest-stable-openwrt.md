# Follow the latest stable OpenWrt release dynamically

The build script resolves the newest stable OpenWrt tag (semver-max `vX.Y.Z`, excluding `-rc` prereleases) via `git ls-remote` at every run instead of building a ref pinned in this repository, so local and CI builds always use the latest released OpenWrt with no edits here, while an explicit `OPENWRT_REF` env override (also exposed as the optional `openwrt_ref` dispatch input) preserves exact-version reproducibility and rollback on demand. This supersedes the pinning rationale formerly in ADR-0002; the rest of that decision (manual-only full builds, opt-in releases) stands.

## Considered Options

- Bot PRs bumping a pin: rejected, they need a scheduled workflow, write tokens and PR plumbing to achieve what per-run resolution does directly.
- Tracking the `openwrt-25.12` branch HEAD: rejected, it contains unreleased commits with moving feed pins, so two runs can differ.
- Freezing the series (e.g. only `25.12.x` bumps automatically): rejected for now, deliberate major-version jumps are the point of "follow latest"; manual dispatch timing plus the `OPENWRT_REF` override cover rollback.
- Delaying adoption of a new series until its `.1` point release: rejected, point-release fixes for `.0` regressions are real but the added resolver complexity is not justified while full builds are manual-only (nothing is flashed automatically).

## Consequences

The same wrapper commit can produce different firmware over time as upstream releases appear, unless a build is pinned via `OPENWRT_REF`. Cache keys and release text are therefore derived from the resolved ref rather than hard-coded, an existing build tree switches refs automatically when tracked-clean (`dl/` downloads survive, stale artifacts are cleaned), and a failed resolution fails the build fast instead of silently building a stale version.
