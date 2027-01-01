## Why

Build products are scattered over every project folder, so no fixed candidate row can measure them, and the skill could only tell the user to delete them by hand (MacHelpdesk/mac-disk-space#25). The maintainer asked for a default list of things that are safe to clear as one group after one confirmation, starting with build products.

## What Changes

- `build-clear.sh` with `scan`, `show`, `delete` and `validate`, and its list `build-folders.tsv`.
- Three groups, each agreed to on its own: `build` (`.build`, `DerivedData`), `lean` (`.lake`), `node` (`node_modules`).
- The skill gets a fourth action that changes something, always on the confirm branch. `rm -rf` stays forbidden everywhere else.
- More candidate rows for places that were found large on one Mac.

## Non-Goals (optional)

- Searching outside `~/Developer` and `~/.claude/jobs` unless the user adds a root.
- Caches that have a cleaning command of their own.

## Capabilities

### New Capabilities

- `disk-space-build-folders`: finding build folders and deleting the ones the user agreed to

### Modified Capabilities

- `disk-space-skill`: the fourth action

## Impact

- plugin/scripts/build-clear.sh, plugin/scripts/disk-space.sh, plugin/data/build-folders.tsv, plugin/data/candidates.tsv, plugin/data/problems.json, plugin/skills/disk-space/SKILL.md, tests/test_build_clear.sh, tests/test_confirmation.sh, README.md, CHANGELOG.md
