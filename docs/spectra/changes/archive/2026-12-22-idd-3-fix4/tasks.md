## 1. Fix

- [x] 1.1 Candidate sizes have time limits and exit 2 for an unread list; Candidate lookup by measured path exits 2 for a list that cannot be opened. Verified by tests/test_sizes.sh and tests/test_kb.sh.
- [x] 1.2 The skill checks the agent's counts, Act only on rows the user names, and The skill re-reads a row before running its command. Verified by tests/test_agent.sh, tests/test_skill.sh and tests/test_rules_pinned.sh, which now pins Step 2 too.
- [x] 1.3 The agent runs a closed list of read-only commands and The agent never acts and never asks name the script's own temporary files. Verified by content review.
