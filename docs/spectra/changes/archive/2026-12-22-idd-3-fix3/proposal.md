## Why

The second review of pull request 15 (MacHelpdesk/mac-disk-space#3) found that the lookup reported a list it could not read as "not in the list", that two decision tables had no row for some inputs, that Step 3 no longer said to do the action of a row without a command, and that phrase checks pass a sentence saying the opposite.

## What Changes

- `disk-space.sh candidates PATH` exits 2 when a list cannot be read or a line cannot be printed, and needs no temporary directory.
- The count check covers a missing or empty `Failed commands` section; the lookup table covers an empty answer and a row whose kind no longer allows a command.
- Step 3 names the action of rows without a command.
- The rule sections of the skill and the whole agent definition are kept word for word in tests/pinned/ and compared whole.

## Non-Goals (optional)

- MacHelpdesk/mac-disk-space#17, and a new run on a real Mac.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `disk-space-knowledge-base`: exit statuses of the lookup
- `disk-space-skill`: the count check, the steps for one named row, the lookup results

## Impact

- plugin/scripts/disk-space.sh, plugin/skills/disk-space/SKILL.md, tests, CHANGELOG.md
