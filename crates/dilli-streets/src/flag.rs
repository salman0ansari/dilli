//! Central Park's mapped national flag. The node and mast measurement have
//! independent sources. The pedestal, taper, cloth pose and wind are a fit,
//! not survey data. No image, font, live wind or texture dependency.
use super::geo::{self, v};
use super::mesh::{V, linear};
use super::{Batch, DistrictMap, Feature, Kind, Material::*, Point, Scene, evidence};
use serde_json::{Value, json};
use std::f32::consts::TAU;

const ID: &str = "node/3686760511";
const MAST: f32 = 207. * 0.3048;
const LENGTH: f32 = 90. * 0.3048;
const HEIGHT: f32 = LENGTH * 2. / 3.;
const PLINTH: f32 = 1.64;
const TIP_GAP: f32 = 0.34;
// Display approximations, not a colorimetric measurement of the fabric.
const SAFFRON: u32 = 0xff9933;
const WHITE: u32 = 0xffffff;
const GREEN: u32 = 0x138808;
const NAVY: u32 = 0x000080;

/// Keep both original snapshots intact. Only add the separately credited
/// point to the reviewed park outline in its own projection. A caller who
/// already supplies the node owns that data; don't replace or duplicate it.
pub(super) fn supplement(map: &DistrictMap) -> Result<Option<Feature>, String> {
    if map.origin != [77.2167, 28.6314]
        || !map.attribution.contains("OpenStreetMap")
        || map.features.iter().any(|f| f.id == ID)
    {
        return Ok(None);
    }
    let Some(park) = map
        .features
        .iter()
        .find(|f| f.id == "way/164675825" && f.kind == Kind::Park && f.hidden().is_none())
    else {
        return Ok(None);
    };
    if !park.holes.is_empty()
        || evidence::shape_id(&geo::ring(&park.points)?) != 0xf6fe_c76d_baea_ac2c
    {
        return Ok(None);
    }
    let pole: Feature =
        serde_json::from_str(include_str!("../../../data/connaught-place/flagpole.json"))
            .map_err(|e| format!("invalid Central Park point: {e}"))?;
    // Re-review any future path edit that could intersect this plinth.
    let [point] = pole.points.as_slice() else {
        return Err("expected one mapped flagpole point".into());
    };
    if map
        .features
        .iter()
        .filter(|f| f.kind == Kind::Path && f.hidden().is_none())
        .any(|f| {
            f.points
                .windows(2)
                .any(|p| geo::clearance(*point, p[0], p[1]) < 2.5)
        })
    {
        return Ok(None);
    }
    Ok(Some(pole))
}

pub(super) fn draw(scene: &mut Scene, f: &Feature) -> Result<Value, String> {
    if f.id != ID
        || f.source.is_none()
        || f.references.is_empty()
        || f.hidden().is_some()
        || f.kind != Kind::Landmark
        || f.points != [[263.66, -75.86]]
        || f.tag("man_made") != "flagpole"
        || f.tag("flag:type") != "national"
        || f.tag("flag:name") != "India"
        || f.tag("level") != "0"
    {
        return Err("unverified Central Park flagpole; recheck node and projection".into());
    }
    let [x, z] = f.points[0];
    let base = v([x, z]);
    let at = |y: f32| base + V::Y * y;
    let b = &mut scene.b;
    // Low sandstone plinth, cast shoe, paint and collar details are illustrative.
    for (side, y, h) in [
        (PLINTH, 0.093, 0.21),
        (1.40, 0.264, 0.14),
        (1.46, 0.375, 0.09),
    ] {
        b.prism(Sandstone, 0xfbf0df, at(y), V(side, h, side), V::Z);
    }
    let r = PLINTH * 0.5;
    b.obstacles.push([x - r, z - r, x + r, z + r]);
    b.rod(PaintedMetal, 0x596164, at(0.40), at(0.54), 0.586, 24);
    b.frustum(
        PaintedMetal,
        0xd8d9d4,
        at(0.52),
        at(MAST - 0.105),
        [0.37, 0.12],
        24,
    );
    for (y, h, radius) in [
        (0.54, 0.18, 0.431),
        (MAST - TIP_GAP - HEIGHT, 0.11, 0.235),
        (MAST - TIP_GAP, 0.095, 0.169),
    ] {
        b.rod(
            PaintedMetal,
            0x9babab,
            at(y - h * 0.5),
            at(y + h * 0.5),
            radius,
            20,
        );
    }
    b.frustum(
        PaintedMetal,
        0xe2ded5,
        at(MAST - 0.15),
        at(MAST),
        [0.174, 0.079],
        20,
    );
    cloth(&mut b.batches[Fabric as usize], at(MAST - TIP_GAP - HEIGHT));
    scene.landmarks.push(
        json!({"id":ID,"at":[x,z],"name":"Central Park national flag",
        "category":"flagpole","references":f.references,"asset":null,"geometry":"fitted"}),
    );
    Ok(json!({
        "status":"mapped","at":[x,z],"placement":"mapped_point",
        "height_m":MAST,"height_basis":"ministry_of_home_affairs_207_ft",
        "fitting":{"kind":"national_flag","country":"IN","nominal_size_m":[LENGTH,HEIGHT],
          "shape_basis":"historical_90_by_60_ft","plinth_side_m":PLINTH,
          "mast_taper":"illustrative","plinth":"illustrative","pose":"illustrative_static_drape",
          "colours":"display_approximations","spokes":SPOKES}
    }))
}

// Coordinates in the flat, unrolled cloth: +u towards the fly, +v up.
// Both the bands and wheel are embedded in this single continuous surface;
// there is no offset decal, so the design stays attached at glancing angles.
fn drape([u, v]: Point) -> V {
    let fly = V(-1., 0., 0.20).unit();
    let wind = fly.cross(V::Y);
    let billow = u * (2. - u);
    let wave = 1.25 * (TAU * (1.52 * u + 0.12 * v)).sin()
        + 0.49 * (TAU * (2.96 * u - 0.21 * v + 0.2)).sin();
    let drop = u * (1.50 + 0.50 * (TAU * (1.3 * u - 0.16 * v)).sin() + 0.37 * (1. - v));
    fly * (0.107 + LENGTH * 0.95 * u + 0.36 * u * (0.5 - v))
        + V::Y * (v * HEIGHT - drop)
        + wind * (billow * wave)
}

/// Opposite winding and normals on the reverse face. The same navy pattern
/// is visible from either side without changing any renderer culling flags.
fn panel<const N: usize>(batch: &mut Batch, origin: V, ink: u32, points: [Point; N]) {
    let tint = linear(ink);
    let surface = points.map(|[u, v]| {
        let eps = 0.0005;
        let t = (drape([u + eps, v]) - drape([u - eps, v])).unit();
        let up = drape([u, v + eps]) - drape([u, v - eps]);
        (origin + drape([u, v]), t.cross(up).unit(), t, [u, 1. - v])
    });
    for direction in [1., -1.] {
        let base = batch.positions.len() as u32;
        for (p, n, t, uv) in surface {
            batch.vertex(p, n * direction, t, uv, tint);
        }
        for i in 1..N as u32 - 1 {
            let mut face = [base, base + i, base + i + 1];
            if direction < 0. {
                face.swap(1, 2);
            }
            batch.indices.extend(face);
        }
    }
}

// A square exactly the height of the white band, centred on the flag.
// Coordinates range from -1 to 1 in each axis, preserving circles in metres.
fn centre(x: f32, y: f32) -> Point {
    [0.5 + x / 9., 0.5 + y / 6.]
}

const SPOKES: usize = 24;
const DIVISIONS: usize = 4 * SPOKES;

// Walk the square perimeter in equal steps, matching the surrounding strips.
fn border(i: usize) -> Point {
    let side = (i + SPOKES / 2) % DIVISIONS;
    let t = (2 * (side % SPOKES) as i32 - SPOKES as i32) as f32 / SPOKES as f32;
    match side / SPOKES {
        0 => centre(1., t),
        1 => centre(-t, 1.),
        2 => centre(-1., -t),
        _ => centre(t, -1.),
    }
}

// Each sector has a tapered navy spoke flanked by two white intervals.
// Widen the spoke just beyond the hub, then narrow it at the outer band.
fn radial(i: usize, radius: f32, half_width: f32) -> Point {
    let i = i % DIVISIONS;
    let part = match i % 4 {
        0 => 0.,
        1 => half_width,
        2 => 0.5,
        _ => 1. - half_width,
    };
    let theta = TAU * ((i / 4) as f32 + part) / SPOKES as f32;
    centre(radius * theta.cos(), radius * theta.sin())
}

fn wheel(batch: &mut Batch, origin: V) {
    for i in 0..DIVISIONS {
        let ring = |j| {
            [
                radial(j, 0.145, 0.30),
                radial(j, 0.355, 0.255),
                radial(j, 0.838, 0.040),
                radial(j, 0.922, 0.21),
                border(j),
            ]
        };
        let a = ring(i);
        let b = ring(i + 1);
        let spoke = if matches!(i % 4, 0 | 3) { NAVY } else { WHITE };
        panel(batch, origin, NAVY, [centre(0., 0.), a[0], b[0]]);
        for (k, ink) in [spoke, spoke, NAVY, WHITE].into_iter().enumerate() {
            panel(batch, origin, ink, [a[k], a[k + 1], b[k + 1], b[k]]);
        }
    }
}

fn cloth(batch: &mut Batch, origin: V) {
    // 24 steps on every side of the centre patch. Reuse its exact boundary
    // in the main grid, so that coincident edges survive mesh quantisation.
    const WING: usize = 13;
    const ROWS: usize = 4;
    let u0 = centre(-1., 0.)[0];
    let v0 = centre(0., -1.)[1];
    let u = |i| match i {
        i if i < WING => u0 * i as f32 / WING as f32,
        i if i <= WING + SPOKES => border((3 * SPOKES - SPOKES / 2 + i - WING) % DIVISIONS)[0],
        i => 1. - u0 * (2 * WING + SPOKES - i) as f32 / WING as f32,
    };
    let v = |j| match j {
        j if j < ROWS => v0 * j as f32 / ROWS as f32,
        j if j <= ROWS + SPOKES => border((DIVISIONS + j - ROWS - SPOKES / 2) % DIVISIONS)[1],
        j => 1. - v0 * (2 * ROWS + SPOKES - j) as f32 / ROWS as f32,
    };
    for j in 0..2 * ROWS + SPOKES {
        let ink = if j < ROWS {
            GREEN
        } else if j < ROWS + SPOKES {
            WHITE
        } else {
            SAFFRON
        };
        for i in 0..2 * WING + SPOKES {
            if ink == WHITE && (WING..WING + SPOKES).contains(&i) {
                continue;
            }
            panel(
                batch,
                origin,
                ink,
                [
                    [u(i), v(j)],
                    [u(i + 1), v(j)],
                    [u(i + 1), v(j + 1)],
                    [u(i), v(j + 1)],
                ],
            );
        }
    }
    wheel(batch, origin);
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn flag_code_on_both_faces_of_the_unrolled_cloth() {
        let mut batch = Batch::new(Fabric);
        cloth(&mut batch, V(0., 0., 0.));
        let area = |a: Point, b: Point, p: Point| {
            (b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0])
        };
        let mut coverage = [[0.0f64; 3]; 2];
        let mut samples = [[0; 48]; 2];
        for &tri in batch.indices.as_chunks::<3>().0 {
            let [a, b, c] = tri.map(|i| batch.uvs[i as usize]);
            let signed = area(a, b, c);
            let side = usize::from(signed > 0.);
            let ink = batch.colors[tri[0] as usize];
            let band = if ink == linear(SAFFRON) {
                0
            } else if ink == linear(GREEN) {
                2
            } else {
                1
            };
            coverage[side][band] += f64::from(signed.abs()) * 0.5;
            for uv in [a, b, c] {
                let row = 3. * uv[1] - band as f32;
                assert!((-0.0001..=1.0001).contains(&row));
            }
            if ink != linear(NAVY) {
                continue;
            }
            // Half-spoke steps at a fixed radius must alternate navy and white.
            for (i, hit) in samples[side].iter_mut().enumerate() {
                let t = TAU * (i as f32 + 0.02) / 48.;
                let q = centre(t.cos() * 0.54, t.sin() * 0.54);
                let p = [q[0], 1. - q[1]];
                if [area(a, b, p), area(b, c, p), area(c, a, p)]
                    .iter()
                    .all(|v| v * signed >= 0.)
                {
                    *hit += 1;
                }
            }
        }
        for side in 0..2 {
            for fraction in coverage[side] {
                assert!((fraction - 1. / 3.).abs() < 0.00001);
            }
            for (i, hit) in samples[side].iter().enumerate() {
                assert_eq!(*hit, 1 - i % 2);
            }
        }
        assert!((LENGTH / HEIGHT - 1.5).abs() < 0.00001);
    }
}
