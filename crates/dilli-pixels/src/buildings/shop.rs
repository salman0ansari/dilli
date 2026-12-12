use super::*;

pub(crate) fn shop(c: &mut Canvas, v: usize) {
    let [paint, dark, trim] = [
        [Jade, Teal, Mint],
        [Red, Wine, Rose],
        [Denim, Navy, Sky],
        [Saffron, Brick, Mango],
    ][v];
    footprint(c);
    let mut face = Canvas::new(52, 39);
    brickwork(&mut face, (0, 0), 52, 39, false);
    face.rect(0, 37, 51, 38, Coffee);
    face.rect(3, 8, 48, 37, Ink);
    face.rect(4, 12, 47, 35, Night);
    face.rect(4, 17, 47, 35, Coffee);

    // Glass-door cooler, shelves of jars and hanging chains of small packets.
    face.rect(5, 17, 14, 35, paint);
    face.rect(6, 19, 13, 34, Navy);
    face.rect(7, 20, 12, 32, Ocean);
    for y in [21, 25, 29] {
        face.rect(7, y, 8, y + 1, Sky);
        face.rect(10, y, 11, y + 1, Mint);
        face.line((7, y + 2), (12, y + 2), Ice);
    }
    face.line((6, 18), (13, 18), Milk);
    face.line((13, 24), (13, 27), Chalk);

    for row in 0..3 {
        let y = 18 + row * 4;
        face.line((16, y + 3), (44, y + 3), Sand);
        for col in 0..7 {
            let x = 17 + col * 4;
            let i = (row * 3 + col * 5) as usize + v;
            let color = [Red, Oat, Moss, Saffron, Mango, Jade, Terra][i % 7];
            face.rect(x, y + i as i32 % 2, x + 2, y + 2, color);
            face.put(x, y + 1, Cream);
            face.put(x + 2, y + 2, Bark);
        }
    }
    for x in [35, 39, 43] {
        face.rect(x, 16, x + 2, 28, Ink);
        for i in 0..5 {
            let color = [Mango, Jade, Red, Coral, Pear][((x + i) as usize + v) % 5];
            face.rect(x, 16 + i * 3, x + 1, 17 + i * 3, color);
            face.put(x + 1, 16 + i * 3, Cream);
        }
    }
    face.rect(15, 30, 37, 36, Bark);
    face.rect(16, 31, 36, 34, Terra);
    for x in [17, 24, 31] {
        face.rect(x, 32, x + 4, 34, Clay);
    }
    face.rect(14, 29, 38, 30, Oat);
    face.line((14, 30), (38, 30), Bronze);
    for x in [18, 22, 26] {
        face.rect(x, 26, x + 2, 28, Sky);
        face.put(x, 27, Milk);
        face.line((x, 25), (x + 2, 25), Red);
    }
    face.rect(40, 32, 46, 35, dark);
    face.line((40, 32), (46, 32), paint);
    face.line((42, 34), (44, 34), trim);

    // A painted fascia with a rice-sheaf motif. Names live in the game UI.
    face.rect(1, 1, 50, 11, Coffee);
    face.rect(2, 2, 49, 10, dark);
    face.rect(3, 3, 48, 9, paint);
    for x in [6, 33] {
        face.line((x, 5), (x + 12, 5), trim);
        face.line((x + 2, 7), (x + 10, 7), trim);
    }
    face.line((25, 4), (25, 9), Lemon);
    face.trace(&[(22, 4), (25, 7), (28, 4)], Mango);
    face.trace(&[(22, 6), (25, 9), (28, 6)], Cream);
    face.line((25, 3), (25, 4), Cream);
    c.wall(&face, 4, 28, false);

    // Corrugated side shutter, a brick party wall and a small cooling unit.
    let mut side = Canvas::new(35, 39);
    brickwork(&mut side, (0, 0), 35, 39, true);
    side.rect(0, 35, 34, 38, Umber);
    side.line((0, 38), (34, 38), Coffee);
    side.line((34, 0), (34, 37), Coffee);
    side.rect(4, 13, 22, 36, Coffee);
    side.rect(5, 14, 21, 35, Slate);
    for y in (15..35).step_by(2) {
        side.line((5, y), (21, y), Smoke);
    }
    side.rect(3, 11, 23, 13, dark);
    side.line((3, 11), (23, 11), trim);
    side.line((7, 34), (19, 34), Ash);
    side.rect(12, 34, 14, 35, Night);
    side.rect(26, 19, 32, 27, Oat);
    side.rect(26, 19, 32, 21, Red);
    side.line((27, 26), (31, 23), Clay);
    ac(&mut side, 21, 3);
    side.trace(&[(32, 7), (33, 7), (33, 15), (30, 18), (30, 19)], Night);
    c.wall(&side, 56, 54, true);

    block(c, (3, 27), 54, 36, 2, [Sand, Clay, Coffee]);
    c.trace(&[(3, 27), (57, 54), (93, 36)], Cream);
    block(c, (22, 15), 32, 20, 13, [Sand, Oat, Khaki]);
    let mut upper = Canvas::new(32, 13);
    for x in [4, 19] {
        grille(&mut upper, (x, 4), 9, 7, false);
    }
    c.wall(&upper, 22, 15, false);
    block(c, (20, 14), 34, 22, 2, [Oat, Chalk, Sand]);
    c.line((20, 14), (54, 31), Cream);
    c.trace(&[(73, 22), (73, 34), (79, 37), (79, 42)], Chalk);
    c.trace(&[(55, 27), (62, 29), (69, 26), (72, 22)], Coffee);
    if v & 1 == 0 {
        // A small dish on its triangular mount.
        c.trace(&[(43, 13), (47, 8), (49, 15)], Smoke);
        c.poly(&[(39, 3), (50, 9), (46, 10), (42, 9)], Slate);
        c.line((39, 3), (50, 9), Milk);
        c.line((44, 6), (47, 3), Slate);
        c.put(48, 3, Ink);
    } else {
        c.line((40, 2), (40, 14), Night);
        c.line((35, 6), (46, 1), Smoke);
        c.line((37, 8), (44, 5), Ash);
    }
    // Rolled shade on the wall opposite the shopfront.
    block(c, (55, 44), 2, 24, 2, [trim, paint, dark]);
    pot(c, 66, 43);
    canopy(c, (0, 44), 52, 5, 6, 6, [[paint, dark], [Cream, Sand]]);
    block(c, (1, 66), 50, 6, 2, [Ash, Khaki, Umber]);
    c.line((1, 66), (51, 91), Chalk);
    for (x, y, grain) in [
        (6, 69, Cream),
        (12, 72, Mango),
        (42, 87, Cream),
        (49, 90, Oat),
    ] {
        sack(c, x, y, grain);
    }
}

pub(super) fn sack(c: &mut Canvas, x: i32, y: i32, grain: Color) {
    c.oval(x - 4, y - 6, x + 3, y, Coffee);
    c.rect(x - 3, y - 6, x + 2, y - 1, Khaki);
    c.rect(x - 3, y - 5, x, y - 1, Oat);
    c.oval(x - 3, y - 8, x + 2, y - 5, Sand);
    c.oval(x - 2, y - 8, x + 1, y - 7, grain);
    c.put(x - 1, y - 8, Milk);
    c.line((x - 2, y - 3), (x, y - 3), Clay);
}
