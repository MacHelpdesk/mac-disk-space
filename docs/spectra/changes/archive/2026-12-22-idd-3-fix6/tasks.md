## 1. Fix

- [x] 1.1 The skill re-reads a row before running its command and asks once with the script's own text; Act only on rows the user names. Verified by tests/test_skill.sh and tests/test_rules_pinned.sh.
- [x] 1.2 Candidate lookup by measured path exits 2 for a link without a reachable target. Verified by tests/test_kb.sh.
- [x] 1.3 The verification rows state the run of 2026-12-22 read from its transcript. Verified by tests/test_agent.sh and content review.
