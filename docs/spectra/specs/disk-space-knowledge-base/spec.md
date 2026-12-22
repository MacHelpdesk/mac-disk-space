# disk-space-knowledge-base Specification

## Purpose

The known-problem knowledge base and the candidate list that the probe and the skill read, with closed value lists so that a malformed entry is rejected instead of changing what the skill does. It exists so that each disk-space situation, its cause and its fixes are written down once with their verification status.

## Requirements

### Requirement: Knowledge base schema and closed lists

`plugin/data/problems.json` SHALL follow the schema used by `mac-timemachine-fix`: `signals`, `never`, and `problems` whose `match.all` conditions use only listed signals and the operators `equals`, `not_equals`, `gte`, `lte`; fixes whose `class` is one of `direct`, `ask`, `user`; and `evidence` one of `verified`, `reported`, `unverified`. `disk-space.sh validate` SHALL reject any other value and exit non-zero.

#### Scenario: An entry with an unknown class

- **WHEN** an entry has a fix with `class` set to `sometimes`
- **THEN** `validate` reports the entry and exits non-zero

##### Example: values validate rejects

| Changed in a valid knowledge base | validate |
| --------------------------------- | -------- |
| nothing | exits 0 |
| a fix `class` set to `sometimes` | exits non-zero |
| an operator set to `between` | exits non-zero |
| an `evidence` set to `probably` | exits non-zero |
| a condition on a signal that is not listed | exits non-zero |

---
### Requirement: Unknown signals never match

A condition on a signal the probe did not print, or whose value is `unknown`, SHALL be false, except an `equals` condition that names `unknown`.

#### Scenario: Snapshot count missing

- **WHEN** the probe could not read local snapshots and an entry requires `local_snapshots gte 1`
- **THEN** `match` does not list that entry

##### Example: absent and unknown signals

| Signals given to match | Entry condition | Listed |
| ---------------------- | --------------- | ------ |
| no `local_snapshots` line | `local_snapshots gte 1` | no, and `match` exits 3 when nothing else matches |
| `local_snapshots=unknown` | `local_snapshots gte 1` | no |
| `local_snapshots=unknown` | `local_snapshots equals unknown` | yes |
| no `local_snapshots` line | `local_snapshots equals unknown` | no |

---
### Requirement: Initial entries

The shipped knowledge base SHALL contain at least these entries, each with evidence `unverified` until a real-Mac run verifies its fix: container nearly full (free below 10% or 50 GB), local snapshots holding deleted data, purgeable data large (`purgeable_gb` at least 20), swap volume large, cache shares blocks with other files so deleting frees less than measured.

#### Scenario: Nearly full container

- **WHEN** the probe prints `container_free_pct=1`
- **THEN** `match` lists the nearly-full entry

##### Example: thresholds

| container_free_pct | container_free_gb | Nearly-full entry listed |
|---|---|---|
| 30 | 300 | no |
| 9 | 90 | yes |
| 20 | 45 | yes |

---
### Requirement: Candidate list kinds

`plugin/data/candidates.tsv` SHALL have four tab-separated fields per line (path, kind, command, reason) and its kind SHALL be one of `cache`, `download`, `build`, `personal`, `cloud-sync`, `system`. The command field SHALL be empty for the kinds `personal`, `cloud-sync` and `system`; for the other kinds it holds the location's own cleaning command or is empty. `disk-space.sh validate` SHALL reject a line whose command is not empty for those three kinds. No kind SHALL authorize deleting a location without the user's decision. Lines of `~/.config/mac-disk-space/candidates.local.tsv` SHALL follow the same format; a malformed personal line SHALL be reported and skipped.

#### Scenario: A cloud-sync line with a command

- **WHEN** a candidate line of kind `cloud-sync` has a non-empty command
- **THEN** `validate` reports the line and exits non-zero

#### Scenario: A personal line with an unknown kind

- **WHEN** a personal candidate line has the kind `safe`
- **THEN** `sizes` reports the line as malformed and measures the remaining locations

##### Example: candidate lines validate rejects

| Line in the shipped list | validate |
| ------------------------ | -------- |
| four fields, kind `cache`, a command | exits 0 |
| kind `safe` | exits non-zero |
| three fields | exits non-zero |
| kind `personal` with a command | exits non-zero |
| kind `cloud-sync` with a command | exits non-zero |
| kind `system` with a command | exits non-zero |

---
### Requirement: Personal additions never hide shipped entries

A malformed `problems.local.json` SHALL be reported and left out; the shipped entries SHALL still be listed. Commands from personal entries SHALL be shown to the user before running, whatever their `class`.

#### Scenario: A broken personal knowledge base

- **WHEN** `problems.local.json` is not valid JSON
- **THEN** `list` prints every shipped entry and reports the personal file as left out

##### Example: broken and valid personal files

| Personal file | Result |
| ------------- | ------ |
| `problems.local.json` is not valid JSON | `list` prints the 3 shipped fixture entries and says the personal file is left out |
| `candidates.local.tsv` has one valid and one malformed line | `candidates` prints the valid line and the shipped lines, reports the malformed one, and leaves it out |
| `problems.local.json` holds a valid entry | `list` shows it with origin `local`, and `show` says to ask before each of its commands whatever its class |

---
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