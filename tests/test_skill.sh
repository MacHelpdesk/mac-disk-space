#!/bin/bash
# test_skill — static checks that keep SKILL.md, the knowledge base, the candidate list
# and the script's defaults from drifting apart.
set -u
cd "$(dirname "$0")/.." || exit 2
S=plugin/skills/disk-space/SKILL.md
pass=0; fail=0
ok()  { pass=$((pass+1)); }
bad() { fail=$((fail+1)); echo "FAIL: $1"; }

# table_rows HEADING: number of numbered rows ("| <n> |") in the table under HEADING
table_rows() {
  awk -v h="$1" 'index($0, h) == 1 { on = 1; next } on && /^### / { exit } on && /^\| [0-9]+ \|/ { n++ } END { print n + 0 }' "$S"
}
# heading_count PREFIX: the number written in the heading ("只有這四件" -> 4)
heading_count() {
  case "$(grep -m1 "^$1" "$S")" in *只有這一件*) echo 1;; *只有這二件*|*只有這兩件*) echo 2;; *只有這三件*) echo 3;; *只有這四件*) echo 4;; *只有這五件*) echo 5;; *只有這六件*) echo 6;; *) echo "?";; esac
}

for h in "### 直接做" "### 先問" "### 只說明步驟"; do
  rows="$(table_rows "$h")"; want="$(heading_count "$h")"
  [ "$rows" = "$want" ] && ok || bad "$h: heading says $want, table has $rows rows"
done

# the never list in SKILL.md and in problems.json have the same number of items
never_kb="$(plutil -extract never raw -o - plugin/data/problems.json 2>/dev/null)"
never_skill="$(awk '/^### 不做/ { on = 1; next } on && /^## / { exit } on && /^- 不/ { n++ } END { print n + 0 }' "$S")"
[ "$never_kb" = "$never_skill" ] && ok || bad "never list: problems.json has $never_kb, SKILL.md has $never_skill"
grep -q "一共${never_kb}項\|一共五項" "$S" && ok || bad "SKILL.md does not state the never count"

# the default time limits are the ones the spec names
grep -qF 'LOCATION_LIMIT="${DISK_SPACE_LOCATION_LIMIT:-60}"' plugin/scripts/disk-space.sh && ok || bad "default location limit is not 60"
grep -qF 'RUN_LIMIT="${DISK_SPACE_RUN_LIMIT:-300}"' plugin/scripts/disk-space.sh && ok || bad "default run limit is not 300"

# cloud-synced folders are listed per service, so each row maps to one boundary table
awk -F'\t' '$1 == "~/Library/CloudStorage"' plugin/data/candidates.tsv | grep -q . && bad "CloudStorage is listed as one row" || ok
awk -F'\t' '$2 == "cloud-sync" && $1 ~ /Dropbox/' plugin/data/candidates.tsv | grep -q . && ok || bad "no Dropbox row"

# every kind that can lack a command has a row in the boundary tables for that case
grep -q '指令欄是空的列' "$S" && ok || bad "no rule for cache/download/build rows without a command"

# section HEADING: the lines under a "## " heading up to the next "## " heading
section() { awk -v h="$1" 'index($0, h) == 1 { on = 1; next } on && /^## / { exit } on { print }' "$S"; }
# row_cell2 HEADING N: numbered row N of the table under a "### " heading
row_cell2() { awk -v h="$1" -v n="$2" 'index($0, h) == 1 { on = 1; next } on && /^### / { exit } on && index($0, "| " n " |") == 1 { print; exit }' "$S"; }

# spec-example: disk-space-skill / columns of the per-row table
header="$(section '## Step 2' | grep '^| #' | head -n 1)"
[ "$header" = '| # | 位置 | 大小 | 是什麼、刪了會失去什麼 | 清理方式 | 能拿回多少 |' ] && ok || bad "Step 2 table header is '$header'"
section '## Step 2' | grep -qF '先講「清單只決定要量哪裡，不決定可以刪」' && ok || bad "Step 2 does not say the list decides where to measure first"

# spec-example: disk-space-skill / steps for one named row
steps="$(section '## Step 3' | sed '/^### /,$d' | grep '^[0-9]\. ')"
[ "$(printf '%s\n' "$steps" | grep -c .)" = 3 ] && ok || bad "Step 3 does not have exactly three steps"
printf '%s\n' "$steps" | sed -n 1p | grep -q '^1\. `df -k /`' && ok || bad "Step 3 step 1 is not df -k /"
want2='2. 做那一列的動作。判定表上有清理指令的列，只執行下面〈執行前問一次〉裡使用者同意的那個指令。沒有清理指令的列分兩種：標「先問」的（改成僅線上、刪除本機快照、刪除編譯產物），也在〈執行前問一次〉裡一起問，同意了才做；標「由你自己」的，只說明步驟與會失去什麼，不動手，也不用跑第 1、3 步的 `df`。'
[ "$(printf '%s\n' "$steps" | sed -n 2p)" = "$want2" ] && ok || bad "Step 3 step 2 is not: $want2"
section '## Step 3' | grep -qF '整個路徑放在一對單引號裡，當成一個參數' && ok || bad "Step 3 does not say to pass the path as one argument"

# spec-example: disk-space-skill / what a lookup result leads to
lk="$(awk 'index($0, "### 執行前問一次") == 1 { on = 1; next } on && /^##/ { exit } on && /^\| / && !/^\| *-/ { print }' "$S" | sed 1d | awk -F'|' '{ for (i = 2; i < NF; i++) gsub(/^ +| +$/, "", $i); print $2 "|" $3 "|" $4 }')"
want_lk='0|恰好一行可執行|列出那一行
0|不只一行可執行|每一行可執行的都列出，請使用者選一個，或都不執行
0|有印出，但沒有一行可執行|不執行任何指令，照印出的種類套界線表說明
0|沒有|查找失敗，不執行任何指令，跟使用者說查找沒有回傳任何一行
3|沒有|這一列不在候選清單裡，不執行任何指令，跟使用者說
其他|任何內容|查找失敗，不執行任何指令，把錯誤訊息給使用者看'
[ "$lk" = "$want_lk" ] && ok || bad "lookup result table differs from the Example:
$lk"
printf '%s\n' "$steps" | sed -n 3p | grep -q '^3\. `df -k /`' && ok || bad "Step 3 step 3 is not df -k /"

# spec-example: disk-space-skill / what an acts-on status leads to
ao="$(awk 'index($0, "#### 指令會動到哪裡") == 1 { on = 1; next } on && /^##/ { exit } on && /^\| / && !/^\| *-/ { print }' "$S" | sed 1d | awk -F'|' '{ gsub(/^ +| +$/, "", $2); print $2 }' | tr '\n' ',')"
[ "$ao" = '`same`,`elsewhere`,`cloud`,`unknown`,結束碼不是 0，或沒有印出那個指令的行,' ] && ok || bad "acts-on table rows are: $ao"
grep -F '| `cloud` |' "$S" | grep -qF '不執行這個指令' && ok || bad "the cloud status does not say to run nothing"
section '## 行為界線' | grep -n '' | awk -F: '/tmutil deletelocalsnapshots \/$/ { a = $1 } /sudo tmutil/ { b = $1 } END { exit !(a && b && a < b) }' && ok || bad "snapshots are not deleted without sudo first"

# spec-example: disk-space-skill / what the detail of a merged row leads to
mg="$(awk 'index($0, "### 合併的列") == 1 { on = 1; next } on && /^##/ { exit } on' "$S")"
got="$(printf '%s\n' "$mg" | awk '/^\| / && !/^\| *-/' | sed 1d | awk -F'|' '{ gsub(/^ +| +$/, "", $2); gsub(/^ +| +$/, "", $3); print $2 "|" $3 }' | tr '\n' ',')"
[ "$got" = '0|有,0|沒有,2|任何內容,3|沒有,其他|任何內容,' ] && ok || bad "merged-row table is: $got"
printf '%s\n' "$mg" | grep -qxF "disk-space.sh sizes 1 '<萬用字元>'" && ok || bad "the detail command is missing"
printf '%s\n' "$mg" | grep -qF '這種列不進 Step 3' && ok || bad "a merged row may enter Step 3"
# unsafe rows are decided before merged ones, so an unsafe pattern is never put in a command
section '## Step 2' | grep -n '^  - ' | awk -F: '/`unsafe_` 開頭/ { a = $1 } /資料夾數有數字/ { b = $1 } END { exit !(a && b && a < b) }' && ok || bad "the unsafe rule does not come before the merged rule"

# spec-example: disk-space-skill / rows of the table of things asked first
[ "$(table_rows "### 先問")" = 4 ] && ok || bad "table of things asked first does not have 4 rows"
row_cell2 "### 先問" 1 | grep -qF '`disk-space.sh candidates <路徑>`' && ok || bad "asked-first row 1 does not take the command from disk-space.sh candidates"
row_cell2 "### 先問" 1 | grep -qF '`cache`、`download`、`build`' && ok || bad "asked-first row 1 does not name the three kinds"
row_cell2 "### 先問" 2 | grep -qF 'disk-space.sh online-only <路徑>' && ok || bad "asked-first row 2 is not online-only"
row_cell2 "### 先問" 3 | grep -qF '刪除時光機本機快照' && ok || bad "asked-first row 3 is not deleting local snapshots"

# spec-example: disk-space-skill / rows of the table of things left to the user
[ "$(table_rows "### 只說明步驟")" = 5 ] && ok || bad "table of things left to the user does not have 5 rows"
row_cell2 "### 只說明步驟" 1 | grep -qF '`personal`' && ok || bad "left-to-user row 1 does not name personal rows"
row_cell2 "### 只說明步驟" 2 | grep -qF '指令欄是空的列' && ok || bad "left-to-user row 2 is not rows without a command"
row_cell2 "### 只說明步驟" 3 | grep -qF '關掉程式' && ok || bad "left-to-user row 3 is not quitting programs"
row_cell2 "### 只說明步驟" 4 | grep -qF 'OneDrive、Google Drive' && ok || bad "left-to-user row 4 is not the unverified services"
row_cell2 "### 只說明步驟" 5 | grep -qF '`system`' && ok || bad "left-to-user row 5 is not system rows"

# spec-example: disk-space-skill / the never list agrees with the knowledge base
[ "$never_kb" = 5 ] && [ "$never_skill" = 5 ] && ok || bad "never list: problems.json has $never_kb, SKILL.md has $never_skill, want 5"
grep -q '一共五項' "$S" && ok || bad "SKILL.md does not state 一共五項"

echo "test_skill: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
