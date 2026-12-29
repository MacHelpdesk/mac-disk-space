# disk-space-online-only Specification

## Purpose

`disk-space.sh online-only PATH`, the only subcommand that changes the system: it makes the downloaded files under a cloud-synced folder online-only, so that their local copies stop taking space while the cloud copies stay. It exists because deleting a file in a synced folder deletes it in the cloud too, and making it online-only is the one safe way to get that space back.

## Requirements

### Requirement: Online-only is confined to verified locations

`online-only` SHALL accept a path only when, after every symlink in it is resolved, it lies inside iCloud Drive (`~/Library/Mobile Documents/com~apple~CloudDocs`) or a Dropbox folder (`~/Library/CloudStorage/Dropbox` or `~/Library/CloudStorage/Dropbox-*`): the services whose mechanism was verified; and when it is one of the locations the candidate lists expand to, compared by where they lead and not by hard link. Every other path SHALL be refused with exit status 64 before any file is touched. This list of locations is closed; adding a service requires a verified test of its mechanism on a real Mac first.

#### Scenario: A path outside the verified locations

- **WHEN** `online-only` is given a folder in the home directory outside both locations
- **THEN** it exits 64 and no file reaches the evict step

##### Example: refused paths

| Path | Result |
|---|---|
| `~/Documents` | refused, 64 |
| a OneDrive folder under `~/Library/CloudStorage` | refused, 64 |
| `~/Library/CloudStorage` itself | refused, 64 |
| a symlink inside Dropbox pointing to `~/Documents` | refused, 64 |
| a folder inside iCloud Drive that is on the candidate list | accepted |
| a folder inside iCloud Drive that is not on the candidate list | refused, 64 |

---
### Requirement: Only downloaded files are evicted

`online-only` SHALL pass to the evict step only regular files that do not already have the `dataless` flag, found without following symlinks, and SHALL count files already online-only as skipped. It SHALL print `online_only_done`, `online_only_failed` and `online_only_skipped`.

#### Scenario: A folder with one file already online-only

- **WHEN** a folder holds two files and one of them is already online-only
- **THEN** one file reaches the evict step and `online_only_skipped=1` is printed

##### Example: one of two files already online-only

- **GIVEN** a folder inside iCloud Drive with two regular files, one of them marked `dataless`
- **WHEN** `online-only` runs on the folder
- **THEN** it prints `online_only_skipped=1` and the evict step is called for exactly one file

---
### Requirement: Unconfirmed files count as failed

A file SHALL count as done only when the evict step reported it as done, matched by its exact listed path and counted once; a report for a path that was not listed SHALL be ignored. A file reported as failed, and a file the evict step did not report on at all (it crashed, was stopped, or printed nothing), SHALL count as failed. When any file failed, `online-only` SHALL exit with status 2. When `online-only` itself is stopped (TERM or INT), it SHALL stop the evict step, print the three counts as they stand (files the evict step had already reported as done count as done, the rest as failed), and exit with status 143 (TERM) or 130 (INT).

#### Scenario: Stopped part-way

- **WHEN** `online-only` receives TERM after the evict step reported the first of two files as done
- **THEN** it prints `online_only_done=1` and `online_only_failed=1`, the evict step is no longer running, and it exits 143 within a few seconds

#### Scenario: A file reported twice

- **WHEN** the evict step reports the first of two files as done twice and the second not at all
- **THEN** `online-only` prints `online_only_done=1` and `online_only_failed=1` and exits 2

#### Scenario: The evict step fails as a whole

- **WHEN** the evict step exits with an error and prints nothing for two listed files
- **THEN** `online-only` prints `online_only_done=0` and `online_only_failed=2` and exits 2

##### Example: what the evict step reported for two listed files

| Evict step reported | done | failed | Exit |
| ------------------- | ---- | ------ | ---- |
| nothing, exit 1 | 0 | 2 | 2 |
| the first file done, the second not at all | 1 | 1 | 2 |
| the first file done twice, the second not at all | 1 | 1 | 2 |
| done for a path that was not listed, nothing else | 0 | 2 | 2 |
| the first file done, then TERM | 1 | 1 | 143 |
