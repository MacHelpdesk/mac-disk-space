## MODIFIED Requirements

### Requirement: The agent report has a fixed shape

The agent SHALL return one report with these parts in this order: a `Signals` section holding every line `probe` printed, unchanged, followed by the output of `df -k /` under its own label; a `Matched entries` section with the id, verification status and title of each matched entry and the fixes `show` printed for it; a `Candidates` table with exactly one row per row that `sizes` printed; a `Failed commands` section; and a final counts line of the form `sizes_rows=<n> table_rows=<n> not_measured=<n> matched=<n> failed=<n>`, written as plain text and not inside a code block. Sizes, `not-measured`, kinds including the `unsafe_` prefix, cleaning commands, numbers of matches, escaped paths and the pattern in the path column of a merged row SHALL be copied from the `sizes` output without change. A size that was not measured SHALL NOT be replaced by a number. The `Candidates` table SHALL also carry a freeable-amount column holding exactly one of two texts: for a row of kind `cloud-sync`, that only making it online-only frees the local copy; for every other row, `cannot estimate (known only after cleaning)`, because block sharing and local snapshots make the amount unknowable in advance; the agent SHALL NOT write an estimated number there. Row counts SHALL count table rows only, not the header line or the separator line. Rows that `sizes` printed before it failed SHALL stay in the table and in `sizes_rows`, and the failure SHALL be listed. When `sizes` printed no row, the `Candidates` section SHALL hold one sentence saying so instead of a table, and `table_rows` SHALL be 0. The `Failed commands` section SHALL list every command from the agent's list that exited with a non-zero status or was refused, other than `match` exiting with 3, with the exit status or the refusal and the error message copied unchanged; when none failed it SHALL say `none`. `failed` SHALL be the number of commands in that list.

#### Scenario: Nothing in the knowledge base matches

- **WHEN** `match` exits with code 3
- **THEN** the report says no entry matched, the counts line carries `matched=0`, and `match` is not listed as failed

#### Scenario: A location was not measured

- **WHEN** a `sizes` row has `not-measured` in its size column
- **THEN** the table keeps that row with `not-measured` and the counts line counts it in `not_measured`

#### Scenario: sizes is refused

- **WHEN** the call that runs `sizes 5` is refused, or exits with a non-zero status before printing a row
- **THEN** the report lists `sizes 5` with its error under `Failed commands`, says that `sizes` printed no row, and the counts line carries `sizes_rows=0 table_rows=0` and a `failed` value of at least 1

#### Scenario: sizes fails after printing rows

- **WHEN** `sizes 5` prints some rows and then exits with a non-zero status
- **THEN** the table keeps those rows, `sizes_rows` counts them, and `Failed commands` lists `sizes 5` with its status

##### Example: counts line when sizes stops part-way

- **GIVEN** `sizes 5` printed 1 row and was stopped with status 143, `match` printed 1 entry, and every other command succeeded
- **WHEN** the agent writes its report
- **THEN** `Failed commands` lists `sizes 5` and the last line is `sizes_rows=1 table_rows=1 not_measured=0 matched=1 failed=1`

##### Example: columns of the agent's table

| Column of the Candidates table | Holds |
| ------------------------------ | ----- |
| # | row number |
| 位置 | the path, copied |
| 大小（GB） | the size or `not-measured`, copied |
| 種類 | the kind, copied |
| 是什麼、刪了會失去什麼 | the reason, copied |
| 清理指令 | the command, copied |
| 來源 | the origin, copied |
| 僅線上（GB） | the online-only share, copied |
| 資料夾數 | the number of matches of a merged row, copied; empty for other rows |
| 可釋放量 | 改成僅線上才拿得回本機那一份 for `cloud-sync` rows, 無法估計（清了才知道） for all others |

##### Example: counts line for three rows

- **GIVEN** `sizes 5` printed 3 rows, one of them `not-measured`, `match` printed 2 entries, and no command failed
- **WHEN** the agent writes its report
- **THEN** the last line is `sizes_rows=3 table_rows=3 not_measured=1 matched=2 failed=0`

##### Example: counts line when sizes fails

- **GIVEN** the call that runs `sizes 5` was refused, `match` printed 1 entry, and every other command succeeded
- **WHEN** the agent writes its report
- **THEN** `Failed commands` lists `sizes 5` and the last line is `sizes_rows=0 table_rows=0 not_measured=0 matched=1 failed=1`
