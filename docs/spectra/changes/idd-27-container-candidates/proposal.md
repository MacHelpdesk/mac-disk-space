## Why

Stopped containers of Apple `container` stay until someone deletes them, and no candidate row measures them (MacHelpdesk/mac-disk-space#27). On one Mac 16 of them measured 77 GB.

## What Changes

- A candidate row for the containers of Apple `container`, kind `build`, with the tool's own `container prune`.
- `acts-on` learns where that command acts from `container system status --format json`.
- Three rows without a command: the drum libraries of Superior Drummer and EZdrummer, and the folder of Claude Code background jobs.

## Non-Goals (optional)

- A list of things that are cleaned as one group (MacHelpdesk/mac-disk-space#25).
- Images and volumes of Apple `container`.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `disk-space-knowledge-base`: the query for `container prune`

## Impact

- plugin/scripts/disk-space.sh, plugin/data/candidates.tsv, tests/test_targets.sh, plugin/skills/disk-space/SKILL.md, README.md, CHANGELOG.md
