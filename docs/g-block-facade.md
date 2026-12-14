# Connaught Place · G Block exterior fitting

This art pass improves one face of the outdoor Middle Circle preview
(`--middle-circle`), not a citywide rendering pass or a measured façade.
No entrance, brands, or room is shown.

The original sidecar and baked district mesh are unchanged. The fitted
shell's flat plaster face runs 25.356 m between projected G Block vertices
21–22, `(49.95, -168.67)` and `(48.27, -143.37)`. The map anchor is
[OSM way 611101894 v6](https://www.openstreetmap.org/way/611101894/history/6);
[NDMC's parking site list, row 22](https://ndmc.gov.in/departments/pms_sites.aspx)
names A and G Blocks on Middle Circle. Neither provides a window elevation.
The six by three bay repeat inherits the previous fitting; plaster aging,
trim, sill pitches and opaque pane tints are original estimates. Map data
remain **© OpenStreetMap contributors, [ODbL 1.0](https://www.openstreetmap.org/copyright)**.

One mesh adds three material batches: existing project plaster, painted
sash with physical mullions, and opaque fitted panes. The 104 mm beveled
jamb/lintel reveal meets the sash; panes sit another 15–31 mm behind it,
all in front of the same closed shell. Sills project to 246 mm, with a
sloped nose and real underside. Modest deterministic variation is confined
to sill-end plaster runoff and tint/depth differences between glazed
sections. No raster asset, baked map, material package or dependency was
added. Rendering does not change the strip, portals, collision, lock
state, saves, map or planner.

## Check the scene

Use the already-reviewed base map and mission bridge. The ordinary
headless game still instantiates the three mesh surfaces. The test audits
triangle winding, face clearance, repeatable colors and mesh data,
coplanar overlap, the recessed panes and sills with rays, and visible
aperture rays at the G and oblique eye positions. It then repeats normal
controller traversal through both portals and back from a synthetic
handoff in a fresh profile.

    XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 15 --path godot \
      --script res://tests/g_block_facade.gd -- \
      --middle-circle --palika-errand --check-middle-seams

This is structural and controller evidence, not a rendered screenshot
or a measure of GPU performance. When a supported display is available,
inspect actual Forward+ frames at the game eye `(63.62,1.65,-158.60)`
toward `(49.11,3.8,-156.02)`, plus an oblique angle from the verified
walkway. Check shadow depth, plaster repeat and opacity before making
visual claims. This does not establish real-world conditions or public
access.
