use super::{Batch, Bounds, Material};
use std::f32::consts::TAU;
use std::ops::{Add, Mul, Sub};

#[derive(Clone, Copy, Debug)]
pub(super) struct V(pub f32, pub f32, pub f32);

impl Add for V {
    type Output = Self;
    fn add(self, rhs: Self) -> Self {
        Self(self.0 + rhs.0, self.1 + rhs.1, self.2 + rhs.2)
    }
}

impl Sub for V {
    type Output = Self;
    fn sub(self, rhs: Self) -> Self {
        Self(self.0 - rhs.0, self.1 - rhs.1, self.2 - rhs.2)
    }
}

impl Mul<f32> for V {
    type Output = Self;
    fn mul(self, rhs: f32) -> Self {
        Self(self.0 * rhs, self.1 * rhs, self.2 * rhs)
    }
}

impl V {
    pub const X: Self = Self(1., 0., 0.);
    pub const Y: Self = Self(0., 1., 0.);
    pub const Z: Self = Self(0., 0., 1.);

    pub fn cross(self, rhs: Self) -> Self {
        Self(
            self.1 * rhs.2 - self.2 * rhs.1,
            self.2 * rhs.0 - self.0 * rhs.2,
            self.0 * rhs.1 - self.1 * rhs.0,
        )
    }

    pub fn length(self) -> f32 {
        (self.0 * self.0 + self.1 * self.1 + self.2 * self.2).sqrt()
    }

    pub fn unit(self) -> Self {
        self * self.length().recip()
    }

    pub fn array(self) -> [f32; 3] {
        [self.0, self.1, self.2]
    }
}

/// Stable, isolated stream; changing street furniture cannot move a shop.
pub(super) struct Dice(pub u64);
impl Dice {
    pub fn next(&mut self) -> u32 {
        self.0 = self.0.wrapping_add(0x9e3779b97f4a7c15);
        let mut s = self.0;
        s = (s ^ (s >> 30)).wrapping_mul(0xbf58476d1ce4e5b9);
        s = (s ^ (s >> 27)).wrapping_mul(0x94d049bb133111eb);
        ((s ^ (s >> 31)) >> 32) as u32
    }

    pub fn between(&mut self, a: f32, b: f32) -> f32 {
        a + (b - a) * (self.next() >> 8) as f32 / 16_777_216.
    }
}

pub fn linear(rgb: u32) -> [f32; 4] {
    let c = |bit: u32| {
        let v = ((rgb >> bit) & 255) as f32 / 255.;
        if v < 0.04045 {
            v / 12.92
        } else {
            ((v + 0.055) / 1.055).powf(2.4)
        }
    };
    [c(16), c(8), c(0), 1.]
}

impl Batch {
    pub(super) fn new(material: Material) -> Self {
        Self {
            material,
            positions: Vec::new(),
            normals: Vec::new(),
            tangents: Vec::new(),
            uvs: Vec::new(),
            colors: Vec::new(),
            indices: Vec::new(),
        }
    }

    // glTF's V axis points down the image, opposite to each face's up vector.
    pub(super) fn vertex(&mut self, p: V, n: V, t: V, uv: [f32; 2], color: [f32; 4]) {
        self.positions.push(p.array());
        self.normals.push(n.array());
        self.tangents.push([t.0, t.1, t.2, -1.]);
        self.uvs.push(uv);
        self.colors.push(color);
    }

    fn quad(&mut self, color: u32, vertices: [V; 4], uv: [f32; 4]) {
        let base = self.positions.len() as u32;
        let t = (vertices[1] - vertices[0]).unit();
        let n = t.cross(vertices[3] - vertices[0]).unit();
        let [u0, v0, u1, v1] = uv;
        let tint = linear(color);
        for (p, tex) in vertices
            .into_iter()
            .zip([[u0, v1], [u1, v1], [u1, v0], [u0, v0]])
        {
            self.vertex(p, n, t, tex, tint);
        }
        self.indices.extend([0, 1, 2, 0, 2, 3].map(|i| base + i));
    }
}

pub(super) struct Builder {
    pub batches: Vec<Batch>,
    pub obstacles: Vec<Bounds>,
}

impl Builder {
    pub fn new() -> Self {
        Self {
            batches: Material::ALL.into_iter().map(Batch::new).collect(),
            obstacles: Vec::new(),
        }
    }

    pub fn face(&mut self, mat: Material, tint: u32, corners: [V; 4]) {
        let w = (corners[1] - corners[0]).length() / 2.4;
        let h = (corners[3] - corners[0]).length() / 2.4;
        self.batches[mat as usize].quad(tint, corners, [0., 0., w, h]);
    }

    /// A block aligned to a horizontal frontage with a supplied outward normal.
    pub fn prism(&mut self, mat: Material, tint: u32, center: V, size: V, front: V) {
        let x = V::Y.cross(front) * size.0;
        let y = V::Y * size.1;
        let z = front * size.2;
        for sign in [-1., 1.] {
            self.panel(mat, tint, center + z * (sign * 0.5), x * sign, y);
            self.panel(mat, tint, center + x * (sign * 0.5), z * (-sign), y);
            self.panel(mat, tint, center + y * (sign * 0.5), x, z * (-sign));
        }
    }

    pub fn panel(&mut self, mat: Material, tint: u32, center: V, across: V, up: V) {
        let tile = if mat == Material::Asphalt { 3.2 } else { 2.4 };
        // Projecting a world-space origin prevents cut-up walls from repeating
        // at every corner and keeps the brick courses aligned across slabs.
        let u = (center.0 * across.0 + center.2 * across.2) / across.length();
        let v = -(center.1 * up.1 + center.2 * up.2) / up.length();
        let du = across.length() * 0.5;
        let dv = up.length() * 0.5;
        let uv = [u - du, v - dv, u + du, v + dv].map(|v| v / tile);
        self.patch(mat, tint, center, across, up, uv);
    }

    pub fn patch(&mut self, mat: Material, tint: u32, center: V, across: V, up: V, uv: [f32; 4]) {
        let a = across * 0.5;
        let b = up * 0.5;
        self.batches[mat as usize].quad(
            tint,
            [
                center - a - b,
                center + a - b,
                center + a + b,
                center - a + b,
            ],
            uv,
        );
    }

    /// Capped smooth cylinder, with analytic radial normals and UV seam.
    pub fn rod(&mut self, mat: Material, tint: u32, start: V, end: V, r: f32, sides: u32) {
        self.frustum(mat, tint, start, end, [r, r], sides);
    }

    pub fn frustum(
        &mut self,
        mat: Material,
        tint: u32,
        start: V,
        end: V,
        radii: [f32; 2],
        sides: u32,
    ) {
        let axis = (end - start).unit();
        let guide = if axis.1.abs() > 0.9 { V::X } else { V::Y };
        let a = axis.cross(guide).unit();
        let b = axis.cross(a);
        let color = linear(tint);
        let len = (end - start).length();
        let batch = &mut self.batches[mat as usize];
        let base = batch.positions.len() as u32;
        for i in 0..=sides {
            let angle = TAU * i as f32 / sides as f32;
            let (s, c) = angle.sin_cos();
            let n = a * c + b * s;
            let t = b * c - a * s;
            let normal = (n + axis * ((radii[0] - radii[1]) / len)).unit();
            for (p, v, r) in [(start, len, radii[0]), (end, 0., radii[1])] {
                batch.vertex(
                    p + n * r,
                    normal,
                    t,
                    [angle * radii[0] / 2.4, v / 2.4],
                    color,
                );
            }
            if i > 0 {
                let ix = base + (i - 1) * 2;
                batch.indices.extend([0, 2, 3, 0, 3, 1].map(|j| ix + j));
            }
        }
        for (center, sign, r) in [(start, -1., radii[0]), (end, 1., radii[1])] {
            let cap = batch.positions.len() as u32;
            for i in 0..sides {
                let angle = sign * TAU * i as f32 / sides as f32;
                let (s, c) = angle.sin_cos();
                batch.vertex(
                    center + (a * c + b * s) * r,
                    axis * sign,
                    a,
                    [0.5 + 0.5 * c, 0.5 - 0.5 * s * sign],
                    color,
                );
                if i >= 2 {
                    batch.indices.extend([cap, cap + i - 1, cap + i]);
                }
            }
        }
    }
}
