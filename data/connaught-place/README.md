# Connaught Place vector data

**© OpenStreetMap contributors** · [ODbL 1.0](https://www.openstreetmap.org/copyright)

This small excerpt of public exterior map features was fetched from the OpenStreetMap Overpass API. The OSM base timestamp was 2026-12-12T23:06:34Z. The `connaught.overpass` file preserves the bounded single-request definition; it is not used at game runtime.

The derivative `excerpt.json` retains feature IDs, simplified public tags and metre coordinates. Its origin is longitude 77.2167, latitude 28.6314 in WGS84. Coordinates are east and south metres using a local equirectangular projection; inch-level architectural accuracy is not implied by stored precision. At snapshot time there were 174 exterior building footprints, 175 roads, 269 mapped paths, 5 parks and 20 publicly visible landmark/entrance nodes. Tagged underground building surfaces are not cast as above-ground boxes. Heights and facades are separate models, not properties proven by this dataset.

To reproduce from your own bounded Overpass JSON response:

```sh
python3 -B scripts/project_osm_excerpt.py path/to/overpass-response.json data/connaught-place/excerpt.json
```

The script does not overwrite a snapshot. Refresh only when intentionally refining the map. This directory is licensed separately from code. It contains no Google data, third-party raster tiles, private interiors, or Rockstar assets.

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
