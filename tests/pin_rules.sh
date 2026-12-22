#!/bin/bash
# pin_rules — rewrite tests/pinned/ from the current files. Run it after changing a rule
# on purpose; the change then shows in the diff of tests/pinned/ for the reviewer.
set -u
cd "$(dirname "$0")/.." || exit 2
. tests/lib_rules.sh
mkdir -p tests/pinned
for n in $RULE_NAMES; do rule "$n" > "tests/pinned/$n.md"; echo "pinned $n ($(wc -l < "tests/pinned/$n.md" | tr -d ' ') lines)"; done
