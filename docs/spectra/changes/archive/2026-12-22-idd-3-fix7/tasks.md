## 1. Fix

- [x] 1.1 Candidate sizes have time limits and are listed even when no temporary file can be written. Verified by tests/test_sizes.sh.
- [x] 1.2 The skill re-reads a row before running its command and asks about online-only and snapshot rows in the same message; Act only on rows the user names. Verified by tests/test_skill.sh and tests/test_rules_pinned.sh.
