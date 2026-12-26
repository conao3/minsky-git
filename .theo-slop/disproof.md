# Stage 2 independent disproof

Reviewed Stage 1 at `04390ad63e07b0cb7e0fad4d9404683e78f700c2` against base `b602e1631a9c2aed7605627d823b7d9cf5231173`.

**3 survived, 2 disproved, 0 vetoed.** Counts cover the five audit.json findings. The two supplementary leads are assessed separately.

Static review via GitHub API. Cloud provisioning failed. No independent shell runs, Nix builds or benchmark executions.

## CLI-1 (survived) - argument handling

bin/git-minsky:298-315

After --output parsing, the dispatcher joins only positions 1 and 2. With `help '' extra` the key is `help `, so usage_top runs successfully and position 3 is ignored. Ordinary `help extra` does reach 252. The machine help guard does not cover this arm. Reject malformed argument lists with 252 while preserving no arguments, help, machine and machine help with either supported output mode.

## TEST-1 (survived) - exit status coverage

tests/run.sh:18-22,62,123-129,133-150,165,184,202-204

At line 62 the last command of state returns the CLI status, but the enclosing command is expect_equal. Bash uses the function's status even under set -e. A producer printing the expected state and exiting 1 leaves matching bytes and a successful final printf. The same gap covers validation and creation JSON. Capture the result in a standalone assignment with an explicit failure check before comparing. Keep expect_error's separate status checks and the intentional fetch failure handling.

## DOC-1 (survived) - incorrect example formulas

examples/double.prog:1, examples/halve.prog:1, README.md:Quick start

The quick start works because B defaults to zero. Neither program clears B. Each successful double decrement increments B twice, and halve increments B once per complete pair of decrements. Thus B_out = B_in + 2*A_in or B_in + floor(A_in/2), respectively. Lines 70 and 75 expect 4 for (1,2) and (1,4), where the unqualified formulas predict 2 and 0. Correct only the descriptions. Preserve the examples' instructions and halt states.

## DUP-1 (disproved) - duplicated setup

tests/run.sh:9-11,34-41

The environment settings match. timeout needs an executable, while git_local is a shell function used directly for ordinary Git calls and the fallback. A shared array could express both, but no configuration drift, defect or saved invocation was found. Keep both paths and the 20-second guard.

## DUP-2 (disproved) - duplicated logic

bin/git-minsky:160-163,241-242

The compiler emits only instruction specs. Creation writes exactly one extra B-to-A refspec before them. Each reported count correctly includes it. Validation text and JSON are mutually exclusive, and creation text omits the count. Only one sum runs per invocation. Tests cover 3 for halt and 4 for inc plus halt. Sharing the sum would add bookkeeping without correcting behavior or demonstrating a speedup.

## Supplementary leads

**10wh.md (hold)**

Recomputing all ten A/B ratios gives a median of 17.3200x and a second-smallest ratio of 14.4511x. The proposed slice at bin/git-minsky:113 removes one final CR under LC_ALL=C, including on a CR-only line, and skips empty lines safely. The measurements cover a single 250000-byte comment body with fixed run order. I could verify the arithmetic but could not independently reproduce the timing. No general CLI or fetch speedup is established.

**ci-wins.md (reject)**

The workflow runs make check and nix build for different purposes. PR cancellation saves zero on an uninterrupted run. The ten local test runs measure neither overlapping PR frequency nor hosted savings. No evidence supports changing caching, timeouts or fetch.parallel=1.

## Compatibility and timeout safeguards

flake.nix packages the same bin/git-minsky script. Preserve all three machine commands, help forms, named options, JSON keys, tab-separated fields, exit codes, program syntax and ref layout in api-surface.before.txt. No API removal or caller migration is justified.

No victim sleep exists in the reviewed paths. tests/run.sh:34-47 checks timeout status and the halt marker. The forever test uses bounded fetch self calls. Keep these protections unchanged.

WORKFLOW_ACTIONS_LOCK_NEEDED: no
