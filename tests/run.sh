#!/usr/bin/env bash
# Runs hunch against a local stand-in for GitHub. No network, no account needed.
set -u
cd "$(dirname "$0")/.." || exit 1
tmp=$(mktemp -d)
python3 tests/fake_github.py > "$tmp/port" &
server=$!
trap 'kill $server 2>/dev/null; rm -rf "$tmp"' EXIT
for _ in $(seq 50); do [ -s "$tmp/port" ] && break; sleep 0.1; done
[ -s "$tmp/port" ] || { echo 'the stand-in server did not start'; exit 1; }

HUNCH_API_URL="http://127.0.0.1:$(cat "$tmp/port")"
export HUNCH_API_URL HUNCH_TOKEN=good XDG_CONFIG_HOME="$tmp/config" TMPDIR="$tmp" no_proxy=127.0.0.1
unset HUNCH_REPO VISUAL EDITOR
shell="${TEST_BASH:-bash}"
pass=0 fail=0

hunch() { "$shell" bin/hunch "$@" < /dev/null 2>&1; }

# check NAME EXPECTED_EXIT EXPECTED_TEXT COMMAND...: the output must contain the text.
check() {
  local name=$1 code=$2 want=$3 got rc; shift 3
  got=$("$@"); rc=$?
  if [ "$rc" -eq "$code" ] && [[ "$got" == *"$want"* ]]; then pass=$((pass + 1))
  else fail=$((fail + 1)); printf 'FAIL %s (exit %s, wanted %s)\n  wanted: %s\n  got:    %s\n' "$name" "$rc" "$code" "$want" "$got"; fi
}
same() {
  if [ "$2" = "$3" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); printf 'FAIL %s\n  wanted: %s\n  got:    %s\n' "$1" "$2" "$3"; fi
}
editor() { printf '#!/bin/sh\n%s\n' "$1" > "$tmp/ed"; chmod +x "$tmp/ed"; export EDITOR="$tmp/ed"; }

check 'help' 0 'hunch setup' hunch
check 'version' 0 'hunch 0.' hunch --version
check 'needs setup' 1 'hunch setup owner/repo' hunch list
check 'setup: bad name' 1 'not a repo name' hunch setup nonsense
check 'setup: missing repo' 1 'gh repo create me/none --private' hunch setup me/none
check 'setup: issues off' 1 'issues are turned off' hunch setup me/noissues
check 'setup: archived' 1 'archived' hunch setup me/archived
check 'setup: public is refused' 1 'anyone on the internet' hunch setup me/public
check 'setup: public was not saved' 1 'no repo chosen' hunch list
check 'setup: public when asked' 0 'saved to me/public' hunch setup me/public --public
check 'setup: private' 0 'saved to me/private' hunch setup me/private
check 'setup: twice is fine' 0 'saved to me/private' hunch setup me/private

check 'empty list' 0 'nothing here yet' hunch list
check 'add' 0 'saved #2' hunch 'A "quoted" title — \ ☕' $'line one\n\n- two\ttabbed'
same 'show keeps text exactly' $'A "quoted" title — \\ ☕\n\nline one\n\n- two\ttabbed' "$(hunch show 2)"
check 'add one word' 0 'saved #3' hunch add Teapots
check 'add text that looks like a flag' 0 'saved #4' hunch add '-e starts with a dash'
same 'dash title kept' '-e starts with a dash' "$(hunch show 4)"
check 'list marks notes' 0 '☕  [+ notes]' hunch list
check 'typo is not saved' 1 'not a command' hunch lst
check 'missing quotes, one word first' 1 'not a command' hunch fix the sink
check 'too many arguments' 1 'put quotes' hunch 'a b' c d
check 'blank title' 1 'cannot be empty' hunch add '  '

check 'edit title only' 0 'updated #2' hunch edit 2 'New title'
same 'notes kept' $'New title\n\nline one\n\n- two\ttabbed' "$(hunch show 2)"
check 'edit both' 0 'updated #2' hunch edit 2 'Newer' 'fresh notes'
same 'both replaced' $'Newer\n\nfresh notes' "$(hunch show 2)"
check 'edit can clear notes' 0 'updated #2' hunch edit 2 'Newer' ''
same 'notes cleared' 'Newer' "$(hunch show 2)"
# shellcheck disable=SC2016
editor 'printf "From editor\n\nnotes é\n" > "$1"'
check 'edit in editor' 0 'updated #2' hunch edit 2
same 'editor text saved' $'From editor\n\nnotes é' "$(hunch show 2)"
editor 'true'; check 'editor: unchanged' 0 'nothing changed' hunch edit 2
# shellcheck disable=SC2016
editor ': > "$1"'; check 'editor: emptied' 1 'nothing changed' hunch edit 2
editor 'exit 1'; check 'editor: failed' 1 'nothing changed' hunch edit 2
same 'no temp files left' '' "$(find "$tmp" -name 'hunch-*')"
# shellcheck disable=SC2016
editor 'echo "reject me" > "$1"'; check 'editor: text kept if not saved' 1 'still in' hunch edit 2
same 'kept file has the text' 'reject me' "$(cat "$tmp"/hunch-2.*)"

unset EDITOR
check 'note: first one' 0 'added to #3: Teapots' hunch note 3 'one — é'
same 'note: first one saved' $'Teapots\n\none — é' "$(hunch show 3)"
check 'note: appends' 0 'added to #3' hunch note 3 $'two\n\n- "three"'
same 'note: earlier notes kept' $'Teapots\n\none — é\n\ntwo\n\n- "three"' "$(hunch show 3)"
check 'note: blank' 1 'cannot be empty' hunch note 3 ' '
check 'note: missing quotes' 1 'put quotes' hunch note 3 a b
# shellcheck disable=SC2016
editor 'printf "from editor\n" > "$1"'
check 'note: in editor' 0 'added to #3' hunch note 3
same 'note: editor text appended' $'Teapots\n\none — é\n\ntwo\n\n- "three"\n\nfrom editor' "$(hunch show 3)"
# shellcheck disable=SC2016
editor 'printf "reject me" > "$1"'
check 'note: text kept if not saved' 1 'still in' hunch note 4
editor 'true'; check 'note: editor left blank' 0 'nothing added' hunch note 3
# shellcheck disable=SC2016
editor 'printf "Written title\n\nand notes\n" > "$1"'
check 'add: in editor' 0 'saved #5' hunch add
same 'add: editor text saved' $'Written title\n\nand notes' "$(hunch show 5)"
HUNCH_REPO=me/none check 'add: text kept if not saved' 1 'still in' hunch add
editor 'true'; check 'add: editor left blank' 1 'nothing was saved' hunch add
# With no EDITOR set, it opens nano.
mkdir "$tmp/bin"; cp "$tmp/ed" "$tmp/bin/nano"; unset EDITOR
# shellcheck disable=SC2016
printf '#!/bin/sh\necho "via nano" > "$1"\n' > "$tmp/bin/nano"
PATH="$tmp/bin:$PATH" check 'nano is the default' 0 'saved #6' hunch add
same 'nano text saved' 'via nano' "$(hunch show 6)"

check 'drop' 0 'dropped #3: Teapots' hunch drop 3
check 'dropped list' 0 'Teapots' hunch list --dropped
same 'gone from list' '' "$(hunch list | grep Teapots)"
check 'restore' 0 'restored #3' hunch restore 3
check 'back in list' 0 'Teapots' hunch list

for c in show note edit drop restore; do
  check "$c: ordinary issue" 1 'ordinary issue' hunch "$c" 1
  check "$c: missing" 1 'there is no #99' hunch "$c" 99
  check "$c: no number" 1 'which one' hunch "$c"
done
same 'more than one page' 130 "$(HUNCH_REPO=me/many hunch list | wc -l | tr -d ' ')"
HUNCH_TOKEN=bad check 'bad token' 1 'Bad credentials' hunch list
HUNCH_TOKEN='' check 'gh sign-in never sent elsewhere' 1 'not signed in' hunch list
HUNCH_REPO=me/none check 'repo gone' 1 "can't find me/none" hunch add gone

echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
