## MODIFIED Requirements

### Requirement: Things the skill does directly

The skill SHALL do only these without asking, and SHALL report them: the read-only subcommands of `disk-space.sh`; `df -k`; dispatching the `mac-disk-space:disk-space-measure` agent; writing a record under `~/.config/mac-disk-space/records/`; adding an entry to `~/.config/mac-disk-space/problems.local.json` or a line to `candidates.local.tsv` and running `validate`; `scan`, `show` and `validate` of `build-clear.sh`. This list is closed.

#### Scenario: Recording a run

- **WHEN** a run finishes
- **THEN** the skill writes a record with the before and after signals without asking

#### Scenario: Dispatching the agent

- **WHEN** the skill starts measuring
- **THEN** it tells the user in one sentence that measurement is handed to an agent and dispatches it without asking

##### Example: rows of the table of things done directly

| Row | Action | Notes |
| --- | ------ | ----- |
| 1 | read-only subcommands of disk-space.sh | unchanged |
| 2 | df -k / | unchanged |
| 3 | dispatch mac-disk-space:disk-space-measure | new |
| 4 | write a record | unchanged |
| 5 | add a personal entry or candidate line, then validate | unchanged |
| 6 | scan, show and validate of build-clear.sh | new |

### Requirement: Things the skill asks first

The skill SHALL ask in this conversation, and act only on a yes, for exactly these: running the cleaning command listed for a candidate of kind `cache`, `download` or `build`; making files of a `cloud-sync` location online-only through a mechanism recorded as verified; deleting Time Machine local snapshots; deleting one group of build folders with the plan `build-clear.sh scan` wrote for it. When asking it SHALL state what is lost, how long re-downloading takes when known, and that deleted snapshots keep no copy of files changed or deleted since they were taken. This list is closed.

#### Scenario: Deleting local snapshots

- **WHEN** the user agrees to delete local snapshots
- **THEN** the skill runs `tmutil deletelocalsnapshots /` without `sudo`; only when that is refused for lack of permission it opens a Terminal window with the `sudo` command typed in, where the user types the password; and it measures free space afterwards

##### Example: rows of the table of things asked first

| Row | Action |
| --- | ------ |
| 1 | the cleaning command of a `cache`, `download` or `build` row, as `disk-space.sh candidates <path>` prints it |
| 2 | `disk-space.sh online-only <path>` inside iCloud Drive or Dropbox |
| 3 | deleting Time Machine local snapshots |
| 4 | `build-clear.sh delete <plan>` for one group: `build`, `lean` or `node` |

### Requirement: Things the skill never does

The skill SHALL NOT: delete or modify any file inside a `cloud-sync` location; run `rm -rf` on any cache directory instead of the cache's own cleaning command, `build-clear.sh delete` being the only exception; touch a backup disk; pass a password through the conversation, a file or an environment variable; batch rows the user did not name.

#### Scenario: The user asks to delete the Dropbox folder

- **WHEN** the user asks the skill to delete a cloud-synced folder to free space
- **THEN** the skill refuses deletion, explains that the deletion would sync to the cloud, and offers online-only instead

##### Example: the never list agrees with the knowledge base

- **GIVEN** `plugin/data/problems.json` holds a `never` list of 5 items
- **WHEN** the items of the 不做 list in SKILL.md are counted
- **THEN** there are 5, and SKILL.md states the count as 一共五項

### Requirement: Confirmation and report follow Foresay

The skill SHALL decide whether to confirm by whether an action can be undone, not by its size. Exactly four actions change the user's data, and all of them SHALL take the confirm branch: a cleaning command, `online-only`, deleting local snapshots, and deleting one group of build folders with `build-clear.sh delete`. No request SHALL count as its own confirmation. Before acting the skill SHALL show the fixed confirmation format, which states each action, the scope, the named rows that will not run, what cannot be undone, and the residue (what the skill could not verify). After acting it SHALL show the fixed report format, which states the actual result, what was not done, how to undo each action or that it cannot be undone, and the same residue. The residue SHALL NOT be omitted or written as none because the script's checks passed. A condition or purpose the user stated that the actions do not cover SHALL be added to the residue. A confirmation covers only the items listed in the message it answers; right before running each agreed command the skill SHALL look it up again with `candidates` and `acts-on`, and when anything differs from what was shown it SHALL NOT run it and SHALL ask again.

#### Scenario: The user names the action outright

- **WHEN** the user says "clean row 1" and row 1 has a runnable command
- **THEN** the skill shows the confirmation format with that command and its reason, and runs nothing until the user answers

#### Scenario: One of two agreed commands fails

- **WHEN** the user agrees to two items and the second command fails
- **THEN** the report states the first as done with the free space before and after, lists the second under what was not done with its error, and says how to undo the first

##### Example: the branch of each action

| Action | Branch |
| ------ | ------ |
| measuring, looking up, writing a record | run, then report |
| the cleaning command of a row | confirm |
| online-only | confirm |
| deleting local snapshots | confirm |
| deleting one group of build folders | confirm, each group on its own |
