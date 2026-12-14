# Connaught Place · A/G Block Middle Circle

On a reviewed offline terrace build, use **`--middle-circle`** to preview
a new free-roam circuit. From B Block stay on the outside of A Block and
reach the two game openings off Radial Road 3. **M** shows the new A/G trace
in blue-green. Continue around G Block and back on the A side. No mission is needed. The walk stays outdoors.

This is a game route, not directions for crossing live traffic. It does not
establish current public access, kerb conditions, or building elevations.
It is not a Janpath connection. The LIC cap, its v33 crossing, the
underground links, gates and all existing saves are unchanged.

## Map and fit

- [NDMC's parking site list, row 22](https://ndmc.gov.in/departments/pms_sites.aspx)
  places A and G Blocks together on Middle Circle. [The G Block footprint
  v6](https://www.openstreetmap.org/way/611101894/history/6) identifies the
  building as a three-level white commercial block. In the game, the
  original façade treatment uses fitted closed window bays on the 25.36 m
  face (vertices 21–22). The view frame is not a measured elevation. The
  road-side views of [Phelps Building v1](https://www.openstreetmap.org/way/1466173465/history/1)
  and [Onkar Deep v1](https://www.openstreetmap.org/way/1466173464/history/1)
  use existing mapped outlines and estimated heights.
- Copy the published [base projection](../data/connaught-place/README.md):
  WGS84 origin (77.2167 E, 28.6314 N), radius 6,371,008.8 m, X east,
  Z south. From [node 13692267645 v1](https://www.openstreetmap.org/node/13692267645/history/1)
  at (89.87, −261.29), reverse ways 1514833516/1, 1514833517/1 and
  1494413074/2, then follow 1466288327/3 vertices 8→0,
  1466377052/3 vertices 0→5 and 1466288326/4 vertices 0→14.
  The [north node 13836659607 v1](https://www.openstreetmap.org/node/13836659607/history/1)
  and [south node 1869716887 v5](https://www.openstreetmap.org/node/1869716887/history/5)
  touch the same named road (23133600 v29). Their raw tags identify
  crossings and nearby kerb nodes, not markings or an accessible ramp.
  The game keeps traffic outside the 1.56 m fitted strip except at these
  two mapped traverses. The fitted B approach crosses RR3 on the existing
  [mapped crossing v4](https://www.openstreetmap.org/way/1234918807/history/4)
  and uses open game apron ground, not a new real-world walkway.
- In the A-side way, move vertices 0, 1, 8, 9 and 10 by
  +0.20, +0.35, −0.64, −1.10 and −0.34 m along X, respectively.
  (The crossing shares the shifted vertex 0.) The nearest unadjusted
  centreline is only 0.087 m from the fitted A Block collision footprint.
  The fitted rims clear exteriors by at least 0.27 m; away from the
  crossings they clear the estimated road band by at least 0.18 m.
  All widths, paving, clearances and the level floor describe the game.
- At X = 87.494568, keep only Z [−263.515520, −261.727207] and
  [−258.519340, −255.235048] open. The 435.436 m circuit includes
  427.685 m west of the old wall. That section reuses surrounding
  scenery but has separate paving and collision; the strip and its
  interior hole are not a rectangle or an unlocked street block.
- Map data: **© OpenStreetMap contributors, [ODbL 1.0](https://www.openstreetmap.org/copyright)**.
  No imagery, raster tiles or online service is needed. Both base exports
  must still be the reviewed pair; the packager audits them separately.
  A mismatched sidecar keeps the original wall. The guided return keeps
  the main grid, compares the two clear loop arcs, and keys the unchanged
  mainland cache by the handoff, objective, generation and gate access.

## Reproduce

First check the retained, already-generated scene without rebuilding it:

```sh
python3 -B scripts/verify_middle_circle.py --sidecar godot/assets/connaught-place.json
```

Use a fresh disposable profile for each opt-in controller check:

```sh
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 60 --path godot \
  --script res://tests/middle_circle_loop.gd -- --middle-circle
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 60 --path godot \
  --script res://tests/middle_circle_loop.gd -- --middle-circle --check-middle-guide
```

For a brief startup and portal check, append `--check-middle-seams` to the
first command. It initializes at the mainland handoff, crosses both portals
in both directions using ordinary W input, and opens the map. It does not
verify the B Block approach or the full circuit.

These checks target the same installed terrain and character controller.
They do not establish physical GPU performance, current access or a
surveyed streetscape.

## Controller acceptance

Godot 4.7.2, unchanged accepted terrain, 60 Hz physics, disposable
profile, and ordinary W control. The long check initializes once at the
mainland handoff. It does not verify the approach from B Block, a quest,
or compatibility with an existing save.

| Direction | Walked | Physics ticks | Simulated time | Traversal wall time |
| --- | ---: | ---: | ---: | ---: |
| North portal first, counterclockwise | 435.172 m | 7,253 | 120.883 s | 22.847 s |
| A side first, clockwise | 435.160 m | 7,253 | 120.883 s | 31.124 s |

Both runs returned to the same handoff without a teleport. In the fresh
profile they built no guide, unlocked no mainland gate, and wrote no save.
The two traversals shared one headless process (61.551 s including setup).

The same 56.340 m calibration trace used 939 physics ticks and the same
per-waypoint position digest at fixed process cadences 60 and 15. The
15 case used 234 rather than 939 process frames; isolated traversal wall
time was 3.456 rather than 3.794 s in this pair. This justifies that
test cadence, not a performance claim about the rendered game.

```sh
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 15 --path godot \
  --script res://tests/middle_circle_circuit.gd -- --middle-circle --palika-errand
```

In the separate native attempt, software Vulkan (Forward+, llvmpipe)
loaded the mapped scene but reached the wall deadline before capturing
a frame. There is no validated screenshot for this slice. The active-job
guide around the loop and the packaged launcher remain separate checks.

## Arrival from the B Block spawn

A separate check starts at the normal B Block spawn, uses W through the
arcade and the west-side game apron, crosses the pinned Radial Road 3
crossing, and stops at the already verified mainland handoff. It does not
assign the player's position. The same reviewed Godot build and asset
pair returned `DILLI_B_TO_MIDDLE_HANDOFF_OK` with:

- Start (267.9319, −310.9745); reached (89.90566, −261.2867), within 0.04 m
  of the handoff. Total actual movement: **222.784 m**.
- **3,713 physics ticks** at 60 Hz, 61.883 simulated seconds,
  10.293 traversal wall seconds, and 15.923 seconds for the entire process.
- No planner build, save file, or change to the locked mainland gates.

This is headless proof of an arrival, alongside the independently tested
full circuit. It is not one uninterrupted run of both, nor a route for
walking in live traffic. The native screenshot still has not been validated.

```sh
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 15 --path godot \
  --script res://tests/middle_circle_approach.gd -- --middle-circle --palika-errand
```
