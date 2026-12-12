use super::*;

pub(crate) fn tree(c: &mut Canvas, v: usize) {
    c.oval(8, 55, 40, 63, Shadow);
    // Branch forks are drawn before the crown, so the gaps carry real depth.
    c.poly(
        &[(20, 31), (29, 32), (27, 54), (33, 60), (16, 60), (21, 52)],
        Coffee,
    );
    c.poly(&[(20, 28), (26, 34), (24, 54), (18, 58), (21, 51)], Bark);
    c.poly(&[(9, 28), (20, 36), (23, 41), (18, 40), (12, 35)], Coffee);
    c.poly(&[(24, 39), (39, 26), (35, 36), (25, 46)], Coffee);
    c.trace(&[(12, 32), (17, 36), (22, 38), (22, 50), (20, 56)], Terra);
    c.trace(&[(26, 42), (33, 36), (37, 31)], Clay);
    c.trace(&[(24, 50), (24, 55), (22, 59)], Clay);
    c.trace(&[(27, 52), (28, 57), (33, 60)], Bark);
    // The whitewashed trunk and low terracotta band are easy to spot at 1×.
    c.rect(20, 47, 27, 54, Khaki);
    c.rect(20, 47, 24, 54, Chalk);
    c.rect(20, 52, 27, 54, Bark);
    c.rect(20, 52, 24, 54, Terra);
    c.put(25, 47, Chalk);
    c.put(20, 50, Sand);

    let tones = [
        [Pine, Leaf, Moss, Lime],
        [Leaf, Moss, Lime, Pear],
        [Pine, Leaf, Moss, Mango],
        [Fir, Pine, Leaf, Moss],
    ][v];
    for (i, (x, y, r)) in [
        (10, 29, 8),
        (36, 28, 9),
        (24, 27, 10),
        (8, 20, 7),
        (38, 19, 7),
        (14, 14, 9),
        (30, 13, 10),
        (22, 11, 10),
        (28, 24, 9),
        (15, 24, 9),
        (23, 19, 8),
    ]
    .into_iter()
    .enumerate()
    {
        let salt = v as i32 * 7 + i as i32 * 13;
        let (dx, dy) = ((salt % 3) - 1, (salt * 7 % 4) - 1);
        lobe(c, x + dx, y + dy, r, tones, salt);
    }
    if v == 1 || v == 2 {
        for (x, y) in [
            (5, 23),
            (11, 14),
            (20, 7),
            (28, 11),
            (37, 17),
            (25, 23),
            (13, 26),
            (32, 29),
        ] {
            let (dark, light) = if v == 1 { (Mango, Lemon) } else { (Red, Coral) };
            c.rect(x, y, x + 2, y + 2, dark);
            c.line((x - 1, y), (x + 1, y - 1), light);
            c.put(x + 4, y + 2, light);
            c.put(x + 1, y + 4, dark);
        }
    }
    if v >= 2 {
        c.flip();
    }
}

fn lobe(c: &mut Canvas, x: i32, y: i32, r: i32, [dark, mid, sun, tip]: [Color; 4], seed: i32) {
    c.oval(x - r, y - r + 2, x + r, y + r, dark);
    c.oval(x - r, y - r, x + r - 2, y + r - 4, mid);
    c.oval(x - r + 1, y - r, x + r - 4, y, sun);
    // Dented edges and clustered highlights, rather than a uniform noise fill.
    for i in 0..12 {
        let u = x + (i * 7 + seed).rem_euclid(2 * r - 2) - r + 1;
        let v = y + (i * 11 + seed * 3).rem_euclid(2 * r - 3) - r + 1;
        if (u - x).pow(2) + (v - y).pow(2) < (r - 1).pow(2) {
            let color = if v < y - 2 {
                tip
            } else if v < y + 2 {
                sun
            } else {
                mid
            };
            c.rect(u, v, u + 2, v + 1, color);
            c.put(u - 1, v + 1, color);
        }
    }
    c.line((x - 3, y - r), (x - 1, y - r), tip);
    c.line((x + 1, y - r + 2), (x + 2, y - r + 2), tip);
}
