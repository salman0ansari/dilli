# Procedural broadleaf trees

**What is mapped:** a `tree_sites` record marked `mapped_point` locates a
trunk. **What is illustrative:** all species, dimensions, bark, crowns and
movement, plus every position marked `estimated_landscaping`. Keep the
district's OpenStreetMap attribution and provenance with the map. No source
photographs, external tree models or texture downloads are used in this pack.

## Rebuild

The `dilli-materials` Rust example rasterizes pale veins, curved blade edges,
terminal shoots, twigs and four alpha-isolated density tiles. Periodic noise
and distorted cell boundaries give the bark its grain and shallow relief.
The geometry itself is built in Godot. Only the PNG encoder is a development
dependency; there is no online lookup or runtime texture bake.

From a workspace containing the crate, set `PROJECT` to the Godot project root:

```sh
cargo run --release --locked -p dilli-materials --example bake_trees -- "$PROJECT/assets/trees"
cargo test --release --locked -p dilli-materials --example bake_trees
godot --headless --path "$PROJECT" --import
godot --headless --path "$PROJECT" --script res://check_trees.gd
```

The generated files are `foliage.png` (1024² RGBA, sRGB with cutout alpha),
`bark_albedo.png` (512² sRGB), and `bark_normal.png` (512² linear OpenGL +Y).
Keep PNGs lossless and generate mipmaps on import when possible. The loader
also generates missing mip levels for default 2D imports or raw PNGs. Keep
`trees.gd`, `foliage.gdshader` and `check_trees.gd` together; adapt the
resource path above if the scripts are in a subdirectory.

The following SHA-256 values were reproduced with Rust 1.100.1 on Linux
x86-64 and png 0.18.1. Other floating-point targets may differ slightly.

```text
d190a79d9c8c102c887377e569a6e2da9c684b77747534a72a9b236a2a946afa  bark_albedo.png
b9657090d208ea02fad1763039b81224019523c2943fcad5ef8becc60f30b510  bark_normal.png
53d22945f105e2f6ae4e8d8f35f56d7d32a6903024e9f6391b07733ed1868719  foliage.png
```

## Instantiate once

```gdscript
const Trees := preload("res://trees.gd")

# district is the complete parsed map sidecar, not its unlabelled trees array.
var grove := Trees.add_to(stage, district, false, "res://assets/trees")
if grove != null:
    var disks: PackedVector3Array = grove.get_meta("trunk_disks")
    # Each disk is (x, z, radius), all in metres; add the player radius
    # exactly once when testing clearance. No physics bodies are added here.
```

The game defaults to mapped positions only. Set the third argument to `true`
in a custom preview to include illustrative landscaping. The last argument is optional and may
be an absolute path for offline previews. In exports, include the generated
texture resources even if the export preset filters files by dependency.

Required sidecar field: `tree_sites`, an array of records with `at: [x, z]`
and `placement: "mapped_point" | "estimated_landscaping"`. Source identifiers
stay in the original sidecar. Unknown or invalid entries are ignored. With
`bounds: [xmin, zmin, xmax, zmax]`, instancing stops 20 m beyond the walking
square. With `camera: [x, y, z]`, inferred positions within 9 m of the start
are suppressed for sightlines. Mapped trees are never suppressed by this
camera rule. The sidecar is not mutated. The returned node exposes
`mapped_count`, `estimated_count`, `outside_count` and `buffered_count`.
Only sites eligible under the third argument are counted.

Three alternate crown shapes each have three indexed meshes. All placements
share these nine meshes and two materials. Godot selects a single LOD from
each tree's three instances based on a common culling volume. Ranges from the
volume centre are 0–32 m (1,486 triangles), 32–75 m (418), 75–165 m (110,
no shadows), then culled. Foliage uses depth-writing alpha cutouts, radial
shading normals and a small breeze. The trunk stays still. Size, rotation and
shape are seeded by the coordinates, so filtering inferred sites does not
change mapped trees.

## Central Park entrance

On the prepared ring map, launch with `-- --estimated-landscaping` to see
the planted walk. After Noor's errand, follow the path into Central Park
and turn back toward the arcade. No second job is needed. Without this
option the original lawn remains, with no new garden meshes.

**What is documented.** The [NDMC environment profile, chapter 4, printed
p. 4-19](https://www.ndmc.gov.in/departments/Departments/Project/Report%20NDMC.pdf#page=78)
describes Central Park's redeveloped lawn and shrubs and records bottlebrush
among the plantings. This historical account does **not** locate individual
plants or establish today's conditions. The
[Australian National Botanic Gardens](https://www.anbg.gov.au/callistemon/callistemon.html)
describe the filaments surrounding a bottlebrush spike. The game models
them with original geometry, not photographs or imported botanical art.

**What is fitted.** The [OSM ring excerpt](../data/connaught-place/README.md)
supplies the park (way 164675825) and surface footway (way 80499787),
© OpenStreetMap contributors, ODbL. The opening is the game's intersection
with the park ring, not a surveyed gate. The two short beds, flowering
habit, ground cover, soil, wear, and colour are illustrative. No exact
species, season or present-day arrangement is implied. The layer checks
the park outline, projection, fitted gate, path width, and inner endpoint.
If these change, review the fit instead of moving the beds blindly.

Four instanced mesh groups share a material. Only nearby views render
the complete 38 shrubs and 172 low tufts. These are soft scenery without
colliders. The shader mixes two orientations of the existing grass colour
and adds root beds directly on the lawn. It preserves the original normal,
occlusion and roughness samples. No new bakes or runtime downloads.

In the prepared game, check both modes from the repository root:

```sh
for mode in normal planted; do
  qa="$(mktemp -d)"
  set --
  if [ "$mode" = planted ]; then set -- --estimated-landscaping; fi
  XDG_DATA_HOME="$qa/data" XDG_CONFIG_HOME="$qa/config" XDG_CACHE_HOME="$qa/cache" \
    godot --headless --path godot --script res://tests/park_borders.gd -- "$@" || exit 1
done
```

The probe checks the placement, rejected map changes, vertex and draw limits,
and the stock material when disabled. Run the normal
[mission walkthrough](README.md#check-the-walk-and-progression) in an empty
profile, optionally appending `-- --estimated-landscaping`, to verify gates,
handoffs and free revisits.
