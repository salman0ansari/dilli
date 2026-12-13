# Optional glazing, sky, haze and edge quality

The default glass, sky, display settings and geometry are unchanged. In the native
Godot Forward+ build, pass optional arguments after `--`:

```sh
godot --path godot --rendering-method forward_plus -- --illustrative-glazing
godot --path godot --rendering-method forward_plus -- --illustrative-sky --msaa4
```

- **`--illustrative-glazing`** adds occasional drawn curtains, soft folds,
  faint frame shadows and diffuse sky or foliage colours to the upper arcade
  windows. The folds shift slightly behind the frames as you walk. The panes
  stay opaque. The shader invents these details rather than depicting real
  rooms or reflecting the live scene. It leaves the lower transoms, shop
  displays, water and actual openings alone.
- **`--illustrative-sky`** adds quiet high cloud and horizon haze. This is a
  static authored afternoon, not a weather observation or a simulation clock.
  It uses a local sky radiance bake with the existing sun direction, fog and
  exposure. It does not fetch images or run a live weather service.
- **`--clear-day`** keeps nearby shopfronts clear while the far side of the
  ring still fades into haze. The default is the original hazier afternoon.
  This is an art direction choice, not live weather. It works with either sky.
- **`--msaa4`** requests four samples for 3D edges. This replaces any active TAA
  and screen-space edge filter; it is not a combined sharpening preset.
  The Vulkan backend may use a lower sample count if the requested
  color/depth combination is unsupported. No default device setting changes.

The flags can be used independently or combined with the optional illustrative
parking and planting flags. They do not change collision, mission availability,
or player saves. Mesh layout is a separate option:
[spatial export and lossless import](spatial-export.md).

## Same walk, different visibility

Start at B Block and look down the curve of the arcade. Compare the lanterns
under the roof on the right with the distant windows beyond the bend.

```sh
godot --path godot --rendering-method forward_plus -- --clear-day
```

In a Linux preview built from this source, use `./Play --clear-day`.
Omit the switch to return to the usual light.

| Default | `--clear-day` |
| --- | --- |
| ![B Block from the starting position, with the original haze](screenshots/connaught-place-haze.webp) | ![Same position, with clearer lamps, shopfronts and columns](screenshots/connaught-place-clear-day.webp) |

Both are the normal starting view in Godot 4.7.2 Forward+ at 1280×800 on
software Vulkan, without other options. Only the fog changes. The first
6 metres are clear, then the [depth fog](https://docs.godotengine.org/en/stable/classes/class_environment.html#class-environment-property-fog-depth-begin)
builds gradually. Its 375 m endpoint lies beyond the camera's 230 m far
plane so the view straight ahead never turns into a wall of solid fog.
The sun, sky, exposure, shadows and camera range stay the same.

## How the glazing works

A single shared shader uses the fitted `glass` panels and their existing
metre-based UVs. Only vertical panes in the upper window band (about
6.8–8.5 m high) get the extra detail. The smaller folds fade with distance.
The shader uses no extra texture files, geometry or screen capture. It is
loaded only when requested on a mapped street. The separate `display_glass`
shopfront shader stays in place.

## Measured quality tradeoff

The comparison used Godot 4.7.2 Forward+ at 1280×800, fixed street geometry and
lighting, and software Vulkan (llvmpipe). Across both skies the same thin white
stripe was visible in 88 of 181 sampled screen columns without AA and all
181 with the 4× setting. At a repeated stopped pose the 4× frames matched
without a temporal trail. The measured pairwise median frame interval
increased 39.4% with the stock sky and 35.0% with the optional sky. This is
one software renderer and scene; it is not an FPS prediction for other GPUs.

In the separate sky-only test the same arcade facade changed by less than
0.1% in mean brightness without altering the light or exposure. At warm
runtime its arcade medians were effectively unchanged; the park median was
3.8% higher, with overlapping quartiles. First-use sky baking also cost a
roughly 87 ms longer first draw on that host. These sky and edge measurements
were made with the original glass.

In a separate glazing-only test with the stock sky and no AA, the lower
shopfront and transom control view matched byte for byte. In 16 paired
four-frame turns per view, the median change in warm frame time was +2.6%
near the arcade and +5.7% across the forecourt. The middle half of the
measurements spanned both faster and slower times in each view. These
noisy software-renderer figures exclude first-use shader compilation.

## Native preview

![Connaught Place with the optional authored sky and 4× MSAA request](screenshots/connaught-place-quality.webp)

Actual Godot Forward+ capture with the illustrative sky, planting and parked cars enabled.

![Optional upper-floor glazing in the Connaught Place arcade](screenshots/connaught-place-glazing.webp)

Native Forward+ capture using the glazing, illustrative sky and 4× MSAA options.
