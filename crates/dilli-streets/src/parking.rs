//! Parking is scenery, never a claim about real cars or available spaces.
//! Only fit to eligible asphalt aisles, then reject encroachment on the
//! actual map, both public approaches, fixtures, trees and earlier bays.
use super::geo::{self, lateral, paving, v, xz};
use super::mesh::V;
use super::{DistrictMap, Feature, Kind, Material::*, Point, Scene};
use serde::Serialize;

#[derive(Serialize)]
pub(super) struct Bay {
    at: Point,
    forward: Point,
    width: f32,
    length: f32,
    placement: &'static str,
    source_id: String,
}

fn dot(a: V, b: V) -> f32 {
    a.0 * b.0 + a.2 * b.2
}

impl Bay {
    fn support(&self, axis: V) -> f32 {
        let forward = v(self.forward);
        (self.length * dot(forward, axis).abs() + self.width * dot(V::Y.cross(forward), axis).abs())
            * 0.5
    }

    fn separate(&self, other: &Bay) -> bool {
        let d = v(self.at) - v(other.at);
        [v(self.forward), v(other.forward)].into_iter().any(|dir| {
            [dir, V::Y.cross(dir)]
                .into_iter()
                .any(|axis| dot(d, axis).abs() > self.support(axis) + other.support(axis) + 0.035)
        })
    }

    fn clearance(&self, p: Point) -> f32 {
        let d = v(p) - v(self.at);
        let forward = v(self.forward);
        let x = (dot(d, V::Y.cross(forward)).abs() - self.width * 0.5).max(0.);
        let z = (dot(d, forward).abs() - self.length * 0.5).max(0.);
        x.hypot(z)
    }

    fn paint(&self, scene: &mut Scene) {
        let forward = v(self.forward);
        let side = V::Y.cross(forward);
        let anchor = v(self.at) + V::Y * 0.001;
        // Near the middle of an aisle a pair of bays can face one another.
        // Paint stays on this bay's own apron rather than bridging a gap.
        for sign in [-1., 1.] {
            scene.b.panel(
                Enamel,
                0xdcd8c5,
                anchor + side * (self.width * sign * 0.5),
                side * 0.057,
                forward * (-self.length),
            );
        }
        scene.b.panel(
            Enamel,
            0xc5c1aa,
            anchor - forward * (self.length * 0.5),
            side * self.width,
            forward * (-0.061),
        );
    }
}

pub(super) fn fit(scene: &mut Scene, f: &Feature, path: &[Point], width: f32) -> bool {
    if scene.inner.is_none()
        || f.kind != Kind::Road
        || f.tag("service") != "parking_aisle"
        || f.tag("surface") != "asphalt"
        || !(3.5..=6.5).contains(&width)
        || !path
            .iter()
            .all(|&p| (144.0..153.0).contains(&(v(p) - v(scene.center)).length()))
    {
        return false;
    }
    let length: f32 = path.windows(2).map(|p| (v(p[1]) - v(p[0])).length()).sum();
    if length < 30. {
        return false;
    }
    let half = width * 0.5;
    let outer = half + 5.09;
    let count = (length / 2.84).floor() as u32;
    let step = length / count as f32;
    let mut distance = 0.;
    let mut station = step * 0.5;
    for (i, pair) in path.windows(2).enumerate() {
        let (a, b) = (v(pair[0]), v(pair[1]));
        let (start, end) = (lateral(path, i), lateral(path, i + 1));
        let leg = (b - a).length();
        for side in [-1., 1.] {
            let offset = outer * side;
            let strip = [a, a + start * offset, b + end * offset, b];
            paving(
                &mut scene.b,
                Asphalt,
                0xe9e8e3,
                strip.map(|p| p - V::Y * 0.003),
            );
            let rims = [
                a + start * offset,
                a + start * (offset + side * 0.22),
                b + end * (offset + side * 0.22),
                b + end * offset,
            ];
            paving(
                &mut scene.b,
                Concrete,
                0xbab6aa,
                rims.map(|p| p - V::Y * 0.008),
            );
        }
        while station < distance + leg {
            let t = (station - distance) / leg;
            let point = a + (b - a) * t;
            let right = (start * (1. - t) + end * t).unit();
            for sign in [-1., 1.] {
                let nose = right * sign;
                scene.bays.push(Bay {
                    at: xz(point - nose * (half + 2.56)),
                    forward: xz(nose),
                    width: 2.42,
                    length: 4.62,
                    placement: "estimated_parking",
                    source_id: f.id.clone(),
                });
            }
            station += step;
        }
        distance += leg;
    }
    true
}

pub(super) fn select(scene: &mut Scene, map: &DistrictMap, trees: &[Point]) -> Vec<Bay> {
    let mut out = Vec::new();
    if scene.bays.is_empty() {
        return out;
    }
    let mut corridors = Vec::new();
    if let Some(anchor) = scene.anchors.get("b-block.arcade")
        && let Ok(at) = serde_json::from_value::<Point>(anchor["at"].clone())
        && let Some(near) = scene.entries.iter().min_by(|a, b| {
            (v(a.at) - v(at))
                .length()
                .total_cmp(&(v(b.at) - v(at)).length())
        })
    {
        corridors.push([at, near.at]);
    }
    let mut roads = Vec::new();
    for f in map.features.iter().filter(|f| f.hidden().is_none()) {
        let clearance = match f.kind {
            Kind::Path => 1.12,
            Kind::Road => super::public_realm::road_width(f).0 * 0.5,
            Kind::Building => 0.4,
            _ => continue,
        };
        for leg in f.points.windows(2) {
            roads.push((&f.id, leg[0], leg[1], clearance));
        }
        if f.kind == Kind::Building {
            roads.push((&f.id, *f.points.last().unwrap(), f.points[0], clearance));
        }
    }
    for bay in std::mem::take(&mut scene.bays) {
        // A circumscribed disc is conservative near bends and entries. The
        // actual car, including its mirrors, must fit inside the approved box.
        let margin = bay.width.hypot(bay.length) * 0.5;
        if trees.iter().any(|&p| bay.clearance(p) < 0.60)
            || scene
                .camera
                .is_some_and(|([x, _, z], _)| bay.clearance([x, z]) < 1.95)
            || scene.b.obstacles.iter().any(|&[x, z, u, w]| {
                bay.clearance([(x + u) * 0.5, (z + w) * 0.5]) < 0.5 * (x - u).hypot(z - w) + 0.28
            })
            || corridors
                .iter()
                .any(|p| geo::clearance(bay.at, p[0], p[1]) < margin + 1.95)
            || roads.iter().any(|&(id, a, b, clearance)| {
                *id != bay.source_id && geo::clearance(bay.at, a, b) < margin + clearance
            })
            || !out.iter().all(|other| bay.separate(other))
        {
            continue;
        }
        bay.paint(scene);
        out.push(bay);
    }
    out
}
