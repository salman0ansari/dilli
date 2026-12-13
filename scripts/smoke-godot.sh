#!/usr/bin/env bash
# Build and walk the exact committed Git tree, without reading a player save
# or relying on generated assets and untracked files in the working checkout.
set -euo pipefail

godot_args=()
if (( $# == 1 )) && [[ "$1" == "--illustrative-parking" ]]; then
    godot_args=(-- "$1")
elif (( $# != 0 )); then
    printf 'Usage: %s [--illustrative-parking]\n' "$0" >&2
    exit 2
fi

repo="$(git rev-parse --show-toplevel)"
commit="$(git -C "$repo" rev-parse --verify 'HEAD^{commit}')"
godot_bin="${GODOT_BIN:-godot}"
for tool in "$godot_bin" cargo git realpath tar timeout; do
    command -v "$tool" >/dev/null || { printf 'Missing required command: %s\n' "$tool" >&2; exit 1; }
done
godot_bin="$(realpath "$(command -v "$godot_bin")")"

scratch="$(mktemp -d "${TMPDIR:-/tmp}/dilli-clean-smoke.XXXXXX")"
trap 'rm -rf -- "$scratch"' EXIT
mkdir -p "$scratch/source" "$scratch/profile"/{data,config,cache,runtime}
chmod 700 "$scratch/profile/runtime"
git -C "$repo" archive "$commit" | tar -x -C "$scratch/source"

export XDG_DATA_HOME="$scratch/profile/data"
export XDG_CONFIG_HOME="$scratch/profile/config"
export XDG_CACHE_HOME="$scratch/profile/cache"
export XDG_RUNTIME_DIR="$scratch/profile/runtime"
target="${CARGO_TARGET_DIR:-$scratch/target}"
case "$target" in
    /*) ;;
    *) target="$repo/$target" ;;
esac
export CARGO_TARGET_DIR="$target"
# This exercises the installed desktop engine with a host-native Rust helper.
unset CARGO_BUILD_TARGET
cd "$scratch/source"
printf 'Clean Dilli build: %s\n' "$commit"

cargo test --locked -p dilli-streets -p dilli-progression -p dilli-materials
mkdir -p godot/assets/{generated,trees} godot/bin
cargo run --locked --release -p dilli-materials --example bake -- godot/assets/generated 1024 3
cargo run --locked --release -p dilli-materials --example bake_trees -- godot/assets/trees
cargo run --locked -p dilli-streets --example export -- data/connaught-place/ring-excerpt.json godot/assets/connaught-place.glb
cargo build --locked -p dilli-progression --bin dilli-missions
cp "$CARGO_TARGET_DIR/debug/dilli-missions" godot/bin/

if ! timeout 180 "$godot_bin" --headless --path godot --audio-driver Dummy --editor --import >"$scratch/import.log" 2>&1; then
    cat "$scratch/import.log" >&2
    exit 1
fi
# Run gate regressions with their own fresh profile before the mission journey.
mkdir -p "$scratch/boundary-profile"/{data,config,cache,runtime}
chmod 700 "$scratch/boundary-profile/runtime"
XDG_DATA_HOME="$scratch/boundary-profile/data" \
XDG_CONFIG_HOME="$scratch/boundary-profile/config" \
XDG_CACHE_HOME="$scratch/boundary-profile/cache" \
XDG_RUNTIME_DIR="$scratch/boundary-profile/runtime" \
    timeout 180 "$godot_bin" --headless --path godot --audio-driver Dummy --fixed-fps 240 \
    --script res://tests/mission_boundaries.gd "${godot_args[@]}" 2>&1 | tee "$scratch/boundaries.log"
grep -qx 'DILLI_TEST_MISSION_BOUNDARIES_OK' "$scratch/boundaries.log"

timeout 180 "$godot_bin" --headless --path godot --audio-driver Dummy --fixed-fps 240 \
    --script res://tests/mission_route.gd "${godot_args[@]}" 2>&1 | tee "$scratch/route.log"
grep -qx 'DILLI_TEST_MAPPED_MISSION_ROUTE_OK' "$scratch/route.log"
