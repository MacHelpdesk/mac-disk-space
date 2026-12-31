## MODIFIED Requirements

### Requirement: One row per candidate

After measuring, the skill SHALL present one table in which each candidate is one row stating what it is, its size or `not-measured`, what deleting it loses, the command that cleans it (or none), and the freeable amount or `cannot estimate`. A merged row (one with a number of matches) is one candidate: its row SHALL show the pattern with the number of matches, and its cleaning column SHALL say that the detail comes first. It SHALL state before the table that the list decides where to measure, not what to delete.

#### Scenario: A cache whose blocks are shared

- **WHEN** a package-manager cache is listed and its freeable amount cannot be known in advance
- **THEN** its row shows `cannot estimate` and says the amount is known only after cleaning

##### Example: columns of the per-row table

| Column in SKILL.md Step 2 | Holds |
| ------------------------- | ----- |
| # | row number the user names |
| 位置 | the path |
| 大小 | the size, or `not-measured` |
| 是什麼、刪了會失去什麼 | the reason field |
| 清理方式 | the command and who acts, from the boundary tables |
| 能拿回多少 | the freeable amount, or 無法估計（清了才知道） |

## ADDED Requirements

### Requirement: A merged row is opened before anything in it is handled

The skill SHALL NOT look up, clean or make online-only a merged row. When the user names one, the skill SHALL run `disk-space.sh sizes 1 '<pattern>'` with the pattern as one single-quoted argument, SHALL list the printed rows in a second table whose numbers continue the first, and SHALL ask which of them to handle; only those enter the steps for a named row. It SHALL NOT open a merged row whose kind starts with `unsafe_` or whose pattern holds a single quote; such a row is left to the user.

#### Scenario: The user names the sample libraries

- **WHEN** the user names the row `/Users/Shared/* Library` with 227 matches
- **THEN** the skill measures the folders one by one, lists them, and handles nothing until the user names folders from that list

##### Example: what the detail of a merged row leads to

| Exit | Printed | What the skill does |
| ---- | ------- | ------------------- |
| 0 | rows | list them, ask which to handle |
| 0 | nothing | say no folder reaches 1 GB, handle nothing |
| 2 | anything | show the error, say the result is incomplete, list what was printed |
| 3 | nothing | say the pattern is not in the list, handle nothing |
| other | anything | show the error, handle nothing |
