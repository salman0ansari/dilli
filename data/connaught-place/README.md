# Connaught Place vector data

**© OpenStreetMap contributors** · [ODbL 1.0](https://www.openstreetmap.org/copyright)

This small excerpt of public exterior map features was fetched from the OpenStreetMap Overpass API. The OSM base timestamp was 2026-12-12T23:06:34Z. The `connaught.overpass` file preserves the bounded single-request definition; it is not used at game runtime.

The derivative `excerpt.json` retains feature IDs, simplified public tags and metre coordinates. Its origin is longitude 77.2167, latitude 28.6314 in WGS84. Coordinates are east and south metres using a local equirectangular projection; inch-level architectural accuracy is not implied by stored precision. At snapshot time there were 174 exterior building footprints, 175 roads, 269 mapped paths, 5 parks and 20 publicly visible landmark/entrance nodes. Tagged underground building surfaces are not cast as above-ground boxes. Heights and facades are separate models, not properties proven by this dataset.

To reproduce from your own bounded Overpass JSON response:

```sh
python3 -B scripts/project_osm_excerpt.py path/to/overpass-response.json data/connaught-place/excerpt.json
```

The script does not overwrite a snapshot. Refresh only when intentionally refining the map. This directory is licensed separately from code. It contains no Google data, third-party raster tiles, private interiors, or Rockstar assets.

## Charkha exterior supplement

[charkha.json](charkha.json) is a separate **© OpenStreetMap contributors**
[ODbL 1.0](https://www.openstreetmap.org/copyright) projection. It records
the artwork point, six positions on the outer fence and one additional
node used only for an estimated bearing. It changes neither base excerpt.
See [the exterior walk](../../docs/charkha-overlook.md) for source versions,
the distinction between mapped and fitted geometry, and the game limits.

## Regal Cinema viewpoint

[regal.json](regal.json) adds one English-name point, also
**© OpenStreetMap contributors, [ODbL 1.0](https://www.openstreetmap.org/copyright)**.
Its building and footway references index the existing ring sample. The
[Outer Circle walk](../../docs/regal-outer-circle.md) ends on the opposite
side of the road. The stop and the historical frontage are fitted, not
mapped entrances. Both base excerpts remain unchanged.

## Extended ring sample

`ring-excerpt.json` merges the surface excerpt above with a separate bounded
building and tree response (OSM base time 2026-12-12T23:19:34Z). It includes
243 building outlines, 59 mapped tree positions, 175 roads, 269 paths, 20
public landmark nodes and 5 parks. A Block's named OSM relation has a closed
outer polygon and three interior holes. Unnamed shapes are not assigned block
letters. Other colonnades, facade heights and plant species still need
independent references. A mapped tree position is not an image or species
identification.

Use the preserved `ring-buildings.overpass` query once for the second
response, then run:

```sh
python3 -B scripts/append_osm_structure.py data/connaught-place/excerpt.json \
  path/to/building-and-tree-overpass.json data/connaught-place/ring-excerpt.json
```

Both datasets remain **© OpenStreetMap contributors** under ODbL.

## Surface tags, same source geometry

The current deterministic projection retains four more optional source
properties: `service`, `amenity`, `crossing` and `crossing:markings`. They are
copied directly when present, never inferred from the game model. The
extended snapshot has 11 parking aisles, 7 driveways, 12 amenity classifications
and 19 crossings tagged as uncontrolled with markings. Neither a parking
aisle nor a crossing establishes the exact number of spaces, shape of a
kerb, lane widths, paint layout or tactile paving. An amenity type does not
establish a building height. Those visual details, where used, are estimates.

Both derivatives use the original responses, without new requests, map edits
or timestamp changes. Rebuilding from identical input is byte-deterministic;
the tag allow-list has a fixed serialization order. For reference, the
original response SHA-256 digests are:

- Base: `4f6e0feea3b7bfa4d51330592edd98880de467c6001efd8295d8b7384fc9c305`
- Building/tree supplement: `bf2eadc219361a6d751e016515319e26a7a628a12c4024a89627449d38350976`

Removing only the four new keys leaves each previous dataset structurally
unchanged, including all feature IDs, points, holes, attribution and source
times. Run `python3 -B scripts/verify_osm_snapshots.py` to check the
committed derivatives without downloading the raw responses.

## Central Park flagpole: one point, not a new district snapshot

[flagpole.json](flagpole.json) is a separate ODbL supplement, **© OpenStreetMap
contributors**. [Node 3686760511, version 8](https://api.openstreetmap.org/api/0.6/node/3686760511/8.json)
(2024-01-02T12:45:34Z) maps an Indian national flagpole at 28.6320822° N,
77.2194015° E. The `project(77.2194015, 28.6320822)` function in
`scripts/project_osm_excerpt.py` gives [263.66, −75.86] game metres in the
projection above. Only the point, identifying public tags and references
are needed. The two earlier snapshots and their digests are unchanged.

The offline exporter adds this point only for the reviewed map projection and
Central Park outline. A different outline, explicit replacement node or path
crossing the base requires a new fit. Its own feature record distinguishes:

- **Mapped:** the node and nominal 63 m map tag. The Ministry of Home Affairs
  [reports a 207 ft pole](https://www.pib.gov.in/newsite/PrintRelease.aspx?relid=111932).
  The model uses that conversion (63.0936 m above the game ground plane), not
  a claim to have measured the site.
- **Historical design:** [Flag Foundation of India](https://d2lptvt2jijg6f.cloudfront.net/flagfoundation/custom/1602841928_independence_day.pdf#page=1)
  records the 2014 flag size, [reported in feet](https://www.livemint.com/Politics/rAQJdLkBgZQsn7UAzkYYUK/Largest-national-flag-to-be-hoisted-in-New-Delhi-on-Friday.html)
  as 90 × 60. The unrolled 3:2 cloth follows [Flag Code of India, Part I](https://www.mha.gov.in/sites/default/files/flagcode2002_20072023_0.pdf#page=4):
  equal India saffron, white and India green bands from top to bottom, with a
  centred navy Ashoka Chakra and 24 equally spaced spokes on both sides.
- **Illustrative:** the cloth pose, wind direction, display colours, pole taper,
  supports and 1.64 m square plinth. No image or typography is copied. This is
  static scenery, not a statement about today's flag, weather, park access or
  any new mission requirement.

![Native Forward+ view of Dilli’s Central Park flag](../../docs/screenshots/connaught-place-central-park-flag.webp)

The flag cloth has a local thin-fabric shading treatment. If unavailable,
the underlying two-sided mesh still renders. Neither the new landmark nor
the material changes the progression required to enter the park.

## Opt-in Palika terrace route prototype

This is an **exterior walk test**, not a faithful recreation of the terrace or
an entrance to the underground market. The existing OSM excerpt contains
[the Palika Bazaar name point](https://www.openstreetmap.org/node/5810150756)
inside [an unnamed lawn](https://www.openstreetmap.org/way/485053607). NDMC
lists the [Terrace Park on Palika Bazar and the separate Terrace Park on Palika Parking](https://ndmc.gov.in/council/Resolutions%202007/year%20wise/2008/31_03_2008.pdf#page=109).
The game associates the first name with this lawn by location, not by a name
tag on its boundary. The geometry has no underground floor or identified
entrance. Most plain volumes still use estimated heights and finishes. The two
off-centre circular outlines have no verified use or special treatment.

**One illustrative roof shell.** The Delhi Urban Art Commission's
[Public Space Initiatives, §2.2.6, pp. 22–23, key 11](https://duac.org.in/Upload/City%20Level%20Studies/Landscape%20studies/653972439395802.pdf#page=13)
shows a low skylight dome in the central ring of the **existing structures**
plan, with an exterior photograph. This is a historical reference, not
confirmation of the present site. The correspondence with [way 1566307660](https://www.openstreetmap.org/way/1566307660)
is inferred from its position inside [path 1566307658](https://www.openstreetmap.org/way/1566307658).
The OSM building tag alone does not establish its shape above ground.

Only this preview replaces the generic central mass. The fourteen vertices
of the mapped outline still define the plinth and collision perimeter.
The 3.42 m height, curved profile, number and orientation of ribs and
grilles, louvres, finish and colours are original estimates. The recesses
are closed. There is no new door, interior, light source or observation of
the market below. No photograph, plan or third-party model is bundled.

**Garden skyline.** The optional export also fits the two west-facing walls
of one mapped F-sector footprint across the radial. The stepped trim and
divided windows are estimates. The ordinary export, wall collisions and
other buildings are unchanged. See the [view, evidence and limits](../../crates/dilli-streets/fitted-frontages.md#palika-side-elevation-optional-export-only).

**Source supplement.** The original query skipped steps. The tiny separate
[palika-steps.json](palika-steps.json) and the [QA walk](../../godot/tests/palika-route.json)
are **© [OpenStreetMap contributors](https://www.openstreetmap.org/copyright)**,
ODbL 1.0. [Way 1306311539 v1](https://www.openstreetmap.org/way/1306311539/history/1)
(2024-08-08 07:59:55 UTC) has `highway=steps`, `step_count=4` and
`surface=paving_stones`. Its endpoints are:

- [555734712 v6](https://www.openstreetmap.org/node/555734712/history/6):
  28.6313680° N, 77.2191387° E → [238.01, 3.56], shared with way 488537316.
- [12098406091 v2](https://www.openstreetmap.org/node/12098406091/history/2):
  28.6313409° N, 77.2191296° E → [237.12, 6.57], shared with way 1306311531.

These coordinates use the existing `project(lon, lat)` function, yielding a
3.139 m **horizontal** link. No rise, incline or absolute height is established.
Four illustrated tread divisions lie flat at the adjacent 2.05 m estimated
path width. The engine floor stays at y=0. This is not real-world routing,
accessibility or current public-access information.

**Try the prototype** in a disposable copy of the [prepared project](../../godot/README.md).
From the repository root, export the map with the extra switch, then reimport:

```sh
cargo run --locked -p dilli-streets --example export -- --palika-terrace data/connaught-place/ring-excerpt.json godot/assets/connaught-place.glb
godot --headless --path godot --editor --import
godot --path godot --rendering-method forward_plus
```

Without the switch, the normal map is unchanged. Exporting with `--spatial`
also works. The optional pedestrian's existing pin does **not** cover this
alternate map. No mission, unlock, save migration or gate change is added.
The walking extension uses only the part of the park polygon south of the old
boundary. Its ten extra collision segments are gameplay limits, not mapped
fences. The marker in `walking_extension.stop` is a vertex of path 1566307658
on the garden loop, not an instruction to enter a building.

**Check the walk** on Linux with the local mission helper. Start a fresh,
isolated test profile; the second test must reuse the first test's save.

```sh
(
  profile="$(mktemp -d)" || exit 1
  export XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config" XDG_CACHE_HOME="$profile/cache"
  mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
  godot --headless --fixed-fps 8 --path godot --script res://tests/mission_route.gd &&
  godot --headless --fixed-fps 8 --path godot --script res://tests/palika_route.gd
)
```

The test walks from spawn, checks the south gate, follows the existing crossing
and the new tread divisions, walks the garden loop and returns by the other
path. It probes the clipped boundary and checks floor contact throughout the
377.42 m gate-to-gate portion. Look for `DILLI_TEST_PALIKA_OK`.

![Prototype approximation of the terrace garden skylight](../../docs/screenshots/palika-terrace-skylight.webp)

### Jeevan Bharati viewpoint

The free [outdoor sidewalk extension](../../docs/jeevan-bharati.md) continues
from Regal along the same OSM footway. [The separate name and source
supplement](jeevan-bharati.json) preserves the source level-count difference.
The original ring excerpt, terrace data and meshes remain unchanged.
