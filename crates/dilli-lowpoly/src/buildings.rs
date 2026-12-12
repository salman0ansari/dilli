//! Street-level details use actual projecting ledges, railings and awnings.
//! Paint and glazing sit on the wall planes rather than extruded bricks.

use crate::geometry::{Builder, P};
use crate::paint::*;

mod bazaar;
pub(crate) use bazaar::{market, print_shop, workshop};

#[derive(Clone, Copy)]
enum Wall {
    Front,
    Right,
    Back,
    Left,
}

fn panel(b: &mut Builder, wall: Wall, [x, y, z]: P, w: f32, h: f32, color: Paint) {
    let rotate = |[u, v, d]: P| match wall {
        Wall::Front => [u, v, d],
        Wall::Right => [d, v, -u],
        Wall::Back => [-u, v, -d],
        Wall::Left => [-d, v, u],
    };
    b.face(
        [[x, y, z], [x + w, y, z], [x + w, y + h, z], [x, y + h, z]].map(rotate),
        color,
    );
}

fn window(b: &mut Builder, wall: Wall, x: f32, y: f32, bright: bool) {
    let z = match wall {
        Wall::Front | Wall::Back => 34.,
        Wall::Right | Wall::Left => 42.,
    };
    panel(b, wall, [x - 8., y, z + 0.25], 16., 14., INK);
    panel(
        b,
        wall,
        [x - 6.8, y + 1., z + 0.45],
        13.6,
        11.8,
        if bright { MANGO } else { OCEAN },
    );
    panel(
        b,
        wall,
        [x - 6.8, y + 8., z + 0.6],
        13.6,
        4.8,
        if bright { LEMON } else { SKY },
    );
    for u in [-4., 0., 4.] {
        panel(b, wall, [x + u - 0.35, y + 0.5, z + 0.8], 0.7, 13., INK);
    }
    panel(b, wall, [x - 7., y + 6., z + 0.9], 14., 0.7, INK);
    panel(b, wall, [x - 9., y - 1., z + 0.5], 18., 1.2, CHALK);
    panel(b, wall, [x - 9., y + 14., z + 0.5], 18., 1.4, SAND);
}

fn tank(b: &mut Builder, x: f32, y: f32, z: f32) {
    b.block([x - 10., y, z - 10.], [x + 10., y + 2., z + 10.], SLATE);
    b.drum([x, y + 2., z], 8.5, 8.5, 13., INK);
    for h in [4., 10.] {
        b.drum([x, y + h, z], 8.95, 8.95, 0.8, SLATE);
    }
    b.drum([x, y + 15., z], 8.55, 6.3, 1.6, SLATE);
    b.drum([x, y + 16.6, z], 4., 4., 1., INK);
    b.rod([x + 8.6, y + 5., z], [x + 12., y + 5., z], 1., CHALK);
    b.rod([x + 12., y + 5., z], [x + 12., y + 0.5, z], 1., CHALK);
}

fn parapet(b: &mut Builder, y: f32, paint: Paint) {
    b.block([-44., y, -36.], [44., y + 2., 37.], CHALK);
    for z in [-34., 32.] {
        b.block([-43., y + 2., z], [43., y + 6., z + 2.], paint);
    }
    for x in [-43., 41.] {
        b.block([x, y + 2., -32.], [x + 2., y + 6., 32.], paint);
    }
}

fn entry(b: &mut Builder, paint: Paint) {
    b.front([-12., 2., 34.35], 24., 25., COFFEE);
    b.front([-10.5, 2., 34.65], 21., 23., paint);
    for x in [-9., 1.] {
        b.front([x, 5., 34.95], 8., 6., TEAL);
        b.front([x, 13., 34.95], 8., 7., TEAL);
        b.front([x, 21., 34.95], 8., 2.5, INK);
    }
    b.front([-0.4, 2., 35.1], 0.8, 23., INK);
    b.block([-1.5, 11.7, 35.1], [1.5, 12.7, 36.], MANGO);
    b.block([-14., 0., 34.], [14., 1.3, 43.], SAND);
    b.block([-13., 1.3, 34.], [13., 2.5, 39.5], CHALK);
    b.block([-14., 26., 33.9], [14., 27.5, 39.], OAT);
}

pub(crate) fn home(b: &mut Builder, v: usize) {
    let (wall, gate) = [(OAT, JADE), (PEACH, DENIM), (MINT, TERRA), (SAND, RED)][v];
    b.block([-42., 0., -34.], [42., 65., 34.], wall);
    b.block([-42.4, 0., -34.2], [42.4, 3.8, 34.2], BARK);
    b.block([-43., 31., -35.], [43., 34., 43.], SAND);
    b.block([-43.5, 33.6, -35.5], [43.5, 34.5, 43.5], CHALK);
    for x in [-40., 38.] {
        b.block([x, 3., 34.], [x + 2., 31., 36.], CREAM);
    }
    entry(b, gate);
    for x in [-26., 26.] {
        for y in [10., 42.] {
            window(b, Wall::Front, x, y, x > 0. && v & 1 == 0);
            b.block([x - 9.5, y + 14., 34.], [x + 9.5, y + 15.4, 39.], CHALK);
        }
    }
    for wall in [Wall::Left, Wall::Right, Wall::Back] {
        for x in [-17., 17.] {
            for y in [10., 43.] {
                window(b, wall, x, y, x < 0. && v & 1 == 1 && y > 40.);
            }
        }
    }
    b.front([-9., 34.5, 34.35], 18., 24., INK);
    b.front([-8., 35., 34.55], 10., 22.5, gate);
    b.front([3., 35., 34.55], 4., 22.5, BARK);
    // Projecting balcony with iron pickets and a towel over its rail.
    for i in 0..=12 {
        let x = -39. + 6.5 * i as f32;
        b.block([x - 0.35, 34.5, 42.], [x + 0.35, 44., 42.7], SLATE);
    }
    b.block([-40., 43.7, 41.7], [40., 44.6, 43.], INK);
    b.block([-40., 37.7, 41.7], [40., 38.4, 43.], INK);
    let cloth = if v & 1 == 0 { -27. } else { 16. };
    b.block([cloth, 36., 42.9], [cloth + 10., 45., 43.6], RED);
    b.front([cloth, 37.5, 43.75], 10., 0.8, CREAM);
    b.block([42., 7., -4.], [46., 14., 7.], CHALK);
    panel(b, Wall::Right, [-5.5, 8., 46.2], 8., 5., SLATE);
    for y in [9., 11.] {
        panel(b, Wall::Right, [-5., y, 46.4], 7., 0.6, ASH);
    }
    b.block([42.3, 2., 26.], [43.7, 67., 27.4], STEEL);
    parapet(b, 65., wall);
    let tx = if v & 1 == 0 { -23. } else { 19. };
    tank(b, tx, 67., -16.);
    b.block([-tx - 12., 67., -28.], [-tx + 12., 79., -7.], wall);
    b.block([-tx - 13., 79., -29.], [-tx + 13., 80.6, -6.], CHALK);
    b.front([-tx - 7., 67., -6.8], 8., 10., BARK);
    for x in [-32., 32.] {
        b.rod([x, 67., 16.], [x, 84., 16.], 0.7, BARK);
    }
    b.rod([-32., 82., 16.], [32., 82., 16.], 0.45, INK);
    for i in 0..4 {
        let x = -26. + 14. * i as f32;
        let color = [MILK, FUCHSIA, JADE, MANGO][(i + v) % 4];
        b.block(
            [x, 71. + (i % 3) as f32, 15.7],
            [x + 10., 82.2, 16.3],
            color,
        );
    }
}

fn awning(b: &mut Builder, paint: Paint) {
    for i in 0..10 {
        let x = -38. + 7.6 * i as f32;
        let c = if i % 2 == 0 { paint } else { MILK };
        b.face(
            [
                [x, 24., 46.],
                [x + 7.6, 24., 46.],
                [x + 7.6, 30., 34.],
                [x, 30., 34.],
            ],
            c,
        );
        b.face(
            [
                [x, 29.65, 34.],
                [x + 7.6, 29.65, 34.],
                [x + 7.6, 23.65, 46.],
                [x, 23.65, 46.],
            ],
            c,
        );
        b.block([x, 21.7, 45.5], [x + 7.6, 24., 46.2], c);
    }
    for x in [-37., 37.] {
        b.rod([x, 17., 34.], [x, 23.8, 45.7], 0.65, SLATE);
    }
}

pub(crate) fn shop(b: &mut Builder, v: usize) {
    let paint = [JADE, RED, DENIM, MANGO][v];
    b.block([-42., 0., -34.], [42., 35., 34.], BRICK);
    b.front([-37., 0.7, 34.3], 74., 28., INK);
    b.front([-36., 1., 34.5], 72., 24., COFFEE);
    for x in [-33., -20., 7., 20.] {
        b.front([x, 4., 34.7], 12., 18., INK);
        for row in 0..4 {
            let y = 5. + 4. * row as f32;
            b.front([x, y, 35.], 12., 0.8, SAND);
            for i in 0..3 {
                let tone = [RED, MANGO, MINT, CHALK, CORAL][(i + row + v) % 5];
                b.front([x + 1. + 3.7 * i as f32, y + 0.9, 35.2], 2.7, 2.5, tone);
            }
        }
    }
    b.front([-6., 1., 34.9], 11., 20., TEAL);
    b.front([-4.5, 10., 35.1], 8., 9., SKY);
    b.block([-35., 0., 35.], [-9., 10., 41.], BARK);
    b.block([-36., 9.8, 34.9], [-8., 11., 42.], OAT);
    for x in [-31., -26., -21.] {
        b.drum([x, 11., 38.], 1.7, 1.7, 3.5, ICE);
        b.drum([x, 14.5, 38.], 1.7, 1.7, 0.6, RED);
    }
    for x in [12., 22., 32.] {
        b.drum([x, 0., 40.], 3.5, 4.1, 8., SAND);
        b.drum([x, 8., 40.], 4.2, 2., 1.9, CREAM);
    }
    awning(b, paint);
    for wall in [Wall::Right, Wall::Left, Wall::Back] {
        window(b, wall, -17., 11., false);
        let d = if matches!(wall, Wall::Back) {
            34.4
        } else {
            42.4
        };
        panel(b, wall, [0., 1., d], 26., 24., SLATE);
        for i in 0..9 {
            panel(
                b,
                wall,
                [0.6, 2.5 + i as f32 * 2.4, d + 0.18],
                24.8,
                0.7,
                ASH,
            );
        }
        panel(b, wall, [-1., 25., d], 28., 1.8, SAND);
        panel(b, wall, [11., 1.3, d + 0.3], 4., 2., INK);
    }
    b.block([-40., 30., 34.], [40., 35., 35.5], paint);
    b.front([-34., 32., 35.8], 68., 1., CREAM);
    parapet(b, 35., OAT);
    b.block([-32., 37., -29.], [31., 55., 12.], OAT);
    b.block([-34., 55., -31.], [33., 57., 14.], CHALK);
    for x in [-24., 9.] {
        b.front([x, 41., 12.3], 14., 10., NAVY);
        b.front([x + 1., 42., 12.5], 12., 7., SKY);
        b.front([x + 6., 42., 12.7], 1., 7., INK);
    }
    tank(b, if v & 1 == 0 { 15. } else { -15. }, 57., -8.);
}

pub(crate) fn metro(b: &mut Builder, v: usize) {
    let line = [RED, DENIM, MANGO, JADE][v];
    b.block([-41., 0., -36.], [41., 7., 23.], ASH);
    for i in 0..7 {
        let y = i as f32;
        b.block([-32., y, 23.], [32., y + 1., 45. - 3. * y], STEEL);
    }
    b.block([-39., 7., -34.], [39., 37., -6.], OCEAN);
    for x in [-30., -10., 10.] {
        b.front([x, 8., -5.7], 19., 24., NAVY);
        b.front([x + 1., 9., -5.4], 17., 20., SKY);
        b.front([x + 9., 9., -5.1], 1., 20., STEEL);
        b.front([x + 1., 18., -5.], 17., 1., MILK);
    }
    for x in [-38., 35.] {
        b.block([x, 7., -6.], [x + 3., 40., 20.], CHALK);
        b.block([x, 0., 22.], [x + 3., 10., 43.], ASH);
        b.rod([x + 1.5, 14., 45.], [x + 1.5, 21., 22.], 1., INK);
        for z in [23., 43.] {
            b.rod(
                [x + 1.5, 9., z],
                [x + 1.5, if z == 23. { 20.8 } else { 14.4 }, z],
                0.8,
                SLATE,
            );
        }
    }
    b.block([-43., 34., -38.], [43., 39., 28.], STEEL);
    b.block([-43.2, 36., -38.2], [43.2, 38., 28.2], line);
    // Faceted glazed barrel vault.
    let arch = [
        (-40., 39.),
        (-34., 48.),
        (-20., 54.),
        (0., 56.),
        (20., 54.),
        (34., 48.),
        (40., 39.),
    ];
    b.face(arch.map(|(x, y)| [x, y, -33.]), OCEAN);
    let mut fan = arch.map(|(x, y)| [x, y, 21.]);
    fan.reverse();
    b.face(fan, OCEAN);
    for i in 0..6 {
        let (x, y) = arch[i];
        let (u, w) = arch[i + 1];
        b.face(
            [[x, y, 21.], [u, w, 21.], [u, w, -33.], [x, y, -33.]],
            if i % 2 == 0 { SKY } else { DENIM },
        );
        for z in [-33., -15., 3., 21.] {
            b.rod([x, y, z], [u, w, z], 1.8, ICE);
        }
    }
    for (x, y) in arch[1..6].iter().copied() {
        b.rod([x, 39., 21.25], [x, y, 21.25], 0.8, STEEL);
        b.rod([x, 39., -33.25], [x, y, -33.25], 0.8, STEEL);
    }
    for wall in [Wall::Right, Wall::Left] {
        for i in 0..3 {
            let u = if matches!(wall, Wall::Right) {
                8.
            } else {
                -32.
            } + i as f32 * 8.;
            panel(b, wall, [u, 12., 39.2], 6.8, 18., SKY);
            panel(b, wall, [u, 20., 39.4], 6.8, 1.5, line);
        }
    }
    for i in 0..6 {
        let u = -35. + 12. * i as f32;
        panel(b, Wall::Back, [u, 13., 34.2], 10., 16., SKY);
        panel(b, Wall::Back, [u, 20., 34.35], 10., 1.5, line);
    }
    for x in [-20., 0., 20.] {
        b.block([x - 1.7, 7., 5.], [x + 1.7, 17., 13.], ASH);
        b.block([x - 1.8, 17., 4.9], [x + 1.8, 18., 13.1], SLATE);
        b.front([x - 1., 15., 13.2], 2., 1., LIME);
    }
    b.block([-39., 0., 36.], [-36., 39., 39.], SLATE);
    b.block([-46., 29., 38.], [-29., 46., 40.], line);
    b.front([-43., 32., 40.2], 11., 12., MILK);
    b.front([-42., 37., 40.4], 9., 5., NAVY);
    b.front([-38., 37., 40.6], 1., 5., MILK);
    for x in [-42., -35.] {
        b.front([x, 33., 40.5], 2., 2., INK);
    }
}
