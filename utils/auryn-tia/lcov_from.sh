#!/usr/bin/env bash
# Turns one test run's gcov data into LCOV.
#   lcov_from.sh <prefix dir> <lcov out>
# The run wrote its .gcda files under <prefix dir> (GCOV_PREFIX), at their objects' absolute
# paths; their .gcno files, from the build, are copied beside them and lcov reads the pair.
# No data -> an empty LCOV ("ran, covered nothing").
set -u
d=$1 out=$2
found=0
while IFS= read -r f; do
  g=${f#"$d"}; g=${g%.gcda}.gcno
  [ -f "$g" ] && cp "$g" "${f%.gcda}.gcno" && found=1
done < <(find "$d" -name '*.gcda')
if [ $found = 0 ]; then printf 'TN:\n' > "$out"; exit 0; fi
lcov -q --capture --directory "$d" --output-file "$out" \
  --ignore-errors mismatch,mismatch,negative,unused,source,gcov,inconsistent > /dev/null 2>&1 \
  || printf 'TN:\n' > "$out"
