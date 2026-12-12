use super::*;

pub(crate) fn cycle(c: &mut Canvas, v: usize) {
    let [frame, shine] = [[Teal, Jade], [Wine, Red], [Navy, Denim], [Bark, Mango]][v];
    c.oval(1, 19, 30, 23, Shadow);
    for x in [7, 24] {
        for (dx, dy) in [(5, 0), (0, 5), (4, 4), (4, -4)] {
            c.line((x - dx, 16 - dy), (x + dx, 16 + dy), Ash);
        }
        // Thin wire wheels with open spokes.
        for (dx, dy) in [
            (5, 0),
            (5, 1),
            (5, 2),
            (4, 3),
            (3, 4),
            (2, 5),
            (1, 5),
            (0, 5),
        ] {
            for a in [-1, 1] {
                for b in [-1, 1] {
                    c.put(x + dx * a, 16 + dy * b, Night);
                }
            }
        }
        c.line((x - 2, 11), (x + 2, 11), Slate);
        c.put(x, 16, Ink);
    }
    c.trace(&[(7, 16), (12, 8), (15, 16), (7, 16)], frame);
    c.trace(&[(12, 8), (21, 8), (15, 16)], frame);
    c.trace(&[(21, 5), (21, 9), (24, 16)], frame);
    c.line((13, 9), (20, 9), shine);
    c.line((7, 17), (15, 17), Smoke);
    c.line((7, 16), (15, 16), Ash);
    c.line((12, 8), (11, 5), Smoke);
    c.rect(8, 5, 13, 6, Coffee);
    c.line((9, 5), (13, 5), Bark);
    c.trace(&[(21, 6), (23, 3), (19, 2), (18, 3)], Night);
    c.line((20, 3), (22, 3), Silver);
    c.put(23, 7, Lemon);
    c.line((2, 9), (10, 9), Smoke);
    c.line((4, 10), (7, 15), Slate);
    c.put(2, 10, Red);
    c.oval(13, 15, 16, 18, Smoke);
    c.put(15, 16, Chalk);
    c.line((15, 17), (17, 19), Ink);
    c.line((16, 19), (18, 19), Night);
    if v >= 2 {
        c.flip();
    }
}

pub(crate) fn rickshaw(c: &mut Canvas, v: usize) {
    let [body, dark, light, roof] = [
        [Jade, Teal, Mint, Mango],
        [Red, Wine, Coral, Cream],
        [Denim, Navy, Sky, Mango],
        [Moss, Pine, Lime, Cream],
    ][v];
    c.oval(2, 24, 46, 31, Shadow);
    c.rect(5, 22, 34, 25, Night);
    c.line((32, 18), (39, 25), Slate);
    for x in [11, 39] {
        c.oval(x - 5, 20, x + 4, 29, Ink);
        c.oval(x - 3, 22, x + 2, 27, Slate);
        c.oval(x - 2, 23, x + 1, 26, Silver);
        c.put(x, 24, Smoke);
    }

    c.rect(6, 7, 26, 19, dark);
    c.rect(9, 8, 23, 14, Navy);
    c.rect(10, 9, 14, 13, Ocean);
    c.rect(16, 9, 22, 13, Ocean);
    c.line((18, 9), (16, 12), Sky);
    c.rect(6, 14, 18, 17, Coffee);
    c.line((8, 14), (17, 14), Terra);
    c.rect(6, 17, 21, 21, body);
    c.rect(7, 18, 18, 19, light);
    c.rect(21, 16, 27, 21, dark);
    c.rect(20, 15, 27, 17, Ink);
    c.line((21, 15), (26, 15), Smoke);
    c.rect(5, 21, 31, 23, dark);
    c.line((5, 21), (31, 21), body);
    c.line((5, 23), (31, 23), Silver);
    c.trace(&[(5, 23), (7, 20), (14, 20), (16, 23)], Night);
    c.trace(&[(5, 22), (7, 19), (14, 19), (16, 22)], light);
    c.rect(4, 19, 6, 21, Red);

    // Open cab, chrome posts, handlebar, slanted windshield and spare wheel.
    for x in [6, 18, 26] {
        c.rect(x, 5, x + 1, 19, Night);
        c.line((x, 6), (x, 18), Silver);
    }
    c.trace(&[(29, 13), (33, 13), (35, 18), (35, 22)], Ink);
    c.line((30, 13), (30, 11), Slate);
    c.poly(&[(31, 5), (35, 5), (40, 16), (35, 17)], Ocean);
    c.poly(&[(32, 6), (34, 6), (38, 14), (35, 15)], Sky);
    c.line((34, 8), (35, 11), Ice);
    c.poly(&[(33, 15), (39, 15), (42, 19), (32, 23)], dark);
    c.poly(&[(34, 15), (39, 15), (41, 18), (35, 20)], body);
    c.rect(39, 16, 41, 17, Lemon);
    c.line((39, 10), (42, 8), Night);
    c.rect(41, 7, 43, 9, Smoke);
    c.line((41, 7), (42, 7), Silver);
    c.trace(&[(35, 21), (37, 19), (42, 19), (44, 21)], body);
    c.oval(1, 11, 6, 20, Ink);
    c.oval(2, 13, 4, 18, Slate);
    c.line((3, 14), (3, 17), Night);

    c.poly(&[(3, 4), (9, 1), (33, 1), (37, 5), (37, 7), (3, 7)], Bronze);
    c.poly(&[(3, 4), (9, 1), (33, 1), (37, 5), (3, 5)], roof);
    c.line((8, 2), (31, 2), Cream);
    c.line((4, 7), (36, 7), Night);
    if v >= 2 {
        c.flip();
    }
}
