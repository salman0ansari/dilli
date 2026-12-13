# F Block · a court on Radial Road 7

From the B Block start, take the **west** side of the park's outer pavement.
Follow the curve south, skirt the Palika side at street level and use the
Radial Road 1 link to reach F Block. Stay on the outside as the paving bends
towards Radial Road 7. Look for two long flower beds facing the screened wall.
Walk around either bed or between them. No job or unlock is needed.

On the terrace build, the same purple route forks before the plaza.
Its west branch ends at the [Charkha overlook](charkha-overlook.md),
not inside the museum grounds.

![F Block in the game: planted sandstone islands and timber seats beside a screened wall](screenshots/f-block-plaza.webp)

This is another way out of B Block, **not** a continuation of the
[E Block north walk](e-block.md). The verified walk goes across Radial Road 7
to the short **southern** stretch of E Block pavement and back. There is no
claim of a continuous route between those two E Block sections, or to
Janpath or Barakhamba Road. No shop, Metro interior or lower passage is open.

## What the map supports

The new scene occupies **existing walkable ground**. The following lengths
are sums along the [projected excerpt](../data/connaught-place/README.md),
not a survey. Each row meets the next at a shared surface node. The route
uses B Block's existing [arrival and departure](../godot/tests/connaught-route.json)
before joining this chain at [node 11462925633](https://www.openstreetmap.org/node/11462925633).

| Section | Projected length | OpenStreetMap ways |
| --- | ---: | --- |
| West and south rim outside Central Park | 299.84 m | [720546574 v2](https://www.openstreetmap.org/way/720546574/history/2), vertices 12→0, then 41→40 |
| Towards the south pavement | 34.75 m | [1306311540 v2](https://www.openstreetmap.org/way/1306311540/history/2), [164675813 v2](https://www.openstreetmap.org/way/164675813/history/2), [1306311538 v1](https://www.openstreetmap.org/way/1306311538/history/1) vertices 2→0 |
| Short turn and approach to Radial Road 1 | 50.59 m | [1306311534 v2](https://www.openstreetmap.org/way/1306311534/history/2) vertices 4→3, [1306311543 v1](https://www.openstreetmap.org/way/1306311543/history/1) |
| Radial Road 1 link | 16.01 m | [1306311528 v2](https://www.openstreetmap.org/way/1306311528/history/2) |
| F Block pavement to the court | 161.89 m | [1306311536 v3](https://www.openstreetmap.org/way/1306311536/history/3), vertices 0→12 |
| Radial Road 7 link | 25.36 m | [1229190547 v4](https://www.openstreetmap.org/way/1229190547/history/4) |
| E Block south pavement | 23.07 m | [1232660335 v1](https://www.openstreetmap.org/way/1232660335/history/1) |

The [RR7 crossing node](https://www.openstreetmap.org/node/11399280783/history/5)
on [Radial Road 7](https://www.openstreetmap.org/way/24577482/history/15)
records a marked zebra crossing. The game still renders **no stripes** there.
The [opposite kerb](https://www.openstreetmap.org/node/11434769337/history/4)
is not a surveyed ramp. The game has no moving traffic and is not a guide to
real-world crossings, public access or accessibility.

Two other ways, on the [F side](https://www.openstreetmap.org/way/1488006966/history/1)
and [E side](https://www.openstreetmap.org/way/1487225955/history/1), each
share only one endpoint with the walk. Both have `layer=-1` and are still excluded.
The [restricted drive](https://www.openstreetmap.org/way/1175380916/history/3)
is also omitted. The test path stays over 10 m from its projected centreline.
These are checks on the **tested walk**, not new invisible fences.

## What is fitted

The [NDMC site list](https://ndmc.gov.in/departments/pms_sites.aspx) and
[block plan, p. 83](https://www.ndmc.gov.in/public_notice/Combine%20Drawing_Parking11032017.pdf#page=83)
locate the F and E sides of RR7. They concern parking, not a surveyed garden.
[NDMC's July 2014 minutes, item 04](https://ndmc.gov.in/council/Resolutions%202007/year%20wise/2014/24_07_2014.pdf#page=23)
and [DUAC's existing-conditions inventory, p. 59](https://duac.org.in/Upload/City%20Level%20Studies/Transport%20studies/653965875707532.pdf#page=31)
give context for planted public spaces, paving and seating in Connaught Place.
They do not establish what stands on this exact apron.

The **court** is an original game interpretation between the
[corner](https://www.openstreetmap.org/node/11399280778/history/2) and
[side path](https://www.openstreetmap.org/way/1412259616/history/1), a
22.25 m span on the F side. The paving stops about 2 m short of the game's
estimated road edge. Both rounded sandstone beds, all four slatted seats,
the flowers and the screen pattern are invented fittings. The seats are
solid scenery, not a sit action. The blind relief follows vertices 5–6 of the
[existing footprint](https://www.openstreetmap.org/way/1412503965/history/3)
above head height. It does not add a doorway or change the building.

All new geometry is generated in the game. No photograph, drawing, logo,
map tile, or third-party model was copied. Map and route coordinates ©
[OpenStreetMap contributors](https://www.openstreetmap.org/copyright),
[ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/).

## Repeat the test

Prepare the [source project](../godot/README.md#run-the-source-project)
with the full ring and local mission helper. Use a new profile:

```sh
XDG_DATA_HOME="$(mktemp -d)" godot --headless --path godot --fixed-fps 60 \
  --script res://tests/f_block.gd -- --estimated-landscaping --illustrative-parking
```

The [test](../godot/tests/f_block.gd) checks all ten solid shapes, walks the
entire loop with W input on the normal player, and samples deviation from
the surface line outside the bounded court. It reaches F Block after about
615 m. After both circuits, the E south visit and the return (1,412 m total),
it finishes within 9 cm of spawn without writing a save, starting a job
or unlocking either Central Park or Gate 1.

The image above is `north.webp` from a 1440 × 900 Godot 4.7.2 Forward+
run on X11 with software Vulkan. No optional scenery or free camera. To
capture all five reached views:

```sh
out=$(mktemp -d)
DILLI_SIGNS_OUTPUT="$out" XDG_DATA_HOME="$(mktemp -d)" \
  godot --path godot --display-driver x11 --resolution 1440x900 \
  --rendering-method forward_plus --rendering-driver vulkan \
  --disable-render-loop --fixed-fps 240 --script res://tests/f_block.gd
```
