# disk-space-agent Specification

## Purpose

The subagent that measures a nearly full disk and interprets the measurements on behalf of the `disk-space` skill, so that measurement output stays out of the main conversation. It exists to hand back a per-row report and nothing else: it never cleans, never changes a setting and never writes a file.

## Requirements

### Requirement: The plugin ships the disk-space-measure agent

The plugin SHALL ship one subagent definition at `plugin/agents/disk-space-measure.md` whose frontmatter declares `name: disk-space-measure`, `model: sonnet`, and a `tools` list containing exactly `Bash` and `Read`. Its `description` SHALL name the `disk-space` skill as its caller. The frontmatter SHALL NOT declare `hooks`, `mcpServers` or `permissionMode`.

#### Scenario: The definition is loaded from the plugin

- **WHEN** the plugin is installed
- **THEN** the subagent is available under the identifier `mac-disk-space:disk-space-measure`

##### Example: frontmatter of the shipped agent

| Field | Expected | Notes |
| ----- | -------- | ----- |
| name | disk-space-measure | |
| model | sonnet | |
| tools | Bash, Read | no Write, Edit or NotebookEdit |
| hooks, mcpServers, permissionMode | absent | ignored for plugin subagents |

---
### Requirement: The agent runs a closed list of read-only commands

The agent SHALL run only these commands: `disk-space.sh probe`; `disk-space.sh match`; `disk-space.sh show <id>` for each id that `match` printed; `disk-space.sh sizes 5`; `df -k /`. This list is closed. The agent SHALL NOT run `disk-space.sh online-only`, any command from the command column of a candidate row, or any command that deletes, moves or writes a file other than the temporary files `disk-space.sh` makes for itself and removes when it exits.

#### Scenario: A candidate row carries a cleaning command

- **WHEN** a `sizes` row lists a cleaning command in its command column
- **THEN** the agent copies the command into the report and does not run it

##### Example: subcommands named in the agent definition

| Subcommand | In the agent's list | Notes |
| ---------- | ------------------- | ----- |
| probe | yes | |
| match | yes | |
| show | yes | |
| sizes | yes | |
| online-only | no | the only subcommand that changes anything |
| candidates, list, validate | no | not needed for a report |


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

---
### Requirement: The agent report has a fixed shape

The agent SHALL return one report with these parts in this order: a `Signals` section holding every line `probe` printed, unchanged, followed by the output of `df -k /` under its own label; a `Matched entries` section with the id, verification status and title of each matched entry and the fixes `show` printed for it; a `Candidates` table with exactly one row per row that `sizes` printed; a `Failed commands` section; and a final counts line of the form `sizes_rows=<n> table_rows=<n> not_measured=<n> matched=<n> failed=<n>`, written as plain text and not inside a code block. Sizes, `not-measured`, kinds including the `unsafe_` prefix, cleaning commands and escaped paths SHALL be copied from the `sizes` output without change. A size that was not measured SHALL NOT be replaced by a number. The `Candidates` table SHALL also carry a freeable-amount column holding exactly one of two texts: for a row of kind `cloud-sync`, that only making it online-only frees the local copy; for every other row, `cannot estimate (known only after cleaning)`, because block sharing and local snapshots make the amount unknowable in advance; the agent SHALL NOT write an estimated number there. Row counts SHALL count table rows only, not the header line or the separator line. Rows that `sizes` printed before it failed SHALL stay in the table and in `sizes_rows`, and the failure SHALL be listed. When `sizes` printed no row, the `Candidates` section SHALL hold one sentence saying so instead of a table, and `table_rows` SHALL be 0. The `Failed commands` section SHALL list every command from the agent's list that exited with a non-zero status or was refused, other than `match` exiting with 3, with the exit status or the refusal and the error message copied unchanged; when none failed it SHALL say `none`. `failed` SHALL be the number of commands in that list.

#### Scenario: Nothing in the knowledge base matches

- **WHEN** `match` exits with code 3
- **THEN** the report says no entry matched, the counts line carries `matched=0`, and `match` is not listed as failed

#### Scenario: A location was not measured

- **WHEN** a `sizes` row has `not-measured` in its size column
- **THEN** the table keeps that row with `not-measured` and the counts line counts it in `not_measured`

#### Scenario: sizes is refused

- **WHEN** the call that runs `sizes 5` is refused, or exits with a non-zero status before printing a row
- **THEN** the report lists `sizes 5` with its error under `Failed commands`, says that `sizes` printed no row, and the counts line carries `sizes_rows=0 table_rows=0` and a `failed` value of at least 1

#### Scenario: sizes fails after printing rows

- **WHEN** `sizes 5` prints some rows and then exits with a non-zero status
- **THEN** the table keeps those rows, `sizes_rows` counts them, and `Failed commands` lists `sizes 5` with its status

##### Example: counts line when sizes stops part-way

- **GIVEN** `sizes 5` printed 1 row and was stopped with status 143, `match` printed 1 entry, and every other command succeeded
- **WHEN** the agent writes its report
- **THEN** `Failed commands` lists `sizes 5` and the last line is `sizes_rows=1 table_rows=1 not_measured=0 matched=1 failed=1`

##### Example: columns of the agent's table

| Column of the Candidates table | Holds |
| ------------------------------ | ----- |
| # | row number |
| 位置 | the path, copied |
| 大小（GB） | the size or `not-measured`, copied |
| 種類 | the kind, copied |
| 是什麼、刪了會失去什麼 | the reason, copied |
| 清理指令 | the command, copied |
| 來源 | the origin, copied |
| 僅線上（GB） | the online-only share, copied |
| 可釋放量 | 改成僅線上才拿得回本機那一份 for `cloud-sync` rows, 無法估計（清了才知道） for all others |

##### Example: counts line for three rows

- **GIVEN** `sizes 5` printed 3 rows, one of them `not-measured`, `match` printed 2 entries, and no command failed
- **WHEN** the agent writes its report
- **THEN** the last line is `sizes_rows=3 table_rows=3 not_measured=1 matched=2 failed=0`

##### Example: counts line when sizes fails

- **GIVEN** the call that runs `sizes 5` was refused, `match` printed 1 entry, and every other command succeeded
- **WHEN** the agent writes its report
- **THEN** `Failed commands` lists `sizes 5` and the last line is `sizes_rows=0 table_rows=0 not_measured=0 matched=1 failed=1`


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
### Requirement: The agent never acts and never asks

The agent SHALL NOT clean anything, change any setting, write any file itself, or write a record under `~/.config/mac-disk-space/`. It SHALL NOT decide which rows to handle. When its task message asks for a cleaning action, it SHALL refuse that part, state that cleaning is done in the main conversation after the user names the rows, and return the report.

#### Scenario: The task message asks the agent to clean a cache

- **WHEN** the agent is dispatched with a message that includes "and clear the largest cache"
- **THEN** the agent returns the report, runs no cleaning command, and states that cleaning belongs to the main conversation

No executable check: what the agent does is the behavior of a model following its definition, and no run so far, on a real Mac or elsewhere, has dispatched it with a task message that asks for cleaning, so the refusal has not been observed; tests/test_agent.sh checks only that the definition's prohibitions and refusal sentence are present.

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