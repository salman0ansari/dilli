//! The market and the industrial / dye-house landmarks of Rangrez Bagh.

use super::*;

pub(crate) fn print_shop(b: &mut Builder, v: usize) {
    let trim = [JADE, DENIM, RED, TERRA][v];
    b.block([-42., 0., -34.], [42., 35., 34.], BRICK);
    b.block([-42.8, 0., -34.8], [42.8, 2., 34.8], BARK);
    b.block([-43., 33., -35.], [43., 35., 35.], trim);
    for wall in [Wall::Left, Wall::Right, Wall::Back] {
        for x in [-20., 0., 20.] {
            window(b, wall, x, 13., false);
        }
    }
    // Three steep glazed bays above low brickwork.
    for i in 0..3 {
        let x = -42. + 28. * i as f32;
        let a = [x, 35., 35.];
        let m = [x + 20., 52., 35.];
        let c = [x + 28., 35., 35.];
        b.face([a, c, m], trim);
        b.face([a, m, c].map(|[x, y, z]| [x, y, -z]), trim);
        for j in 0..7 {
            let z = 35. - 10. * j as f32;
            b.face(
                [
                    [x, 35., z],
                    [x + 20., 52., z],
                    [x + 20., 52., z - 10.],
                    [x, 35., z - 10.],
                ],
                if j % 2 == 0 { SKY } else { ICE },
            );
        }
        b.face([m, c, [x + 28., 35., -35.], [x + 20., 52., -35.]], OCEAN);
        b.rod([x + 20., 52., -35.], [x + 20., 52., 35.], 1.1, CHALK);
        b.rod(a, m, 1.3, STEEL);
        b.rod(m, c, 1.3, STEEL);
        for offset in [10., 14., 18.] {
            b.front([x + offset, 36., 35.2], 2.2, 6., NAVY);
        }
    }
    b.block([-34., 34., -28.], [-25., 63., -19.], BARK);
    b.block([-35., 62., -29.], [-24., 64., -18.], TERRA);
    b.block([-33., 63.8, -27.], [-26., 64.1, -20.], INK);

    b.front([-36., 1., 35.], 49., 28., INK);
    b.front([-34., 1., 35.3], 45., 25., SLATE);
    b.front([-33., 24., 35.5], 43., 1.5, MILK);
    b.block([-38., 28., 34.], [15., 30., 41.], trim);
    // Press, flywheel and ejected proof.
    b.block([-18., 0., 35.], [9., 15., 42.], TEAL);
    b.block([-15., 12., 36.], [7., 19., 42.5], trim);
    b.front([-12., 13., 42.8], 16., 4., INK);
    b.front([-10., 15., 43.], 12., 1., STEEL);
    b.face(
        [
            [-8., 10., 46.],
            [2., 10., 46.],
            [2., 14., 43.],
            [-8., 14., 43.],
        ],
        MILK,
    );
    b.front([-8., 7., 46.], 10., 3., MILK);
    let wheel = crate::geometry::RING.map(|[x, y]| [-15. + 5. * x, 7. + 5. * y, 42.6]);
    b.face(wheel, STEEL);
    b.front([-16., 6., 42.9], 2., 2., INK);
    for (x, h) in [(-33., 13.), (-28., 16.), (-23., 11.)] {
        b.drum([x, 0., 40.], 2.4, 2.4, h, CHALK);
        b.drum([x, h, 40.], 0.8, 0.8, 0.2, BARK);
    }
    // Colour dots and a hanging proof, not a business logo.
    b.block([18., 11., 34.], [38., 31., 36.], MILK);
    for (x, y, ink) in [
        (23.5, 25.5, SKY),
        (32.5, 25.5, FUCHSIA),
        (23.5, 16.5, MANGO),
        (32.5, 16.5, INK),
    ] {
        b.face(
            crate::geometry::RING.map(|[u, w]| [x + 3.5 * u, y + 3.5 * w, 36.25]),
            ink,
        );
    }
    for i in 0..3 {
        let h = i as f32 * 2.5;
        b.block([17., h, 35.], [36., h + 2., 43.], CHALK);
        b.block([16.8, h + 2., 34.8], [36.2, h + 2.5, 43.2], SAND);
    }
}

pub(crate) fn workshop(b: &mut Builder, v: usize) {
    let wall = [TERRA, SAND, PEACH, OAT][v];
    let dye = [FUCHSIA, JADE, MANGO, DENIM];
    b.block([-42., 0., -34.], [42., 35., 34.], wall);
    b.block([-42.7, 0., -34.4], [42.7, 2.6, 34.4], BARK);
    parapet(b, 35., wall);
    for side in [Wall::Left, Wall::Right, Wall::Back] {
        for x in [-17., 17.] {
            window(b, side, x, 12., x < 0.);
        }
    }
    for (i, x) in [-26., 0., 26.].into_iter().enumerate() {
        for (d, r, tone) in [(34.6, 11., CREAM), (34.8, 9., COFFEE), (35., 8., NAVY)] {
            let y = 19.;
            b.face(
                [
                    [x - r, 1., d],
                    [x + r, 1., d],
                    [x + r, y, d],
                    [x + 0.7 * r, y + 0.7 * r, d],
                    [x, y + r, d],
                    [x - 0.7 * r, y + 0.7 * r, d],
                    [x - r, y, d],
                ],
                tone,
            );
        }
        if i == 1 {
            b.front([x - 7., 1., 35.3], 14., 19., BARK);
            b.front([x - 0.5, 1., 35.6], 1., 19., COFFEE);
            b.front([x - 1.5, 10., 35.9], 3., 1., MANGO);
        } else {
            b.front([x - 7., 3., 35.2], 14., 17., dye[(v + i) % 4]);
            for y in [5., 7.] {
                b.front([x - 7., y, 35.4], 14., 0.7, CREAM);
            }
        }
    }
    b.block([-12., 0., 34.], [12., 1., 42.], CHALK);
    b.block([-34., 37., -27.], [-2., 51., -1.], wall);
    b.block([-35., 51., -28.], [-1., 53., 0.], OAT);
    b.front([-27., 37., -0.75], 11., 12., TEAL);
    b.drum([-12., 53., -15.], 2., 2., 6., ASH);
    b.drum([-12., 59., -15.], 4., 1., 2., SLATE);
    for x in [-34., 34.] {
        b.rod([x, 37., 15.], [x, 62., 15.], 1.2, BARK);
    }
    b.rod([-35., 61., 15.], [35., 61., 15.], 1., BARK);
    for i in 0..4 {
        let x = -31. + 16. * i as f32;
        let y = 39. + ((i + v) % 3) as f32;
        let tone = dye[(i + v) % 4];
        b.block([x, y, 14.7], [x + 13., 61.2, 15.4], tone);
        for dy in [1.5, 4.] {
            b.front([x, y + dy, 15.6], 13., 0.7, MILK);
            panel(b, Wall::Back, [-x - 13., y + dy, -14.5], 13., 0.7, MILK);
        }
        b.face(
            [
                [x + 6.5, 49., 15.6],
                [x + 10., 52.5, 15.6],
                [x + 6.5, 56., 15.6],
                [x + 3., 52.5, 15.6],
            ],
            CREAM,
        );
        b.front([x + 5.5, 51.5, 15.8], 2., 2., tone);
    }
    for (i, x) in [-33., -21., 27.].into_iter().enumerate() {
        b.drum([x, 0., 40.], 4.5, 5.6, 9., BARK);
        b.drum([x, 8.8, 40.], 5.9, 5.9, 1.1, SAND);
        b.drum([x, 9.9, 40.], 5., 5., 0.2, dye[(i + v) % 4]);
    }
}

pub(crate) fn market(b: &mut Builder, v: usize) {
    let (cloth, fold) = [(RED, CORAL), (MANGO, PEACH), (JADE, MINT), (DENIM, SKY)][v];
    b.block([-43., 0., -34.], [43., 2., 34.], SAND);
    for x in [-39., 0., 39.] {
        for z in [-30., 30.] {
            b.rod([x, 2., z], [x, 33., z], 1.9, BARK);
        }
        b.rod([x, 31., -31.], [x, 31., 31.], 1.55, BARK);
        b.rod([x, 31., 0.], [x, 48., 0.], 1.6, BARK);
    }
    for i in 0..10 {
        let x = -45. + 9. * i as f32;
        let c = if i % 2 == 0 { cloth } else { fold };
        b.face(
            [
                [x, 32., 36.],
                [x + 9., 32., 36.],
                [x + 9., 48., 0.],
                [x, 48., 0.],
            ],
            c,
        );
        b.face(
            [
                [x, 48., 0.],
                [x + 9., 48., 0.],
                [x + 9., 32., -36.],
                [x, 32., -36.],
            ],
            c,
        );
        for z in [-36., 35.] {
            b.block([x, 28., z], [x + 9., 32., z + 1.], c);
        }
    }
    b.rod([-45., 48., 0.], [45., 48., 0.], 1.2, CREAM);
    for x in [-39., 0., 39.] {
        b.rod([x, 48., 0.], [x, 58., 0.], 0.7, COFFEE);
        b.face(
            [[x, 52., 0.], [x + 9., 55., 0.], [x, 58., 0.]],
            if x == 0. { JADE } else { MANGO },
        );
    }
    for (row, z) in [24., -24.].into_iter().enumerate() {
        b.block([-37., 2., z - 7.], [37., 12., z + 7.], BARK);
        for y in [5., 9.] {
            b.block([-37.1, y, z - 7.2], [37.1, y + 1., z + 7.2], TERRA);
        }
        for i in 0..4 {
            let x = -34. + 18. * i as f32;
            b.block([x - 1., 12., z - 7.5], [x + 15., 14., z + 7.5], SAND);
            let fruit = [RED, MANGO, LIME, FUCHSIA][(v + i + row) % 4];
            for (dx, dy, dz) in [
                (2., 16., -3.),
                (7., 16., -3.),
                (12., 16., -3.),
                (2., 16., 3.),
                (7., 16., 3.),
                (12., 16., 3.),
                (5., 19., 0.),
                (10., 19., 0.),
            ] {
                produce(b, [x + dx, dy, z + dz], fruit);
            }
        }
    }
}

fn produce(b: &mut Builder, [x, y, z]: P, color: Paint) {
    let basket = [
        [x - 3., y, z],
        [x, y, z + 3.],
        [x + 3., y, z],
        [x, y, z - 3.],
    ];
    for i in 0..4 {
        let a = basket[i];
        let c = basket[(i + 1) % 4];
        b.face([a, c, [x, y + 2.8, z]], color);
        b.face([c, a, [x, y - 2.8, z]], color);
    }
}
