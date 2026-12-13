# Two free walks from B Block

Hold **M** at the arcade. The blue arrow is you. Follow the short dark line
from B to the fork on the park's outer pavement. Both walks are open before
you accept a job.

- **D · E north** (teal): turn east for [D Block](d-block.md) and keep
  going to the [northern E Block corner](e-block.md).
- **F plaza via west** (plum): take the west curve round the outside of
  the park to [F Block's planted court](f-block.md).

The gap between E and F is deliberate. The west line stops at the plaza,
not at the separate southern E Block pavement. The map does not draw a
shortcut between the two walks.

![Hold M at the arcade: separate free walks from B, with Central Park and Gate 1 still locked](screenshots/pocket-walks.webp)

**Numbers show access, not an order to follow.** Central Park and the Gate 1
exterior open through the two original errands. The flag appears after the
park opens. With `--palika-errand`, the envelope still shows handbill pickup
and delivery. Release M or switch windows to put the map away.

## Scope and checks

These are fixed traces for the game, not turn-by-turn directions, transit
information or a guide to real-world crossings or access. The local route
coordinates derive from the [Connaught Place excerpt](../data/connaught-place/README.md),
© [OpenStreetMap contributors](https://www.openstreetmap.org/copyright),
ODbL 1.0. The three block notes above identify the source ways.

On first use, [the overlay](../godot/pocket_walks.gd) checks for the fitted
exteriors and a SHA-256 match on Godot 4.7.2's `var_to_bytes` representation
of the loaded map dictionary. Only the standard ring and the
`--palika-terrace` export were reviewed. A changed layout or serialization
falls back to the plain pocket map. Recheck both walks before changing the
accepted hashes.

After [preparing the source project](../godot/README.md#run-the-source-project),
run from the repository root with a disposable profile:

```sh
XDG_DATA_HOME="$(mktemp -d)" godot --path godot --headless --audio-driver Dummy \
  --fixed-fps 60 --script res://tests/pocket_walks.gd
```

[The test](../godot/tests/pocket_walks.gd) compares all 35 east and 44 west
points to the separate controller fixtures, then walks out and back on both
traces with M held. It checks for label collisions, an inactive route planner,
locked gates and no new save. The image above is a 1280 × 800 Godot 4.7.2
Forward+ capture on software Vulkan with the terrace export and no jobs started.
