## Why

`disk-space.sh candidates PATH` lets the skill re-read a row, but a correct row does not mean the command acts on that folder (MacHelpdesk/mac-disk-space#17): `uv cache prune` cleans whatever folder uv is set to use, a personal list could attach a command to a cloud-synced folder, unsafe paths were not marked in a lookup, a replaced list was still called shipped, and `online-only` accepted folders nobody had measured. Deleting local snapshots also asked for a password that macOS 27.4 does not need (MacHelpdesk/mac-disk-space#14).

## What Changes

- New read-only subcommand `acts-on`: asks the tool itself which folder its cleaning command would act on.
- No command is handed out for a cloud-synced folder, whatever a list says; `validate` reports such a line.
- A lookup marks unsafe paths; a list set by `DISK_SPACE_CANDIDATES` has the origin `override`.
- **BREAKING** `online-only` refuses a folder that is not on the candidate list.
- The skill deletes local snapshots without `sudo` first.

## Non-Goals (optional)

- MacHelpdesk/mac-disk-space#8, MacHelpdesk/mac-disk-space#10, MacHelpdesk/mac-disk-space#12, MacHelpdesk/mac-disk-space#16, MacHelpdesk/mac-disk-space#18.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `disk-space-knowledge-base`: cloud-synced folders, `acts-on`, unsafe marks and origins in a lookup
- `disk-space-online-only`: only locations on the candidate list
- `disk-space-skill`: what an `acts-on` status leads to; snapshots without `sudo` first

## Impact

- plugin/scripts/disk-space.sh, plugin/data/candidates.tsv, plugin/data/problems.json, plugin/skills/disk-space/SKILL.md, tests, README.md, CHANGELOG.md
