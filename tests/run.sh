#!/usr/bin/env bash
# Exercise the CLI and refspecs in disposable local repositories.
set -euo pipefail
cd "$(dirname "$0")/.."
cli=$PWD/bin/git-minsky
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

git_local() {
	env -i PATH="$PATH" LC_ALL=C GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 git "$@"
}

fail() {
	printf 'FAIL %s\n' "$*" >&2
	exit 1
}

expect_equal() {
	local label=$1 want=$2 got
	shift 2
	got=$("$@") || fail "$label: command exited with $?"
	[[ $got == "$want" ]] || fail "$label: got $(printf '%q' "$got"), want $(printf '%q' "$want")"
	printf 'ok   %s\n' "$label"
}

expect_error() {
	local code=$1 message=$2
	shift 2
	local rc=0 out
	out=$("$@" 2>&1) || rc=$?
	[[ $rc == "$code" && $out == *"$message"* ]] ||
		fail "$message: got exit $rc and $(printf '%q' "$out"), want exit $code"
	printf 'ok   %s\n' "$message"
}

fetch_halt() {
	local repo=$1 rc=0
	if command -v timeout >/dev/null; then
		timeout 20 env -i PATH="$PATH" LC_ALL=C GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 \
			git -C "$repo" fetch loop >"$work/fetch.log" 2>&1 || rc=$?
	else
		git_local -C "$repo" fetch loop >"$work/fetch.log" 2>&1 || rc=$?
	fi
	# Halt diagnostics vary by Git version. An arbitrary fetch failure is
	# not a halt: the marker and decoded state must both match.
	if [[ $rc == 124 || ! -d $repo/.git/refs/H ]]; then
		cat "$work/fetch.log" >&2
		fail "fetch loop did not halt the machine (exit $rc)"
	fi
}

state() {
	"$cli" --output text machine describe-state --repository-path "$1"
}

expect_error 252 'usage: git-minsky' "$cli" help '' extra
expect_error 252 'usage: git-minsky' "$cli" --output text machine ''

n=0
expect() {
	local prog=$1 a=$2 b=$3 want=$4 repo
	n=$((n + 1))
	repo=$work/$n
	"$cli" machine create-repository --repository-path "$repo" \
		--program "file://examples/$prog.prog" --counter-a "$a" --counter-b "$b" >/dev/null
	fetch_halt "$repo"
	expect_equal "$prog a=$a b=$b" "$want" state "$repo"
}

expect double 0 0 $'H\t0\t0\ttrue'
expect double 6 0 $'H\t0\t12\ttrue'
expect double 40 0 $'H\t0\t80\ttrue'
expect double 010 0 $'H\t0\t20\ttrue'
expect double 08 0 $'H\t0\t16\ttrue'
expect double 1 2 $'H\t0\t4\ttrue'
expect add 3 4 $'H\t7\t0\ttrue'
expect add 0 0 $'H\t0\t0\ttrue'
expect halve 6 0 $'E\t0\t3\ttrue'
expect halve 7 0 $'O\t0\t3\ttrue'
expect halve 1 4 $'O\t0\t4\ttrue'

# Compare against direct arithmetic, exercising both counters' zero branches.
for a in 0 1 3; do
	for b in 0 2 3; do
		if ((a > b)); then
			want=$(printf 'G\t%d\t0\ttrue' "$((a - b))")
		elif ((a < b)); then
			want=$(printf 'L\t0\t%d\ttrue' "$((b - a))")
		else
			want=$'E\t0\t0\ttrue'
		fi
		expect compare "$a" "$b" "$want"
	done
done

expect_reject() {
	local code=$1 message=$2
	shift 2
	expect_error "$code" "$message" "$cli" machine create-repository --repository-path "$work/reject" "$@"
	[[ ! -e $work/reject && ! -L $work/reject ]] || fail "rejected program created a destination"
}

expect_reject 252 '--program is required'
expect_reject 252 'missing value for --program' --program
expect_reject 252 'cannot read program file' --program "file://$work/missing"
# On Linux this opens as a regular file but reading at offset zero fails.
if [[ -f /proc/self/mem && -r /proc/self/mem ]]; then
	expect_reject 252 'cannot read program file' --program file:///proc/self/mem
fi
expect_reject 252 'must be a non-negative integer' --program 'H halt' --counter-a -1
expect_reject 254 'line 1: invalid instruction' --program '1 jump 2'
expect_reject 254 'line 1: invalid instruction' --program '1 dec b 2'
expect_reject 254 'line 2: duplicate state: 1' --program $'1 inc a 1\n1 halt'
expect_reject 254 'line 1: invalid state name' --program $'1 inc a ax\nH halt'
expect_reject 254 'line 2: undefined state: H' --program $'# comment\n1 dec a 1 H'
expect_reject 254 'program has no instructions' --program $' \t# comment\r\n'
expect_reject 254 'program has no instructions' --program ''
: >"$work/empty.prog"
expect_reject 254 'program has no instructions' --program "file://$work/empty.prog"
expect_reject 254 'initial ref name is too long' --program 'H halt' --counter-a 246
expect_reject 254 'initial ref name is too long' --program 'H halt' --counter-b 18446744073709551616
long_state=$(printf '%0247d' 0)
expect_reject 254 'line 2: state name cannot fit' --program "$(printf 'H halt\n%s halt' "$long_state")"
printf 'H halt\0other' >"$work/binary.prog"
expect_reject 254 'contains a NUL byte' --program "file://$work/binary.prog"

printf '# comment\r\n\r\n X \tinc\tb H # inline\r\nH halt' >"$work/crlf.prog"
expect_equal 'validate program JSON' \
	'{"StartState":"X","StateCount":2,"RefspecCount":4}' \
	"$cli" machine validate-program --program "file://$work/crlf.prog"
expect_equal 'validate program text' \
	$'H\t1\t3' \
	"$cli" --output text machine validate-program --program 'H halt'
expect_equal 'validate a non-halting program' \
	$'1\t2\t4' \
	"$cli" --output text machine validate-program --program file://examples/forever.prog
expect_error 254 'line 2: undefined state: H' "$cli" machine validate-program --program $'# comment\n1 inc b H'
"$cli" machine create-repository --repository-path "$work/crlf" --program "file://$work/crlf.prog" >/dev/null
fetch_halt "$work/crlf"
expect_equal 'CRLF program compiles and runs' $'H\t0\t1\ttrue' state "$work/crlf"

# Inspect a non-halting program without recursive process growth.
repo=$work/forever
"$cli" machine create-repository --repository-path "$repo" --program file://examples/forever.prog >/dev/null
expect_equal 'initial state in A' $'1\t0\t0\tfalse' state "$repo"
git_local -C "$repo" fetch self >"$work/fetch.log" 2>&1
expect_equal 'first half-step computes into B' $'2\t1\t0\tfalse' state "$repo"
[[ -f $repo/.git/refs/B/s2xayz && ! -e $repo/.git/refs/A/s1xyz ]] ||
	fail "first half-step did not move from A to B"
git_local -C "$repo" fetch self >"$work/fetch.log" 2>&1
expect_equal 'second half-step copies back to A' $'2\t1\t0\tfalse' state "$repo"
[[ -f $repo/.git/refs/A/s2xayz && ! -e $repo/.git/refs/B/s2xayz ]] ||
	fail "second half-step did not move from B to A"
for ((i = 0; i < 2; i++)); do
	git_local -C "$repo" fetch self >"$work/fetch.log" 2>&1
done
expect_equal 'bounded loop returns to initial state' $'1\t0\t0\tfalse' state "$repo"

git_local -C "$repo" update-ref refs/B/s2xayz HEAD
expect_error 254 'multiple machine refs' state "$repo"
git_local -C "$repo" update-ref -d refs/B/s2xayz
mkdir "$repo/.git/refs/H"
expect_error 254 'halt marker does not match' state "$repo"
rmdir "$repo/.git/refs/H"
git_local -C "$repo" update-ref -d refs/A/s1xyz
expect_error 254 'no machine ref' state "$repo"

repo=$work/max-ref
"$cli" machine create-repository --repository-path "$repo" --program 'H halt' \
	--counter-a 245 >/dev/null
fetch_halt "$repo"
expect_equal 'max-length initial ref halts' $'H\t245\t0\ttrue' state "$repo"
repo=$work/overflow
"$cli" machine create-repository --repository-path "$repo" --program 'H inc a H' \
	--counter-a 245 >/dev/null
rc=0
git_local -C "$repo" fetch self >"$work/fetch.log" 2>&1 || rc=$?
[[ $rc != 0 && ! -e $repo/.git/refs/H ]] || fail 'runtime overflow looked like a halt'
printf 'ok   runtime overflow fails without a halt marker\n'

repo=$work/isolated
git_local init -q "$work/other"
cp "$work/other/.git/config" "$work/other-config"
printf '[core]\n\tbare = true\n' >"$work/global-config"
GIT_DIR="$work/other/.git" GIT_WORK_TREE="$work/other" GIT_CONFIG_GLOBAL="$work/global-config" \
	GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.bare GIT_CONFIG_VALUE_0=true GIT_DEFAULT_REF_FORMAT=reftable \
	"$cli" machine create-repository --repository-path "$repo" --program 'H halt' >/dev/null
[[ -f $repo/.git/refs/A/sHxyz ]] || fail 'files backend did not create a loose ref'
cmp "$work/other-config" "$work/other/.git/config" || fail 'inherited Git directory was modified'
fetch_halt "$repo"
expect_equal 'setup ignores inherited Git selectors, backend, and config' $'H\t0\t0\ttrue' state "$repo"

ln -s "$work/absent" "$work/link"
expect_error 254 'destination already exists' "$cli" machine create-repository \
	--repository-path "$work/link" --program 'H halt'
[[ -L $work/link && ! -e $work/absent ]] || fail 'dangling symlink was replaced'
expect_error 254 'destination already exists' "$cli" machine create-repository \
	--repository-path "$work/other" --program 'H halt'

# Inject a local Git failure after the destination has been created.
mkdir "$work/mock-bin"
printf '#!/usr/bin/env bash\nexit 65\n' >"$work/mock-bin/git"
chmod +x "$work/mock-bin/git"
PATH="$work/mock-bin:$PATH" expect_reject 254 'cannot initialize repository' --program 'H halt'

(
	cd "$work"
	repo=$'-parent\n/-path\t\n"\\'
	expect_equal 'JSON escapes controls, quotes, and backslashes' \
		'{"RepositoryPath":"-parent\u000a/-path\u0009\u000a\"\\","Ref":"refs/A/sHxyz","RefspecCount":3}' \
		"$cli" machine create-repository --repository-path "$repo" --program 'H halt'
	[[ -f ./$repo/.git/refs/A/sHxyz ]] || fail 'option-shaped repository path was not created'
)
