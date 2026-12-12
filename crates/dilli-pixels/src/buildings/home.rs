use super::*;

pub(crate) fn home(c: &mut Canvas, v: usize) {
    let [paint, sun, shade, gate, metal] = [
        [Oat, Cream, Sand, Teal, Jade],
        [Rose, Cream, Terra, Navy, Denim],
        [Mint, Foam, Jade, Coffee, Clay],
        [Sand, Oat, Khaki, Wine, Brick],
    ][v];

    footprint(c);
    // Front elevation: a recessed double gate under a projecting balcony.
    let mut face = Canvas::new(52, 43);
    face.rect(0, 0, 51, 42, paint);
    face.rect(0, 39, 51, 42, shade);
    face.rect(0, 42, 51, 42, Coffee);
    face.rect(0, 20, 51, 23, shade);
    for x in [1, 16, 34, 49] {
        face.rect(x, 23, x + 1, 40, sun);
        face.put(x, 38, shade);
        face.put(x + 1, 37, shade);
    }
    brickwork(&mut face, (0, 36), 9, 5, false);
    brickwork(&mut face, (45, 34), 7, 7, false);
    face.rect(0, 36, 2, 37, paint);
    face.rect(45, 34, 47, 35, paint);
    face.trace(&[(47, 37), (45, 38), (45, 39), (41, 40)], shade);

    for (i, x) in [5, 37].into_iter().enumerate() {
        grille(&mut face, (x, 27), 9, 8, (v + i) % 3 == 1);
        grille(&mut face, (x, 6), 10, 9, v == i);
    }
    face.rect(18, 23, 33, 41, shade);
    face.rect(19, 23, 32, 41, Coffee);
    face.rect(20, 24, 31, 40, gate);
    for x in [21, 27] {
        face.rect(x, 28, x + 3, 38, metal);
        face.rect(x + 1, 29, x + 2, 32, gate);
        face.rect(x + 1, 35, x + 2, 37, gate);
    }
    for x in (21..32).step_by(2) {
        face.line((x, 24), (x, 26), metal);
    }
    face.line((20, 27), (31, 27), Ink);
    face.line((25, 33), (26, 33), Mango);
    face.rect(14, 26, 16, 27, Red);
    face.put(15, 26, Cream);

    face.rect(19, 4, 32, 18, shade);
    face.rect(20, 5, 31, 18, Night);
    face.rect(21, 6, 26, 17, gate);
    face.rect(22, 7, 25, 13, metal);
    face.rect(27, 6, 30, 14, Coffee);
    face.line((28, 6), (28, 14), Saffron);

    // Railing, with a cloth draped over alternating runs of ironwork.
    for x in (2..51).step_by(3) {
        face.line((x, 13), (x, 19), Night);
    }
    face.line((2, 13), (50, 13), Ink);
    face.line((2, 12), (50, 12), sun);
    face.line((2, 17), (50, 17), Plum);
    let towel = if v & 1 == 0 { 7 } else { 36 };
    face.rect(towel, 12, towel + 6, 18, Red);
    face.line((towel, 16), (towel + 6, 16), Cream);
    face.line((towel, 12), (towel + 6, 12), Rose);
    face.rect(0, 0, 0, 41, shade);
    face.rect(51, 0, 51, 41, sun);
    c.wall(&face, 4, 24, false);

    // The shaded return is intentionally quieter than the front elevation.
    let mut side = Canvas::new(35, 43);
    side.rect(0, 0, 34, 42, shade);
    side.rect(0, 39, 34, 42, Umber);
    side.rect(0, 42, 34, 42, Coffee);
    side.rect(0, 18, 34, 20, Khaki);
    side.line((0, 18), (34, 18), paint);
    side.line((34, 0), (34, 41), Coffee);
    for x in [6, 20] {
        grille(&mut side, (x, 6), 9, 8, false);
    }
    grille(&mut side, (19, 26), 10, 9, v == 2);
    ac(&mut side, 5, 24);
    side.trace(&[(10, 31), (10, 35), (13, 37), (13, 39)], Umber);
    side.rect(2, 0, 3, 37, Ash);
    side.line((2, 1), (2, 37), Chalk);
    for y in [3, 15, 22, 35] {
        side.line((1, y), (4, y), Smoke);
    }
    side.trace(&[(2, 37), (4, 39), (4, 40)], Silver);
    c.wall(&side, 56, 50, true);

    // Deep chajja, sunlit doorstep and potted plants at two levels.
    block(c, (1, 44), 54, 4, 2, [sun, shade, Umber]);
    c.line((1, 46), (55, 73), Umber);
    block(c, (17, 75), 16, 6, 2, [Chalk, Khaki, Umber]);
    block(c, (19, 74), 14, 4, 1, [Oat, Ash, Slate]);
    pot(c, 12, 71);
    pot(c, 42, 85);
    if v & 1 == 0 {
        pot(c, 45, 65);
    } else {
        pot(c, 10, 48);
    }

    terrace(c, v, paint, sun, shade);
}

fn terrace(c: &mut Canvas, v: usize, paint: Color, sun: Color, shade: Color) {
    block(c, (3, 24), 54, 36, 2, [Sand, Khaki, Umber]);
    c.poly(&[(7, 24), (39, 8), (89, 33), (57, 49)], Oat);
    for i in [11, 25, 39] {
        c.line((7 + i, 24 + i / 2), (39 + i, 8 + i / 2), Sand);
    }
    block(c, (4, 21), 2, 34, 3, [sun, paint, Khaki]);
    block(c, (38, 4), 52, 2, 3, [sun, Sand, shade]);

    let tx = if v & 1 == 0 { 32 } else { 44 };
    c.trace(&[(tx + 5, 18), (tx + 27, 29), (tx + 17, 34)], Ash);
    c.trace(&[(tx + 5, 17), (tx + 27, 28), (tx + 17, 33)], Chalk);
    tank(c, tx, if v & 1 == 0 { 2 } else { 6 });

    // Television aerial and clothesline. The line sags between bamboo poles.
    c.line((71, 12), (71, 30), Smoke);
    c.line((66, 15), (76, 10), Smoke);
    c.line((68, 12), (70, 15), Night);
    c.line((72, 10), (74, 13), Night);
    c.line((67, 18), (75, 14), Slate);
    c.line((18, 14), (18, 27), Bark);
    c.line((58, 33), (58, 46), Bark);
    c.trace(&[(18, 15), (26, 20), (43, 29), (58, 34)], Coffee);
    for (i, (x, y)) in [(22, 18), (30, 23), (39, 28), (48, 31)]
        .into_iter()
        .enumerate()
    {
        let cloth = [Milk, Red, Jade, Mango][(v + i) % 4];
        c.poly(&[(x, y), (x + 5, y + 2), (x + 5, y + 7), (x, y + 5)], cloth);
        if i % 2 != 0 {
            c.line((x - 1, y + 1), (x - 1, y + 2), cloth);
            c.line((x + 6, y + 3), (x + 6, y + 4), cloth);
        }
        c.put(x + 1, y, Bark);
        c.put(x + 4, y + 1, Coffee);
    }
    block(c, (4, 21), 52, 2, 3, [sun, paint, Khaki]);
    block(c, (56, 47), 2, 34, 3, [sun, paint, shade]);
    c.trace(&[(3, 24), (57, 51), (93, 33)], sun);
}
