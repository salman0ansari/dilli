# Palika Bazar · No. 1

![Palika Bazar from the garden fork, with the two paths visible beside the closed grilles](screenshots/palika-bazar.webp)

**This is the market, not Rajiv Chowk Metro Gate 1.** In the
[terrace build](../godot/README.md#optional-prototype-the-garden-handbill),
walk west around Central Park from B Block and take the south path to the
four flat tread bands. The market faces you at the fork. Try both garden
paths or turn back here. No errand is needed to see the frontage.
See the [two low kiosks](palika-forecourt.md) on the path north of the fork.

The grilles stay shut in the game. There is no descent, interior, interaction
or new unlock. The optional handbill still ends at the fork; only the original
southern extension is gated by that job. This does not describe current
conditions, opening hours or access in Delhi.

## Reading the pocket map

Hold **M** at the fork. The number **1** on the green fascia belongs to
**Palika Bazar**. The map’s **Gate 1 exterior** (pin **3**) is the
**Rajiv Chowk Metro** landmark across the park. It can still be locked
while you stand in front of the market. Pin **4** is the terrace, not an
entry to either building. The coloured walks lead to
[D, E north and F plaza](pocket-walks.md), not through the market.

![Same fork and player camera with M held. The market is ahead; the separate Metro gate is locked.](screenshots/palika-bazar-map.webp)

## Where it goes

The [existing excerpt](../data/connaught-place/README.md#opt-in-palika-terrace-route-prototype)
and coordinates below are © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright),
[ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). Values are rounded
metre-scale X/Z projections, not survey measurements.

- The [main entrance node, v3](https://www.openstreetmap.org/node/12098406066/history/3)
  names Palika Bazar Gate Number 1. Its position (28.631259° N, 77.219102° E)
  gives `[234.43, 15.68]` in [the project projection](../scripts/project_osm_excerpt.py).
  This is the end of [way 1306311531 v5](https://www.openstreetmap.org/way/1306311531/history/5).
  The grille faces back along the last 8.31 m toward
  [the fork](https://www.openstreetmap.org/node/14262173255/history/1)
  at `[236.78, 7.71]`.
- [The cross path](https://www.openstreetmap.org/way/1566307661/history/2)
  joins the [east](https://www.openstreetmap.org/way/1566307675/history/1)
  and [west](https://www.openstreetmap.org/way/1566307677/history/1)
  walks. The approach still uses [the four steps](../data/connaught-place/palika-steps.json)
  as flat markings. The [link at layer −2](https://www.openstreetmap.org/way/1566462836/history/2)
  is a tunnel, not more surface pavement. It remains omitted.

[Delhi Tourism](https://delhitourism.gov.in/shopping/palika_bazar.html)
describes the main gate facing Central Park. The Delhi Urban Art Commission's
[Public Space Initiatives, §2.2.4, p. 19](https://duac.org.in/Upload/City%20Level%20Studies/Landscape%20studies/653972439395802.pdf#page=11)
shows the market entrance flanked by two approaches to the garden above.
The game keeps these level rather than modelling the elevation change.

## What is fitted

[Johannes Bader’s 20 May 2007 view](https://commons.wikimedia.org/wiki/File:Palika_Bazar,_Connaught_Place,_Delhi.jpg)
([CC BY 2.0](https://creativecommons.org/licenses/by/2.0/)) was a historical
visual reference for the three bays, numbered green fascia, planted returns
and lamps. No photo, trace, official seal or third-party model is included.

The entrance is a point, not a measured building outline. The 8.48 × 3.64 m
shell, 3.42 m roofline, unlit shades, grilles, stonework, pots and paving
are original estimates. Three solid boxes cover the closed structure and
two cheek walls. The apron has no raised collision. The
[scene script](../godot/palika_bazar.gd) checks the exact reviewed terrace
metadata hash before adding art or collisions. The underlying GLB, map,
mission data and ordinary ring export are unchanged.

The [fixed sign artwork](../godot/assets/palika-bazar.png) reads
**पालिका बाज़ार · 1 · PALIKA BAZAR**. No fonts are required at runtime.
To regenerate only the PNG, run `python3 scripts/bake_palika_nameplate.py`
from the repo root with the [Noto Bold faces](../crates/dilli-streets/art/wayfinding/NOTICE.txt)
and Pillow with libraqm. The bake checks both font hashes. This version used
Pillow 13.0.0, libraqm 0.11.0, HarfBuzz 14.5.0 and FreeType 2.14.3.

## Walk check

After preparing the terrace export and importing assets, use a fresh profile:

```sh
XDG_DATA_HOME="$(mktemp -d)" godot --headless --audio-driver Dummy \
  --fixed-fps 60 --path godot --script res://tests/palika_bazar.gd
```

The test walks from B Block to both bends, presses forward against the
middle grille, tries the interaction key and walks home. It checks 82 rays
across the closed face and 524 clearance samples with a 0.76 m radius
at the fork and side paths. Both main gates must stay locked and neither
save file may appear. The same route runs with `-- --palika-errand`.

Both images are unedited Godot 4.7.2 Forward+ game views at the fork
(1440 × 900, X11, software Vulkan, default daylight). For unobstructed
player-eye captures of all four stops, set `DILLI_SIGNS_OUTPUT` to an empty directory
and replace `--headless` with `--display-driver x11 --resolution 1440x900
--rendering-method forward_plus --rendering-driver vulkan --disable-render-loop`.
