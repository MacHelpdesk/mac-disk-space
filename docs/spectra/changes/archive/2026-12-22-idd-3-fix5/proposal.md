## Why

The fourth review of pull request 15 (MacHelpdesk/mac-disk-space#3) found that a row's stated loss was not compared before its command ran, that `sizes` succeeded with no rows when a full disk kept it from writing its list, that a personal list behind an unsearchable folder further up counted as absent, and that some malformed `Failed commands` sections had no case.

## What Changes

- The lookup also compares the reason; a different one voids the consent.
- `sizes` exits 2 when it cannot write its list.
- A personal list counts as absent only when the nearest existing folder can be searched.
- Every form of the `Failed commands` section falls into one case of the count check.

## Non-Goals (optional)

- MacHelpdesk/mac-disk-space#10, MacHelpdesk/mac-disk-space#17, and a new run on a real Mac.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `disk-space-probe`: `sizes` on a full disk
- `disk-space-knowledge-base`: when a personal list counts as absent
- `disk-space-skill`: the count check, the steps for one named row, the lookup results

## Impact

- plugin/scripts/disk-space.sh, plugin/skills/disk-space/SKILL.md, plugin/agents/disk-space-measure.md, tests, CHANGELOG.md
