<div align="center">

# DILLI

**₹500. A room in East Delhi. What next?**

An offline, isometric Delhi life simulator. The world and pixel art are generated in Rust.

</div>

## First playable: East Delhi

Start your first morning in a rented room. Walk to the chai stall for food, work a kirana shift, and take the Metro. Time passes when you act; balance hunger, energy, wages and rent. The city block is fictional, not a street map.

## Run

On Linux with an X11 display and working OpenGL:

```sh
cargo run --locked -p dilli
```

| Key | Action |
| --- | --- |
| WASD or arrows | Walk a tile; hold to repeat |
| E | Use the place you are standing on |
| R | Pay rent at home |
| T | Talk at a place |
| 1 / 2 / 3 / 4 | Highlight the route to home, food, work or Metro |
| F5 | Save |
| Esc | Save and quit |

The default save is under your user data directory in `dilli/neighbourhood.save`. Set `DILLI_SAVE` to use a separate save file. No API keys, accounts, downloads at runtime, or browser are required.

**Status:** First playable development build. Not a stable release.
