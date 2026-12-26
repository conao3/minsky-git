# Stage 1 audit

Scope at b602e1631a9c2aed7605627d823b7d9cf5231173 includes all of bin/git-minsky, tests/run.sh, all five example programs, Makefile, flake.nix, flake.lock, the CI workflow and actions.lock. README.md supplies the CLI and example contracts.

Ten native runs passed with 56 success lines each. Median wall time was 9.582 seconds. No flake was observed. The VM lacks Nix, so this baseline covers the test target only. Some timing probes overlapped the test loop.

## Findings for independent verification

### CLI-1 argument handling

bin/git-minsky:298-315

`bin/git-minsky help '' extra` prints help and exits 0. The top-level case joins only the first two arguments and ignores the rest. Extra arguments should return 252.

### TEST-1 exit status coverage

tests/run.sh:18-22,62,123-129,133-150,165,184,202-204

Passing command substitution directly to expect_equal discards the producer's exit status. Correct stdout followed by exit 1 passes. Capture output in a separate assignment and check success before comparing it.

### DOC-1 incorrect example formulas

examples/double.prog:1, examples/halve.prog:1, README.md:Quick start

Both programs accumulate into B. The results are B_in + 2*A_in and B_in + floor(A_in/2). The stated formulas require initial B=0. tests/run.sh:70,75 verifies 4 and 4 for inputs (1,2) and (1,4).

### DUP-1 duplicated setup

tests/run.sh:9-11,34-41

The timeout path duplicates git_local's clean environment and Git invocation. A shared command array could keep both paths consistent. Preserve the fallback for hosts without timeout.

### DUP-2 duplicated logic

bin/git-minsky:160-163,241-242

Three output paths add one to the length of specs for the shared copy refspec. Computing the total once after validation would keep both CLI commands consistent.

## Negative checks

No unconditional passes, redundant wrappers, comments merely restating code, dead legacy paths or fixed sleeps found. The stdout comparisons can fail on content. The state helper selects text format and expect_reject checks cleanup. The 20-second timeout limits recursion and only costs the actual runtime on success. No deletion proposed.
