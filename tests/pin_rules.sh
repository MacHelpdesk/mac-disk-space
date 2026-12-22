#!/bin/bash
# pin_rules — rewrite tests/pinned/ from the current files. Run it after changing a rule
# on purpose; the change then shows in the diff of tests/pinned/ for the reviewer.
set -u
cd "$(dirname "$0")/.." || exit 2
. tests/lib_rules.sh
mkdir -p tests/pinned
for n in $RULE_NAMES; do
  text="$(rule "$n")" && [ -n "$text" ] || { echo "pin_rules: no text for $n; tests/pinned/$n.md left as it is" >&2; exit 1; }
  printf '%s\n' "$text" > "tests/pinned/$n.md" || { echo "pin_rules: could not write tests/pinned/$n.md" >&2; exit 1; }
  echo "pinned $n ($(wc -l < "tests/pinned/$n.md" | tr -d ' ') lines)"
done
