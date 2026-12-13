# Arcade display variation

The fitted arcade's framed-print windows now show five original compositions
with different spacing, sizes and framing. The art is drawn in the existing
shopfront shader. It depicts no actual shop, artwork or interior.

The public layout, building geometry, collision, windows and missions are
unchanged. Fabrics, books, shutters, and the optional upper-floor glazing
keep their existing appearance. No textures or live service are required.

## Native preview

![Original prints in the mapped Connaught Place arcade](screenshots/connaught-place-arcade-prints.webp)

Native Godot Forward+ capture from the normal walking camera, without optional
graphics flags. A matched 20-view walk on the same map changed only pixels in
the framed-print displays. In a close software-renderer test, the median
paired frame interval rose 2.37%, with the middle half ranging from 6.09%
faster to 5.20% slower. Draw count and geometry were unchanged. This is not
a hardware performance claim.
