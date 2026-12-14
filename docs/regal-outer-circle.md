# Outer Circle · the Regal view

From B Block, hold **M** and follow the purple line west. The little
open circle is the [Charkha overlook](charkha-overlook.md). Keep going
along the paved strip, round the bend with the terrace on your left,
then look right at the solid dot. You'll see the two arches across the
road. Turn back along the same pavement, or continue to the free
[Jeevan Bharati viewpoint](jeevan-bharati.md). Its filled dot replaces
the Regal stop's filled dot; Regal is now an open circle.

![Ordinary first-person view of the fitted Regal Cinema frontage across Outer Circle](screenshots/regal-outer-circle.webp)

This is a **free walk, not a cinema visit**. The road, façade and grounds
stay outside the player boundary. No errand is needed; the marker on the
map is **your viewpoint**, not a door. Nothing here describes present-day
public access, opening status, traffic conditions or a real crossing route.

## Why the path bends

The existing [ring excerpt](../data/connaught-place/README.md) and street
mesh already include the pavement. Only the previous overlook's end cap
opens. The two old sides still meet the initial west boundary at X = 87.495 m.
The rest of that boundary, southern notch, gates, mission data, saves
and both original map files are unchanged. Only the exact reviewed
terrace layout enables the spur. Other layouts keep their original wall.

- **Mapped line.** From the Charkha view, the original line follows
  [sidewalk 1233744938 v5](https://www.openstreetmap.org/way/1233744938/history/5),
  part of 17→18, vertices 18–27 and 52.860 m of 27→28 (zero-based).
  Projected length: **115.660 m** to (64.096, 47.832). X is east and Z south.
- **Game fit.** A literal centreline passes 0.495 m into the game's
  *assumed* 9.75 m band for [Radial Road 2](https://www.openstreetmap.org/way/24577488/history/17).
  The first six segments shift inwards by up to 1.40 m and add a narrow
  paved shoulder, up to 1.16 m beyond that side of the baked 2.05 m strip.
  The route rejoins vertex 22. It does not move the road or fence.
  From the former cap midpoint the fitted line runs **114.888 m** to the
  stop, with an extra 1.05 m to the new closed end. The straight sides
  leave about 1.42 m between their inner faces, narrowing to about 1.23 m
  at the old taper. These are gameplay choices, not a width survey.
- **Edges.** At the inherited mouth the road-side wall *centre* clears
  the assumed road by only 0.052 m. The 0.14 m divider can straddle that
  band; the walker's side is farther in. The measured capsule edge stayed
  over 0.12 m clear under direct contact. On the long return the divider
  centre remains at least 3.08 m from the estimated 13 m band for
  [Outer Circle](https://www.openstreetmap.org/way/564223496/history/9).
  The inner edge follows the outside of the [mapped enclosure](https://www.openstreetmap.org/way/1393736860/history/1).
- **Dead ends.** The branch doesn't turn onto the museum approach, steps,
  service lane, [radial crossing](https://www.openstreetmap.org/way/1233797946),
  [marked Outer Circle crossing](https://www.openstreetmap.org/way/1234918801)
  or [underground link](https://www.openstreetmap.org/way/778204102).
  On an active job, advice follows the bend back to the existing guide
  grid, not a diagonal across the grounds. Free roaming starts no planner.

## A historical exterior, not a surveyed reconstruction

[Regal Cinema's name point v4](https://www.openstreetmap.org/node/4543453289/history/4)
is at (27.65, 81.08), **49.33 m from the reached eye** in plan and inside
[footprint 103176783 v3](https://www.openstreetmap.org/way/103176783/history/3).
The sightline meets the footprint about 21.45 m away, on the 22.165 m face
between vertices 3 and 4. Fitting the portico to that face is an inference.
The point is not used as the building front or a playable destination.

The [Delhi Heritage Conservation Committee's 53rd minutes, item 5](https://hccdelhi.in/Upload/Link%20Page/Minutes%20of%20Meetings/903675640859281.pdf#page=2)
record the two flanking arches and discuss their restoration. They don't
establish what was ultimately built. [Parul Sharma's photograph, plate 9,
*Dialects of Silence: Lives Paused*](https://aws-static.iicdelhi.in/s3fs-public/2023-07/IICQ_Winter2022_Spring2023_web.pdf#page=163)
in *India International Centre Quarterly* shows the centre bay, upper
colonnade, divided windows and cornice. Those features informed the
original geometry. The height, depth, finish, door panels, empty display
frames and plain typeset name are interpretations. The rest of the block
remains simplified. No photo, film poster, texture from the reference,
logo or interior is included.

[Manoel Lemos's street-facing photo, 27 September 2008](https://www.flickr.com/photos/37022807@N00/2893584770/)
shows the pale **REGAL THEATRE** letters spanning two open sections of
the parapet, between a continuous sill and coping. The later IIC plate
shows losses in the same band. The game models the legible 2008 reading,
not its present condition. The [HCC's 108th minutes, item 3](https://hccdelhi.in/Upload/Link%20Page/Minutes%20of%20Meetings/903737209121484.pdf#page=5)
separately identifies the cornices as heritage fabric; it gives no
letter dimensions. The two apertures are open through the mesh, with
original opaque strokes and open counters, not photographs or a type decal.
The fitted 4.50 m openings, 0.64 m letters and 0.24 m depth are game
proportions in the existing portico frame, not measurements of the building.
No new door, walk, roof access, posters, flag or surrounding roof towers are
included. The older screenshot above predates this parapet detail.

The [small point supplement](../data/connaught-place/regal.json), mapped
coordinates in the [walk](../godot/regal_walk.gd), [frontage](../godot/regal_portico.gd)
and [fixture](../godot/tests/regal_walk.gd) are **© OpenStreetMap contributors,
[ODbL 1.0](https://www.openstreetmap.org/copyright)**. No online map is needed.

## Reproduce

Use the reviewed terrace export and mission helper. Run each check with
its own disposable profile. The first walks from spawn using the normal
controller and W input. The second takes a B Block errand first.

```sh
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 15 --path godot \
  --script res://tests/regal_facade.gd
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 60 --path godot \
  --script res://tests/regal_walk.gd -- --check-regal-guide --palika-errand
```

Look for `REGAL_PARAPET_SOLID_AND_VOID_OK`, `REGAL_PARAPET_REACHED_EYE_OK`
and `REGAL_RETURN_OK` in the first check, and `REGAL_GUIDE_OK` in the
second. The stop is about 600.35 m from spawn (484.85 m to the wheel view).
The full test, including 18 deliberate contacts and the return to B,
covers about 1,214 m. It checks 6,602 side rays, the locked destinations,
the pocket map, ordinary E input and the absence of new saves. The
frontage uses 6,626 triangles within the existing static mesh and keeps
the existing lower name label. The letter and opening rays use the
reached player camera; they do not render or verify a new screenshot.
There is no new A* grid, animation, model download or trigger.

The image above is the unedited `arrival.webp` from the normal player
camera on Godot 4.7.2 Forward+, X11 software Vulkan, 1440 × 900. The
same test captures the bend and the arrival with M held:

```sh
out="$(mktemp -d)"
DILLI_SIGNS_OUTPUT="$out" XDG_DATA_HOME="$(mktemp -d)" godot --path godot \
  --display-driver x11 --resolution 1440x900 --rendering-method forward_plus \
  --rendering-driver vulkan --disable-render-loop --fixed-fps 60 \
  --script res://tests/regal_walk.gd
```
