//! Local construction units are hundredths of a lot. Only the final
//! vertex conversion knows about the renderer-facing scale.

use crate::paint::Paint;
use crate::{Mesh, Vertex};

pub(crate) type P = [f32; 3];

pub(crate) fn add(a: P, b: P) -> P {
    [a[0] + b[0], a[1] + b[1], a[2] + b[2]]
}

fn sub(a: P, b: P) -> P {
    [a[0] - b[0], a[1] - b[1], a[2] - b[2]]
}

fn scale(a: P, k: f32) -> P {
    [a[0] * k, a[1] * k, a[2] * k]
}

fn cross(a: P, b: P) -> P {
    [
        a[1] * b[2] - a[2] * b[1],
        a[2] * b[0] - a[0] * b[2],
        a[0] * b[1] - a[1] * b[0],
    ]
}

fn unit([x, y, z]: P) -> P {
    let len = (x * x + y * y + z * z).sqrt();
    debug_assert!(len > 0.);
    [x / len, y / len, z / len]
}

fn light(paint: Paint, [x, y, z]: P) -> [u8; 4] {
    // NW sun, with a little blue skylight on the shaded faces.
    let key = (0.81 + 0.27 * (-0.54 * x + 0.80 * y + 0.38 * z)).clamp(0.54, 1.08);
    let cool = (1. - key).max(0.);
    let [_, r, g, b] = paint.to_be_bytes();
    [
        (f32::from(r) * key + 6. * cool) as u8,
        (f32::from(g) * key + 14. * cool) as u8,
        (f32::from(b) * key + 38. * cool) as u8,
        255,
    ]
}

pub(crate) const RING: [[f32; 2]; 8] = {
    const D: f32 = std::f32::consts::FRAC_1_SQRT_2;
    [
        [1., 0.],
        [D, D],
        [0., 1.],
        [-D, D],
        [-1., 0.],
        [-D, -D],
        [0., -1.],
        [D, -D],
    ]
};

#[derive(Default)]
pub(crate) struct Builder(Mesh);

impl Builder {
    pub(crate) fn finish(self) -> Mesh {
        self.0
    }

    /// A convex planar polygon. Vertices are shared within a face, not
    /// across faces: this preserves the hard lighting discontinuities.
    pub(crate) fn face<const N: usize>(&mut self, pts: [P; N], paint: Paint) {
        let normal = unit(cross(sub(pts[1], pts[0]), sub(pts[2], pts[0])));
        let color = light(paint, normal);
        let base = u16::try_from(self.0.vertices.len()).expect("lot exceeds 16-bit vertex budget");
        self.0.vertices.extend(pts.map(|p| Vertex {
            position: scale(p, 0.01),
            color,
        }));
        for i in 1..N as u16 - 1 {
            self.0.indices.extend([base, base + i, base + i + 1]);
        }
    }

    pub(crate) fn block(&mut self, [x, y, z]: P, [u, v, w]: P, paint: Paint) {
        debug_assert!(
            x < u && y < v && z < w,
            "inverted block: {x} {y} {z}, {u} {v} {w}"
        );
        self.face([[x, y, w], [u, y, w], [u, v, w], [x, v, w]], paint);
        self.face([[u, y, z], [x, y, z], [x, v, z], [u, v, z]], paint);
        self.face([[u, y, w], [u, y, z], [u, v, z], [u, v, w]], paint);
        self.face([[x, y, z], [x, y, w], [x, v, w], [x, v, z]], paint);
        self.face([[x, v, w], [u, v, w], [u, v, z], [x, v, z]], paint);
        self.face([[x, y, z], [u, y, z], [u, y, w], [x, y, w]], paint);
    }

    pub(crate) fn front(&mut self, [x, y, z]: P, width: f32, height: f32, paint: Paint) {
        self.face(
            [
                [x, y, z],
                [x + width, y, z],
                [x + width, y + height, z],
                [x, y + height, z],
            ],
            paint,
        );
    }

    /// Vertical eight-sided water tanks, pots, poles, tree trunks and hubs.
    pub(crate) fn drum(&mut self, [x, y, z]: P, r: f32, s: f32, h: f32, paint: Paint) {
        let bottom = RING.map(|[u, v]| [x + r * u, y, z + r * v]);
        let mut top = RING.map(|[u, v]| [x + s * u, y + h, z + s * v]);
        for i in 0..8 {
            let j = (i + 1) % 8;
            self.face([bottom[i], top[i], top[j], bottom[j]], paint);
        }
        top.reverse();
        self.face(top, paint);
        self.face(bottom, paint);
    }

    /// A square-section strut between arbitrary endpoints.
    pub(crate) fn rod(&mut self, from: P, to: P, width: f32, paint: Paint) {
        let axis = unit(sub(to, from));
        let reference = if axis[1].abs() > 0.9 {
            [1., 0., 0.]
        } else {
            [0., 1., 0.]
        };
        let u = scale(unit(cross(axis, reference)), width * 0.5);
        let v = cross(axis, u);
        let frame = |p| {
            [
                add(add(p, u), v),
                add(sub(p, u), v),
                sub(sub(p, u), v),
                add(sub(p, v), u),
            ]
        };
        let mut a = frame(from);
        let b = frame(to);
        for i in 0..4 {
            let j = (i + 1) % 4;
            self.face([a[i], a[j], b[j], b[i]], paint);
        }
        a.reverse();
        self.face(a, paint);
        self.face(b, paint);
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::paint::SLATE;

    #[test]
    fn solid_primitives_wind_outward() {
        for shape in 0..3 {
            let mut b = Builder::default();
            match shape {
                0 => b.block([-2., -1., -3.], [2., 1., 3.], SLATE),
                1 => b.drum([0., -2., 0.], 2., 1., 4., SLATE),
                _ => b.rod([-2., -1., -3.], [2., 1., 3.], 1., SLATE),
            }
            let m = b.finish();
            for tri in m.indices.as_chunks::<3>().0 {
                let [a, b, c] = tri.map(|i| m.vertices[usize::from(i)].position);
                let n = cross(sub(b, a), sub(c, a));
                let out = a[0] * n[0] + a[1] * n[1] + a[2] * n[2];
                assert!(out > 0., "inward triangle for shape {shape}");
            }
        }
    }
}
