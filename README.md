<p align="center"><img src="docs/assets/banner.png" alt="minsky-git: a two-counter Minsky machine that runs on git fetch refspecs" width="880"></p>
<p align="center"><strong>A two-counter Minsky machine that runs on git fetch refspecs</strong></p>
<p align="center"><a href="https://github.com/conao3/minsky-git/actions/workflows/ci.yml"><img src="https://github.com/conao3/minsky-git/actions/workflows/ci.yml/badge.svg" alt="CI"></a> <a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache--2.0-blue.svg" alt="License: Apache-2.0"></a> <a href="https://github.com/conao3/minsky-git/stargazers"><img src="https://img.shields.io/github/stars/conao3/minsky-git?style=flat" alt="GitHub stars"></a></p>
<p align="center"><a href="#quick-start">Quick start</a> | <a href="#how-it-works">How it works</a> | <a href="#program-format">Program format</a> | <a href="#license">License</a></p>
<h1>minsky-git</h1>

Git can evaluate a Turing-complete machine without hooks, `!` shell aliases, or smudge/clean filters. `minsky-git` compiles a two-counter Minsky machine program into `.git/config` fetch refspecs so `git fetch loop` executes the program until it halts. State transitions rely solely on refspec glob matching, `remote.<name>.prune`, and a self-referencing remote group.

## Quick start

Run `git-minsky` directly from `bin/git-minsky` or via the Nix flake package (`git-minsky`).

Write a small program that moves counter `a` into counter `b` (`add.minsky`):

```text
0 dec a 1 2
1 inc b 0
2 halt
```

Validate the program, generate a repository with initial counter values, execute it with `git fetch loop`, and inspect the result:

```bash
bin/git-minsky machine validate-program --program file://$PWD/add.minsky

bin/git-minsky machine create-repository \
  --repository-path /tmp/minsky-add \
  --program file://$PWD/add.minsky \
  --counter-a 3 \
  --counter-b 2

bin/git-minsky machine describe-state --repository-path /tmp/minsky-add
git -C /tmp/minsky-add fetch loop
bin/git-minsky machine describe-state --repository-path /tmp/minsky-add
```

Before and after `git fetch loop`:

```text
# Before fetch
state=0  a=3  b=2  ref=refs/A/s0x111y11z

# After fetch
state=2  a=0  b=5  ref=refs/A/s2xy11111z  (halted)
```

## How it works

| Mechanism | Role in execution |
| --- | --- |
| State ref | Encodes machine state and unary counters in `refs/A/s<state>x<a_ones>y<b_ones>z`. |
| Refspec globs | Each instruction compiles to fetch refspecs that match the current state ref and write the next state ref. |
| `remote.<name>.prune` | Removes the superseded state ref on each step so only one active state remains. |
| Self-referencing remote group | `remotes.loop` invokes the step remotes and then itself, driving execution in a single `git fetch loop`. |
| Halt guard | A `halt` instruction creates `.git/refs/H`; `.git/config` loads `include.path = refs/H` to override `remotes.loop` and stop recursion. |

Execution uses only native Git config and fetch mechanics:

- Zero Git hooks
- Zero `!` shell aliases
- Zero clean/smudge filters

## Program format

Each non-empty line defines one state transition:

| Instruction | Meaning |
| --- | --- |
| `<state> inc a\|b <next>` | Increment counter `a` or `b` by 1, then jump to `<next>`. |
| `<state> dec a\|b <next-nonzero> <next-zero>` | If counter `a` or `b` is non-zero, decrement by 1 and jump to `<next-nonzero>`; otherwise jump to `<next-zero>`. |
| `<state> halt` | Stop execution and create `.git/refs/H`. |

### CLI commands

- `git-minsky machine validate-program --program <file://path>`: check syntax and state references before generating a repository.
- `git-minsky machine create-repository --repository-path <dir> --program <file://path> [--counter-a <n>] [--counter-b <n>]`: initialize a repository configured to run the compiled machine.
- `git-minsky machine describe-state --repository-path <dir>`: decode `refs/A/...` and report the current state and counter values.

### Nix flake

Run without installing locally:

```bash
nix run github:conao3/minsky-git#git-minsky -- machine validate-program --program file://$PWD/add.minsky
```

## License

Licensed under the [Apache License 2.0](LICENSE).
