# DILLI | Inner Circle frontage QA

**Decision:** yes to `estimated_colonnade` on the park-facing portions of the nine objects below. No to a surveyed-façade label or a claim that a municipality identified individual OSM objects. Do not add names, change building levels, infer shop tenants, or project this detail onto all sides of a building.

## Independent evidence

- [Delhi Urban Art Commission, *Pedestrianisation of Connaught Place*, January 2018, §5.4, printed p. 59 (PDF p. 31)](https://duac.org.in/Upload/City%20Level%20Studies/Transport%20studies/653965875707532.pdf#page=31). The **existing-condition** diagram identifies the six blocks clockwise from A and B and distinguishes the open Palika sector from F. The text directly below it reports: “Each block is flanked with a covered colonnade and an uncovered continuous walkway”. This is evidence of the architectural type, not of present-day exact bay positions. The subsequent redesign is not an as-built source.
- [New Delhi Municipal Council, Connaught Place block plan, PDF p. 82](https://www.ndmc.gov.in/public_notice/Combine%20Drawing_Parking11032017.pdf#page=82). Rotate the scanned sheet 180° to read the block letters, radial-road labels and named landmarks. The block sequence, breaks, changes in frontage length and setbacks match the supplied footprint topology. Its parking register also separates inner-circle sites 39, 46, 54 and 62 from their adjacent radial sites. This corroborates **which street fronts**, not exact elevations.
- Independent check on the existence of the covered walks: [CAG audit, §25.6, p. 453](https://saiindia.gov.in/uploads/download_audit_report/2011/Union_Performance_Civil_XIXth_Commonwealth_Games_6_2011_chapter_25.pdf#page=7) records the C-block walkway; [F-block exterior](https://commons.wikimedia.org/wiki/File:Colonnade_of_f_block.JPG) and [arcade](https://commons.wikimedia.org/wiki/File:Colonnade_of_f_block2.JPG) are explicitly captioned F by Arjuncm3, 25 March 2013, [CC BY-SA 3.0 Unported](https://creativecommons.org/licenses/by-sa/3.0/). These views do not locate individual property boundaries. A nearby camera coordinate with no verified viewing direction was not treated as identification of the photographed building.

## Feature cross-check

The starting controls are the west and northwest footprints tagged A (relation 8478230) and B (way 125439746). Walking clockwise from B, the civic plans show two short distinct arcs, then two longer arcs with central setbacks, then a different open sector. The supplied data have precisely this sequence and continuity. In particular:

- **C frontage:** first short component past B between RR4 and RR5. **D frontage:** next short component between RR5 and RR6, opposite the sector of Metro exit 3. They are separated by a road, not joined elements of one long building.
- **E frontage:** next long component, between RR6 and RR7, opposite Super Bazar on the far side of the outer ring. The snapshot includes the named Super Bazar Compound (way 1466161521) and a long inset-front component aligned with it, distinct from the buildings behind.
- **F frontage:** between RR7 and RR1, across from the N-block sector and facing Metro exit 5. The two plans show one long commercial frontage with a setback before the Palika break. The six supplied pieces follow this exact order, **sharing all five successive frontage endpoints**. This is evidence for a common architectural treatment, not evidence that six legal properties are one building.

### Raw outer-edge whitelist

Ranges are **zero-based vertex indices**, inclusive, on the raw way geometry or the indicated relation member with role `outer`. For example, 7→9 means only edges 7→8 and 8→9. Never connect the comma-separated runs. Re-match endpoints if rings are reoriented, simplified, or updated. The letters below describe the documented street sector, not new OSM feature names.

| Snapshot feature | Outer way for relation | Sector | Park-facing vertex runs | Estimated colonnade? |
|---|---:|---|---|---|
| relation/17233578 | 125453676 | C | 1→7 | Yes |
| relation/15671354 | 570616025 | D | 2→10 | Yes |
| relation/16792966 | 1175626052 | E | 7→9, 10→11, 12→16 | Yes |
| way/1412503965 | | F | 0→1, 2→4 | Yes |
| way/1412503961 | | F | 2→3 | Yes |
| relation/19324580 | 1412503967 | F | 12→13, 15→17, 18→19, 21→23 | Yes |
| way/1412503966 | | F | 2→3 | Yes |
| way/1412503969 | | F | 2→3 | Yes |
| way/1412503962 | | F | 14→16 | Yes |

**No, not verified in this pass:** transverse setback returns, radial sides, backs, courtyard rings and isolated kiosks. Omit very short runs if a plausible module would overlap its neighbours. At a shared parcel endpoint, avoid duplicate columns. The final two ways share a front vertex, not necessarily the entire party wall. Do not merge polygons or fill gaps.

**Accuracy boundary:** high confidence in block-level colonnade presence, estimated assignment to the listed park-facing segments. The evidence does not prove uninterrupted coverage, precise columns, a specific upper-window pattern, verified present-day height or floor count at any parcel. Neither plan provides new game geometry. The labels and text were checked for corroboration; no third-party imagery or drawing was traced or embedded.

**Geometry input:** existing `ring-buildings-raw.json`, OSM base 2026-12-12T23:19:34Z, SHA-256 `bf2eadc219361a6d751e016515319e26a7a628a12c4024a89627449d38350976`. Map data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). No additional map requests.

## Palika side elevation (optional export only)

The blank wall **to the right of the skylight** in the unlocked garden view
is part of [way 1412503962](https://www.openstreetmap.org/way/1412503962).
It is **not** the 14→16 colonnade above. In the supplied excerpt this last
F-sector piece lies between Inner and Middle circles, immediately east of
way 24577480. The two west-facing walls are about 30 m and 28 m long, with
an 8 m step between them. This identifies the footprint, not a tenant.

| Outer edge | Surface treatment in `--palika-terrace` |
| --- | --- |
| 10→11 and 12→13 | Divided, closed windows, shallow plaster piers, stepped bands and sills |
| 11→12 | Bands only across the short return |
| All other edges | No changes, including the original park-facing arcade |

The Delhi Urban Art Commission's [Palika panorama, printed p. 14](https://duac.org.in/Upload/City%20Level%20Studies/Landscape%20studies/653972439395802.pdf#page=9)
shows the light banded mass and dark bays beyond the garden. Its
[existing structures plan, pp. 22–23](https://duac.org.in/Upload/City%20Level%20Studies/Landscape%20studies/653972439395802.pdf#page=13)
and the NDMC block sheet above locate the step across the radial from the
garden. [Arjuncm3's F-block exterior](https://commons.wikimedia.org/wiki/File:Colonnade_of_f_block.JPG)
(2013, [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/)) is
a reference for divided upper glazing, pale piers and projecting courses
**in this sector**, not a close-up of this particular side.

The glass colours, divisions, bay spacing and two tiers are illustrative.
They are not a count of floors or windows. The original three-level tag
still supplies the height estimate. The lower windows follow the existing
ground wall, not the overhanging roof edge. No radial arcade, entrance,
interior, sign or additional collision is inferred. Other plain buildings
are still placeholder masses. No reference image or drawing is in the mesh.

**View check.** At the eighth loop point in the [garden walk](../../godot/tests/palika-route.json),
the captured game position was `(211.5931, 96.43295)`, looking at
`(215.8, 1.15, 84.7)`. At 1280 × 800, 69° vertical field of view, plan rays
through columns 950, 1079 and 1230 hit roof edges 12→13, 11→12 and 10→11
respectively. This is a native Godot Forward+ frame after the handbill
unlock, with optional scenery effects off. The older skylight screenshots
show the prior build and have not been replaced.

![The garden loop and the stepped white frontage to the right of the skylight](../../docs/screenshots/palika-garden-frontage.webp)
