#!/usr/bin/env bash
# Runs only against a throwaway save on an existing X11 display.
set -euo pipefail
bin="$(realpath "${1:?usage: smoke-x11.sh path/to/dilli}")"
work="$(mktemp -d)"
export DILLI_SAVE="$work/game.save"
export LIBGL_ALWAYS_SOFTWARE=1
app=
cleanup() {
  if [[ -n "$app" ]]; then kill "$app" 2>/dev/null || true; fi
  rm -rf -- "$work"
}
trap cleanup EXIT
start() {
  "$bin" >"$work/output.log" 2>&1 & app=$!
  w=
  for _ in {1..40}; do
    w="$(xdotool search --onlyvisible --name '^DILLI' 2>/dev/null | head -1 || true)"
    [[ -z "$w" ]] || break
    sleep .2
  done
  if [[ -z "$w" ]]; then cat "$work/output.log"; return 1; fi
  xdotool windowfocus "$w"
  sleep .25
}
check() {
  local expected="$1"
  for _ in {1..15}; do
    if [[ -e "$DILLI_SAVE" ]] && grep -Eq "$expected" "$DILLI_SAVE"; then return; fi
    sleep .1
  done
  cat "$work/output.log"
  [[ ! -e "$DILLI_SAVE" ]] || cat "$DILLI_SAVE"
  return 1
}
start
xdotool key --clearmodifiers --delay 140 2 a a a w w w w w w w d d d e
check '^dilli-sim\|1\|4500\|495\|470\|'
xdotool key --clearmodifiers --delay 140 3 d d d d d d d d d d e
check '^dilli-sim\|1\|4500\|675\|600\|'
grep -q '^DILLI/1 4500 22 13$' "$DILLI_SAVE"
cp "$DILLI_SAVE" "$work/before"
xdotool key --clearmodifiers Escape
wait "$app"; app=
start
xdotool key --clearmodifiers F5
sleep .3
xdotool key --clearmodifiers Escape
wait "$app"; app=
cmp "$DILLI_SAVE" "$work/before"
echo 'East Delhi route, food, paid shift, and exact save/resume passed.'
