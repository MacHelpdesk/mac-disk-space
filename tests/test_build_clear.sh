#!/bin/bash
# test_build_clear — build-clear.sh plans and deletes only build folders that can be made
# again, checks each one again before deleting it, and leaves everything else alone.
set -u
cd "$(dirname "$0")/.." || exit 2
TOOL="$PWD/plugin/scripts/build-clear.sh"
TMPD="$(mktemp -d)"; TMPD="$(cd -P "$TMPD" && pwd -P)"
trap 'chmod -R u+rwx "$TMPD" 2>/dev/null; rm -rf "$TMPD"' EXIT
pass=0; fail=0
ok()  { pass=$((pass+1)); }
bad() { fail=$((fail+1)); echo "FAIL: $1"; }
T='	'
export HOME="$TMPD/home" TMPDIR="$TMPD/tmp"
unset BUILD_CLEAR_LIST BUILD_CLEAR_LOCAL_LIST GIT_DIR GIT_WORK_TREE
export GIT_CONFIG_GLOBAL="$TMPD/gitconfig" GIT_CONFIG_NOSYSTEM=1
printf '[user]\n\tname = t\n\temail = t@example.com\n' > "$GIT_CONFIG_GLOBAL"
D="$HOME/Developer"; J="$HOME/.claude/jobs"
mkdir -p "$D" "$J" "$TMPDIR" "$TMPD/stub" "$HOME/dot/bin" "$HOME/Library/CloudStorage/Dropbox" "$HOME/.config/mac-disk-space"

# ~/bin is a link to a folder, as in some setups
ln -s "$HOME/dot/bin" "$HOME/bin"
# stubs: one open file, one working directory, one unfinished job
printf '#!/bin/bash\nprintf "p1\\nn/dev/null\\nn%%s\\nn%%s\\n" "%s" "%s"\n' "$D/open/.build/debug/tool" "$D/cwd/.build" > "$TMPD/stub/lsof"
printf '#!/bin/bash\n[ "$*" = "agents --json" ] || exit 9\nprintf "[\\n {\\"id\\": \\"aaaa1111\\"}\\n]\\n"\n' > "$TMPD/stub/claude"
chmod +x "$TMPD/stub/lsof" "$TMPD/stub/claude"
export BUILD_CLEAR_LSOF="$TMPD/stub/lsof" BUILD_CLEAR_CLAUDE="$TMPD/stub/claude"

OLD=202001010000
# age PATH: everything in it was last changed, and made, long ago
age() { find "$1" -print0 | xargs -0 touch -h -t "$OLD"; }
# proj DIR FOLDER MARK: a project with an old build folder
proj() { mkdir -p "$1/$2/debug"; [ -n "$3" ] && echo x > "$1/$3"; echo data > "$1/$2/debug/out.o"; age "$1/$2"; }
run() { /bin/bash "$TOOL" "$@"; }

build_world() {
  [ -d "$D/locked" ] && chmod 700 "$D/locked/.git"; rm -rf "$D" "$J"; mkdir -p "$D" "$J"
  proj "$D/swift" .build Package.swift
  proj "$D/with space;x" .build Package.swift
  proj "$D/make" .build Makefile
  proj "$D/lean" .lake lakefile.toml
  proj "$D/node" node_modules package.json
  mkdir -p "$D/xcode/DerivedData/Build"; age "$D/xcode/DerivedData"
  # left alone
  proj "$D/nomark" .build ""
  mkdir -p "$D/notxcode/DerivedData/x"; age "$D/notxcode/DerivedData"
  proj "$D/recent" .build Package.swift; echo new > "$D/recent/.build/debug/new.o"
  proj "$D/packaged" .build Package.swift; echo d > "$D/packaged/.build/App.dmg"; age "$D/packaged/.build"
  proj "$D/open" .build Package.swift
  proj "$D/linked" .build Package.swift; echo t > "$D/linked/.build/debug/tool"; age "$D/linked/.build"; ln -sf "$D/linked/.build/debug/tool" "$HOME/bin/tool"
  proj "$D/cwd" .build Package.swift
  proj "$D/rel" .build Package.swift; echo t > "$D/rel/.build/debug/rel"; age "$D/rel/.build"; ln -sf ../../Developer/rel/.build/debug/rel "$HOME/bin/rel"
  proj "$D/script" .build Package.swift; printf '#!/bin/bash\nexec ~/Developer/script/.build/debug/s "$@"\n' > "$HOME/bin/script"
  proj "$D/config" .build Package.swift; printf '{"mcpServers":{"a":{"command":"%s/config/.build/debug/a"}}}\n' "$D" > "$HOME/.claude.json"
  proj "$D/archive/old" .build Package.swift
  proj "$D/skipme" .build Package.swift
  proj "$D/tracked" .build Package.swift; (cd "$D/tracked" && git init -q . && git add -f .build/debug/out.o && git commit -qm t && echo .build > .gitignore); age "$D/tracked/.build"
  proj "$D/notignored" .build Package.swift; (cd "$D/notignored" && git init -q .)
  proj "$D/ignored" .build Package.swift; (cd "$D/ignored" && git init -q . && echo .build > .gitignore)
  proj "$D/brokengit" .build Package.swift; echo "gitdir: /nowhere/x" > "$D/brokengit/.git"
  mkdir -p "$D/symlink" "$HOME/real/.build/debug"; echo x > "$D/symlink/Package.swift"; echo keep > "$HOME/real/.build/debug/f"; ln -s "$HOME/real/.build" "$D/symlink/.build"
  # a damaged repository, one that cannot be read, and one whose index has other letter case
  proj "$D/nohead" .build Package.swift; (cd "$D/nohead" && git init -q . && rm .git/HEAD)
  proj "$D/locked" .build Package.swift; (cd "$D/locked" && git init -q . && echo .build > .gitignore && chmod 000 .git)
  proj "$D/icase" .build Package.swift; (cd "$D/icase" && git init -q . && echo .build > .gitignore && git update-index --add --cacheinfo "100644,$(echo k | git hash-object -w --stdin),.Build/k")
  # a damaged repository inside a healthy one, and a parent folder whose letter case differs
  proj "$D/outer/in" .build Package.swift; (cd "$D/outer" && git init -q . && echo .build > .gitignore && cd in && git init -q . && rm .git/HEAD)
  proj "$D/parent/sub" .build Package.swift; (cd "$D/parent" && git init -q . && echo .build > .gitignore && git update-index --add --cacheinfo "100644,$(echo k | git hash-object -w --stdin),Sub/.build/k")
  # packages are repositories: a clean one goes, one that holds work of its own stays
  git init -q "$TMPD/pkg.src"; (cd "$TMPD/pkg.src" && echo a > a && git add a && git commit -qm a)
  for n in clean untracked commit stash broken filter hidden tagged noremote worktree detached; do
    proj "$D/pkg-$n" .build Package.swift; git clone -q "$TMPD/pkg.src" "$D/pkg-$n/.build/checkouts" 2>/dev/null
    (cd "$D/pkg-$n/.build/checkouts" && case "$n" in untracked) echo w > w ;; commit) git commit -q --allow-empty -m mine ;; stash) echo b > a; git stash -q ;;
      broken) rm .git/HEAD ;; filter) git config filter.x.clean "touch $TMPD/filter-ran"; echo "* filter=x" > .git/info/attributes; touch a ;;
      tagged) git commit -q --allow-empty -m mine; git tag mine ;; noremote) git remote remove origin; git tag all ;;
      worktree) git worktree add -q --detach "$TMPD/wt" && git -C "$TMPD/wt" commit -q --allow-empty -m mine ;;
      detached) git checkout -q --detach; git tag v1 ;;
      hidden) echo w > w; git config status.showUntrackedFiles no ;; esac)
    age "$D/pkg-$n/.build"
  done
  # as SwiftPM does it: a commit that only its copy of the remote has on a branch
  proj "$D/pinned" .build Package.swift; git clone -q --mirror "$TMPD/pkg.src" "$D/pinned/.build/copy" && git clone -q --shared "$D/pinned/.build/copy" "$D/pinned/.build/checkouts"
  (cd "$TMPD/pkg.src" && git commit -q --allow-empty -m later); git -C "$D/pinned/.build/copy" fetch -q
  git -C "$D/pinned/.build/checkouts" checkout -q --detach "$(git -C "$TMPD/pkg.src" rev-parse HEAD)"; age "$D/pinned/.build"
  rm -rf "$TMPD/pkg.src" "$TMPD/wt"
  proj "$D/back\\slash" .build Package.swift
  proj "$J/aaaa1111/tmp/w" .build Package.swift
  proj "$J/bbbb2222/tmp/w" .build Package.swift
  printf 'skip\t~/Developer/skipme\t\t\t\n' > "$HOME/.config/mac-disk-space/build-folders.local.tsv"
}
# the tool looks at the birth time too; touch to an earlier date moves it back with the other
aged_ok() { [ -z "$(find "$1" -newerBt 2021-01-01 -print -quit)" ]; }

build_world
aged_ok "$D/swift/.build" && ok || bad "touch does not age the birth time, so these tests cannot tell old from new"

before="$(find "$HOME" | sort | shasum)"
out="$(run scan)"; rc=$?
[ "$rc" -eq 0 ] && ok || bad "scan exits $rc: $out"
[ "$(find "$HOME" | sort | shasum)" = "$before" ] && ok || bad "scan changed something"
field() { printf '%s\n' "$out" | awk -F'\t' -v a="$1" -v b="$2" -v n="$3" '$1 == a && $2 == b { print $n }'; }
[ "$(field group build 3)" = 9 ] && ok || bad "build plan has $(field group build 3) folders, want 9: $out"
[ "$(field group lean 3)" = 1 ] && [ "$(field group node 3)" = 1 ] && ok || bad "lean or node is not a group of its own"
for w in "no-project-file 2" "recent 1" "packaged 1" "in-use 6" "skipped 1" "git-tracked 3" "git-not-ignored 1" "git-unknown 4" "unsaved-work 9" "odd-name 1" "job-open 1"; do
  set -- $w; [ "$(field held "$1" 3)" = "$2" ] && ok || bad "held $1: $(field held "$1" 3), want $2"
done
printf '%s\n' "$out" | grep -q "^reason${T}lean${T}.lake${T}" && ok || bad "no reason for .lake"
plan="$(field group build 5)"; lean="$(field group lean 5)"
shown="$(run show "$plan" | cut -f2)"
for p in swift make xcode ignored; do printf '%s\n' "$shown" | grep -q "^$D/$p/" && ok || bad "$p is not in the plan"; done
printf '%s\n' "$shown" | grep -qF 'with\ space\;x' && ok || bad "an unsafe path is not escaped: $shown"
printf '%s\n' "$shown" | grep -q "^$J/bbbb2222/" && ok || bad "the ended job is not in the plan"

[ ! -e "$TMPD/filter-ran" ] && ok || bad "the scan ran a filter of a package"

# between the plan and the deletion, one folder was used again and one became tracked
echo new > "$D/make/.build/debug/again.o"
(cd "$D/ignored" && git add -f .build/debug/out.o)
dout="$(run delete "$plan")"; rc=$?
[ "$rc" -eq 0 ] && ok || bad "delete exits $rc: $dout"
d() { printf '%s\n' "$dout" | awk -F'\t' -v a="$1" -v b="$2" '$1 == a && (b == "" || $2 == b) { print $NF }'; }
[ "$(d deleted '')" = 7 ] && ok || bad "deleted $(d deleted ''), want 7: $dout"
[ "$(d held recent)" = 1 ] && [ "$(d held git-tracked)" = 1 ] && ok || bad "changed folders were not held: $dout"
for p in "$D/swift/.build" "$D/with space;x/.build" "$D/xcode/DerivedData" "$D/pkg-clean/.build" "$D/pkg-detached/.build" "$D/pinned/.build" "$J/bbbb2222/tmp/w/.build"; do [ ! -e "$p" ] && ok || bad "$p is still there"; done
for p in "$D/swift/Package.swift" "$D/make/.build" "$D/lean/.lake" "$D/node/node_modules" "$D/nomark/.build" "$D/notxcode/DerivedData" "$D/recent/.build" \
    "$D/packaged/.build/App.dmg" "$D/open/.build" "$D/linked/.build" "$D/cwd/.build" "$D/rel/.build" "$D/script/.build" "$D/config/.build" "$D/archive/old/.build" "$D/skipme/.build" "$D/tracked/.build" \
    "$D/notignored/.build" "$D/ignored/.build" "$D/brokengit/.build" "$D/nohead/.build" "$D/locked/.build" "$D/icase/.build" "$D/pkg-untracked/.build" "$D/pkg-commit/.build" "$D/pkg-stash/.build" "$D/pkg-broken/.build" "$D/pkg-filter/.build" "$D/pkg-hidden/.build" "$D/pkg-tagged/.build" "$D/pkg-noremote/.build" "$D/pkg-worktree/.build" "$D/outer/in/.build" "$D/parent/sub/.build" "$D/back\\slash/.build" "$D/symlink/.build" "$HOME/real/.build/debug/f" "$J/aaaa1111/tmp/w/.build"; do
  [ -e "$p" ] && ok || bad "$p was deleted"
done
printf '%s\n' "$dout" | grep -q "^free_gb_before$T" && printf '%s\n' "$dout" | grep -q "^free_gb_after$T" && ok || bad "no free space before and after"

# lean is deleted only with its own plan
run delete "$lean" >/dev/null; [ ! -e "$D/lean/.lake" ] && [ -e "$D/node/node_modules" ] && ok || bad "the lean plan deleted the wrong group"

# a plan is bound to this tool, this account and a day, and can name nothing else
build_world; plan="$(run scan | awk -F'\t' '$1 == "group" && $2 == "build" { print $5 }')"
refused() { run delete "$1" >/dev/null 2>&1; [ $? -eq 64 ] && ok || bad "$2 was not refused"; }
printf 'hello\n' > "$TMPD/x.plan"; refused "$TMPD/x.plan" "a file that is no plan"
refused "$TMPD/none" "a missing plan"
awk -F'\t' 'BEGIN { OFS = FS } NR == 1 { $3 = 0 } { print }' "$plan" > "$TMPD/zero.plan"; refused "$TMPD/zero.plan" "a plan that keeps nothing recent"
# a repository named in the environment is not asked
git init -q "$TMPD/other"; out="$(GIT_DIR="$TMPD/other/.git" run scan)"
[ "$(field held git-tracked 3)" = 3 ] && [ "$(field held git-unknown 3)" = 4 ] && ok || bad "GIT_DIR changes the answer: $out"
ln -s "$plan" "$TMPD/l.plan"; refused "$TMPD/l.plan" "a link to a plan"
awk -F'\t' 'BEGIN { OFS = FS } NR == 1 { $4 = $4 - 90000 } { print }' "$plan" > "$TMPD/old.plan"; refused "$TMPD/old.plan" "a plan of yesterday"
for l in "1$T" "x[\$(touch $TMPD/ran)]$T$D/swift/.build" "$T$D/swift/.build" "1${T}swift/.build" "1$T$D/swift/.build${T}x"; do
  { head -1 "$plan"; printf '%s\n' "$l"; } > "$TMPD/bad.plan"; refused "$TMPD/bad.plan" "a plan with the line $l"
  run show "$TMPD/bad.plan" >/dev/null 2>&1; [ $? -eq 64 ] && ok || bad "show accepts the line $l"
done
[ ! -e "$TMPD/ran" ] && ok || bad "a plan ran a command"
mkdir -p "$HOME/Documents/p/.build" "$HOME/Library/CloudStorage/Dropbox/p/.build"; echo x > "$HOME/Documents/p/Package.swift"; echo x > "$HOME/Library/CloudStorage/Dropbox/p/Package.swift"
{ head -1 "$plan"; for p in "$HOME/Documents/p/.build" "$HOME/Library/CloudStorage/Dropbox/p/.build" "$HOME" / "$D" "$D/swift" "$D/swift/../swift/.build" "$D/symlink/.build" "$D/node/node_modules" "$D/recent/.build"; do printf '1\t%s\n' "$p"; done; } > "$TMPD/edited.plan"
e="$(run delete "$TMPD/edited.plan")"
printf '%s\n' "$e" | grep -q "^deleted${T}0$" && ok || bad "an edited plan deleted something: $e"
for p in "$HOME/Documents/p/.build" "$HOME/Library/CloudStorage/Dropbox/p/.build" "$D/swift/.build" "$D/node/node_modules" "$HOME/real/.build/debug/f"; do [ -e "$p" ] && ok || bad "an edited plan deleted $p"; done

# what cannot be told holds everything back
BUILD_CLEAR_CLAUDE="$TMPD/stub/none" run scan | grep -q "^held${T}job-unknown${T}2$" && ok || bad "jobs are planned although the unfinished ones are not known"
BUILD_CLEAR_LSOF=/usr/bin/false run scan >/dev/null 2>&1; [ $? -eq 2 ] && ok || bad "scan goes on without the open files"
BUILD_CLEAR_LSOF=/usr/bin/false run delete "$plan" >/dev/null 2>&1; [ $? -eq 2 ] && [ -e "$D/swift/.build" ] && ok || bad "delete goes on without the open files"
chmod 000 "$HOME/.claude.json"; run scan >/dev/null 2>&1; a=$?; run delete "$plan" >/dev/null 2>&1; b=$?; chmod 600 "$HOME/.claude.json"
[ "$a$b" = 22 ] && [ -e "$D/swift/.build" ] && ok || bad "an unreadable setting is passed over ($a $b)"
for p in "$HOME/Library/LaunchAgents" "$HOME/.codex"; do
  mkdir -p "$p"; chmod 000 "$p"; run delete "$plan" >/dev/null 2>&1; a=$?; chmod 700 "$p"
  [ "$a" = 2 ] && [ -e "$D/swift/.build" ] && ok || bad "a folder of settings that cannot be searched is passed over: $p ($a)"
done
L="$HOME/.config/mac-disk-space/build-folders.local.tsv"
chmod 000 "$HOME/.config/mac-disk-space"; run scan >/dev/null 2>&1; a=$?; run delete "$plan" >/dev/null 2>&1; b=$?; chmod 700 "$HOME/.config/mac-disk-space"
[ "$a$b" = 22 ] && [ -e "$D/skipme/.build" ] && ok || bad "a list in a folder that cannot be searched is passed over ($a $b)"
planned() { run scan 2>/dev/null | awk -F'\t' '$1 == "group" && $2 == "build" { print $5 }' | { read -r f; run show "$f"; }; }
# a skip line in other letter case, and one for something inside a build folder
printf 'root\t~/developer\t\t\t\nskip\t~/developer/SWIFT\t\t\t\nskip\t~/Developer/make/.build/debug\t\t\t\n' > "$L"
planned > "$TMPD/p"; grep -qE "/(swift|make)/" "$TMPD/p" && bad "a skip line is passed over: $(cat "$TMPD/p")" || ok
[ "$(sort "$TMPD/p" | uniq -d | wc -l)" -eq 0 ] && ! grep -q "/developer/" "$TMPD/p" && ok || bad "a root in other letter case is searched again"
# a name that is not ASCII, listed by the real lsof in a C locale
rm "$L"; proj "$D/中文 專案 👨‍👩‍👧" .build Package.swift; exec 7< "$D/中文 專案 👨‍👩‍👧/.build/debug/out.o"
LC_ALL=C BUILD_CLEAR_LSOF=lsof run scan 2>/dev/null > "$TMPD/s"; exec 7<&-
[ "$(awk -F'\t' '$1 == "held" && $2 == "in-use" { print $3 }' "$TMPD/s")" = 5 ] && ok || bad "an open file with a Chinese path is not seen: $(cat "$TMPD/s")"
# opened after the deletion began: the open files are listed again
build_world; plan="$(run scan | awk -F'\t' '$1 == "group" && $2 == "build" { print $5 }')"
printf '#!/bin/bash\necho x >> "%s"\necho n/dev/null\n[ "$(wc -l < "%s")" -lt 2 ] || echo "n%s/swift/.build/debug/x"\n' "$TMPD/calls" "$TMPD/calls" "$D" > "$TMPD/stub/lsof2"
chmod +x "$TMPD/stub/lsof2"
BUILD_CLEAR_LSOF="$TMPD/stub/lsof2" BUILD_CLEAR_REFRESH=0 run delete "$plan" >/dev/null 2>&1
[ "$(wc -l < "$TMPD/calls")" -gt 2 ] && [ -e "$D/swift/.build" ] && ok || bad "a folder opened after the deletion began was deleted"
# what claude answers when it is not one whole list
for j in '' '{"id": "x"}' '[{"id": "x"' '[2027-01-01] error' '[{"name": "x", "kind": "background"}]'; do
  printf '#!/bin/bash\nprintf %%s %q\n' "$j" > "$TMPD/stub/claude2"; chmod +x "$TMPD/stub/claude2"
  BUILD_CLEAR_CLAUDE="$TMPD/stub/claude2" run scan | grep -q "^held${T}job-unknown${T}1$" && ok || bad "the answer '$j' is taken for a list of jobs"
done
build_world; plan="$(run scan | awk -F'\t' '$1 == "group" && $2 == "build" { print $5 }')"
for l in "skip${T}Developer${T}${T}${T}" "skip${T}~/x" "folder${T}src/x${T}build${T}a${T}b" "folder${T}*${T}build${T}a${T}b" "skip${T}~/Pr*${T}${T}${T}" "folder${T}x${T}build${T}in:${T}b" "folder${T}x${T}other${T}a${T}b" "folder${T}x${T}build${T}${T}b" "folder${T}x${T}build${T}a${T}" "keep${T}~/x${T}${T}${T}"; do
  printf '%s\n' "$l" > "$L"; run scan >/dev/null 2>&1; a=$?; run delete "$plan" >/dev/null 2>&1; b=$?
  run validate >/dev/null 2>&1; c=$?
  [ "$a$b" = 22 ] && [ "$c" -ne 0 ] && ok || bad "a malformed line was accepted ($a $b $c): $l"
done
[ -e "$D/swift/.build" ] && ok || bad "a run with a malformed list deleted something"
# roots outside the home folder, the home folder itself, and cloud-synced ones
for r in / "~/"; do printf 'root\t%s\t\t\t\n' "$r" > "$L"; run scan >/dev/null 2>&1; [ $? -eq 2 ] && ok || bad "root $r is not malformed"; done
for r in /private/tmp "~/." "~/Library" "~/Library/CloudStorage/Dropbox"; do
  printf 'root\t%s\t\t\t\n' "$r" > "$L"; run scan 2>/dev/null | awk -F'\t' '$1 == "root" { print $2 }' | sort > "$TMPD/roots"
  [ "$(cat "$TMPD/roots")" = "$(printf '%s\n%s' "$J" "$D" | sort)" ] && ok || bad "root $r was searched: $(tr '\n' ' ' < "$TMPD/roots")"
done
rm "$L"
# a cloud-synced folder linked into a root is not followed; DAYS is a whole number
ln -s "$HOME/Library/CloudStorage/Dropbox/p" "$D/cloudlink"
run scan | awk -F'\t' '$1 == "group" && $2 == "build" { print $5 }' | { read -r f; run show "$f"; } | grep -q Dropbox && bad "a link into the cloud was followed" || ok
for a in 0 -1 x 1.5 ""; do run scan "$a" >/dev/null 2>&1; [ $? -eq 64 ] && ok || bad "scan accepts DAYS '$a'"; done
run >/dev/null 2>&1; [ $? -eq 64 ] && ok || bad "no subcommand should exit 64"
# a run that is stopped says what it had done
build_world; for i in $(seq 1 60); do proj "$D/many$i" .build Package.swift; done
plan="$(run scan | awk -F'\t' '$1 == "group" && $2 == "build" { print $5 }')"
/bin/bash "$TOOL" delete "$plan" > "$TMPD/stopped" & i=$!
while kill -0 "$i" 2>/dev/null && [ "$(ls -d "$D"/many*/.build 2>/dev/null | wc -l)" -gt 55 ]; do sleep 0.1; done
kill "$i"; wait "$i"; rc=$?
[ "$rc" -eq 143 ] && ok || bad "a stopped run exits $rc"
left="$(ls -d "$D"/many*/.build | wc -l)"; n="$(sed -n "s/^deleted$T//p" "$TMPD/stopped")"
[ "$left" -gt 0 ] && [ "${n:-0}" -gt 0 ] && ok || bad "a stopped run does not report: left $left, $(cat "$TMPD/stopped")"
# without the folder of background jobs the others are still found
mv "$J" "$J.away"; planned | grep -q "/swift/" && ok || bad "nothing is found without ~/.claude/jobs"; mv "$J.away" "$J"
# a folder that cannot be deleted is reported
chmod u-w "$D/swift/.build/debug"; plan="$(run scan | awk -F'\t' '$1 == "group" && $2 == "build" { print $5 }')"
e="$(run delete "$plan")"; rc=$?; [ "$rc" -eq 2 ] && printf '%s\n' "$e" | grep -q "^failed$T$D/swift/.build" && ok || bad "a failed deletion is not reported ($rc): $e"
run validate | grep -q valid && ok || bad "the shipped list does not validate"

echo "test_build_clear: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
