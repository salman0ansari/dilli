#!/usr/bin/env bash
# Developer-side acceptance only, never used by the game. Requires a prepared
# Godot project (including imported monolithic exterior) and the reviewed GLB.
set -euo pipefail
if [ "$#" -ne 2 ]; then
    echo "usage: bash $0 /path/to/prepared/godot /path/to/reviewed/terrace-walker.glb" >&2
    exit 2
fi
here="$(cd "$1" && pwd)"
asset="$2"
test "$(sha256sum "$asset" | cut -d' ' -f1)" = 894a8ad831f51d4a13090c573c34d541758b49c21abee2b6b68ca51f57422a78
work="$(mktemp -d)"
echo "Disposable walker test: $work"
project="$work/project"
mkdir "$project"
# The negative probes change two disposable files. Refuse symlinks on these
# target paths rather than following a link into a real prepared project.
for item in assets assets/generated assets/generated/terrace-walker.glb terrace.json; do
    if [ -L "$here/$item" ]; then
        echo "Test requires ordinary project files: $item" >&2
        exit 2
    fi
done
cp -a "$here/." "$project/"
local_model="$project/assets/generated/terrace-walker.glb"
if [ -e "$local_model" ] || [ -L "$local_model" ]; then
    mv "$local_model" "$work/unused-input.glb"
fi
flags=(--estimated-landscaping --illustrative-parking --illustrative-sky --illustrative-glazing --msaa4 --clear-day)
run() {
    local tag="$1" script="$2" expected="$3"
    shift 3
    local log="$work/$tag.log"
    if ! XDG_DATA_HOME="$(mktemp -d "$work/profile.XXXXXX")" godot --headless --audio-driver Dummy \
        --path "$project" --fixed-fps 240 --script "res://tests/$script.gd" -- "$@" >"$log" 2>&1 \
        || ! grep -Fq "$expected" "$log" || grep -Eq '^(SCRIPT ERROR|ERROR|WARNING)' "$log"; then
        tail -30 "$log" >&2
        exit 1
    fi
    echo "$tag: $(grep -F "$expected" "$log" | tail -1)"
}
off() { run "$1" illustrative_walk DILLI_TEST_WALKER_OFF "${@:2}"; }
off default
off absent --illustrative-walker --expect-skipped
grep -Fq "optional pedestrian skipped (local asset missing)" "$work/absent.log"

# Same length, different SHA. Never mutate the original or live project.
python3 - "$asset" "$local_model" <<'PYTHON'
import sys
from pathlib import Path
data = bytearray(Path(sys.argv[1]).read_bytes())
data[-1] ^= 1
Path(sys.argv[2]).write_bytes(data)
PYTHON
off rejected --illustrative-walker --expect-skipped
grep -Fq "optional pedestrian skipped (different local asset)" "$work/rejected.log"
cp "$asset" "$local_model"
off installed_off
mv "$project/terrace.json" "$work/course"
off missing_track --illustrative-walker --expect-skipped
grep -Fq "optional pedestrian skipped (unverified terrace layout)" "$work/missing_track.log"
# Keep the exact length: reject even a valid JSON document with one coordinate changed.
sed 's/262.2198/262.2199/' "$work/course" > "$project/terrace.json"
! cmp -s "$work/course" "$project/terrace.json" || exit 1
off wrong_layout --illustrative-walker --expect-skipped
grep -Fq "optional pedestrian skipped (unverified terrace layout)" "$work/wrong_layout.log"
cp "$here/terrace.json" "$project/terrace.json"
for case in default installed_off; do
    ! grep -E 'optional pedestrian|DILLI_ILLUSTRATIVE_WALKER' "$work/$case.log" || exit 1
done
run present illustrative_walk DILLI_TEST_WALKER_OK --illustrative-walker
run props illustrative_walk DILLI_TEST_WALKER_OK --illustrative-walker "${flags[@]}"
grep -h 'DILLI_WALKER_STATS' "$work"/{present,props}.log
run east arcade_life DILLI_TEST_D_BLOCK_ROUTE_OK --illustrative-walker "${flags[@]}"
grep -Fq 'LIFE_WALK_OK enabled=true' "$work/east.log"
run boundaries mission_boundaries DILLI_TEST_MISSION_BOUNDARIES_OK --illustrative-walker "${flags[@]}"
run hud guidance_ui DILLI_GUIDANCE_HUD_OK --illustrative-walker "${flags[@]}"
run journey illustrative_walk DILLI_TEST_MAPPED_MISSION_ROUTE_OK --journey --illustrative-walker "${flags[@]}"
test "$(grep -c '^DILLI_ILLUSTRATIVE_WALKER terrace' "$work/journey.log")" = 2
test "$(grep -c '^DILLI_TEST_GATE_BLOCKED' "$work/journey.log")" = 2
echo DILLI_PREVIEW_ACCEPTANCE_OK
