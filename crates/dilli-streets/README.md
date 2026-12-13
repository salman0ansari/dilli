# dilli-streets

Build a public exterior from a local, attributed map excerpt. The Rust library
has no game-engine or network dependency. It does **not** fetch maps at runtime,
unlock missions, describe private interiors or provide navigation directions.

## Rebuild

From the workspace root with the district snapshot present:

```sh
cargo run --locked -p dilli-streets --example export -- \
  data/connaught-place/ring-excerpt.json godot/assets/connaught-place.glb
cargo test --locked -p dilli-streets
```

The exporter also writes `godot/assets/connaught-place.json`. Treat the two files
as a pair. The model uses glTF 2.0, outward CCW triangles, metres, +X east, +Y up
and +Z south. A material name is a stable key for the engine's physically based
surfaces. Retain the linear vertex-color multiplier when replacing a material.
Asphalt repeats every 3.2 m; other mapped surfaces use 2.4 m. The fallback PBR
colors are useful for previews, not baked photos or externally sourced textures.

The default is one mesh with the usual Godot import settings. The optional
`--spatial` export keeps the same sidecar but moves dense detail to cullable
meshes. For full-precision import, source-index mapping, trade-offs and the
four-view comparison, see [spatial export](../../docs/spatial-export.md).

## What the map proves

The included Connaught Place input is **© OpenStreetMap contributors**,
[ODbL 1.0](https://www.openstreetmap.org/copyright). See
[the data notice](../../data/connaught-place/README.md) for the query, snapshot,
projection and data terms. Keep attribution visible when displaying this scene.
The code and the geodata are distinct. Coordinate precision is not a survey.

The input has a district name, longitude/latitude origin, source, attribution and
an array of features. Each has a unique source ID, kind and projected `[x,z]`
points. Optional fields include holes, string tags, references, per-feature
source and facade hints. Preserve full polygon outlines, not axis-aligned boxes.
Public landmark nodes are references, **not** proof that a particular model is
correct. Underground, tunnelled and restricted routes are not drawn as streets.

In the sidecar, each feature has its origin and status. Primitive ranges index
the named material's index buffer, before engine optimization. Height and width
bases distinguish source tags from estimates. Building collisions use `outer`
and `holes` in the same coordinate convention. Footprints at arcade level are
recessed to leave the covered passage walkable. Small obstructions use
`[minX,minZ,maxX,maxZ]` bounds. The camera and target are a suggested view,
not a spawn contract for other districts.

## What is fitted

The example follows the supplied footprint vertices around the least-squares
center of the Inner Circle road (way/23133486). It is not generated from ideal
arcs. **A Block** (relation/8478230) and **B Block** (way/125439746) are the
only named fitted facades. The 65-column rhythm is informed by a
[public count](https://www.hindustantimes.com/cities/delhi-news/delhiwale-a-column-of-cp-columns-part-ii-101758736705150.html);
the [B Block exterior](https://commons.wikimedia.org/wiki/File:Connaught_Place,_B_Block_at_night,_Delhi.jpg)
and [street-facing gallery](https://commons.wikimedia.org/wiki/File:A_View_of_Connaught_Place,_New_Delhi.jpg)
were visual references only. No third-party image or drawing is distributed
or projected onto the model. Column positions, shafts, windows, cornices, shop
displays, floor heights, setbacks, kerbs and decoration are inferred.

Nine additional, unnamed features use `estimated_colonnade` only on the
[35 corroborated park-facing edges](fitted-frontages.md). The listed indices
are guarded by a checksum of each source outline: changing or reversing one
of those rings disables its estimate until it is checked again. Separate runs
do not join across setbacks. Where mapped levels suggest a taller structure,
its upper mass is set back behind an estimated cornice. The remaining 232
buildings keep `unverified` facades. No store, business, access rule, current
occupant or interior can be inferred from this reconstruction.

## Engine contract

- `display_glass` is the upright shop display surface; `glass` is other
  glazing. `water` is separate. All are opaque placeholders for shaders.
- `parks` carries source `outer` and `holes`. Central Park, way/164675825,
  lies completely inside the example bounds. Its three fitted openings come
  from public surface path intersections. Widths, railings and gates are
  unsurveyed. Build one obstacle segment per `barriers` entry, **not** a
  closed loop around the gate gaps.
- `anchors` names two estimated B Block apron points and the mapped endpoint
  of the Central Park path. `approaches.rajiv-chowk`, when present, is only
  a playable subset of a public footway leading toward Gate 1. The case
  requires both the correct surface footway and shared subway entrance node.
  It excludes the final 1.35 metres to the entrance. Its rendered width is
  estimated. It is not a station boundary, a stairwell or an entrance model.
  The host, not the map, decides whether content is available or unlocked.
- `trees` gives planting positions. `tree_sites` distinguishes mapped points
  from estimated landscaping. Mapped points take priority and some are
  beyond the walking square, as are other parts of the source excerpt.
  Clip decorative rendering by distance rather than changing the source.

The entire city, complete facades, real-life access and survey-grade routing
are outside this excerpt. Test routes are for the game only.

## Surface and accessibility pass

The retained [surface tags](../../data/connaught-place/README.md) describe
aisle and amenity types and the presence of crossing paint. They do **not**
establish an exact marking or access layout.

- The two edges of the Inner Circle road follow its measured polyline.
  `crossings` records public footways that share a vertex with that road.
  This excerpt has nine. All receive estimated kerb cuts and tactile blocks;
  only the seven with `crossing:markings=yes` receive stripes. Treatment,
  paint dimensions, paving joints, grates and actual conditions are unsurveyed.
- The arcade uses fitted window shades, perforated screens and slab joints.
  A lower utility silhouette is used for six unmeasured buildings tagged
  `amenity=toilets`. Tagged heights and levels take precedence. Facades
  remain `unverified`; the silhouettes are not station buildings.
- One double-sided Hindi/English wayfinding fixture is estimated over the
  Gate 1 exterior approach. Its source identity, posts and assumptions are
  in `fixtures`; the two post bounds are also in `obstacles`. The station,
  stairwell, and operator signage are not depicted. Keep `signage` separate
  from road paint to preserve fine lettering during mesh compression.
  The five fixed outlines are based on Noto Sans Bold and Noto Sans
  Devanagari Bold. See [source and SIL OFL 1.1 notices](art/wayfinding/NOTICE.txt).
  No installed font is required to render these shapes.
- Four eligible asphalt parking aisles receive a fitted apron at Y = −0.003 m.
  `parking_sites` gives **optional estimated** props, not a count of real
  cars, actual parking spaces or availability. Each record has a centre
  `at`, a unit `forward` vector pointing toward the aisle, the available
  `width` and `length` in metres, and the aisle's `source_id`. No cars or
  car colliders are baked into the GLB. Use only a host-selected subset
  with matching collision. Keep the whole vehicle, including its mirrors,
  inside the selected footprint. Regenerate placements when the map changes.
