#!/bin/bash
# test_agent — static checks on the disk-space-measure subagent definition and on the
# parts of SKILL.md and README.md that depend on it. What the agent actually runs can
# only be confirmed by reading its transcript on a real Mac.
set -u
cd "$(dirname "$0")/.." || exit 2
A=plugin/agents/disk-space-measure.md
S=plugin/skills/disk-space/SKILL.md
TOOL=plugin/scripts/disk-space.sh
pass=0; fail=0
ok()  { pass=$((pass+1)); }
bad() { fail=$((fail+1)); echo "FAIL: $1"; }

if [ ! -f "$A" ]; then
  echo "FAIL: $A does not exist"
  echo "test_agent: 0 passed, 1 failed"
  exit 1
fi

# frontmatter: the lines between the first two "---" lines
fm="$(awk '/^---$/ { n++; next } n == 1 { print }' "$A")"
field() { printf '%s\n' "$fm" | awk -v k="$1" 'index($0, k ":") == 1 { sub(/^[^:]*:[ ]*/, ""); print; exit }'; }

# spec-example: disk-space-agent / frontmatter of the shipped agent
[ "$(field name)" = "disk-space-measure" ] && ok || bad "name is '$(field name)'"
[ "$(field model)" = "sonnet" ] && ok || bad "model is '$(field model)'"
tools="$(field tools | tr -d ' ' | tr ',' '\n' | sort | tr '\n' ' ')"
[ "$tools" = "Bash Read " ] && ok || bad "tools are '$tools', want exactly Bash and Read"
for k in hooks mcpServers permissionMode; do
  [ -z "$(field "$k")" ] && ! printf '%s\n' "$fm" | grep -q "^$k:" && ok || bad "frontmatter declares $k"
done
field description | grep -q 'disk-space' && ok || bad "description does not name the disk-space skill"

# section HEADING FILE: the lines under a "## " heading up to the next "## " heading
section() { awk -v h="$1" 'index($0, h) == 1 { on = 1; next } on && /^## / { exit } on { print }' "$2"; }
# subcommands FILE-SECTION-TEXT: the set of disk-space.sh subcommands named in it
subcommands() { grep -o 'disk-space\.sh [a-z][a-z-]*' | awk '{ print $2 }' | sort -u | tr '\n' ' '; }

# spec-example: disk-space-agent / subcommands named in the agent definition
agent_cmds="$(section '## 只跑這五個指令' "$A" | subcommands)"
[ "$agent_cmds" = "match probe show sizes " ] && ok || bad "agent lists '$agent_cmds', want match probe show sizes"
for c in $agent_cmds; do
  grep -q "^  $c)" "$TOOL" && ok || bad "subcommand $c is not in $TOOL"
done
section '## 只跑這五個指令' "$A" | grep -q 'df -k /' && ok || bad "agent's list has no df -k /"
rows="$(section '## 只跑這五個指令' "$A" | grep -c '^| [0-9][0-9]* |')"
[ "$rows" = 5 ] && ok || bad "agent's command table has $rows rows, want 5"
for c in online-only candidates list validate; do
  case " $agent_cmds " in *" $c "*) bad "agent's list contains $c";; *) ok;; esac
done

# the script ships without the execute bit, so both callers must go through /bin/bash,
# and the agent must not chain commands or diagnose a failure with unlisted commands
grep -qF '/bin/bash <完整路徑> <子命令>' "$A" && ok || bad "agent does not say to run the script through /bin/bash"
grep -qF '/bin/bash <完整路徑> <子命令>' "$S" && ok || bad "skill does not say to run the script through /bin/bash"
section '## 只跑這五個指令' "$A" | grep -q '只放一個指令' && ok || bad "agent may chain commands"
section '## 只跑這五個指令' "$A" | grep -q '不要診斷' && ok || bad "agent has no rule for a failed command"

# outside_fences FILE: the lines of FILE that are not inside a ``` code block
outside_fences() { awk '/^[[:space:]]*```/ { f = !f; next } !f { print }' "$1"; }
# heading_line HEADING: the line number of a "### " heading in the agent definition
heading_line() { grep -n "^### $1\$" "$A" | head -n 1 | cut -d: -f1; }

# spec-example: disk-space-agent / counts line for three rows
# spec-example: disk-space-agent / counts line when sizes fails
order=""
for h in Signals 'Matched entries' Candidates 'Failed commands' 核對數字; do
  order="$order $(heading_line "$h")"
done
set -- $order
[ "$#" -eq 5 ] && [ "$1" -lt "$2" ] && [ "$2" -lt "$3" ] && [ "$3" -lt "$4" ] && [ "$4" -lt "$5" ] && ok || bad "report sections missing or out of order:$order"
form='sizes_rows=<n> table_rows=<n> not_measured=<n> matched=<n> failed=<n>'
outside_fences "$A" | grep -qF "$form" && ok || bad "counts-line form is missing or only inside a code block"
# every counts line written in the definition, with numbers: exactly the two worked lines
worked="$(grep -o 'sizes_rows=[0-9][0-9]* table_rows=[0-9][0-9]* not_measured=[0-9][0-9]* matched=[0-9][0-9]*[^`]*' "$A" | sort -u | tr '\n' '|')"
want='sizes_rows=0 table_rows=0 not_measured=0 matched=1 failed=1|sizes_rows=3 table_rows=3 not_measured=1 matched=2 failed=0|'
[ "$worked" = "$want" ] && ok || bad "worked counts lines are '$worked', want '$want'"
grep -qF '不算表頭與分隔列' "$A" && ok || bad "row-count rule does not exclude the header and separator lines"
fc="$(awk '/^### Failed commands$/ { on = 1; next } on && /^### / { exit } on { print }' "$A")"
printf '%s\n' "$fc" | grep -qF '`none`' && ok || bad "Failed commands does not say what to write when nothing failed"
printf '%s\n' "$fc" | grep -qF '結束碼 3' && ok || bad "Failed commands does not exempt match exiting 3"

# spec-example: disk-space-agent / columns of the agent's table
cand_header="$(awk '/^### Candidates$/ { on = 1; next } on && /^### / { exit } on && /^\| #/ { print; exit }' "$A")"
[ "$cand_header" = '| # | 位置 | 大小（GB） | 種類 | 是什麼、刪了會失去什麼 | 清理指令 | 來源 | 僅線上（GB） | 可釋放量 |' ] && ok || bad "Candidates header is '$cand_header'"
rule="$(awk '/^### Candidates$/ { on = 1; next } on && /^### / { exit } on' "$A" | grep '^- 「可釋放量」')"
printf '%s\n' "$rule" | grep -qF '`cloud-sync` 的列寫「改成僅線上才拿得回本機那一份」' && printf '%s\n' "$rule" | grep -qF '其他列一律寫「無法估計（清了才知道）」' && ok || bad "freeable-amount rule is not the two closed texts: $rule"

# the agent never acts and never asks
no="$(section '## 不做' "$A")"
for phrase in '不清理' '不改任何設定' '不寫任何檔案' '不決定' '拒絕'; do
  printf '%s\n' "$no" | grep -q "$phrase" && ok || bad "prohibitions do not say: $phrase"
done

# spec-example: disk-space-skill / rows of the table of things done directly
direct="$(awk 'index($0, "### 直接做") == 1 { on = 1; next } on && /^### / { exit } on && /^\| [0-9]+ \|/ { print }' "$S")"
[ "$(printf '%s\n' "$direct" | grep -c .)" = 5 ] && ok || bad "table of things done directly does not have 5 rows"
printf '%s\n' "$direct" | sed -n 3p | grep -qF 'mac-disk-space:disk-space-measure' && ok || bad "row 3 of things done directly is not the dispatch"
grep -q '^### 直接做.*只有這五件' "$S" && ok || bad "heading of things done directly does not say five"

# the measuring step names the agent and the task list has one measuring task
section '## Step 1' "$S" | grep -qF 'mac-disk-space:disk-space-measure' && ok || bad "Step 1 does not name the agent"
tasks="$(section '## Step 0' "$S" | grep -c '^| [0-9][0-9]* |')"
[ "$tasks" = 4 ] && ok || bad "task table has $tasks rows, want 4"

# spec-example: disk-space-skill / count comparison
# each row: counts line | failed | sizes_rows | rows counted | what to do, compared cell by cell
cmp="$(awk 'index($0, "### 核對列數") == 1 { on = 1; next } on && /^##/ { exit } on && /^\| / && !/^\| *-/ { print }' "$S" | sed 1d \
  | awk -F'|' '{ for (i = 2; i < NF; i++) { gsub(/^ +| +$/, "", $i) } r = $NF; sub(/.*，/, "", $(NF-1)); print $2 "|" $3 "|" $4 "|" $5 "|" $(NF-1) }')"
want_cmp='有|0|大於 0|等於 `sizes_rows`|繼續 Step 2
沒有|任何值|任何值|任何值|退回自己量
有|不是 0|任何值|任何值|退回自己量
有|0|0|任何值|退回自己量
有|0|大於 0|不等於 `sizes_rows`|退回自己量'
[ "$cmp" = "$want_cmp" ] && ok || bad "count check table differs from the Example:
$cmp"

# spec-example: disk-space-skill / fallback and agent command lists agree
# commands with their arguments: `sizes` and `sizes 5` are different commands
with_args() { grep -o 'disk-space\.sh [a-z][a-z-]*\( [0-9][0-9]*\| <id>\)\{0,1\}' | sort -u | tr '\n' '|'; }
agent_full="$(section '## 只跑這五個指令' "$A" | with_args)"
fb="$(awk 'index($0, "### 退回自己量") == 1 { on = 1; next } on && /^## / { exit } on { print }' "$S")"
fb_full="$(printf '%s\n' "$fb" | with_args)"
[ "$agent_full" = 'disk-space.sh match|disk-space.sh probe|disk-space.sh show <id>|disk-space.sh sizes 5|' ] && ok || bad "agent lists '$agent_full'"
[ "$fb_full" = "$agent_full" ] && ok || bad "fallback lists '$fb_full', agent lists '$agent_full'"
[ "$(printf '%s\n' "$fb" | grep -c '^| [0-9][0-9]* |')" = 4 ] && ok || bad "fallback does not list exactly four cases"
grep -q '^### 退回自己量.*只有這四種' "$S" && ok || bad "fallback heading does not say four"
printf '%s\n' "$fb" | grep '^| 2 |' | grep -qF '找不到 `mac-disk-space:disk-space-measure`' && ok || bad "fallback case 2 does not name the missing agent type"

# spec-example: disk-space-skill / status follows the four items
for f in README.md "$S"; do
  row="$(section '## 驗證到哪裡' "$f" | grep -F 'disk-space-measure' | grep '^|' | head -n 1)"
  status="$(printf '%s\n' "$row" | awk -F'|' '{ s = $3; sub(/^ +/, "", s); print s }')"
  case "$row" in
    *沒有量到*) case "$status" in 未驗證*) ok;; *) bad "$f: agent row holds 沒有量到 but its status is '${status%%：*}'";; esac ;;
    '') bad "$f has no verification row for the agent" ;;
    *) case "$status" in 已實測*) ok;; *) bad "$f: agent row records all four items but is not 已實測";; esac ;;
  esac
done

# the README verification table has a row for the agent with a stated status
row="$(section '## 驗證到哪裡' README.md | grep -F 'disk-space-measure' | grep '^|' | head -n 1)"
case "$row" in *已實測*|*未驗證*) ok;; *) bad "README has no verification row for the agent";; esac

echo "test_agent: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
