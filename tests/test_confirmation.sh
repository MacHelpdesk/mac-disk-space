#!/bin/bash
# test_confirmation — both skills confirm and report the way Foresay asks (#24): every
# irreversible action takes the confirm branch, and both formats carry their fixed lines.
set -u
cd "$(dirname "$0")/.." || exit 2
pass=0; fail=0
ok()  { pass=$((pass+1)); }
bad() { fail=$((fail+1)); echo "FAIL: $1"; }
D=plugin/skills/disk-space/SKILL.md
N=plugin/skills/snapshot-clear/SKILL.md

# part FILE HEADING: the lines under a heading up to the next heading, code blocks included
part() { awk -v h="$2" 'index($0, h) == 1 { on = 1; next } on && /^##/ { exit } on { print }' "$1"; }
# block FILE HEADING: the first code block under a heading
block() { part "$1" "$2" | awk '/^```/ { if (on) exit; on = 1; next } on { print }'; }
# has TEXT WORDS LABEL
has() { printf '%s\n' "$1" | grep -qF "$2" && ok || bad "$3: missing '$2'"; }

for f in "$D" "$N"; do
  n="$(basename "$(dirname "$f")")"
  p="$(part "$f" '## 確認協定')"
  has "$p" 'Foresay' "$n protocol"
  has "$p" '| 不清楚 |' "$n protocol"
  has "$p" '| 清楚，而且可復原 |' "$n protocol"
  has "$p" '| 清楚，但不可復原 |' "$n protocol"
  has "$(awk '/^## 確認協定/ { on = 1; next } on && /^## / { exit } on' "$f")" '**沒有「請求本身就是確認」的動作。**' "$n protocol"
  r="$(block "$f" '### 回報格式')"
  for w in 已完成： 實際結果： 沒有做的： 復原方式： 要你自己確認的：; do has "$r" "$w" "$n report"; done
done

# the actions that change something, each on the confirm branch and each in 先問
a="$(part "$D" '### 會改動東西的動作：只有這四個')"
[ "$(printf '%s\n' "$a" | grep -cE '^\| [0-9]+ \|')" = 4 ] && [ "$(printf '%s\n' "$a" | grep -c '| \*\*先確認\*\* |')" = 4 ] && ok || bad "disk-space: not four actions, all confirmed"
for w in '清理指令' 'online-only' '本機快照' 'build-clear.sh delete'; do has "$a" "$w" "disk-space actions"; done
[ "$(part "$D" '### 先問' | grep -cE '^\| [0-9]+ \|')" = 4 ] && ok || bad "disk-space: 先問 and the actions table differ"

# the confirmation formats
c="$(block "$D" '### 確認格式')"
for w in 我將執行： 指令： 刪了會失去什麼： 指令來源： 重新下載或重建： 大小量不出來 影響範圍： '⚠ 收不回的部分：' 要你自己確認的： '要執行哪幾項？'; do has "$c" "$w" "disk-space confirmation"; done
c="$(block "$N" '## Step 2')"
for w in 要執行： 影響範圍： '⚠ 做了就收不回：' 要你自己確認的： '要執行嗎？'; do has "$c" "$w" "snapshot-clear confirmation"; done

# closed lists state their own counts
count() { # FILE HEADING WANT
  grep -q "^$2" "$1" && [ "$(part "$1" "$2" | grep -cE '^\| [0-9]+ \|')" = "$3" ] && ok || bad "$1: '$2' does not have $3 rows"
}
count "$D" '### 什麼時候要先釐清：只有這三種' 3
count "$D" '### 殘餘：固定五項，加上使用者說過的' 5
# the three groups of build folders are agreed to one by one, and only the script deletes
has "$(part "$D" '### 先問')" '分開同意，不合併成一項' "disk-space build folders"
has "$(part "$D" '### 不做')" '自己不下 `rm`' "disk-space never"
# every reason the script prints for leaving a folder alone is explained in the skill
for w in $(grep -oE 'WHY=[a-z-]+' plugin/scripts/build-clear.sh | cut -d= -f2 | sort -u); do has "$(part "$D" '### 編譯產物')" "\`$w\`" "disk-space held reasons"; done
has "$(part "$D" '### 殘餘')" '都逐條加上去' "disk-space residue"
has "$(part "$D" '### 執行前問一次')" '和剛才列出的完全相同才執行' "disk-space re-check before running"
for f in "$D" "$N"; do grep -qF '開了視窗就返回，那時還沒刪' "$f" && ok || bad "$f: does not wait for the Terminal window"; done
has "$(part "$N" '## 確認協定')" '只能全部刪' "snapshot-clear clarification"
has "$(part "$D" '### 殘餘')" '不能因為腳本查過了就省略或寫「無」' "disk-space residue"
has "$(part "$D" '### 復原方式')" '無法還原' "disk-space undo"
has "$(part "$D" '### 執行前問一次')" '用〈確認格式〉' "disk-space Step 3"

echo "test_confirmation: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
