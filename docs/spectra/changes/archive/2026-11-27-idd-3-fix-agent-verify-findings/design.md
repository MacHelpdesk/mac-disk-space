## Context

The verify of PR #5 (MacHelpdesk/mac-disk-space#3) left seven blocking findings; the maintainer chose one more fix round before closing the issue. Two of them are already resolved on `main` at 0.2.1 (the merge order with 0.1.1, and most of the 0.1.0 changelog rewrite). This change fixes the rest in the agent definition, the skill, one script subcommand, the specs and the documents.

## Goals / Non-Goals

**Goals:**

- A failed command inside the agent is visible in its report and makes the skill measure by itself.
- The command the skill runs to clean a row comes from the script, not from text the agent copied.
- Every requirement has an Example with a test that the Example can break, or a `No executable check:` reason that is true.
- The documents state only what the docs and the transcripts support.

**Non-Goals:**

- Enforcing the agent's command list with a hook (#8).
- Escaping folder names, reason and command fields for display (#10).
- A new real-Mac run; the agent stays unverified.

## Decisions

### Look a measured path up with candidates PATH

The skill must re-read a row's kind, command and origin before running the command. `candidates` without an argument prints raw path patterns (`~/…`, `Dropbox*`) while `sizes` prints expanded paths, so matching the two by eye would make the model expand `~` and globs itself. `candidates PATH` expands each line's pattern the way `sizes` does (leading `~` to `$HOME`, word splitting on newlines only, shell globbing) and prints the lines whose expansion equals PATH; exit 3 when none matched. It reads nothing else and changes nothing. Alternative considered: telling the model to match the patterns itself; rejected because a glob match by a model cannot be tested and a mistake runs the wrong command.

### Failed commands and the failed field

A refused or failing `sizes 5` gives `sizes_rows=0 table_rows=0`, which the old check read as equal. The report gets a `Failed commands` section and the counts line a `failed=<n>` field; the skill continues only when `failed=0` and `sizes_rows>0`. `match` exiting 3 is not a failure. Alternative considered: only treating `sizes_rows=0` as a failure; rejected because a failed `probe` or `show` would still pass silently.

### Examples on model-followed text are checked cell by cell

Several requirements describe what a model does when it follows SKILL.md or the agent definition. Their tests can only read those files, so each test parses the table or line it names and compares cells exactly (no substring match that lets 沒有 pass as 有, and arguments of commands compared, not dropped). Where even that is not the behavior, the requirement carries `No executable check:` with the reason.

### The agent's table carries the freeable amount as one of two texts

The issue's Expected asks the agent's table to state the freeable amount or "cannot estimate"; 0.2.0 left that column to the skill without saying so. The agent cannot know the amount in advance any better than the skill (APFS block sharing, local snapshots), so the column is a closed choice of two texts by kind, never a number. Alternative considered: leaving the column to the skill and recording the departure; rejected because the issue's Expected names the agent's table.

## Implementation Contract

- `disk-space.sh candidates PATH`: prints `origin<TAB>path<TAB>kind<TAB>command<TAB>reason` for every valid shipped or personal line whose path expands to PATH; exit 0 when at least one line printed, 3 when none; malformed lines reported on stderr and skipped. Bash 3.2, no new dependency. `candidates` without an argument keeps its output and exit status.
- Agent report: sections `Signals` (probe lines, then `df -k /` under a label), `Matched entries`, `Candidates` (or one sentence when `sizes` printed no row), `Failed commands` (each failed or refused command with its status and error, or `none`), and the plain-text last line `sizes_rows=<n> table_rows=<n> not_measured=<n> matched=<n> failed=<n>`.
- Skill: the count table has the five rows of the count-comparison Example; Step 3 and row 1 of the table of things asked first name `disk-space.sh candidates <path>`; fallback case 2 names the missing agent type.
- Acceptance: all tests pass under `/bin/bash`; `spec-change.py links --base 0cd8542` prints `ok` after the archive commit; `scripts/check-privacy.sh` passes.
- Out of scope: hooks, display escaping, new real-Mac runs, edits outside this repository.

## Risks / Trade-offs

- [A test still passes after its Example is broken] → each new or changed marker test is run once against a deliberately broken copy before the change is archived.
- [The verification row loses a detail a reader relied on] → the rewritten row keeps every fact the transcripts show and names what they do not show.
