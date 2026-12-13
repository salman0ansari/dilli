# An optional walk through B and D Blocks

Look along the colonnade at B Block, or follow the [free D Block walk](../docs/d-block.md)
past the blue 3. A pedestrian passes between the columns and the pavement.
This is one background figure at a time, not a crowd, a mission character or
a simulation of real people.

![A pedestrian approaching along the D Block arcade in the native game](../docs/screenshots/d-block-pedestrian.webp)

## Run from source

This is **off by default**. The Linux playtest does not include the model
or accept this flag. Prepare the [Godot project](README.md#run-the-source-project)
first, including the monolithic ring export, imports and local mission helper.
Both the standard ring and the reviewed `--palika-terrace` export are supported.

Use the separate **dilli-terrace-walker.zip** artwork, not an arbitrary GLB.
After extracting it, verify `sha256sum --check SHA256SUMS` in the artwork
folder. Check the model digest below **before** placing it in an editor
project. With the editor closed, run from the repository root:

```sh
art=/absolute/path/to/extracted/artwork
sha=894a8ad831f51d4a13090c573c34d541758b49c21abee2b6b68ca51f57422a78
test "$(sha256sum "$art/terrace-walker.glb" | cut -d' ' -f1)" = "$sha" &&
  cp "$art/terrace-walker.glb" godot/assets/generated/ &&
  godot --path godot -- --illustrative-walker
```

`assets/generated/` is ignored by Git. The runtime only parses a verified
4,390,176-byte local buffer. The track has its own SHA-256, and the map
JSON and mesh must match **as a pair**. A missing or changed model, bad
course or unreviewed layout skips the figure. Without the switch the game
doesn't load the pedestrian script, path or actor. No downloads or save
migration are involved.

## What moves

Both circuits advance continuously from fixed offsets, independently of
game randomness. B Block keeps its original 405 samples (60.78 m). D Block
uses 447 samples (67.04 m) and a slightly slower gait. Its two strands
follow the fitted columns, one under the arcade and one outside. Rounded
ends pass between columns 6–7 and 19–20, counted along the fitted row
from the northwest. Neither walk uses the service aisle or enters a station.

The paths are more than 145 m apart at their closest. The figure fades
between 50 and 60 m, so the same 53-joint rig can serve the nearer track
without a visible jump. It also fades before you can walk through it.
There is no collision body, navigation request, extra footstep audio,
interaction or progression attached to it.

The paths are fictional. They are not tracking data, real routes or
access advice. The [D Block map references](../docs/d-block.md#what-is-mapped)
and fitted alignment use © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright),
[ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/).

## Artwork

The fully clothed adult is synthetic. Its body and rig use
[MakeHuman Community MPFB 2.0.18 asset data](https://github.com/makehumancommunity/mpfb2/blob/v2.0.18/LICENSE.md#c-the-license-for-the-bundled-assets),
not add-on code. Clothing, shoes, hair, eyebrows, eyes and skin come from
the [official CC0 system assets](https://static.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html).
The two-step animation is original, with no imported mocap or resident
likeness. The [asset licence](https://static.makehumancommunity.org/about/license.html)
is separate from the project code and map licences.

The artwork bundle includes the [CC0 text](https://github.com/makehumancommunity/mpfb2/blob/v2.0.18/LICENSE.ASSETS.md),
`provenance.json` (upstream archives and 31 input digests),
`size-report.json` (the installed `walk-mixed` model and six embedded
texture digests) and `SHA256SUMS`. The larger intermediate model in the
provenance file is **not** the one to install.

## Verify

```sh
bash godot/tests/check_pedestrian.sh godot "$art/terrace-walker.glb"
```

This Linux check uses Bash, Python 3, sha256sum, Godot 4.7.2, a prepared
checkout and disposable profiles. It exercises default, missing and
same-length corrupt inputs, both tracks with and without optional props,
player pass-through and fade, gate boundaries, narrow HUD, both original
jobs and reload. The B–D–B walk tests that the handover happens out of
view and that neither original lock nor save state changes.

For new geometry, repeat the clearance review **before** changing any
pin in [background_walk.gd](background_walk.gd). Keep LF endings in
[terrace.json](terrace.json). The current review sampled the skinned
gait at 241 phases (maximum reach below 0.536 m) and checked both
polylines every centimetre against both exported meshes. All samples
lay on the 0.068 m pavers; 4–5 mm floor trim counts as ground.
The nearest above-ground mesh projections were over 0.68 m away on B
and 0.72 m on D. The live physics test checks a 0.55 m radius, 1.90 m
high cylinder at 7,500 steps per track. These are game checks, not
measurements of the real arcades.

### Matched native views

The D Block image above is the `d-block.webp` player-eye frame, captured
with only the walker switch. The test walks to both viewpoints and turns
the regular camera; it doesn't place the figure or move the player by
teleport. For the same view without the actor, repeat with new directories
and omit the last switch.

```sh
out=$(mktemp -d)
DILLI_SIGNS_OUTPUT="$out" XDG_DATA_HOME="$(mktemp -d)" \
  godot --path godot --display-driver x11 --resolution 1440x900 \
  --rendering-method forward_plus --rendering-driver vulkan \
  --disable-render-loop --fixed-fps 60 --script res://tests/arcade_life.gd \
  -- --illustrative-walker
```

[Earlier B Block preview with illustrative props](../docs/screenshots/connaught-place-arcade-walker.webp)
