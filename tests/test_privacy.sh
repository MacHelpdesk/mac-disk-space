#!/bin/bash
# test_privacy — scripts/check-privacy.sh fails on each kind of personal detail it checks
# and passes on the allowed placeholders. Runs the script inside a throwaway git repo.
set -u
cd "$(dirname "$0")/.." || exit 2
SCRIPT="$PWD/scripts/check-privacy.sh"
TMPD="$(mktemp -d)"
trap 'rm -rf "$TMPD"' EXIT
pass=0; fail=0
ok()  { pass=$((pass+1)); }
bad() { fail=$((fail+1)); echo "FAIL: $1"; }

# check TEXT: run check-privacy.sh in a fresh repo whose only file holds TEXT; print its exit status
check() {
  local r="$TMPD/r$RANDOM$RANDOM"
  mkdir -p "$r/scripts" && cp "$SCRIPT" "$r/scripts/"
  printf '%s\n' "$1" > "$r/file.txt"
  (cd "$r" && git init -q && git add -A) || return 99
  /bin/bash "$r/scripts/check-privacy.sh" >/dev/null 2>&1
  echo $?
}

# check_at PATH TEXT: like check, but the file that holds TEXT is at PATH (relative to the repo)
check_at() {
  local r="$TMPD/p$RANDOM$RANDOM"
  mkdir -p "$r/scripts" "$r/$(dirname "$1")" && cp "$SCRIPT" "$r/scripts/"
  printf '%s\n' "$2" > "$r/$1"
  (cd "$r" && git init -q && git add -A) || return 99
  /bin/bash "$r/scripts/check-privacy.sh" >/dev/null 2>&1
  echo $?
}

# check_color TEXT: like check, but the throwaway repo sets color.ui=always in its git config
check_color() {
  local r="$TMPD/c$RANDOM$RANDOM"
  mkdir -p "$r/scripts" && cp "$SCRIPT" "$r/scripts/"
  printf '%s\n' "$1" > "$r/file.txt"
  (cd "$r" && git init -q && git config color.ui always && git add -A) || return 99
  /bin/bash "$r/scripts/check-privacy.sh" >/dev/null 2>&1
  echo $?
}

# output TEXT: like check, but print what the script wrote (stdout and stderr) instead of its exit status
output() {
  local r="$TMPD/o$RANDOM$RANDOM"
  mkdir -p "$r/scripts" && cp "$SCRIPT" "$r/scripts/"
  printf '%s\n' "$1" > "$r/file.txt"
  (cd "$r" && git init -q && git add -A) || return 99
  /bin/bash "$r/scripts/check-privacy.sh" 2>&1
}

# The samples are built from pieces so that this file itself holds no value the check flags.
U="us""er"; AT="@"; IP="192.168"".1.20"; ID="12345678-1234""-1234-1234-123456789abc"
for text in "created_by: someone <$U${AT}gmail.com>" "mail me at a.b-c${AT}mail.example-isp.tw" "ip $IP" "/Users/$U/Documents/x" "id $ID"; do
  [ "$(check "$text")" = 1 ] && ok || bad "not flagged: $text"
done
[ "$(check "a $U${AT}example.com and b $U${AT}gmail.com")" = 1 ] && ok || bad "an example address hid a real one on the same line"
for text in "contact $U${AT}example.com" "x${AT}sub.example.org" "y${AT}example.net" "ip 192.0.2.10" "/Users/Shared/x" "id 00000000-0000-0000-0000-000000000000" "Refs #9 @ 3 GB" "user${AT}localhost"; do
  [ "$(check "$text")" = 0 ] && ok || bad "flagged an allowed value: $text"
done

# an example domain in the file's path does not hide a real address inside the file (#12)
for path in "docs-a${AT}example.com/file.txt" "x${AT}example.org/f.txt" "d/n${AT}example.com"; do
  [ "$(check_at "$path" "$U${AT}gmail.com")" = 1 ] && ok || bad "a path at an example domain hid a real address: $path"
  [ "$(check_at "$path" "$U${AT}example.com")" = 0 ] && ok || bad "flagged an example address in a file at: $path"
done
[ "$(check "b $U${AT}gmail.com and a $U${AT}example.com")" = 1 ] && ok || bad "a real address before an example one was not flagged"

# the domain is judged whole and in any letter case: a label that only starts or ends like an
# example domain is not one, and a top-level label that runs into digits is not an address (#12)
for text in "$U${AT}EXAMPLE.COM" "x${AT}Sub.Example.Org" "u${AT}host.test123" "u${AT}host.ab.test123" \
            "see u${AT}example.com." "write <u${AT}example.com>, then"; do
  [ "$(check "$text")" = 0 ] && ok || bad "flagged an allowed value: $text"
done
for text in "$U${AT}example.com.evil.tw" "$U${AT}example.community" "$U${AT}example.com-foo.tw" "$U${AT}notexample.com" \
            "see u${AT}gmail.com." "wait u${AT}gmail.com..." "u${AT}gmail.com.. then"; do
  [ "$(check "$text")" = 1 ] && ok || bad "not flagged: $text"
done

# a hyphen that no letter or digit follows does not continue the label: a compact HTML comment and
# a trailing hyphen do not hide the address before them (#12)
for text in "<!--$U${AT}gmail.com-->" "$U${AT}gmail.com-" "$U${AT}gmail.com-- then" "$U${AT}gmail.com-."; do
  [ "$(check "$text")" = 1 ] && ok || bad "not flagged: $text"
done
for text in "<!--$U${AT}example.com-->" "$U${AT}Example.Org-"; do
  [ "$(check "$text")" = 0 ] && ok || bad "flagged an allowed value: $text"
done

# the local part is taken whole (RFC 5322 atext and dots) and the address is reported as file:line:address (#12)
Q="o'ne""il"; BANG="!"
case "$(output "write to <$Q${AT}gmail.com>")" in *"file.txt:1:$Q${AT}gmail.com
"*) ok ;; *) bad "a local part with a single quote was not reported whole" ;; esac
[ "$(check "send $BANG${AT}gmail.com")" = 1 ] && ok || bad "a local part of ! was not flagged"

# git's colour configuration does not change the result (#12)
[ "$(check_color "contact $U${AT}example.com")" = 0 ] && ok || bad "color.ui=always changed the result for an example address"
[ "$(check_color "contact $U${AT}gmail.com")" = 1 ] && ok || bad "color.ui=always hid a real address"

# a byte that is not valid UTF-8 right after the address (a Big5 or Latin-1 file) does not hide it,
# in the C locale and in a UTF-8 one (#12)
BYTE="$(printf '\351')"; UTF="$(locale -a 2>/dev/null | grep -iE '^(C|en_US)\.utf-?8$' | head -n 1)"
[ -n "$UTF" ] && ok || bad "no UTF-8 locale to test with"
for loc in C $UTF; do
  [ "$(LC_ALL=$loc check "x $U${AT}gmail.com$BYTE y")" = 1 ] && ok || bad "a non-UTF-8 byte hid a real address under LC_ALL=$loc"
  [ "$(LC_ALL=$loc check "寄到 $U${AT}gmail.com，謝謝")" = 1 ] && ok || bad "Chinese punctuation hid a real address under LC_ALL=$loc"
  [ "$(LC_ALL=$loc check "寄到 $U${AT}example.com，謝謝")" = 0 ] && ok || bad "flagged an example address before Chinese punctuation under LC_ALL=$loc"
done

echo "test_privacy: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
