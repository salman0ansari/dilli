# Dilli's real-world locations

## First mapped area: Connaught Place, New Delhi

Start with the public exterior of Connaught Place and build a small district to a higher standard before expanding. The first reference is the B Block arc, with Inner Circle, Central Park and Rajiv Chowk as orientation. Delhi Tourism describes the [colonnaded buildings and circular layout](https://delhitourism.gov.in/dt/delhi_delicacies/connaught_place.html). The neighborhood is a real place, but a modeled facade is not a survey.

Dilli remains one game. The starting area is free to explore; missions unlock more neighborhoods and landmarks. A player can freely return to any unlocked area without an active mission. A location's presence in public data does not imply its interior should be enterable.

### Mapped, fitted, and unknown

- **Mapped:** street paths and available exterior footprints from the recorded public OpenStreetMap excerpt. Keep stable feature IDs.
- **Fitted:** storefront fronts, columns, steps, heights or roofs fitted to separately documented public references.
- **Estimated or unknown:** features with unknown survey information and details that change over time. Do not present an estimated height, facade, shop or private interior as a measured fact.

The initial excerpt is not all of Delhi, and does not yet contain every multipolygon or private/public access condition. Don't infer access merely from a road or footprint.

### Attribution and source data

**© OpenStreetMap contributors.** The separately supplied vector excerpt and derived map data are available under the [Open Data Commons Open Database License](https://www.openstreetmap.org/copyright). See `data/connaught-place/README.md` for the snapshot and reproduction steps. App and model-code licensing is separate. Do not retrieve or repackage tile imagery or any Google Streets or Rockstar assets as textures.

The extended vector snapshot adds the A Block footprint and Central Park's mapped boundary and paths. The fitted park-fence crossings and the Gate 1 exterior marker denote the scope of the game recreation, not access conditions or the geometry of the metro station. [Frontage evidence](../crates/dilli-streets/fitted-frontages.md) distinguishes named arcs and visually supported but unnamed frontage sections. Other buildings stay unattributed.

Existing mapped tree points are retained; the mesh, canopy and species are modeled. An optional illustrative mode adds separately labeled inferred tree sites, without treating them as measured.

The fallback material-test street is not a mapped neighborhood. The separate Godot build provides exploration and these fictional landmark missions; the older native game still owns simulation and economy saves.

### Physically based materials

The default mapped materials are [offline code-generated textures](../crates/dilli-materials/README.md), not depictions of actual stone or paint sampled at specific buildings. The fallback uses optional generic photographs:

- [Road Damaged Clean](https://polyhaven.com/a/road_damaged_clean), [Painted Plaster Wall](https://polyhaven.com/a/painted_plaster_wall) and [Rough Plaster Brick](https://polyhaven.com/a/rough_plaster_brick) from Poly Haven, [CC0](https://polyhaven.com/license). These are generic tiling materials, not photographs of Delhi.
- The pinned URL and SHA-256 for each image are in `godot/assets/surfaces/manifest.json`. Images can be prepared once before launching; the game does not fetch data at runtime.
