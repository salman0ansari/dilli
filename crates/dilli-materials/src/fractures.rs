//! A few branching fissures, split into successively finer broken segments.
//! Rasterizing these once avoids looking up every segment for every sample.

use crate::Surface;
use crate::field::{hash, ramp, random};

type Point = [f32; 2];

struct Cracks {
    mask: Vec<f32>,
    n: usize,
    seed: u32,
    count: i32,
}

impl Cracks {
    fn jitter(&mut self) -> f32 {
        self.count += 1;
        random(hash(self.seed, self.count, 0, 701)) - 0.5
    }

    fn branch(&mut self, p: Point, q: Point, radius: f32, depth: u32, split: bool) {
        if depth == 0 {
            self.segment(p, q, radius);
            return;
        }
        let (dx, dy) = (q[0] - p[0], q[1] - p[1]);
        let middle = 0.5 + 0.22 * self.jitter();
        let bend = 0.38 * self.jitter();
        let m = [
            p[0] + dx * middle - dy * bend,
            p[1] + dy * middle + dx * bend,
        ];
        let roughness = 1. + 0.21 * self.jitter();
        self.branch(p, m, radius * roughness, depth - 1, split);
        self.branch(m, q, radius / roughness, depth - 1, split);
        if split && depth >= 3 && self.jitter() > 0.15 {
            let dir = if self.jitter() > 0. { 0.35 } else { -0.35 };
            let end = [m[0] + 0.21 * dx - dir * dy, m[1] + 0.21 * dy + dir * dx];
            self.branch(m, end, radius * 0.48, depth - 1, false);
        }
    }

    fn segment(&mut self, a: Point, b: Point, r: f32) {
        let (dx, dy) = (b[0] - a[0], b[1] - a[1]);
        let len_sq = (dx * dx + dy * dy).max(1e-6);
        let reach = r + 1.;
        let lo = |i: usize| (a[i].min(b[i]) - reach).floor() as i32;
        let hi = |i: usize| (a[i].max(b[i]) + reach).ceil() as i32;
        let mask = self.n - 1;
        for y in lo(1)..=hi(1) {
            for x in lo(0)..=hi(0) {
                let (u, v) = (x as f32 + 0.5 - a[0], y as f32 + 0.5 - a[1]);
                let t = ((dx * u + dy * v) / len_sq).clamp(0., 1.);
                let distance = (u - t * dx).hypot(v - t * dy);
                let opacity = ramp(r + 0.65, r - 0.65, distance) * (2. * r).min(1.);
                let index = (y as usize & mask) * self.n + (x as usize & mask);
                self.mask[index] = self.mask[index].max(opacity);
            }
        }
    }
}

pub(crate) fn mask(surface: Surface, seed: u32, n: usize, texel_mm: f32) -> Option<Vec<f32>> {
    let (count, radius_mm, length) = match surface {
        Surface::Asphalt => (2, 4.2, 0.68),
        Surface::Plaster => (1, 1.6, 0.46),
        _ => return None,
    };
    let mut cracks = Cracks {
        mask: vec![0.; n * n],
        seed,
        n,
        count: 0,
    };
    let size = n as f32;
    for i in 0..count {
        let start = [
            (0.5 + cracks.jitter()) * size,
            (0.5 + cracks.jitter()) * size,
        ];
        let long = size * length / (1. + 0.8 * i as f32);
        let short = 1.25 * cracks.jitter() * long;
        let offset = if seed.wrapping_add(i) & 1 == 0 {
            [long, short]
        } else {
            [short, long]
        };
        let end = [start[0] + offset[0], start[1] + offset[1]];
        cracks.branch(start, end, radius_mm / texel_mm, 7, true);
    }
    Some(cracks.mask)
}
