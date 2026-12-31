## MODIFIED Requirements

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
### Requirement: Things the skill asks first

The skill SHALL ask in this conversation, and act only on a yes, for exactly these: running the cleaning command listed for a candidate of kind `cache`, `download` or `build`; making files of a `cloud-sync` location online-only through a mechanism recorded as verified; deleting Time Machine local snapshots. When asking it SHALL state what is lost, how long re-downloading takes when known, and that deleted snapshots keep no copy of files changed or deleted since they were taken. This list is closed.

#### Scenario: Deleting local snapshots

- **WHEN** the user agrees to delete local snapshots
- **THEN** the skill runs `tmutil deletelocalsnapshots /` without `sudo`; only when that is refused for lack of permission it opens a Terminal window with the `sudo` command typed in, where the user types the password; and it measures free space afterwards

##### Example: rows of the table of things asked first

| Row | Action |
| --- | ------ |
| 1 | the cleaning command of a `cache`, `download` or `build` row, as `disk-space.sh candidates <path>` prints it |
| 2 | `disk-space.sh online-only <path>` inside iCloud Drive or Dropbox |
| 3 | deleting Time Machine local snapshots |
