//! Periodic value noise and small paint operations. Every frequency is an
//! integer number of periods per tile, including the anisotropic streaks.

pub(crate) fn hash(seed: u32, x: i32, y: i32, stream: u32) -> u32 {
    let mut h = seed
        ^ stream.wrapping_mul(0x9e37_79b1)
        ^ (x as u32).wrapping_mul(0x85eb_ca77)
        ^ (y as u32).wrapping_mul(0xc2b2_ae3d);
    h ^= h >> 16;
    h = h.wrapping_mul(0x7feb_352d);
    h ^= h >> 15;
    h = h.wrapping_mul(0x846c_a68b);
    h ^ (h >> 16)
}

pub(crate) fn random(bits: u32) -> f32 {
    (bits >> 8) as f32 * (1. / 16_777_216.)
}

pub(crate) fn mix(a: f32, b: f32, t: f32) -> f32 {
    a + (b - a) * t
}

fn ease(t: f32) -> f32 {
    t * t * (3. - 2. * t)
}

pub(crate) fn ramp(a: f32, b: f32, x: f32) -> f32 {
    ease(((x - a) / (b - a)).clamp(0., 1.))
}

#[derive(Clone, Copy)]
pub(crate) struct Color([f32; 3]);

pub(crate) fn rgb(value: u32) -> Color {
    let [_, r, g, b] = value.to_be_bytes();
    Color([r, g, b].map(f32::from))
}

impl Color {
    pub(crate) fn mix(self, other: Self, t: f32) -> Self {
        Self(std::array::from_fn(|i| mix(self.0[i], other.0[i], t)))
    }

    pub(crate) fn offset(self, amount: f32) -> Self {
        Self(self.0.map(|v| v + amount))
    }

    pub(crate) fn rgba(self) -> [u8; 4] {
        let [r, g, b] = self.0.map(|c| c.round().clamp(0., 255.) as u8);
        [r, g, b, 255]
    }
}

#[derive(Clone, Copy)]
pub(crate) struct Field {
    pub u: f32,
    pub v: f32,
    pub seed: u32,
    pub texel_mm: f32,
}

impl Field {
    pub(crate) fn shifted(self, du: f32, dv: f32) -> Self {
        Self {
            u: self.u + du,
            v: self.v + dv,
            ..self
        }
    }

    pub(crate) fn noise(self, cycles: i32, stream: u32) -> f32 {
        self.stripes(cycles, cycles, stream)
    }

    pub(crate) fn stripes(self, cols: i32, rows: i32, stream: u32) -> f32 {
        let x = self.u * cols as f32;
        let y = self.v * rows as f32;
        let i = (x.floor() as i32).rem_euclid(cols);
        let j = (y.floor() as i32).rem_euclid(rows);
        let next_i = if i + 1 == cols { 0 } else { i + 1 };
        let next_j = if j + 1 == rows { 0 } else { j + 1 };
        let a = ease(x - x.floor());
        let b = ease(y - y.floor());
        let tap = |i, j| random(hash(self.seed, i, j, stream));
        let top = mix(tap(i, j), tap(next_i, j), a);
        let bottom = mix(tap(i, next_j), tap(next_i, next_j), a);
        mix(top, bottom, b) * 2. - 1.
    }

    pub(crate) fn fbm(self, cells: i32, stream: u32) -> f32 {
        self.noise(cells, stream)
            + 0.52 * self.noise(cells * 2, stream + 1)
            + 0.28 * self.noise(cells * 4, stream + 2)
            + 0.15 * self.noise(cells * 8, stream + 3)
    }

    /// Angular chips with an independently seeded tone per grain.
    pub(crate) fn aggregate(self, cells: i32, stream: u32) -> (f32, f32) {
        let x = self.u * cells as f32;
        let y = self.v * cells as f32;
        let (cx, cy) = (x.floor() as i32, y.floor() as i32);
        let (mut nearest, mut second, mut pigment) = (8., 8., 0.);
        for j in cy - 1..=cy + 1 {
            for i in cx - 1..=cx + 1 {
                let bits = hash(self.seed, i.rem_euclid(cells), j.rem_euclid(cells), stream);
                let dx = x - i as f32 - (0.12 + 0.76 * (bits & 1023) as f32 / 1023.);
                let dy = y - j as f32 - (0.12 + 0.76 * ((bits >> 10) & 1023) as f32 / 1023.);
                let distance = dx * dx + dy * dy;
                if distance < nearest {
                    second = nearest;
                    nearest = distance;
                    pigment = (bits >> 20) as f32 / 4095.;
                } else if distance < second {
                    second = distance;
                }
            }
        }
        (second.sqrt() - nearest.sqrt(), pigment)
    }
}
