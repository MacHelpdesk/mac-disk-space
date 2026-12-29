#!/bin/bash
# test_targets — a cleaning command is never handed out for a cloud-synced folder, unsafe
# paths are marked in a lookup, a replaced list is not called shipped, and acts-on says
# where a command would act (MacHelpdesk/mac-disk-space#17).
set -u
cd "$(dirname "$0")/.." || exit 2
TOOL="$PWD/plugin/scripts/disk-space.sh"
TMPD="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$TMPD"' EXIT
pass=0; fail=0
ok()  { pass=$((pass+1)); }
bad() { fail=$((fail+1)); echo "FAIL: $1"; }
T='	'

export HOME="$TMPD/home"
CS="$HOME/Library/CloudStorage"
mkdir -p "$CS/Dropbox/cache" "$CS/Box-Box/c" "$HOME/Library/Mobile Documents/app/c" "$HOME/Dropbox Old/c" \
  "$HOME/.cache/uv" "$HOME/.npm" "$HOME/plain" "$HOME/Library/Caches/pip" "$HOME/Library/Caches/Homebrew" "$HOME/my cache" "$HOME/a;b" "$HOME/elsewhere"
ln -s "$CS/Dropbox/cache" "$HOME/link-to-cloud"
ln -s "$HOME/plain" "$HOME/link-to-plain"
echo x > "$CS/Dropbox/one.bin"; ln -s "$CS/Dropbox/one.bin" "$HOME/link-to-file"
export DISK_SPACE_LOCAL_CANDIDATES="$TMPD/none"
L="$TMPD/c.tsv"; export DISK_SPACE_CANDIDATES="$L"
run() { /bin/bash "$TOOL" "$@"; }
fields() { printf '%s\n' "$1" | awk -F'\t' '{ print $3 "|" $4 }'; }

# spec-example: disk-space-knowledge-base / listed paths and the command that is handed out
check_guard() { # LISTED LOOKED-UP WANT(kind|command)
  printf '%s\tcache\tdanger --all\tr\n' "$1" > "$L"
  out="$(run candidates "$2" 2>/dev/null)"
  [ "$(fields "$out")" = "$3" ] && ok || bad "candidates for $1 printed '$out', want $3"
  case "$3" in *'|') want=1 ;; *) want=0 ;; esac
  out="$(run candidates 2>/dev/null)"
  [ "$(fields "$out")" = "$3" ] && ok || bad "the whole list for $1 printed '$out', want $3"
  run validate >/dev/null 2>"$TMPD/err"; rc=$?
  [ "$rc" -eq "$want" ] && ok || bad "validate with $1 exited $rc, want $want"
  [ "$want" -eq 0 ] || { grep -qF "$1" "$TMPD/err" && ok || bad "validate did not name $1: $(cat "$TMPD/err")"; }
}
check_guard '~/plain' "$HOME/plain" 'cache|danger --all'
check_guard '~/link-to-plain' "$HOME/link-to-plain" 'cache|danger --all'
check_guard '~/Library/CloudStorage/Dropbox/cache' "$CS/Dropbox/cache" 'cloud-sync|'
check_guard '~/Library/CloudStorage/Box-Box/c' "$CS/Box-Box/c" 'cloud-sync|'
check_guard '~/Library/CloudStorage/Drop*' "$CS/Dropbox" 'cloud-sync|'
check_guard '~/library/cloudstorage/dropbox/cache' "$HOME/library/cloudstorage/dropbox/cache" 'cloud-sync|'
check_guard '~/Library/CloudStorage/not-there' "$CS/not-there" 'cloud-sync|'
check_guard '~/Library/Mobile Documents/app/c' "$HOME/Library/Mobile Documents/app/c" 'cloud-sync|'
check_guard '~/Dropbox Old/c' "$HOME/Dropbox Old/c" 'cloud-sync|'
check_guard '~/link-to-cloud' "$HOME/link-to-cloud" 'cloud-sync|'
check_guard '~/plain/../Library/CloudStorage/Dropbox/cache' "$HOME/plain/../Library/CloudStorage/Dropbox/cache" 'cloud-sync|'
check_guard '~/Library' "$HOME/Library" 'personal|'
check_guard '~' "$HOME" 'personal|'
check_guard '~/link-to-file' "$HOME/link-to-file" 'personal|'

# the row sizes prints carries no command either
printf '~/link-to-cloud\tcache\tdanger --all\tr\n' > "$L"
printf '#!/bin/bash\nprintf "30000000\\t%%s\\n" "${@: -1}"\n' > "$TMPD/du"; printf '#!/bin/bash\n:\n' > "$TMPD/dl"; chmod +x "$TMPD/du" "$TMPD/dl"
out="$(DISK_SPACE_DU="$TMPD/du" DISK_SPACE_DATALESS="$TMPD/dl" run sizes 0 2>/dev/null)"
[ "$(printf '%s\n' "$out" | cut -f2,4)" = "cloud-sync$T" ] && ok || bad "sizes printed '$out' for a cloud path with a command"

# spec-example: disk-space-knowledge-base / origins
printf '~/plain\tcache\tc\tr\n' > "$L"
[ "$(run candidates "$HOME/plain" | cut -f1)" = override ] && ok || bad "a replaced list is not marked override"
ln -s "$PWD/plugin/data/candidates.tsv" "$TMPD/same.tsv"
[ "$(DISK_SPACE_CANDIDATES="$TMPD/same.tsv" run candidates "$HOME/.npm" | cut -f1)" = shipped ] && ok || bad "the shipped file named by its path is not shipped"
[ "$(unset DISK_SPACE_CANDIDATES; run candidates "$HOME/.npm" | cut -f1)" = shipped ] && ok || bad "the default list is not shipped"

# spec-example: disk-space-knowledge-base / unsafe paths in a lookup
printf '~/a;b\tcache\tc\tr\n~/my cache\tcache\tc\tr\n' > "$L"
[ "$(run candidates "$HOME/a;b" | cut -f3)" = unsafe_cache ] && ok || bad "a path with ; is not marked in a lookup"
[ "$(run candidates "$HOME/my cache" | cut -f3)" = cache ] && ok || bad "a path with a space is marked unsafe"

# spec-example: disk-space-knowledge-base / where a command acts
B="$TMPD/bin"; mkdir -p "$B"
tool() { printf '#!/bin/bash\n[ "$*" = "%s" ] || exit 9\n%s\n' "$2" "$3" > "$B/$1"; chmod +x "$B/$1"; }
acts() { PATH="$B:/usr/bin:/bin" run acts-on "$@"; }
printf '~/.cache/uv\tcache\tuv cache prune\tr\n~/Library/Caches/pip\tcache\tpip cache purge\tr\n~/.npm\tcache\tnpm cache clean --force\tr\n~/Library/Caches/Homebrew\tcache\tbrew cleanup --prune=all\tr\n~/plain\tcache\tmystery --all\tr\n~/my cache\tdownload\t\tr\n~/a;b\tcache\tuv cache prune\tr\n' > "$L"
want_acts() { # LABEL PATH WANT-LINE WANT-RC
  out="$(acts "$2" 2>/dev/null)"; rc=$?
  [ "$out" = "$3" ] && [ "$rc" -eq "$4" ] && ok || bad "$1: printed '$out' (exit $rc), want '$3' and $4"
}
tool uv "cache dir" "echo '$HOME/.cache/uv'"
tool pip "cache dir" "echo '$HOME/Library/Caches/pip'"
tool npm "config get cache" "echo '$HOME/.npm'"
tool brew "--cache" "echo '$HOME/Library/Caches/Homebrew'"
want_acts "uv, same folder" "$HOME/.cache/uv" "same$T$HOME/.cache/uv${T}uv cache prune" 0
want_acts "pip, same folder" "$HOME/Library/Caches/pip" "same$T$HOME/Library/Caches/pip${T}pip cache purge" 0
want_acts "npm, same folder" "$HOME/.npm" "same$T$HOME/.npm${T}npm cache clean --force" 0
want_acts "brew, same folder" "$HOME/Library/Caches/Homebrew" "same$T$HOME/Library/Caches/Homebrew${T}brew cleanup --prune=all" 0
tool uv "cache dir" "echo '$HOME/.CACHE/uv'"
want_acts "the same folder in other letters" "$HOME/.cache/uv" "same$T$HOME/.CACHE/uv${T}uv cache prune" 0
tool uv "cache dir" "echo '$HOME/elsewhere'"
want_acts "another folder" "$HOME/.cache/uv" "elsewhere$T$HOME/elsewhere${T}uv cache prune" 0
tool uv "cache dir" "echo '$HOME/link-to-cloud'"
want_acts "a cloud-synced folder" "$HOME/.cache/uv" "cloud$T$HOME/link-to-cloud${T}uv cache prune" 0
for reply in "exit 1" "echo relative/path" "echo" "echo /a; echo /b" "printf '/a\\tb\\n'"; do
  tool uv "cache dir" "$reply"
  want_acts "reply: $reply" "$HOME/.cache/uv" "unknown$T${T}uv cache prune" 0
done
rm "$B/uv"
want_acts "the tool is not installed" "$HOME/.cache/uv" "unknown$T${T}uv cache prune" 0
want_acts "a command with no known query" "$HOME/plain" "unknown$T${T}mystery --all" 0
want_acts "a row without a command" "$HOME/my cache" "" 3
want_acts "an unsafe path" "$HOME/a;b" "" 3
want_acts "a path that is not listed" "$HOME/nowhere" "" 3
acts >/dev/null 2>&1; [ $? -eq 64 ] && ok || bad "acts-on without a path should exit 64"
acts "" >/dev/null 2>&1; [ $? -eq 64 ] && ok || bad "acts-on with an empty path should exit 64"
acts a b >/dev/null 2>&1; [ $? -eq 64 ] && ok || bad "acts-on with two paths should exit 64"
DISK_SPACE_CANDIDATES="$TMPD/gone" acts "$HOME/.npm" >/dev/null 2>&1; [ $? -eq 2 ] && ok || bad "acts-on with a missing list should exit 2"

# the shipped commands all have a query, or are on the short list of those without one
unset DISK_SPACE_CANDIDATES
while IFS= read -r c; do
  case "$c" in "xcrun simctl delete unavailable") continue ;; esac
  grep -qF "'$c')" "$TOOL" && ok || bad "acts-on does not know the shipped command: $c"
done < <(awk -F'\t' '!/^#/ && $3 != "" { print $3 }' plugin/data/candidates.tsv)
grep -F 'brew cleanup' plugin/data/candidates.tsv | grep -q '不在這個資料夾' && ok || bad "the Homebrew reason does not say it reaches outside the folder"

echo "test_targets: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
