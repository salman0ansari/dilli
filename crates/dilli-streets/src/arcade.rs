//! An arcade is fitted to the supplied vertices, never to an ideal circle.
use super::geo::{self, v, xz};
use super::mesh::{Builder, Dice, V, linear};
use super::{Material, Material::*, Point, Scene};
use serde_json::{Value, json};

mod palika_side;
pub(super) use palika_side::draw as palika_relief;

pub(super) const WALKWAY: f32 = 3.65;
pub(super) const SOFFIT: f32 = 4.42;
const FLOOR: f32 = 0.068;

pub(super) struct Arcade {
    rim: Vec<V>,
    miters: Vec<V>,
    sign: f32,
    length: f32,
}

impl Arcade {
    // Offset opposite edges in parallel even where the public frontage
    // steps back. A radial-only shift pinches the walkway at those returns.
    pub fn fit(roof: &[Point], indices: &[usize], center: V) -> Self {
        let sign = if geo::area(roof) > 0. { -1. } else { 1. };
        let points: Vec<_> = indices.iter().map(|i| roof[*i]).collect();
        let rim: Vec<_> = points.iter().copied().map(v).collect();
        let length = rim.windows(2).map(|e| (e[1] - e[0]).length()).sum();
        let mut miters: Vec<_> = (0..points.len())
            .map(|i| geo::lateral(&points, i) * sign)
            .collect();
        // A narrow or concave outlier must not invert an offset segment.
        // Preserve the actual footprint and fall back locally for its inset.
        for i in 1..rim.len() {
            let edge = rim[i] - rim[i - 1];
            let normal = (miters[i] - miters[i - 1]).length();
            if edge.length() < normal * 4.5 {
                for j in [i - 1, i] {
                    miters[j] = (center - rim[j]).unit();
                }
            }
        }
        Self {
            rim,
            miters,
            sign,
            length,
        }
    }

    /// Independently mapped parcels use the same displacement at a shared
    /// vertex. Without this small correction a sliver of sky is visible at
    /// each party wall between two different edge normals.
    pub fn align_ends(&mut self, center: V) {
        let last = self.rim.len() - 1;
        for i in [0, last] {
            self.miters[i] = (center - self.rim[i]).unit();
        }
    }

    pub fn offset(&self, i: usize, amount: f32) -> V {
        self.rim[i] + self.miters[i] * amount
    }

    fn sample(&self, mut distance: f32) -> Frame {
        let last = self.rim.len() - 2;
        for (i, segment) in self.rim.windows(2).enumerate() {
            let delta = segment[1] - segment[0];
            if distance <= delta.length() || i == last {
                let dir = delta.unit();
                return Frame {
                    p: segment[0] + dir * distance.clamp(0., delta.length()),
                    normal: dir.cross(V::Y) * self.sign,
                };
            }
            distance -= delta.length();
        }
        unreachable!("a fitted arcade has at least two vertices")
    }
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

// Original unlit pendant, not a surveyed fitting. Keep the canopy embedded
// in the soffit and use a closed profile: no floating supports, coplanar
// decals, emissive materials, extra light nodes or ground obstacles.
const LANTERN_WIDTH: f32 = 0.44;
const LANTERN_DROP: f32 = 0.88;

fn lantern(b: &mut Builder, mount: Frame) {
    let square = |drop: f32, r: f32| {
        [(-r, -r), (r, -r), (r, r), (-r, r)].map(|(x, z)| mount.at(x, SOFFIT - drop, z))
    };
    let metal = 0x343232;
    let brass = 0xb18b55;
    let framed_diffuser = None; // A framed diffuser in place of an opaque painted band.
    let mut upper = square(-0.025, 0.119);
    b.face(Enamel, metal, [upper[3], upper[2], upper[1], upper[0]]);
    // A ceiling rose, short stem, hipped cap, tapered body and finial.
    for (drop, r, paint) in [
        (0.041, 0.119, Some(metal)),
        (0.073, 0.074, Some(0x735131)),
        (0.107, 0.030, Some(brass)),
        (0.224, 0.030, Some(metal)),
        (0.256, 0.079, Some(brass)),
        (0.337, LANTERN_WIDTH * 0.5, Some(0x383941)),
        (0.367, LANTERN_WIDTH * 0.5, Some(metal)),
        (0.399, 0.182, Some(brass)),
        (0.728, 0.152, framed_diffuser),
        (0.749, 0.156, Some(metal)),
        (0.771, 0.156, Some(brass)),
        (0.797, 0.129, Some(metal)),
        (0.847, 0.051, Some(0xe6d2ac)),
        (LANTERN_DROP, 0.030, Some(brass)),
    ] {
        let lower = square(drop, r);
        for i in 0..4 {
            let j = (i + 1) % 4;
            let side = [upper[i], upper[j], lower[j], lower[i]];
            if let Some(tint) = paint {
                b.face(Enamel, tint, side);
                continue;
            }
            // A shallow reveal, wide enough to survive the compressed
            // district import. Its outer edge is shared by both rims.
            let pane = |rim: [V; 4], u: f32| rim[i] + (rim[j] - rim[i]) * u;
            let high = square(0.427, 0.169);
            let low = square(0.699, 0.141);
            let glass = [
                pane(high, 0.108),
                pane(high, 0.892),
                pane(low, 0.892),
                pane(low, 0.108),
            ];
            for k in 0..4 {
                let n = (k + 1) % 4;
                b.face(Enamel, metal, [side[k], side[n], glass[n], glass[k]]);
            }
            // A little warm shade below the cap, still entirely unlit.
            let start = b.batches[Enamel as usize].colors.len();
            b.face(Enamel, 0xfff4dd, glass);
            b.batches[Enamel as usize].colors[start..start + 2].fill(linear(0xd6b68a));
        }
        upper = lower;
    }
    b.face(Enamel, metal, upper);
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

// Unlettered painted shop boards. Keep the old envelope, with joints at
// existing mullions rather than a continuous strip up to 38 metres long.
fn fascia(b: &mut Builder, f: Frame, w: f32, cols: u32, style: u32) {
    let (paint, trim, pitch) = match (style >> 8) & 3 {
        0 => (0x213d39, 0xbaa474, 4),
        1 => (0x4b342a, 0xd2b581, 5),
        2 => (0x2a303c, 0x9fa7a5, 3),
        _ => (0x233735, 0xad8860, 3),
    };
    let pieces = cols.div_ceil(pitch);
    let seam = |i: u32| {
        let bay = u64::from(i) * u64::from(cols) / u64::from(pieces);
        w * (bay as f32 / cols as f32 - 0.5)
    };
    for k in 0..pieces {
        let contour = |inset: f32, y: f32, depth: f32| {
            let left = seam(k) + inset;
            let right = seam(k + 1) - inset;
            [
                f.at(left, 3.19 - y, depth),
                f.at(right, 3.19 - y, depth),
                f.at(right, 3.19 + y, depth),
                f.at(left, 3.19 + y, depth),
            ]
        };
        let back = contour(0., 0.25, 0.01);
        let front = contour(0., 0.25, 0.35);
        let rim = contour(0.058, 0.217, 0.35);
        let panel = contour(0.112, 0.177, 0.272);
        b.face(Enamel, paint, [back[3], back[2], back[1], back[0]]);
        for i in 0..4 {
            let j = (i + 1) % 4;
            if i == 0 || i == 2 || (i == 1 && k + 1 == pieces) || (i == 3 && k == 0) {
                b.face(Enamel, paint, [back[i], back[j], front[j], front[i]]);
            }
            b.face(Enamel, trim, [front[i], front[j], rim[j], rim[i]]);
            if i == 0 || i == 2 {
                b.face(Enamel, 0x423d35, [rim[i], rim[j], panel[j], panel[i]]);
            }
        }
        // A few pressed louvres in the recess. Connect each fold to the
        // adjacent reveal, not an overlay that can fight at grazing angles.
        let folded = pitch == 3 && (k + (style >> 8)) % 2 == 1;
        let strips = if folded { 6 } else { 1 };
        let mut low = [rim[0], panel[0], panel[1], rim[1]];
        for row in 1..=strips {
            let ridge = folded && row % 2 == 1;
            let depth = if ridge { 0.294 } else { 0.272 };
            let t = row as f32 / strips as f32 * 2. - 1.;
            let ends = contour(0.058, 0.217 * t, 0.35);
            let centre = contour(0.112, 0.177 * t, depth);
            let high = [ends[3], centre[3], centre[2], ends[2]];
            for i in 0..3 {
                let tone = if i != 1 {
                    0x423d35
                } else if ridge {
                    0x242823
                } else {
                    paint
                };
                b.face(Enamel, tone, [low[i], low[i + 1], high[i + 1], high[i]]);
            }
            low = high;
        }
    }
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
        f.face(b, DisplayGlass, shade, V(x, 1.52, 0.126), span - 0.06, 2.50);
        f.face(b, Glass, 0x243439, V(x, 3.675, 0.111), span - 0.079, 0.45);
        f.block(
            b,
            Aluminium,
            0x625c52,
            V(x + span * 0.5 - 0.016, 1.96, 0.14),
            V(0.032, 3.52, 0.055),
        );
        if k == cols / 2 {
            let pull_x = x - span * 0.38;
            f.block(
                b,
                Aluminium,
                0xbcad88,
                V(pull_x, 1.12, 0.19),
                V(0.032, 0.58, 0.052),
            );
            // The grip's back is 38 mm off the pane. Seat two bronze
            // standoffs through it, overlapping both ends enough to survive
            // the compressed scene import. Neither projects past the grip.
            for y in [0.905, 1.335] {
                f.block(
                    b,
                    Aluminium,
                    0x756647,
                    V(pull_x, y, 0.128),
                    V(0.052, 0.052, 0.022),
                );
                f.block(
                    b,
                    Aluminium,
                    0xaa966e,
                    V(pull_x, y, 0.145),
                    V(0.024, 0.026, 0.060),
                );
            }
        }
    }
    fascia(b, f, w, cols, style);
    if style.is_multiple_of(5) {
        // Unbranded alternate surface treatment. No tenant is implied.
        f.block(
            b,
            Shutter,
            0x8b9190,
            V(0., 1.54, 0.258),
            V(w - 0.14, 2.64, 0.057),
        );
        f.block(
            b,
            Steel,
            0x565b59,
            V(0., 0.226, 0.288),
            V(w - 0.12, 0.074, 0.092),
        );
    }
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
    // Stagger the blind heights deterministically without consuming any
    // extra samples from the street's layout stream.
    if style & 7 < 4 {
        let shade_h = [0.18, 0.31, 0.58, 0.77][((style >> 4) & 3) as usize];
        let shade = [0x827664, 0x6a726a, 0x656767, 0x998d77][((style >> 6) & 3) as usize];
        let side = if style & 0x100 == 0 { -1. } else { 1. };
        let y = cy + 0.84;
        f.face(
            b,
            Concrete,
            shade,
            V(width * 0.25 * side, y - shade_h * 0.5, 0.09),
            width * 0.49,
            shade_h,
        );
        for j in 1..=(shade_h / 0.080) as u32 {
            f.face(
                b,
                Steel,
                0x414641,
                V(width * 0.25 * side, y - 0.079 * j as f32, 0.097),
                width * 0.49,
                0.014,
            );
        }
    }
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
    // The upper spandrel is fitted, not an individually surveyed jali.
    // Eight-sided shadow recesses read at street scale; the upper and lower
    // edges of the recess use different tints to give the screen depth.
    let count = (width / 0.218).round().max(3.) as usize;
    let right = V::Y.cross(f.normal);
    let batch = &mut b.batches[Concrete as usize];
    for row in 0..3 {
        for col in 0..count - (row % 2) {
            let x = width * ((col as f32 + 0.5 + (row % 2) as f32 * 0.5) / count as f32 - 0.5);
            let p = f.at(x, cy - 1.16 - row as f32 * 0.163, 0.036);
            let base = batch.positions.len() as u32;
            for [dx, dy] in [
                [-0.71, -0.71],
                [0., -1.],
                [0.71, -0.71],
                [1., 0.],
                [0.71, 0.71],
                [0., 1.],
                [-0.71, 0.71],
                [-1., 0.],
            ] {
                let tint = if dy > 0. { 0x383c3b } else { 0x797d76 };
                batch.vertex(
                    p + right * (dx * 0.068) + V::Y * (dy * 0.064),
                    f.normal,
                    right,
                    [x + dx * 0.03, dy * 0.03],
                    linear(tint),
                );
            }
            for k in 1..7 {
                batch.indices.extend([base, base + k, base + k + 1]);
            }
        }
    }
    f.block(
        b,
        Plaster,
        0xf1efe2,
        V(0., cy - 1.672, 0.048),
        V(width + 0.17, 0.105, 0.192),
    );
}

pub(super) fn arcade_detail(
    scene: &mut Scene,
    arc: &Arcade,
    height: f32,
    label: Option<&str>,
) -> Value {
    let b = &mut scene.b;
    let length = arc.length;
    let columns = if label.is_some() {
        65
    } else {
        (length / 2.34).round().max(2.) as u32
    };
    let mut pendants = Vec::new();
    let mut dice = Dice(if label == Some("A Block") {
        8_478_230
    } else {
        125_439_746
    });
    for (idx, edge) in arc.rim.windows(2).enumerate() {
        let (a, c) = (edge[0], edge[1]);
        let (na, nc) = (arc.miters[idx], arc.miters[idx + 1]);
        let (behind_a, behind_c) = (arc.offset(idx, -WALKWAY), arc.offset(idx + 1, -WALKWAY));
        let normal = (c - a).unit().cross(V::Y) * arc.sign;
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
            // Dress only a short sample of the B Block approach. These are
            // illustrative ceiling centres, not mapped point features or a
            // claim about the actual spacing in either arcade.
            if label == Some("B Block")
                && (1..=7).contains(&idx)
                && len > 4.
                && (na - nc).length() < 0.5
            {
                let p = (a + c + behind_a + behind_c) * 0.25;
                lantern(b, Frame { p, normal });
                pendants.push(xz(p));
            }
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
        // Slabbed apron behind the fitted parking asphalt. Draw joints
        // slightly lower than the asphalt, not over it, at map overlaps.
        if len > 1.4 && (na - nc).length() < 0.8 {
            let strip = |u: f32, t: f32| a + (c - a) * t + (na * (1. - t) + nc * t) * u;
            let at = |u0: f32, u1: f32, t0: f32, t1: f32, y: f32| {
                [strip(u0, t0), strip(u1, t0), strip(u1, t1), strip(u0, t1)].map(|p| p + V::Y * y)
            };
            geo::paving(b, Concrete, 0xd9d6c9, at(4.45, 12.25, 0., 1., -0.012));
            for z in [4.62, 7.36, 10.09] {
                geo::paving(b, Concrete, 0x77756e, at(z, z + 0.017, 0., 1., -0.008));
            }
            let slabs = (len / 2.9).round().max(1.) as usize;
            for k in 0..slabs {
                let t = k as f32 / slabs as f32;
                geo::paving(
                    b,
                    Concrete,
                    0x726f68,
                    at(4.48, 12.25, t, t + 0.017 / len, -0.008),
                );
            }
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
        if len > 1.6 {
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
            if width > 1.5 {
                display(b, back, width, dice.next());
            }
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
        let distance = if label.is_some() {
            0.54 + (length - 1.08) * i as f32 / (columns - 1) as f32
        } else {
            // Half a local pitch at shared parcel endpoints avoids paired shafts.
            (i as f32 + 0.5) * length / columns as f32
        };
        let mut frame = arc.sample(distance);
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
        let frame = arc.sample(i as f32 * 2.8 + 2.5);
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
    if label == Some("B Block") || scene.camera.is_none() {
        let eye = arc.sample(length * 0.116).at(0., 1.65, 8.4);
        let look = arc.sample(length * 0.215).at(0., 3.10, 3.45);
        scene.camera = Some((eye.array(), look.array()));
    }
    let mut detail = json!({"method":"fitted_to_source_rim","arc_length_m":length,"columns":columns,
        "setback_m":WALKWAY,"soffit_m":SOFFIT,"dimensions":"estimated","positions":"arc-length interpolation",
        "references":if label.is_some() {vec![
        if label==Some("B Block"){"https://commons.wikimedia.org/wiki/File:Connaught_Place,_B_Block_at_night,_Delhi.jpg"} else {"https://duac.org.in/Upload/City%20Level%20Studies/Transport%20studies/653965875707532.pdf#page=31"},
        "https://www.hindustantimes.com/cities/delhi-news/delhiwale-a-column-of-cp-columns-part-ii-101758736705150.html"
        ]}else{Vec::new()}});
    if !pendants.is_empty() {
        detail["pendants"] = json!({
            "kind":"unlit_arcade_lantern",
            "placement":"illustrative",
            "dimensions":"illustrative",
            "centres_xz_m":pendants,
            "width_m":LANTERN_WIDTH,
            "drop_m":LANTERN_DROP,
            "clearance_m":SOFFIT-LANTERN_DROP-FLOOR
        });
    }
    detail
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn pendant_reaches_soffit_without_blocking_the_arcade() {
        let mut b = Builder::new();
        lantern(
            &mut b,
            Frame {
                p: V(0., 0., 0.),
                normal: V::Z,
            },
        );
        let vertices = &b.batches[Enamel as usize].positions;
        assert!(b.obstacles.is_empty());
        let bottom = vertices.iter().map(|p| p[1]).fold(f32::INFINITY, f32::min);
        assert!((bottom - (SOFFIT - LANTERN_DROP)).abs() < 0.0001);
        assert!(vertices.iter().any(|p| p[1] > SOFFIT));
        assert!(vertices.iter().all(|p| {
            p[1] >= SOFFIT - LANTERN_DROP
                && p[1] - FLOOR > 3.4
                && p[0].abs().max(p[2].abs()) <= LANTERN_WIDTH * 0.5
        }));
    }
}
