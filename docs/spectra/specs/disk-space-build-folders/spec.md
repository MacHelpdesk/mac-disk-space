# disk-space-build-folders Specification

## Purpose

Find build folders that can be made again from source, and delete only the groups the user agreed to.

## Requirements

### Requirement: Which build folders may be deleted

`build-clear.sh` SHALL treat a folder as deletable only when all of these hold, and SHALL leave it alone when one of them cannot be told: its name is on the list and the file that makes it is beside it (or inside it, for a marker written `in:`); it is a real folder inside a root and not a symlink, not below a folder named `archive` or `archived`, and not on a `skip` line; it is not in a cloud-synced folder; git tracks no file in it and, inside a git repository, ignores it; no git repository inside it holds changes, a stash, another worktree, a branch commit that no remote branch has or a checked out commit that no remote branch or tag has, and each has a remote; it holds no packaged product (`.dmg`, `.pkg`, `.mcpb`, `.ipa`, `.xcarchive`); nothing in it changed in the last 7 days, or the number of days given; no process of the account has a file in it open and no listed link or setting names it; and, inside `~/.claude/jobs`, `claude agents --json` does not list its job.

#### Scenario: Unfinished jobs cannot be listed

- **WHEN** `claude agents --json` fails
- **THEN** every folder inside `~/.claude/jobs` is left alone with the reason `job-unknown`

##### Example: reasons

| Folder | Result |
| ------ | ------ |
| `.build` beside `Package.swift`, last changed a year ago | planned in `build` |
| `.build` without `Package.swift` or `Makefile` beside it | `no-project-file` |
| `.build` with a file changed yesterday | `recent` |
| `.build` that `~/bin/tool` links into | `in-use` |
| `.build` with a tracked file | `git-tracked` |
| `.build` whose checkout has a commit that was never pushed | `unsaved-work` |
| `.lake` beside `lakefile.toml` | planned in `lean` |

---
### Requirement: Build folders are deleted from a plan

`build-clear.sh scan` SHALL only read, and SHALL write one plan file for each group (`build`, `lean`, `node`) that has folders. `build-clear.sh delete PLAN` SHALL delete only folders named in that plan, SHALL check every condition again for each folder right before deleting it, and SHALL refuse a file that is not a plan of this account or is older than 24 hours. It SHALL print how many were deleted, how many were left alone for each reason, each one that could not be deleted, and the free space before and after.

#### Scenario: A folder is used between the scan and the deletion

- **WHEN** a planned folder gets a new file before `delete` reaches it
- **THEN** it is left alone and counted under `held recent`

#### Scenario: An edited plan

- **WHEN** a plan names a folder outside the roots
- **THEN** nothing outside the roots is deleted

---
### Requirement: Build folder lists

`plugin/data/build-folders.tsv` and the personal `~/.config/mac-disk-space/build-folders.local.tsv` SHALL hold lines of five tab-separated fields whose type is one of `root`, `folder`, `skip`. A malformed or unreadable list SHALL stop `scan` and `delete` with exit 2. A root SHALL be searched only when it lies inside the home folder, is not the home folder, and neither is, holds nor lies in a cloud-synced folder.

#### Scenario: A malformed skip line

- **WHEN** the personal list holds a `skip` line with too few fields
- **THEN** nothing is planned and nothing is deleted
