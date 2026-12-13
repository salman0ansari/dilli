# Optional mission guidance

Baseline: `salman0ansari/dilli` at `b9d5929943ea5c9ad9aac49604d986c21606dfe39b99c537569124fbafe84c59`. The gate policy, mapped export, player input, mission rules, saves, shaders, collision bodies and shop surfaces are unchanged. The two visible changes are a mission-only walking hint and a responsive top caption. The upper-window glazing switch and credit are preserved.

## What a player sees

Free exploration has no turn text, destination distance, route line, grid build or worker. Near the arcade the local offer is optional. Press E within talk range to accept. One turn cue gives the next walking distance and remaining total; it never steers or interacts. A marker is eligible only at talk range or on a clear final approach. Turning away or taking a detour updates the cue. A locked, invalid or disconnected target suppresses direction and marker; the fallback is **No clear route from here**. A transient build does not show speculative advice. Advice ends with the job. Restoring a job does not load or save a graph.

## Implementation boundaries

- `walk_guide.gd` snapshots the current scene's static boxes and upright cylindrical trunks at first need. One low-priority worker receives plain numbers and copied geometry, not Nodes or live physics handles. Joining only a finished worker during play keeps occupancy rasterization off the main thread. Shutdown joins an unfinished build safely. The 0.625 m grid for this 410 m scene has 656 × 656 cells.
- `walk_grid.gd` conservatively pads obstacles for the 0.32 m capsule, cell radius and segment samples. It checks clear first/last connectors and smooths only visible spans. Blocked nearest-cell connectors cannot teleport across a barrier. Park and Gate 1 boundaries overlay static occupancy; changing access invalidates the route, not the static grid. The game, not the planner, enforces access.
- The B Block apron receives a walking preference over illustrative parking areas. Inner Circle crossings use supplied map hints, not a manufactured destination route. This is **in-game** pathfinding, not real-world route advice.
- Occupancy is cached across accepted legs. An off-path player, changed goal or access mask triggers a plan. Insertion/removal of a collision shape invalidates immediately. During guidance parked boxes and tree transforms, extents, shape replacement or disabling are checked in a rolling eight-physics-tick window. If an integration edits fixed map barriers in place it must call `walking.invalidate()` before the next query. This is not a general 3D navigation mesh: this scene uses flat, unit-scale, upright geometry, not elevators, slopes, arbitrary mesh collisions or moving traffic. Unsupported static shape types fail closed.
- The caption and mission status wrap independently at small widths. The optional credits remain explicit; the normal desktop status baseline is y=43. The patch to `street.gd` is confined to the caption area.
- The additional checks do not ship fake encounters. In one isolated regression only, a real accepted errand temporarily sees an unavailable stop and then a temporary collision box surrounding the destination. No progress file is edited.

## Reproduction

Use the prepared mapped Godot project and its normal Rust mission helper. Tests use Godot 4.7.2 on Linux. Every launch must have a different empty desktop profile. From the repository root:

```bash
set -eu
for variant in default full; do
  flags=()
  if [[ "$variant" = full ]]; then
    flags=(-- --estimated-landscaping --illustrative-parking --illustrative-sky --illustrative-glazing --msaa4)
  fi
  for check in mission_boundaries guidance_checks guidance_ui guidance_keys guidance_route; do
    XDG_DATA_HOME="$(mktemp -d)" godot --headless --path godot --fixed-fps 240 \
      --script "res://tests/$check.gd" "${flags[@]}"
  done
done
```

- `guidance_ui.gd`: checks no turn words, marker, watched props, worker or graph before acceptance; verifies locked and unreachable fallback and recovery; resizes the actual CanvasLayer to 320×240, 360×500 and 1440×900, including the attribution and opt-in glazing credit.
- `guidance_checks.gd`: first-answer and cached query timings, prop addition/motion/disable/removal, lock/relock, disconnected routes, invalid positions, shutdown and route-crossing checks. The tested park leg passed 0.58 game metres from a mapped crossing.
- `guidance_keys.gd`: accepts, restarts during initial planning, resumes, deliberately walks away, then uses only the displayed turn words to choose W/left/right keyboard events on all four active legs. It stops at each actual E prompt, never steers by coordinates during guided legs, and tests the hand-ins.
- `guidance_route.gd`: four active legs start with physical detours; real CharacterBody collision, both pre-unlock denials, free visits, save/reload, then repeat the unlocked walks. The QA fixture supplies detours and free-walk controls, never the route generated for an errand.
- Native captures require a working Vulkan display. `guidance_capture.gd` walks to an offer, uses E, and detours after acceptance. `guidance_ui.gd` also captures the **deliberately obstructed QA case**. Use empty output directories.

```bash
full=(--estimated-landscaping --illustrative-parking --illustrative-sky --illustrative-glazing --msaa4)
wide="$(mktemp -d)"
narrow="$(mktemp -d)"
XDG_DATA_HOME="$(mktemp -d)" godot --path godot --audio-driver Dummy --resolution 1440x900 \
  --rendering-method forward_plus --rendering-driver vulkan --script res://tests/guidance_capture.gd \
  -- "$wide" "${full[@]}"
XDG_DATA_HOME="$(mktemp -d)" godot --path godot --audio-driver Dummy --resolution 360x500 \
  --rendering-method forward_plus --rendering-driver vulkan --script res://tests/guidance_ui.gd \
  -- "--hud-output=$narrow" "${full[@]}"
```


## Native preview

![Mission guidance in the Connaught Place arcade](screenshots/connaught-place-mission-guide.webp)

The caption appears after accepting an errand. The visual options shown here
do not change movement, mission progress, or unlocks.
