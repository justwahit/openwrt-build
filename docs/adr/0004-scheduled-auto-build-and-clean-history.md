# Scheduled checks build and release new OpenWrt versions; only the newest release is kept

A daily scheduled run resolves the latest stable OpenWrt release and, only when no published GitHub Release tagged `openwrt-v<version>` exists for it, builds and publishes that firmware automatically (a release job first deletes every existing release and its tag, then creates the new one), because the point of this repository is an always-current Redmi AC2100 image rather than an archive of historic builds. This supersedes ADR-0002's manual-only/opt-in/durable-release aspects; ADR-0003's dynamic resolution and `OPENWRT_REF` override still apply. Old runs of this workflow are likewise deleted (best-effort, excluding the current run) at the start of manual and scheduled runs, so the Actions tab shows only the current run; a heartbeat commit at most every ~50 days is the best-effort keep-alive against GitHub auto-disabling schedules after 60 quiet days.

## Considered Options

- Separate checker workflow dispatching the build via API: rejected, a single workflow keeps outputs in one run and avoids token-dispatch plumbing; `GITHUB_TOKEN` dispatch would have worked but adds extra failure surface.
- State file recording the last built version, committed back by a bot: rejected, ADR-0003 deliberately records nothing in-repo and the deterministic release tag is self-describing state; a file also pollutes git history (heartbeat commits excepted).
- Publish the new release first, then prune the rest: rejected in favour of the requested delete-then-release order inside the release job, which is still safe because it runs only after a successful build.
- Keeping the last N releases/runs for rollback or debugging: rejected, rollback is by rebuilding a pinned `OPENWRT_REF`, and old run artifacts/logs are accepted as gone once a newer run starts.

## Consequences

Only the newest firmware is downloadable from Releases at any time, and a manual release of an older pinned version replaces the newer one until the next scheduled check restores the latest. The daily schedule may still be silently disabled after 60 days without repository activity if the heartbeat inference is wrong; re-enabling is one command (`gh workflow enable`). Deleting old runs also deletes their artifacts, so anything not released is lost when the next manual or scheduled run starts.
