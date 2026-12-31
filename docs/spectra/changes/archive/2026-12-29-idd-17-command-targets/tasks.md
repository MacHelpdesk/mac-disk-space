## 1. Fix

- [x] 1.1 Cloud-synced folders never get a cleaning command. Verified by tests/test_targets.sh.
- [x] 1.2 Where a cleaning command acts: `acts-on`. Verified by tests/test_targets.sh.
- [x] 1.3 Candidate lookup by measured path: unsafe marks and the origin `override`. Verified by tests/test_targets.sh and tests/test_kb.sh.
- [x] 1.4 Online-only is confined to verified locations that are on the candidate list. Verified by tests/test_online_only.sh.
- [x] 1.5 The skill re-reads a row before running its command and says where it acts; Things the skill asks first: snapshots without `sudo`. Verified by tests/test_skill.sh and tests/test_rules_pinned.sh.
