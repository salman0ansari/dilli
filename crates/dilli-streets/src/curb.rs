//! Model the two edges of the mapped Inner Circle, not a second invented ring.
//! Named crossing nodes are shared by the footway and carriageway. Kerb and
//! tactile treatment are fitted; only an explicit positive marking tag paints.
use super::geo::{self, lateral, paving, v, xz};
use super::mesh::{Builder, V};
use super::{DistrictMap, Feature, Kind, Material::*, Point, Scene};
use serde::Serialize;

pub(super) const INNER: &str = "way/23133486";

#[derive(Serialize)]
pub(super) struct Entry {
    source_id: String,
    road_id: &'static str,
    pub(super) at: Point,
    crossing: String,
    source_markings: String,
    painted: bool,
    kerb: &'static str,
}

pub(super) fn painted(f: &Feature) -> bool {
    f.kind == Kind::Path && f.tag("footway") == "crossing" && f.tag("crossing:markings") == "yes"
}

pub(super) fn entries(map: &DistrictMap) -> Vec<Entry> {
    let Some(inner) = map
        .features
        .iter()
        .find(|f| f.id == INNER && f.kind == Kind::Road && f.hidden().is_none())
    else {
        return Vec::new();
    };
    let mut out = Vec::new();
    for f in &map.features {
        if f.kind != Kind::Path || f.tag("footway") != "crossing" || f.hidden().is_some() {
            continue;
        }
        // Direction is irrelevant. A repeated closure vertex is one crossing.
        for &at in &f.points {
            if inner.points.contains(&at)
                && !out
                    .iter()
                    .any(|e: &Entry| e.at == at && e.source_id == f.id)
            {
                out.push(Entry {
                    source_id: f.id.clone(),
                    road_id: INNER,
                    at,
                    crossing: f.tag("crossing").to_owned(),
                    source_markings: f.tag("crossing:markings").to_owned(),
                    painted: painted(f),
                    kerb: "estimated_cut_and_tactile_landing",
                });
            }
        }
    }
    out
}

fn landing(b: &mut Builder, center: V, normal: V) {
    let right = V::Y.cross(normal);
    b.prism(
        Concrete,
        0xe0d5bc,
        center + V::Y * 0.006,
        V(2.55, 0.036, 1.26),
        normal,
    );
    // Ribbed warning blocks: their location and dimensions are estimates.
    for tile in -3..=3 {
        let p = center + right * (tile as f32 * 0.305);
        b.prism(
            Enamel,
            0xd9a740,
            p + V::Y * 0.031,
            V(0.298, 0.017, 0.602),
            normal,
        );
        for ridge in -1..=1 {
            b.prism(
                Enamel,
                0xf1bd50,
                p + right * (ridge as f32 * 0.086) + V::Y * 0.043,
                V(0.033, 0.012, 0.51),
                normal,
            );
        }
    }
}

pub(super) fn edges(scene: &mut Scene, path: &[Point], half: f32) {
    let mut distance = 0.;
    for (i, leg) in path.windows(2).enumerate() {
        let (a, b) = (v(leg[0]), v(leg[1]));
        let len = (b - a).length();
        let (start, end) = (lateral(path, i), lateral(path, i + 1));
        let count = (len / 1.06).round().max(1.) as usize;
        for sign in [-1., 1.] {
            let normal = start.unit() * sign;
            if scene.entries.iter().any(|e| e.at == leg[0]) {
                landing(&mut scene.b, a + start * ((half + 0.64) * sign), normal);
            }
            let edge = |t: f32, width: f32| {
                a + (b - a) * t + (start * (1. - t) + end * t) * (width * sign)
            };
            for j in 0..count {
                let s = j as f32 / count as f32;
                let t = (j + 1) as f32 / count as f32;
                let mid = (s + t) * 0.5;
                let center = a + (b - a) * mid;
                if scene
                    .entries
                    .iter()
                    .any(|e| (v(e.at) - center).length() < 1.65)
                    || scene
                        .junctions
                        .iter()
                        .any(|(p, w)| (v(*p) - center).length() < *w)
                {
                    continue;
                }
                let (u, w) = (edge(s, half + 0.126), edge(t, half + 0.126));
                let color = if (((distance + len * mid) / 1.08) as u32).is_multiple_of(2) {
                    0xe0dbc8
                } else {
                    0x494744
                };
                if (w - u).length() < 0.025 {
                    continue;
                }
                let normal = (w - u).unit().cross(V::Y) * sign;
                scene.b.prism(
                    Concrete,
                    color,
                    (u + w) * 0.5 + V::Y * 0.052,
                    V((w - u).length() + 0.008, 0.14, 0.25),
                    normal,
                );
                let gutter = [
                    edge(s, half - 0.24),
                    edge(s, half),
                    edge(t, half),
                    edge(t, half - 0.24),
                ];
                paving(
                    &mut scene.b,
                    Concrete,
                    0x807d74,
                    gutter.map(|p| p + V::Y * 0.015),
                );
                if (j + 3).is_multiple_of(9) {
                    for k in -3..=3 {
                        let p = edge(mid, half - 0.13)
                            + V::Y * 0.018
                            + (w - u).unit() * (k as f32 * 0.052);
                        scene.b.panel(
                            Steel,
                            0x38352f,
                            p,
                            V::Y.cross(normal) * 0.03,
                            normal * (-0.185),
                        );
                    }
                }
            }
        }
        distance += len;
    }
}

// A painted crossing must not extend across a pavement simply because its
// source continues on the far side. Keep the paint on the carriageway.
pub(super) fn paint_allowed(scene: &Scene, f: &Feature, p: V) -> bool {
    if !scene.entries.iter().any(|e| e.source_id == f.id) {
        return true;
    }
    scene.inner.as_ref().is_some_and(|(pts, half)| {
        pts.windows(2)
            .any(|e| geo::clearance(xz(p), e[0], e[1]) < half - 0.16)
    })
}
