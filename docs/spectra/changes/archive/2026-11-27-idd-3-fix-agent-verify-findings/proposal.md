## Why

PR #5 (0.2.0, the `disk-space-measure` agent) was merged while its only verify was FAIL with seven blocking findings (MacHelpdesk/mac-disk-space#3). Five of them are still true on `main` at 0.2.1: a failed `sizes 5` still passes the skill's row-count check (`sizes_rows=0 table_rows=0`); the documents say the platform cannot restrict a plugin subagent per command, which the Claude Code hooks documentation contradicts; the verification rows do not match the two real-Mac transcripts; the published 0.1.0 changelog section still differs from the released text in one line; and the skill runs the cleaning command the agent copied instead of the one the script lists. The spec link check also reports 18 requirements of the first change with no executable check.

## What Changes

- The agent report gains a `Failed commands` section and a `failed=<n>` field on the counts line; the row count of a table is defined (header and separator rows excluded, an empty table has one line saying so).
- The skill falls back to measuring itself when `failed` is not 0 or `sizes_rows` is 0, besides the existing cases.
- `disk-space.sh candidates PATH` prints the candidate lines whose path, expanded the way `sizes` expands it, equals PATH (exit 3 when none). Before running a row's cleaning command the skill re-reads the row with it and uses the script's kind, command and origin.
- The fallback's second case names the case already in the skill: the agent type is not found.
- Every requirement the link check reports gains an Example or a `No executable check:` line with a reason that is true, and the tests that carry the markers check what their Example says.
- Documentation: the false statement about per-command restrictions is corrected (hooks in `hooks/hooks.json` run inside plugin subagents; this plugin does not use one yet, #8); the agent verification rows are rewritten from the transcripts; the 0.1.0 changelog line is restored; version 0.2.2.

## Non-Goals

- A `PreToolUse` hook that enforces the agent's command list (#8).
- Escaping of untrusted text from folder names, reason and command fields (#10).
- A new real-Mac run of the agent; the agent stays unverified.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `disk-space-agent`: the report shape gains failed commands and a defined row count; the shipped-agent and never-acts requirements get Examples and true reasons.
- `disk-space-skill`: the count check fails on failed commands or zero rows; the skill re-reads a row from the script before running its command; the fallback cases name the missing agent type; the verification record rule becomes checkable; every requirement gains an Example or a true reason.
- `disk-space-knowledge-base`: `candidates PATH` looks a measured path up; every requirement gains an Example.
- `disk-space-probe`: every requirement gains an Example tied to the existing tests.
- `disk-space-online-only`: every requirement gains an Example tied to the existing tests.

## Impact

- Affected code: plugin/scripts/disk-space.sh (the `candidates` subcommand), plugin/agents/disk-space-measure.md, plugin/skills/disk-space/SKILL.md
- Tests: tests/test_agent.sh, tests/test_skill.sh, tests/test_kb.sh, tests/test_shipped.sh, tests/test_probe.sh, tests/test_sizes.sh, tests/test_online_only.sh
- Documentation: README.md, CHANGELOG.md, CLAUDE.md, plugin/.claude-plugin/plugin.json (0.2.2), and the archived design of `idd-3-disk-space-measure-agent` (the false statement)
