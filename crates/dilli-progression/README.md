# dilli-progression

One game, no Explore switch. B Block and ordinary walkable public space stay
open. Optional missions permanently unlock authored exterior content:

1. **Noor's lost sketchbook:** accept at the B Block arcade, collect the book
   on the west walk, then return it at the arcade to unlock Central Park.
2. **Prints for the park:** take a delivery at the arcade, exchange the prints
   for a receipt on the park path, then return the receipt at the arcade to
   unlock the Rajiv Chowk public entrances. No underground or interior access.

These are fictional interactions, not claims about real people or businesses.
The crate supplies no geometry and does not claim either destination is ready.

## Host contract

- Use one `Progress::new()` per new save slot. `Content::default()` enables
  only B Block. Set `central_park` or `rajiv_chowk` only after verifying the
  corresponding geometry, anchors and safe routes. A missing prerequisite
  hides the whole quest. If `active().is_some()` but `next(content).is_none()`,
  the quest is suspended. Restoring the content resumes it without replay.
- Check `p.can_enter(destination, content)` when **entering** an authored area:
  `Some(Area::CentralPark)`, for example. `None` means ordinary public outdoors.
  Never block an exit. If a saved position is no longer usable, place the
  player on verified open ground. Collision and walking remain host concerns.
- Render `p.next(content)` as an offer when `p.active().is_none()`, otherwise
  as the pending objective. Walking, proximity and UI refresh are read-only.
  Resolve `Stop::BBlockArcade` (`b-block.arcade`), `Stop::BBlockWestWalk`
  (`b-block.west-walk`) and `Stop::ParkPath` (`central-park.path`) against
  physical interaction range and unobstructed reach in the host.
- On a **fresh player confirmation**, recheck proximity and pass the **actual**
  nearby stop, not the objective's requested stop, to
  `p.apply(displayed_command, actual_stop, content)`. If no stop is in reach,
  do nothing. Keep the command shown to the player (or round-trip
  `cmd.id().parse::<Command>()`), never replace stale input with the next
  command. Discard queued prompts on reset/load. Only `Outcome::Unlocked`
  announces an unlock. Hand-ins do not auto-accept the next mission.

## Persistence

Persist `p.snapshot()` in a **separate per-slot** sidecar, e.g.
`progression-v1.txt`. Never replace or reset existing v1–v3 world, economy
or position files. For durable commits, apply to a clone, atomically write its
record, then install the clone and notify the UI. No file I/O occurs here.

Load with `Progress::from_snapshot` for a new session or `p.restore` for the
same live slot (disallows rollback). Start fresh only for a missing sidecar or
deliberate new slot. Preserve invalid or unsupported records and surface the
error. The canonical ASCII line contains a version, ordered single-use action
IDs and a corruption checksum. Access and the active objective are derived,
not persisted separately. The checksum is not an anti-cheat mechanism.

```sh
cargo test --locked -p dilli-progression
cargo clippy --locked -p dilli-progression --all-targets -- -D warnings
```
