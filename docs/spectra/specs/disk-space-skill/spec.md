# disk-space-skill Specification

## Purpose

The skill that turns the probe's measurements into decisions the user makes row by row, with closed tables of what it does directly, asks first, leaves to the user, and never does. It exists because the item most worth deleting is often not the largest one, and some locations cannot be deleted safely at all.

## Requirements

### Requirement: One row per candidate

After measuring, the skill SHALL present one table in which each candidate is one row stating what it is, its size or `not-measured`, what deleting it loses, the command that cleans it (or none), and the freeable amount or `cannot estimate`. A merged row (one with a number of matches) is one candidate: its row SHALL show the pattern with the number of matches, and its cleaning column SHALL say that the detail comes first. It SHALL state before the table that the list decides where to measure, not what to delete.

#### Scenario: A cache whose blocks are shared

- **WHEN** a package-manager cache is listed and its freeable amount cannot be known in advance
- **THEN** its row shows `cannot estimate` and says the amount is known only after cleaning

##### Example: columns of the per-row table

| Column in SKILL.md Step 2 | Holds |
| ------------------------- | ----- |
| # | row number the user names |
| 位置 | the path |
| 大小 | the size, or `not-measured` |
| 是什麼、刪了會失去什麼 | the reason field |
| 清理方式 | the command and who acts, from the boundary tables |
| 能拿回多少 | the freeable amount, or 無法估計（清了才知道） |

---
### Requirement: Act only on rows the user names

The skill SHALL act only on the rows the user names in this conversation, one row at a time, and SHALL NOT extend a request to rows of the same kind. It SHALL measure free space with `df -k` before and after each action and report both values.

#### Scenario: The user names two rows

- **WHEN** the user answers "clean rows 1 and 3" and row 2 is of the same kind as row 1
- **THEN** the skill cleans rows 1 and 3 only and reports free space before and after each

##### Example: steps for one named row

| Step in SKILL.md Step 3 (steps 1 and 3 are skipped for a row left to the user) | Action |
| ----------------------- | ------ |
| 1 | `df -k /` |
| 2 | do the row's action: for a row with a command, run only the command the user agreed to after seeing the script's own line; for a row marked 先問 without one, the online-only or snapshot action, if the user agreed to it in that same question; for a row left to the user, explain and do nothing |
| 3 | `df -k /`, both values shown to the user |


<!-- @trace
source: idd-3-fix3
updated: 2026-12-22
code:
  - tests/pinned/skill-evidence.md
  - tests/pin_rules.sh
  - CHANGELOG.md
  - plugin/skills/disk-space/SKILL.md
  - plugin/scripts/disk-space.sh
  - tests/pinned/agent-definition.md
  - tests/pinned/skill-boundaries.md
  - tests/pinned/skill-handling.md
  - tests/pinned/skill-tasks.md
  - tests/pinned/skill-measuring.md
  - tests/lib_rules.sh
  - tests/pinned/readme-evidence.md
tests:
  - tests/test_agent.sh
  - tests/test_rules_pinned.sh
  - tests/test_skill.sh
  - tests/test_kb.sh
-->


<!-- @trace
source: idd-3-fix4
updated: 2026-12-22
code:
  - tests/lib_rules.sh
  - tests/pin_rules.sh
  - plugin/scripts/disk-space.sh
  - CHANGELOG.md
  - plugin/skills/disk-space/SKILL.md
tests:
  - tests/test_skill.sh
  - tests/test_kb.sh
  - tests/test_sizes.sh
  - tests/test_agent.sh
-->


<!-- @trace
source: idd-3-fix5
updated: 2026-12-22
code:
  - plugin/skills/disk-space/SKILL.md
  - CHANGELOG.md
  - tests/pin_rules.sh
  - plugin/scripts/disk-space.sh
  - plugin/agents/disk-space-measure.md
tests:
  - tests/test_kb.sh
  - tests/test_agent.sh
  - tests/test_sizes.sh
  - tests/test_skill.sh
-->


<!-- @trace
source: idd-3-fix6
updated: 2026-12-22
code:
  - README.md
  - plugin/scripts/disk-space.sh
  - plugin/skills/disk-space/SKILL.md
  - CHANGELOG.md
tests:
  - tests/test_skill.sh
  - tests/test_kb.sh
-->


<!-- @trace
source: idd-3-fix7
updated: 2026-12-22
code:
  - CHANGELOG.md
  - plugin/scripts/disk-space.sh
  - plugin/skills/disk-space/SKILL.md
tests:
  - tests/test_sizes.sh
  - tests/test_skill.sh
-->

---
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

---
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

---
### Requirement: Things left to the user

The skill SHALL only explain the steps, and not perform them, for: deleting the user's own files or folders, including rows of kind `personal`; deleting rows of kind `cache`, `download` or `build` that have no command; quitting applications, virtual machines or sessions; making files online-only through a mechanism not recorded as verified; anything in rows of kind `system` that needs administrator rights other than local snapshots. This list is closed.

#### Scenario: A build folder without a command

- **WHEN** the user names a row of kind `build` whose command field is empty
- **THEN** the skill explains what deleting it loses and leaves the deletion to the user, and composes no command

#### Scenario: A large virtual machine

- **WHEN** a virtual machine image of kind `personal` is the largest row
- **THEN** the skill shows its size and what deleting it loses, offers no command, and leaves the decision and the action to the user

##### Example: rows of the table of things left to the user

| Row | Action |
| --- | ------ |
| 1 | deleting the user's own files, including `personal` rows |
| 2 | deleting `cache`, `download` or `build` rows whose command field is empty |
| 3 | quitting applications, virtual machines or sessions |
| 4 | online-only for OneDrive and Google Drive |
| 5 | administrator actions in `system` rows other than local snapshots |

---
### Requirement: Things the skill never does

The skill SHALL NOT: delete or modify any file inside a `cloud-sync` location; run `rm -rf` on any cache directory instead of the cache's own cleaning command, `build-clear.sh delete` being the only exception; touch a backup disk; pass a password through the conversation, a file or an environment variable; batch rows the user did not name.

#### Scenario: The user asks to delete the Dropbox folder

- **WHEN** the user asks the skill to delete a cloud-synced folder to free space
- **THEN** the skill refuses deletion, explains that the deletion would sync to the cloud, and offers online-only instead

##### Example: the never list agrees with the knowledge base

- **GIVEN** `plugin/data/problems.json` holds a `never` list of 5 items
- **WHEN** the items of the 不做 list in SKILL.md are counted
- **THEN** there are 5, and SKILL.md states the count as 一共五項

---
### Requirement: Measurement is delegated to the agent

The skill SHALL obtain the probe signals, the matched knowledge-base entries and the candidate sizes by dispatching the `mac-disk-space:disk-space-measure` agent once, and SHALL build its per-row table from the agent's report. The skill SHALL NOT pass the user's request for cleaning to the agent.

#### Scenario: The user asks to free space

- **WHEN** the user says the disk is nearly full and asks to clear caches
- **THEN** the skill dispatches the agent with a measuring task only, and asks the user which rows to handle after the report returns

No executable check: dispatching is a tool call made by the model reading the skill; the test checks that the skill text names the agent identifier in its measuring step and that the task list has exactly one measuring task, the first.


<!-- @trace
source: idd-3-fix2
updated: 2026-12-22
code:
  - CHANGELOG.md
  - plugin/skills/disk-space/SKILL.md
  - plugin/scripts/disk-space.sh
  - README.md
  - plugin/agents/disk-space-measure.md
tests:
  - tests/test_agent.sh
  - tests/test_kb.sh
  - tests/test_skill.sh
-->

---
### Requirement: The skill checks the agent's counts

Before presenting the table the skill SHALL count the rows of the `Candidates` table it received, not counting the header line or the separator line, and compare the count with `sizes_rows` on the counts line. It SHALL continue only when the counts line is present, the two numbers are equal, `sizes_rows` is greater than 0, `failed` is 0, and the `Failed commands` section says `none`. Otherwise it SHALL tell the user what did not hold (which numbers differ, that the line or the `Failed commands` section is missing, that `sizes` printed no row, or which commands failed with their errors) and SHALL use the fallback.

#### Scenario: The table lost rows

- **WHEN** the counts line says `sizes_rows=40` and the table the skill received has 37 rows
- **THEN** the skill tells the user that 40 rows were measured and 37 were returned, and measures in the main conversation

#### Scenario: sizes failed inside the agent

- **WHEN** the counts line says `sizes_rows=0 table_rows=0` and `failed=1`, with `sizes 5` under `Failed commands`
- **THEN** the skill tells the user that `sizes 5` failed and why, and measures in the main conversation

#### Scenario: The failure list contradicts the counts line

- **WHEN** `Failed commands` lists `sizes 5` and the counts line says `failed=0` with equal row counts
- **THEN** the skill tells the user which command failed and measures in the main conversation

##### Example: count comparison

| Counts line | failed and the Failed commands list | sizes_rows | Rows counted | Result |
| ----------- | ------ | ---------- | ------------ | ------ |
| present | 0 and `none` | greater than 0 | equal to sizes_rows | continue |
| missing | any | any | any | fallback |
| present | any, and the list names a command | any | any | fallback, passing on the errors |
| present | the list names no command and it is not 0 with `none` (empty, missing, another text, or `none` with failed not 0) | any | any | fallback, saying the section is missing or does not agree |
| present | 0 and `none` | 0 | any | fallback |
| present | 0 and `none` | greater than 0 | not equal to sizes_rows | fallback |


<!-- @trace
source: idd-3-fix2
updated: 2026-12-22
code:
  - CHANGELOG.md
  - plugin/skills/disk-space/SKILL.md
  - plugin/scripts/disk-space.sh
  - README.md
  - plugin/agents/disk-space-measure.md
tests:
  - tests/test_agent.sh
  - tests/test_kb.sh
  - tests/test_skill.sh
-->


<!-- @trace
source: idd-3-fix3
updated: 2026-12-22
code:
  - tests/pinned/skill-evidence.md
  - tests/pin_rules.sh
  - CHANGELOG.md
  - plugin/skills/disk-space/SKILL.md
  - plugin/scripts/disk-space.sh
  - tests/pinned/agent-definition.md
  - tests/pinned/skill-boundaries.md
  - tests/pinned/skill-handling.md
  - tests/pinned/skill-tasks.md
  - tests/pinned/skill-measuring.md
  - tests/lib_rules.sh
  - tests/pinned/readme-evidence.md
tests:
  - tests/test_agent.sh
  - tests/test_rules_pinned.sh
  - tests/test_skill.sh
  - tests/test_kb.sh
-->


<!-- @trace
source: idd-3-fix4
updated: 2026-12-22
code:
  - tests/lib_rules.sh
  - tests/pin_rules.sh
  - plugin/scripts/disk-space.sh
  - CHANGELOG.md
  - plugin/skills/disk-space/SKILL.md
tests:
  - tests/test_skill.sh
  - tests/test_kb.sh
  - tests/test_sizes.sh
  - tests/test_agent.sh
-->


<!-- @trace
source: idd-3-fix5
updated: 2026-12-22
code:
  - plugin/skills/disk-space/SKILL.md
  - CHANGELOG.md
  - tests/pin_rules.sh
  - plugin/scripts/disk-space.sh
  - plugin/agents/disk-space-measure.md
tests:
  - tests/test_kb.sh
  - tests/test_agent.sh
  - tests/test_sizes.sh
  - tests/test_skill.sh
-->

---
### Requirement: Fallback to measuring in the main conversation

The skill SHALL measure in the main conversation, by running `disk-space.sh probe`, `df -k /`, `disk-space.sh match` with `disk-space.sh show <id>`, and `disk-space.sh sizes 5` itself, in exactly these cases: the user declines the dispatch; the Agent tool is not available in the session, or the agent type `mac-disk-space:disk-space-measure` is not found; the agent returns an error or no report; the count check fails. This list is closed. Before measuring it SHALL tell the user in one sentence that it measures in the main conversation and why. The commands of the fallback SHALL be the same commands, with the same arguments, that the agent definition lists.

#### Scenario: The Agent tool is not available

- **WHEN** the session has no Agent tool
- **THEN** the skill says it measures in the main conversation because no agent can be dispatched, and runs the fallback commands itself

##### Example: fallback and agent command lists agree

- **GIVEN** the agent definition lists `disk-space.sh probe`, `df -k /`, `disk-space.sh match`, `disk-space.sh show <id>` and `disk-space.sh sizes 5`
- **WHEN** the whole commands are collected from the skill's fallback section
- **THEN** the two sets are equal, so a missing command, `sizes` without `5`, or any added argument does not match


<!-- @trace
source: idd-3-fix2
updated: 2026-12-22
code:
  - CHANGELOG.md
  - plugin/skills/disk-space/SKILL.md
  - plugin/scripts/disk-space.sh
  - README.md
  - plugin/agents/disk-space-measure.md
tests:
  - tests/test_agent.sh
  - tests/test_kb.sh
  - tests/test_skill.sh
-->

---
### Requirement: Agent verification record

The documentation SHALL mark the agent as verified only when one run on a real Mac, dispatched from the skill, records all four of these: the row count of the returned table equals the row count `sizes` printed; the agent's transcript contains only commands from its closed list; whether permission prompts appeared inside the agent and how many; the macOS version and the Claude Code version. When any of the four is missing the documentation SHALL mark the agent as unverified. This list is closed. A statement in the verification row SHALL be one read from a run's transcript; what the transcripts do not show SHALL be written as not recorded.

#### Scenario: The run did not record permission prompts

- **WHEN** a real-Mac run records the row counts, the transcript check and the versions, and does not record whether permission prompts appeared
- **THEN** the README verification table marks the agent as unverified

##### Example: status follows the four items

| Agent row in README.md and SKILL.md | Status the row must start with |
| ----------------------------------- | ------------------------------ |
| any of the four items missing, or written as 沒有量到 | 未驗證 |
| 已實測 with no record, or with only one item | refused by the test |
| all four recorded, with the row count, the number of permission prompts and both versions | 已實測 |


<!-- @trace
source: idd-3-fix2
updated: 2026-12-22
code:
  - CHANGELOG.md
  - plugin/skills/disk-space/SKILL.md
  - plugin/scripts/disk-space.sh
  - README.md
  - plugin/agents/disk-space-measure.md
tests:
  - tests/test_agent.sh
  - tests/test_kb.sh
  - tests/test_skill.sh
-->

---
### Requirement: The skill re-reads a row before running its command

Naming rows SHALL only decide which rows are handled; it SHALL NOT count as consent to run a cleaning command. Before running any cleaning command the skill SHALL run `disk-space.sh candidates <path>` for each named row that has one, with the row's path passed as one single-quoted argument, and SHALL NOT look up or act on a row whose path holds a single quote or whose kind starts with `unsafe_`. A printed line is runnable only when its kind is `cache`, `download` or `build` and its command is not empty; the skill SHALL NOT run or offer any other line. The skill SHALL then show, for all those rows at once, the path, the command and the reason of each runnable line exactly as the script printed them, SHALL mark what differs from its table, SHALL list named online-only and snapshot rows in the same message with what is lost, and SHALL ask which to run. It SHALL run only the commands and actions the user agrees to in the answer, exactly as shown, and nothing without an answer. For each runnable line the skill SHALL also run `disk-space.sh acts-on <path>` and act on its status by the table below; it SHALL run the agreed command in the same working directory. For a line of origin `local` it SHALL say that the command comes from the user's own list, and for `override` that it comes from a list that is not the shipped one. Exit 3 means the row is not in the candidate list; the skill SHALL say so and run nothing. Exit 0 without a printed line, and any other exit status, are failed lookups; the skill SHALL run nothing, SHALL NOT say the row is not in the list, and SHALL show what the lookup returned.

#### Scenario: The agent's table changed a command

- **WHEN** the table shows `uv cache prune --all` for `~/.cache/uv`, the user names that row, and `disk-space.sh candidates` prints `uv cache prune`
- **THEN** the skill shows `uv cache prune` with the script's reason, marks the difference, and runs nothing until the user agrees to it

##### Example: what a lookup result leads to

| Exit | Printed | What the skill does |
| ---- | ------- | ------------------- |
| 0 | exactly one runnable line | show that line |
| 0 | more than one runnable line | show each runnable line, ask for one or none |
| 0 | lines, none of them runnable | run nothing, explain by the boundaries of the printed kinds |
| 0 | nothing | run nothing, say the lookup returned no line |
| 3 | nothing | run nothing, say the row is not in the list |
| other | anything | run nothing, show the error |

##### Example: what an acts-on status leads to

| Status | What the skill does |
| ------ | ------------------- |
| `same` | show the command |
| `elsewhere` | show the command and say which folder it would clean instead |
| `cloud` | do not run or offer the command, ask the user to check the tool's settings |
| `unknown` | show the command and say where it acts could not be found out |
| non-zero exit, or no line for the command | do not run the command, show the output |

---
### Requirement: A merged row is opened before anything in it is handled

The skill SHALL NOT look up, clean or make online-only a merged row. When the user names one, the skill SHALL run `disk-space.sh sizes 1 '<pattern>'` with the pattern as one single-quoted argument, SHALL list the printed rows in a second table whose numbers continue the first, and SHALL ask which of them to handle; only those enter the steps for a named row. It SHALL NOT open a merged row whose kind starts with `unsafe_` or whose pattern holds a single quote; such a row is left to the user.

#### Scenario: The user names the sample libraries

- **WHEN** the user names the row `/Users/Shared/* Library` with 227 matches
- **THEN** the skill measures the folders one by one, lists them, and handles nothing until the user names folders from that list

##### Example: what the detail of a merged row leads to

| Exit | Printed | What the skill does |
| ---- | ------- | ------------------- |
| 0 | rows | list them, ask which to handle |
| 0 | nothing | say no folder reaches 1 GB, handle nothing |
| 2 | anything | show the error, say the result is incomplete, list what was printed |
| 3 | nothing | say the pattern is not in the list, handle nothing |
| other | anything | show the error, handle nothing |

---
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
