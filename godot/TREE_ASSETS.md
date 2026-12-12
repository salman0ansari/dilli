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
