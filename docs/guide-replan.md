# Active-errand guidance · fixed rejoin paths

The west walk connects to the original navigation grid at one fixed handoff.
When a player takes a detour with an active errand, the advice still checks
the player's actual path back to that handoff on every replan. It now keeps
the completed grid leg from the handoff to the objective instead of
searching the same grid again.

The single cache entry is keyed on the actual grid, its generation, the
objective and gate access. It is cleared when an objective, access or
geometry changes, or the guide shuts down. Empty, degenerate and oversized
results fall back to the original search. Callers get a copy; stitching an
approach into it cannot change the cached leg. Free roaming still starts
no navigation worker or planner.

## Verification

Baseline: `fb20511264127e70d6ffb4ee3a23fe97707bc5378431b11fe590b6738289b465`.
Godot 4.7.2 headless, fixed 60 Hz, same reviewed terrace assets and fresh
temporary profiles. The fixed trace took the same positions out and back
along the existing spur; it did not move the live avatar or save progress.

| Case | Baseline grid searches | With the cache |
| --- | ---: | ---: |
| 1068 identical hint requests, fixed path and goal | 534 (530 from the handoff) | 6 (2 from the handoff) |
| Separate controller walks, active errand | 1294 (943 from the handoff) | 354 (3 from the handoff) |

All fixed-trace inputs, returned hints, path points, distances and cursors
matched byte for byte (SHA-256 `f3c44903f6024a9bc2bfc50bde96eed40fd37536c650c8b8dbffbdc05a3ca698`). Both versions invoked the
high-level planner 534 times on that trace and built one grid. This measures
grid searches, not whole-game FPS.

The independent controller walks both reached the LIC viewpoint and followed
18 advice legs back to the original grid and its same next waypoint. The
recorded errand save did not change. The candidate's separate 1.37 km
free-roam round trip did not plan or write anything. The existing guidance
checks, plus the new spur check, exercise changed gates, moving collision
props, disconnected areas and the return to the original path.

On a reviewed Godot project with the map and mission helper present, run
each below with its own fresh temporary profile:

```sh
XDG_DATA_HOME="$(mktemp -d)" godot --headless --path godot \
  --script res://tests/guide_rejoin_cache.gd
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 60 --path godot \
  --script res://tests/guide_spur_gate.gd -- --palika-errand
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 60 --path godot \
  --script res://tests/jeevan_bharati.gd -- --check-jeevan-guide --palika-errand
```

This is a guidance-only change. Models, map data, available areas, movement,
and mission rules are not changed.
