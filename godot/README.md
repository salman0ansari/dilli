# Godot rendering prototype

This native project tests a physically based scene, real metric scale and first-person walking. It is not yet the default Dilli gameplay executable. Existing Rust save/economy, missions and Metro remain in the playable main game.

1. Get [Godot 4.7.2](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable) or a compatible later patch from the official release.
2. Run `python3 -B scripts/prepare_materials.py` once from the repository checkout for the pinned generic CC0 maps.
3. Build the actual mapped B Block exterior from the local, attributed vector data. This writes a GLB and a separate collision/provenance manifest:
   
   ```sh
   cargo run --locked -p dilli-streets --example export -- data/connaught-place/excerpt.json godot/assets/connaught-place.glb
   ```

4. Open this Godot project and run the scene; or run:

```sh
godot --headless --path godot --editor --import --quit
godot --path godot --rendering-method forward_plus
```

WASD walks, Shift runs, arrows look, click captures the mouse, and Esc releases the mouse or quits. Forward+ is the intended visual renderer. Compatibility fallback can test movement but does not prove the same shadows and postprocessing. The fallback scene is explicitly marked as a material test. The mapped scene uses the real road and footprint data, with B Block’s fitted colonnade, approximate unknown building heights, and visible source credit. It is still an early public-exterior reconstruction, not complete Delhi.

## Native rendering checkpoint

![Connaught Place B Block arcade rendered natively in Godot Forward+](../docs/screenshots/connaught-place-b-block.webp)

This is a real frame from the mapped prototype, not a reference photograph. The colonnade is modeled to fit public footprints. Walking and turning were independently verified with Godot's Compatibility renderer on a software graphics device; Forward+ was verified for the displayed render.

[Maps, material rights, and accuracy limits](../docs/real-world-source.md)

