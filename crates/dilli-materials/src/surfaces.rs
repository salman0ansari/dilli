//! All distances describing relief, joints or abrasive wear are millimetres.
//! Pigment and surface roughness are separate from pigment-independent relief.

use crate::Surface;

mod arcade;
use crate::field::{Color, Field, hash, mix, ramp, random, rgb};

pub(crate) struct Sample {
    pub base: Color,
    pub roughness: f32,
    pub metallic: f32,
    pub height_mm: f32,
    pub ao: f32,
}

pub(crate) fn sample(surface: Surface, f: Field, crack: f32) -> Sample {
    match surface {
        Surface::Asphalt => asphalt(f, crack),
        Surface::Plaster => plaster(f, crack),
        Surface::Brick => brick(f),
        Surface::Shutter => shutter(f),
        Surface::Concrete => arcade::concrete(f),
        Surface::Pavers => arcade::pavers(f),
        Surface::Sandstone => arcade::sandstone(f),
        Surface::Timber => arcade::timber(f),
        Surface::Grass => arcade::grass(f),
    }
}

fn asphalt(f: Field, crack: f32) -> Sample {
    // Dark bitumen, angular pieces of stone and occasional lighter quartz.
    // Fractures interrupt both the aggregate and the worn binder.
    let warped = f.shifted(0.003 * f.fbm(61, 2), 0.002 * f.noise(179, 12));
    let patches = warped.fbm(4, 13);
    let worn = ramp(-0.65, 0.55, patches);
    let weather = f.fbm(18, 23);
    let (joint, tone) = warped.aggregate(184, 31);
    let grit = f.noise(441, 32);
    let fines = f.noise(727, 34);
    let aggregate = ramp(0.02, 0.30, joint + 0.09 * grit);
    let quartz = ramp(0.915, 1., tone) * aggregate;
    let pitted = ramp(-0.5, -0.84, grit - 0.16 * weather);
    let fissure = (crack * (0.94 + 0.28 * grit)).min(1.);
    let stone = rgb(0x353637).mix(rgb(0x78766f), tone);
    let tar = rgb(0x3c3b3a).mix(rgb(0x5c5b56), 0.58 * worn);
    let base = tar
        .mix(stone, aggregate * 0.82)
        .offset(27. * quartz + 8. * patches + 8. * weather + 17. * grit + 13. * fines - 9. * pitted)
        .mix(rgb(0x272626).offset(9. * fines), fissure);
    Sample {
        base,
        roughness: 0.81 + 0.09 * weather - 0.09 * aggregate + 0.07 * grit + 0.12 * fissure,
        metallic: 0.,
        height_mm: 1.9 * patches + weather + 1.4 * aggregate + 0.48 * grit + 0.32 * fines
            - 1.2 * pitted
            - 5. * fissure,
        ao: 1. - 0.1 * pitted - 0.36 * fissure,
    }
}

fn plaster(f: Field, crack: f32) -> Sample {
    let pigment = rgb([0xd9bd91, 0xafbfa8, 0xc78f60, 0xe0ded5][(f.seed & 3) as usize]);
    let broad = f.fbm(3, 53);
    let low_coat = f.fbm(11, 64);
    let dragged = f.shifted(0.015 * f.noise(5, 68), 0.009 * f.noise(7, 69));
    let rain = dragged.stripes(49, 4, 70) + 0.42 * dragged.stripes(132, 12, 71);
    let stroke = dragged.stripes(8, 64, 72) + 0.55 * dragged.stripes(29, 128, 73);
    let grit = f.fbm(84, 80);
    let pores = f.noise(421, 86);
    let chips = f.fbm(17, 88) + 0.42 * low_coat - 0.32 * broad + 0.33 * grit;
    // The maintained arcade is lightly weathered; older painted lanes
    // can show more spalling without changing physical scale.
    let maintained = (f.seed & 3) == 3;
    let threshold = if maintained { 1.34 } else { 1.08 };
    let exposed = ramp(threshold, threshold + 0.18, chips);
    let flake = ramp(threshold - 0.16, threshold + 0.06, chips) - exposed;
    let runoff = ramp(0.35, 1.03, rain + 0.32 * broad) * if maintained { 0.30 } else { 0.76 };
    let pinholes = ramp(-0.72, -0.94, pores + 0.18 * grit);
    let worn = pigment
        .mix(rgb(0xbab29c), 0.38 * runoff)
        .mix(rgb(0xede2cc), 0.68 * flake)
        .mix(rgb(0x988e7e).offset(18. * grit), exposed);
    let base = worn
        .offset(
            7. * broad + 6. * low_coat + 2.5 * stroke - 9. * runoff + 7. * grit + 5. * pores
                - 19. * pinholes,
        )
        .mix(rgb(0x77685d), crack);
    Sample {
        base,
        roughness: 0.79 + 0.05 * low_coat + 0.06 * grit + 0.08 * exposed,
        metallic: 0.,
        height_mm: 2.3 * broad + 0.86 * low_coat + 0.56 * stroke + 0.65 * grit + 0.29 * pores
            - 2.6 * exposed
            - 0.9 * pinholes
            - 2.6 * crack,
        ao: 1. - 0.09 * pinholes - 0.13 * exposed - 0.22 * crack,
    }
}

fn brick(f: Field) -> Sample {
    // A local running bond, nominal 230 x 75 mm fired units plus mortar.
    // Adjacent bricks share each warped bed/perpend exactly, so no orphan
    // strips of mortar appear when an individual joint wanders.
    let grit = f.fbm(77, 100);
    let kiln = f.fbm(13, 108);
    let dust = f.fbm(4, 112);
    let bed = 2400. / 28.;
    let x = f.u * 2400. + 1.8 * grit + 1.8 * kiln;
    let y = f.v * 2400. + 1.9 * f.fbm(9, 118) + 1.3 * grit;
    let row = (y / bed).floor() as i32;
    let course = row.rem_euclid(28);
    let stagger = (course & 1) as f32 * 120. + 21. * (random(hash(f.seed, 0, course, 125)) - 0.5);
    let col = ((x + stagger) / 240.).floor() as i32;
    let local_x = x + stagger - col as f32 * 240.;
    let local_y = y - row as f32 * bed;
    let id =
        |offset: i32, stream| random(hash(f.seed, (col + offset).rem_euclid(10), course, stream));
    let edge_x = (local_x - 3. - 3.2 * id(0, 126)).min(240. - local_x - 3. - 3.2 * id(1, 126));
    let edge_y = local_y.min(bed - local_y) - 4.7;
    let radius = 2.6 + 4.1 * id(0, 127);
    let corner_x = (radius - edge_x).max(0.);
    let corner_y = (radius - edge_y).max(0.);
    let joint = edge_x.min(edge_y).max(radius) - corner_x.hypot(corner_y);
    let nick = ramp(0.68, 1.0, f.fbm(42, 131) + grit * 0.25);
    let distance = joint - nick * 4.3;
    let aa = 0.53 * f.texel_mm;
    let face = ramp(-aa, aa, distance);
    let rise = ramp(-1.7 - aa, 4.6 + aa, distance);
    let pigment = id(0, 137);
    let clinker = ramp(0.93, 1., id(0, 138));
    let pores = f.noise(402, 146);
    let pit = ramp(-0.69, -0.97, pores + 0.18 * grit);
    let salt = ramp(0.7, 1.17, dust + 0.27 * grit);
    let brick = rgb(0x8e4430)
        .mix(rgb(0xbc7150), pigment)
        .mix(rgb(0x693f35), 0.75 * clinker)
        .offset(10. * kiln + 12. * grit + 7. * pores - 17. * pit)
        .mix(rgb(0xd1baa1), 0.32 * salt);
    let mortar = rgb(0xb8ac98).offset(11. * dust + 16. * grit + 5. * pores);
    Sample {
        base: mortar.mix(brick, face),
        roughness: 0.89 - 0.08 * face + 0.05 * grit - 0.12 * clinker * face,
        metallic: 0.,
        height_mm: (5.9 + 3.3 * id(0, 149)) * rise + 0.79 * grit + 0.5 * kiln + 0.35 * pores
            - pit * 1.4
            - nick * 1.1,
        ao: mix(0.79, 1., rise) - 0.08 * pit,
    }
}

fn shutter(f: Field) -> Sample {
    // Interlocked 75 mm powder-coated rolling slats. The weathered lips
    // reveal metal, not the paint itself. Highlights come from the shader.
    let paint = rgb([0x6a8077, 0x596e77, 0x777c79, 0x5c717c][(f.seed & 3) as usize]);
    let broad = f.fbm(4, 151);
    let grain = f.fbm(88, 157);
    let streak = f.stripes(47, 4, 165) + 0.6 * f.stripes(151, 11, 166);
    let age = f.fbm(20, 169);
    let t = f.v * 32. + 0.004 * f.stripes(7, 34, 175);
    let slat = (t.floor() as i32).rem_euclid(32);
    let p = (t - t.floor()) * 75.;
    let variation = random(hash(f.seed, slat, 0, 178)) - 0.5;
    let fold = p.min(75. - p);
    let seam = ramp(5., 0., fold);
    let lip = ramp(0., 7., p) * ramp(22., 7., p);
    let arc = ramp(7., 33., p) * ramp(73., 39., p);
    let back = ramp(58., 68., p) * ramp(75., 69., p);
    let wear = 0.61 * grain + 0.57 * age - 0.45 * broad + 0.35 * streak;
    let rust = ramp(1.25, 1.65, wear + 0.35 * seam + 0.30 * back);
    let scraped = ramp(0.94, 1.24, wear + 0.47 * lip) * (1. - rust);
    let steel = rgb(0xb0aaa1).offset(11. * grain);
    let base = paint
        .offset(7. * broad + 8. * age + 14. * variation + 4. * streak + 5. * grain - 12. * seam)
        .mix(steel, scraped)
        .mix(rgb(0x884024).offset(16. * grain), rust);
    Sample {
        base,
        roughness: 0.53 + 0.09 * grain + 0.04 * broad + 0.27 * rust - 0.09 * scraped,
        metallic: 0.93 * scraped,
        height_mm: 4.7 * arc + 6.1 * lip + 3.1 * back - 4.5 * seam + 0.11 * grain + 0.28 * rust
            - 0.13 * scraped,
        ao: 1. - 0.39 * seam - 0.05 * rust,
    }
}
