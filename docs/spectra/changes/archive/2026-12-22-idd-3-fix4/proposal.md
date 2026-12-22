## Why

The third review of pull request 15 (MacHelpdesk/mac-disk-space#3) found that `sizes` reported success when a candidate list could not be read, that a lookup printing several lines skipped the boundary tables, that rows left to the user had no place in Step 3, and that a missing `Failed commands` section had no reason to tell the user.

## What Changes

- `sizes` exits 2 when a list could not be read, after measuring the rest.
- Every line a lookup prints goes through the boundaries first; only lines that may run are offered.
- Step 3 says rows left to the user are explained, not acted on.
- The count check names a missing or empty `Failed commands` section as its own case.

## Non-Goals (optional)

- MacHelpdesk/mac-disk-space#10, MacHelpdesk/mac-disk-space#17, and a new run on a real Mac.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `disk-space-probe`: the exit status of `sizes`
- `disk-space-knowledge-base`: the exit status of a lookup whose output is cut off
- `disk-space-agent`: which files its commands write
- `disk-space-skill`: the count check, the steps for one named row, the lookup results

## Impact

- plugin/scripts/disk-space.sh, plugin/skills/disk-space/SKILL.md, tests, CHANGELOG.md
