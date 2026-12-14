# Outer Circle · Jeevan Bharati

Hold **M**. The purple line from B Block passes the [Charkha](charkha-overlook.md)
and [Regal](regal-outer-circle.md) views, both marked with open circles.
Keep following the same pavement to the filled dot labelled **LIC** in the key.
Look across the road, then walk back the way you came. No errand is needed.

**Only the viewpoint is playable.** The building, road, next crossing,
tunnel and grounds stay beyond the boundary. This is neither a current
access report nor a route for crossing traffic.

## The second seam

- The same [mapped sidewalk](https://www.openstreetmap.org/way/1233744938/history/5)
  bends back across the western edge of the original play area. The new
  centreline starts at the Regal stop on segment 27→28 and follows
  zero-based vertices 28–31. The fitted player stop (118.705, 99.915)
  is **77.817 m** ahead, **1.05 m** before the end wall at vertex 32.
- At X = 87.495 m, the sides of the 1.56 m game strip intersect the
  original wall at Z = 72.323 and 74.638 m. Only that diagonal slot
  opens. Both sides run continuously through it. The baked pavers span
  about 71.960–75.002 m there. No new road or pavement was inferred.
- The extension's boundary centreline stays about 2.99 m or more from
  the game's estimated road bands, 5.36 m from the next
  [crossing](https://www.openstreetmap.org/way/1234918823) and 10.55 m
  from the excluded [underground link](https://www.openstreetmap.org/way/778204102).
  The Palika terrace polygon is over 29 m away. Widths and distances
  describe the model, not surveyed clearances.
- The guide recognises the narrow strip by its outline rather than its
  longitude. It directs an active errand back along the bends. Neither
  free roaming nor the map starts a planner or changes progress. Unknown
  and stale terrace layouts retain the original unbroken wall.

## What the name means

The [Charles Correa Foundation](https://charlescorreafoundation.org/2022/03/12/jeevan-bharati/)
identifies this LIC complex as **Jeevan Bharati**. Its account describes
twelve storeys; [OSM way 352733869 v5](https://www.openstreetmap.org/way/352733869/history/5)
spells the name **Jeevan Bharti** and records fourteen levels. They
disagree. Neither is a measured height. The midpoint of the existing
114.85 m face between vertices 0 and 1 is about 111.57 m from the stop.
The base game uses a generic, estimated mass, not a surveyed reconstruction.

[Ring features](../data/connaught-place/ring-excerpt.json),
[name supplement](../data/connaught-place/jeevan-bharati.json) and
projected route data: **© OpenStreetMap contributors,
[ODbL 1.0](https://www.openstreetmap.org/copyright)**. Both base excerpts
and the street mesh remain unchanged. The game does not query a map service.

## Reproduce

Use the [reviewed terrace export](../data/connaught-place/README.md),
the local mission helper and a fresh profile for each run:

```sh
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 60 --path godot \
  --script res://tests/jeevan_bharati.gd -- --palika-errand
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 60 --path godot \
  --script res://tests/jeevan_bharati.gd -- --check-jeevan-guide --palika-errand
```

The first check uses normal W input, collision and the mission host from
B Block, not a teleport. Look for `JEEVAN_FALLBACK_OK` and `JEEVAN_RETURN_OK`.
The walk reaches the viewpoint at about 678 m. Including 13 deliberate
contacts, the return trip totals about 1,368 m. It checks 4,524 additional
side rays, the map, E interaction, still-locked zones and absent saves.
The second check accepts an errand before the detour and follows only
the live hints back to the existing grid, checking the save hash. Look
for `JEEVAN_GUIDE_OK`.
