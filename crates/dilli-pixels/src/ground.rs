use crate::canvas::Canvas;
use crate::palette::Color::*;

// Alternate only the interior wear. All variants share the same edge treatment.
pub(crate) fn earth(c: &mut Canvas, v: usize) {
    c.rect(0, 0, 15, 15, Earth);
    for (x, y) in [
        [(3, 5), (12, 8), (6, 13)],
        [(4, 11), (9, 2), (13, 13)],
        [(7, 4), (3, 8), (11, 11)],
        [(9, 8), (5, 12), (2, 3)],
    ][v]
    {
        c.put(x, y, Gravel);
        c.put(x + 1, y, Dust);
    }
    match v {
        1 => c.line((4, 6), (7, 5), Dust),
        2 => c.trace(&[(11, 6), (12, 5), (12, 4)], Gravel),
        3 => {
            c.put(12, 12, Moss);
            c.put(11, 11, Khaki);
            c.put(13, 11, Lime);
        }
        _ => {}
    }
}

pub(crate) fn paving(c: &mut Canvas, v: usize) {
    c.rect(0, 0, 15, 15, Paver);
    for y in (0..16).step_by(4) {
        c.rect(0, y, 15, y, Tile);
        c.rect(0, y + 3, 15, y + 3, Grout);
        for x in [y % 8, y % 8 + 8] {
            c.rect(x, y, x, y + 2, Grout);
        }
    }
    let (x, y) = [(5, 5), (9, 9), (3, 1), (6, 13)][v];
    c.line((x, y), (x + 1, y), Tile);
    c.put(x + 2, y + 1, Grout);
    if v == 3 {
        c.trace(&[(3, 4), (5, 5), (7, 5), (8, 7), (7, 9)], Grout);
    }
}

pub(crate) fn asphalt(c: &mut Canvas, v: usize) {
    c.rect(0, 0, 15, 15, Tar);
    for (x, y) in [
        [(4, 9), (12, 5), (10, 13)],
        [(5, 4), (8, 10), (3, 13)],
        [(9, 4), (4, 6), (12, 11)],
        [(12, 3), (2, 11), (10, 8)],
    ][v]
    {
        c.put(x, y, Patch);
        c.put(x - 1, y - 1, Fleck);
    }
    match v {
        1 => c.trace(&[(3, 8), (6, 7), (9, 8), (12, 6)], Patch),
        2 => c.line((6, 11), (8, 11), Patch),
        3 => c.line((4, 4), (5, 5), Fleck),
        _ => {}
    }
}
