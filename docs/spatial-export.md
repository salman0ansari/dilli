# Optional spatial street export

The default is still a **single GLB mesh**, imported with Godot’s usual
compression. Spatial export trades more draw calls for less submitted
geometry. It does not cull at export time, simplify triangles, change the
playable map, adjust collision or alter saved progression.

## Generate it

To test the layout without modifying the installed scene, use a new directory:

```sh
out="$(mktemp -d)"
cargo run --locked --release -p dilli-streets --example export -- \
  --spatial data/connaught-place/ring-excerpt.json "$out/connaught-place.glb"
cargo test --locked -p dilli-streets
```

To try the spatial layout **in a disposable build**, use the
[normal Godot setup](../godot/README.md) but add `--spatial` before the
exporter's input path. For the generated GLB, open the Godot Import panel,
enable **Meshes → Force Disable Compression**, and reimport. Its import
configuration then contains `meshes/force_disable_compression=true`.
This setting applies to the GLB, not textures. Do not force it on the
default build. Re-export without the flag and turn the import option off
to switch back.

A mesh’s compression bounds depend on the positions in that mesh.
Compressing neighboring cells separately can produce bright flecks at
touching surfaces, particularly under the arcade. The comparison below
disables mesh attribute compression **on both inputs**. It measures layout,
not the speed of the default compressed installation.

The counts, hashes, and timing observations below describe the archived
benchmark before the fitted arcade door mounts were added. Current exports
include the extra fittings in both layouts. See [door fittings](arcade-displays.md#door-fittings).

## How the layout works

- A deterministic 48 m XZ grid is relative to the fitted circle centre.
  Connected indexed triangles stay together even across grid boundaries.
  Sparse material batches under 15,000 triangles and cells with fewer than
  850 triangles per material are pooled to limit the extra draws.
- Positions, normals, tangents, UVs and linear vertex colours retain their
  original encoded values. The model axes, named materials and transform
  remain unchanged. The example has 480,416 triangles. Both GLBs include
  734,263 vertices, of which 31 are unused by the triangle stream after
  the tessellator removes slivers. Godot imports 734,232 referenced vertices
  in each layout.
- The JSON sidecar always addresses the **logical per-material index
  stream**. Each spatial primitive's `extras.sourceIndexRanges` contains
  `[first_index, index_count]` runs in local output order. For example,
  `[[120,6],[189,3]]` maps its first six local indices to 120–125 and the
  next three to 189–191. Offsets are indices, not bytes or triangle IDs.
  GLB optimizers and engine imports may discard extras; inspect the exported
  file for provenance.
- The manifest is byte-identical, including 243 building outlines, 148
  fence segments, all three park openings, Gate 1's public-footway polygon,
  the starting position, mission anchors, obstacle bounds, tree sites and
  113 estimated parking sites. None of the illustrative vehicles are baked
  into either GLB. See [the source and accuracy limits](../crates/dilli-streets/README.md).

## Reproduce four lossless views

From a Linux desktop with a working Vulkan display, Rust, Godot 4.7.2
and standard shell utilities, run:

```sh
bash scripts/compare-spatial.sh
```

Set `GODOT_BIN` to choose an executable. The script keeps a fresh directory
and prints its path. It builds all nine 1024 px material sets at seed 3,
generates both GLBs, compares the paired sidecars and invokes
[`spatial_probe.gd`](../godot/tests/spatial_probe.gd) four times in
mono → split → split → mono order. It does **not** change the active
project’s imported assets, launch missions or read a player save.

The probe uses the game's lighting and material remapping, an attribution
overlay and a fixed 1280×800 Forward+ viewport. It excludes moving foliage
and optional parked cars from the pixel comparison. These are not normal
gameplay screenshots. All poses use a vertical field of view of 69°, near
0.085 m, far 230 m and +Y up. Metric positions are [X east, Y up, Z south].

| Pose | Eye | Look at |
| --- | --- | --- |
| Arcade | 267.93185, 1.65, −310.9745 | 253.13217, 3.1, −313.19315 |
| Crossing | 264.87, 1.65, −287.84 | 267.58, 0.05, −271.45 |
| Gate 1 | 194.75, 1.65, −254.90 | 199.014, 2.44, −258.701 |
| East | 436.1, 1.65, −109.25 | 453.42, 4.80, −129.02 |

The arcade pose is read at full precision from the sidecar. Each pass
produces one PNG per camera and `telemetry.json` with import flags,
counts and eight successive post-draw intervals per pose following four
warm-up frames. Inspect differences if a comparison fails: pixel identity
is a within-machine check, not a promise about rendering across drivers.

## Observations

A first matched run on software Vulkan, llvmpipe (LLVM 19.1.7, 256 bits),
imported **zero** compressed surfaces for both GLBs. A regular import control
had 13 compressed surfaces. Static PNGs matched byte-for-byte at all four
views, including arcade seams, shadows, glazing and sign lettering.

| Metric | Single mesh | Spatial |
| --- | ---: | ---: |
| File bytes | 46,900,052 | 47,031,696 |
| Meshes / surfaces | 1 / 13 | 38 / 107 |
| Arcade: submitted primitives / draws | 2,402,410 / 67 | 721,440 / 154 |
| Crossing | 2,402,410 / 67 | 567,265 / 155 |
| Gate 1 | 2,402,410 / 67 | 682,300 / 155 |
| East | 2,402,410 / 67 | 666,831 / 149 |
| Median wall interval | 327.19 ms | 181.65 ms |
| 95th percentile | 424.03 ms | 306.51 ms |
| Worst observed interval | 485.43 ms | 579.45 ms |

An independent A/B/B/A rerun with a fresh material bake and the current
scene gave medians of 314.13 ms and 223.26 ms respectively. P95 was 465.89
vs 411.49 ms, and maxima 555.56 vs 555.09 ms. All four pose hashes matched
across both experiments (32 PNGs).

These are **submitted** primitives across render passes, including shadows
and the overlay, not unique map triangles. Both table columns cover 64
measured frames; p95 uses nearest rank. Spatial submission fell 70–76%,
but draw calls more than doubled and the worst sample was **slower**.
Frame intervals include CPU scheduling and presentation on shared software
rendering. They are not GPU timings, hardware FPS or a stutter guarantee.
Retest on target devices before changing defaults.

[Raw frame records and hashes](qa/spatial-profile.json) include the paired
run above and an independent rerun from the script. The ordinary mission
test also passed with the spatial model imported into the current app:
once with mapped trees only, then with the additional tree layer and all
59 host-selected car colliders. Both passed the locked approaches, actual
walking, hand-ins, unrestricted revisits and reload checks.

Map and pose source: © OpenStreetMap contributors, ODbL 1.0.
[Attribution and projection](../data/connaught-place/README.md). Public
exterior study only; geometry fittings are not navigation guidance.
