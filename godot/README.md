# Dilli · Connaught Place

A native Godot build for mapped public exteriors and optional missions. The
existing Rust game remains the default executable for its separate simulation,
economy and save system. No existing game saves are modified by Godot.

1. Get [Godot 4.7.2](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable) from the official release.
2. Bake the original tileable surface maps with the command below. They are
   generated locally from code, not sampled from photos or other games. The
   older optional `python3 -B scripts/prepare_materials.py` prepares pinned
   generic CC0 fallbacks if you want to use the material-test scene.
3. From the repository root, export the expanded map and install the local
   mission helper into the Godot project:

   ```sh
   cargo run --release --locked -p dilli-materials --example bake -- godot/assets/generated 1024 3
   cargo run --release --locked -p dilli-materials --example bake_trees -- godot/assets/trees
   cargo run --locked -p dilli-streets --example export -- data/connaught-place/ring-excerpt.json godot/assets/connaught-place.glb
   cargo build --locked -p dilli-progression --bin dilli-missions
   mkdir -p godot/bin
   cp target/debug/dilli-missions godot/bin/
   godot --headless --path godot --editor --import
   godot --path godot --rendering-method forward_plus
   ```

   On Windows, copy `target/debug/dilli-missions.exe` to `godot/bin/` instead.
   The GLB and its paired JSON manifest are generated together, not downloaded.
   The offline renderer works without the helper, but it won't offer missions or
   let you into gated areas. The original `excerpt.json` still makes a smaller
   B Block render-only checkpoint.

**Controls:** WASD walks, Shift runs, arrows look, click captures the mouse,
E interacts at a marked meeting point, and Esc releases the mouse or quits.

**Optional footfalls:** run `godot --path godot -- --footsteps` for this
session. The mapped walk synthesizes four short heel and sole sounds locally.
Running gives a quicker, firmer step. Only ground distance actually covered
counts: turning, pushing against a wall or a locked boundary, pausing and
switching away stay quiet. There’s one general shoe sound, not a surface
simulation. No recordings or downloads are needed. Omit the flag for silence.

Hold **M** for a north-up pocket map. The blue arrow shows your current
in-game position and facing. Numbers match the key, which names each public
area and says whether it’s open or locked. The flag appears on the map after
Central Park opens. Release M or switch windows to dismiss the map. Walking and
looking around still work while it’s open, even when the map fills a small
window. It doesn’t start a mission, plot routes, or write a save.

The B Block arcade is open right away. Solve Noor's sketchbook errand to
open the Central Park recreation, then complete the prints delivery to unlock
the fitted Rajiv Chowk Gate 1 **exterior approach**. Once unlocked, either
place can be revisited without starting another mission. The game writes a
separate progression record under Godot's local user data directory. These are
fictional missions in a public-exterior reconstruction, not real access rules.
There are no station stairs, platforms or private interiors.

Tree positions default to mapped OpenStreetMap points; meshes, species and
dimensions are illustrative. To enable separately labeled inferred landscaping,
append `-- --estimated-landscaping` to the Godot launch command. It does not
change rewards, access or saved progress. [Tree bake and provenance](TREE_ASSETS.md).

The public-exterior sign is fitted game wayfinding, not a measured station sign
or a reconstruction of any station interior. The mission gate remains a game
rule. Parked cars are unbranded stage dressing on inferred bays and are off by
default. To show and collide with them, launch with
`godot --path godot --rendering-method forward_plus -- --illustrative-parking`.
You can combine the optional startup flags after a single `--`.
No traffic, real car locations or access rules are inferred.

The standard build uses a single compressed street mesh. An
[optional spatial export](../docs/spatial-export.md) explains how to try
cullable mesh chunks with a lossless Godot import, without
changing the map, collisions, or saved progression.

To add soft curtain folds and reflections to the upper arcade windows, append
`-- --illustrative-glazing`. These are opaque, invented details, not views
inside the buildings. The [visual options](../docs/render-options.md) also
cover the optional sky and smoother edges. All are off by default.

## Package an offline Linux x86_64 preview

**Playing an archive:** Extract the entire folder to a Linux filesystem and
run `cd Dilli && ./Dilli`. Keep `Dilli.pck` and `bin/dilli-missions` beside
the game. You need a modern x86_64 Linux desktop (glibc 2.34+) with Vulkan
drivers for Forward+, not a Godot editor, Rust, an account or a connection.
Use `sha256sum -c SHA256SUMS` inside `Dilli` to verify the unpacked files.

**Building from Git:** Install the official Rust 1.100.1 toolchain, C linker,
Bash, Python 3, Git and GNU tar, gzip, coreutils and findutils. Put the
[standard Godot 4.7.2 Linux x86_64 editor and export templates](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable)
on disk. Extract `templates/linux_release.x86_64` from the standard `.tpz`.
The packager checks both executables by SHA-256 before use. If needed, prime
the crates.io cache separately with `cargo fetch --locked` in the repo.

From the repository root, choose a new output file on a filesystem that
permits execution and hard links:

```sh
GODOT_BIN="/path/to/godot" bash scripts/package-godot.sh \
  "/path/to/templates/linux_release.x86_64" "../dilli-linux-x86_64.tar.gz"
```

This command uses frozen, offline Cargo builds. It stages game sources and
packaging files from the same commit into a temporary directory next to the
archive. Local assets, player profiles and existing output files are not
used or replaced. The script checks the generated map and textures, starts
the release executable headlessly and tests both unlocks and revisits against
the exported PCK with a separate test runner. It ships neither test code nor
saves. This does not establish GPU performance.

Two builds of the same commit with the same tools should match byte for byte.
The archive records the commit and its UTC date, so even a packaging-only
commit changes the archive digest. Compare the game, pack and helper hashes
in `SHA256SUMS` separately. Review intentional changes to the street export
or materials before updating the pinned asset digest in the script.

## Native rendering checkpoint

![The Connaught Place arcade and its reconstructed curb, with illustrative trees and parked cars](../docs/screenshots/connaught-place-curbside.webp)

Native Godot Forward+ preview with optional illustrative cars and planting
enabled. Shop displays are original dressing, not reproductions of real shops.

[See the in-game Gate 1 exterior after unlocking it](../docs/screenshots/rajiv-chowk-gate-1.webp).
The bilingual sign is fitted wayfinding for the recreation. No station interior
or current real-world access is implied.

Earlier checkpoints: [arcade](../docs/screenshots/connaught-place-ring.webp),
[mapped tree](../docs/screenshots/connaught-place-trees.webp),
and [B Block](../docs/screenshots/connaught-place-b-block.webp).

The colonnade is modeled to fit public footprints. Unknown building heights,
unsurveyed façade details, park openings and the Gate 1 approach have fitted
dimensions. Compatibility fallback can test movement but doesn't prove Forward+
lighting. The fallback street is explicitly marked as an unmapped material test.

## Check the walk and progression

From a committed Linux checkout with Git, Rust, Godot and coreutils installed,
run `bash scripts/smoke-godot.sh` from anywhere inside the repository. The script
exports the exact commit, rebuilds the offline assets, and tests both landmarks
in a disposable Godot profile. It ignores local generated files and player
saves. Set `GODOT_BIN` if Godot is installed under a different command name.
This tests gameplay and setup, not Forward+ visual quality. Pass `--illustrative-parking`
to the smoke script to replay the same walk with car colliders enabled.

Use an **empty disposable Godot user-data profile**; the test refuses to write
into an existing mission save. On Linux:

```sh
qa="$(mktemp -d)"
XDG_DATA_HOME="$qa/data" XDG_CONFIG_HOME="$qa/config" XDG_CACHE_HOME="$qa/cache" \
  godot --headless --path godot --fixed-fps 240 --script res://tests/mission_route.gd
```

The test walks the exported streets with the normal CharacterBody collisions,
checks both gates, interacts through the game input handler, and reloads the saved
state. It should end with `DILLI_TEST_MAPPED_MISSION_ROUTE_OK`.

To check footfalls, use the same prepared map and helper in a fresh profile.
The headless test checks PCM generation, cue timing and movement without
queuing playback on the audio device. Use the launch command above to listen.

```sh
(
  qa="$(mktemp -d)" || exit 1
  export XDG_DATA_HOME="$qa/data" XDG_CONFIG_HOME="$qa/config" XDG_CACHE_HOME="$qa/cache"
  godot --headless --path godot --script res://tests/footsteps.gd &&
  godot --headless --path godot --script res://tests/footsteps.gd -- --footsteps
)
```

To test the pocket map in a prepared Linux build, use a fresh profile:

```sh
qa="$(mktemp -d)"
(
  export XDG_DATA_HOME="$qa/data" XDG_CONFIG_HOME="$qa/config" XDG_CACHE_HOME="$qa/cache"
  godot --headless --path godot --fixed-fps 240 --script res://tests/pocket_map.gd &&
  godot --headless --path godot --fixed-fps 240 --script res://tests/pocket_map.gd -- --map-journey &&
  godot --headless --path godot --fixed-fps 240 --script res://tests/pocket_map.gd -- --map-unlocked
)
```

The first and last checks cover the map before and after the unlocks, including
320 × 240 layout, camera input, focus loss, and unchanged progress. The middle
one repeats the physical journey with M held, using the normal mission hand-ins.

[Maps, material rights, and accuracy limits](../docs/real-world-source.md)

For the separate opt-in background actor, see [the local pedestrian preview](PEDESTRIAN.md).

![Pocket map after unlocking Central Park and the Gate 1 exterior](../docs/screenshots/connaught-place-pocket-map.webp)
