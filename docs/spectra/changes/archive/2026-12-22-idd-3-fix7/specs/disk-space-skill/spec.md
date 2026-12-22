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

### Requirement: The skill re-reads a row before running its command

Naming rows SHALL only decide which rows are handled; it SHALL NOT count as consent to run a cleaning command. Before running any cleaning command the skill SHALL run `disk-space.sh candidates <path>` for each named row that has one, with the row's path passed as one single-quoted argument, and SHALL NOT look up or act on a row whose path holds a single quote or whose kind starts with `unsafe_`. A printed line is runnable only when its kind is `cache`, `download` or `build` and its command is not empty; the skill SHALL NOT run or offer any other line. The skill SHALL then show, for all those rows at once, the path, the command and the reason of each runnable line exactly as the script printed them, SHALL mark what differs from its table, SHALL list named online-only and snapshot rows in the same message with what is lost, and SHALL ask which to run. It SHALL run only the commands and actions the user agrees to in the answer, exactly as shown, and nothing without an answer. For a line of origin `local` it SHALL say that the command comes from the user's own list. Exit 3 means the row is not in the candidate list; the skill SHALL say so and run nothing. Exit 0 without a printed line, and any other exit status, are failed lookups; the skill SHALL run nothing, SHALL NOT say the row is not in the list, and SHALL show what the lookup returned.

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
