use crate::geometry::{Builder, P, RING, add};
use crate::paint::*;

fn crown(b: &mut Builder, center: P, [w, h, d]: P, color: Paint) {
    let ring = |y: f32, r: f32| RING.map(|[x, z]| add(center, [w * r * x, h * y, d * r * z]));
    let bottom = add(center, [0., -h, 0.]);
    let top = add(center, [0., h, 0.]);
    let a = ring(-0.48, 0.85);
    let c = ring(0.28, 1.);
    for i in 0..8 {
        let j = (i + 1) % 8;
        b.face([bottom, a[i], a[j]], color);
        b.face([a[i], c[i], c[j], a[j]], color);
        b.face([top, c[j], c[i]], color);
    }
}

pub(crate) fn tree(b: &mut Builder, v: usize) {
    let h = if v & 1 == 0 { 0. } else { 4. };
    b.drum([0., 0., 0.], 4.3, 2., 35. + h, BARK);
    b.drum([0., 2., 0.], 4.4, 4., 4., TERRA);
    b.drum([0., 6., 0.], 4., 3.65, 6., CHALK);
    let colors = [
        [LEAF, MOSS, LIME],
        [MOSS, LIME, MOSS],
        [LEAF, MOSS, LEAF],
        [TEAL, LEAF, MOSS],
    ][v];
    for (i, (x, z)) in [(-10., 3.), (9., 6.), (4., -9.), (-6., -7.)]
        .into_iter()
        .enumerate()
    {
        let y = 34. + h + 2. * i as f32;
        b.rod([0., 21. + h, 0.], [x, y, z], 2.5, BARK);
        crown(b, [x, y + 5., z], [11., 12., 10.], colors[i % 3]);
    }
    crown(b, [0., 51. + h, 0.], [15., 13., 14.], colors[1]);
    if v == 1 || v == 2 {
        for (x, y, z) in [
            (-7., 56., 9.),
            (-15., 42., 11.),
            (11., 46., 13.),
            (3., 60., 6.),
            (13., 45., -11.),
        ] {
            crown(
                b,
                [x, y + h, z],
                [3.4, 2.6, 3.5],
                if v == 1 { MANGO } else { CORAL },
            );
        }
    }
}

pub(crate) fn lamp(b: &mut Builder, v: usize) {
    let s = if v >= 2 { -1. } else { 1. };
    b.drum([0., 0., 0.], 2.6, 1.8, 7., ASH);
    b.drum([0., 6., 0.], 1.15, 0.58, 43., STEEL);
    b.rod([0., 48.8, 0.], [s * 5., 54., 0.], 1.25, STEEL);
    b.rod([s * 5., 54., 0.], [s * 12., 54., 0.], 1., STEEL);
    b.rod([0., 43., 0.], [s * 7., 54., 0.], 0.55, SLATE);
    b.block(
        [s * 12. - 3.5, 52.4, -1.8],
        [s * 12. + 3.5, 54., 1.8],
        SLATE,
    );
    b.block(
        [s * 12. - 3., 51.8, -1.45],
        [s * 12. + 3., 52.45, 1.45],
        if v & 1 == 0 { LEMON } else { MILK },
    );
    b.block([-1.6, 13., 0.6], [1.6, 18., 2.], ASH);
    b.front([-1.1, 15., 2.2], 2.2, 1.5, RED);
}

fn wheel(b: &mut Builder, center: P, r: f32, width: f32) {
    let ring = |z| RING.map(|[x, y]| add(center, [x * r, y * r, z]));
    let mut rear = ring(-width * 0.5);
    let front = ring(width * 0.5);
    for i in 0..8 {
        let j = (i + 1) % 8;
        b.face([rear[i], rear[j], front[j], front[i]], INK);
    }
    rear.reverse();
    b.face(rear, INK);
    b.face(front, INK);
    for s in [-1., 1.] {
        let mut hub =
            RING.map(|[x, y]| add(center, [x * r * 0.6, y * r * 0.6, s * (width * 0.5 + 0.12)]));
        if s < 0. {
            hub.reverse();
        }
        b.face(hub, STEEL);
    }
}

pub(crate) fn chai(b: &mut Builder, v: usize) {
    let paint = [JADE, RED, DENIM, MANGO][v];
    for x in [-10.5, 10.5] {
        for z in [-6.5, 6.5] {
            wheel(b, [x, 3.4, z], 3.4, 1.5);
        }
    }
    b.block([-14., 4., -6.], [14., 11., 6.], paint);
    b.block([-15., 10.8, -7.], [15., 12., 7.], OAT);
    for z in [-5., 5.] {
        b.rod([14., 10., z], [20., 10., z], 0.9, BARK);
    }
    for x in [-12., -4., 4., 12.] {
        b.front([x, 4.5, 6.2], 0.7, 6., TEAL);
    }
    b.drum([-9., 12., 0.], 3., 2.6, 6., STEEL);
    b.drum([-9., 18., 0.], 2.9, 1., 1., ASH);
    b.drum([7., 12., 0.], 3.5, 3.5, 1., INK);
    b.drum([7., 13., 0.], 2.5, 3., 2., ASH);
    b.drum([7., 15., 0.], 3., 1.8, 2.5, STEEL);
    b.drum([7., 17.5, 0.], 1.8, 0.5, 0.7, INK);
    b.rod([4.7, 14., 0.], [1.9, 16.8, 0.], 1.1, STEEL);
    for x in [-4., -1.2, 1.6] {
        b.drum([x, 12., 4.], 0.8, 1.1, 2., TERRA);
    }
    b.drum([0., 12., -3.], 0.55, 0.5, 19., BARK);
    let canopy = RING.map(|[x, z]| [18. * x, 25., 16. * z - 2.]);
    let tip = [0., 31., -2.];
    for i in 0..8 {
        let j = (i + 1) % 8;
        let tone = if i % 2 == 0 {
            [RED, JADE, CORAL, DENIM][v]
        } else {
            MANGO
        };
        b.face([tip, canopy[j], canopy[i]], tone);
        b.face(
            [tip, canopy[i], canopy[j]].map(|p| add(p, [0., -0.3, 0.])),
            tone,
        );
        b.face(
            [
                canopy[i],
                canopy[j],
                add(canopy[j], [0., -1.5, 0.]),
                add(canopy[i], [0., -1.5, 0.]),
            ],
            tone,
        );
    }
    b.drum([0., 31., -2.], 0.75, 0.75, 0.8, MANGO);
}

pub(crate) fn player(b: &mut Builder, frame: usize, outfit: usize) {
    let paint = [JADE, RED, MANGO, DENIM][outfit];
    let step = [0., 1.8, 0., -1.8][frame];
    let bob = if frame & 1 == 0 { 0. } else { 0.35 };
    for s in [-1., 1.] {
        let x = s * 1.25;
        let z = s * step;
        b.rod([x, 1.1, z], [x, 8. + bob, 0.], 1.85, NAVY);
        b.block([x - 1., 0., z - 1.], [x + 1., 1.4, z + 2.], MILK);
        b.rod(
            [s * 3.2, 13. + bob, 0.],
            [s * 3.5, 8.8 + bob, -z],
            1.6,
            paint,
        );
        b.block(
            [s * 3.4 - 0.77, 7.4 + bob, -z - 0.75],
            [s * 3.4 + 0.77, 9. + bob, -z + 0.75],
            PEACH,
        );
    }
    b.block([-2.7, 7.5 + bob, -1.65], [2.7, 14. + bob, 1.65], paint);
    b.block([-1.3, 14. + bob, -1.1], [1.3, 15.2 + bob, 1.1], TERRA);
    b.block([-2.65, 14.8 + bob, -2.4], [2.65, 20.5 + bob, 2.5], PEACH);
    b.block([-2.9, 19. + bob, -2.65], [2.9, 21.3 + bob, 2.8], INK);
    b.block([-2.85, 16.4 + bob, -2.7], [2.85, 20. + bob, -1.55], INK);
    b.block([-2.5, 21. + bob, -1.7], [1.8, 22. + bob, 2.25], INK);
    for x in [-1.35, 1.35] {
        b.front([x - 0.25, 16.9 + bob, 2.58], 0.5, 0.85, INK);
    }
    b.rod([2.3, 14. + bob, 1.85], [-2.2, 8.6 + bob, 1.85], 0.68, MANGO);
    b.rod(
        [2.3, 14. + bob, -1.85],
        [-2.2, 8.6 + bob, -1.85],
        0.68,
        MANGO,
    );
    b.block([-3., 7.7 + bob, 1.7], [0.4, 10.65 + bob, 3.], TERRA);
    b.block([-3.1, 9.1 + bob, 2.8], [0.45, 10.7 + bob, 3.15], MANGO);
}

pub(crate) fn cycle(b: &mut Builder, v: usize) {
    let paint = [JADE, RED, MANGO, DENIM][v];
    for x in [-7., 7.] {
        wheel(b, [x, 4.5, 0.], 4.5, 0.65);
    }
    for (a, c) in [
        ([-7., 4.5, 0.], [-3., 11., 0.]),
        ([-3., 11., 0.], [0., 4., 0.]),
        ([0., 4., 0.], [-7., 4.5, 0.]),
        ([-3., 11., 0.], [4.5, 11., 0.]),
        ([4.5, 11., 0.], [0., 4., 0.]),
        ([7., 4.5, 0.], [4., 13., 0.]),
    ] {
        b.rod(a, c, 0.53, paint);
    }
    b.block([-5.5, 11., -0.9], [-2., 11.85, 0.9], COFFEE);
    b.rod([4., 13., -3.], [4., 13., 3.], 0.5, SLATE);
}

pub(crate) fn rickshaw(b: &mut Builder, v: usize) {
    let paint = [JADE, RED, DENIM, MOSS][v];
    wheel(b, [13., 3.5, 0.], 3.5, 2.);
    for z in [-6., 6.] {
        wheel(b, [-10., 3.5, z], 3.5, 1.8);
        for x in [-15., -5., 7.] {
            b.rod([x, 7., z], [x, 19., z], 0.6, STEEL);
        }
    }
    b.block([-16., 5., -5.4], [11., 7., 5.4], paint);
    b.block([-16., 7., -6.], [-14., 19., 6.], paint);
    b.block([-14., 7., -5.5], [-8., 11., 5.5], COFFEE);
    b.block([-5., 7., -5.5], [-2., 16., 5.5], paint);
    b.block([-2., 7., -5.5], [2., 10., 5.5], INK);
    b.block([8., 7., -5.5], [13., 12., 5.5], paint);
    b.block([-17., 19., -7.], [10., 20.8, 7.], MANGO);
    b.block([-15., 20.8, -6.], [8., 21.5, 6.], MANGO);
    b.face(
        [
            [13., 12., 5.5],
            [13., 12., -5.5],
            [9., 19., -5.5],
            [9., 19., 5.5],
        ],
        SKY,
    );
}
