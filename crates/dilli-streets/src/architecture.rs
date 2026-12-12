//! Keep mapped outlines separate from inferred facade dressing. The outer
//! roof line stays on the source vertices, including recesses in the arc.
use super::geo::{self, v, xz};
use super::mesh::{Builder, Dice, V};
use super::{Facade, Feature, Material, Material::*, Point, Scene};
use serde_json::{Value, json};

const B_BLOCK: &str = "way/125439746";
const WALKWAY: f32 = 3.65;
const SOFFIT: f32 = 4.42;
const FLOOR: f32 = 0.068;

fn height(f: &Feature) -> (f32, &'static str) {
    if let Some(h) = f.metres("height").filter(|h| *h <= 800.) {
        return (h, "tagged_height");
    }
    if let Some(levels) = f.metres("building:levels").filter(|l| *l <= 160.) {
        return (levels * 3.35 + 0.25, "estimated_from_levels");
    }
    (8.4, "estimated_unmeasured")
}

fn wall(
    b: &mut Builder,
    pts: &[Point],
    bottom: f32,
    top: f32,
    inward: bool,
    mat: Material,
    tint: u32,
) {
    let sign = if (geo::area(pts) > 0.) ^ inward {
        -1.
    } else {
        1.
    };
    for (p, q) in pts.iter().zip(pts.iter().cycle().skip(1)) {
        let (a, c) = (v(*p), v(*q));
        if (c - a).length() < 0.01 {
            continue;
        }
        b.panel(
            mat,
            tint,
            (a + c) * 0.5 + V::Y * ((top + bottom) * 0.5),
            (c - a) * sign,
            V::Y * (top - bottom),
        );
    }
}

// A verified arcade is identified explicitly, never just by a plausible
// radius. Find its longest connected park-facing band, preserving setbacks.
fn frontage(pts: &[Point], center: V) -> Vec<usize> {
    let radius = |i: usize| (v(pts[i]) - center).length();
    let min = (0..pts.len()).map(radius).fold(f32::MAX, f32::min);
    let close = |i: usize| radius(i) < min + 7.6;
    let Some(start) = (0..pts.len()).find(|&i| !close(i)) else {
        return vec![];
    };
    let mut run = Vec::new();
    let mut best = Vec::new();
    for n in 1..=pts.len() {
        let i = (start + n) % pts.len();
        if close(i) {
            run.push(i);
        } else if run.len() > best.len() {
            best = std::mem::take(&mut run);
        } else {
            run.clear();
        }
    }
    best
}

pub(super) fn building(scene: &mut Scene, f: &Feature) -> Result<Value, String> {
    let roof = geo::ring(&f.points)?;
    let (height, basis) = height(f);
    let center = v(scene.center);
    let indices = if (f.id == B_BLOCK || f.facade == Facade::Colonnade) && height >= 8. {
        frontage(&roof, center)
    } else {
        Vec::new()
    };
    let mut footprint = roof.clone();
    let arcade = indices.len() > 2;
    let (tint, mat) = if arcade {
        (0xfffefa, Plaster)
    } else {
        (0xd9d4c8, Plaster)
    };
    let mut fitted = Value::Null;
    if arcade {
        let mut front = Vec::new();
        for &i in &indices {
            let p = v(roof[i]);
            let back = p + (p - center).unit() * WALKWAY;
            footprint[i] = xz(back);
            front.push(p);
        }
        wall(&mut scene.b, &footprint, -0.03, SOFFIT, false, mat, tint);
        wall(&mut scene.b, &roof, SOFFIT, height, false, mat, tint);
        fitted = arcade_detail(scene, &front, height, f.id == B_BLOCK);
    } else {
        wall(&mut scene.b, &roof, -0.03, height, false, mat, tint);
    }
    for hole in &f.holes {
        wall(
            &mut scene.b,
            &geo::ring(hole)?,
            -0.03,
            height,
            true,
            mat,
            tint,
        );
    }
    geo::surface(&mut scene.b, &roof, &f.holes, height, Concrete, 0xc8c5bd)?;
    let state = if arcade {
        "fitted_colonnade"
    } else {
        "unknown"
    };
    scene
        .buildings
        .push(json!({"id":f.id,"outer":footprint,"holes":f.holes,
        "height_m":height,"height_basis":basis,"facade":state}));
    Ok(
        json!({"status":"mapped","height_m":height,"height_basis":basis,"source_facade":f.facade,
        "roof_outline":roof,"facade":state,"fitting":fitted}),
    )
}

#[derive(Clone, Copy)]
struct Frame {
    p: V,
    normal: V,
}

impl Frame {
    fn at(self, x: f32, y: f32, z: f32) -> V {
        self.p + V::Y.cross(self.normal) * x + V::Y * y + self.normal * z
    }
    fn block(self, b: &mut Builder, m: Material, color: u32, center: V, size: V) {
        b.prism(
            m,
            color,
            self.at(center.0, center.1, center.2),
            size,
            self.normal,
        );
    }
    fn face(self, b: &mut Builder, m: Material, color: u32, center: V, w: f32, h: f32) {
        b.panel(
            m,
            color,
            self.at(center.0, center.1, center.2),
            V::Y.cross(self.normal) * w,
            V::Y * h,
        );
    }
}

fn shaft(b: &mut Builder, frame: Frame) {
    let at = |y| frame.p + V::Y * y;
    let ring = |b: &mut Builder, y: f32, h: f32, r: f32, tint: u32| {
        b.rod(Plaster, tint, at(y), at(y + h), r, 24)
    };
    frame.block(
        b,
        Concrete,
        0x847f76,
        V(0., FLOOR + 0.065, 0.),
        V(0.90, 0.13, 0.90),
    );
    frame.block(
        b,
        Plaster,
        0xebe8dc,
        V(0., FLOOR + 0.165, 0.),
        V(0.79, 0.076, 0.79),
    );
    ring(b, 0.26, 0.12, 0.376, 0xe3dfd2);
    ring(b, 0.374, 0.06, 0.324, 0xf0efea);
    b.frustum(Plaster, 0xfffefa, at(0.427), at(4.037), [0.286, 0.247], 28);
    ring(b, 3.984, 0.045, 0.296, 0xe9e7df);
    ring(b, 4.035, 0.112, 0.301, 0xf7f6f1);
    ring(b, 4.144, 0.054, 0.344, 0xf6f5ef);
    ring(b, 4.195, 0.070, 0.384, 0xfffefa);
    frame.block(
        b,
        Plaster,
        0xf3f1eb,
        V(0., 4.341, 0.),
        V(0.824, 0.162, 0.824),
    );
    let V(x, _, z) = frame.p;
    b.obstacles.push([x - 0.43, z - 0.43, x + 0.43, z + 0.43]);
}

/// Recessed dark display glazing and bronze/aluminium frames, deliberately
/// without invented commercial branding or signs from photographs.
fn display(b: &mut Builder, f: Frame, w: f32, style: u32) {
    let paint = [0x2d302e, 0x544435, 0x343d41, 0x282829][style as usize % 4];
    f.block(b, Concrete, 0x777571, V(0., 0.142, 0.06), V(w, 0.17, 0.21));
    f.block(b, Steel, paint, V(0., 1.58, 0.058), V(w, 2.82, 0.13));
    let cols = (w / 1.12).round().max(2.) as u32;
    let span = w / cols as f32;
    for k in 0..cols {
        let x = -w * 0.5 + span * (k as f32 + 0.5);
        let shade = [0x25383d, 0x304446, 0x263337, 0x3c4644][(k + style) as usize % 4];
        f.face(b, Glass, shade, V(x, 1.52, 0.126), span - 0.06, 2.50);
        f.face(b, Glass, 0x243439, V(x, 3.675, 0.111), span - 0.079, 0.45);
        f.block(
            b,
            Aluminium,
            0x625c52,
            V(x + span * 0.5 - 0.016, 1.96, 0.14),
            V(0.032, 3.52, 0.055),
        );
        if k == cols / 2 {
            f.block(
                b,
                Aluminium,
                0xbcad88,
                V(x - span * 0.38, 1.12, 0.19),
                V(0.032, 0.58, 0.052),
            );
        }
    }
    f.block(b, Enamel, 0x242526, V(0., 3.19, 0.18), V(w, 0.50, 0.34));
    for x in [-w * 0.5, w * 0.5] {
        f.block(b, Plaster, 0xf3eee2, V(x, 2.18, 0.14), V(0.20, 4.32, 0.30));
    }
}

fn upper_window(b: &mut Builder, f: Frame, w: f32, h: f32, style: u32) {
    let width = (w - 0.55).clamp(1.28, 2.46);
    let cy = h - 2.67;
    let glass = [0x465153, 0x485253, 0x3b484c, 0x56605f][style as usize % 4];
    f.block(
        b,
        Plaster,
        0xdedbd1,
        V(0., cy, 0.025),
        V(width + 0.18, 1.91, 0.10),
    );
    f.face(b, Glass, glass, V(0., cy, 0.081), width, 1.69);
    for i in 0..=4 {
        let x = width * (i as f32 * 0.25 - 0.5);
        let a = if i % 2 == 0 { 0.069 } else { 0.036 };
        f.block(b, Plaster, 0xfdfdfb, V(x, cy, 0.111), V(a, 1.79, 0.068));
    }
    for i in 0..=3 {
        let y = cy + 1.69 * (i as f32 / 3. - 0.5);
        f.block(
            b,
            Plaster,
            0xf8f7f4,
            V(0., y, 0.117),
            V(width + 0.02, if i == 2 { 0.11 } else { 0.046 }, 0.067),
        );
    }
    for sign in [-1., 1.] {
        f.block(
            b,
            Plaster,
            0xfffdf9,
            V(0., cy + sign * 0.949, 0.1),
            V(width + 0.30, 0.10, 0.24),
        );
    }
    // A perforated spandrel, rendered as shaded diamond-shaped recesses.
    let count = ((width + 0.05) / 0.157).round() as u32;
    let right = V::Y.cross(f.normal);
    for row in 0..3 {
        for col in 0..count {
            let x = width * ((col as f32 + 0.5 + (row % 2) as f32 * 0.45) / count as f32 - 0.5);
            let p = f.at(x, cy - 1.15 - row as f32 * 0.141, 0.026);
            b.panel(
                Concrete,
                0x777872,
                p,
                (right + V::Y) * 0.061,
                (V::Y - right) * 0.061,
            );
        }
    }
}

/// Treat the source polyline as the authoritative roof edge. Ornament is
/// placed by arc length, including re-entrant steps instead of bridging them.
fn sample(path: &[V], mut distance: f32, center: V) -> Frame {
    for segment in path.windows(2) {
        let delta = segment[1] - segment[0];
        if distance <= delta.length() {
            let p = segment[0] + delta.unit() * distance;
            return Frame {
                p,
                normal: (center - p).unit(),
            };
        }
        distance -= delta.length();
    }
    let p = path[path.len() - 1];
    Frame {
        p,
        normal: (center - p).unit(),
    }
}

fn arcade_detail(scene: &mut Scene, path: &[V], height: f32, known_b: bool) -> Value {
    let center = v(scene.center);
    let b = &mut scene.b;
    let length = path.windows(2).map(|a| (a[1] - a[0]).length()).sum::<f32>();
    let columns = if known_b {
        65
    } else {
        (length / 2.45).round().max(3.) as u32
    };
    let mut dice = Dice(125439746);
    for edge in path.windows(2) {
        let (a, c) = (edge[0], edge[1]);
        let (na, nc) = ((center - a).unit(), (center - c).unit());
        let (behind_a, behind_c) = (a - na * WALKWAY, c - nc * WALKWAY);
        let dir = (c - a).unit();
        let mut normal = dir.cross(V::Y);
        if (normal + na).length() < 1. {
            normal = normal * (-1.);
        }
        let len = (c - a).length();
        let frame = Frame {
            p: (a + c) * 0.5,
            normal,
        };
        // Continuous shaded soffit and granite pedestrian apron.
        let corners = [a, c, behind_c, behind_a].map(|p| p + V::Y * SOFFIT);
        let mut underside = corners;
        if (corners[1] - corners[0]).cross(corners[3] - corners[0]).1 > 0. {
            underside.reverse();
        }
        if (corners[1] - corners[0])
            .cross(corners[3] - corners[0])
            .length()
            > 0.01
        {
            b.face(Plaster, 0xeae7df, underside);
        }
        for (from, to, h, col, mat) in [
            (-WALKWAY, 4.35, FLOOR, 0xf1eee8, Pavers),
            (-0.64, -0.51, FLOOR + 0.004, 0x747575, Concrete),
            (0.52, 0.65, FLOOR + 0.004, 0x747575, Concrete),
            (4.15, 4.45, FLOOR + 0.005, 0xd9b4a2, Sandstone),
        ] {
            geo::paving(
                b,
                mat,
                col,
                [a + na * from, a + na * to, c + nc * to, c + nc * from].map(|p| p + V::Y * h),
            );
        }
        // Ground and raised kerb are distinct surfaces. Join them, including
        // the sides of radial recesses, so the pavement never floats.
        let (mut start, mut end) = (a + na * 4.45, c + nc * 4.45);
        if ((end - start).unit().cross(V::Y) + normal).length() < 1. {
            std::mem::swap(&mut start, &mut end);
        }
        b.panel(
            Sandstone,
            0xcba899,
            (start + end) * 0.5 + V::Y * 0.023,
            end - start,
            V::Y * 0.10,
        );
        for (y, thickness, depth) in [
            (4.48, 0.14, 0.46),
            (4.67, 0.32, 0.18),
            (4.87, 0.06, 0.27),
            (5.03, 0.14, 0.43),
            (height - 1.46, 0.075, 0.20),
            (height - 1.27, 0.16, 0.42),
            (height - 1.12, 0.074, 0.52),
        ] {
            frame.block(
                b,
                Plaster,
                0xfbf9f2,
                V(0., y, 0.027),
                V(len + 0.037, thickness, depth),
            );
        }
        let back = Frame {
            p: (behind_a + behind_c) * 0.5,
            normal,
        };
        let width = (behind_c - behind_a).length();
        if len > 1.6 && (normal + na).length() > 1.75 {
            let bays = (len / 3.15).round().max(1.) as u32;
            for k in 0..bays {
                let x = len * ((k as f32 + 0.5) / bays as f32 - 0.5);
                let at = Frame {
                    p: frame.at(x, 0., 0.),
                    normal,
                };
                upper_window(b, at, len / bays as f32, height, dice.next());
                at.block(
                    b,
                    Plaster,
                    0xfffcf9,
                    V(len / (2. * bays as f32), height - 3.08, 0.057),
                    V(0.19, 3.62, 0.16),
                );
            }
            display(b, back, width, dice.next());
        }
        let rail_span = (len / 0.174).ceil() as u32;
        for y in [height - 1.03, height - 0.18] {
            frame.block(
                b,
                Steel,
                0x323835,
                V(0., y, 0.19),
                V(len + 0.02, 0.04, 0.034),
            );
        }
        for i in 0..rail_span {
            frame.block(
                b,
                Steel,
                0x393b39,
                V(
                    len * (i as f32 / rail_span as f32 - 0.5),
                    height - 0.60,
                    0.19,
                ),
                V(0.016, 0.86, 0.017),
            );
        }
    }
    for i in 0..columns {
        let distance = 0.54 + (length - 1.08) * i as f32 / (columns - 1) as f32;
        let mut frame = sample(path, distance, center);
        frame.p = frame.at(0., 0., -0.23);
        let start = b.batches[Plaster as usize].uvs.len();
        shaft(b, frame);
        // Adjacent columns have different weathering; flat walls retain
        // continuous UVs. This does not alter the source outline or layout.
        for uv in &mut b.batches[Plaster as usize].uvs[start..] {
            uv[0] += (i as f32 * 0.618_034).fract();
            uv[1] += (i as f32 * 0.414_214).fract();
        }
    }
    for i in 0..((length - 5.) / 2.8) as u32 {
        let frame = sample(path, i as f32 * 2.8 + 2.5, center);
        if i % 7 == 0 {
            scene.trees.push(xz(frame.at(0., 0., 4.98)));
            continue;
        }
        if (i % 7) > 3 {
            continue;
        }
        let p = frame.at(0., 0., 4.01);
        b.rod(
            Enamel,
            0x98574a,
            p + V::Y * FLOOR,
            p + V::Y * 0.78,
            0.098,
            12,
        );
        for h in [0.14, 0.68] {
            b.rod(
                Enamel,
                0xb67060,
                p + V::Y * h,
                p + V::Y * (h + 0.046),
                0.126,
                12,
            );
        }
        b.obstacles
            .push([p.0 - 0.12, p.2 - 0.12, p.0 + 0.12, p.2 + 0.12]);
    }
    if known_b || scene.camera.is_none() {
        let eye = sample(path, length * 0.116, center).at(0., 1.65, 8.4);
        let look = sample(path, length * 0.215, center).at(0., 3.20, 0.1);
        scene.camera = Some((eye.array(), look.array()));
    }
    json!({"method":"fitted_to_source_rim","arc_length_m":length,"columns":columns,
        "setback_m":WALKWAY,"soffit_m":SOFFIT,"dimensions":"estimated","positions":"arc-length interpolation",
        "references":if known_b {vec![
        "https://commons.wikimedia.org/wiki/File:Connaught_Place,_B_Block_at_night,_Delhi.jpg",
        "https://www.hindustantimes.com/cities/delhi-news/delhiwale-a-column-of-cp-columns-part-ii-101758736705150.html"
        ]}else{Vec::new()}})
}
