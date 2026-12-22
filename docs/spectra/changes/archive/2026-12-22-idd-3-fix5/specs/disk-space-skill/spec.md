## MODIFIED Requirements

### Requirement: Act only on rows the user names

The skill SHALL act only on the rows the user names in this conversation, one row at a time, and SHALL NOT extend a request to rows of the same kind. It SHALL measure free space with `df -k` before and after each action and report both values.

#### Scenario: The user names two rows

- **WHEN** the user answers "clean rows 1 and 3" and row 2 is of the same kind as row 1
- **THEN** the skill cleans rows 1 and 3 only and reports free space before and after each

##### Example: steps for one named row

| Step in SKILL.md Step 3 (steps 1 and 3 are skipped for a row left to the user) | Action |
| ----------------------- | ------ |
| 1 | `df -k /` |
| 2 | do the row's action: for a row with a command, re-read it with `disk-space.sh candidates <path>` first and follow the lookup table; for a row marked 先問 without one, the online-only or snapshot action the user agreed to; for a row left to the user, explain and do nothing |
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

### Requirement: The skill re-reads a row before running its command

Before running the cleaning command of a row, the skill SHALL run `disk-space.sh candidates <path>` with the row's path passed as one argument and SHALL use the kind, command, origin and reason that the script prints, not the ones in the agent's table. Each printed line SHALL first be held against the boundary tables: a line is runnable only when its kind is `cache`, `download` or `build` and its command is not empty; the skill SHALL NOT run or offer any other line. When the only printed line is runnable and equals the kind, command, origin and reason in the agent's report, the skill SHALL follow row 1 of the table of things asked first. In every other case the user's earlier consent for that row SHALL be void. With exactly one runnable line the skill SHALL tell the user what differed, show the printed command in full and its reason, and run it only after the user answers a new question about it. With more than one runnable line it SHALL show each runnable command in full and ask which one, if any, to run. With no runnable line it SHALL run nothing and apply the boundaries of the printed kinds. Exit 3 means the row is not in the candidate list; the skill SHALL say so and run nothing. Exit 0 without a printed line, and any other exit status, are failed lookups; the skill SHALL run nothing, SHALL NOT say the row is not in the list, and SHALL show what the lookup returned. The skill SHALL NOT look up or act on a row whose kind starts with `unsafe_`. When the script's origin is `local`, the skill SHALL show the full command before asking.

#### Scenario: The agent's table changed a command

- **WHEN** the table shows `uv cache prune --all` for `~/.cache/uv` and `disk-space.sh candidates` prints `uv cache prune`
- **THEN** the skill tells the user the two differ, asks about running `uv cache prune` only, and runs nothing until the user answers

##### Example: what a lookup result leads to

| Exit | Printed | What the skill does |
| ---- | ------- | ------------------- |
| 0 | only one line, runnable, same kind, command, origin and reason as the agent's report | row 1 of the table of things asked first |
| 0 | exactly one runnable line, not the case above | consent void; show the command and its reason, ask again, wait |
| 0 | more than one runnable line | consent void; show each runnable command, ask which one or none |
| 0 | lines, none of them runnable | consent void; run nothing; apply the boundaries of the printed kinds |
| 0 | nothing | run nothing, say the lookup returned no line |
| 3 | nothing | run nothing, say the row is not in the list |
| other | anything | run nothing, show the error |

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
