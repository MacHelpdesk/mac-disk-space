## MODIFIED Requirements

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
