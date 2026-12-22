## Why

The sixth review of pull request 15 (MacHelpdesk/mac-disk-space#3) found that a disk filling up while `sizes` wrote its list to a temporary file cut the list short and blamed the source list, and that Step 3 did not say where online-only and snapshot rows are asked about.

## What Changes

- `sizes` keeps the candidate list in memory. On a disk too full for temporary files every location is still listed, as `not-measured`.
- Online-only and snapshot rows are asked about in the same message as the cleaning commands.

## Non-Goals (optional)

- MacHelpdesk/mac-disk-space#10, MacHelpdesk/mac-disk-space#16, MacHelpdesk/mac-disk-space#17.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `disk-space-probe`: `sizes` on a full disk
- `disk-space-skill`: what the one question covers

## Impact

- plugin/scripts/disk-space.sh, plugin/skills/disk-space/SKILL.md, tests, CHANGELOG.md
