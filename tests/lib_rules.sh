# lib_rules — the rule sections kept word for word in tests/pinned/. Sourced by
# pin_rules.sh and test_rules_pinned.sh.
RULES_S=plugin/skills/disk-space/SKILL.md
RULES_A=plugin/agents/disk-space-measure.md

# between FILE START END: the lines from the one starting with START up to, and without,
# the next one starting with END
between() { awk -v s="$2" -v e="$3" 'on && index($0, e) == 1 { exit } !on && index($0, s) == 1 { on = 1 } on { print }' "$1"; }

# rule NAME: the current text of one pinned section
rule() {
  case "$1" in
    skill-tasks)      between "$RULES_S" '## Step 0' '## ' ;;
    skill-confirmation) between "$RULES_S" '## 確認協定' '## ' ;;
    skill-boundaries) between "$RULES_S" '## 行為界線' '## ' ;;
    skill-measuring)  between "$RULES_S" '## Step 1' '## ' ;;
    skill-table)      between "$RULES_S" '## Step 2' '## ' ;;
    skill-handling)   between "$RULES_S" '## Step 3' '## ' ;;
    skill-evidence)   grep -F '| `disk-space-measure` agent（由' "$RULES_S" ;;
    readme-evidence)  grep -F '| `disk-space-measure` agent（由' README.md ;;
    agent-definition) cat "$RULES_A" ;;
    *) return 64 ;;
  esac
}
RULE_NAMES="skill-tasks skill-confirmation skill-boundaries skill-measuring skill-table skill-handling skill-evidence readme-evidence agent-definition"
