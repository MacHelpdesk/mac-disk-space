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
    if [ ! -e "$f" ] && [ ! -L "$f" ] && [ "$f" = "$LOCAL_LIST" ]; then continue; fi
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
          if [ "$type" = root ]; then ROOTS[${#ROOTS[@]}]="$p"; else SKIPS[${#SKIPS[@]}]="${p%/}"; fi ;;
        folder)
          case "$name" in ''|.|..|*/*|*[*?[]*) echo "$f:$n: not a folder name: $name" >&2; bad=1; continue ;; esac
          case "$group" in build|lean|node) ;; *) echo "$f:$n: unknown group: $group" >&2; bad=1; continue ;; esac
          case "$mark" in ''|,*|*,|*,,*|*/*|*[*?[]*) echo "$f:$n: needs the files that must be beside the folder" >&2; bad=1; continue ;; esac
          [ -n "$why" ] || { echo "$f:$n: empty reason" >&2; bad=1; continue; }
          n2=${#FOLDER_NAME[@]}
          FOLDER_NAME[$n2]="$name"; FOLDER_GROUP[$n2]="$group"; FOLDER_MARK[$n2]="$mark"; FOLDER_WHY[$n2]="$why" ;;
        *) echo "$f:$n: unknown type: $type" >&2; bad=1 ;;
      esac
    done < <(printf '%s\n' "$text")
  done
  [ "$bad" -eq 0 ] || return 2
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
    REAL_ROOTS[${#REAL_ROOTS[@]}]="$p"
  done
  return 0
}

# references: the links, small scripts and settings that may run something from a build
# folder. Closed list; the settings of other projects are not on it. A setting this account cannot read is named on stderr.
references() {
  local d l f
  for d in "$HOME/bin" "$HOME/.local/bin" /usr/local/bin /opt/homebrew/bin; do
    [ -d "$d" ] || continue
    for l in "$d"/*; do
      if [ -L "$l" ]; then readlink "$l"; readlink -f "$l"
      elif [ -f "$l" ] && [ -n "$(find "$l" -size -200 2>/dev/null)" ]; then cat < "$l"; fi
    done
  done
  for f in "$HOME/Library/LaunchAgents"/*.plist; do [ -f "$f" ] && plutil -convert xml1 -o - "$f" 2>/dev/null; done
  for f in "$HOME/.claude.json" "$HOME/.claude/settings.json" "$HOME/.codex/config.toml" \
      "$HOME/Library/Application Support/Claude/claude_desktop_config.json" \
      "$HOME/.zshrc" "$HOME/.zprofile" "$HOME/.zshenv" "$HOME/.bashrc" "$HOME/.bash_profile"; do
    [ -f "$f" ] || continue
    cat < "$f" || echo "$f: cannot be read; what it names is not known" >&2
  done
  return 0
}

# context DAYS: what the checks compare against, in $CTX
context() {
  CTX="$TMPD/ctx"; mkdir "$CTX" || return 1
  printf '%s\n' "$1" > "$CTX/days"
  touch -t "$(date -v-"$1"d +%Y%m%d%H%M.%S)" "$CTX/since" || return 1
  references > "$CTX/refs"
  # open files, by the name the system knows them under. lsof exits 1 on any warning
  ${BUILD_CLEAR_LSOF:-lsof} -nP -w -u "$(id -u)" -Fn 2>/dev/null | sed -n 's/^n\//\//p' | sort -u > "$CTX/open"
  [ -s "$CTX/open" ] || { echo "the open files could not be listed" >&2; return 1; }
  # Background jobs that have not ended. Without an answer, no job folder is deleted.
  if [ -d "$JOBS_DIR" ]; then
    run_limited 60 "$CTX/jobs" ${BUILD_CLEAR_CLAUDE:-claude} agents --json && grep -q '^ *\[' "$CTX/jobs" || rm -f "$CTX/jobs"
  fi
}

git_ro() { GIT_OPTIONAL_LOCKS=0 LC_ALL=C git -c core.fsmonitor=false -c core.hooksPath=/dev/null "$@"; }

# check PATH: set WHY to empty when PATH may be deleted, else to the reason it is left
# alone; GROUP is the group of its name. Cheap checks first.
check() {
  local p="$1" dir name i m hit root job out rel
  WHY=""; GROUP=""
  case "$p" in *[[:cntrl:]]*) WHY=odd-name; return ;; esac
  dir="${p%/*}"; name="${p##*/}"
  { [ -d "$p" ] && [ ! -L "$p" ]; } || { WHY=gone; return; }
  [ "$(physical "$p")" = "$p" ] || { WHY=outside; return; }
  hit=""
  for root in "${REAL_ROOTS[@]}"; do case "$p" in "$root"/*) hit=1 ;; esac; done
  [ -n "$hit" ] || { WHY=outside; return; }
  case "$(lower "$p/")" in */archive/*|*/archived/*) WHY=skipped; return ;; esac
  for m in ${SKIPS[@]+"${SKIPS[@]}"}; do
    for out in "$m" "$(physical "$m")"; do [ -n "$out" ] && case "$p/" in "$out"/*) WHY=skipped; return ;; esac; done
  done
  hit=""
  for ((i = 0; i < ${#FOLDER_NAME[@]}; i++)); do
    [ "${FOLDER_NAME[$i]}" = "$name" ] || continue
    GROUP="${FOLDER_GROUP[$i]}"
    IFS=',' read -r -a marks <<< "${FOLDER_MARK[$i]}"
    for m in "${marks[@]}"; do
      case "$m" in in:*) [ -e "$p/${m#in:}" ] && hit=1 ;; *) [ -f "$dir/$m" ] && hit=1 ;; esac
    done
  done
  [ -n "$hit" ] || { WHY=no-project-file; return; }
  [ "$(cloud_relation "$p")" = none ] || { WHY=cloud; return; }
  case "$p" in
    "$(physical "$JOBS_DIR")"/*)
      job="${p#"$(physical "$JOBS_DIR")"/}"; job="${job%%/*}"
      [ -f "$CTX/jobs" ] || { WHY=job-unknown; return; }
      grep -qF -- "$job" "$CTX/jobs" && { WHY=job-open; return; } ;;
  esac
  if out="$(git_ro -C "$dir" rev-parse --is-inside-work-tree 2>&1)"; then
    [ "$out" = true ] || { WHY=git-unknown; return; }
    out="$(git_ro -C "$dir" ls-files -- "./$name" 2>/dev/null)" || { WHY=git-unknown; return; }
    [ -z "$out" ] || { WHY=git-tracked; return; }
    git_ro -C "$dir" check-ignore -q -- "./$name" 2>/dev/null || { WHY=git-not-ignored; return; }
  else
    case "$out" in "fatal: not a git repository (or any "*) ;; *) WHY=git-unknown; return ;; esac
  fi
  # without a / at the end: a process may have the folder itself as its working directory
  grep -qF -- "$p" "$CTX/open" && { WHY=in-use; return; }
  rel="${p#"$(physical "$HOME")"/}"
  for m in "$p" "$HOME/$rel" "~/$rel" "\$HOME/$rel" "\${HOME}/$rel"; do grep -aqiF -- "$m" "$CTX/refs" && { WHY=in-use; return; }; done
  # One walk for both questions; the first hit decides the reason.
  # -newerBm: made here after that moment, for copies that keep an old date
  out="$(find -x "$p" \( -iname '*.dmg' -o -iname '*.pkg' -o -iname '*.mcpb' -o -iname '*.ipa' -o -iname '*.xcarchive' \
    -o -newer "$CTX/since" -o -newerBm "$CTX/since" \) -print -quit 2>/dev/null)" || { WHY=unreadable; return; }
  case "$(lower "$out")" in
    '') ;;
    *.dmg|*.pkg|*.mcpb|*.ipa|*.xcarchive) WHY=packaged ;;
    *) WHY=recent ;;
  esac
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
  cat /dev/null "$CTX"/found.[0-9]* > "$CTX/found" 2>/dev/null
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
  case "$P_DAYS$made" in *[!0-9]*|'') echo "$1: not a plan" >&2; return 64 ;; esac
  now="$(date +%s)"
  [ $((now - made)) -ge 0 ] && [ $((now - made)) -le $((PLAN_HOURS * 3600)) ] || { echo "$1: older than $PLAN_HOURS hours; scan again" >&2; return 64; }
}

free_gb() { df -k /System/Volumes/Data 2>/dev/null | awk -v g="$GB" 'NR == 2 { printf "%d", $4 * 1024 / g }'; }

# delete_report: what was done so far, also when the run is stopped
DELETED=0
delete_report() {
  ON_STOP=""
  printf 'deleted\t%s\n' "$DELETED"
  sort "$TMPD/held" | uniq -c | awk '{ printf "held\t%s\t%d\n", $2, $1 }'
  printf 'free_gb_after\t%s\n' "$(free_gb)"
}

delete_plan() {
  local line p failed=0
  open_plan "$1" || return $?
  cp "$1" "$TMPD/plan" || return 1
  read_lists || return 2
  real_roots
  context "$P_DAYS" || return 2
  printf 'free_gb_before\t%s\n' "$(free_gb)"
  : > "$TMPD/held"
  ON_STOP=delete_report
  while IFS= read -r line; do
    p="${line#*"$TAB"}"
    check "$p"
    [ -z "$WHY" ] && [ "$GROUP" != "$P_GROUP" ] && WHY=other-group
    if [ -n "$WHY" ]; then printf '%s\n' "$WHY" >> "$TMPD/held"; continue; fi
    # -x: never into another volume mounted inside
    /bin/rm -rfx -- "$p" 2>/dev/null
    if [ -e "$p" ] || [ -L "$p" ]; then failed=$((failed + 1)); printf 'failed\t%q\n' "$p"; else DELETED=$((DELETED + 1)); fi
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
      printf '%s\t%s\n' "$((${line%%"$TAB"*} / 1000))" "$p"
    done ;;
  delete) [ "$#" -eq 2 ] || usage; tmpdir; delete_plan "$2"; exit $? ;;
  validate) read_lists && echo "build folder lists are valid" ;;
  *) usage ;;
esac
