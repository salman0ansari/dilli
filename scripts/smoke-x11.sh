#!/usr/bin/env bash
# Runs the real native game with an isolated save on an existing X11 display.
set -euo pipefail
bin="$(realpath "${1:?usage: smoke-x11.sh path/to/dilli}")"
work="$(mktemp -d)"
export DILLI_SAVE="$work/game.save" LIBGL_ALWAYS_SOFTWARE=1
app=
cleanup() {
  if [[ -n "$app" ]]; then kill "$app" 2>/dev/null || true; fi
  rm -rf -- "$work"
}
trap cleanup EXIT
start() {
  "$bin" >"$work/output.log" 2>&1 & app=$!
  w=
  for _ in {1..45}; do
    w="$(xdotool search --onlyvisible --name '^DILLI' 2>/dev/null | head -1 || true)"
    [[ -z "$w" ]] || break
    sleep .2
  done
  if [[ -z "$w" ]]; then cat "$work/output.log"; return 1; fi
  xdotool windowfocus "$w"
  sleep .4
}
key() { xdotool key --clearmodifiers "$@"; sleep .24; }
start
# At a fresh home tile, open/select a route and close just the map on Esc.
key F5
grep -q '^DILLI/3 4500 east ' "$DILLI_SAVE"
cp "$DILLI_SAVE" "$work/stationary"
key m
key 2
xdotool keydown w
sleep .45
xdotool keyup w
key Escape
kill -0 "$app"
key F5
cmp "$work/stationary" "$DILLI_SAVE"
# From the same unblocked home lane, traverse a fractional distance, then
# ensure movement changes position but does not alter the economic state.
xdotool keydown w
sleep .75
xdotool keyup w
key F5
if cmp -s "$work/stationary" "$DILLI_SAVE"; then echo "No movement was saved"; exit 1; fi
cmp <(tail -n +2 "$work/stationary") <(tail -n +2 "$DILLI_SAVE")
cp "$DILLI_SAVE" "$work/persisted"
key Escape
wait "$app"; app=
start
key F5
cmp "$work/persisted" "$DILLI_SAVE"
key Escape
wait "$app"; app=
echo 'Native 3D walking, map input isolation, and exact save/resume passed.'
