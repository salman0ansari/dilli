//! The 2.4 m public-realm tiles. Frequencies are whole periods, including
//! the oblique grain and blade fields. Heights below are in millimetres.
use super::{Field, Sample, hash, mix, ramp, random, rgb};

pub(super) fn concrete(f: Field) -> Sample {
    let clouds = f.fbm(4, 200);
    let laitance = f.fbm(19, 205);
    let drag = f.stripes(70, 9, 210);
    let grain = f.fbm(102, 211);
    let dust = f.noise(434, 216);
    let pores = ramp(-0.72, -0.99, f.noise(182, 217) + grain * 0.24);
    let (edge, tone) = f.aggregate(169, 218);
    let chips = ramp(0.04, 0.28, edge) * ramp(0.13, 0.67, grain - 0.61 * clouds);
    let paste =
        rgb(0xbab8ae).offset(7. * clouds + 5. * laitance + 2.3 * drag + 8. * grain + 4. * dust);
    let aggregate = rgb(0x918c81).mix(rgb(0xd0ccc1), tone);
    Sample {
        base: paste.mix(aggregate, chips * 0.62).offset(-38. * pores),
        roughness: 0.79 + 0.066 * grain + 0.035 * laitance - 0.06 * chips + 0.11 * pores,
        metallic: 0.,
        height_mm: 1.9 * clouds
            + 0.87 * laitance
            + 0.31 * drag
            + 0.54 * grain
            + 0.21 * dust
            + 0.49 * chips
            - 2.13 * pores,
        ao: 1. - 0.22 * pores,
    }
}

pub(super) fn pavers(f: Field) -> Sample {
    // Six staggered courses of four 600 x 400 slabs. Pixel-footprint-aware
    // bevels keep even the smaller bake from dropping whole grout lines.
    let broad = f.fbm(5, 223);
    let grain = f.fbm(91, 228);
    let pores = f.noise(402, 233);
    let x = f.u * 2400. + 0.69 * broad + 0.64 * grain;
    let y = f.v * 2400. + 0.75 * f.noise(12, 234) + 0.48 * grain;
    let row = (y / 400.).floor() as i32;
    let shifted = x + (row & 1) as f32 * 300.;
    let col = (shifted / 600.).floor() as i32;
    let id = |stream| random(hash(f.seed, col.rem_euclid(4), row.rem_euclid(6), stream));
    let local_x = shifted - col as f32 * 600.;
    let local_y = y - row as f32 * 400.;
    let edge_x = local_x.min(600. - local_x);
    let edge_y = local_y.min(400. - local_y);
    let corner = (7. - edge_x).max(0.).hypot((7. - edge_y).max(0.));
    let worn = ramp(0.54, 1.22, f.fbm(34, 235) + 0.25 * grain);
    let distance = edge_x.min(edge_y).max(7.) - corner - 2.45 - 3.3 * worn;
    let aa = f.texel_mm * 0.56;
    let face = ramp(-aa, aa, distance);
    let bevel = ramp(-1. - aa, 5.8 + aa, distance);
    let fleck = f.stripes(19, 62, 239);
    let stone = rgb(0x99988f)
        .mix(rgb(0xc5beb0), id(241))
        .mix(rgb(0x807e7c), 0.28 * id(242))
        .offset(8. * broad + 5. * fleck + 9. * grain + 6. * pores - 4. * worn);
    let grit = rgb(0x706c63).offset(10. * grain + 6. * pores);
    Sample {
        base: grit.mix(stone, face),
        roughness: 0.87 - (0.10 + 0.11 * id(243)) * face + 0.055 * grain + 0.035 * fleck,
        metallic: 0.,
        height_mm: (5.8 + 1.9 * id(244)) * bevel
            + 0.56 * grain
            + 0.23 * pores
            + 0.21 * fleck
            + 0.53 * broad
            - 0.94 * worn,
        ao: mix(0.76, 1., bevel),
    }
}

pub(super) fn sandstone(f: Field) -> Sample {
    let clouds = f.fbm(5, 250);
    let flecks = f.fbm(81, 256);
    let sand = f.noise(373, 261);
    let bent = f.shifted(0.006 * clouds, 0.015 * clouds + 0.0042 * f.fbm(11, 262));
    let beds = bent.stripes(5, 36, 267) + 0.38 * bent.stripes(12, 93, 268);
    let lamina = bent.stripes(11, 177, 269);
    let iron = ramp(0.39, 1.06, beds + 0.24 * flecks);
    let quartz = ramp(0.73, 1.15, sand + 0.46 * flecks);
    let pits = ramp(-0.88, -1.19, flecks + 0.41 * sand);
    let face = rgb(0xb56f59)
        .mix(rgb(0x873f31), iron * 0.59)
        .offset(10. * clouds + 5. * beds + 4. * lamina + 11. * flecks + 6. * sand)
        .mix(rgb(0xd9baa0), quartz * 0.47);
    Sample {
        base: face.offset(-22. * pits),
        roughness: 0.75 + 0.051 * flecks + 0.047 * beds - 0.14 * quartz,
        metallic: 0.,
        height_mm: 1.23 * clouds + 0.6 * beds + 0.25 * lamina + 0.52 * flecks + 0.19 * sand
            - 1.74 * pits,
        ao: 1. - 0.11 * pits,
    }
}

pub(super) fn timber(f: Field) -> Sample {
    // The grain bends around narrow knots. Wrapping the distance to each
    // knot keeps both halves together when it straddles the UV boundary.
    let mut shift = 0.005 * f.stripes(13, 3, 280) + 0.002 * f.noise(6, 281);
    let mut heart = 0.;
    for i in 0..5 {
        let center = |axis| random(hash(f.seed, i, axis, 282));
        let wrap = |t: f32| t - t.round();
        let x = wrap(f.u - center(0)) * 61.;
        let y = wrap(f.v - center(1)) * 33.;
        let distance = x.hypot(y);
        shift += 0.012 * x * ramp(3.2, 0., distance);
        heart += ramp(1.03, 0.28, distance);
    }
    let grain = f.shifted(shift, 0.);
    let fibre = grain.stripes(141, 9, 283) + 0.46 * grain.stripes(348, 23, 284);
    let streak = grain.stripes(26, 4, 285);
    let grit = f.fbm(84, 286);
    let pores = ramp(-0.66, -1.14, fibre + 0.26 * grit);
    let base =
        rgb(0x895b3d).offset(17. * fibre + 17. * streak + 5. * grit - 29. * heart - 12. * pores);
    Sample {
        base,
        roughness: 0.58 + 0.061 * fibre + 0.061 * grit + 0.079 * pores,
        metallic: 0.,
        height_mm: 0.49 * fibre + 0.24 * grit + 0.57 * streak - 1.19 * heart - 0.8 * pores,
        ao: 1. - 0.09 * pores,
    }
}

pub(super) fn grass(f: Field) -> Sample {
    // Crossed blade clusters, worn lawn and a subdued layer of dry soil.
    // The integer shears keep the entire tile periodic at every rotation.
    let lawn = f.fbm(4, 300);
    let tuft = f.fbm(22, 305);
    let grit = f.fbm(79, 310);
    let blade = |a: f32, b: f32, stream| {
        let rotated = Field {
            u: (a * f.u + b * f.v).rem_euclid(1.),
            v: (a * f.v - b * f.u).rem_euclid(1.),
            ..f
        };
        let bend = 0.0019 * rotated.noise(39, stream);
        let value = rotated.shifted(bend, 0.).stripes(222, 41, stream + 1);
        ramp(-0.11, 0.62, value)
    };
    let upright = blade(1., 0., 316);
    let east = blade(1., 1., 318);
    let west = blade(1., -1., 320);
    let leaves = 0.43 * upright + 0.37 * east + 0.34 * west;
    let dry = ramp(-0.22, 1.12, lawn + 0.19 * grit);
    let soil = ramp(
        -0.78,
        -1.26,
        tuft + 0.47 * grit - 0.48 * dry + 0.55 * leaves,
    );
    let base = rgb(0x52652d)
        .mix(rgb(0x948441), dry)
        .offset(16. * tuft + 9. * grit + 38. * leaves)
        .mix(rgb(0x856a45).offset(14. * grit), soil);
    Sample {
        base,
        roughness: 0.88 - 0.098 * leaves + 0.053 * grit + 0.035 * dry,
        metallic: 0.,
        height_mm: 2.85 * leaves + 1.37 * tuft + 0.8 * grit + 1.85 * lawn - 2.11 * soil,
        ao: 0.87 + 0.12 * leaves - 0.078 * soil,
    }
}
