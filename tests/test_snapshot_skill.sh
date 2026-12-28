#!/bin/bash
# test_snapshot_skill — static checks on plugin/skills/snapshot-clear/SKILL.md: deleting is
# asked first, only one deleting command appears, and what was not tried is marked so.
set -u
cd "$(dirname "$0")/.." || exit 2
S=plugin/skills/snapshot-clear/SKILL.md
pass=0; fail=0
ok()  { pass=$((pass+1)); }
bad() { fail=$((fail+1)); echo "FAIL: $1"; }
[ -f "$S" ] || { echo "FAIL: $S does not exist"; exit 1; }

# part HEADING: the lines under a "### " heading up to the next heading
part() { awk -v h="$1" 'index($0, h) == 1 { on = 1; next } on && /^##/ { exit } on { print }' "$S"; }
rows() { part "$1" | grep -cE '^\| [0-9]+ \|'; }

grep -qx 'name: snapshot-clear' "$S" && ok || bad "name is not snapshot-clear"
for w in 本機快照 容量上限 時光機 disk-space; do
  sed -n 's/^description: //p' "$S" | grep -qF "$w" && ok || bad "description does not mention $w"
done

# the headings state how many rows their tables have
grep -q '^### 直接做，做完回報：只有這三件' "$S" && [ "$(rows '### 直接做')" = 3 ] && ok || bad "直接做 is not three rows"
grep -q '^### 先問，使用者在這次對話同意才做：只有這一件' "$S" && [ "$(rows '### 先問')" = 1 ] && ok || bad "先問 is not one row"
grep -q '^### 只說明步驟，由使用者自己做：只有這三件' "$S" && [ "$(rows '### 只說明步驟')" = 3 ] && ok || bad "只說明步驟 is not three rows"
grep -q '^### 不做：只有這五件' "$S" && [ "$(part '### 不做' | grep -c '^- 不')" = 5 ] && ok || bad "不做 is not five items"

# deleting is in the asked-first table and nowhere among the things done directly
part '### 先問' | grep -qF 'tmutil deletelocalsnapshots /' && ok || bad "deleting snapshots is not asked first"
part '### 直接做' | grep -qE 'deletelocalsnapshots|thinlocalsnapshots' && bad "a deleting command is done directly" || ok
part '### 先問' | grep -qF '救不回來' && ok || bad "asking does not say what is lost"

# commands in code blocks: the only ones that change anything delete all local snapshots
blocks="$(awk '/^ *```/ { on = !on; next } on { print }' "$S")"
printf '%s\n' "$blocks" | grep -qx 'tmutil deletelocalsnapshots /' && ok || bad "no command without sudo"
printf '%s\n' "$blocks" | grep -oE 'tmutil [a-z]+' | sort -u | grep -vxE 'tmutil (deletelocalsnapshots|listlocalsnapshotdates|status)' | grep -q . && bad "a code block runs another tmutil verb" || ok
printf '%s\n' "$blocks" | grep -qE 'sudo -S|rm ' && bad "a code block uses sudo -S or rm" || ok

# there is no size limit to set, and the untried ways are marked
grep -qF '沒有容量上限可以設' "$S" && ok || bad "does not say there is no size limit"
for w in thinlocalsnapshots '只刪某一個日期'; do
  awk '/^## 驗證到哪裡/ { on = 1 } on' "$S" | grep -F "$w" | grep -qF 未驗證 && ok || bad "$w is not marked 未驗證"
done

echo "test_snapshot_skill: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
