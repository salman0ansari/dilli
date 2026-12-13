# Dilli · Connaught Place

A native Godot build for mapped public exteriors and optional missions. The
existing Rust game remains the default executable for its separate simulation,
economy and save system. No existing game saves are modified by Godot.

## Connaught Place playable preview · Linux x86_64

In the extracted `Dilli-Connaught` folder, use `./Play`. The public arcade is
open without accepting any job. The two original errands unlock Central Park
and the Gate 1 exterior as usual. The Palika garden extension is a free-roam
preview unless you start with `--palika-errand` to gate it behind the optional
[handbill delivery](#optional-prototype-the-garden-handbill). This build has a
separate **Dilli Connaught Preview** profile. No editor or account is required.

```sh
sha256sum -c SHA256SUMS
./Play --check
./Play --palika-errand --estimated-landscaping --footsteps
```

The switches are independent and off by default. For controls, visual options,
hardware requirements and save details see [START-HERE](../scripts/linux-preview/START-HERE.txt).
The startup check is headless and does not test your graphics driver.

### Build the preview from a committed tree

Use Linux x86_64, GNU tools, Git, a C linker, Python 3 and the official
Rust 1.100.1 host toolchain including standard-library notices. Get the
official [Godot 4.7.2 Linux x86_64 editor and export templates](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable).
Extract `templates/linux_release.x86_64` from the templates archive. From the
repository root, populate the Cargo cache once, then run the offline recipe:

```sh
cargo fetch --locked
GODOT_BIN=/path/to/godot scripts/package-godot.sh \
  /path/to/templates/linux_release.x86_64 dilli-connaught-place-linux-x86_64.tar.gz
```

Use a new output name. The script reads committed files, not a working game
profile. It checks the editor, template and 32 generated assets, starts the
release, tests the two jobs and optional third against the exported pack,
then writes the source Git tree and checksums into the archive. The source
project instructions below still use the normal ring unless explicitly
exported with the terrace switch.

## Run the source project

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
window. It never starts a mission, calculates a route, or writes a save.

On the reviewed maps, [two free walks](../docs/pocket-walks.md) start at
B Block. Follow the teal line east to D Block and E north, or the plum
line west around the park to F plaza. The gap between E and F is deliberate.

The B Block arcade is open right away. Solve Noor's sketchbook errand to
open the Central Park recreation, then complete the prints delivery to unlock
the fitted Rajiv Chowk Gate 1 **exterior approach**. Once unlocked, either
place can be revisited without starting another mission. The game writes a
separate progression record under Godot's local user data directory. These are
fictional missions in a public-exterior reconstruction, not real access rules.
There are no station descents, platforms or private interiors.

For a walk before either errand, follow the park's outer pavement east
to [D Block and the Gate 3 exterior](../docs/d-block.md). The four raised
steps and blue number box are scenery, not another usable Metro gate.
The rose-edged paving curves past a bollard towards the colonnade.
Continue around the [E Block corner](../docs/e-block.md) to the first
deep setback. Look for the pair of stone roundels on the outdoor turn.

For a different free walk in this source build, head **west** around the
park, then south to [F Block on Radial Road 7](../docs/f-block.md).
The two flower beds and four timber benches are fitted game scenery.
The short E Block pavement opposite does not join the northern walk here.

On the terrace export, the south path also leads to the
[Palika Bazar frontage](../docs/palika-bazar.md). Look for the green
bilingual sign at the garden fork. These are closed market grilles,
not the Metro gate. Both side paths are open as far as the existing
optional terrace boundary.

Tree positions default to mapped OpenStreetMap points; meshes, species and
dimensions are illustrative. To enable separately labeled inferred landscaping,
append `-- --estimated-landscaping` to the Godot launch command. It does not
change rewards, access or saved progress. On the ring map this also adds two
low bottlebrush borders to the Central Park walk. The planting is a design
interpretation. [Tree bake and park sources](TREE_ASSETS.md#central-park-entrance).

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

## Native rendering checkpoint

![The Connaught Place arcade and its reconstructed curb, with illustrative trees and parked cars](../docs/screenshots/connaught-place-curbside.webp)

Native Godot Forward+ preview with optional illustrative cars and planting
enabled. Shop displays are original dressing, not reproductions of real shops.

The [A and B Block exit signs](../docs/arcade-exits.md) point through
the colonnades toward Inner Circle. Both crossings are reachable before
taking an errand.
Look back from the A Block forecourt to see the
[arched fanlight and folding shutters](../docs/a-block.md).

![Looking back from the planted Central Park path toward the arcade](../docs/screenshots/central-park-planting.webp)

After the park unlock, from the normal walking camera. Native Godot Forward+
with `--estimated-landscaping --msaa4`, not a photograph or a survey.

Follow the inner park path to the [open-air amphitheatre](../docs/central-park-theatre.md).
Walk in through one aisle, cross the stage and return through the other.
The two map outlines are public data; the stonework and tier heights are fitted.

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

For the shutdown check, use a Linux desktop session, not headless mode. The
Dummy driver exercises the mixer without testing speakers. Each run closes
the mapped game in the frame a step starts, checks that a captured mouse is
released first, and checks the complete shutdown log for leaked objects.

```sh
(
  set -eu
  qa="$(mktemp -d)"
  export XDG_DATA_HOME="$qa/data" XDG_CONFIG_HOME="$qa/config" XDG_CACHE_HOME="$qa/cache"
  for how in escape window; do
    log="$qa/$how.log"
    DILLI_TEST_CLOSE="$how" timeout 90 godot --path godot --verbose --audio-driver Dummy \
      --disable-render-loop --script res://tests/footstep_exit.gd -- --footsteps \
      >"$log" 2>&1 || { tail -30 "$log"; exit 1; }
    grep -Fx "DILLI_FOOTSTEP_CLOSE_OK $how" "$log"
    if grep -E 'ERROR:|ObjectDB|Leaked instance' "$log"; then exit 1; fi
  done
)
```

With footfalls enabled, Esc and window close stop new steps immediately. The
game waits only while the mixer still owns the last playback, checking a
110 ms deadline each frame. Idle exits and the default silent game skip the
wait. A direct `SceneTree.quit()` in an external tool bypasses this cleanup.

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

## Optional prototype: The garden handbill

The terrace export and the errand are **separate switches**. The ordinary
ring stays a two-job game. Exporting the terrace alone leaves its public
garden freely walkable. The extra launch flag gates only the new garden past
the former south edge, not the old crossing, steps, or northern paths.

On this game map, **Palika terrace** is absent from the ordinary export.
The terrace-only build shows **Free roam preview**, not a completed job.
When the errand is enabled, its row follows the saved game: **Locked** until
hand-in, then **Open**. **Unavailable** means the game cannot verify access.
The outline shows the playable extension only. It isn’t a guide to real access.

Use a separate copy of the prepared project above. Rebuild the local mission
helper from this revision. From the repository root on Linux:

```sh
cargo build --locked -p dilli-progression --bin dilli-missions
cp "${CARGO_TARGET_DIR:-target}/debug/dilli-missions" godot/bin/
cargo run --locked -p dilli-streets --example export -- --palika-terrace \
  data/connaught-place/ring-excerpt.json godot/assets/connaught-place.glb
godot --headless --path godot --editor --import
godot --path godot --rendering-method forward_plus -- --palika-errand
```

After completing both B Block jobs, hold **M** to find the yellow envelope.
Follow its short line to the pickup on Central Park’s south path, not to the
locked terrace. The map heading shows **E · Take handbill** when you’re close
enough. Press **E** to take the job. The envelope moves to the garden steps,
where **E · Drop off handbill** completes the delivery. Only then does the
envelope disappear and the terrace open for free exploration, even after a
restart. This is Noor’s fictional event, not a market entrance or real-world
access information.

![The envelope marks the pickup while Palika terrace is still locked](../docs/screenshots/palika-handbill-pickup.webp)

Native Godot Forward+ capture with illustrative planting, parked cars, sky
and glazing enabled. Holding M never accepts the job or writes a save.

The two original errands still use `user://dilli-progression-v1.txt`. The
first explicit handbill action creates a separate `.palika-v1` sibling;
walking, checking the offer, or taking the new job never rewrites a completed
original record. The sibling cannot grant either old unlock. It’s ignored
outside this preview. Unverified geometry, an old helper, or an invalid
sibling hides the errand without overwriting existing progress. The optional
background walker is specific to the original export and stays off here.

To test in a **fresh disposable** Linux profile, use the prepared terrace build:

```sh
qa="$(mktemp -d)"
(
  set -e
  export XDG_DATA_HOME="$qa/data" XDG_CONFIG_HOME="$qa/config" XDG_CACHE_HOME="$qa/cache"
  probe() {
    name="$1"; shift
    godot --headless --path godot --fixed-fps 60 --script "res://tests/$name.gd" -- "$@"
  }
  probe mission_boundaries --palika-errand
  probe mission_route
  probe palika_route
  probe handbill_checks
  probe handbill_checks --palika-errand
  probe handbill_route --palika-errand
  probe palika_route --palika-errand
)
```

This earns the original two unlocks normally, checks both sides of the new
gate and a planner detour, completes the errand, then repeats the garden loop
after reload. The tests never inject player progress.

To check the map throughout the errand, repeat the sequence above in another
empty profile with these probes instead:

```sh
  probe pocket_map
  probe pocket_map --map-journey --palika-errand
  probe pocket_map --map-unlocked
  probe pocket_map --map-unlocked --palika-errand
  probe pocket_handbill --palika-errand
  probe pocket_map --map-unlocked --palika-errand
  probe palika_route --palika-errand
```

Here `--map-unlocked` means the **original two** jobs are complete. The test
reads the terrace state separately and keeps M held during the two job
walks and the handbill delivery. No probe grants an unlock directly.

![The garden terrace opens after a handbill delivery](../docs/screenshots/palika-terrace-handbill.webp)

Native developer capture on the opt-in prototype branch. Untested skyline
details remain placeholder volumes.

![The unlocked terrace on Dilli’s in-game pocket map](../docs/screenshots/palika-terrace-pocket-map.webp)
