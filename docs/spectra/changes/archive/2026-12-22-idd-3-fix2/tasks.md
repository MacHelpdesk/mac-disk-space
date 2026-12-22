## 1. Tests first

- [x] 1.1 tests/test_agent.sh, tests/test_skill.sh and tests/test_kb.sh carry the Examples of this change and fail against the text before it. Verified by 6, 3 and 3 failing checks before the fix.

## 2. Fix

- [x] 2.1 Candidate lookup by measured path: an empty PATH and a second argument exit 64, a path with a space is found as one argument, and an unusable temporary directory does not exit 3. Verified by tests/test_kb.sh. [after: 1.1]
- [x] 2.2 The agent report has a fixed shape: rows printed before a failure are kept and the failure is listed. Verified by tests/test_agent.sh. [after: 1.1]
- [x] 2.3 The skill checks the agent's counts against the failure list, Fallback to measuring in the main conversation runs `df -k /`, Measurement is delegated to the agent through one measuring task, Agent verification record needs all four items, and The skill re-reads a row before running its command with a closed table of lookup results. Verified by tests/test_agent.sh and tests/test_skill.sh. [after: 1.1]
- [x] 2.4 README.md and CHANGELOG.md state the runs and the changes. Verified by content review and scripts/check-privacy.sh. [after: 2.3]
