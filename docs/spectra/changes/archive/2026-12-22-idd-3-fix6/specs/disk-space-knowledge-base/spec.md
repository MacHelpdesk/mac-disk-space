## MODIFIED Requirements

### Requirement: Candidate lookup by measured path

`disk-space.sh candidates PATH` SHALL print, in the same format as `candidates` without an argument (origin, path, kind, command, reason; tab separated), every valid candidate line, shipped or personal, whose path field expands to PATH when `~` at its start is replaced by the home directory and `*` patterns are expanded the way `sizes` expands them. It SHALL exit 0 when it printed at least one line and 3 when no line matched. It SHALL print no candidate line and exit 64 when PATH is empty or when more than one argument is given. It SHALL exit 2 when the shipped list is missing, when a list that exists cannot be read, or when writing a matching line fails; a reader that closes the pipe early ends it with the status of that signal, which is neither 0 nor 3; a personal list that does not exist is not a failure, and counts as not existing only when the nearest existing folder on its path can be searched and nothing on that path is a link whose target cannot be reached. It SHALL NOT need a temporary directory. It SHALL only read, and SHALL report and skip malformed lines as `candidates` does.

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

##### Example: lists that cannot be read

| Condition | Exit |
| --------- | ---- |
| reading a list ends in an error | 2 |
| the personal list exists and is not readable | 2 |
| a folder anywhere on the personal list's path cannot be searched | 2 |
| the personal list is a link whose target cannot be reached | 2 |
| the shipped list is missing | 2 |
| no personal list, PATH not in the shipped list | 3 |
| standard output is closed, so the matching line cannot be written | 2 |
| another line of the personal list is malformed, PATH is listed | 0 |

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
