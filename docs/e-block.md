# E Block · around the north corner

The [free D Block walk](d-block.md) now has a visible continuation. From
the Gate 3 side, follow the white columns clockwise to the end of D Block.
On the E Block side of Radial Road 6, look for the dark and rose-coloured
stone edging. It turns twice around the corner, past two inlaid roundels,
then follows the outside of the colonnade to its first deep setback.
The same path leads back. No errand is required.
The [Radial Road 6 side wall](e-block-return.md) has a row of shuttered
windows beside the turn. The corner arcade remains clear.

![E Block in the game: the paving turns between a tree well and the colonnade](screenshots/e-block-turn.webp)

This fills a **visual gap on existing walkable ground**. It does not open a
new district, add a shop or station interior, or reach Barakhamba Road.
Central Park and the Gate 1 exterior still have their original unlocks.

## Which part is fitted?

The checked route extends about 107.65 m one way beyond the earlier
D Block turn. Distances below are horizontal, from the
[projected map excerpt](../data/connaught-place/README.md), not a survey.

| Segment | Metres | Basis |
| --- | ---: | --- |
| D Block pavement, vertices 10–14 | 22.02 | [Sidewalk v3](https://www.openstreetmap.org/way/1236278172/history/3) |
| Radial Road 6 link | 27.80 | [Footway v2](https://www.openstreetmap.org/way/1236747413/history/2) |
| First leg of the outdoor turn | 5.739 | **Fitted**, from [the end of the pavement](https://www.openstreetmap.org/node/13633976944/history/2) to [the next surface vertex](https://www.openstreetmap.org/node/14109925430/history/1) |
| Second leg of the turn | 2.768 | [Footway v1](https://www.openstreetmap.org/way/1551307293/history/1), vertices 1→0 |
| E Block north frontage | 49.33 | [Footway v1](https://www.openstreetmap.org/way/1551307292/history/1), vertices 1–5 |

The radial pavement and E Block surface walk do **not** meet at a shared
node. The short
[other link](https://www.openstreetmap.org/way/1487225954/history/1) is
tagged `layer=-1`; this alone does not tell us whether it is usable at
street level. The exporter still omits it. Only the first leg in the table
bridges the gap, on the **outside** of the E Block outline.

The intersection with [Radial Road 6 v19](https://www.openstreetmap.org/way/24577483/history/19)
is shared node [11484318587 v4](https://www.openstreetmap.org/node/11484318587/history/4).
The node records a marked zebra crossing. The existing game processes the
way as a sidewalk, not a painted crossing. It has no zebra stripes here.
The new inlay starts on the far pavement; the road and paint are unchanged.
There is no moving traffic in this simulation. This is not real crossing,
accessibility or current access advice.

## Appearance and sources

The [Delhi Urban Art Commission's existing-conditions study, pp. 20–21](https://duac.org.in/Upload/City%20Level%20Studies/Transport%20studies/653965875707532.pdf#page=12)
discusses movement between blocks. Its [Inner Circle inventory, p. 59](https://duac.org.in/Upload/City%20Level%20Studies/Transport%20studies/653965875707532.pdf#page=31)
supports the public open walk and covered colonnade, not this exact corner
alignment. The [NDMC block plan, p. 82](https://www.ndmc.gov.in/public_notice/Combine%20Drawing_Parking11032017.pdf#page=82)
and [frontage notes](../crates/dilli-streets/fitted-frontages.md) locate
E Block. Nothing from a proposed redevelopment is treated as built.

The fitted paving, stone patterns, three tree grilles, lettering, mouldings
and round relief on the end face of the existing arcade are original game
designs, not observed details. The model uses the existing projected rim
of [relation 16792966](https://www.openstreetmap.org/relation/16792966) and
three tree points ([1](https://www.openstreetmap.org/node/14103530247/history/1),
[2](https://www.openstreetmap.org/node/14103537551/history/1),
[3](https://www.openstreetmap.org/node/14103557553/history/1)).
The trees do not move. No source picture, plan, map tile, logo or external
model is included. Projected map and test coordinates ©
[OpenStreetMap contributors](https://www.openstreetmap.org/copyright),
[ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/).

## Check the walk

Prepare the [source project](../godot/README.md#run-the-source-project)
and local mission helper. Start with a new disposable profile:

```sh
XDG_DATA_HOME="$(mktemp -d)" godot --headless --path godot --fixed-fps 60 \
  --script res://tests/e_block.gd -- --estimated-landscaping --illustrative-parking
```

The [test](../godot/tests/e_block.gd) checks the 8.508 m corner separately:
173 samples test paver coverage, clearance from the footprint and a
0.55 m radius collision probe. It steers the regular player's view and
feeds W events to the production controller for the full B–D–E–D–B walk.
The route bends around a tree on the park-side pavement and keeps the
existing bollard detour. The player returns within 9 cm of spawn after
about 667 m without accepting a mission, changing a lock or creating a save.

The screenshot above is `starting.webp` from a 1440 × 900 Godot 4.7.2 X11
Forward+ run on software Vulkan, without optional scenery or a free camera.
To reproduce the six player-eye views from the prepared project:

```sh
out=$(mktemp -d)
DILLI_SIGNS_OUTPUT="$out" XDG_DATA_HOME="$(mktemp -d)" \
  godot --path godot --display-driver x11 --resolution 1440x900 \
  --rendering-method forward_plus --rendering-driver vulkan \
  --disable-render-loop --fixed-fps 240 --script res://tests/e_block.gd
```
