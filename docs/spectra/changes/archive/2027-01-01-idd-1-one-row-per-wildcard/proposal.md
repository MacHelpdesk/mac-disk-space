## Why

`sizes` printed one row for every folder a `*` pattern matches (MacHelpdesk/mac-disk-space#1). On a Mac with over 200 sample libraries it used up the 300 seconds of the run, left most locations `not-measured`, and gave a table nobody can decide on row by row.

## What Changes

- **BREAKING** A pattern with several matches is one merged row: the total, the pattern as the path, no command, and the number of matches in a new eighth field.
- Lines with a `*` are measured last.
- `sizes MIN_GB PATTERN` prints the folders of one pattern, one row each. The skill runs it when the user names a merged row, before anything in it is handled.
- `sizes` refuses arguments it does not understand.

## Non-Goals (optional)

- The 60-second limit of a `cache` location stays (decision of 2026-11-27).
- MacHelpdesk/mac-disk-space#8, MacHelpdesk/mac-disk-space#10, MacHelpdesk/mac-disk-space#18.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `disk-space-probe`: merged rows, the order of measuring, the detail of one pattern
- `disk-space-agent`: the number of matches in the report
- `disk-space-skill`: a merged row is opened before anything in it is handled

## Impact

- plugin/scripts/disk-space.sh, plugin/skills/disk-space/SKILL.md, plugin/agents/disk-space-measure.md, plugin/data/candidates.tsv, tests, README.md, CHANGELOG.md
