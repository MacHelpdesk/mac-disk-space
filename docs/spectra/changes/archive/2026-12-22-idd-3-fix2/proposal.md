## Why

The review of pull request 15 (MacHelpdesk/mac-disk-space#3) failed on six points: a command that changed after the lookup could run on the user's earlier consent, a report whose failure list contradicts its counts passed the check, the report rules contradicted each other for a `sizes` run that stops part-way, the fallback left out `df -k /`, the lookup answered an empty or split path with the wrong rows, and eight deliberate breakages of the skill, agent and docs passed the tests.

## What Changes

- A lookup result that differs from the table voids the user's earlier consent; the skill asks again about the new command. Every lookup outcome, including a failed lookup, is one row of a closed table.
- The count check reads the `Failed commands` list as well as `failed`.
- Rows `sizes` printed before failing stay in the report.
- The fallback runs `df -k /` too.
- `disk-space.sh candidates` refuses an empty PATH and more than one argument, and no longer depends on a temporary file.
- Tests compare whole cells, whole commands and the four evidence items.

## Non-Goals (optional)

- Finding out which files a cleaning command really touches, and blocking cloud paths a personal list mislabels (MacHelpdesk/mac-disk-space#17).
- A new run on a real Mac; the agent stays unverified.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `disk-space-agent`: the report of a run that fails after printing rows
- `disk-space-skill`: the count check, the fallback commands, the evidence of the verification row, and what each lookup result leads to
- `disk-space-knowledge-base`: arguments the lookup refuses

## Impact

- plugin/scripts/disk-space.sh, plugin/agents/disk-space-measure.md, plugin/skills/disk-space/SKILL.md, tests/test_agent.sh, tests/test_skill.sh, tests/test_kb.sh, README.md, CHANGELOG.md
