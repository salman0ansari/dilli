# Looking up at A Block

Follow the A Block sign through the columns towards Inner Circle. On the
paved forecourt, turn back towards the arcade. A semicircular fanlight
breaks up the run of rectangular windows. Get closer to see the folded
shutters, the separate slats and the ledge under the arch. No errand is
required to reach this view.

![A Block from across the forecourt](screenshots/connaught-place-a-block.webp)

![The fanlight and hinged shutters from below](screenshots/connaught-place-a-block-arch.webp)

Both frames come directly from the walking camera in Godot 4.7.2
Forward+ at 1440 × 900 on software Vulkan. No optional scenery flags.

## What is real, and what is fitted?

- **Map:** The [ring excerpt](../data/connaught-place/README.md) identifies
  [A Block](https://www.openstreetmap.org/relation/8478230). The model
  follows five consecutive edges of its upper outline (vertices 37–42
  in the exported sidecar), not a line drawn across the inset shopfronts.
  Map data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright),
  [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/).
- **Architecture:** The Delhi Urban Art Commission's [existing-condition
  plan, §5.4, p. 59](https://duac.org.in/Upload/City%20Level%20Studies/Transport%20studies/653965875707532.pdf#page=31)
  places A Block in the ring and documents the covered colonnades.
  Mayank Austen Soofi's [Diwali walk, 7 November 2026](https://thedelhiwalla.blog/2026/11/07/city-life-diwali-walk-connaught-place/)
  identifies the A Block entrance arch. Neither source is a measured
  elevation. No photograph or map tile is used as a texture.
- **Game art:** The precise bay, height, radius, glazing pattern, mouldings,
  shutter positions and colours are estimates. The arch sits over the two
  stock upper windows in the middle span. The eight neighbouring windows
  keep their existing glass and screens. This isn't a survey, a shop
  identification or an entrance into a building.

[The fitting](../godot/a_block.gd) reuses the game's plaster and timber
surface maps. One static mesh batches plaster, painted woodwork and
opaque glass. Its lowest point is 5.06 m above street level. It adds no
collision, lights, triggers or per-frame scripts. An export without the
expected A Block outline and arcade dimensions keeps its original facade.

## Reproduce the walk

Prepare the [full ring or terrace and mission helper](../godot/README.md).
From the repository root, with a fresh disposable profile:

```sh
XDG_DATA_HOME="$(mktemp -d)" godot --headless --path godot --fixed-fps 240 \
  --script res://tests/a_block.gd
```

The test checks the mesh, winding, source binding and existing exit sign.
It walks from spawn, crosses the forecourt and returns without starting
a mission, route planner or save. Add
`-- --estimated-landscaping --illustrative-parking` for the optional obstacles.

On an X11 Vulkan desktop, save the five reached poses including the
unchanged sign view. The frames above are `plaza.webp` and `arch.webp`.

```sh
out=$(mktemp -d)
DILLI_SIGNS_OUTPUT="$out" XDG_DATA_HOME="$(mktemp -d)" \
  godot --display-driver x11 --path godot --resolution 1440x900 \
  --rendering-method forward_plus --rendering-driver vulkan \
  --disable-render-loop --fixed-fps 240 --script res://tests/a_block.gd
```
