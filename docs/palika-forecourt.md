# Palika · the forecourt

On the way from B Block to [Palika Bazar](palika-bazar.md), pause at
the tree before the four flat step markings. The little paved walk crosses
the plaza between you and the market. Follow it either way to see the
stone base, side screens and closed shutters up close. Neither kiosk has
an interior or a job. This is still free to explore with both original
mission gates locked.

![The two kiosk exteriors flanking the view of the market](screenshots/palika-forecourt.webp)

[Before, from the same player position](screenshots/palika-forecourt-before.webp).
Both are 1440 × 900 native Godot 4.7.2 Forward+ captures on Linux/X11,
software Vulkan, default daylight. The route uses scripted walking input.
The tall volume behind the market is still a placeholder.

## What is known

The [pinned excerpt](../data/connaught-place/ring-excerpt.json) and projected
coordinates are © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright),
[ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). Each corner and
path point was checked against the following way versions using the
[project projection](../scripts/project_osm_excerpt.py):

- [East plot, way 1306311527 v1](https://www.openstreetmap.org/way/1306311527/history/1):
  about 3.31 × 2.50 m.
- [West plot, way 1306311529 v1](https://www.openstreetmap.org/way/1306311529/history/1):
  about 3.40 × 3.03 m.
- [Cross path, way 1306311530 v2](https://www.openstreetmap.org/way/1306311530/history/2):
  a paved footway, about 41 m over two segments.

The two outlines are tagged `building=retail`, without a measured height
or floor count. The Delhi Urban Art Commission’s
[Public Space Initiatives, p. 17, section B–B’](https://duac.org.in/Upload/City%20Level%20Studies/Landscape%20studies/653972439395802.pdf#page=10)
depicts a low, single-pitch form and mentions two food kiosks on the plaza.
That gives a precedent for the scale and silhouette, **not** a proven
identification of these plots. No current business, operating status or
real-world access is implied.

## What is fitted

The original 8.4 m blocks were estimates. In the reviewed
[terrace build](../godot/README.md#optional-prototype-the-garden-handbill)
the two cores stop at 2.45 m under roofs roughly 3.4 m high. The standing
seams, braces, screens, louvers and enamel colours are original art choices.
Five material batches share the existing PBR maps and two new finishes.
The mesh adds no collision bodies; the original solid outlines still apply.

[The import adapter](../godot/palika_roofs.gd) is deliberately limited to the
official Godot 4.7.2 build and matching compressed mesh layout. It checks
the affected plaster and concrete surfaces, including their shadow copies,
before swapping in a private mesh. The kiosks account for 24 visible and 18 shadow height words. The
[LIC silhouette](jeevan-bharati.md) uses another 36 visible and 27 shadow
height words on the same verified meshes. All index buffers, LODs and
material references stay intact.
This costs a mesh copy at load, not a per-frame rebuild. Unrecognised imports
keep the original blocks and shadows. No source map or GLB edits are needed.

With the terrace assets, helper and imports prepared, run from the repo root:

```sh
XDG_DATA_HOME="$(mktemp -d)" godot --headless --audio-driver Dummy \
  --fixed-fps 60 --path godot --script res://tests/palika_forecourt.gd
```

The test identifies roof vertices independently by position, checks every
surface and LOD, rejects altered imports, and walks about 913 m from B Block
to both walls, the path ends and the garden fork before returning to B.
It expects no progress, save or gate changes.
