#!/usr/bin/env bash
# Compare both GLB layouts in a scratch project. Default imports and saves
# in the player's project are not touched. Requires a working Vulkan display.
set -euo pipefail
if (( $# )); then
    echo "Usage: bash scripts/compare-spatial.sh" >&2
    exit 2
fi
cd "$(dirname "${BASH_SOURCE[0]}")/.."
godot_bin="${GODOT_BIN:-godot}"
for tool in "$godot_bin" cargo timeout cmp sha256sum; do
    command -v "$tool" >/dev/null || { echo "Missing command: $tool" >&2; exit 2; }
done
out="$(mktemp -d "${TMPDIR:-/tmp}/dilli-spatial.XXXXXX")"
out="$(cd "$out" && pwd)"
echo "Keeping diagnostic files in $out"
export XDG_DATA_HOME="$out/profile/data" XDG_CONFIG_HOME="$out/profile/config"
export XDG_CACHE_HOME="$out/profile/cache" XDG_RUNTIME_DIR="$out/profile/runtime"
mkdir -p "$out"/profile/{data,config,cache,runtime}
chmod 700 "$XDG_RUNTIME_DIR"

scene="$out/project"
mkdir -p "$scene"/{shaders,tests,assets/generated}
cp godot/{*.gd,*.gdshader,project.godot,street.tscn} "$scene/"
cp godot/shaders/*.gdshader "$scene/shaders/"
cp godot/tests/spatial_probe.gd "$scene/tests/"
cargo run --locked --release -p dilli-materials --example bake -- "$scene/assets/generated" 1024 3
source_map=data/connaught-place/ring-excerpt.json
cargo run --locked --release -p dilli-streets --example export -- "$source_map" "$out/mono.glb"
cargo run --locked --release -p dilli-streets --example export -- --spatial "$source_map" "$out/split.glb"
cmp "$out/mono.json" "$out/split.json"
sha256sum "$out"/{mono,split}.{glb,json}
if ! timeout 240 "$godot_bin" --headless --path "$scene" --audio-driver Dummy --editor --import >"$out/import.log" 2>&1; then
    cat "$out/import.log" >&2
    exit 1
fi
# One pass per process, in A/B/B/A order. The invariant capture excludes
# moving vegetation. Disable GLTF mesh compression equally for both inputs.
for name in mono1 split1 split2 mono2; do
    timeout 300 "$godot_bin" --path "$scene" --audio-driver Dummy --resolution 1280x800 \
        --rendering-method forward_plus --rendering-driver vulkan \
        --script res://tests/spatial_probe.gd -- "$out/${name%?}.glb" "$out/$name"
    test -s "$out/$name/telemetry.json"
done
status=0
for pose in arcade crossing gate east; do
    for name in split1 split2 mono2; do
        cmp "$out/mono1/$pose.png" "$out/$name/$pose.png" || status=1
    done
done
if (( status )); then
    echo "Rendered frames differ. Compare images, not just statistics, before accepting." >&2
else
    echo "All four views matched byte-for-byte in all four runs."
fi
exit "$status"

