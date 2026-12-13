# Central Park amphitheatre

Return Noor's sketchbook at the B Block arcade. Once Central Park opens,
follow the path from the first junction towards the inner loop. Walk
through one of the gaps in the curved banks to reach the stage. The
second aisle leads back to the original path. No other errand is needed.

![Looking from the north aisle across the stage towards the flag](screenshots/central-park-theatre.webp)

![The three banks and two walk-through aisles from the stage](screenshots/central-park-theatre-seating.webp)

Native Godot 4.7.2 Forward+ walking views at 1440 × 900 on software Vulkan,
using the Palika terrace export. No optional scenery flags, free camera,
image edits or third-party textures.

## Evidence and limits

- [NDMC's Central Park venue page](https://online.ndmc.gov.in/vb/ouser/central_Park.aspx)
  identifies the amphitheatre, seating and national flag.
  [Hindustan Times](https://www.hindustantimes.com/cities/delhi-news/delhi-metro-at-20-we-the-metrowale-101672165785939.html)
  describes a sunken stage and grassy slopes. Neither provides dimensions
  or a construction plan.
- The [two surface outlines](../godot/assets/central-park-theatre.tres)
  are a separate OpenStreetMap supplement. [Way 1252040477 v1](https://www.openstreetmap.org/way/1252040477/history/1)
  is tagged `leisure=bleachers`; [way 1252040478 v2](https://www.openstreetmap.org/way/1252040478/history/2)
  is tagged `amenity=stage`. The stage follows all twenty vertices of the
  roughly 161 m² mapped polygon.
  The existing ring, park boundary, gates and path data are unchanged.
- The terraces are original game geometry. Five rising courses, lawn
  strips, stonework, colouring, heights and two at-grade aisles are
  **estimates**, not a survey. The game has a flat park floor: it raises
  the seating around a walkable stage instead of cutting into the ground.
  No underground features, station stairs or new access points are used.

### Why the seats stop short

The existing public footway `way/164675808` crosses the back of the
mapped seating polygon. The game interpolates between the inner and
outer rims and builds only the front 60% of that depth. The nearest
tested seat collider corner stays over 2.81 m from the original route centre.
Only the three seating banks are solid; the stage, forecourt and two
aisles remain open. The mission guide sees the same oriented boxes as
the walking character.

### Map source

Map outlines © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright),
[ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). The text resource
stores the original node order, node IDs and revisions, way IDs and revisions,
tags and projected coordinates. Each node here is version 1. To check a
vertex, obtain `https://api.openstreetmap.org/api/0.6/node/ID/1.json` with
its numeric ID and apply [`project(lon, lat)`](../scripts/project_osm_excerpt.py).
Coordinates are east and south metres, rounded to centimetres in the same
projection as the [ring excerpt](../data/connaught-place/README.md).
This precision is for reproducibility, not a claim of survey accuracy.
The Linux preview recipe also copies the readable supplement into
`map-data/central-park-theatre.tres`. No network access is needed to play.

## Reproduce

With the [prepared ring or terrace and local mission helper](../godot/README.md),
run from the repository root with a fresh disposable profile:

```sh
XDG_DATA_HOME="$(mktemp -d)" godot --headless --path godot --fixed-fps 240 \
  --script res://tests/central_park_theatre.gd
```

The test first attempts the locked park gate, earns the normal unlock,
walks both aisles and the stage in both directions and returns to B Block.
It checks that the visit does not change the earned save or open the
metro gate. To include the optional trees and parked cars, append
`-- --estimated-landscaping --illustrative-parking`.

For native captures at the reached poses, use an empty output directory:

```sh
out=$(mktemp -d)
DILLI_SIGNS_OUTPUT="$out" XDG_DATA_HOME="$(mktemp -d)" \
  godot --path godot --display-driver x11 --resolution 1440x900 \
  --rendering-method forward_plus --rendering-driver vulkan \
  --disable-render-loop --fixed-fps 240 --script res://tests/central_park_theatre.gd
```
