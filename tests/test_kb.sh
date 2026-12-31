#!/bin/bash
# test_kb — the knowledge base reader enforces its closed lists and never matches unknown signals.
set -u
cd "$(dirname "$0")/.." || exit 2
TOOL=plugin/scripts/disk-space.sh
FX=tests/fixtures
TMPD="$(mktemp -d)"
trap 'rm -rf "$TMPD"' EXIT
export DISK_SPACE_KB="$FX/kb_basic.json"
export DISK_SPACE_LOCAL_KB="$TMPD/none.json"

pass=0; fail=0
ok()  { pass=$((pass+1)); }
bad() { fail=$((fail+1)); echo "FAIL: $1"; }
ids() { cut -f1 | sort | tr '\n' ' '; }

# spec-example: disk-space-knowledge-base / values validate rejects
# Knowledge base schema and closed lists
/bin/bash "$TOOL" validate >/dev/null 2>&1 && ok || bad "fixture knowledge base does not validate"
sed 's/"class": "ask"/"class": "sometimes"/' "$FX/kb_basic.json" > "$TMPD/badclass.json"
DISK_SPACE_KB="$TMPD/badclass.json" /bin/bash "$TOOL" validate >/dev/null 2>&1 && bad "unknown class validated" || ok

# list prints id, status, origin, title
n="$(/bin/bash "$TOOL" list | awk -F'\t' 'NF==4 && $3=="shipped"' | wc -l | tr -d ' ')"
[ "$n" -eq 3 ] && ok || bad "list printed $n shipped lines, want 3"

# match: a condition holds
printf 'container_free_pct=1\nlocal_snapshots=3\n' > "$TMPD/s1"
got="$(/bin/bash "$TOOL" match "$TMPD/s1" | ids)"
[ "$got" = "fixture-nearly-full fixture-snapshots " ] && ok || bad "match got '$got'"

# spec-example: disk-space-knowledge-base / absent and unknown signals
# Unknown signals never match: snapshot count absent
printf 'container_free_pct=30\n' > "$TMPD/s2"
/bin/bash "$TOOL" match "$TMPD/s2" >/dev/null; rc=$?
[ "$rc" -eq 3 ] && ok || bad "no match should exit 3, got $rc"

printf 'container_free_pct=unknown\nlocal_snapshots=unknown\n' > "$TMPD/s3"
got="$(/bin/bash "$TOOL" match "$TMPD/s3" | ids)"
[ "$got" = "fixture-snapshots-unknown " ] && ok || bad "unknown values: only the equals-unknown entry may match, got '$got'"

# the equals-unknown exception needs the signal to be present
printf 'container_free_pct=30\n' > "$TMPD/s4"
got="$(/bin/bash "$TOOL" match "$TMPD/s4" | ids)"
[ -z "$got" ] && ok || bad "an absent signal matched equals-unknown: $got"

# validate rejects an unknown operator, evidence status and signal
for pair in 's/"op": "lte"/"op": "between"/' 's/"evidence": "unverified"/"evidence": "probably"/' 's/"signal": "container_free_pct"/"signal": "no_such_signal"/'; do
  sed "$pair" "$FX/kb_basic.json" > "$TMPD/bad.json"
  cmp -s "$FX/kb_basic.json" "$TMPD/bad.json" && { bad "sed did not change the fixture: $pair"; continue; }
  DISK_SPACE_KB="$TMPD/bad.json" /bin/bash "$TOOL" validate >/dev/null 2>&1 && bad "validated after: $pair" || ok
done

# show prints the never list
/bin/bash "$TOOL" show fixture-snapshots | grep -q '任何情況都不做' && ok || bad "show has no never list"


# ---- candidates.tsv (Candidate list kinds; Candidate rows carry their cleaning command)
# spec-example: disk-space-knowledge-base / candidate lines validate rejects
export DISK_SPACE_CANDIDATES="$FX/candidates_basic.tsv"
export DISK_SPACE_LOCAL_CANDIDATES="$TMPD/none.tsv"
/bin/bash "$TOOL" validate >/dev/null 2>&1 && ok || bad "fixture candidates do not validate"

printf '~/x\tsafe\t\tunknown kind\n' > "$TMPD/c_kind.tsv"
DISK_SPACE_CANDIDATES="$TMPD/c_kind.tsv" /bin/bash "$TOOL" validate >/dev/null 2>&1 && bad "unknown kind validated" || ok

printf '~/x\tcache\tonly three fields\n' > "$TMPD/c_fields.tsv"
DISK_SPACE_CANDIDATES="$TMPD/c_fields.tsv" /bin/bash "$TOOL" validate >/dev/null 2>&1 && bad "three-field line validated" || ok

for k in cloud-sync personal system; do
  printf '~/x\t%s\trm -rf ~/x\twith a command\n' "$k" > "$TMPD/c_cmd.tsv"
  DISK_SPACE_CANDIDATES="$TMPD/c_cmd.tsv" /bin/bash "$TOOL" validate >/dev/null 2>&1 && bad "$k line with a command validated" || ok
done

# ---- Personal additions never hide shipped entries
# spec-example: disk-space-knowledge-base / broken and valid personal files
printf '{ not json' > "$TMPD/broken.json"
n="$(DISK_SPACE_LOCAL_KB="$TMPD/broken.json" /bin/bash "$TOOL" list 2>/dev/null | awk -F'\t' '$3=="shipped"' | wc -l | tr -d ' ')"
[ "$n" -eq 3 ] && ok || bad "broken personal kb hid shipped entries ($n listed)"
DISK_SPACE_LOCAL_KB="$TMPD/broken.json" /bin/bash "$TOOL" list 2>&1 >/dev/null | grep -q 'left out' && ok || bad "broken personal kb not reported"

printf '~/mine\tcache\t\tmy cache\n~/bad\tsafe\t\tbad kind\n' > "$TMPD/local.tsv"
out="$(DISK_SPACE_LOCAL_CANDIDATES="$TMPD/local.tsv" /bin/bash "$TOOL" candidates 2>"$TMPD/err")"
printf '%s\n' "$out" | grep -q '	~/mine	' && ok || bad "valid personal candidate dropped: $out"
printf '%s\n' "$out" | grep -q 'bad' && bad "malformed personal candidate kept" || ok
grep -q 'malformed' "$TMPD/err" && ok || bad "malformed personal candidate not reported"
n="$(printf '%s\n' "$out" | awk -F'\t' '$1=="override"' | wc -l | tr -d ' ')"
[ "$n" -ge 1 ] && ok || bad "shipped candidates hidden by a bad personal line"

# a valid personal entry is listed as local, and show tells to ask before every command
cat > "$TMPD/local.json" <<'EOF_LOCAL'
{ "schema_version": 1, "problems": [ { "id": "my-entry", "title": "my own entry", "symptoms": ["s"],
  "match": { "all": [ { "signal": "container_free_pct", "op": "lte", "value": 5 } ] }, "cause": "c",
  "confirm": ["echo hi"],
  "fixes": [ { "id": "f", "action": "a", "class": "direct", "command": "echo fix", "evidence": "unverified" } ],
  "evidence": { "status": "unverified" } } ] }
EOF_LOCAL
DISK_SPACE_LOCAL_KB="$TMPD/local.json" /bin/bash "$TOOL" list | awk -F'\t' '$1 == "my-entry" && $3 == "local"' | grep -q . && ok || bad "personal entry not listed as local"
show="$(DISK_SPACE_LOCAL_KB="$TMPD/local.json" /bin/bash "$TOOL" show my-entry)"
printf '%s\n' "$show" | grep -q '不論 class 寫什麼' && ok || bad "show of a personal entry does not say to ask first"
printf '%s\n' "$show" | grep -q '執行前先問' && ok || bad "show of a personal entry does not mark its confirm commands"

# ---- Candidate lookup by measured path
# spec-example: disk-space-knowledge-base / lookups
LH="$TMPD/lookup-home"; mkdir -p "$LH/.cache/uv" "$LH/cloud-A" "$LH/mine"
printf '~/.cache/uv\tcache\tuv cache prune\tuv cache\n~/cloud-*\tcloud-sync\t\tsynced folder\n~/Parallels\tpersonal\t\tvirtual machines\n' > "$TMPD/lookup.tsv"
printf '~/mine\tcache\tmy-clean --all\tmy cache\n' > "$TMPD/lookup.local.tsv"
lookup() { HOME="$LH" DISK_SPACE_CANDIDATES="$TMPD/lookup.tsv" DISK_SPACE_LOCAL_CANDIDATES="$TMPD/lookup.local.tsv" /bin/bash "$TOOL" candidates "$@"; }
out="$(lookup "$LH/.cache/uv")"; rc=$?
[ "$out" = "$(printf 'override\t~/.cache/uv\tcache\tuv cache prune\tuv cache')" ] && ok || bad "lookup of the uv path printed '$out'"
[ "$rc" -eq 0 ] && ok || bad "lookup of the uv path exited $rc"
out="$(lookup "$LH/cloud-A")"; rc=$?
[ "$out" = "$(printf 'override\t~/cloud-*\tcloud-sync\t\tsynced folder')" ] && [ "$rc" -eq 0 ] && ok || bad "lookup through a * pattern printed '$out' (exit $rc)"
out="$(lookup "$LH/elsewhere")"; rc=$?
[ -z "$out" ] && [ "$rc" -eq 3 ] && ok || bad "lookup of an unlisted path printed '$out' (exit $rc), want nothing and 3"
out="$(lookup "$LH/mine")"; rc=$?
[ "$out" = "$(printf 'local\t~/mine\tcache\tmy-clean --all\tmy cache')" ] && [ "$rc" -eq 0 ] && ok || bad "lookup of a personal path printed '$out' (exit $rc)"
# a prefix of a listed path is not that path
out="$(lookup "$LH/.cache")"; rc=$?
[ -z "$out" ] && [ "$rc" -eq 3 ] && ok || bad "lookup of a parent folder printed '$out' (exit $rc)"
# nor is a folder inside it
out="$(lookup "$LH/.cache/uv/sub")"; rc=$?
[ -z "$out" ] && [ "$rc" -eq 3 ] && ok || bad "lookup of a folder inside a listed path printed '$out' (exit $rc)"
# without an argument candidates keeps printing every line and exits 0
out="$(lookup)"; rc=$?
n="$(printf '%s\n' "$out" | grep -c .)"
[ "$n" -eq 4 ] && [ "$rc" -eq 0 ] && ok || bad "candidates without an argument printed $n lines (exit $rc), want 4 and 0"
# spec-example: disk-space-knowledge-base / arguments refused
out="$(lookup "" 2>/dev/null)"; rc=$?
[ -z "$out" ] && [ "$rc" -eq 64 ] && ok || bad "an empty PATH printed '$out' (exit $rc), want nothing and 64"
out="$(lookup "$LH/mine" staging 2>/dev/null)"; rc=$?
[ -z "$out" ] && [ "$rc" -eq 64 ] && ok || bad "a second argument printed '$out' (exit $rc), want nothing and 64"
printf '~/mine\tcache\tmy-clean --all\tmy cache\n~/mine staging\tcache\tother-clean\tother\n' > "$TMPD/lookup.local.tsv"
out="$(lookup "$LH/mine staging")"; rc=$?
[ "$out" = "$(printf 'local\t~/mine staging\tcache\tother-clean\tother')" ] && [ "$rc" -eq 0 ] && ok || bad "a path with a space printed '$out' (exit $rc)"
# a lookup needs no temporary directory: an unusable one changes neither answer
out="$(TMPDIR="$TMPD/does-not-exist" lookup "$LH/.cache/uv" 2>/dev/null)"; rc=$?
[ "$out" = "$(printf 'override\t~/.cache/uv\tcache\tuv cache prune\tuv cache')" ] && [ "$rc" -eq 0 ] && ok || bad "a lookup without a temporary directory printed '$out' (exit $rc)"
TMPDIR="$TMPD/does-not-exist" lookup "" >/dev/null 2>&1; rc=$?
[ "$rc" -eq 64 ] && ok || bad "an empty PATH without a temporary directory exits $rc, want 64"
# spec-example: disk-space-knowledge-base / lists that cannot be read
mkdir "$TMPD/as-list"
HOME="$LH" DISK_SPACE_CANDIDATES="$TMPD/lookup.tsv" DISK_SPACE_LOCAL_CANDIDATES="$TMPD/as-list" /bin/bash "$TOOL" candidates "$LH/elsewhere" >/dev/null 2>&1; rc=$?
[ "$rc" -eq 2 ] && ok || bad "a personal list that cannot be opened as a file exits $rc, want 2"
mkdir -p "$TMPD/upper/mid"; cp "$TMPD/lookup.local.tsv" "$TMPD/upper/mid/l.tsv"; chmod u-x "$TMPD/upper"
HOME="$LH" DISK_SPACE_CANDIDATES="$TMPD/lookup.tsv" DISK_SPACE_LOCAL_CANDIDATES="$TMPD/upper/mid/l.tsv" /bin/bash "$TOOL" candidates "$LH/elsewhere" >/dev/null 2>&1; rc=$?
chmod u+x "$TMPD/upper"
[ "$rc" -eq 2 ] && ok || bad "a personal list two folders below an unsearchable one exits $rc, want 2"
HOME="$LH" DISK_SPACE_CANDIDATES="$TMPD/lookup.tsv" DISK_SPACE_LOCAL_CANDIDATES="$TMPD/not/there/l.tsv" /bin/bash "$TOOL" candidates "$LH/elsewhere" >/dev/null 2>&1; rc=$?
[ "$rc" -eq 3 ] && ok || bad "a personal list whose folders do not exist exits $rc, want 3"
ln -s "$TMPD/gone.tsv" "$TMPD/dangling.tsv"
HOME="$LH" DISK_SPACE_CANDIDATES="$TMPD/lookup.tsv" DISK_SPACE_LOCAL_CANDIDATES="$TMPD/dangling.tsv" /bin/bash "$TOOL" candidates "$LH/elsewhere" >/dev/null 2>&1; rc=$?
[ "$rc" -eq 2 ] && ok || bad "a personal list that is a link without a reachable target exits $rc, want 2"
mkdir "$TMPD/closed"; cp "$TMPD/lookup.local.tsv" "$TMPD/closed/l.tsv"; chmod u-x "$TMPD/closed"
HOME="$LH" DISK_SPACE_CANDIDATES="$TMPD/lookup.tsv" DISK_SPACE_LOCAL_CANDIDATES="$TMPD/closed/l.tsv" /bin/bash "$TOOL" candidates "$LH/elsewhere" >/dev/null 2>&1; rc=$?
chmod u+x "$TMPD/closed"
[ "$rc" -eq 2 ] && ok || bad "a personal list in a folder that cannot be searched exits $rc, want 2"
mkdir -p "$TMPD/awkstub"; printf '#!/bin/bash\nexit 2\n' > "$TMPD/awkstub/awk"; chmod u+x "$TMPD/awkstub/awk"
PATH="$TMPD/awkstub:$PATH" lookup "$LH/.cache/uv" >/dev/null 2>&1; rc=$?
[ "$rc" -eq 2 ] && ok || bad "a read error exits $rc, want 2"
chmod u-r "$TMPD/lookup.local.tsv"; lookup "$LH/mine" >/dev/null 2>&1; rc=$?; chmod u+r "$TMPD/lookup.local.tsv"
[ "$rc" -eq 2 ] && ok || bad "an unreadable personal list exits $rc, want 2"
HOME="$LH" DISK_SPACE_CANDIDATES="$TMPD/no-such-list" DISK_SPACE_LOCAL_CANDIDATES="$TMPD/none" /bin/bash "$TOOL" candidates "$LH/mine" >/dev/null 2>&1; rc=$?
[ "$rc" -eq 2 ] && ok || bad "a missing shipped list exits $rc, want 2"
out="$(HOME="$LH" DISK_SPACE_CANDIDATES="$TMPD/lookup.tsv" DISK_SPACE_LOCAL_CANDIDATES="$TMPD/none" /bin/bash "$TOOL" candidates "$LH/elsewhere" 2>/dev/null)"; rc=$?
[ -z "$out" ] && [ "$rc" -eq 3 ] && ok || bad "no personal list and no match exits $rc, want 3"
lookup "$LH/.cache/uv" >&- 2>/dev/null; rc=$?
[ "$rc" -eq 2 ] && ok || bad "a line that could not be printed exits $rc, want 2"
printf '~/mine\tcache\tmy-clean --all\tmy cache\nbroken line\n' > "$TMPD/lookup.local.tsv"
out="$(lookup "$LH/mine" 2>/dev/null)"; rc=$?
[ -n "$out" ] && [ "$rc" -eq 0 ] && ok || bad "a malformed line elsewhere hides a listed path (exit $rc)"

echo "test_kb: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
