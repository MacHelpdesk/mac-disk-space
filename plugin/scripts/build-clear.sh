#!/bin/bash
# build-clear — find build folders that can be made again from source, and delete the ones
# the user agreed to.
#
#   build-clear.sh scan [DAYS]   look for them (only reads). Tab separated lines:
#                                  root     PATH            a place that was searched
#                                  group    NAME COUNT GB PLAN
#                                                           what can be deleted; PLAN is a
#                                                           file that names the folders
#                                  reason   GROUP FOLDER TEXT
#                                  held     WHY COUNT       found, but left alone
#                                DAYS (default 7): a folder changed in the last DAYS days
#                                is left alone. May take several minutes. Exit 2: a list
#                                could not be read or is malformed
#   build-clear.sh show PLAN     the folders of a plan, largest first: size in MB, path
#   build-clear.sh delete PLAN   delete the folders of a plan. Everything scan checked is
#                                checked again for each folder right before it is deleted.
#                                Prints deleted, held WHY and failed lines, then
#                                free_gb_before and free_gb_after. Exit 2: a folder could
#                                not be deleted. Exit 64: refused
#   build-clear.sh validate      check build-folders.tsv and the personal additions
#
# A folder is deleted only when all of these hold. The list is closed, and whatever cannot
# be told counts as not holding:
#   its name is on the list, and the file that makes it is beside it (or inside, for in:)
#   it is a real folder in one of the roots, not a symlink, and not below a folder named
#     archive or archived, and not on a skip line
#   it is not cloud-synced
#   git tracks nothing in it, and in a git repository git ignores it
#   no git repository inside it holds changes, a stash or commits that no remote has
#   it holds no packaged product (.dmg .pkg .mcpb .ipa .xcarchive)
#   nothing in it changed in the last DAYS days
#   no process of this account has a file in it open, and no link or setting listed in
#     references() names it
#   in ~/.claude/jobs: the background job it belongs to has ended
#
# The lists are ../data/build-folders.tsv and, for a person's own additions,
# ~/.config/mac-disk-space/build-folders.local.tsv.

# shellcheck source=disk-space.sh
. "$(dirname "$0")/disk-space.sh"

# a repository named from outside would be asked instead of the folder's own
unset ${!GIT_@}

LIST="${BUILD_CLEAR_LIST:-$HERE/../data/build-folders.tsv}"
LOCAL_LIST="${BUILD_CLEAR_LOCAL_LIST:-$HOME/.config/mac-disk-space/build-folders.local.tsv}"
JOBS_DIR="$HOME/.claude/jobs"
PLAN_MAGIC="mac-disk-space-build-plan-1"
PLAN_HOURS=24
TAB='	'

# read_lists: fill ROOTS, SKIPS and the FOLDER_* arrays. Status 2 when a list is missing,
# unreadable or holds a malformed line: a skip line that was lost would delete too much.
ROOTS=(); SKIPS=(); FOLDER_NAME=(); FOLDER_GROUP=(); FOLDER_MARK=(); FOLDER_WHY=()
read_lists() {
  local f text line n type name group mark why bad=0 p
  for f in "$LIST" "$LOCAL_LIST"; do
    if [ ! -e "$f" ] && [ ! -L "$f" ] && [ "$f" = "$LOCAL_LIST" ]; then
      # missing, or inside a folder this account cannot search?
      p="$(dirname "$f")"
      while [ ! -d "$p" ] && [ ! -L "$p" ] && [ "$p" != / ] && [ "$p" != . ]; do p="$(dirname "$p")"; done
      [ -x "$p" ] && continue
      echo "$f: $p cannot be searched" >&2; return 2
    fi
    text="$(cat < "$f" 2>/dev/null)" || { echo "$f: cannot be read" >&2; return 2; }
    n=0
    while IFS= read -r line; do
      n=$((n + 1))
      case "$line" in '#'*|'') continue ;; esac
      # by hand: read with IFS set to a tab merges the empty fields
      case "$line" in *"$TAB"*"$TAB"*"$TAB"*"$TAB"*) ;; *) echo "$f:$n: needs 5 tab-separated fields" >&2; bad=1; continue ;; esac
      type="${line%%"$TAB"*}"; line="${line#*"$TAB"}"
      name="${line%%"$TAB"*}"; line="${line#*"$TAB"}"
      group="${line%%"$TAB"*}"; line="${line#*"$TAB"}"
      mark="${line%%"$TAB"*}"; why="${line#*"$TAB"}"
      case "$type" in
        root|skip)
          case "$name" in '~/'?*) p="$HOME/${name#\~/}" ;; /?*) p="$name" ;; *) echo "$f:$n: $type needs a path that starts with ~/ or /" >&2; bad=1; continue ;; esac
          case "$name" in *[*?[]*) echo "$f:$n: $type takes one path, no pattern" >&2; bad=1; continue ;; esac
          if [ "$type" = root ]; then ROOTS[${#ROOTS[@]}]="$p"; else SKIPS[${#SKIPS[@]}]="${p%/}"; fi ;;
        folder)
          case "$name" in ''|.|..|*/*|*[*?[]*) echo "$f:$n: not a folder name: $name" >&2; bad=1; continue ;; esac
          case "$group" in build|lean|node) ;; *) echo "$f:$n: unknown group: $group" >&2; bad=1; continue ;; esac
          case "$mark" in ''|,*|*,|*,,*|*/*|*[*?[]*) echo "$f:$n: needs the files that must be beside the folder" >&2; bad=1; continue ;; esac
          case ",$mark," in *,in:,*) echo "$f:$n: in: needs a name" >&2; bad=1; continue ;; esac
          [ -n "$why" ] || { echo "$f:$n: empty reason" >&2; bad=1; continue; }
          n2=${#FOLDER_NAME[@]}
          FOLDER_NAME[$n2]="$name"; FOLDER_GROUP[$n2]="$group"; FOLDER_MARK[$n2]="$mark"; FOLDER_WHY[$n2]="$why" ;;
        *) echo "$f:$n: unknown type: $type" >&2; bad=1 ;;
      esac
    done < <(printf '%s\n' "$text")
  done
  [ "$bad" -eq 0 ] || return 2
  for p in ${SKIPS[@]+"${SKIPS[@]}"}; do [ -e "$p" ] || echo "$p: a skip line names it, but it does not exist" >&2; done
  if [ "${#ROOTS[@]}" -eq 0 ] || [ "${#FOLDER_NAME[@]}" -eq 0 ]; then echo "the lists name no root or no folder" >&2; return 2; fi
}

# real_roots: REAL_ROOTS, the roots that exist, resolved. A root must be inside the home
# folder and not be it, and may neither be nor hold nor lie in a cloud-synced folder.
REAL_ROOTS=()
real_roots() {
  local r p home; home="$(physical "$HOME")"
  for r in "${ROOTS[@]}"; do
    [ -d "$r" ] || continue
    p="$(physical "$r")"
    case "$p" in "$home"/?*) ;; *) echo "$r: not inside the home folder; not searched" >&2; continue ;; esac
    [ "$p" -ef "$r" ] && [ "$(cloud_relation "$p")" = none ] || { echo "$r: cloud-synced, or where it leads cannot be told; not searched" >&2; continue; }
    # the same place again, perhaps in other letter case, or a part of one
    for r in ${REAL_ROOTS[@]+"${REAL_ROOTS[@]}"}; do has_ancestor "$p" "$r" && continue 2; done
    REAL_ROOTS[${#REAL_ROOTS[@]}]="$p"
  done
  return 0
}

# references: the links, small scripts and settings that may run something from a build
# folder. Closed list; the settings of other projects are not on it. Status 1 when one of
# them cannot be read: what it names is then not known.
references() {
  local d l f bad=0 links
  for d in "$HOME/bin" "$HOME/.local/bin" /usr/local/bin /opt/homebrew/bin; do
    [ -d "$d" ] || continue
    { [ -r "$d" ] && [ -x "$d" ]; } || { echo "$d: cannot be read" >&2; bad=1; continue; }
    # all at once: these folders can hold hundreds, and this runs again during a deletion
    links=()
    for l in "$d"/*; do [ -L "$l" ] && links[${#links[@]}]="$l"; done
    if [ "${#links[@]}" -gt 0 ]; then
      readlink "${links[@]}" || bad=1
      readlink -f "${links[@]}" 2>/dev/null   # fails for a link to nothing, which runs nothing
    fi
    find "$d" -maxdepth 1 -type f -size -200 -exec cat {} + || bad=1
    echo
  done
  for f in "$HOME/Library/LaunchAgents"/*.plist; do
    [ -f "$f" ] || continue
    # a file that is no property list is taken as it is
    plutil -convert xml1 -o - "$f" 2>/dev/null || cat < "$f" || bad=1
  done
  for f in "$HOME/.claude.json" "$HOME/.claude/settings.json" "$HOME/.codex/config.toml" \
      "$HOME/Library/Application Support/Claude/claude_desktop_config.json" \
      "$HOME/.zshrc" "$HOME/.zprofile" "$HOME/.zshenv" "$HOME/.bashrc" "$HOME/.bash_profile"; do
    [ -f "$f" ] || continue
    cat < "$f" || bad=1
    echo
  done
  return "$bad"
}

# job_ids FILE: the ids in what `claude agents --json` printed, one per line. Status 1
# unless it is one JSON array in which every entry has an id; an interactive session has
# none, and no job folder.
job_ids() {
  osascript -l JavaScript - "$1" <<'JS' 2>/dev/null
function run(argv) {
  ObjC.import("Foundation");
  const text = ObjC.unwrap($.NSString.stringWithContentsOfFileEncodingError(argv[0], $.NSUTF8StringEncoding, null));
  const list = JSON.parse(text);
  if (!Array.isArray(list)) throw new Error("no array");
  const ids = ["#"];
  for (const e of list) {
    if (typeof e.id === "string" && e.id !== "") ids.push(e.id);
    else if (e.kind !== "interactive") throw new Error("an entry without an id");
    if (typeof e.sessionId === "string") ids.push(e.sessionId);
  }
  return ids.join("\n");
}
JS
}

# live_state: what uses a folder now, in $CTX: links and settings, open files, and the
# background jobs that have not ended. Taken again during a deletion.
LIVE_AT=0
live_state() {
  local st
  references > "$CTX/refs" || { echo "the links and settings above could not be read, so what they use is not known" >&2; return 1; }
  # UTF-8, because in the C locale lsof prints a name that is not ASCII as \x escapes. lsof
  # exits 1 on any warning; above that it was stopped and its list is not whole.
  LC_ALL=en_US.UTF-8 ${BUILD_CLEAR_LSOF:-lsof} -nP -w -u "$(id -u)" -Fn > "$CTX/lsof" 2>/dev/null; st=$?
  [ "$st" -le 1 ] && LC_ALL=C sed -n 's/^n\//\//p' "$CTX/lsof" > "$CTX/open" && [ -s "$CTX/open" ] || { echo "the open files could not be listed" >&2; return 1; }
  # Without an answer, no job folder is deleted.
  if [ -d "$JOBS_DIR" ]; then
    rm -f "$CTX/jobs"
    run_limited 60 "$CTX/agents" ${BUILD_CLEAR_CLAUDE:-claude} agents --json && job_ids "$CTX/agents" > "$CTX/ids" && mv "$CTX/ids" "$CTX/jobs"
  fi
  LIVE_AT=$SECONDS
}

# context DAYS: what the checks compare against, in $CTX
context() {
  CTX="$TMPD/ctx"; mkdir "$CTX" || return 1
  printf '%s\n' "$1" > "$CTX/days"
  touch -t "$(date -v-"$1"d +%Y%m%d%H%M.%S)" "$CTX/since" || return 1
  live_state
}

git_ro() { GIT_OPTIONAL_LOCKS=0 LC_ALL=C git -c core.fsmonitor=false -c core.hooksPath=/dev/null "$@"; }

# unsaved_work REPO: a git repository inside a build folder holds something that is nowhere
# else: a changed or new file, a stash, or a commit no remote branch or tag has. Packages
# are repositories too, so only this keeps a folder. Also when git cannot tell.
unsaved_work() {
  local out
  out="$(git_ro -C "$1" status --porcelain --ignore-submodules=none 2>/dev/null)" && [ -z "$out" ] || return 0
  git_ro -C "$1" rev-parse -q --verify refs/stash >/dev/null 2>&1 && return 0
  out="$(git_ro -C "$1" log -1 --format=%H HEAD --branches --not --remotes --tags 2>/dev/null)" && [ -z "$out" ] || return 0
  return 1
}

# check PATH: set WHY to empty when PATH may be deleted, else to the reason it is left
# alone; GROUP is the group of its name. With REFRESH
# set, the open files and the jobs are listed again when that was 5 s or longer ago.
REFRESH=""
check() {
  local p="$1" dir name i m hit root job out rel
  WHY=""; GROUP=""
  # lsof escapes a backslash, so a path that holds one could not be looked up there
  case "$p" in *[[:cntrl:]\\]*) WHY=odd-name; return ;; esac
  dir="${p%/*}"; name="${p##*/}"
  { [ -d "$p" ] && [ ! -L "$p" ]; } || { WHY=gone; return; }
  [ "$(physical "$p")" = "$p" ] || { WHY=outside; return; }
  hit=""
  for root in "${REAL_ROOTS[@]}"; do case "$p" in "$root"/*) hit=1 ;; esac; done
  [ -n "$hit" ] || { WHY=outside; return; }
  case "$(lower "$p/")" in */archive/*|*/archived/*) WHY=skipped; return ;; esac
  # the disk ignores case; a folder that holds a skipped one is left alone too
  hit="$(lower "$p/")"
  for m in ${SKIPS[@]+"${SKIPS[@]}"}; do
    for out in "$m" "$(physical "$m")"; do
      [ -n "$out" ] || continue
      out="$(lower "${out%/}/")"
      case "$hit" in "$out"*) WHY=skipped; return ;; esac
      case "$out" in "$hit"*) WHY=skipped; return ;; esac
    done
  done
  hit=""
  for ((i = 0; i < ${#FOLDER_NAME[@]}; i++)); do
    [ "${FOLDER_NAME[$i]}" = "$name" ] || continue
    IFS=',' read -r -a marks <<< "${FOLDER_MARK[$i]}"
    for m in "${marks[@]}"; do
      case "$m" in in:*) [ -e "$p/${m#in:}" ] ;; *) [ -f "$dir/$m" ] ;; esac && { hit=1; GROUP="${FOLDER_GROUP[$i]}"; }
    done
  done
  [ -n "$hit" ] || { WHY=no-project-file; return; }
  [ "$(cloud_relation "$p")" = none ] || { WHY=cloud; return; }
  if out="$(git_ro -C "$dir" rev-parse --is-inside-work-tree 2>&1)"; then
    [ "$out" = true ] || { WHY=git-unknown; return; }
    out="$(git_ro -C "$dir" ls-files -- ":(icase,literal)$name" 2>/dev/null)" || { WHY=git-unknown; return; }
    [ -z "$out" ] || { WHY=git-tracked; return; }
    git_ro -C "$dir" check-ignore -q -- "./$name" 2>/dev/null || { WHY=git-not-ignored; return; }
  else
    case "$out" in "fatal: not a git repository (or any "*) ;; *) WHY=git-unknown; return ;; esac
    # git says the same of a repository that is damaged or cannot be read
    m="$dir"
    while :; do
      { [ -x "${m:-/}" ] && [ ! -e "$m/.git" ] && [ ! -L "$m/.git" ]; } || { WHY=git-unknown; return; }
      [ -n "$m" ] || break
      m="${m%/*}"
    done
  fi
  # One walk for three questions. The first packaged product or recent file ends it; before
  # that it names the git repositories inside. -newerBm: made here after that moment, for
  # copies that keep an old date.
  out="$(mktemp "$CTX/walk.XXXXXX")" || { WHY=unreadable; return; }
  find -x "$p" \( -iname '*.dmg' -o -iname '*.pkg' -o -iname '*.mcpb' -o -iname '*.ipa' -o -iname '*.xcarchive' \
    -o \( ! -name .git \( -newer "$CTX/since" -o -newerBm "$CTX/since" \) \) \) -print0 -quit -o -name .git -print0 > "$out" 2>/dev/null || WHY=unreadable
  while [ -z "$WHY" ] && IFS= read -r -d '' m; do
    case "$(lower "$m")" in
      */.git) unsaved_work "${m%/*}" && WHY=unsaved-work ;;
      *.dmg|*.pkg|*.mcpb|*.ipa|*.xcarchive) WHY=packaged ;;
      *) WHY=recent ;;
    esac
  done < "$out"
  rm -f "$out"
  [ -z "$WHY" ] || return
  # Last, right before a deletion: what is in use now. The walk above can take a while.
  if [ -n "$REFRESH" ] && [ $((SECONDS - LIVE_AT)) -ge "${BUILD_CLEAR_REFRESH:-5}" ]; then live_state 2>/dev/null || { WHY=in-use-unknown; return; }; fi
  m="$(lower "$(physical "$JOBS_DIR")")"; out="$(lower "$p")"
  if [ -n "$m" ]; then
    case "$out" in
      "$m"/*)
        job="${out#"$m"/}"; job="${job%%/*}"
        [ -f "$CTX/jobs" ] || { WHY=job-unknown; return; }
        grep -qiF -- "$job" "$CTX/jobs" && { WHY=job-open; return; } ;;
    esac
  fi
  # without a / at the end: a process may have the folder itself as its working directory
  grep -aqiF -- "$p" "$CTX/open" && { WHY=in-use; return; }
  rel="${p#"$(physical "$HOME")"/}"
  for m in "$p" "$HOME/$rel" "~/$rel" "\$HOME/$rel" "\${HOME}/$rel"; do grep -aqiF -- "$m" "$CTX/refs" && { WHY=in-use; return; }; done
}

# stop_walks: the walks run in the background, so a scan stopped from outside ends them
WALKS=()
stop_walks() { [ "${#WALKS[@]}" -eq 0 ] || kill "${WALKS[@]}" 2>/dev/null; }

# worker CTX PATH...: check each PATH, one line each in a file of its own: why (or ok),
# group, size in KB, path
worker() {
  local p kb out; CTX="$1"; shift
  read_lists 2>/dev/null || exit 2
  real_roots 2>/dev/null
  out="$(mktemp "$CTX/out.XXXXXX")" || exit 2
  for p in "$@"; do
    check "$p"
    kb=0
    if [ -z "$WHY" ]; then
      kb="$(du -skx "$p" 2>/dev/null)" && kb="${kb%%"$TAB"*}" || WHY=unreadable
    fi
    case "$WHY" in odd-name) p="" ;; esac
    printf '%s\t%s\t%s\t%s\n' "${WHY:-ok}" "$GROUP" "${kb:-0}" "$p" >> "$out" || exit 2
  done
}

scan() {
  local days="$1" root g i n kb plans names=()
  read_lists || return 2
  real_roots
  context "$days" || return 2
  for ((i = 0; i < ${#FOLDER_NAME[@]}; i++)); do names=(${names[@]+"${names[@]}"} -o -name "${FOLDER_NAME[$i]}"); done
  ON_STOP=stop_walks
  # one walk per root, at the same time: each can take minutes
  for root in ${REAL_ROOTS[@]+"${REAL_ROOTS[@]}"}; do
    printf 'root\t%s\n' "$root"
    find -x "$root" -type d \( \( -name .git -o -iname archive -o -iname archived \) -prune -o \( -name '' "${names[@]}" \) -prune -print0 \) 2>/dev/null > "$CTX/found.${#WALKS[@]}" &
    WALKS[${#WALKS[@]}]=$!
  done
  for i in ${WALKS[@]+"${WALKS[@]}"}; do wait "$i" || echo "some folders could not be searched; the result may be incomplete" >&2; done
  WALKS=()
  # one root may lie in another
  cat /dev/null "$CTX"/found.[0-9]* 2>/dev/null | LC_ALL=C sort -zu > "$CTX/found"
  if [ -s "$CTX/found" ]; then
    xargs -0 -n 20 -P 6 /bin/bash "$0" _worker "$CTX" < "$CTX/found" &
    CURRENT_PID=$!
    wait "$CURRENT_PID"; i=$?; CURRENT_PID=""
    [ "$i" -eq 0 ] || { echo "a check stopped early; nothing is planned" >&2; return 2; }
    cat "$CTX"/out.* > "$CTX/all"
    n="$(tr -cd '\000' < "$CTX/found" | wc -c)"; [ "$n" -eq "$(wc -l < "$CTX/all")" ] || { echo "not every folder was checked; nothing is planned" >&2; return 2; }
  else
    : > "$CTX/all"
  fi
  plans="$(mktemp -d "${TMPDIR:-/tmp}/mac-disk-space-plan.XXXXXX")" || return 2
  for g in build lean node; do
    awk -F'\t' -v g="$g" '$1 == "ok" && $2 == g { sub(/^[^\t]*\t[^\t]*\t/, ""); print }' "$CTX/all" | sort -t "$TAB" -k1,1rn > "$CTX/$g"
    n="$(wc -l < "$CTX/$g" | tr -d ' ')"; kb="$(awk -F'\t' '{ s += $1 } END { printf "%d", s }' "$CTX/$g")"
    if [ "$n" -gt 0 ]; then
      { printf '%s\t%s\t%s\t%s\n' "$PLAN_MAGIC" "$g" "$days" "$(date +%s)"; cat "$CTX/$g"; } > "$plans/$g.plan" || return 2
      printf 'group\t%s\t%s\t%s\t%s\n' "$g" "$n" "$((kb * 1024 / GB))" "$plans/$g.plan"
      for ((i = 0; i < ${#FOLDER_NAME[@]}; i++)); do [ "${FOLDER_GROUP[$i]}" = "$g" ] && printf 'reason\t%s\t%s\t%s\n' "$g" "${FOLDER_NAME[$i]}" "${FOLDER_WHY[$i]}"; done
    else
      printf 'group\t%s\t0\t0\t\n' "$g"
    fi
  done
  rmdir "$plans" 2>/dev/null
  awk -F'\t' '$1 != "ok" { c[$1]++ } END { for (w in c) printf "held\t%s\t%d\n", w, c[w] }' "$CTX/all" | sort
}

# open_plan PLAN: check its first line; set P_GROUP and P_DAYS
open_plan() {
  local magic made now
  [ -f "$1" ] && [ ! -L "$1" ] && [ -O "$1" ] || { echo "$1: not a plan of this account" >&2; return 64; }
  IFS="$TAB" read -r magic P_GROUP P_DAYS made < "$1"
  [ "$magic" = "$PLAN_MAGIC" ] || { echo "$1: not a plan" >&2; return 64; }
  case "$P_GROUP" in build|lean|node) ;; *) echo "$1: unknown group" >&2; return 64 ;; esac
  case "$P_DAYS" in ''|0*|?????*) echo "$1: not a plan" >&2; return 64 ;; esac
  case "$made" in ''|0*|?????????????*) echo "$1: not a plan" >&2; return 64 ;; esac
  case "$P_DAYS$made" in *[!0-9]*) echo "$1: not a plan" >&2; return 64 ;; esac
  now="$(date +%s)"
  [ $((now - made)) -ge 0 ] && [ $((now - made)) -le $((PLAN_HOURS * 3600)) ] || { echo "$1: older than $PLAN_HOURS hours; scan again" >&2; return 64; }
  # every other line: a size and an absolute path. The size is used in arithmetic.
  LC_ALL=C awk -F'\t' 'NR > 1 && !(NF == 2 && $1 ~ /^[0-9]+$/ && length($1) < 16 && $2 ~ /^\//) { bad = 1 } END { exit bad }' "$1" || { echo "$1: not a plan" >&2; return 64; }
}

free_gb() { df -k /System/Volumes/Data 2>/dev/null | awk -v g="$GB" 'NR == 2 { printf "%d", $4 * 1024 / g }'; }

# delete_report: what was done so far, also when the run is stopped
DELETED=0
DELETING=""
delete_report() {
  ON_STOP=""
  if [ -n "$DELETING" ]; then
    if [ -e "$DELETING" ] || [ -L "$DELETING" ]; then printf 'failed\t%q\n' "$DELETING"; else DELETED=$((DELETED + 1)); fi
  fi
  printf 'deleted\t%s\n' "$DELETED"
  sort "$TMPD/held" | uniq -c | awk '{ printf "held\t%s\t%d\n", $2, $1 }'
  printf 'free_gb_after\t%s\n' "$(free_gb)"
}

delete_plan() {
  local line p failed=0
  # checked and used from a copy, so that it cannot change in between
  { [ -f "$1" ] && [ ! -L "$1" ] && [ -O "$1" ] && cp "$1" "$TMPD/plan"; } || { echo "$1: not a plan of this account" >&2; return 64; }
  open_plan "$TMPD/plan" || return $?
  read_lists || return 2
  real_roots
  context "$P_DAYS" || return 2
  printf 'free_gb_before\t%s\n' "$(free_gb)"
  : > "$TMPD/held"
  ON_STOP=delete_report
  REFRESH=1
  while IFS= read -r line; do
    p="${line#*"$TAB"}"
    check "$p"
    [ -z "$WHY" ] && [ "$GROUP" != "$P_GROUP" ] && WHY=other-group
    if [ -n "$WHY" ]; then printf '%s\n' "$WHY" >> "$TMPD/held"; continue; fi
    # -x: never into another volume mounted inside
    DELETING="$p"
    /bin/rm -rfx -- "$p" 2>/dev/null
    if [ -e "$p" ] || [ -L "$p" ]; then failed=$((failed + 1)); printf 'failed\t%q\n' "$p"; else DELETED=$((DELETED + 1)); fi
    DELETING=""
  done < <(tail -n +2 "$TMPD/plan")
  delete_report
  [ "$failed" -eq 0 ] || return 2
}

usage() { sed -n '2,/^$/p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 64; }
case "${1:-}" in
  _worker) shift; worker "$@"; exit $? ;;
  scan)
    [ "$#" -le 2 ] || { echo "scan takes DAYS" >&2; exit 64; }
    [ "$#" -eq 2 ] || set -- scan 7
    case "$2" in ''|0*|*[!0-9]*|?????*) echo "scan: DAYS is a whole number from 1 to 9999" >&2; exit 64 ;; esac
    tmpdir; scan "$2"; exit $? ;;
  show)
    [ "$#" -eq 2 ] || usage
    open_plan "$2" || exit $?
    tail -n +2 "$2" | while IFS= read -r line; do
      p="${line#*"$TAB"}"; if is_unsafe "$p"; then p="$(printf '%q' "$p")"; fi
      printf '%s\t%s\n' "$((10#${line%%"$TAB"*} / 1000))" "$p"
    done ;;
  delete) [ "$#" -eq 2 ] || usage; tmpdir; delete_plan "$2"; exit $? ;;
  validate) read_lists && echo "build folder lists are valid" ;;
  *) usage ;;
esac
