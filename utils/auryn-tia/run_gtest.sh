#!/usr/bin/env bash
# Runs the C++ unit tests of one src/unit/*.cpp file against the coverage build and writes their
# coverage as LCOV.
#   run_gtest.sh <src/unit/test_foo.cpp> <lcov out>
# The file's tests are its TEST/TEST_F/TEST_P suites, run through the one test binary with a
# --gtest_filter; each run gets its own LLVM profile folder. Exits with the tests' status.
set -u
id=$1 out=$2
root=$(cd "$(dirname "$0")/../.." && pwd)
bin=$root/src/unit/valkey-unit-gtests
suites=$(grep -hoE '^\s*(TYPED_)?TEST(_F|_P)?\(\s*[A-Za-z0-9_]+' "$root/$id" | sed -E 's/.*\(\s*//' | sort -u)
if [ -z "$suites" ]; then printf 'TN:\n' > "$out"; exit 0; fi
# a parametrized suite runs as Prefix/Suite.Name/N: match it with or without the prefix
filter=$(for s in $suites; do printf '%s.*:*/%s.*:' "$s" "$s"; done)
work=${AURYN_TIA_WORK:-${RUNNER_TEMP:-/tmp}/auryn-tia}
prof=$(mktemp -d "$work/gtest.XXXXXX" 2>/dev/null || { mkdir -p "$work"; mktemp -d "$work/gtest.XXXXXX"; })
cd "$root/src/unit"
LLVM_PROFILE_FILE="$prof/%p-%m.profraw" "$bin" --gtest_filter="${filter%:}" > "$prof/gtest.log" 2>&1
rc=$?
tail -5 "$prof/gtest.log" >&2
if [ $rc -ne 0 ]; then
  mkdir -p "$work/failed"; cp "$prof/gtest.log" "$work/failed/$(basename "$id").log"
fi
pd=${LLVM_PROFDATA:-llvm-profdata}; cov=${LLVM_COV:-llvm-cov}
if ls "$prof"/*.profraw > /dev/null 2>&1 \
   && "$pd" merge -sparse --failure-mode=all "$prof"/*.profraw -o "$prof/merged.profdata"; then
  "$cov" export -format=lcov -instr-profile="$prof/merged.profdata" "$bin" > "$out" 2>/dev/null || printf 'TN:\n' > "$out"
else
  printf 'TN:\n' > "$out"
fi
rm -rf "$prof"
exit $rc
