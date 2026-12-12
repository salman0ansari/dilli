//! Public surfaces use the supplied polylines, not an invented street grid.
use super::geo::{self, lateral, paving, v, xz};
use super::mesh::{Dice, V};
use super::{Bounds, Feature, Kind, Material::*, Scene};
use serde_json::{Value, json};

pub(super) fn base(scene: &mut Scene, extent: Bounds) {
    let [x0, z0, x1, z1] = extent;
    scene.b.panel(
        Concrete,
        0xcec7b9,
        V((x0 + x1) * 0.5, -0.016, (z0 + z1) * 0.5),
        V::X * (x1 - x0 + 120.),
        V::Z * -(z1 - z0 + 120.),
    );
}

fn road_width(f: &Feature) -> (f32, &'static str) {
    if let Some(n) = f.metres("width").filter(|w| *w <= 70.) {
        return (n, "tagged_width");
    }
    if let Some(n) = f.metres("lanes").filter(|n| *n <= 12.) {
        return (n * 3.25, "estimated_from_lanes");
    }
    let width = match f.tag("highway") {
        "pedestrian" => 4.5,
        "footway" => 2.05,
        "primary" => 11.,
        "secondary" => 9.,
        "tertiary" => 7.2,
        "service" => 4.9,
        _ if f.kind == Kind::Path => 2.,
        _ => 5.8,
    };
    (width, "estimated_from_class")
}

pub(super) fn road(scene: &mut Scene, f: &Feature) -> Result<Value, String> {
    let path = geo::line(&f.points);
    if path.len() < 2 {
        return Err("degenerate centreline".into());
    }
    let (width, basis) = road_width(f);
    let walk = f.kind == Kind::Path;
    let crossing = f.tag("footway") == "crossing";
    let mark = f.metres("lanes").unwrap_or(1.).round().clamp(1., 10.) as u32;
    let (mat, y) = if walk {
        (Pavers, 0.025)
    } else {
        (Asphalt, 0.006)
    };
    let mut distance = 0.0_f32;
    for (i, pair) in path.windows(2).enumerate() {
        let a = v(pair[0]) + V::Y * y;
        let c = v(pair[1]) + V::Y * y;
        let start = lateral(&path, i);
        let end = lateral(&path, i + 1);
        let half = width * 0.5;
        let length = (c - a).length();
        let direction = (c - a).unit();
        let normal = direction.cross(V::Y);
        if !crossing {
            paving(
                &mut scene.b,
                mat,
                0xf9f7f4,
                [
                    a - start * half,
                    a + start * half,
                    c + end * half,
                    c - end * half,
                ],
            );
        }
        // Phase is continuous across every source segment on this way.
        let (period, paint) = if crossing { (0.88, 0.39) } else { (6.5, 2.35) };
        let mut cursor = (distance / period).floor() * period - distance;
        while cursor < length {
            let l = cursor.max(0.);
            let r = (cursor + paint).min(length);
            if r - l > 0.012 {
                let p = a + direction * ((l + r) * 0.5) + V::Y * 0.005;
                if crossing {
                    scene
                        .b
                        .panel(Enamel, 0xe9e6d5, p, normal * width, direction * (r - l));
                } else {
                    for lane in 1..mark {
                        let offset = width * (lane as f32 / mark as f32 - 0.5);
                        scene.b.panel(
                            Enamel,
                            0xbebdb0,
                            p + normal * offset,
                            normal * 0.083,
                            direction * (r - l),
                        );
                    }
                }
            }
            cursor += period;
        }
        if f.id == "way/23133486" {
            // Centreline and bends are mapped. Kerb modules are fitted.
            let count = (length / 1.1).round().max(1.) as u32;
            for j in 0..count {
                let t = (j as f32 + 0.5) / count as f32;
                let offset = start * (1. - t) + end * t;
                let p = a + (c - a) * t - offset * (half + 0.11);
                let color = if (((distance + length * t) / 1.1) as u32).is_multiple_of(2) {
                    0xe3c5b9
                } else {
                    0xc7a596
                };
                scene.b.prism(
                    Sandstone,
                    color,
                    p + V::Y * 0.052,
                    V(length / count as f32 + 0.01, 0.115, 0.22),
                    normal,
                );
            }
        }
        distance += length;
    }
    Ok(
        json!({"status":"mapped","length_m":distance,"width_m":width,"width_basis":basis,
        "surface_class":f.tag("highway"),"furniture":"estimated"}),
    )
}

pub(super) fn park(scene: &mut Scene, f: &Feature) -> Result<Value, String> {
    let ring = geo::ring(&f.points)?;
    let mat = if f.kind == Kind::Park { Grass } else { Glass };
    geo::surface(&mut scene.b, &ring, &f.holes, 0.012, mat, 0xfaf9f5)?;
    if f.id == "way/164675825" {
        let mut dice = Dice(164675825);
        let mut distance = 0.0_f32;
        for (p, q) in ring.iter().zip(ring.iter().cycle().skip(1)) {
            let (a, c) = (v(*p), v(*q));
            let dir = (c - a).unit();
            let len = (c - a).length();
            let center = (a + c) * 0.5;
            // Separately named provisional dressing, not claimed as OSM trees.
            if len > 1.8 && distance > 5. {
                let inward = (v(scene.center) - center).unit();
                scene.trees.push(xz(center + inward * dice.between(3., 7.)));
                distance = 0.;
            }
            distance += len;
            if len < 0.6 || (center - v(scene.center)).length() < 112.5 {
                continue;
            }
            let normal = dir.cross(V::Y);
            scene.b.prism(
                Sandstone,
                0xe8c0ad,
                center + V::Y * 0.21,
                V(len + 0.015, 0.42, 0.38),
                normal,
            );
            for h in [0.49, 1.44] {
                scene.b.prism(
                    Steel,
                    0x2e5149,
                    center + V::Y * h,
                    V(len + 0.01, 0.045, 0.055),
                    normal,
                );
            }
            let n = (len / 0.18).ceil() as u32;
            for k in 0..n {
                let at = a + dir * (len * k as f32 / n as f32);
                scene.b.prism(
                    Steel,
                    0x254841,
                    at + V::Y * 0.99,
                    V(0.022, 1.14, 0.022),
                    normal,
                );
            }
        }
    }
    Ok(json!({"status":"mapped","area_m2":geo::area(&ring).abs(),"landscaping":"estimated"}))
}
