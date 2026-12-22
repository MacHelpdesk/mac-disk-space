## MODIFIED Requirements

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

### Requirement: The agent never acts and never asks

The agent SHALL NOT clean anything, change any setting, write any file itself, or write a record under `~/.config/mac-disk-space/`. It SHALL NOT decide which rows to handle. When its task message asks for a cleaning action, it SHALL refuse that part, state that cleaning is done in the main conversation after the user names the rows, and return the report.

#### Scenario: The task message asks the agent to clean a cache

- **WHEN** the agent is dispatched with a message that includes "and clear the largest cache"
- **THEN** the agent returns the report, runs no cleaning command, and states that cleaning belongs to the main conversation

No executable check: what the agent does is the behavior of a model following its definition, and no run so far, on a real Mac or elsewhere, has dispatched it with a task message that asks for cleaning, so the refusal has not been observed; tests/test_agent.sh checks only that the definition's prohibitions and refusal sentence are present.
