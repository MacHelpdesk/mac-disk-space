## Why

Five reviews of pull request 15 (MacHelpdesk/mac-disk-space#3) kept finding gaps in the same place: before cleaning, the skill compared the script's line with a copy of it (the table, then the agent's report) to decide whether the user's earlier answer still counted. Whatever copy is compared, the user may have read another one.

## What Changes

- The comparison is gone. Naming rows only says which rows to handle. Before any cleaning command runs, the skill shows the command and the reason exactly as the script printed them, for all named rows at once, and asks once; it runs only what the user agrees to there.
- A path holding a single quote is not looked up.
- `sizes` exit 2 is explained by its message, and a personal list that is a link without a reachable target is an error.
- The verification rows record the run of 2026-12-22.

## Non-Goals (optional)

- MacHelpdesk/mac-disk-space#10, MacHelpdesk/mac-disk-space#17.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `disk-space-skill`: consent for cleaning commands
- `disk-space-knowledge-base`: links in the lookup

## Impact

- plugin/skills/disk-space/SKILL.md, plugin/scripts/disk-space.sh, README.md, CHANGELOG.md, tests
