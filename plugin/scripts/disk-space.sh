#!/bin/bash
# disk-space — measure where the space of this Mac's internal disk went, and look the
# result up in a knowledge base of known problems.
#
#   disk-space.sh probe              print what can be measured, one signal=value per line
#   disk-space.sh sizes [MIN_GB]     size of each candidate location in whole GB, tab
#                                    separated: size (or not-measured), kind, path,
#                                    command, reason, origin, online-only GB (cloud-sync
#                                    rows only), printed as measured in candidate-list
#                                    order. Each location gets at most 60 s, the run
#                                    at most 300 s; a path holding a shell metacharacter
#                                    or a control character is printed with printf %q and
#                                    its kind prefixed with unsafe_. Exit 2: a candidate
#                                    list could not be read, so locations are missing
#   disk-space.sh match [FILE]       known problems these signals fit (id, evidence status,
#                                    origin, title; tab separated). Without a file it runs
#                                    the probe. Exit 3: no match.
#   disk-space.sh list               every known problem
#   disk-space.sh show ID            one problem: symptoms, cause, fixes, what does not work
#   disk-space.sh validate           check problems.json, candidates.tsv and the personal
#                                    additions; exit 1 on any malformed line or entry
#   disk-space.sh candidates [PATH]  every valid candidate line, shipped and personal:
#                                    origin, path, kind, command, reason (tab separated).
#                                    Origin is shipped, local, or override when
#                                    DISK_SPACE_CANDIDATES names another list. A line for
#                                    a cloud-synced folder never carries a command.
#                                    A malformed line is reported on stderr and skipped.
#                                    With PATH, only the lines whose path expands (~ and *,
#                                    as sizes expands them) to PATH. Exit 3: none, 64:
#                                    PATH is empty or more than one argument was given,
#                                    2: a list could not be read. A PATH holding a shell
#                                    metacharacter has its kind prefixed with unsafe_
#   disk-space.sh acts-on PATH       which folder each cleaning command of PATH would act
#                                    on, asked from the tool itself: status, folder,
#                                    command (tab separated). Status: same, elsewhere,
#                                    cloud (a cloud-synced folder), unknown. Runs only the
#                                    tool's own query, never the cleaning command. Exit 3:
#                                    PATH has no command to run, 64 and 2 as candidates
#   disk-space.sh online-only PATH   make the downloaded files under PATH online-only.
#                                    PATH must be a location on the candidate list, inside
#                                    iCloud Drive or a Dropbox folder, the two services
#                                    verified on macOS 27.3. Prints
#                                    online_only_done, online_only_failed and
#                                    online_only_skipped. Exit 64: refused, 2: a file failed
#
# Every subcommand except online-only only reads; none deletes a file, changes a
# setting or starts a backup. online-only removes local copies whose cloud copy stays.
# What the skill may change is decided in plugin/skills/disk-space/SKILL.md.
#
# Nothing here parses text that changes with the system language.
#
# The knowledge base is ../data/problems.json. A person's own additions go in
# ~/.config/mac-disk-space/problems.local.json; see README.md.

set -u

HERE="$(cd "$(dirname "$0")" && pwd)"
KB="${DISK_SPACE_KB:-$HERE/../data/problems.json}"
LOCAL_KB="${DISK_SPACE_LOCAL_KB:-$HOME/.config/mac-disk-space/problems.local.json}"
KBJS="$HERE/kb.js"
CANDIDATES="${DISK_SPACE_CANDIDATES:-$HERE/../data/candidates.tsv}"
LOCAL_CANDIDATES="${DISK_SPACE_LOCAL_CANDIDATES:-$HOME/.config/mac-disk-space/candidates.local.tsv}"

TMPD=""
CURRENT_PID=""
cleanup() { [ -n "$TMPD" ] && rm -rf "$TMPD"; }
# A run stopped from outside (the caller's time limit, Ctrl-C) stops the measurement in
# progress too, instead of leaving it to finish on its own.
# ON_STOP names a function that prints what a stopped subcommand had already done.
ON_STOP=""
stop_child() {
  if [ -n "$CURRENT_PID" ]; then
    local i=0
    kill "$CURRENT_PID" 2>/dev/null
    # a child that ignores TERM gets 2 s, then KILL, so stopping never hangs
    while kill -0 "$CURRENT_PID" 2>/dev/null && [ "$i" -lt 20 ]; do sleep 0.1; i=$((i + 1)); done
    kill -9 "$CURRENT_PID" 2>/dev/null
    wait "$CURRENT_PID" 2>/dev/null
  fi
  CURRENT_PID=""
  [ -n "$ON_STOP" ] && "$ON_STOP"
  ON_STOP=""
}
trap cleanup EXIT
trap 'stop_child; exit 143' TERM
trap 'stop_child; exit 130' INT
# One temporary directory per run, created in the main shell before any subcommand runs:
# a directory created inside $(...) or a pipeline would live only in that subshell and
# the EXIT trap would never see it. An explicit template makes mktemp honour TMPDIR.
# One temporary directory per run. This tool is used when the disk is nearly full, so a
# directory that cannot be created stops the run with that reason instead of every
# measurement silently coming back empty.
tmpdir() {
  [ -n "$TMPD" ] && return 0
  TMPD="$(mktemp -d "${TMPDIR:-/tmp}/disk-space.XXXXXX" 2>/dev/null)" || {
    TMPD=""
    echo "disk-space: cannot create a temporary directory in ${TMPDIR:-/tmp} (is the disk full?)" >&2
    exit 1
  }
}

kb() { osascript -l JavaScript "$KBJS" "$@"; }

# check_candidates ORIGIN FILE: print valid lines as ORIGIN<TAB>line, report the
# others on stderr. Exit 1 when a line was malformed. Kinds are a closed list; the
# command field must be empty for personal, cloud-sync and system, because the skill
# runs no command for those rows.
check_candidates() {
  local text st dir
  if [ ! -e "$2" ]; then
    # Missing, or hidden behind a folder this account cannot search? Look at the nearest
    # folder that does exist.
    dir="$(dirname "$2")"
    [ -L "$2" ] && { echo "$2: a link whose target cannot be reached" >&2; return 2; }
    while [ ! -d "$dir" ] && [ "$dir" != / ] && [ "$dir" != . ]; do
      [ -L "$dir" ] && { echo "$2: $dir is a link whose target cannot be reached" >&2; return 2; }
      dir="$(dirname "$dir")"
    done
    [ -x "$dir" ] || { echo "$2: $dir cannot be searched" >&2; return 2; }
    [ "$1" = local ] && return 0
    echo "$2: the shipped candidate list is missing" >&2; return 2
  fi
  [ -f "$2" ] || { echo "$2: not a regular file" >&2; return 2; }
  # Read first, parse after: status 1 below then only ever means a malformed line, and
  # awk never sees a file name (it takes one holding "=" for a variable assignment).
  text="$(cat < "$2")" || { echo "$2: cannot be read" >&2; return 2; }
  printf '%s\n' "$text" | awk -F'\t' -v origin="$1" -v file="$2" '
    /^#/ || /^[[:space:]]*$/ { next }
    {
      why = ""
      if (NF != 4) why = "needs 4 tab-separated fields, has " NF
      else if ($1 == "") why = "empty path"
      else if ($2 !~ /^(cache|download|build|personal|cloud-sync|system)$/) why = "unknown kind \"" $2 "\""
      else if ($3 != "" && $2 ~ /^(personal|cloud-sync|system)$/) why = "kind " $2 " must have an empty command"
      else if ($4 == "") why = "empty reason"
      if (why != "") { printf "%s:%d: malformed candidate (%s)\n", file, NR, why > "/dev/stderr"; bad = 1; next }
      print origin "\t" $0
    }
    END { exit bad }
  '
  st=$?
  [ "$st" -le 1 ] && return "$st"
  echo "$2: reading it failed" >&2
  return 2
}

# is_unsafe PATH: it holds a shell metacharacter or a control character. Closed list.
is_unsafe() {
  case "$1" in
    *[\$\`\;\|\&\<\>\\\"\'\!\*\?\[\]\(\)\{\}]*|*[[:cntrl:]]*) return 0 ;;
  esac
  return 1
}

lower() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }

# load_cloud_roots: the folders whose content syncs to a cloud service, one per line, in
# lower case (the disk ignores case), each as written and with its symlinks resolved.
# This list is closed: ~/Library/CloudStorage, ~/Library/Mobile Documents, and the
# folders older clients made: ~/Dropbox*, ~/OneDrive*, ~/Google Drive*.
CLOUD_ROOTS=""
load_cloud_roots() {
  [ -n "$CLOUD_ROOTS" ] && return 0
  local d
  CLOUD_ROOTS="$(for d in "$HOME/Library/CloudStorage" "$HOME/Library/Mobile Documents" \
      "$HOME/Dropbox"* "$HOME/OneDrive"* "$HOME/Google Drive"*; do
    printf '%s\n' "$d"
    [ -d "$d" ] && physical "$d"
  done | tr '[:upper:]' '[:lower:]')"
}

# cloud_relation PATH: inside (in a cloud-synced folder, or that folder), holds (it holds
# one), unresolved (it exists and where it leads cannot be told), or none
cloud_relation() {
  local real root p
  load_cloud_roots
  real="$(physical "$1")"
  if [ -z "$real" ] && { [ -e "$1" ] || [ -L "$1" ]; }; then echo unresolved; return; fi
  for p in "$1" "$real"; do
    [ -n "$p" ] || continue
    p="$(lower "${p%/}")"
    while IFS= read -r root; do
      case "$p/" in "$root/"*) echo inside; return ;; esac
      case "$root/" in "$p/"*) echo holds; return ;; esac
    done <<EOF_CLOUD
$CLOUD_ROOTS
EOF_CLOUD
  done
  echo none
}

# guard KIND PATH COMMAND: set GUARD_KIND and GUARD_COMMAND to what may be handed out for
# PATH. Whatever a list says, a cloud-synced folder is cloud-sync, and a folder that holds
# one or whose target is unknown is the user's own decision; neither has a command.
# Returns 1 when a command was taken away.
guard() {
  GUARD_KIND="$1"; GUARD_COMMAND="$3"
  case "$1" in cache|download|build) ;; *) return 0 ;; esac
  case "$(cloud_relation "$2")" in
    none) return 0 ;;
    inside) GUARD_KIND=cloud-sync ;;
    *) GUARD_KIND=personal ;;
  esac
  GUARD_COMMAND=""
  [ -z "$3" ]
}

# split_line LINE: L_ORIGIN, L_PATTERN, L_KIND, L_COMMAND, L_REASON, and L_GLOB, the
# pattern with ~ replaced. By hand: read with IFS set to a tab merges consecutive tabs,
# which would move the reason into the empty command field.
split_line() {
  local line="$1" TAB='	'
  L_ORIGIN="${line%%"$TAB"*}"; line="${line#*"$TAB"}"
  L_PATTERN="${line%%"$TAB"*}"; line="${line#*"$TAB"}"
  L_KIND="${line%%"$TAB"*}"; line="${line#*"$TAB"}"
  L_COMMAND="${line%%"$TAB"*}"; L_REASON="${line#*"$TAB"}"
  L_GLOB="$L_PATTERN"
  case "$L_GLOB" in '~'*) L_GLOB="$HOME${L_GLOB#\~}" ;; esac
}

# guarded_list: the candidate lines, each with the kind and command that may be handed
# out. A * line loses its command when any folder it expands to may not have one.
# With the argument report, a line that lost its command is also named on stderr.
# Returns what candidates returned; 1 too when report named a line.
guarded_list() {
  local all rc line p oldifs="$IFS" took
  all="$(candidates)"; rc=$?
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    split_line "$line"; took=""
    IFS='
'
    for p in $L_GLOB; do
      IFS="$oldifs"
      guard "$L_KIND" "$p" "$L_COMMAND" || { took=yes; break; }
    done
    IFS="$oldifs"
    if [ -n "$took" ]; then
      L_KIND="$GUARD_KIND"; L_COMMAND=""
      if [ "${1:-}" = report ]; then
        echo "$L_PATTERN: a command is not allowed here, this folder is synced to a cloud service, holds one that is, or leads to an unknown place" >&2
        [ "$rc" -eq 0 ] && rc=1
      fi
    fi
    printf '%s\t%s\t%s\t%s\t%s\n' "$L_ORIGIN" "$L_PATTERN" "$L_KIND" "$L_COMMAND" "$L_REASON" || return 2
  done < <(printf '%s\n' "$all")
  return $rc
}

candidates() {
  # 1: a malformed line was left out; 2: a list could not be read, so lines are missing
  local rc=0 st=0 origin=shipped
  [ -n "${DISK_SPACE_CANDIDATES:-}" ] && ! [ "$CANDIDATES" -ef "$HERE/../data/candidates.tsv" ] && origin=override
  check_candidates "$origin" "$CANDIDATES" || rc=$?
  check_candidates local "$LOCAL_CANDIDATES" || st=$?
  [ "$st" -gt "$rc" ] && rc=$st
  return $rc
}

# candidate_for PATH: the candidate lines whose path pattern expands to PATH, expanded
# the way sizes expands it, with the kind and command that may be handed out for PATH.
# 3: every list was read and no line matched; 2: a list could not be read or the line
# could not be printed.
candidate_for() {
  local want="$1" all line p oldifs="$IFS" found=3 mark=""
  is_unsafe "$want" && mark=unsafe_
  all="$(candidates)"; [ $? -le 1 ] || return 2
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    split_line "$line"
    IFS='
'
    for p in $L_GLOB; do
      [ "$p" = "$want" ] || continue
      IFS="$oldifs"
      guard "$L_KIND" "$want" "$L_COMMAND"
      printf '%s\t%s\t%s\t%s\t%s\n' "$L_ORIGIN" "$L_PATTERN" "$mark$GUARD_KIND" "$GUARD_COMMAND" "$L_REASON" || return 2
      found=0; break
    done
    IFS="$oldifs"
  done < <(printf '%s\n' "$all")
  return $found
}

# is_listed PATH: PATH is one of the locations the candidate lists expand to
is_listed() {
  local all line p oldifs="$IFS" hit=1
  all="$(candidates 2>/dev/null)"
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    split_line "$line"
    IFS='
'
    for p in $L_GLOB; do [ "$p" -ef "$1" ] && { hit=0; break; }; done
    IFS="$oldifs"
    [ "$hit" -eq 0 ] && return 0
  done < <(printf '%s\n' "$all")
  return 1
}

# query_for COMMAND: set QUERY to the command that prints the folder COMMAND cleans, asked
# from the same tool. Exact commands only; this list is closed, any other is unknown.
query_for() {
  case "$1" in
    'uv cache prune') QUERY=(uv cache dir) ;;
    'pip cache purge') QUERY=(pip cache dir) ;;
    'npm cache clean --force') QUERY=(npm config get cache) ;;
    'brew cleanup --prune=all') QUERY=(brew --cache) ;;
    *) return 1 ;;
  esac
}

ACTS_ON_LIMIT=20
acts_on() {
  local want="$1" rows st line status place found=3 n=0
  rows="$(candidate_for "$want")"; st=$?
  [ "$st" -eq 0 ] || return "$st"
  while IFS= read -r line; do
    split_line "$line"
    # an unsafe_ kind is none of these three, so such a path is never asked about
    case "$L_KIND" in cache|download|build) ;; *) continue ;; esac
    [ -n "$L_COMMAND" ] || continue
    found=0; status=unknown; place=""; n=$((n + 1))
    if query_for "$L_COMMAND" && run_limited "$ACTS_ON_LIMIT" "$TMPD/acts.$n" "${QUERY[@]}" 2>/dev/null; then
      place="$(cat "$TMPD/acts.$n")"
      case "$place" in
        *[[:cntrl:]]*|[!/]*|'') place="" ;;
        *)
          # the same folder by its identity, not its spelling
          if [ "$(cloud_relation "$place")" != none ]; then status=cloud
          elif [ "$place" -ef "$want" ]; then status=same
          else status=elsewhere; fi ;;
      esac
    fi
    printf '%s\t%s\t%s\n' "$status" "$place" "$L_COMMAND" || return 2
  done < <(printf '%s\n' "$rows")
  return $found
}

# plist_get FILE KEYPATH: the raw value, or nothing when the key is missing
plist_get() { plutil -extract "$2" raw -o - "$1" 2>/dev/null; }

# source_file VAR CMD...: the override file named in VAR, or the command's output saved
# to a temporary file. Prints the path; prints nothing when the command failed.
source_file() {
  local var="$1"; shift
  eval "local override=\"\${$var:-}\""
  if [ -n "$override" ]; then
    [ -r "$override" ] && echo "$override"
    return
  fi
  tmpdir
  local f="$TMPD/$var"
  "$@" > "$f" 2>/dev/null && echo "$f"
}

GB=1000000000

probe_container() {
  local info apfs ref n i free ceiling nv j role used
  local data=0 vm=0 system=0 preboot=0 recovery=0 seen=""
  info="$(source_file DISK_SPACE_INFO_PLIST diskutil info -plist /)"
  apfs="$(source_file DISK_SPACE_APFS_PLIST diskutil apfs list -plist)"
  [ -n "$info" ] && [ -n "$apfs" ] || return 1
  ref="$(plist_get "$info" APFSContainerReference)"
  n="$(plist_get "$apfs" Containers)"
  [ -n "$ref" ] && [ -n "$n" ] || return 1
  i=0
  while [ "$i" -lt "$n" ]; do
    if [ "$(plist_get "$apfs" "Containers.$i.ContainerReference")" = "$ref" ]; then
      ceiling="$(plist_get "$apfs" "Containers.$i.CapacityCeiling")"
      free="$(plist_get "$apfs" "Containers.$i.CapacityFree")"
      [ -n "$ceiling" ] && [ "$ceiling" -gt 0 ] 2>/dev/null && [ -n "$free" ] || return 1
      echo "container_free_pct=$(( free * 100 / ceiling ))"
      echo "container_free_gb=$(( free / GB ))"
      nv="$(plist_get "$apfs" "Containers.$i.Volumes")"
      j=0
      while [ "$j" -lt "${nv:-0}" ]; do
        role="$(plist_get "$apfs" "Containers.$i.Volumes.$j.Roles.0")"
        used="$(plist_get "$apfs" "Containers.$i.Volumes.$j.CapacityInUse")"
        used="${used:-0}"
        case "$role" in
          Data) data=$((data + used)); seen="$seen Data" ;;
          VM) vm=$((vm + used)); seen="$seen VM" ;;
          System) system=$((system + used)); seen="$seen System" ;;
          Preboot) preboot=$((preboot + used)); seen="$seen Preboot" ;;
          Recovery) recovery=$((recovery + used)); seen="$seen Recovery" ;;
        esac
        j=$((j + 1))
      done
      case "$seen" in *" Data"*) echo "volume_used_gb_Data=$(( data / GB ))" ;; esac
      case "$seen" in *" VM"*) echo "volume_used_gb_VM=$(( vm / GB ))" ;; esac
      case "$seen" in *" System"*) echo "volume_used_gb_System=$(( system / GB ))" ;; esac
      case "$seen" in *" Preboot"*) echo "volume_used_gb_Preboot=$(( preboot / GB ))" ;; esac
      case "$seen" in *" Recovery"*) echo "volume_used_gb_Recovery=$(( recovery / GB ))" ;; esac
      return 0
    fi
    i=$((i + 1))
  done
  return 1
}

probe_purgeable() {
  local f a i
  f="$(source_file DISK_SPACE_CAPACITY osascript -l JavaScript "$HERE/capacity.js")"
  [ -n "$f" ] || return 1
  a="$(sed -n 's/^available=\([0-9][0-9]*\)$/\1/p' "$f")"
  i="$(sed -n 's/^important=\([0-9][0-9]*\)$/\1/p' "$f")"
  [ -n "$a" ] && [ -n "$i" ] || return 1
  if [ "$i" -gt "$a" ]; then echo "purgeable_gb=$(( (i - a) / GB ))"; else echo "purgeable_gb=0"; fi
}

# Snapshot names are YYYY-MM-DD-HHMMSS; the header line above them may be translated.
probe_snapshots() {
  local f
  f="$(source_file DISK_SPACE_SNAPSHOTS tmutil listlocalsnapshotdates /)"
  [ -n "$f" ] || return 1
  echo "local_snapshots=$(grep -cE '^[0-9]{4}-[0-9]{2}-[0-9]{2}-[0-9]{6}$' "$f")"
}

# sysctl prints "total = 40960.00M  used = 36716.00M  free = ...", in MiB.
probe_swap() {
  local f gb
  f="$(source_file DISK_SPACE_SWAP sysctl -n vm.swapusage)"
  [ -n "$f" ] || return 1
  gb="$(awk -v gbytes="$GB" '{
          for (k = 1; k < NF; k++) if ($k == "used" && $(k+1) == "=") {
            v = $(k+2); m = 1048576
            if (v ~ /G$/) m = 1073741824
            sub(/[MG]$/, "", v)
            if (v ~ /^[0-9.]+$/) { printf "%d\n", v * m / gbytes; exit }
          }
        }' "$f")"
  [ -n "$gb" ] || return 1
  echo "swap_used_gb=$gb"
}

LOCATION_LIMIT="${DISK_SPACE_LOCATION_LIMIT:-60}"
RUN_LIMIT="${DISK_SPACE_RUN_LIMIT:-300}"

# run_limited SECONDS OUTFILE CMD...: run the external command CMD in the background,
# writing OUTFILE, and stop it after SECONDS. Returns 0 when it finished in time with
# exit status 0, 1 when it was stopped, 2 when it finished with another status (du
# that could not read part of a folder). CMD must be an external command, not a shell
# function: a function runs in a subshell, and stopping the subshell would leave its
# children running. Bash 3.2 and macOS have no timeout(1), so this polls: every 0.1 s
# for the first second, then every second.
run_limited() {
  local limit="$1" out="$2" pid tenths=0 status; shift 2
  "$@" > "$out" 2>/dev/null &
  pid=$!
  CURRENT_PID="$pid"
  while kill -0 "$pid" 2>/dev/null; do
    if [ "$tenths" -ge $((limit * 10)) ]; then
      kill "$pid" 2>/dev/null
      local w=0
      while kill -0 "$pid" 2>/dev/null && [ "$w" -lt 20 ]; do sleep 0.1; w=$((w + 1)); done
      kill -9 "$pid" 2>/dev/null
      wait "$pid" 2>/dev/null
      CURRENT_PID=""
      return 1
    fi
    if [ "$tenths" -lt 10 ]; then sleep 0.1; tenths=$((tenths + 1))
    else sleep 1; tenths=$((tenths + 10)); fi
  done
  wait "$pid"
  status=$?
  CURRENT_PID=""
  [ "$status" -eq 0 ] && return 0
  return 2
}

# Online-only files have the dataless flag; their size is never used to decide that.
# One find process prints the byte size of each, so stopping it stops the scan.
DATALESS_CMD="find -x"

# emit_row SIZE KIND PATH COMMAND REASON ORIGIN ONLINE_ONLY
emit_row() {
  local kind="$2" path="$3"
  is_unsafe "$path" && { kind="unsafe_$kind"; path="$(printf '%q' "$path")"; }
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$1" "$kind" "$path" "$4" "$5" "$6" "$7"
}

sizes() {
  local min="${1:-1}" started="$SECONDS" origin pattern kind command reason p left
  local kb gb online oldifs du="${DISK_SPACE_DU:-du}" dl="${DISK_SPACE_DATALESS:-}" n=0 t0 lists=0 all
  # A list that could not be read leaves locations out: measure the rest, then exit 2.
  # Kept in memory: a disk too full for a temporary file must not cut the list short.
  all="$(candidates)"; [ $? -ge 2 ] && lists=2
  oldifs="$IFS"
  local line
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    split_line "$line"
    origin="$L_ORIGIN"; pattern="$L_GLOB"; reason="$L_REASON"
    IFS='
'
    for p in $pattern; do
      IFS="$oldifs"
      [ -e "$p" ] || continue
      guard "$L_KIND" "$p" "$L_COMMAND"
      kind="$GUARD_KIND"; command="$GUARD_COMMAND"
      n=$((n + 1)); online=""; t0=$SECONDS
      # one budget per location, shared by du and the online-only scan
      left=$((RUN_LIMIT - (SECONDS - started)))
      [ "$left" -gt "$LOCATION_LIMIT" ] && left="$LOCATION_LIMIT"
      if [ "$left" -le 0 ] || ! run_limited "$left" "$TMPD/du.$n" "$du" -sxk "$p" 2>/dev/null; then
        emit_row not-measured "$kind" "$p" "$command" "$reason" "$origin" ""
        continue
      fi
      kb="$(tail -1 "$TMPD/du.$n" | cut -f1)"
      case "$kb" in ''|*[!0-9]*) emit_row not-measured "$kind" "$p" "$command" "$reason" "$origin" ""; continue ;; esac
      gb=$(( kb * 1024 / GB ))
      [ "$gb" -ge "$min" ] || continue
      if [ "$kind" = cloud-sync ]; then
        left=$((LOCATION_LIMIT - (SECONDS - t0)))
        [ "$left" -gt $((RUN_LIMIT - (SECONDS - started))) ] && left=$((RUN_LIMIT - (SECONDS - started)))
        if [ "$left" -gt 0 ] && { if [ -n "$dl" ]; then run_limited "$left" "$TMPD/dl.$n" "$dl" "$p" 2>/dev/null
             else run_limited "$left" "$TMPD/dl.$n" $DATALESS_CMD "$p" -type f -flags +dataless -exec stat -f %z {} + 2>/dev/null; fi; }; then
          online="$(awk -v g="$GB" '{ s += $1 } END { printf "%d\n", s / g }' "$TMPD/dl.$n")"
        else
          online="not-measured"
        fi
      fi
      emit_row "$gb" "$kind" "$p" "$command" "$reason" "$origin" "$online"
    done
    IFS="$oldifs"
  done < <(printf '%s\n' "$all")
  return $lists
}

# physical PATH: the path with every symlink resolved, or nothing
physical() {
  if [ -d "$1" ]; then (cd "$1" 2>/dev/null && pwd -P)
  elif [ -f "$1" ] && [ ! -L "$1" ]; then
    local d; d="$(cd "$(dirname "$1")" 2>/dev/null && pwd -P)" && printf '%s/%s\n' "$d" "$(basename "$1")"
  fi
}

# The roots whose online-only mechanism was verified (spike 1.2). This list is closed.
online_only_roots() {
  physical "$HOME/Library/Mobile Documents/com~apple~CloudDocs"
  local d
  for d in "$HOME/Library/CloudStorage/Dropbox" "$HOME/Library/CloudStorage/Dropbox-"*; do
    [ -d "$d" ] && physical "$d"
  done
}

online_only() {
  local target real root inside="" f done=0 failed=0 skipped=0
  target="${1:-}"
  [ -n "$target" ] || { echo "usage: $0 online-only PATH" >&2; return 64; }
  real="$(physical "$target")"
  [ -n "$real" ] || { echo "online-only: not a folder or plain file: $target" >&2; return 64; }
  while IFS= read -r root; do
    [ -n "$root" ] || continue
    case "$real/" in "$root/"*) inside=yes ;; esac
  done <<EOF_ROOTS
$(online_only_roots)
EOF_ROOTS
  [ -n "$inside" ] || { echo "online-only: refused, not inside iCloud Drive or Dropbox: $target" >&2; return 64; }
  is_listed "$real" || { echo "online-only: refused, not a location on the candidate list: $target (add it to candidates.local.tsv as cloud-sync first)" >&2; return 64; }
  tmpdir
  # find decides which files are already online-only (one process for the whole folder,
  # not one stat per file). The test hook stands in for the dataless flag by file name.
  local is_dl not_dl
  if [ -n "${DISK_SPACE_DATALESS_TEST:-}" ]; then
    is_dl=(-name "$DISK_SPACE_DATALESS_TEST"); not_dl=(! -name "$DISK_SPACE_DATALESS_TEST")
  else
    is_dl=(-flags +dataless); not_dl=(! -flags +dataless)
  fi
  skipped=$(find -x "$real" -type f "${is_dl[@]}" -print0 2>/dev/null | tr -dc '\000' | wc -c | tr -d ' ')
  : > "$TMPD/evict-list"
  while IFS= read -r -d '' f; do
    # one path per line goes to evict.js, so a name holding a newline cannot be sent
    case "$f" in *'
'*) failed=$((failed + 1)); continue ;; esac
    printf '%s\n' "$f" >> "$TMPD/evict-list"
  done < <(find -x "$real" -type f "${not_dl[@]}" -print0 2>/dev/null)
  : > "$TMPD/evict-out"
  if [ -s "$TMPD/evict-list" ]; then
    # Run in the background and wait, so that a TERM or INT reaches the trap at once:
    # the trap stops evict.js and still prints the counts (online_only_report).
    if [ -n "${DISK_SPACE_EVICT:-}" ]; then
      "$DISK_SPACE_EVICT" < "$TMPD/evict-list" > "$TMPD/evict-out" 2>/dev/null &
    else
      osascript -l JavaScript "$HERE/evict.js" < "$TMPD/evict-list" > "$TMPD/evict-out" 2>/dev/null &
    fi
    CURRENT_PID=$!
    ON_STOP=online_only_report
    wait "$CURRENT_PID" 2>/dev/null
    CURRENT_PID=""; ON_STOP=""
  fi
  online_only_report
  [ "$failed" -eq 0 ] || return 2
}

# online_only_report: print the counts of online_only. Runs inside online_only (normally,
# or from the TERM/INT trap), so it sees that function's done, failed and skipped.
# A file counts as done only when evict.js reported "ok" for that exact listed path, once.
# Every other listed file (reported "fail", not reported, or the step was stopped or
# crashed) counts as failed; lines for paths that were not listed are ignored.
online_only_report() {
  local listed=0 ok_n=0
  if [ -s "$TMPD/evict-list" ]; then
    listed=$(grep -c . "$TMPD/evict-list")
    ok_n=$(awk 'NR == FNR { want[$0] = 1; next }
      /^ok / { p = substr($0, 4); if ((p in want) && !(p in seen)) { seen[p] = 1; n++ } }
      END { print n + 0 }' "$TMPD/evict-list" "$TMPD/evict-out")
  fi
  done=$((done + ok_n))
  failed=$((failed + listed - ok_n))
  echo "online_only_done=$done"
  echo "online_only_failed=$failed"
  echo "online_only_skipped=$skipped"
}

probe() {
  local result=ok
  probe_container || result=partial
  probe_purgeable || result=partial
  probe_snapshots || result=partial
  probe_swap || result=partial
  echo "probe_result=$result"
}

usage() { sed -n '2,/^$/p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 64; }

# candidates needs no temporary directory, so a full disk cannot make a lookup fail
case "${1:-}" in candidates) ;; *) tmpdir ;; esac
case "${1:-}" in
  probe) probe ;;
  # Rows are printed as each location is measured, in the order of the candidate list,
  # so that a run stopped part-way still has the rows it measured. The skill sorts them.
  sizes) sizes "${2:-1}" ;;
  match)
    tmpdir
    if [ -n "${2:-}" ]; then cp "$2" "$TMPD/signals"; else probe > "$TMPD/signals"; fi
    kb match "$KB" "$LOCAL_KB" "$TMPD/signals" > "$TMPD/matched" || exit 1
    cat "$TMPD/matched"
    [ -s "$TMPD/matched" ] || exit 3
    ;;
  list) kb list "$KB" "$LOCAL_KB" ;;
  show) [ -n "${2:-}" ] || { echo "usage: $0 show ID" >&2; exit 64; }; kb show "$KB" "$LOCAL_KB" "$2" ;;
  validate)
    rc=0
    kb validate "$KB" "$LOCAL_KB" || rc=1
    guarded_list report >/dev/null || rc=1
    [ "$rc" -eq 0 ] && echo "candidates are valid"
    exit $rc
    ;;
  candidates)
    # Refused rather than guessed: an empty PATH would list everything, and a PATH split
    # at a space would look up another row, whose command is not the one asked about.
    if [ "$#" -gt 2 ]; then echo "candidates takes one PATH; quote a path that holds spaces" >&2; exit 64; fi
    if [ "$#" -eq 2 ]; then
      [ -n "$2" ] || { echo "candidates: PATH is empty" >&2; exit 64; }
      candidate_for "$2"; exit $?
    fi
    guarded_list; exit 0 ;;
  acts-on)
    if [ "$#" -ne 2 ] || [ -z "$2" ]; then echo "acts-on takes one PATH; quote a path that holds spaces" >&2; exit 64; fi
    acts_on "$2"; exit $? ;;
  online-only) online_only "${2:-}"; exit $? ;;
  *) usage ;;
esac
