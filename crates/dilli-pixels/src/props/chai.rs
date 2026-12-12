use super::*;

pub(crate) fn chai(c: &mut Canvas, v: usize) {
    let [cloth, fold, cart, dark] = [
        [Red, Brick, Jade, Teal],
        [Jade, Teal, Saffron, Clay],
        [Saffron, Clay, Denim, Navy],
        [Denim, Navy, Coral, Brick],
    ][v];
    c.oval(3, 40, 45, 47, Shadow);

    // Painted wooden cart, two rubber wheels and an extended handle.
    for x in [11, 35] {
        c.oval(x - 4, 37, x + 4, 45, Ink);
        c.oval(x - 2, 39, x + 2, 43, Ash);
        c.put(x, 41, Smoke);
    }
    c.rect(6, 29, 40, 39, Coffee);
    c.rect(7, 30, 38, 37, cart);
    c.rect(8, 31, 37, 36, dark);
    for x in [9, 16, 23, 30] {
        c.rect(x, 31, x + 5, 36, cart);
    }
    c.line((6, 38), (40, 38), Sand);
    c.rect(39, 28, 45, 29, Bark);
    c.rect(4, 27, 41, 30, Bark);
    c.line((4, 27), (41, 27), Cream);
    c.line((5, 28), (40, 28), Sand);

    // Brass tea urn, biscuit jar, cup stack and a kettle over the burner.
    c.rect(17, 8, 19, 27, Coffee);
    c.line((17, 9), (17, 26), Terra);
    c.rect(6, 20, 12, 26, Bronze);
    c.rect(7, 20, 10, 25, Mango);
    c.line((6, 20), (12, 20), Lemon);
    c.line((7, 19), (11, 19), Bark);
    c.put(9, 18, Night);
    c.rect(14, 22, 18, 26, Ice);
    c.rect(15, 23, 17, 26, Peach);
    c.line((14, 21), (18, 21), Red);
    for i in 0..2 {
        let x = 20 + i * 4;
        c.rect(x, 24 - i, x + 2, 26, Clay);
        c.line((x, 23 - i), (x + 2, 23 - i), Cream);
    }
    c.rect(30, 25, 38, 27, Ink);
    c.line((32, 25), (36, 25), Coral);
    c.trace(&[(31, 22), (31, 18), (34, 17), (37, 18), (37, 22)], Night);
    c.trace(&[(31, 23), (29, 22), (28, 20), (27, 20)], Smoke);
    c.oval(30, 20, 38, 25, Slate);
    c.oval(31, 20, 36, 24, Silver);
    c.line((32, 21), (32, 23), Milk);
    c.line((31, 20), (37, 20), Smoke);
    c.line((33, 19), (35, 19), Night);
    c.trace(&[(27, 18), (26, 17), (27, 15), (26, 14)], Milk);
    c.trace(&[(30, 17), (31, 16), (30, 14)], Chalk);

    // Wide umbrella with separately shaded fabric gores and a scalloped hem.
    c.rect(18, 1, 20, 4, Night);
    c.oval(17, 1, 21, 3, Mango);
    for i in 0..5 {
        let x = 1 + i * 8;
        let apex = 19 + (i - 2);
        let (top, edge) = if i % 2 == 0 {
            (cloth, fold)
        } else {
            (Mango, Bronze)
        };
        c.poly(&[(apex - 1, 3), (apex + 2, 3), (x + 8, 11), (x, 11)], top);
        c.rect(x, 11, x + 7, 12, edge);
        c.line((x + 1, 13), (x + 6, 13), edge);
        c.line(
            (apex, 4),
            (x + 1, 10),
            if i % 2 == 0 { fold } else { Lemon },
        );
    }
    c.line((8, 13), (8, 15), Coffee);
    c.oval(7, 15, 9, 17, Lemon);
    c.put(8, 15, Milk);
}
