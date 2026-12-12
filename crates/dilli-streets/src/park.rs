//! A fence must not seal off a mapped path. Only fit the Central Park rail
//! when at least one walkable, surface-level crossing can be identified.
use super::geo::{self, v, xz};
use super::mesh::{Dice, V};
use super::{Feature, Kind, Material::*, Point, Scene};
use serde_json::{Value, json};

const HALF_GAP: f32 = 2.75;

struct Opening {
    path: String,
    distance: f32,
    at: V,
    direction: V,
}

fn openings(ring: &[Point], paths: &[(String, Vec<Point>)]) -> Vec<Opening> {
    let mut gates: Vec<Opening> = Vec::new();
    let mut distance = 0.;
    for (p, q) in ring.iter().zip(ring.iter().cycle().skip(1)) {
        let a = v(*p);
        let side = v(*q) - a;
        for (id, line) in paths {
            for segment in line.windows(2) {
                let from = v(segment[0]);
                let step = v(segment[1]) - from;
                let denom = side.cross(step).1;
                if denom.abs() < 0.00001 {
                    continue;
                }
                let t = (from - a).cross(step).1 / denom;
                let u = (from - a).cross(side).1 / denom;
                let range = -0.00001..=1.00001;
                if !range.contains(&t) || !range.contains(&u) {
                    continue;
                }
                let at = a + side * t;
                if gates.iter().any(|gate| (gate.at - at).length() < 1.) {
                    continue;
                }
                gates.push(Opening {
                    path: id.clone(),
                    at,
                    distance: distance + t * side.length(),
                    direction: step.unit(),
                });
            }
        }
        distance += side.length();
    }
    gates
}

fn fence(scene: &mut Scene, a: V, c: V) {
    let len = (c - a).length();
    if len < 0.06 {
        return;
    }
    let dir = (c - a).unit();
    let center = (a + c) * 0.5;
    let normal = dir.cross(V::Y);
    scene.barriers.push([xz(a), xz(c)]);
    let b = &mut scene.b;
    b.prism(
        Sandstone,
        0xf6e6e1,
        center + V::Y * 0.20,
        V(len + 0.015, 0.40, 0.38),
        normal,
    );
    b.prism(
        Sandstone,
        0xfdf5e6,
        center + V::Y * 0.414,
        V(len + 0.015, 0.075, 0.42),
        normal,
    );
    for h in [0.51, 1.44] {
        b.prism(
            Steel,
            0x2e5149,
            center + V::Y * h,
            V(len + 0.01, 0.045, 0.055),
            normal,
        );
    }
    let count = (len / 0.20).ceil() as u32;
    for k in 0..count {
        let at = a + dir * (len * k as f32 / count as f32);
        if k.is_multiple_of(11) {
            b.prism(
                Steel,
                0x1e3833,
                at + V::Y * 1.02,
                V(0.064, 1.16, 0.064),
                normal,
            );
            b.prism(
                Steel,
                0x3b584b,
                at + V::Y * 1.61,
                V(0.095, 0.052, 0.095),
                normal,
            );
        } else {
            b.prism(
                Steel,
                0x254841,
                at + V::Y * 0.99,
                V(0.022, 1.13, 0.022),
                normal,
            );
        }
    }
}

fn pier(scene: &mut Scene, p: V, normal: V) {
    let b = &mut scene.b;
    for (height, w, y) in [
        (0.23, 0.78, 0.115),
        (1.72, 0.64, 1.09),
        (0.11, 0.82, 2.0),
        (0.12, 0.70, 2.11),
    ] {
        b.prism(Sandstone, 0xf1d9d2, p + V::Y * y, V(w, height, w), normal);
    }
    b.obstacles
        .push([p.0 - 0.4, p.2 - 0.4, p.0 + 0.4, p.2 + 0.4]);
}

fn perimeter(scene: &mut Scene, ring: &[Point], gates: &[Opening]) {
    let total: f32 = ring
        .iter()
        .zip(ring.iter().cycle().skip(1))
        .map(|(a, c)| (v(*a) - v(*c)).length())
        .sum();
    let mut dice = Dice(164675825);
    let mut offset = 0.;
    for (p, q) in ring.iter().zip(ring.iter().cycle().skip(1)) {
        let (a, c) = (v(*p), v(*q));
        let center = (a + c) * 0.5;
        let dir = (c - a).unit();
        let len = (c - a).length();
        if len > 1.8 && gates.iter().all(|g| (center - g.at).length() > 6.) {
            let inward = (v(scene.center) - center).unit();
            scene.trees.push(xz(center + inward * dice.between(3., 7.)));
        }
        let mut breaks = vec![0., len];
        for gate in gates {
            for side in [-HALF_GAP, HALF_GAP] {
                let t = (gate.distance + side).rem_euclid(total) - offset;
                if (0.0..len).contains(&t) {
                    pier(scene, a + dir * t, dir.cross(V::Y));
                    breaks.push(t);
                }
            }
        }
        breaks.sort_by(f32::total_cmp);
        for cut in breaks.windows(2) {
            let mid = offset + (cut[0] + cut[1]) * 0.5;
            let open = gates.iter().any(|g| {
                let d = (mid - g.distance).abs();
                d.min(total - d) < HALF_GAP
            });
            if !open {
                fence(scene, a + dir * cut[0], a + dir * cut[1]);
            }
        }
        offset += len;
    }
    for gate in gates {
        let dir = gate.direction;
        let across = dir.cross(V::Y);
        scene.b.panel(
            Enamel,
            0xcda752,
            gate.at + V::Y * 0.038,
            across * 0.34,
            dir * 3.85,
        );
        for h in [-0.115, -0.04, 0.04, 0.115] {
            scene.b.panel(
                Enamel,
                0xdcbc60,
                gate.at + across * h + V::Y * 0.042,
                across * 0.035,
                dir * 3.83,
            );
        }
    }
}

pub(super) fn draw(scene: &mut Scene, f: &Feature) -> Result<Value, String> {
    let ring = geo::ring(&f.points)?;
    let mat = if f.kind == Kind::Park { Grass } else { Water };
    geo::surface(&mut scene.b, &ring, &f.holes, 0.012, mat, 0xfaf9f5)?;
    let gates = if f.id == "way/164675825" {
        openings(&ring, &scene.paths)
    } else {
        Vec::new()
    };
    if !gates.is_empty() {
        perimeter(scene, &ring, &gates);
    }
    if f.kind == Kind::Park {
        let openings:Vec<_>=gates.iter().map(|g|
           json!({"at":xz(g.at),"path_id":g.path,"placement":"path_intersection","width_basis":"estimated"})).collect();
        scene
            .parks
            .push(json!({"id":f.id,"outer":ring,"holes":f.holes,"gates":openings}));
    }
    let area = geo::area(&ring).abs() - f.holes.iter().map(|h| geo::area(h).abs()).sum::<f64>();
    Ok(
        json!({"status":"mapped","area_m2":area,"landscaping":"estimated","fitted_openings":gates.len()}),
    )
}
