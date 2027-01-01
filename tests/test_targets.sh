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
# .. is taken from where a link leads, as the system does, not from how the path is written
mkdir -p "$CS/Dropbox/sub" "$HOME/cache"; ln -s "$CS/Dropbox/sub" "$HOME/jump"
check_guard '~/jump/../cache' "$HOME/jump/../cache" 'cloud-sync|'
# a folder that does not exist yet, below a link into a cloud-synced folder
check_guard '~/jump/not-created/x' "$HOME/jump/not-created/x" 'cloud-sync|'
check_guard '~/plain/not-created' "$HOME/plain/not-created" 'cache|danger --all'
ln -s "$HOME/gone" "$HOME/dangling"
check_guard '~/dangling' "$HOME/dangling" 'personal|'
check_guard '~/dangling/x' "$HOME/dangling/x" 'personal|'
check_guard '~/nope/../plain' "$HOME/nope/../plain" 'personal|'
# older clients' folders in any letter case; a plain file with such a name is not one
mkdir -p "$HOME/onedrive work/c"; echo n > "$HOME/Dropbox-notes.txt"
check_guard '~/onedrive work/c' "$HOME/onedrive work/c" 'cloud-sync|'
check_guard '~/Dropbox-notes.txt' "$HOME/Dropbox-notes.txt" 'cache|danger --all'
# a cloud-synced folder whose name holds a newline
NL="$HOME/Dropbox A
B"; mkdir -p "$NL/c"; ln -s "$NL/c" "$HOME/nl-alias"
check_guard '~/nl-alias' "$HOME/nl-alias" 'cloud-sync|'
# the same folder under the other name macOS gives its data volume
FL="/System/Volumes/Data$CS/Dropbox/cache"
if [ "$FL" -ef "$CS/Dropbox/cache" ]; then
  check_guard "$FL" "$FL" 'cloud-sync|'
  check_guard "/System/Volumes/Data$HOME/Library" "/System/Volumes/Data$HOME/Library" 'personal|'
  check_guard "/System/Volumes/Data$HOME/Library/CloudStorage/new" "/System/Volumes/Data$HOME/Library/CloudStorage/new" 'cloud-sync|'
else
  echo "note: no second name for this folder here, the data-volume cases did not run"
fi
# a root that is a link to a folder whose name ends in a newline
D="$TMPD/synced
"; mkdir -p "$D/cache"; ln -s "$D" "$HOME/Dropbox"; ln -s "$D/cache" "$HOME/tail-alias"
check_guard '~/tail-alias' "$HOME/tail-alias" 'cloud-sync|'
rm "$HOME/Dropbox"
# a relative path named - is a folder, not "the previous folder"
mkdir -p "$CS/Dropbox/-"; printf -- '-\tcache\tc\tr\n' > "$L"
out="$(cd "$CS/Dropbox" && OLDPWD="$HOME/plain" run candidates -)"
[ "$(fields "$out")" = 'cloud-sync|' ] && ok || bad "a folder named - inside Dropbox printed '$out'"
# a line without a command has the same kind in the listing as in a lookup
printf '~/Library/CloudStorage/Dropbox\tcache\t\tr\n' > "$L"
[ "$(fields "$(run candidates)")" = 'cloud-sync|' ] && ok || bad "the listing keeps the kind cache for a cloud folder without a command"
run validate >/dev/null 2>&1 && ok || bad "validate rejects a cloud line that has no command"

# only * is a pattern: other characters of a listed path, or of the home folder, are literal
mkdir -p "$HOME/a[b]" "$HOME/ab"
printf '~/a[b]\tcache\tc\tr\n' > "$L"
[ -n "$(run candidates "$HOME/a[b]")" ] && ok || bad "a listed path with brackets is not found"
[ -z "$(run candidates "$HOME/ab")" ] && ok || bad "a listed path with brackets matched another folder"
mkdir -p "$TMPD/h[x]/keep-1" "$TMPD/hx/keep-1"
printf '~/keep-*\tcache\tc\tr\n' > "$L"
[ -n "$(HOME="$TMPD/h[x]" run candidates "$TMPD/h[x]/keep-1")" ] && ok || bad "a home folder with brackets breaks a * line"
[ -z "$(HOME="$TMPD/h[x]" run candidates "$TMPD/hx/keep-1")" ] && ok || bad "a home folder with brackets matched another home"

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
for reply in "exit 1" "echo relative/path" "echo" "echo /a; echo /b" "printf '/a\\tb\\n'" "printf '/a\\n\\n'" "echo '$HOME/dangling'"; do
  tool uv "cache dir" "$reply"
  want_acts "reply: $reply" "$HOME/.cache/uv" "unknown$T${T}uv cache prune" 0
done
tool uv "cache dir" "printf '%s' '$HOME/.cache/uv'"
want_acts "an answer without a newline" "$HOME/.cache/uv" "same$T$HOME/.cache/uv${T}uv cache prune" 0
sed 's/uv cache prune/uv  cache prune /' "$L" > "$TMPD/spaces.tsv"
out="$(DISK_SPACE_CANDIDATES="$TMPD/spaces.tsv" acts "$HOME/.cache/uv" | cut -f1)"
[ "$out" = same ] && ok || bad "a command with extra spaces is not recognised: '$out'"
rm "$B/uv"
want_acts "the tool is not installed" "$HOME/.cache/uv" "unknown$T${T}uv cache prune" 0
want_acts "a command with no known query" "$HOME/plain" "unknown$T${T}mystery --all" 0
want_acts "a row without a command" "$HOME/my cache" "" 3
want_acts "an unsafe path" "$HOME/a;b" "" 3
want_acts "a path that is not listed" "$HOME/nowhere" "" 3
acts >/dev/null 2>&1; [ $? -eq 64 ] && ok || bad "acts-on without a path should exit 64"
acts "" >/dev/null 2>&1; [ $? -eq 64 ] && ok || bad "acts-on with an empty path should exit 64"
acts a b >/dev/null 2>&1; [ $? -eq 64 ] && ok || bad "acts-on with two paths should exit 64"
# Apple container names its data folder inside a JSON answer; the containers are one folder in it
CR="$HOME/Library/Application Support/com.apple.container"; mkdir -p "$CR/containers" "$HOME/moved/containers"
printf '~/Library/Application Support/com.apple.container/containers\tbuild\tcontainer prune\tr\n' > "$TMPD/cont.tsv"
want_cont() { # LABEL REPLY WANT-LINE
  tool container "system status --format json" "$2"
  out="$(DISK_SPACE_CANDIDATES="$TMPD/cont.tsv" acts "$CR/containers" 2>/dev/null)"; rc=$?
  [ "$out" = "$3" ] && [ "$rc" -eq 0 ] && ok || bad "container, $1: printed '$out' (exit $rc), want '$3' and 0"
}
json() { printf "echo '{\"paths\":{\"appRoot\":\"%s\"},\"status\":\"running\"}'" "$1"; }
want_cont "same folder" "$(json "$CR/")" "same$T$CR/containers${T}container prune"
want_cont "same folder, no slash at the end" "$(json "$CR")" "same$T$CR/containers${T}container prune"
want_cont "moved" "$(json "$HOME/moved/")" "elsewhere$T$HOME/moved/containers${T}container prune"
want_cont "in the cloud" "$(json "$HOME/Library/CloudStorage/Dropbox/c/")" "cloud$T$HOME/Library/CloudStorage/Dropbox/c/containers${T}container prune"
for reply in "exit 1" "echo" "echo not json" "echo '{}'" "echo '{\"paths\":{}}'" "$(json "")" "$(json relative)" "$(json '/a\nb')" "$(json '/a\n')"; do
  want_cont "reply $reply" "$reply" "unknown$T${T}container prune"
done
rm "$B/container"
out="$(DISK_SPACE_CANDIDATES="$TMPD/cont.tsv" acts "$CR/containers" 2>/dev/null)"; [ "$out" = "unknown$T${T}container prune" ] && ok || bad "container not installed: '$out'"
TMPDIR="$TMPD/none" acts "" >/dev/null 2>&1; [ $? -eq 64 ] && ok || bad "acts-on without a temporary folder and an empty path should exit 64"
TMPDIR="$TMPD/none" acts "$HOME/nowhere" >/dev/null 2>&1; [ $? -eq 3 ] && ok || bad "acts-on without a temporary folder and an unlisted path should exit 3"
DISK_SPACE_CANDIDATES="$TMPD/gone" acts "$HOME/.npm" >/dev/null 2>&1; [ $? -eq 2 ] && ok || bad "acts-on with a missing list should exit 2"

# the shipped commands all have a query, or are on the short list of those without one
unset DISK_SPACE_CANDIDATES
while IFS= read -r c; do
  case "$c" in "xcrun simctl delete unavailable") continue ;; esac
  grep -qF "'$c')" "$TOOL" && ok || bad "acts-on does not know the shipped command: $c"
done < <(awk -F'\t' '!/^#/ && $3 != "" { print $3 }' plugin/data/candidates.tsv)
row="$(grep -F 'container prune' plugin/data/candidates.tsv)"
for w in '所有停用的容器' '輸出' '映像檔共用'; do case "$row" in *"$w"*) ok ;; *) bad "the container row does not say: $w" ;; esac; done
awk -F'\t' '$1 == "~/.claude/jobs"' plugin/data/candidates.tsv | grep -q '^~/.claude/jobs	personal		' && ok || bad "the background jobs folder is not a personal row"
for p in 'Superior Drummer' EZDrummer; do grep -q "^/Library/Application Support/$p	download		" plugin/data/candidates.tsv && ok || bad "no $p row"; done
grep -F 'brew cleanup' plugin/data/candidates.tsv | grep -q '不在這個資料夾' && ok || bad "the Homebrew reason does not say it reaches outside the folder"

# several locations of one parent: the check of the parent may stand for a sibling only when
# that sibling cannot be cloud-synced. The first path of a parent is always checked itself,
# so each case lists a harmless or an equal sibling first.
SH="$TMPD/sib"; NL=$'\n'
mkdir -p "$SH/Library/CloudStorage/Dropbox/a" "$SH/Library/CloudStorage/Dropbox/b" "$SH/Library/A" "$SH/plain/a" "$SH/plain/b" "$SH/plain/c"
mkdir -p "$SH/ext/P$NL/Archive" "$SH/ext/P$NL/Dropbox" "$SH/ext/P$NL/Zeta"
ln -s "$SH/ext/P$NL/Dropbox" "$SH/Dropbox"; ln -s "$SH/ext/P$NL" "$SH/ext/L"
# sib LINE_PATH...: what candidates hands out for a list of these cache paths, one kind|command each
sib() {
  : > "$TMPD/sib.tsv"; local p
  for p in "$@"; do printf '%s\tcache\tclean it\tr\n' "$p" >> "$TMPD/sib.tsv"; done
  HOME="$SH" DISK_SPACE_CANDIDATES="$TMPD/sib.tsv" DISK_SPACE_LOCAL_CANDIDATES="$TMPD/none" /bin/bash "$TOOL" candidates 2>/dev/null | awk -F'\t' '{ printf "%s|%s,", $3, $4 }'
}
want_sib() { local w="$1" g; shift; g="$(sib "$@")"; [ "$g" = "$w" ] && ok || bad "siblings $*: got '$g', want '$w'"; }
want_sib 'cache|clean it,cache|clean it,cache|clean it,' '~/plain/a' '~/plain/b' '~/plain/c'
want_sib 'cloud-sync|,cloud-sync|,' '~/Library/CloudStorage/Dropbox/a' '~/Library/CloudStorage/Dropbox/b'
want_sib 'cache|clean it,cloud-sync|,' '~/Library/A' '~/Library/CloudStorage'
# what was found for one parent is not used for the next one
want_sib 'cache|clean it,cache|clean it,cloud-sync|,cloud-sync|,' '~/plain/a' '~/plain/b' '~/Library/CloudStorage/Dropbox/a' '~/Library/CloudStorage/Dropbox/b'
ln -s "$SH/Library/CloudStorage/Dropbox" "$SH/plain/link"
want_sib 'cache|clean it,cache|clean it,cloud-sync|,' '~/plain/a' '~/plain/b' '~/plain/link'
want_sib 'cloud-sync|,' '~/plain/*'
want_sib 'cache|clean it,personal|,' '~/plain/a' '~/plain/..'
want_sib 'cache|clean it,personal|,' '~/plain/a' '~/plain/../'
# a parent whose real name ends in a newline, which $(...) drops
want_sib 'cloud-sync|,' '~/ext/L/*'
want_sib 'cache|clean it,cloud-sync|,' '~/ext/L/Archive' '~/ext/L/Dropbox'
want_sib 'cloud-sync|,cloud-sync|,' '~/ext/L/Dropbox' '~/ext/L/Dropbox'
# a second name of the system folders that is not a symlink (macOS versions that have it)
if [ -d /.nofollow/private ] && [ -d /.nofollow/Applications ]; then
  case "$(cd -P "$SH" && pwd -P)" in /private/*) want_sib 'cache|clean it,personal|,' '/.nofollow/Applications' '/.nofollow/private' ;; esac
fi

echo "test_targets: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
