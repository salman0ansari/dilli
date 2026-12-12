use super::*;

pub(crate) fn metro(c: &mut Canvas, v: usize) {
    let [line, shade] = [[Red, Brick], [Denim, Ocean], [Mango, Bronze], [Jade, Teal]][v];
    footprint(c);
    block(c, (7, 63), 48, 34, 3, [Slate, Smoke, Night]);
    // A sheltered bank of ticket gates, set back from the station stairs.
    block(c, (17, 42), 40, 22, 21, [Night, Navy, Smoke]);
    let mut gate = Canvas::new(40, 22);
    gate.rect(0, 1, 39, 5, Night);
    for x in [3, 15, 27] {
        gate.rect(x, 6, x + 9, 20, Ocean);
        gate.rect(x + 1, 7, x + 8, 15, Sky);
        gate.line((x + 2, 7), (x + 1, 10), Ice);
        gate.line((x + 4, 7), (x + 2, 13), Ice);
        gate.rect(x + 5, 10, x + 5, 19, Navy);
        gate.rect(x, 13, x + 9, 14, Milk);
        gate.rect(x + 1, 3, x + 3, 3, Mint);
    }
    c.wall(&gate, 17, 42, false);
    for (x, y) in [(9, 37), (42, 53), (75, 45)] {
        block(c, (x, y), 6, 5, 25, [Smoke, Silver, Slate]);
        block(c, (x - 1, y + 23), 8, 6, 3, [Ash, Ash, Smoke]);
        block(c, (x - 1, y), 8, 6, 4, [Smoke, Ash, Smoke]);
    }
    block(c, (2, 32), 56, 34, 7, [Ash, Chalk, Ash]);
    c.trace(&[(2, 34), (58, 62), (92, 45)], Milk);
    c.trace(&[(2, 38), (58, 66), (92, 49)], Slate);
    c.line((2, 39), (58, 67), Smoke);
    // The raised train silhouette is the metro landmark, not a copied logo.
    carriage(c, line, shade);
    stairs(c);
    sign(c, line);
}

fn carriage(c: &mut Canvas, line: Color, shade: Color) {
    block(c, (5, 14), 54, 20, 15, [Chalk, Silver, Ash]);
    let mut side = Canvas::new(54, 17);
    side.rect(0, 0, 53, 16, Chalk);
    side.rect(0, 0, 53, 1, Milk);
    side.rect(0, 3, 53, 9, Navy);
    side.rect(0, 11, 53, 12, line);
    side.line((0, 15), (53, 15), Ash);
    side.line((0, 16), (53, 16), Smoke);
    for x in [2, 11, 23, 32, 44] {
        side.rect(x, 4, x + 7, 8, Ocean);
        side.rect(x + 1, 4, x + 6, 6, Denim);
        side.line((x + 3, 4), (x + 1, 7), Sky);
        if x == 11 || x == 32 {
            for p in [x - 1, x + 4, x + 8] {
                side.line((p, 2), (p, 14), Slate);
            }
        }
    }
    c.wall(&side, 5, 14, false);
    let mut front = Canvas::new(21, 17);
    front.rect(0, 0, 20, 16, Ash);
    front.rect(1, 1, 19, 13, Silver);
    front.rect(2, 2, 18, 10, Navy);
    front.rect(3, 3, 17, 8, Ocean);
    front.line((7, 3), (4, 7), Sky);
    front.line((10, 3), (7, 7), Denim);
    front.line((10, 3), (10, 9), Navy);
    front.rect(0, 11, 20, 12, shade);
    for x in [3, 15] {
        front.rect(x, 12, x + 2, 13, Lemon);
        front.line((x, 12), (x + 2, 12), Milk);
    }
    front.rect(0, 15, 20, 16, Smoke);
    front.rect(8, 14, 12, 16, Night);
    c.wall(&front, 59, 41, true);
    c.trace(&[(5, 14), (25, 4), (79, 31)], Silver);
    for (x, y) in [(18, 12), (38, 22), (58, 32)] {
        block(c, (x, y), 10, 7, 2, [Silver, Ash, Slate]);
        for i in [2, 5, 8] {
            c.line((x + i, y + i / 2), (x + i + 5, y + i / 2 - 2), Ash);
        }
    }
}

fn stairs(c: &mut Canvas) {
    c.poly(&[(40, 81), (76, 45), (91, 52), (55, 88)], Slate);
    c.poly(&[(55, 88), (91, 52), (91, 72), (55, 91)], Smoke);
    for i in 0..9 {
        let (x, y) = (72 - i * 4, 49 + i * 4);
        block(c, (x, y), 14, 4, 2, [Silver, Slate, Smoke]);
        c.line((x, y), (x + 14, y + 7), Chalk);
    }
    block(c, (37, 83), 16, 4, 2, [Chalk, Ash, Slate]);
    for (x, y) in [(40, 81), (55, 88)] {
        for i in [0, 9, 18, 27, 36] {
            c.line((x + i, y - i), (x + i, y - i - 5), Navy);
        }
        c.line((x, y - 5), (x + 36, y - 41), Navy);
        c.line((x, y - 6), (x + 36, y - 42), Ice);
    }
}

fn sign(c: &mut Canvas, line: Color) {
    c.rect(11, 44, 13, 71, Smoke);
    c.line((11, 44), (11, 71), Chalk);
    c.rect(9, 70, 15, 72, Slate);
    c.rect(9, 70, 15, 70, Silver);
    c.rect(4, 33, 20, 47, Navy);
    c.rect(5, 34, 19, 46, line);
    c.rect(8, 35, 16, 43, Milk);
    c.rect(9, 36, 15, 39, Navy);
    c.line((12, 36), (12, 39), Milk);
    c.put(9, 41, Navy);
    c.put(15, 41, Navy);
    c.line((10, 43), (8, 45), Milk);
    c.line((14, 43), (16, 45), Milk);
}
