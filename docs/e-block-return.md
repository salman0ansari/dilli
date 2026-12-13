# E Block · the side facing Radial Road 6

Follow the **teal** walk on the [pocket map](pocket-walks.md) from B through D.
Just before the [E Block turn](e-block.md), look left past the tree. The
side wall has closed louvres, half-round fanlights and a narrow stone apron.
The shaded arcade still begins at the corner on the right.

![E Block in Dilli: fanlights behind the tree, near the turn into the arcade](screenshots/e-block-return.webp)

[Same player view before the change](screenshots/e-block-return-stock.webp).
These are 1280 × 800 Godot 4.7.2 Forward+ captures, reached on foot with no
scenery switches, camera relocation or photo overlay. The player eye is at
`(440.928, 1.651, -227.408)` in game metres.

## What is known and what is fitted

- [OSM relation 16792966](https://www.openstreetmap.org/relation/16792966)
  supplies the building outline, not the appearance. On the
  [projected excerpt](../data/connaught-place/README.md), outer edge
  17→18 runs 24.55 m beside Radial Road 6. The game's inset ground wall
  turns at vertex 17: segments 16→17 and 17→18 measure 3.73 m and 20.93 m.
  The middle band follows the original rim, while the lower and upper
  sections follow the inset. A fascia closes the gap under that overhang.
- The [Delhi Urban Art Commission's existing-conditions study, p. 59](https://duac.org.in/Upload/City%20Level%20Studies/Transport%20studies/653965875707532.pdf#page=31)
  places the blocks and describes the covered walk and open pavement.
  The [NDMC façade painting tender, §2.1](https://ndmc.gov.in/public_notice/BiddingDocumentPaintingworkCP.pdf#page=5)
  includes E Block and describes plaster and painted windows. Neither is
  a measured elevation of this wall. The [frontage review](../crates/dilli-streets/fitted-frontages.md)
  does not establish a colonnade on this side, so none was extended here.
- All seven bays, fanlights, shutters, trim, colours and paving are original
  game designs. The existing height is an estimate, not a survey or proof
  of the pictured window arrangement. No photo, logo, business name,
  interior or new entrance is included.

The low relief projects up to 84 mm from the ground wall, inside the
existing wall collision margin of 90 mm. The 1.49 m strip along the wall
is a surface finish, not a step or a new route. There is **no loss of
walkable width** and no new access, traffic or crossing information.
Map data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright),
[ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/).

## Repeat the check

With the [prepared source project](../godot/README.md#run-the-source-project)
and mission helper, use a disposable profile. The [test](../godot/tests/e_block_return.gd)
walks about 667 m from B through D to E and back with W input, checks
the two locks and both save paths, rejects shifted footprints and tests
16 rays against the original collision wall.

```sh
XDG_DATA_HOME="$(mktemp -d)" godot --path godot --headless --audio-driver Dummy \
  --fixed-fps 60 --script res://tests/e_block_return.gd

out=$(mktemp -d)
DILLI_SIGNS_OUTPUT="$out" DILLI_RETURN_COMPARE=1 XDG_DATA_HOME="$(mktemp -d)" \
  godot --path godot --display-driver x11 --audio-driver Dummy --resolution 1280x800 \
  --rendering-method forward_plus --rendering-driver vulkan --fixed-fps 240 \
  --disable-render-loop --script res://tests/e_block_return.gd
```

## Render cost at this viewpoint

The comparison above alternates the new mesh hidden (A) and visible (B)
in the same warm scene. The hidden frame matched the unmodified parent
build byte for byte. Two runs of the **ABBABAAB** sequence give 16 groups:
ignore the first draw in each and time the next two with the wall clock.
The fixed step is for walking, **not** the measured frame rate.

| At the tree, 1280 × 800 | Visible draws | Visible primitives | Median ms | Min–max ms |
| --- | ---: | ---: | ---: | ---: |
| Previous view | 40 | 517,486 | 576.6 | 493.7–844.5 |
| With return | 44 | 523,386 | 619.0 | 555.3–776.6 |

This is **synchronous drawing plus image readback**, not normal gameplay FPS.
The Linux x86-64 runner used X11, software Vulkan (llvmpipe, LLVM 19.1.7),
two Mesa workers, CPU affinity 3 and 4 and nice level 10. Other scheduled
renderer and benchmark jobs were held during measurement; the host was
shared, not CPU-isolated. No new textures or lights were loaded.

A second comparison tried disabling just the new mesh's shadow casting.
Across all six orders twice (24 timed samples per option), the medians
were 516.3 ms stock, 550.3 ms fitted and 558.6 ms without those shadows.
Their ranges were 456.1–638.4, 486.6–691.6 and 487.7–628.4 ms respectively.
The ranges overlap. Removing shadows changed the image without a clear
speed benefit, so the fitted version retains them. No physical GPU, other
driver or display resolution was benchmarked.
