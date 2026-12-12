# dilli-materials

An offline, renderer-neutral Rust surface baker. The library has no runtime
dependencies. It produces tileable color, tangent-space normal and packed
occlusion/roughness/metallic maps using integer-hashed fields, physical joint
profiles, and sparse, wrapping fracture paths. It does not contain photographs,
scans, textures from other games, or AI-generated artwork.

## Bake

From this crate (or add `-p dilli-materials` at workspace root):

```sh
cargo run --release --example bake -- ./surfaces 1024 3
```

Only this example uses the `png` development dependency. It writes three opaque
RGB8 PNGs per slot: `<key>_albedo.png` (sRGB), `<key>_normal.png` (linear OpenGL
+Y), and `<key>_orm.png` (linear R occlusion, G perceptual roughness, B metallic).
Regenerate before starting the game rather than baking on every frame. A
512-pixel bake uses less disk and memory; prefer 1024 for eye-level detail.

## API

```rust
use dilli_materials::{Surface, generate};
let wall = generate(Surface::Plaster, 3, 1024)?;
assert_eq!(wall.repeat_m, [2.4, 2.4]);
# Ok::<(), dilli_materials::SizeError>(())
```

Each returned channel is tightly packed RGBA8 with alpha 255. Use mipmaps,
repeat wrapping, anisotropic filtering, and no normal green-channel inversion.
For Godot 4 `ORMMaterial3D`, bind the albedo and ORM textures, enable both
normals and ambient occlusion, then bind the normal texture. Honor linear
vertex tint where the geometry supplies it. Do not apply a second scale to
metric UVs. Under a UV convention with V increasing down the image, the
tangent bitangent sign must agree with that convention.

| Material key | Metric repeat | Intended detail |
| --- | --- | --- |
| `asphalt` | 3.2 m | Bitumen, angular chips, quartz, fissures |
| `plaster` | 2.4 m | Smooth maintained ivory, rain marks, older painted variants |
| `brick` | 2.4 m | 10 lengths × 28 courses, recessed irregular mortar |
| `shutter` | 2.4 m | 32 interlocked 75 mm powder-coated rolling slats |
| `concrete` | 2.4 m | Pale cast cement, small air pockets, exposed aggregate |
| `pavers` | 2.4 m | 600 × 400 mm dressed plaza slabs with worn chamfers |
| `sandstone` | 2.4 m | Fine bedding and iron bands in reddish stone |
| `timber` | 2.4 m | Vertical close grain and small knots along V |
| `grass` | 2.4 m | Crossed blades and intermittent dry soil under park planting |

All tiles are square; (0,0) is the top-left texel origin. The low two seed
bits choose the plaster base: cream, sage, ochre, weathered white. For opaque
column and pier surfaces, vary UV offsets between instances to keep chips
from repeating in straight lines. Keep neighboring brick, shutter and paving
UVs continuous. These textures are illustrative, not surveyed building finishes.

## Verify

```sh
cargo fmt --check
cargo clippy --all-targets -- -D warnings
cargo test
cargo test --release -- --ignored
```

The last command validates the whole 512 and 1024 bake. Tests cover periodic
fields, physical normal orientation, memory bounds, valid alpha and channel
ranges, seeded variation and repeatability. The exporter is deterministic for
the same toolchain and target; floating-point approximations can vary slightly
between platforms.
