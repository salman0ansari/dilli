use super::*;

pub(crate) fn market(c: &mut Canvas, v: usize) {
    let [cloth, fold, hem] = [
        [Red, Coral, Brick],
        [Mango, Saffron, Bronze],
        [Jade, Mint, Peacock],
        [Coral, Saffron, Clay],
    ][v];
    footprint(c);
    block(c, (3, 65), 52, 36, 2, [Khaki, Umber, Coffee]);
    c.poly(&[(38, 19), (90, 45), (90, 75), (38, 49)], Coffee);
    c.poly(&[(4, 36), (38, 19), (38, 49), (4, 66)], Plum);
    for i in 0..5 {
        let x = 38 + i * 10;
        let y = 31 + i * 5;
        c.rect(x, y, x + 7, y + 14, Bark);
        for j in [3, 6, 9, 12] {
            c.line((x, y + j), (x + 7, y + j), Coffee);
        }
    }

    // Open bamboo supports and ropes with hanging light bulbs.
    for (x, y) in [(4, 35), (29, 48), (56, 61), (89, 44)] {
        c.rect(x, y, x + 2, y + 30, Coffee);
        c.line((x, y), (x, y + 29), Terra);
        c.line((x, y + 20), (x + 2, y + 20), Sand);
    }
    c.trace(
        &[
            (6, 39),
            (16, 47),
            (28, 51),
            (45, 64),
            (56, 64),
            (75, 61),
            (89, 48),
        ],
        Ink,
    );
    for (x, y) in [(15, 47), (24, 50), (37, 58), (46, 64), (72, 61), (82, 55)] {
        c.line((x, y), (x, y + 2), Ink);
        c.oval(x - 1, y + 2, x + 1, y + 4, Mango);
        c.put(x, y + 3, Milk);
    }

    // A long sloped display at the front and another on the return.
    block(c, (3, 57), 50, 10, 9, [Sand, Bark, Coffee]);
    block(c, (56, 82), 9, 26, 8, [Sand, Bark, Coffee]);
    for i in 0..4 {
        let x = 4 + 12 * i;
        let y = 57 + 6 * i;
        let color = (v + i as usize) % 4;
        tray(c, x, y, color);
    }
    for i in 0..2 {
        let x = 57 + 14 * i;
        let y = 81 - 7 * i;
        tray(c, x, y, (v + i as usize + 1) % 4);
    }
    shop::sack(c, 88, 77, Mango);
    shop::sack(c, 81, 80, Oat);

    // Pitched canvas ends in a dark open gable with a timber truss.
    c.poly(&[(19, 14), (38, 19), (92, 46), (73, 41)], hem);
    c.poly(&[(55, 64), (73, 41), (92, 46)], Coffee);
    c.trace(&[(55, 64), (73, 41), (92, 46), (55, 64)], Sand);
    c.line((73, 41), (73, 55), Terra);
    c.trace(&[(64, 54), (73, 55), (83, 44)], Bark);
    c.line((57, 65), (92, 48), Coffee);
    canopy(c, (1, 37), 54, 18, 23, 6, [[cloth, hem], [fold, hem]]);
    for x in [13, 31, 49] {
        c.line((x, 37 + x / 2), (x + 18, 14 + x / 2), hem);
    }
    c.line((19, 14), (73, 41), Cream);
    // Little triangular pennants pick out the ridgeline.
    for (i, (x, y)) in [(22, 15), (46, 27), (70, 39)].into_iter().enumerate() {
        c.line((x, y - 11), (x, y), Coffee);
        c.poly(
            &[(x + 1, y - 11), (x + 10, y - 7), (x + 1, y - 5)],
            [Mango, Jade, Red][i],
        );
    }
}

fn tray(c: &mut Canvas, x: i32, y: i32, kind: usize) {
    let [dark, mid, light] = [
        [Brick, Red, Rose],
        [Pine, Moss, Pear],
        [Bronze, Mango, Lemon],
        [Plum, Wine, Rose],
    ][kind];
    c.poly(
        &[(x, y), (x + 6, y - 3), (x + 16, y + 2), (x + 10, y + 5)],
        Coffee,
    );
    for (dx, dy) in [(5, -4), (8, -3), (11, -1), (3, -1), (6, 0), (9, 1), (12, 3)] {
        c.oval(x + dx - 2, y + dy - 2, x + dx + 1, y + dy + 1, dark);
        c.oval(x + dx - 2, y + dy - 2, x + dx, y + dy, mid);
        c.put(x + dx - 1, y + dy - 2, light);
    }
    c.poly(
        &[(x, y), (x + 10, y + 5), (x + 10, y + 11), (x, y + 6)],
        Clay,
    );
    for offset in [0, 3, 6] {
        c.line(
            (x, y + offset),
            (x + 10, y + offset + 5),
            if offset == 0 { Oat } else { Bark },
        );
    }
    c.line((x + 1, y + 1), (x + 1, y + 5), Terra);
    c.line((x + 9, y + 5), (x + 9, y + 9), Terra);
}
