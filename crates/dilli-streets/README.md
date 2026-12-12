# dilli-streets

Build a public exterior from a local, attributed map excerpt. The Rust library
has no game-engine or network dependency. It does **not** fetch maps at runtime,
unlock missions, describe private interiors or provide navigation directions.

## Rebuild

From the workspace root with the district snapshot present:

```sh
cargo run --locked -p dilli-streets --example export -- \
  data/connaught-place/excerpt.json godot/assets/connaught-place.glb
cargo test --locked -p dilli-streets
```

The exporter also writes `godot/assets/connaught-place.json`. Treat the two files
as a pair. The model uses glTF 2.0, outward CCW triangles, metres, +X east, +Y up
and +Z south. A material name is a stable key for the engine's physically based
surfaces. Retain the linear vertex-color multiplier when replacing a material.
Asphalt repeats every 3.2 m; other mapped surfaces use 2.4 m. The fallback PBR
colors are useful for previews, not baked photos or externally sourced textures.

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
not a spawn contract for other districts. Tree locations and street furnishings
are fitting suggestions, not claims about the location of an individual tree.

## Coverage and limits

This first pass details the public B Block arcade only. It follows the mapped
way/125439746 roof rim around the least-squares center of the way/23133486
Inner Circle road. The 65-column rhythm is informed by a
[public count](https://www.hindustantimes.com/cities/delhi-news/delhiwale-a-column-of-cp-columns-part-ii-101758736705150.html);
the [B Block exterior](https://commons.wikimedia.org/wiki/File:Connaught_Place,_B_Block_at_night,_Delhi.jpg)
and [street-facing gallery](https://commons.wikimedia.org/wiki/File:A_View_of_Connaught_Place,_New_Delhi.jpg)
were visual references only. No source imagery is redistributed or projected
onto the model. Column positions, shaft profiles, glazing, cornices, setbacks,
kerbs, landscaping and untagged dimensions are inferred. The remaining mapped
buildings are footprint-based masses, not verified facade models. Unknown
geometry stays labelled unknown. The whole of Delhi is not represented.
