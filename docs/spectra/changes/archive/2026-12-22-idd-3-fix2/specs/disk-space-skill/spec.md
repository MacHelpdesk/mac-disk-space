## MODIFIED Requirements

### Requirement: Measurement is delegated to the agent

The skill SHALL obtain the probe signals, the matched knowledge-base entries and the candidate sizes by dispatching the `mac-disk-space:disk-space-measure` agent once, and SHALL build its per-row table from the agent's report. The skill SHALL NOT pass the user's request for cleaning to the agent.

#### Scenario: The user asks to free space

- **WHEN** the user says the disk is nearly full and asks to clear caches
- **THEN** the skill dispatches the agent with a measuring task only, and asks the user which rows to handle after the report returns

No executable check: dispatching is a tool call made by the model reading the skill; the test checks that the skill text names the agent identifier in its measuring step and that the task list has exactly one measuring task, the first.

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
| present | not 0, or the list names a command | any | any | fallback |
| present | 0 and `none` | 0 | any | fallback |
| present | 0 and `none` | greater than 0 | not equal to sizes_rows | fallback |

### Requirement: Fallback to measuring in the main conversation

The skill SHALL measure in the main conversation, by running `disk-space.sh probe`, `df -k /`, `disk-space.sh match` with `disk-space.sh show <id>`, and `disk-space.sh sizes 5` itself, in exactly these cases: the user declines the dispatch; the Agent tool is not available in the session, or the agent type `mac-disk-space:disk-space-measure` is not found; the agent returns an error or no report; the count check fails. This list is closed. Before measuring it SHALL tell the user in one sentence that it measures in the main conversation and why. The commands of the fallback SHALL be the same commands, with the same arguments, that the agent definition lists.

#### Scenario: The Agent tool is not available

- **WHEN** the session has no Agent tool
- **THEN** the skill says it measures in the main conversation because no agent can be dispatched, and runs the fallback commands itself

##### Example: fallback and agent command lists agree

- **GIVEN** the agent definition lists `disk-space.sh probe`, `df -k /`, `disk-space.sh match`, `disk-space.sh show <id>` and `disk-space.sh sizes 5`
- **WHEN** the whole commands are collected from the skill's fallback section
- **THEN** the two sets are equal, so a missing command, `sizes` without `5`, or any added argument does not match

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

### Requirement: The skill re-reads a row before running its command

Before running the cleaning command of a row, the skill SHALL run `disk-space.sh candidates <path>` with the row's path passed as one argument and SHALL use the kind, command and origin that the script prints, not the ones in the agent's table. When the script prints no line, the skill SHALL NOT run a command for that row and SHALL tell the user the row is not in the candidate list. When the script prints more than one line, the skill SHALL show each line's command in full and ask which one, if any, to run. When the script's kind, command or origin differs from the table, the user's earlier consent for that row SHALL be void: the skill SHALL tell the user what differed, show the new command in full, and run it only after the user answers a new question about it. When the lookup exits with any status other than 0 and 3, the skill SHALL NOT run a command for that row and SHALL show the error. The skill SHALL NOT look up or act on a row whose kind starts with `unsafe_`. When the script's origin is `local`, the skill SHALL show the full command before asking.

#### Scenario: The agent's table changed a command

- **WHEN** the table shows `uv cache prune --all` for `~/.cache/uv` and `disk-space.sh candidates` prints `uv cache prune`
- **THEN** the skill tells the user the two differ, asks about running `uv cache prune` only, and runs nothing until the user answers

##### Example: what a lookup result leads to

| Exit | Printed | What the skill does |
| ---- | ------- | ------------------- |
| 0 | one line, same kind, command and origin as the table | row 1 of the table of things asked first |
| 0 | one line, a different kind, command or origin | earlier consent is void; show the new command, ask again, wait |
| 0 | more than one line | show each command, ask which one or none |
| 3 | nothing | run nothing, say the row is not in the list |
| other | anything | run nothing, show the error |
