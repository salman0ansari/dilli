# Finding Inner Circle on foot

Two double-sided signs hang inside the A and B Block colonnades. Walk
toward one from either direction, turn between the columns on the arrow
side, and you can reach a painted Inner Circle crossing without taking a
job. The block name identifies where you are. The arrow **doesn't** offer
a way past a locked landmark.

![B Block exit toward Inner Circle, from the walking camera](screenshots/connaught-place-arcade-exit.webp)

Native 1280 × 800 Godot 4.7.2 Forward+ frame under software Vulkan, with
the usual caption and mission offer. No optional scenery or map overlay.

## What is mapped?

The [public vector excerpt](../data/connaught-place/README.md) supplies
the buildings and crossings on road `way/23133486`. The Delhi Urban Art
Commission's [existing-condition analysis, PDF page 8](https://duac.org.in/Upload/City%20Level%20Studies/Transport%20studies/653965875707532.pdf#page=8)
describes the Inner Circle pedestrian crossings. It isn't a source of
sign designs or locations.

| Fitted arcade | Exterior | Painted crossing |
| --- | --- | --- |
| A Block | `relation/8478230` | `way/1234918808` |
| B Block | `way/125439746` | `way/1234918811` |

Map data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright),
[ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/).

These are original game signs, **not** a survey or real-world directions.
The panel shares one opaque hardware mesh between both sites. The type is
shaded, world-sized and fixed to each face, with no billboard or HUD
layer. Both faces point through the same opening. A sign is omitted if
its matching facade, ceiling height, setback, columns or painted crossing
aren't present in the export. No new colliders or lights are needed.

## Verify

Use a [prepared full ring and mission helper](../godot/README.md), not the
small B Block export. From the repository root, run with a disposable profile:

```sh
XDG_DATA_HOME="$(mktemp -d)" godot --headless --path godot --fixed-fps 240 \
  --script res://tests/arcade_exits.gd
```

The test checks the signs from both sides and walks from spawn to each
crossing and back using the existing character, collisions and locked
boundaries. It checks that no mission, save or route planner is activated.
To include the optional tree and car colliders, append
`-- --estimated-landscaping --illustrative-parking`.

To capture the actual approach and turn frames on a Vulkan desktop:

```sh
out=$(mktemp -d)
DILLI_SIGNS_OUTPUT="$out" XDG_DATA_HOME="$(mktemp -d)" \
  godot --path godot --resolution 1280x800 --rendering-method forward_plus \
  --rendering-driver vulkan --disable-render-loop --fixed-fps 240 \
  --script res://tests/arcade_exits.gd
```
