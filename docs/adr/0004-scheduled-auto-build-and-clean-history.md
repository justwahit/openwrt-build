# Scheduled checks build and release new OpenWrt versions; only the newest release is kept

A daily scheduled run resolves the latest stable OpenWrt release and, only when no published GitHub Release tagged `openwrt-v<version>` exists for it, builds and publishes that firmware automatically (a release job validates and stages a draft, deletes every existing public release and its tag, then promotes the draft), because the point of this repository is an always-current Redmi AC2100 image rather than an archive of historic builds. This supersedes ADR-0002's manual-only/opt-in/durable-release aspects; ADR-0003's dynamic resolution and `OPENWRT_REF` override still apply. Old runs of this workflow are likewise deleted (best-effort, excluding the current run) at the start of manual and scheduled runs, so the Actions tab shows only the current run; a heartbeat commit at most every ~50 days is the best-effort keep-alive against GitHub auto-disabling schedules after 60 quiet days.

## Considered Options

- Separate checker workflow dispatching the build via API: rejected, a single workflow keeps outputs in one run and avoids token-dispatch plumbing; `GITHUB_TOKEN` dispatch would have worked but adds extra failure surface.
- State file recording the last built version, committed back by a bot: rejected, ADR-0003 deliberately records nothing in-repo and the deterministic release tag is self-describing state; a file also pollutes git history (heartbeat commits excepted).
- Publish the new public release first, then prune the rest: rejected for the public tag-exact transition. A draft is instead staged and validated before existing public Releases are removed, then the draft is promoted to the final tag.
- Keeping the last N releases/runs for rollback or debugging: rejected, rollback is by rebuilding a pinned `OPENWRT_REF`, and old run artifacts/logs are accepted as gone once a newer run starts.

## Consequences

Only the newest firmware is downloadable from Releases at any time, and a manual release of an older pinned version replaces the newer one until the next scheduled check restores the latest. The daily schedule may still be silently disabled after 60 days without repository activity if the heartbeat inference is wrong; re-enabling is one command (`gh workflow enable`). Deleting old runs also deletes their artifacts, so anything not released is lost when the next manual or scheduled run starts.

Manual dispatch artifacts identify the firmware variant in their artifact name (`ipv4` or `ipv6`), and Release publication preflights an existing Release for the same OpenWrt tag so an IPv4 build cannot replace an existing IPv6 Release, or vice versa. The Release remains uniquely identified by `openwrt-v<version>`; the same-ref variant guard prevents silent cross-variant replacement while preserving the latest-only policy.

Release publication first validates the required firmware assets and stages them in a draft tagged for the workflow run. Existing public Releases are deleted only after the draft upload succeeds; the draft is then renamed to the public OpenWrt tag and published. This prevents a failed asset upload or release creation from destroying the last known-good firmware Release.
