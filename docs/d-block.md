# D Block · Gate 3 exterior

From the starter arcade, leave B Block towards Inner Circle. In the game,
follow the pavement east around the **outside** of the park. Hold **M**
for the north-up map. The blue 3 marks the outdoor landing opposite D Block.
The rose-edged paving continues on the far side of the parking aisle.
It bends left around a bollard and leads to a gap between the white columns.

![Gate 3’s exterior steps and blue number box, seen from the public apron](screenshots/d-block-gate-3.webp)

This is a **free walk**, not an extra station unlock. Gate 3 is a solid
street model: there is no station level, interaction or transport. Central
Park and the separate Gate 1 exterior still require their original errands.
The simulation has no moving traffic. This route is **not** real-world
crossing, accessibility or station-opening advice.

## What is mapped

- [Delhi Urban Art Commission, *Pedestrianisation of Connaught Place*, p. 59](https://duac.org.in/Upload/City%20Level%20Studies/Transport%20studies/653965875707532.pdf#page=31)
  identifies exit 3 facing D Block on the existing Inner Circle. The text
  describes the open and covered walks. The redesign on the next spread
  is **not** treated as built.
- The [surface node, v16](https://www.openstreetmap.org/node/928597607/history/16)
  identifies Rajiv Chowk Metro Gate No 3 at level 0. Its projected point
  (395.33 m east, 249.23 m north of the game origin) joins
  [the crossing, v3](https://www.openstreetmap.org/way/164675823/history/3)
  and [the paved path, v3](https://www.openstreetmap.org/way/720735032/history/3).
  This crossing is tagged as a footway over setts; it has no markings tag.
  The in-game surface stays unpainted.
- The [B Block crossing](https://www.openstreetmap.org/way/1234918811/history/1)
  meets [the park-side pavement](https://www.openstreetmap.org/way/720546574/history/2).
  On the D Block side the route crosses the existing
  [parking aisle](https://www.openstreetmap.org/way/720735033/history/3)
  to reach [the sidewalk](https://www.openstreetmap.org/way/1236278172/history/3)
  at [the fitted colonnade](../crates/dilli-streets/fitted-frontages.md).
  No new crossing, road paint, signal or through-building shortcut is added.

The [ring excerpt](../data/connaught-place/README.md) and projected QA
alignments are © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright)
under [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/).
No new map download is required to play.

## What is fitted

[CP Diaries’ 2016 street photographs](https://cpdiariesblog.wordpress.com/2016/07/22/lost-in-cp-finding-your-way-in-cp-and-understanding-cp-blocks/)
show a short raised approach, capped side walls, rails and a blue number
box at this gate. Those features inform an original model, not a trace.
The dimensions, orientation, four rises, surface colours, lettering,
landing depth, solid rear return and paving pattern are game estimates.
No photograph, advertisement, operator logo or station interior is used.

The existing game bollard near the D Block arcade stands just 0.36 m
from a straight line down the paving path. Instead of moving it or
removing collision, the fitted strip bends about 0.67 m to one side.
The test line passes 0.94 m from the post centre. The new paving stops
before each traffic lane. All original map and mission inputs are unchanged.

## Verify on foot

Use the [prepared map and local mission helper](../godot/README.md).
Run from the repository root with a **new, empty** profile:

```sh
XDG_DATA_HOME="$(mktemp -d)" godot --headless --path godot --fixed-fps 60 \
  --script res://tests/d_block.gd -- --estimated-landscaping --illustrative-parking
```

The [walk test](../godot/tests/d_block.gd) follows a 469 m game polyline
from spawn, turns on the apron, enters and leaves the arcade through two
different bays, then walks back. It checks the solid first riser, model
alignment, both original locks, the absence of a new save and the return
to the starting position. No free camera or player teleport is used.

For the native walking views, run without scenery flags and use an
empty output directory. The screenshot above is the `landing.webp` frame from Godot 4.7.2,
X11 Forward+ at 1440 × 900 on software Vulkan.

```sh
out=$(mktemp -d)
DILLI_SIGNS_OUTPUT="$out" XDG_DATA_HOME="$(mktemp -d)" \
  godot --path godot --display-driver x11 --resolution 1440x900 \
  --rendering-method forward_plus --rendering-driver vulkan \
  --disable-render-loop --fixed-fps 240 --script res://tests/d_block.gd
```
