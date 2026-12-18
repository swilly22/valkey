#!/usr/bin/env bash
# Runs the tests Auryn selected for a pull request, as Valkey's CI runs them: the Tcl test files
# through runtest, the src/unit files' gtest suites through the unit test binary.
#   run_selected.sh <tests file> <run-all: true|false>
set -u
tests=$1 all=$2
if [ "$all" = true ]; then
  ./runtest --verbose --tags -slow --dump-logs; rc=$?
  make -C src test-unit || rc=1
  exit $rc
fi
tcl=$(sed -n 's|^tests/\(.*\)\.tcl$|--single \1|p' "$tests" | tr '\n' ' ')
units=$(grep '^src/unit/' "$tests")
echo "selected: $(grep -c '^tests/' "$tests") of $(ls tests/unit/*.tcl tests/unit/type/*.tcl tests/unit/cluster/*.tcl tests/integration/*.tcl | wc -l) Tcl test files," \
     "$(grep -c '^src/unit/' "$tests") of $(ls src/unit/test_*.cpp src/unit/example_tests.cpp | wc -l) unit test files"
rc=0
if [ -n "$units" ]; then
  filter=$(for f in $units; do grep -hoE '^\s*(TYPED_)?TEST(_F|_P)?\(\s*[A-Za-z0-9_]+' "$f" | sed -E 's/.*\(\s*//'; done \
           | sort -u | while read -r s; do printf '%s.*:*/%s.*:' "$s" "$s"; done)
  # each test in a process of its own, as `make test-unit` runs them
  if [ -n "$filter" ]; then
    (cd src/unit && python3 ../../deps/gtest-parallel/gtest_parallel.py ./valkey-unit-gtests \
       --timeout_per_test 300 --gtest_filter="${filter%:}") || rc=1
  fi
fi
if [ -n "$tcl" ]; then
  # shellcheck disable=SC2086
  ./runtest --verbose --tags -slow --dump-logs $tcl || rc=1
fi
exit $rc
