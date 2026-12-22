## MODIFIED Requirements

### Requirement: Candidate lookup by measured path

`disk-space.sh candidates PATH` SHALL print, in the same format as `candidates` without an argument (origin, path, kind, command, reason; tab separated), every valid candidate line, shipped or personal, whose path field expands to PATH when `~` at its start is replaced by the home directory and `*` patterns are expanded the way `sizes` expands them. It SHALL exit 0 when it printed at least one line and 3 when no line matched. It SHALL print no candidate line and exit 64 when PATH is empty or when more than one argument is given. A failure to look the path up SHALL NOT exit 3. It SHALL only read, and SHALL report and skip malformed lines as `candidates` does.

#### Scenario: The path of a measured row

- **WHEN** `sizes` printed a row for `~/.cache/uv` expanded to the home directory
- **THEN** `candidates` with that expanded path prints the shipped line for `~/.cache/uv` with its kind and command, and exits 0

##### Example: lookups

| PATH given | Candidate lines | Printed | Exit |
| ---------- | --------------- | ------- | ---- |
| `$HOME/.cache/uv` | shipped `~/.cache/uv`, kind `cache`, command `uv cache prune` | that line, origin `shipped` | 0 |
| `$HOME/cloud-A` (the folder exists) | shipped `~/cloud-*`, kind `cloud-sync` | that line | 0 |
| `$HOME/elsewhere` | no line expands to it | nothing | 3 |
| `$HOME/mine` | personal `~/mine`, kind `cache`, a command | that line, origin `local` | 0 |

##### Example: arguments refused

| Call | Printed | Exit |
| ---- | ------- | ---- |
| `candidates ""` | no candidate line | 64 |
| `candidates "$HOME/mine" staging` | no candidate line | 64 |
| `candidates "$HOME/mine staging"`, with that path listed | its line | 0 |
