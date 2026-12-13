# Arcade display variation

The fitted arcade's framed-print windows now show five original compositions
with different spacing, sizes and framing. The art is drawn in the existing
shopfront shader. It depicts no actual shop, artwork or interior.

The public layout, building geometry, collision, windows and missions are
unchanged. Books, shutters, and the optional upper-floor glazing keep their
existing appearance. No textures or live service are required.

## Native preview

![Original prints in the mapped Connaught Place arcade](screenshots/connaught-place-arcade-prints.webp)

Native Godot Forward+ capture from the normal walking camera, without optional
graphics flags. A matched 20-view walk on the same map changed only pixels in
the framed-print displays. In a close software-renderer test, the median
paired frame interval rose 2.37%, with the middle half ranging from 6.09%
faster to 5.20% slower. Draw count and geometry were unchanged. This is not
a hardware performance claim.

## Door fittings

Each fitted arcade pull has two small mounts that connect it to the existing
glazing. These authored hardware details add no colliders, reach no farther
than the previous handle, and do not model real businesses or unlock doors.

![Door pull mounted to fitted arcade glazing](screenshots/connaught-place-arcade-door-pull.webp)

In the compressed Godot import, all 154 mounts connected both surfaces. The
fittings add 3,696 triangles (+0.77%) without a new material. The same
walking path, collisions and mission gates are preserved.

## Panels above the windows

The painted band now follows the shop-window divisions, with recessed
unlettered boards, restrained trim, and a few shallow folds. These are authored
details within the previous board outline, not signs or real tenant identities.

![Recessed panels above Dilli’s arcade windows](screenshots/connaught-place-arcade-fascia.webp)

## Garments in the display bays

The fitted textile displays now alternate a kurta, waistcoat, tunic, shirt, and
folded wrap. All are original motifs drawn on the existing display plane,
not items on sale in the actual arcade. Fine stitch patterns fade at a
distance. The changes stay inside the textile displays in the matched
native walk; other window treatments are unchanged.

![Varied garment displays during a walk through the arcade](screenshots/connaught-place-arcade-garments.webp)

## Arcade lanterns

Seven unlit pendant lanterns dress a short stretch near the B Block arrival.
Their positions, size and spacing are illustrative, not a survey. The shape
is original and does not imply these are the fittings at this particular site.
Two references show hanging lanterns elsewhere along the colonnade:
[Arjuncm3, F Block, 2013](https://commons.wikimedia.org/wiki/File:Colonnade_of_f_block.JPG)
and [ADARSH23456789, Inner Circle, 2026](https://commons.wikimedia.org/wiki/File:Corridor_at_Connaught_Place_at_night,_New_Delhi.jpg).
They are visual references only. Neither photograph ships with the game.

The lanterns are part of the existing enamel mesh. They add no real lights,
physics bodies, or materials. The illustrative width is 0.44 m, with a drop of
0.88 m from the soffit. The lowest point is 3.472 m above the fitted floor.
The sidecar records their centers in metres under the B Block fitting run,
separately from mapped public fixtures.

![Illustrative hanging lanterns in the B Block arcade](screenshots/connaught-place-arcade-lanterns.webp)
