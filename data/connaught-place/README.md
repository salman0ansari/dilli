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
