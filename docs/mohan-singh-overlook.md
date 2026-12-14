# Baba Kharak Singh Marg · Mohan Singh Place exterior overlook

In a reviewed Connaught Place build, opt in with **--mohan-overlook**. Hold
**M** at the Regal bend for the brown branch. Follow the two marked game
crossings and look across at the fitted Mohan Singh Place name band. Turn
back to the same fork and carry on to Regal. This is an outside view, not
a market visit, a new errand, a surveyed walk, or guidance about real
traffic or current public access.

## Source and deliberate limits

The pinned Connaught Place asset uses WGS84 (77.2167 E, 28.6314 N),
radius 6,371,008.8 m, X east and Z south. No map or baked texture changed.
Map data: **© OpenStreetMap contributors, [ODbL 1.0](https://www.openstreetmap.org/copyright)**.

| Exact source | Route and shared nodes |
| --- | --- |
| [1233744938 v5](https://www.openstreetmap.org/way/1233744938/history/5), the existing Regal sidewalk | Zero-based vertex 25: [11462925586 v1](https://www.openstreetmap.org/node/11462925586/history/1), fitted (26.22, 4.63) |
| [1234918801 v3](https://www.openstreetmap.org/way/1234918801/history/3), marked crossing | 11462925586 → 11462925587 → 11462925585 |
| [1484217578 v2](https://www.openstreetmap.org/way/1484217578/history/2), paving | 11462925585 → 13608941961 → 13608941966 → 13608941963 → 11462925638 |
| [1234918814 v2](https://www.openstreetmap.org/way/1234918814/history/2), marked crossing | 11462925638 → 11462925640 → 3661513074 → 11462925639 |
| [1484217576 v2](https://www.openstreetmap.org/way/1484217576/history/2), paving | First 5.842 m toward 11638815539 only. The original polygon has a retail wall at that later corner. No path is cut through the building or onward across another road. |

The game eye at (-27.30, 1.65, -15.37) sits 83.861 m along the added
spine. The closed cap at (-27.75, -16.24) is 0.979 m beyond that eye in
plan. Split only the road-side Regal limit between (25.326445, 4.313059)
and (25.789682, 5.902678), 1.659 m along the original bends. The opposite
rim, old Regal and LIC stops, other caps and gates remain in place. The
independent level collision strip is nominally 1.56 m wide before its
0.14 m walls; the baked pavers and crossing paint remain in place.

The fitted strip and existing collider boxes have 0.090 m minimum gap
near the retail corner. On the route centre, the closest modeled wall
is 0.690 m away, before subtracting the player's 0.32 m capsule radius.
Only the two pinned crossing sections overlap estimated lane bands.
These are local game checks, not a measured pavement or roadway.

The plan sightline first meets a 24.288 m face on the retained estimated
three-level shell ([352432537](https://www.openstreetmap.org/way/352432537)),
70.313 m from the eye. It overlaps the named
[marketplace polygon 1251947669 v1](https://www.openstreetmap.org/way/1251947669/history/1).
[NDMC's Town Vending Plan](https://online.ndmc.gov.in/tvp/) corroborates
the market name. This correspondence is a fit, not an architectural
survey. The one plain name band is original, with no photos, brand
marks, interiors, or entry information. It does not represent the
separate DTTDC Coffee Home. An active guide can retrace the fitted
branch to the original Regal return and reuse the existing gate-aware
graph. Free roaming changes no jobs, locks or saves.

## Check the exact retained assets

Use the retained mapped GLB, sidecar and mission helper with a disposable
profile for each run. The first check leaves the flag off, the second
checks actual collision geometry, the third walks from normal B spawn
with the ordinary keyboard controller, out and back, then reaches old
Regal. No renderer or screenshot is required for the structural checks.

    XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 15 --path godot \
      --script res://tests/mohan_singh_overlook.gd
    XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 15 --path godot \
      --script res://tests/mohan_singh_overlook.gd -- --mohan-overlook --check-mohan-geometry
    XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 15 --path godot \
      --script res://tests/mohan_singh_overlook.gd -- --mohan-overlook --palika-errand

No public-market entry, wider access, renewed visual assets, or rendering
performance is implied by these checks.
