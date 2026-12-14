#!/usr/bin/env bash
# Build the committed Connaught Place game, never a working copy or player profile.
set -euo pipefail
umask 022
unset TAR_OPTIONS GZIP
export LC_ALL=C TZ=UTC GIT_NO_LAZY_FETCH=1 GIT_TERMINAL_PROMPT=0
fail() { printf 'Dilli: %s\n' "$*" >&2; exit 1; }
[[ $# == 2 ]] || fail "Usage: $0 /path/to/linux_release.x86_64 NEW-ARCHIVE.tar.gz"
[[ $(uname -sm) == 'Linux x86_64' ]] || fail 'Use Linux x86_64.'
for tool in git cargo rustc cc tar gzip sha256sum md5sum timeout realpath python3 install sed find xargs cmp; do
    command -v "$tool" >/dev/null || fail "Missing command: $tool"
done
root=$(dirname "$(dirname "$(realpath "$0")")")
commit=$(git -C "$root" rev-parse --verify 'HEAD^{commit}')
tree=$(git -C "$root" rev-parse "$commit^{tree}")
# Archive metadata stays stable when the identical tree is applied to a different commit.
epoch=0
out=$(realpath -ms -- "$2")
[[ $out == *.tar.gz && ! -e $out && ! -L $out ]] || fail 'Choose a new .tar.gz path; existing files are never replaced.'
[[ -d $(dirname "$out") ]] || fail 'Create the output directory first.'
editor=$(command -v "${GODOT_BIN:-godot}") || fail 'Set GODOT_BIN to the official Godot 4.7.2 Linux x86_64 editor.'
editor=$(realpath "$editor")
[[ -f $1 && -r $1 ]] || fail 'Supply the extracted official 4.7.2 templates/linux_release.x86_64 file.'
template=$(realpath "$1")
check() {
    [[ $(sha256sum <"$1" | cut -d' ' -f1) == "$2" ]] || fail "Wrong Godot 4.7.2 SHA-256: $1"
}
check "$editor" 8d106cbe6144c2dc7e881d61d2429c1a8a76e6b22ef48bd5e48dcf934953f71e
template_sha=d9f79ab89b5ae369aeed11c6052d402e8218cd503bf85b4a235f9c30c46a7c63
check "$template" "$template_sha"

# Sibling staging permits an atomic, no-replace publish via hard link.
tmp=$(mktemp -d "$(dirname "$out")/.dilli-linux.XXXXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
dest="$tmp/payload/Dilli-Connaught"
stage="$dest/runtime"
mkdir -p "$tmp"/{source,home,cargo,config,cache,runtime,data/godot/export_templates/4.7.2.stable}
chmod 700 "$tmp/runtime"
mkdir -p "$stage/bin" "$dest"/{map-data,notices}
git -C "$root" archive "$commit" Cargo.toml Cargo.lock crates data/connaught-place godot \
    scripts/package-godot.sh scripts/linux-preview | tar -C "$tmp/source" -xf -
cmp -s "$0" "$tmp/source/scripts/package-godot.sh" || fail 'Run the packaging script as committed at HEAD.'
recipe="$tmp/source/scripts/linux-preview"
for file in export_presets.cfg prepare.gd START-HERE.txt Play; do
    [[ -s $recipe/$file ]] || fail "Missing build recipe: $file"
done
install -m755 "$recipe/Play" "$dest/"
# Only the exported application gets a private profile. Never migrate existing saves.
sed -i 's|^config/name="Dilli — Street Rendering"$|config/name="Dilli Connaught Preview"|' "$tmp/source/godot/project.godot"
grep -qx 'config/name="Dilli Connaught Preview"' "$tmp/source/godot/project.godot" || fail 'Unexpected application name.'
registry="${CARGO_HOME:-$HOME/.cargo}/registry"
[[ -d $registry ]] || fail 'Missing Cargo registry cache. Run cargo fetch --locked in the checkout before offline packaging.'
ln -s "$(realpath "$registry")" "$tmp/cargo/registry"
install -m755 "$template" "$tmp/data/godot/export_templates/4.7.2.stable/linux_release.x86_64"
cd "$tmp/source"
# Inherit neither account tokens nor user Cargo config, cross targets, wrappers or Godot profiles.
run=(env -i "PATH=$PATH" LC_ALL=C TZ=UTC "HOME=$tmp/home" "TMPDIR=$tmp"
     "XDG_DATA_HOME=$tmp/data" "XDG_CONFIG_HOME=$tmp/config" "XDG_CACHE_HOME=$tmp/cache"
     "XDG_RUNTIME_DIR=$tmp/runtime" "RUSTUP_HOME=${RUSTUP_HOME:-$HOME/.rustup}" RUSTUP_AUTO_INSTALL=0 RUSTUP_TOOLCHAIN=1.100.1
     "CARGO_HOME=$tmp/cargo" "CARGO_TARGET_DIR=$tmp/target" CARGO_NET_OFFLINE=true CARGO_BUILD_JOBS=2
     "CARGO_ENCODED_RUSTFLAGS=--remap-path-prefix=$PWD=/dilli"$'\x1f'"--remap-path-prefix=$tmp/cargo=/cargo")
[[ $("${run[@]}" rustc -V) == 'rustc 1.100.1 '* && $("${run[@]}" cargo -V) == 'cargo 1.100.1 '* ]] ||
    fail 'Use the preinstalled Rust 1.100.1 host toolchain (rustc and cargo).'
docs=$("${run[@]}" rustc --print sysroot)/share/doc/rust
[[ -s $docs/COPYRIGHT-library.html && -s $docs/licenses/MIT.txt && -s $docs/licenses/Apache-2.0.txt ]] || fail 'Missing Rust standard-library notices. Use the official Rust distribution.'
cargo_offline() {
    "${run[@]}" cargo "$@" || fail 'Offline Cargo build failed. Check the error above; populate missing crates separately with cargo fetch --locked.'
}
mkdir -p godot/assets/{generated,trees}
cargo_offline build --frozen --release -p dilli-progression --bin dilli-missions
install -m755 "$tmp/target/release/dilli-missions" "$stage/bin/"
cargo_offline run --frozen --release -p dilli-streets --example export -- --palika-terrace data/connaught-place/ring-excerpt.json godot/assets/connaught-place.glb
cargo_offline run --frozen --release -p dilli-materials --example bake_trees -- godot/assets/trees
cargo_offline run --frozen --release -p dilli-materials --example bake -- godot/assets/generated 1024 3
# Ordered digest covers the GLB, paired sidecar, 27 material and three tree images.
assets=(godot/assets/connaught-place.{glb,json} godot/assets/{generated,trees}/*.png)
[[ $(sha256sum "${assets[@]}" | sha256sum | cut -d' ' -f1) == c0ffa1cc12989f3322dfbc4f05d0c0a3ce00a60b44871d100fee4bdd4ddd9f69 ]] ||
    fail 'Generated assets changed; review the map and bakes before updating the pinned digest.'

# Godot otherwise assigns random file and scene-node IDs on every fresh import.
install -m644 "$recipe/export_presets.cfg" godot/
python3 -I - <<'PY'
from hashlib import sha256
from pathlib import Path

for path in Path("godot").rglob("*"):
    if path.suffix not in (".gd", ".gdshader", ".glb", ".png"):
        continue
    name = path.relative_to("godot").as_posix()
    uid = "uid://b" + sha256(("dilli:4.7:" + name).encode()).hexdigest()[:11]
    if path.suffix in (".gd", ".gdshader"):
        Path(str(path) + ".uid").write_text(uid + "\n")
    else:
        kind, resource = ("texture", "CompressedTexture2D") if path.suffix == ".png" else ("scene", "PackedScene")
        Path(str(path) + ".import").write_text(
            f'[remap]\nimporter="{kind}"\ntype="{resource}"\nuid="{uid}"\n'
            f'[deps]\nsource_file="res://{name}"\n[params]\n')
PY
engine() {
    if ! "${run[@]}" timeout 300 "$editor" --headless --path "$tmp/source/godot" "$@" >"$tmp/engine.log" 2>&1 ||
        grep -Eiq '(SCRIPT ERROR|ERROR:)' "$tmp/engine.log"; then
        cat "$tmp/engine.log" >&2
        fail 'Godot import, export or verification failed.'
    fi
}
engine --editor --import
sed -i 's/type="Node3D"\]/type="Node3D" unique_id=2100000\]/' godot/street.tscn
engine --script "$recipe/prepare.gd" -- "$dest/notices/Godot.txt"
[[ -s $dest/notices/Godot.txt ]] || fail 'Missing engine notices.'
# Refresh the destination checksum after Godot saves its stable imported scene.
md5=$(md5sum godot/.godot/imported/connaught-place.glb-*.scn | cut -d' ' -f1)
sed -i "s/^dest_md5=.*/dest_md5=\"$md5\"/" godot/.godot/imported/connaught-place.glb-*.md5
engine --export-release Linux "$stage/Dilli"
check "$stage/Dilli" "$template_sha"

# Exercise the real template from a foreign directory, then the exported PCK
# with an external runner. Neither the runner nor a save enters the archive.
if ! "${run[@]}" timeout 120 "$dest/Play" --check >"$tmp/start.log" 2>&1 ||
    ! grep -qx 'DILLI_RENDER_READY' "$tmp/start.log" ||
    ! grep -qx 'DILLI_RENDER_TREES 46 mapped, 0 estimated' "$tmp/start.log" ||
    grep -Eq '(SCRIPT ERROR|ERROR:)' "$tmp/start.log"; then
    cat "$tmp/start.log" >&2
    fail 'The packaged map did not start cleanly.'
fi
sidecar=$(sha256sum godot/assets/connaught-place.json | cut -d' ' -f1)
# Keep QA outside res:// and resolve only the probes' fixture and inheritance paths.
python3 -I - "$tmp" <<'PYTHON'
from pathlib import Path
from sys import argv
from json import dumps

probes = Path(argv[1]) / "probes"
probes.mkdir()
prefix = dumps(str(probes) + "/", ensure_ascii=False)[1:-1]
for name in ("mission_route.gd", "palika_route.gd", "handbill_route.gd", "connaught-route.json", "palika-route.json"):
    text = (Path("godot/tests") / name).read_text()
    (probes / name).write_text(text.replace("res://tests/", prefix) if name.endswith(".gd") else text)
PYTHON
(
    cd "$stage"
    "${run[@]}" timeout 90 "$editor" --headless --main-pack "$stage/Dilli.pck" \
        --script "$recipe/prepare.gd" -- audit "$sidecar" "${assets[@]}" 2>&1 | tee "$tmp/audit.log"
    grep -qx 'DILLI_PACKAGED_ASSETS_OK 32' "$tmp/audit.log" || fail 'Packaged resource verification failed.'
    test_walk() {
        local probe=$1 marker=$2
        shift 2
        "${run[@]}" timeout 300 "$editor" --headless --main-pack "$stage/Dilli.pck" \
            --fixed-fps 60 --script "$tmp/probes/$probe.gd" -- "$@" 2>&1 | tee "$tmp/route.log"
        if grep -Eq '(SCRIPT ERROR|ERROR:)' "$tmp/route.log"; then fail "Errors during $probe."; fi
        grep -q "^$marker" "$tmp/route.log" || fail "Packaged $probe failed."
    }
    test_walk mission_route DILLI_TEST_MAPPED_MISSION_ROUTE_OK
    save="$tmp/data/godot/app_userdata/Dilli Connaught Preview/dilli-progression-v1.txt"
    [[ -s $save && ! -e $save.palika-v1 ]] || fail 'Unexpected progress profile.'
    sha256sum "$save" > "$tmp/earned.sha256"
    test_walk palika_route DILLI_TEST_PALIKA_OK
    extras=(--palika-errand --estimated-landscaping --footsteps)
    test_walk handbill_route DILLI_TEST_HANDBILL_ROUTE_OK "${extras[@]}"
    [[ -s $save.palika-v1 ]] || fail 'Missing handbill progress.'
    sha256sum "$save.palika-v1" >> "$tmp/earned.sha256"
    test_walk palika_route DILLI_TEST_PALIKA_OK "${extras[@]}"
    sha256sum --quiet -c "$tmp/earned.sha256"
)

install -m644 data/connaught-place/{ring-excerpt.json,flagpole.json,palika-steps.json,charkha.json,regal.json,jeevan-bharati.json} godot/assets/connaught-place.json "$dest/map-data/"
install -m644 godot/assets/central-park-theatre.tres "$dest/map-data/"
install -m644 crates/dilli-streets/art/wayfinding/NOTICE.txt "$dest/notices/Gate-1-Noto.txt"
install -m644 "$docs/COPYRIGHT-library.html" "$dest/notices/Rust-standard-library.html"
install -m644 "$docs/licenses/MIT.txt" "$dest/notices/Rust-MIT.txt"
install -m644 "$docs/licenses/Apache-2.0.txt" "$dest/notices/Rust-Apache-2.0.txt"
cargo_offline tree --frozen -p dilli-progression -e normal --prefix none --format '{p}' | tail -n +2 | sort -u |
    while read -r name version _; do
        spec="$name-${version#v}"
        license=("$tmp"/cargo/registry/src/index.crates.io-*/"$spec"/LICENSE-MIT)
        [[ ${#license[@]} == 1 && -s ${license[0]} ]] || fail "Review the runtime license for $spec."
        printf '\n%s\n-----------------------------\n' "$spec"
        cat "${license[0]}"
        printf '\n'
    done >"$dest/notices/Mission-helper.txt"
sed "s/@TREE@/$tree/" "$recipe/START-HERE.txt" >"$dest/START-HERE.txt"
(
    cd "$dest"
    find . -type f ! -name SHA256SUMS -print0 | sort -z | xargs -0 sha256sum > SHA256SUMS
    sha256sum --quiet -c SHA256SUMS
    cd ..
    tar --format=gnu --sort=name --mtime="@$epoch" --owner=0 --group=0 --numeric-owner -cf - Dilli-Connaught | gzip -n -9 > "$tmp/archive"
)
chmod 600 "$tmp/archive"
ln -T -- "$tmp/archive" "$out"
sha256sum "$out"
