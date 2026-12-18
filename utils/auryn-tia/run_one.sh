#!/usr/bin/env bash
# Runs one Valkey Tcl test file against the coverage build and writes its coverage as LCOV.
#   run_one.sh <tests/unit/foo.tcl> <lcov out>
# Called by Auryn's command runner (.auryn/tests.toml), several at once: each run takes a slot
# (its own ports and its own copy of tests/, since runtest keeps and wipes tests/tmp), and its own
# LLVM profile folder. Exits with the test's status; a test that started no server writes an
# empty LCOV ("ran, covered nothing").
set -u
id=$1 out=$2
root=$(cd "$(dirname "$0")/../.." && pwd)
work=${AURYN_TIA_WORK:-${RUNNER_TEMP:-/tmp}/auryn-tia}
mkdir -p "$work/slots"
slot=
for n in $(seq 0 63); do mkdir "$work/slots/$n" 2>/dev/null && { slot=$n; break; }; done
[ -n "$slot" ] || { echo "no free slot" >&2; exit 1; }
trap 'rm -rf "$work/slots/$slot"' EXIT

# a workspace per slot: the build shared through links, tests/ (and runtest) copied fresh
ws=$work/ws/$slot
rm -rf "$ws"; mkdir -p "$ws"
for e in "$root"/* "$root"/.[!.]*; do
  b=$(basename "$e"); case $b in tests|runtest|.git) continue;; esac
  ln -s "$e" "$ws/$b"
done
cp "$root/runtest" "$ws/runtest"
cp -R "$root/tests" "$ws/tests"
rm -rf "$ws/tests/tmp"; mkdir -p "$ws/tests/tmp"

prof=$work/prof/$slot; rm -rf "$prof"; mkdir -p "$prof"
unit=${id#tests/}; unit=${unit%.tcl}
cd "$ws"
# shellcheck disable=SC2086  # RUNTEST_ARGS: flags as CI passes them (e.g. --tags -slow)
LLVM_PROFILE_FILE="$prof/%p-%m.profraw" ./runtest --single "$unit" --clients 1 ${RUNTEST_ARGS:-} \
  --baseport $((21000 + slot * 400)) --portcount 400 --timeout 1200 > "$prof/runtest.log" 2>&1
rc=$?
tail -5 "$prof/runtest.log" >&2
if [ $rc -ne 0 ]; then  # keep a failing test's log (the workflow uploads them)
  mkdir -p "$work/failed"; cp "$prof/runtest.log" "$work/failed/$(echo "$unit" | tr / _).log"
fi

pd=${LLVM_PROFDATA:-llvm-profdata}; cov=${LLVM_COV:-llvm-cov}
if ! ls "$prof"/*.profraw > /dev/null 2>&1; then
  printf 'TN:\n' > "$out"; exit $rc
fi
"$pd" merge -sparse --failure-mode=all "$prof"/*.profraw -o "$prof/merged.profdata" || { printf 'TN:\n' > "$out"; exit $rc; }
objs=(); for b in valkey-server valkey-cli valkey-benchmark; do [ -x "$root/src/$b" ] && objs+=(-object "$root/src/$b"); done
"$cov" export -format=lcov -instr-profile="$prof/merged.profdata" "${objs[@]:1}" > "$out" 2>/dev/null || printf 'TN:\n' > "$out"
rm -rf "$prof" "$ws"
exit $rc
