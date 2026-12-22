#!/bin/bash
# test_rules_pinned — the rules a model follows are prose, so a check that looks for a
# phrase passes a sentence that says the opposite. These sections are compared whole.
set -u
cd "$(dirname "$0")/.." || exit 2
. tests/lib_rules.sh
pass=0; fail=0
for n in $RULE_NAMES; do
  if [ ! -s "tests/pinned/$n.md" ]; then fail=$((fail+1)); echo "FAIL: tests/pinned/$n.md is missing or empty"
  elif d="$(printf '%s\n' "$(rule "$n")" | diff "tests/pinned/$n.md" -)"; then pass=$((pass+1))
  else fail=$((fail+1)); echo "FAIL: $n changed. If on purpose, run tests/pin_rules.sh and review the diff:"; printf '%s\n' "$d" | head -n 8; fi
done
echo "test_rules_pinned: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
