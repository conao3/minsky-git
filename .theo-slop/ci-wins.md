# CI execution time

One Ubuntu job in .github/workflows/ci.yml runs make check in the Nix dev shell and builds the packaged CLI. The two steps verify different outputs and share the job's Nix store. Both actions use release tags matching actions.lock. No Cargo dependencies, explicit tool builds, duplicate package build or Nix job limit appear. The generated repository's fetch.parallel=1 preserves execution order.

## One conditional saving

The workflow lacks PR concurrency cancellation. Group by workflow and PR number, with a unique run ID fallback for master. Cancel in progress only for PRs. If cancellation skips an entire obsolete test invocation, the measured local equivalent is 8.577343 to 11.074494 execution seconds (median 9.5816145). A single uninterrupted run saves 0 seconds. This estimate excludes queue time, setup, packaging and cancellation overhead. Hosted savings are unmeasured.

No explicit cross-run Nix store cache or job timeout is configured. Cache transfer costs and a suitable timeout require runner data. Neither earns a measured saving here. No workflow edits.

WORKFLOW_ACTIONS_LOCK_NEEDED: no
