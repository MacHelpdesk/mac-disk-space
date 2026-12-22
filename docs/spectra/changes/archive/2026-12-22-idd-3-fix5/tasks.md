## 1. Fix

- [x] 1.1 Candidate sizes have time limits and exit 2 when the list cannot be written; Candidate lookup by measured path exits 2 behind an unsearchable folder. Verified by tests/test_sizes.sh and tests/test_kb.sh.
- [x] 1.2 The skill checks the agent's counts, Act only on rows the user names, and The skill re-reads a row before running its command, now including the reason. Verified by tests/test_agent.sh, tests/test_skill.sh and tests/test_rules_pinned.sh.
