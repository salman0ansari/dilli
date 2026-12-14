# Radial Road 2 · Charkha overlook

Take the **purple fork on the left** of the in-game map. It starts on the
same walk from B Block as [F plaza](f-block.md), then branches west near
the south-west corner of the park. At the **open circle** on the purple line,
turn south-west to face the steel wheel. Hold **M** to see where you are.
The line continues round the corner to [the Regal view](regal-outer-circle.md)
and on to the [Jeevan Bharati viewpoint](jeevan-bharati.md).

![Dilli's free public-side overlook: the Charkha beyond the fence, the free purple branch and three locked destinations. The museum cannot be entered.](screenshots/charkha-overlook.webp)

The overlook is free before the first job. It's a **view**, not a museum
visit. There is no new entrance, pickup, tunnel or crossing of Radial
Road 2. The blue arrow is at the viewpoint, not at the artwork. The
numbered Gate 1 is the existing **Metro** exterior. No real route, road
safety, current access or opening information is implied.

## What moved, what didn't

The walk from spawn is about **485 m**. Most of it was already in the
scene. The final **24.4 m** to this first view now form a narrow
return along the baked pavers through a short interval of the west wall.
The original stop is 23.865 m along that return, just before the new bend.
The old outline still closes the rest of the edge. No other walk, mission
zone or save format moved.

The [source excerpt](../data/connaught-place/README.md) and exported
street mesh haven't changed. Projected positions below are in metres,
X east and Z south. They refer to the compiled **terrace** layout. An
unrecognised layout keeps the old wall, with no extra map branch.

| Evidence | In-game interpretation |
| --- | --- |
| [West rim 720546574 v2](https://www.openstreetmap.org/way/720546574/history/2) meets [1234918804 v1](https://www.openstreetmap.org/way/1234918804/history/1) at node 11462925595 | The fork is at (211.89, −64.39). The existing 14.05 m crossing trace passes node 11462925596 on Inner Circle to 11462925594. The source tags it marked and uncontrolled. |
| [Paved sidewalk 1233744938 v5](https://www.openstreetmap.org/way/1233744938/history/5), vertices 7–17 and part of 17–18 | The service-way junction at node 11448830047 has a crossing marking tag; no new paint or traffic system was added. The stop at (66.00, −30.39718) precedes node 12901223731 and its separate [footway 1393736855](https://www.openstreetmap.org/way/1393736855/history/3) by about 6.8 m. |
| [Radial Road 2, 24577488 v17](https://www.openstreetmap.org/way/24577488/history/17) | The game infers a 9.75 m road and 2.05 m pavement, not measured widths. The street-side limit narrows toward the tip, rather than moving the route or pavement. |
| [Charkha point v1](https://www.openstreetmap.org/node/12901223724/history/1) and [outer fence v1](https://www.openstreetmap.org/way/1393736860/history/1) | The artwork centre stays at (41.20, −2.08), **37.7 m** from the reached player eye in plan. Only fence vertices 29–34 are drawn. The sightline is not a playable connection. |

The [small separate supplement](../data/connaught-place/charkha.json)
lists the projected artwork point and versioned fence nodes. These data
and the matching coordinate arrays in the [scene](../godot/charkha_overlook.gd)
and [walk fixture](../godot/tests/charkha_overlook.gd) are
**© OpenStreetMap contributors, [ODbL 1.0](https://www.openstreetmap.org/copyright)**.
No live map service is called.

## A fixed sculpture, not a camera effect

The [Ministry of MSME's account](https://www.pib.gov.in/PressReleaseIframePage.aspx?PRID=1526304&lang=2&reg=48)
describes a stainless-steel charkha 26 feet long and 13 feet high on a
9 × 6 m platform. The [Delhi Urban Art Commission study](https://duac.org.in/Upload/City%20Level%20Studies/Landscape%20studies/653972439395802.pdf#page=10)
shows the raised Palika Parking terrace (p. 16), separate controlled
entrance from Radial Road 2 (p. 18) and enclosure (p. 20). Its caption
gives smaller, rounded figures of 25 × 12 feet. The model uses the
Ministry's dimensions: 7.9248 × 3.9624 m for the whole steel assembly.

The bearing follows the long edge between fence vertices 29 and 28
by artistic choice. The hub is offset on the rail. Spokes, ties, drive
band, supports, metal finish, plinth and rail details are original fitted
geometry, not survey data. The grass shoulder rises to a suggested +2.5 m;
the deck is at +3.15 m. The bank and limited fence run approximate the
foreground, not the complete grounds. No external photo, texture or logo
is bundled. Far buildings are still simplified masses.

## Verify

Use the [terrace export and local mission helper](../data/connaught-place/README.md).
Each command below uses a disposable profile. No default save is needed.

```sh
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 60 --path godot \
  --script res://tests/charkha_overlook.gd
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 60 --path godot \
  --script res://tests/charkha_overlook.gd -- --check-overlook-guide --palika-errand
```

The first run sends W through the normal controller, tests the pocket
map, presses into both sides in the middle and at the taper, then
walks home. It checks 901 centre clearances and 15,992 wall samples,
including the Outer Circle continuation. With detours it covers about
997 m. Look for
`OVERLOOK_RETURN_OK`; it must not start navigation or write either save.
The second run accepts a B Block job, detours to the viewpoint and checks
the return to the existing guide grid with the park locked. Look for
`OVERLOOK_GUIDE_OK`.

The image here is the unedited `overlook-map.webp` from before the Regal
continuation, at the same reached eye,
Godot 4.7.2 Forward+ on X11, software Vulkan, 1440 × 900. To record both
the unobstructed frame and the same pose holding M:

```sh
out="$(mktemp -d)"
DILLI_SIGNS_OUTPUT="$out" XDG_DATA_HOME="$(mktemp -d)" godot --path godot \
  --display-driver x11 --resolution 1440x900 --rendering-method forward_plus \
  --rendering-driver vulkan --disable-render-loop --fixed-fps 60 \
  --script res://tests/charkha_overlook.gd -- --late-afternoon --clear-day \
  --estimated-landscaping --illustrative-parking --footsteps --msaa4 \
  --illustrative-sky --illustrative-glazing --palika-errand
```
