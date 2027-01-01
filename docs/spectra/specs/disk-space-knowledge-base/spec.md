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

`disk-space.sh candidates PATH` SHALL print, in the same format as `candidates` without an argument (origin, path, kind, command, reason; tab separated), every valid candidate line, shipped or personal, whose path field expands to PATH when `~` at its start is replaced by the home directory and `*` patterns are expanded the way `sizes` expands them. It SHALL exit 0 when it printed at least one line and 3 when no line matched. It SHALL print no candidate line and exit 64 when PATH is empty or when more than one argument is given. It SHALL exit 2 when the shipped list is missing, when a list that exists cannot be read, or when writing a matching line fails; a reader that closes the pipe early ends it with the status of that signal, which is neither 0 nor 3; a personal list that does not exist is not a failure, and counts as not existing only when the nearest existing folder on its path can be searched and nothing on that path is a link whose target cannot be reached. It SHALL NOT need a temporary directory. When PATH holds a character that `sizes` treats as unsafe, the kind of each printed line SHALL be prefixed with `unsafe_`; the path field stays the pattern of the list. The origin SHALL be `shipped` only for the list that comes with the plugin, `local` for the personal list, and `override` when `DISK_SPACE_CANDIDATES` names another file. It SHALL only read, and SHALL report and skip malformed lines as `candidates` does.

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

##### Example: unsafe paths in a lookup

| PATH | Kind printed for a `cache` line |
| ---- | ------------------------------- |
| a folder named `a;b` | `unsafe_cache` |
| a folder named `my cache` | `cache` |

##### Example: origins

| Shipped list read from | Origin |
| ---------------------- | ------ |
| the plugin's own `candidates.tsv` | `shipped` |
| `DISK_SPACE_CANDIDATES` naming a link to that same file | `shipped` |
| `DISK_SPACE_CANDIDATES` naming another file | `override` |

---
### Requirement: Cloud-synced folders never get a cleaning command

Whatever a candidate list says, `candidates`, `sizes` and `acts-on` SHALL NOT hand out a command for a location that is, lies inside, or holds a cloud-synced folder, compared by name without regard to letter case and by identity on disk (a folder has a second name under `/System/Volumes/Data`), both as written and with symlinks resolved, `..` being taken from where a link leads, and also when the last parts of the path do not exist yet. The cloud-synced folders are `~/Library/CloudStorage`, `~/Library/Mobile Documents`, and folders in the home directory whose names start with `Dropbox`, `OneDrive` or `Google Drive` in any letter case; this list is closed. A `cache`, `download` or `build` line for a location inside one SHALL be handed out as kind `cloud-sync`; a line for a location that holds one, or where it leads cannot be told (a link to a file or to nothing, a folder that cannot be entered, `..` below a folder that does not exist), SHALL be handed out as kind `personal`; both with an empty command. In the listing without a PATH, a `*` line SHALL lose its command when any location it expands to does. `validate` SHALL name each line that loses its command this way and exit 1; a line that had no command only changes its kind. In a listed path only `*` SHALL be a pattern; every other character means itself.

#### Scenario: A personal line for a folder inside Dropbox

- **WHEN** a personal candidate line gives a folder inside `~/Library/CloudStorage/Dropbox` the kind `cache` and a command
- **THEN** `candidates` with that path prints kind `cloud-sync` and no command, and `validate` names the line and exits 1

##### Example: listed paths and the command that is handed out

| Path listed as `cache` with a command | Kind | Command | validate |
| ------------------------------------- | ---- | ------- | -------- |
| an ordinary folder, or a link to one | `cache` | as listed | 0 |
| a folder inside `~/Library/CloudStorage`, in any letter case, also when it does not exist | `cloud-sync` | none | 1 |
| a folder inside `~/Library/Mobile Documents` | `cloud-sync` | none | 1 |
| a folder inside `~/Dropbox Old` | `cloud-sync` | none | 1 |
| a link to a folder inside `~/Library/CloudStorage` | `cloud-sync` | none | 1 |
| `~/Library`, or `~` | `personal` | none | 1 |
| a link to a file, a link to nothing, or a path below one | `personal` | none | 1 |
| `~/jump/../cache`, where `~/jump` links into `~/Library/CloudStorage` | `cloud-sync` | none | 1 |
| a folder that does not exist, below a link into `~/Library/CloudStorage` | `cloud-sync` | none | 1 |
| a plain file named `~/Dropbox-notes.txt` | `cache` | as listed | 0 |

---
### Requirement: Where a cleaning command acts

`disk-space.sh acts-on PATH` SHALL print, for each line that `candidates PATH` prints with kind `cache`, `download` or `build` and a command, one line with a status, a folder and the command, tab separated. It SHALL learn the folder by running the tool's own read-only query, for at most 20 seconds (stopping one that ran out of time takes at most 3 more), and SHALL NOT run the cleaning command. The queries are, for exactly these commands, extra spaces aside: `uv cache dir` for `uv cache prune`; `pip cache dir` for `pip cache purge`; `npm config get cache` for `npm cache clean --force`; `brew --cache` for `brew cleanup --prune=all`; `container system status --format json` for `container prune`, whose answer is JSON: the folder is `containers` in the folder under `paths.appRoot`. This list is closed. The status SHALL be `same` when the folder is PATH by its identity on disk, `cloud` when the folder is, lies inside or holds a cloud-synced folder, `elsewhere` for any other folder, and `unknown`, with an empty folder, when there is no query for the command or the query fails, runs out of time, or answers with anything but one absolute path whose place can be told. It SHALL exit 0 when it printed a line, 3 when PATH has no command to run, 64 when it is not given exactly one non-empty PATH, and 2 as `candidates` does. The reason of a shipped line whose command also removes files outside its folder SHALL say so.

#### Scenario: The cache was moved

- **WHEN** `UV_CACHE_DIR` points to another folder and the user names the row `~/.cache/uv`
- **THEN** `acts-on` prints `elsewhere`, that other folder and `uv cache prune`

##### Example: where a command acts

| Command | The tool answers | Status |
| ------- | ---------------- | ------ |
| `uv cache prune` | the named folder, also in other letter case | `same` |
| `uv cache prune` | another folder | `elsewhere` |
| `uv cache prune` | a link to a folder inside `~/Library/CloudStorage` | `cloud` |
| `uv cache prune` | an error, a relative path, nothing, two lines, or a link to nothing | `unknown` |
| `uv cache prune` | the tool is not installed | `unknown` |
| `container prune` | JSON whose `paths.appRoot` holds the named folder | `same` |
| `container prune` | JSON without `paths.appRoot`, or with a value that is not one absolute path | `unknown` |
| any command not in the list of queries | not asked | `unknown` |
