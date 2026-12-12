<div align="center">

# DILLI

**₹500. A room in East Delhi. What next?**

An offline, low-poly 3D Delhi life simulator in Rust. Streets, buildings, and props are generated in code.

</div>

## Walk anywhere in the first two neighbourhoods

Explore East Delhi at street level. Find a meal, take a kirana shift, save enough for rent, or ride the Metro to learn a new trade in fictional Rangrez Bagh. Street geometry and wages are simulated; this is a Delhi-inspired game, not an exact city map.

## 3D gameplay

![East Delhi market lane in the native 3D game](docs/screenshots/3d-east-delhi.webp)

[See the Rangrez Bagh print lane](docs/screenshots/3d-rangrez-bagh.webp). Both images were captured from the running Linux game at 1280×800.

## Run

On Linux with an X11 display and working OpenGL:

```sh
cargo run --locked -p dilli
```

| Key | Action |
| --- | --- |
| WASD / Shift | Walk / run |
| Click / Tab | Capture / release the mouse |
| Arrows | Look without a mouse |
| E | Use a doorway, food stall, job or Metro station |
| T / R | Talk at a named place / pay rent at home |
| 1–4 / M | Set a route / open the city map |
| Space | Wait for an hour |
| F5 / Esc | Save / save and quit |

The original tile-based save opens at the centre of the same doorway or street tile. The 3D build saves exact ground position and district. Set `DILLI_SAVE` to keep a separate playthrough. No accounts, data feeds, asset downloads at runtime, or browser are required.

## Original pixel prototype

The [first playable screenshots](docs/screenshots/east-delhi.webp) are from the original 2D prototype. They are kept as development history, not illustrations of the current 3D build.

**Status:** Development build. Not a stable release.
