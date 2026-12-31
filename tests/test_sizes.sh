#!/bin/bash
# test_sizes — sizes measures only listed locations, within time limits, reports
# cloud-synced locations by local footprint and online-only share, and escapes paths.
set -u
cd "$(dirname "$0")/.." || exit 2
TOOL=plugin/scripts/disk-space.sh
TMPD="$(mktemp -d)"
trap 'rm -rf "$TMPD"' EXIT
H="$TMPD/home"; mkdir -p "$H"
export HOME="$H" DISK_SPACE_DU="$PWD/tests/stubs/du" DISK_SPACE_DATALESS="$PWD/tests/stubs/dataless"
export DISK_SPACE_LOCAL_CANDIDATES="$TMPD/none.tsv"
# unique sleep durations: another test run elsewhere on the machine cannot be mistaken for ours
export STUB_SLEEP="29.$$" STUB_SLEEP_SCAN="28.$$"
export DISK_SPACE_LOCATION_LIMIT=2 DISK_SPACE_RUN_LIMIT=20   # test limits; defaults are 60 and 300

pass=0; fail=0
ok()  { pass=$((pass+1)); }
bad() { fail=$((fail+1)); echo "FAIL: $1"; }
row() { printf '%s\n' "$out" | awk -F'\t' -v p="$1" '$3==p'; }

GiB_KB=976563   # just over 1 GB (10^9 bytes) in KiB
mkdir -p "$H/.cache/uv" "$H/slowdir" "$H/cloud" "$TMPD/shared/Alpha Library" "$TMPD/shared/\$(x) Library" "$H/unlisted"
echo $((24 * GiB_KB)) > "$H/.cache/uv/.size"
echo $((10 * GiB_KB)) > "$H/cloud/.size"
printf '30000000000\n20000000000\n' > "$H/cloud/.dataless"
echo $((3 * GiB_KB)) > "$TMPD/shared/Alpha Library/.size"
echo $((2 * GiB_KB)) > "$TMPD/shared/\$(x) Library/.size"
echo $((99 * GiB_KB)) > "$H/unlisted/.size"
T=$'\t'
cat > "$TMPD/c.tsv" <<TSV
~/.cache/uv${T}cache${T}uv cache prune${T}uv cache
~/slowdir${T}personal${T}${T}slow folder
~/cloud${T}cloud-sync${T}${T}synced folder
$TMPD/shared/* Library${T}download${T}${T}sample libraries
~/missing${T}cache${T}${T}not there
TSV
export DISK_SPACE_CANDIDATES="$TMPD/c.tsv"

start=$(date +%s)
out="$(/bin/bash "$TOOL" sizes 0)"
elapsed=$(( $(date +%s) - start ))

# Candidate sizes have time limits
# spec-example: disk-space-probe / limits
[ "$(row "$H/.cache/uv" | cut -f1)" = 24 ] && ok || bad "uv row: $(row "$H/.cache/uv")"
[ "$(row "$H/.cache/uv" | cut -f4)" = "uv cache prune" ] && ok || bad "uv command missing"
[ "$(row "$H/.cache/uv" | cut -f6)" = override ] && ok || bad "uv origin missing"
[ "$(row "$H/slowdir" | cut -f1)" = not-measured ] && ok || bad "slow row: $(row "$H/slowdir")"
[ "$elapsed" -lt 15 ] && ok || bad "a slow location blocked the run (${elapsed}s)"
printf '%s\n' "$out" | grep -q "$H/unlisted" && bad "an unlisted folder was measured" || ok
printf '%s\n' "$out" | grep -q "$H/missing" && bad "a missing location was printed" || ok

# Cloud-synced locations report local footprint only
# spec-example: disk-space-probe / local footprint and online-only share
[ "$(row "$H/cloud" | cut -f1)" = 10 ] && ok || bad "cloud footprint: $(row "$H/cloud")"
[ "$(row "$H/cloud" | cut -f7)" = 50 ] && ok || bad "cloud online-only share: $(row "$H/cloud")"
[ -z "$(row "$H/.cache/uv" | cut -f7)" ] && ok || bad "a non-cloud row has an online-only share"

# Unsafe paths are escaped (raw path measured, escaped on output)
# spec-example: disk-space-probe / escaped and plain paths
whole="$out"; out="$(/bin/bash "$TOOL" sizes 0 "$TMPD/shared/* Library")"
[ "$(row "$TMPD/shared/Alpha Library" | cut -f2)" = download ] && ok || bad "Alpha Library: $(row "$TMPD/shared/Alpha Library")"
n="$(printf '%s\n' "$out" | awk -F'\t' '$2 ~ /^unsafe_/' | wc -l | tr -d ' ')"
[ "$n" -eq 1 ] && ok || bad "want one unsafe row, got $n"
printf '%s\n' "$out" | grep -qF '$(x) Library' && bad "metacharacter path printed unescaped" || ok
[ "$(printf '%s\n' "$out" | awk -F'\t' '$2 ~ /^unsafe_/' | cut -f1)" = 2 ] && ok || bad "unsafe row was not measured by its raw path"
[ "$(printf '%s\n' "$out" | awk -F'\t' '$2 ~ /^unsafe_/' | cut -f2)" = unsafe_download ] && ok || bad "unsafe row kind is not unsafe_download"

# MIN_GB drops small measured rows, never not-measured rows
out="$(/bin/bash "$TOOL" sizes 20)"
[ -n "$(row "$H/.cache/uv")" ] && ok || bad "24 GB row dropped at MIN_GB 20"
[ -z "$(row "$H/cloud")" ] && ok || bad "10 GB row kept at MIN_GB 20"
[ "$(row "$H/slowdir" | cut -f1)" = not-measured ] && ok || bad "not-measured row dropped by MIN_GB"

# the run limit: with a 1-second run limit, later locations are not-measured
out="$(DISK_SPACE_RUN_LIMIT=1 DISK_SPACE_LOCATION_LIMIT=1 /bin/bash "$TOOL" sizes 0)"
n="$(printf '%s\n' "$out" | awk -F'\t' '$1=="not-measured"' | wc -l | tr -d ' ')"
[ "$n" -ge 2 ] && ok || bad "run limit did not mark later rows not-measured: $out"

# a malformed personal line is reported on stderr and skipped; the rest are measured
printf '~/.cache/uv\tsafe\t\tbad kind\n' > "$TMPD/local.tsv"
out="$(DISK_SPACE_LOCAL_CANDIDATES="$TMPD/local.tsv" /bin/bash "$TOOL" sizes 0 2>"$TMPD/err")"
grep -q 'malformed' "$TMPD/err" && ok || bad "malformed personal line not reported by sizes"
[ -n "$(row "$H/.cache/uv")" ] && ok || bad "shipped rows dropped by a malformed personal line"
grep -q 'Terminated' "$TMPD/err" && bad "job-control noise on stderr" || ok

# a row with an empty command keeps its fields: command empty, reason in field 5
out="$(/bin/bash "$TOOL" sizes 0 2>/dev/null)"
[ -z "$(row "$H/cloud" | cut -f4)" ] && ok || bad "empty command shifted: field 4 is '$(row "$H/cloud" | cut -f4)'"
[ "$(row "$H/cloud" | cut -f5)" = "synced folder" ] && ok || bad "reason lost: field 5 is '$(row "$H/cloud" | cut -f5)'"
[ "$(row "$H/cloud" | cut -f6)" = override ] && ok || bad "origin shifted: field 6 is '$(row "$H/cloud" | cut -f6)'"
[ "$(row "$H/.cache/uv" | cut -f5)" = "uv cache" ] && ok || bad "reason of a row with a command: '$(row "$H/.cache/uv" | cut -f5)'"

# du fails (permission denied) -> not-measured, never the partial number
mkdir -p "$H/denied"
printf '~/denied\tpersonal\t\tunreadable\n' > "$TMPD/c_denied.tsv"
out="$(DISK_SPACE_CANDIDATES="$TMPD/c_denied.tsv" /bin/bash "$TOOL" sizes 0 2>/dev/null)"
[ "$(row "$H/denied" | cut -f1)" = not-measured ] && ok || bad "a failed du was reported as a size: $(row "$H/denied")"

# a cloud-sync location shares one budget between du and the online-only scan, and the
# stopped scan leaves no process behind
mkdir -p "$H/lagcloud"; echo $((6 * GiB_KB)) > "$H/lagcloud/.size"
printf '~/lagcloud\tcloud-sync\t\tsynced\n' > "$TMPD/c_cloud.tsv"
s0=$SECONDS
out="$(DISK_SPACE_CANDIDATES="$TMPD/c_cloud.tsv" DISK_SPACE_LOCATION_LIMIT=2 /bin/bash "$TOOL" sizes 0 2>/dev/null)"
took=$((SECONDS - s0))
[ "$(row "$H/lagcloud" | cut -f7)" = not-measured ] && ok || bad "slow online-only scan: $(row "$H/lagcloud")"
[ "$took" -le 5 ] && ok || bad "one cloud location took ${took}s with a 2 s limit"
sleep 1
# match the exact command line: pgrep -f would also match any shell whose command text
# merely mentions it
ps -ax -o command= | grep -qxF "sleep $STUB_SLEEP_SCAN" && bad "the stopped online-only scan is still running" || ok

# fast locations do not each cost a whole polling second
mkdir -p "$H/f1" "$H/f2" "$H/f3" "$H/f4" "$H/f5" "$H/f6"
: > "$TMPD/c_fast.tsv"; for i in 1 2 3 4 5 6; do printf '~/f%s\tcache\t\tfast %s\n' "$i" "$i" >> "$TMPD/c_fast.tsv"; done
s0=$SECONDS
DISK_SPACE_CANDIDATES="$TMPD/c_fast.tsv" /bin/bash "$TOOL" sizes 0 >/dev/null 2>&1
took=$((SECONDS - s0))
[ "$took" -le 3 ] && ok || bad "six instant locations took ${took}s"

# a stopped du leaves no process (the stub execs sleep 30)
ps -ax -o command= | grep -qxF "sleep $STUB_SLEEP" && bad "a stopped du is still running" || ok

# rows are printed as they are measured: a run stopped part-way keeps the rows it had,
# and stopping it stops the du in progress
mkdir -p "$H/first" "$H/zslow"; echo $((7 * GiB_KB)) > "$H/first/.size"
printf '~/first\tcache\t\tfirst\n~/zslow\tcache\t\tslow one\n' > "$TMPD/c_stream.tsv"
DISK_SPACE_CANDIDATES="$TMPD/c_stream.tsv" DISK_SPACE_LOCATION_LIMIT=20 /bin/bash "$TOOL" sizes 0 > "$TMPD/stream.out" 2>/dev/null &
SP=$!
sleep 2
kill -TERM "$SP" 2>/dev/null; wait "$SP" 2>/dev/null
awk -F'\t' -v p="$H/first" '$3==p && $1==7' "$TMPD/stream.out" | grep -q . && ok || bad "a stopped run lost the rows it had measured: $(cat "$TMPD/stream.out")"
sleep 1
ps -ax -o command= | grep -qxF "sleep $STUB_SLEEP" && bad "stopping sizes left its du running" || ok

# INT stops it the same way
DISK_SPACE_CANDIDATES="$TMPD/c_stream.tsv" DISK_SPACE_LOCATION_LIMIT=20 /bin/bash "$TOOL" sizes 0 > "$TMPD/stream_int.out" 2>/dev/null &
SP=$!
sleep 2
kill -INT "$SP" 2>/dev/null; wait "$SP" 2>/dev/null
awk -F'\t' -v p="$H/first" '$3==p && $1==7' "$TMPD/stream_int.out" | grep -q . && ok || bad "an INT-stopped run lost its rows"
sleep 1
ps -ax -o command= | grep -qxF "sleep $STUB_SLEEP" && bad "INT left the du running" || ok

# a folder name holding a tab is unsafe: the tab would split the row
TABDIR="$H/tab$(printf '\t')dir"; mkdir -p "$TABDIR"; echo $((3 * GiB_KB)) > "$TABDIR/.size"
printf '~/tab*\tcache\t\ttab test\n' > "$TMPD/c_tab.tsv"
out="$(DISK_SPACE_CANDIDATES="$TMPD/c_tab.tsv" /bin/bash "$TOOL" sizes 0 2>/dev/null)"
[ "$(printf '%s\n' "$out" | awk -F'\t' 'NF == 8 && $2 == "unsafe_cache"' | wc -l | tr -d ' ')" = 1 ] && ok || bad "a tab in a path did not give one 8-field unsafe row: $out"

# spec-example: disk-space-probe / a candidate list that cannot be read
printf '~/.cache/uv\tcache\tuv cache prune\tuv cache\n' > "$TMPD/only-local.tsv"
out="$(DISK_SPACE_CANDIDATES="$TMPD/no-such-list" DISK_SPACE_LOCAL_CANDIDATES="$TMPD/only-local.tsv" /bin/bash "$TOOL" sizes 5 2>/dev/null)"; rc=$?
[ "$rc" -eq 2 ] && [ "$(printf '%s\n' "$out" | grep -c .)" -eq 1 ] && ok || bad "sizes without the shipped list printed '$out' (exit $rc), want the personal row and 2"
printf '~/.cache/uv\tcache\tuv cache prune\tuv cache\nbroken line\n' > "$TMPD/one-bad.tsv"
DISK_SPACE_CANDIDATES="$TMPD/only-local.tsv" DISK_SPACE_LOCAL_CANDIDATES="$TMPD/one-bad.tsv" /bin/bash "$TOOL" sizes 5 > "$TMPD/bad.out" 2>/dev/null; rc=$?
[ "$rc" -eq 0 ] && [ "$(grep -c . "$TMPD/bad.out")" -eq 2 ] && ok || bad "with a malformed personal line sizes printed $(grep -c . "$TMPD/bad.out") rows (exit $rc), want 2 and 0"
# the temporary directory exists but nothing can be created in it, as on a full disk:
# the location is still listed, as not measured
mkdir "$TMPD/full" "$TMPD/mk"; printf '#!/bin/bash\necho %s\n' "$TMPD/full" > "$TMPD/mk/mktemp"; chmod u+x "$TMPD/mk/mktemp"; chmod u-w "$TMPD/full"
out="$(PATH="$TMPD/mk:$PATH" DISK_SPACE_CANDIDATES="$TMPD/only-local.tsv" /bin/bash "$TOOL" sizes 5 2>/dev/null)"; rc=$?
[ -d "$TMPD/full" ] && chmod u+w "$TMPD/full"
[ "$rc" -eq 0 ] && [ "$(printf '%s\n' "$out" | cut -f1,3)" = "not-measured${T}$H/.cache/uv" ] && ok || bad "sizes that cannot write temporary files printed '$out' (exit $rc), want the location as not-measured and 0"

# A wildcard is one row
# spec-example: disk-space-probe / rows of a wildcard
L="$TMPD/libs"; mkdir -p "$L/A Library" "$L/B Library" "$L/\$(x) Library" "$L/one-Solo"
echo $((3 * GiB_KB)) > "$L/A Library/.size"; echo $((4 * GiB_KB)) > "$L/B Library/.size"
echo $((5 * GiB_KB)) > "$L/\$(x) Library/.size"; echo $((6 * GiB_KB)) > "$L/one-Solo/.size"
cat > "$TMPD/c_wild.tsv" <<TSV
$L/* Library${T}download${T}tool clean${T}libraries
$L/*-Solo${T}download${T}tool clean${T}one match
$L/* Nothing${T}download${T}${T}no match
~/.cache/uv${T}cache${T}uv cache prune${T}uv cache
TSV
export DISK_SPACE_CANDIDATES="$TMPD/c_wild.tsv"
out="$(STUB_DU_LOG="$TMPD/du.log" /bin/bash "$TOOL" sizes 0)"
[ "$(printf '%s\n' "$out" | grep -c .)" -eq 3 ] && ok || bad "want 3 rows for three lists of locations, got: $out"
[ "$(row "$L/* Library")" = "12${T}download${T}$L/* Library${T}${T}libraries${T}override${T}${T}3" ] && ok || bad "merged row: $(row "$L/* Library")"
[ "$(grep -c . "$TMPD/du.log")" -eq 3 ] && grep -qx -- '-sxkc 3' "$TMPD/du.log" && ok || bad "a wildcard was not measured with one du: $(cat "$TMPD/du.log")"
printf '%s\n' "$out" | grep -q 'A Library' && bad "a merged row names one of its folders" || ok
# one match is an ordinary row: the folder itself, with its command
[ "$(row "$L/one-Solo")" = "6${T}download${T}$L/one-Solo${T}tool clean${T}one match${T}override${T}${T}" ] && ok || bad "single match: $(row "$L/one-Solo")"
# wildcards are measured last, whatever the order of the list
[ "$(printf '%s\n' "$out" | cut -f3 | tr '\n' '|')" = "$H/.cache/uv|$L/* Library|$L/one-Solo|" ] && ok || bad "order: $(printf '%s\n' "$out" | cut -f3)"
[ "$(printf '%s\n' "$out" | awk -F'\t' 'NF != 8' | grep -c .)" -eq 0 ] && ok || bad "a row does not have 8 fields: $out"
# MIN_GB is compared with the total of the wildcard, not with each folder
[ -n "$(/bin/bash "$TOOL" sizes 10 | cut -f3 | grep -F '* Library')" ] && ok || bad "the 12 GB wildcard was dropped at MIN_GB 10"
[ -z "$(/bin/bash "$TOOL" sizes 13 | cut -f3 | grep -F '* Library')" ] && ok || bad "the 12 GB wildcard was kept at MIN_GB 13"

# the detail of one wildcard: one row per folder, with the command, and nothing else
out="$(/bin/bash "$TOOL" sizes 0 "$L/* Library")"; rc=$?
[ "$rc" -eq 0 ] && [ "$(printf '%s\n' "$out" | grep -c .)" -eq 3 ] && ok || bad "detail printed (exit $rc): $out"
[ "$(row "$L/A Library")" = "3${T}download${T}$L/A Library${T}tool clean${T}libraries${T}override${T}${T}" ] && ok || bad "detail row: $(row "$L/A Library")"
[ "$(/bin/bash "$TOOL" sizes 4 "$L/* Library" | grep -c .)" -eq 2 ] && ok || bad "detail ignores MIN_GB"
/bin/bash "$TOOL" sizes 0 "$L/A Library" >/dev/null 2>&1; rc=$?
[ "$rc" -eq 3 ] && ok || bad "a folder that is not a line of the list exits $rc, want 3"
out="$(/bin/bash "$TOOL" sizes 0 "$L/* Nothing")"; rc=$?
[ "$rc" -eq 0 ] && [ -z "$out" ] && ok || bad "a listed wildcard without a match: '$out' (exit $rc), want nothing and 0"
for a in 'x' '5 ""' '5 a b' '""' '-1'; do
  eval "/bin/bash \"\$TOOL\" sizes $a" >/dev/null 2>&1; rc=$?
  [ "$rc" -eq 64 ] && ok || bad "sizes $a exits $rc, want 64"
done
DISK_SPACE_LOCAL_CANDIDATES="$TMPD" /bin/bash "$TOOL" sizes 0 "$L/A Library" >/dev/null 2>&1; rc=$?
[ "$rc" -eq 2 ] && ok || bad "a lookup with an unreadable list exits $rc, want 2"

# one folder that cannot be read, or takes too long, leaves the whole row without a number
mkdir -p "$L/denied Library"
[ "$(/bin/bash "$TOOL" sizes 0 2>/dev/null | awk -F'\t' '$8 == 4 { print $1 }')" = not-measured ] && ok || bad "a partial total was printed for a wildcard"
rmdir "$L/denied Library"; mkdir -p "$L/slow Library"
out="$(/bin/bash "$TOOL" sizes 0 2>/dev/null)"
[ "$(row "$L/* Library" | cut -f1)" = not-measured ] && [ "$(row "$H/.cache/uv" | cut -f1)" = 24 ] && [ "$(row "$L/one-Solo" | cut -f1)" = 6 ] && ok || bad "a slow wildcard: $out"
rmdir "$L/slow Library"

# the cloud check is not repeated for every folder of one parent, and is not skipped for
# one it cannot be skipped for: a link (below) or a folder that cannot be entered
mkdir -p "$H/bulk" "$TMPD/trbin"; for i in $(seq 1 40); do mkdir "$H/bulk/b$i"; done
printf '#!/bin/bash\necho x >> "%s"\nexec /usr/bin/tr "$@"\n' "$TMPD/tr.log" > "$TMPD/trbin/tr"; chmod u+x "$TMPD/trbin/tr"
printf '~/bulk/b*\tcache\t\tbulk\n' > "$TMPD/c_bulk.tsv"
out="$(PATH="$TMPD/trbin:$PATH" DISK_SPACE_CANDIDATES="$TMPD/c_bulk.tsv" /bin/bash "$TOOL" sizes 0)"
[ "$(printf '%s\n' "$out" | cut -f2,8)" = "cache${T}40" ] && [ "$(grep -c . "$TMPD/tr.log")" -lt 40 ] && ok || bad "40 folders of one parent took $(grep -c . "$TMPD/tr.log") name lookups: $out"
chmod u-x "$H/bulk/b9"
[ "$(DISK_SPACE_CANDIDATES="$TMPD/c_bulk.tsv" /bin/bash "$TOOL" sizes 0 | cut -f2)" = personal ] && ok || bad "a folder that cannot be entered was passed as a cache"
chmod u+x "$H/bulk/b9"

# a parent that starts to lead to a cloud folder during the run is checked again
mkdir -p "$H/swap/1" "$H/swap/2" "$H/swap/x" "$H/Library/CloudStorage/OneDrive-T/x"; ln -s "$H/swap" "$H/p"
printf '#!/bin/bash\ncase "$2" in */p/2) ln -sfn "%s" "%s" ;; esac\nexec "%s" "$@"\n' "$H/Library/CloudStorage/OneDrive-T" "$H/p" "$DISK_SPACE_DU" > "$TMPD/du-swap"; chmod u+x "$TMPD/du-swap"
printf '~/p/1\tcache\tC\tr\n~/p/2\tcache\tC\tr\n~/p/x\tcache\tC\tr\n' > "$TMPD/c_swap.tsv"
[ "$(DISK_SPACE_CANDIDATES="$TMPD/c_swap.tsv" DISK_SPACE_DU="$TMPD/du-swap" /bin/bash "$TOOL" sizes 0 | cut -f2,4 | tail -1)" = "cloud-sync$T" ] && ok || bad "a parent swapped for a cloud folder during the run kept its old verdict"
rm "$H/p"

# a name holding a newline and digits is not read as a size, in either view
mkdir -p "$H/nl/x${NL:=$'\n'}777777777" "$H/nl/y"
printf '~/nl/*\tcache\t\tnewline\n' > "$TMPD/c_nl.tsv"
for a in '' '~/nl/*'; do
  [ "$(DISK_SPACE_CANDIDATES="$TMPD/c_nl.tsv" /bin/bash "$TOOL" sizes 0 ${a:+"$a"} | cut -f1 | sort -u)" = 0 ] && ok || bad "a newline in a name changed a size (${a:-merged})"
done

# the wildcard itself does not make a row unsafe; another metacharacter in the pattern does
mkdir -p "$TMPD/a;b/1x" "$TMPD/a;b/2x"
printf '%s/a;b/*x\tcache\t\todd\n' "$TMPD" > "$TMPD/c_odd.tsv"
out="$(DISK_SPACE_CANDIDATES="$TMPD/c_odd.tsv" /bin/bash "$TOOL" sizes 0)"
[ "$(printf '%s\n' "$out" | cut -f2,8)" = "unsafe_cache${T}2" ] && ! printf '%s\n' "$out" | grep -qF 'a;b' && ok || bad "a pattern with a metacharacter: $out"

# several folders of one cloud service: one row, with the online-only share of all of them
C="$H/Library/CloudStorage"; mkdir -p "$C/Dropbox-A" "$C/Dropbox-B"
echo $((10 * GiB_KB)) > "$C/Dropbox-A/.size"; echo $((5 * GiB_KB)) > "$C/Dropbox-B/.size"
echo 30000000000 > "$C/Dropbox-A/.dataless"; echo 20000000000 > "$C/Dropbox-B/.dataless"
printf '~/Library/CloudStorage/Dropbox*\tcloud-sync\t\tsynced\n' > "$TMPD/c_two.tsv"
out="$(DISK_SPACE_CANDIDATES="$TMPD/c_two.tsv" /bin/bash "$TOOL" sizes 0)"
[ "$out" = "15${T}cloud-sync${T}~/Library/CloudStorage/Dropbox*${T}${T}synced${T}override${T}50${T}2" ] && ok || bad "two cloud folders: $out"
# a wildcard with one cloud-synced match is not offered as a cache
ln -s "$C/Dropbox-A" "$L/Z Library"
[ "$(/bin/bash "$TOOL" sizes 0 | awk -F'\t' '$8 == 4 { print $2 "|" $4 }')" = "cloud-sync|" ] && ok || bad "a wildcard that reaches a cloud folder: $(/bin/bash "$TOOL" sizes 0)"

echo "test_sizes: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
