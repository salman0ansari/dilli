# Optional B Block pedestrian

A developer preview of **one background walker**, not a quest character or
crowd system. The default game loads no walker script, track or actor. The
player can pass through the figure; it fades near the camera and at distance.
There is no navigation query, save data, interaction, collider or download.

Use the normal [mapped Godot setup](README.md) with its **monolithic** exterior
and local mission helper. If the reviewed artwork is available, verify its
manifest separately and copy `terrace-walker.glb` into
`godot/assets/generated/` after preparing the project. That directory is ignored.
From the project root:

```sh
godot --path godot -- --illustrative-walker
```

Only the reviewed local binary is supported: **4,390,176 bytes**, SHA-256
`894a8ad831f51d4a13090c573c34d541758b49c21abee2b6b68ca51f57422a78`.
The flag is opt-in. If the file is unavailable, changed, or paired with an
untested map, the preview prints one short diagnostic and the game continues
without it. This source-tree preview is not an exported PCK installation.

## Provenance

The fully clothed adult is synthetic. The mesh and rig use
[MakeHuman Community CC0 asset data](https://github.com/makehumancommunity/mpfb2/blob/v2.0.18/LICENSE.md#c-the-license-for-the-bundled-assets),
not MPFB program code. Clothes, hair, eyes and skin use the
[official CC0 system assets](https://static.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html).
The motion is an original analytic two-step. The separate artwork bundle
includes `provenance.json`, `size-report.json`, the unmodified
[CC0 legal text](https://github.com/makehumancommunity/mpfb2/blob/v2.0.18/LICENSE.ASSETS.md)
and SHA-256 checksums. No imported mocap, resident likeness or identity.

The precomputed 405-point terrace loop is an invented in-game path, not
real pedestrian tracking or directions. It follows the fitted public arcade.
Mapped exterior © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright),
ODbL; see the existing map notices in this project.

## Validation

```sh
bash godot/tests/check_pedestrian.sh godot /absolute/path/to/terrace-walker.glb
```

The acceptance script needs Linux, Bash, Python 3, sha256sum, Godot 4.7.2 and a
prepared project. It uses disposable copies and profiles. It checks default,
absent, same-length bad bytes, changed track, two complete loops with and
without illustrative props, a real player crossing, narrow HUD, gate boundaries
and both mission unlocks plus free revisits after a scene restart.

The native screenshot probe uses a new profile, an empty output folder and the
installed asset. The first shot uses spawn; only the camera is repositioned for
the two inspection shots. The actor continues to walk normally.

```sh
out=$(mktemp -d)
XDG_DATA_HOME="$(mktemp -d)" godot --path godot --fixed-fps 25 --disable-vsync \
  --resolution 1280x800 --rendering-method forward_plus --rendering-driver vulkan \
  --script res://tests/preview_frame.gd -- "$out" --illustrative-walker \
  --estimated-landscaping --illustrative-parking --illustrative-sky \
  --illustrative-glazing --msaa4
```

The route, source map, monolithic GLB and actor hashes are pinned in
`background_walk.gd`. Keep the route's LF ending. **When the map changes,
regenerate the route and recheck full-mesh, gate, anchor, floor and prop
clearance before changing any pin.** Do not widen tolerances or accept
unreviewed input to make the preview appear. Changes to generated props or
physics also need a new sweep even if the map bytes have not changed.

## Native preview

![A background walker on the B Block arcade](../docs/screenshots/connaught-place-arcade-walker.webp)
