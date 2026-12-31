## 1. Fix

- [x] 1.1 One row per wildcard; Candidate sizes have time limits; Unsafe paths are escaped. Verified by tests/test_sizes.sh.
- [x] 1.2 The agent report has a fixed shape: the number of matches. Verified by tests/test_agent.sh.
- [x] 1.3 One row per candidate; A merged row is opened before anything in it is handled. Verified by tests/test_skill.sh and tests/test_rules_pinned.sh.
