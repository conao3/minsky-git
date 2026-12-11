#!/usr/bin/env bash
# Run every example machine with "git fetch loop" and compare the final state.
set -euo pipefail
cd "$(dirname "$0")/.."
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
failed=0
n=0

expect() {
	local prog=$1 a=$2 b=$3 want=$4
	n=$((n + 1))
	local repo=$work/$n
	bin/git-minsky machine create-repository --repository-path "$repo" \
		--program "file://examples/$prog.prog" --counter-a "$a" --counter-b "$b" >/dev/null
	git -C "$repo" fetch loop >/dev/null 2>&1 || true
	local got
	got=$(bin/git-minsky --output text machine describe-state --repository-path "$repo")
	if [[ $got == "$want" ]]; then
		echo "ok   $prog a=$a b=$b -> $got"
	else
		echo "FAIL $prog a=$a b=$b -> $got (want $want)"
		failed=1
	fi
}

expect double 0 0 $'H\t0\t0\ttrue'
expect double 6 0 $'H\t0\t12\ttrue'
expect double 40 0 $'H\t0\t80\ttrue'
expect double 010 0 $'H\t0\t20\ttrue'
expect double 08 0 $'H\t0\t16\ttrue'
expect add 3 4 $'H\t7\t0\ttrue'
expect halve 6 0 $'E\t0\t3\ttrue'
expect halve 7 0 $'O\t0\t3\ttrue'

expect_reject() {
	local label=$1 want_code=$2
	shift 2
	n=$((n + 1))
	local repo=$work/reject-$n
	local rc=0
	bin/git-minsky machine create-repository --repository-path "$repo" "$@" >/dev/null 2>&1 || rc=$?
	if [[ $rc -eq $want_code && ! -e $repo ]]; then
		echo "ok   $label"
	else
		echo "FAIL $label (exit $rc, want $want_code)"
		failed=1
	fi
}

expect_reject "a bad instruction is rejected" 254 --program '1 jump 2'
expect_reject "oversized counter is rejected" 254 --program file://examples/double.prog --counter-a 250
expect_reject "undefined state is rejected" 254 --program '1 inc a 2'
expect_reject "duplicate state is rejected" 254 --program $'1 inc a 1\n1 halt'

n=$((n + 1))
rt_repo=$work/$n
GIT_DEFAULT_REF_FORMAT=reftable bin/git-minsky machine create-repository --repository-path "$rt_repo" \
	--program file://examples/double.prog --counter-a 1 >/dev/null
rt_fmt=$(git -C "$rt_repo" rev-parse --show-ref-format)
rt_got=''
if [[ $rt_fmt == files ]]; then
	git -C "$rt_repo" fetch loop >/dev/null 2>&1 || true
	rt_got=$(bin/git-minsky --output text machine describe-state --repository-path "$rt_repo" 2>/dev/null || true)
fi
if [[ $rt_fmt == files && $rt_got == $'H\t0\t2\ttrue' ]]; then
	echo "ok   reftable env still uses files backend -> $rt_got"
else
	echo "FAIL reftable env -> format=$rt_fmt state=$rt_got"
	failed=1
fi

exit "$failed"
