## MODIFIED Requirements

### Requirement: Act only on rows the user names

The skill SHALL act only on the rows the user names in this conversation, one row at a time, and SHALL NOT extend a request to rows of the same kind. It SHALL measure free space with `df -k` before and after each action and report both values.

#### Scenario: The user names two rows

- **WHEN** the user answers "clean rows 1 and 3" and row 2 is of the same kind as row 1
- **THEN** the skill cleans rows 1 and 3 only and reports free space before and after each

##### Example: steps for one named row

| Step in SKILL.md Step 3 | Action |
| ----------------------- | ------ |
| 1 | `df -k /` |
| 2 | do the row's action: for a row with a command, re-read it with `disk-space.sh candidates <path>` first and follow the lookup table; for a row without one, the online-only or snapshot action the user agreed to |
| 3 | `df -k /`, both values shown to the user |

### Requirement: The skill checks the agent's counts

Before presenting the table the skill SHALL count the rows of the `Candidates` table it received, not counting the header line or the separator line, and compare the count with `sizes_rows` on the counts line. It SHALL continue only when the counts line is present, the two numbers are equal, `sizes_rows` is greater than 0, `failed` is 0, and the `Failed commands` section says `none`. Otherwise it SHALL tell the user what did not hold (which numbers differ, that the line is missing, that `sizes` printed no row, or which commands failed with their errors) and SHALL use the fallback.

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
| present | not 0, or the list is not `none` (names a command, is empty, or is missing) | any | any | fallback |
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

### Requirement: The skill re-reads a row before running its command

Before running the cleaning command of a row, the skill SHALL run `disk-space.sh candidates <path>` with the row's path passed as one argument and SHALL use the kind, command and origin that the script prints, not the ones in the agent's table. When the script prints no line, the skill SHALL NOT run a command for that row and SHALL tell the user the row is not in the candidate list. When the script prints more than one line, the skill SHALL show each line's command in full and ask which one, if any, to run. When the script's kind, command or origin differs from the table, the user's earlier consent for that row SHALL be void: the skill SHALL tell the user what differed, show the new command in full, and run it only after the user answers a new question about it. When the printed kind is `personal`, `cloud-sync` or `system`, or the printed command is empty, the skill SHALL NOT run or offer a command for that row and SHALL apply the boundaries of the printed kind. When the lookup exits 0 without printing a line, or exits with any status other than 0 and 3, the skill SHALL NOT run a command for that row and SHALL show the error. The skill SHALL NOT look up or act on a row whose kind starts with `unsafe_`. When the script's origin is `local`, the skill SHALL show the full command before asking.

#### Scenario: The agent's table changed a command

- **WHEN** the table shows `uv cache prune --all` for `~/.cache/uv` and `disk-space.sh candidates` prints `uv cache prune`
- **THEN** the skill tells the user the two differ, asks about running `uv cache prune` only, and runs nothing until the user answers

##### Example: what a lookup result leads to

| Exit | Printed | What the skill does |
| ---- | ------- | ------------------- |
| 0 | one line, same kind, command and origin as the table | row 1 of the table of things asked first |
| 0 | one line whose kind is `personal`, `cloud-sync` or `system`, or whose command is empty | earlier consent is void; run nothing; apply the boundaries of the printed kind |
| 0 | one line not covered above, a different kind, command or origin | earlier consent is void; show the new command, ask again, wait |
| 0 | more than one line | show each command, ask which one or none |
| 0 | nothing | run nothing, say the lookup returned no line |
| 3 | nothing | run nothing, say the row is not in the list |
| other | anything | run nothing, show the error |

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
