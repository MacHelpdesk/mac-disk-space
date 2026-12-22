## 1. Fix

- [x] 1.1 Candidate lookup by measured path exits 2 for a list it could not read and needs no temporary directory. Verified by tests/test_kb.sh.
- [x] 1.2 The skill checks the agent's counts, Act only on rows the user names, and The skill re-reads a row before running its command cover every input of their tables. Verified by tests/test_skill.sh and tests/test_agent.sh.
- [x] 1.3 The rule sections are compared whole, so a sentence reversed or added fails. Verified by tests/test_rules_pinned.sh. [after: 1.2]
