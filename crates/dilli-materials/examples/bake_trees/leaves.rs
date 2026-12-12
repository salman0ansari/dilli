//! Paint overlapping sprays of broadleaf foliage. Geometry, pigment, blade
//! curvature, veins and branch density are generated here, not in a shader.
//! Four independent alpha islands share a texture, with room for mip gutters.
use super::field::{Color, hash, mix, random, rgb};
use std::f32::consts::{FRAC_PI_2, TAU};

const TILE: usize = 512;
pub const WIDTH: usize = 2 * TILE;
type Point = [f32; 2];

fn polar([x, y]: Point, angle: f32, distance: f32) -> Point {
    let (s, c) = angle.sin_cos();
    [x + c * distance, y + s * distance]
}

struct Sprays {
    pixels: Vec<[u8; 4]>,
    id: i32,
    seed: u32,
}

impl Sprays {
    fn jitter(&mut self) -> f32 {
        self.id += 1;
        random(hash(self.seed, self.id, 0, 403))
    }

    /// Tapered twig or a curved, lanceolate leaf. The half on either side
    /// of the midrib has a slightly different value to read at a distance.
    fn stroke(&mut self, a: Point, b: Point, width: f32, leaf: bool, color: Color) {
        let [dx, dy] = [b[0] - a[0], b[1] - a[1]];
        let length = dx.hypot(dy).max(0.01);
        let [tx, ty] = [dx / length, dy / length];
        let bend = if leaf {
            (self.jitter() - 0.5) * width * 0.84
        } else {
            0.
        };
        let reach = width + bend.abs() + 2.;
        let lo = |i: usize| (a[i].min(b[i]) - reach).floor().max(7.) as usize;
        let hi = |i: usize| (a[i].max(b[i]) + reach).ceil().min(TILE as f32 - 7.) as usize;
        for y in lo(1)..hi(1) {
            for x in lo(0)..hi(0) {
                let (u, v) = (x as f32 + 0.5 - a[0], y as f32 + 0.5 - a[1]);
                let t = (tx * u + ty * v) / length;
                if !(0.0..1.).contains(&t) {
                    continue;
                }
                let bulge = 4. * t * (1. - t);
                let radius = if leaf {
                    width * bulge.sqrt() * (1.02 - 0.27 * t) * (0.56 + 0.44 * bulge)
                } else {
                    width * (1. - 0.60 * t)
                };
                let off = tx * v - ty * u - bend * bulge;
                let coverage = (radius + 0.51 - off.abs()).clamp(0., 1.);
                if coverage == 0. {
                    continue;
                }
                let detail = if leaf {
                    let rib = (0.84 - off.abs()).max(0.) * 19.;
                    let vein = (((t - 0.076 * off.abs() / width) * 7.).fract() - 0.50).abs();
                    let ridges = (0.10 - vein).max(0.) * 39.;
                    let half = if off > 0. { 5. } else { -5. };
                    let fleck = random(hash(self.seed, x as i32, y as i32, 174));
                    11. * t - 6. + half + rib + ridges + (fleck - 0.5) * 8.
                } else {
                    0.
                };
                let paint = color.offset(detail).rgba();
                let out = &mut self.pixels[y * TILE + x];
                let old_alpha = f32::from(out[3]) / 255.;
                let alpha = coverage + old_alpha * (1. - coverage);
                for c in 0..3 {
                    out[c] =
                        mix(f32::from(out[c]), f32::from(paint[c]), coverage / alpha).round() as u8;
                }
                out[3] = (alpha * 255.).round() as u8;
            }
        }
    }

    fn twig(&mut self, start: Point, end: Point, size: f32, slender: bool) {
        let angle = (end[1] - start[1]).atan2(end[0] - start[0]);
        self.stroke(start, end, (size * 0.036).max(0.9), false, rgb(0x665937));
        let pairs = if slender { 8 } else { 6 };
        let green = self.jitter();
        let dry = self.jitter();
        let shade = (0.45 - end[1] / TILE as f32) * 38. + (self.jitter() - 0.5) * 15.;
        let h = if dry > 0.965 {
            rgb(0x90833e)
        } else {
            rgb(0x254825).mix(rgb(0x7b953f), green)
        };
        for i in 0..pairs {
            for side in [-1., 1.] {
                let t = 0.18 + (i as f32 + 0.27 * side) * 0.73 / pairs as f32;
                let node = [mix(start[0], end[0], t), mix(start[1], end[1], t)];
                let twist = side * (0.61 + 0.67 * self.jitter());
                let length = size * (0.71 + 0.51 * self.jitter()) * (1.1 - 0.2 * t);
                let width =
                    length * (if slender { 0.125 } else { 0.205 }) * (0.82 + 0.48 * self.jitter());
                let tip = polar(node, angle + twist, length);
                let pigment = h.offset(shade + 24. * (self.jitter() - 0.5));
                self.stroke(node, tip, width, true, pigment);
            }
        }
        let tip = polar(end, angle, size * 0.83);
        self.stroke(end, tip, size * 0.15, true, h.offset(shade + 5.));
    }

    fn tile(kind: usize) -> Vec<[u8; 4]> {
        let mut s = Self {
            pixels: vec![[0; 4]; TILE * TILE],
            id: 0,
            seed: 4520 + kind as u32 * 531,
        };
        let (count, leaf_size, extent, start_y) = [
            (21, 48., 174., 440.),
            (34, 42., 186., 445.),
            (58, 31., 199., 380.),
            (119, 22., 214., 345.),
        ][kind];
        let tall = kind == 1;
        let (w, h) = if tall { (0.82, 1.08) } else { (1.015, 0.94) };
        let anchor = [255., start_y];
        let core = [252., 256.];
        if kind < 2 {
            s.stroke(anchor, core, 4.1, false, rgb(0x594d34));
        }
        // Stride through successive turns so each layer has a different
        // radial outline. Near sprays have larger leaves than distant tufts.
        for i in 0..count {
            let angle = (i as f32 * 0.381_966 + s.jitter() * 0.17) * TAU - FRAC_PI_2;
            let r = extent * (0.32 + 0.69 * s.jitter().sqrt());
            let (sn, cs) = angle.sin_cos();
            let tip = [core[0] + w * r * cs, core[1] + h * r * sn];
            let node = [
                core[0] + 0.14 * w * r * cs + (s.jitter() - 0.5) * 41.,
                core[1] + 0.13 * h * r * sn + (s.jitter() - 0.5) * 33. + 0.17 * (start_y - 256.),
            ];
            s.stroke(core, node, 1.1, false, rgb(0x51512e));
            s.twig(node, tip, leaf_size, tall);
        }
        // A last shorter shoot covers the junction, not the trunk.
        for angle in [-2.6, -1.6, -0.5, 0.7] {
            s.twig(
                [254., 275.],
                polar([254., 275.], angle, 68.),
                leaf_size * 0.82,
                tall,
            );
        }
        // Extend pigment through transparent texels to keep edge mips green.
        // Coverage remains exactly zero; neighboring atlas islands never touch.
        let mut valid: Vec<_> = s.pixels.iter().map(|p| p[3] > 0).collect();
        for _ in 0..5 {
            let mut filled = Vec::new();
            for y in 1..TILE - 1 {
                for x in 1..TILE - 1 {
                    let index = y * TILE + x;
                    if valid[index] {
                        continue;
                    }
                    if let Some(j) = [index - 1, index + 1, index - TILE, index + TILE]
                        .into_iter()
                        .find(|j| valid[*j])
                    {
                        let [r, g, b, _] = s.pixels[j];
                        s.pixels[index] = [r, g, b, 0];
                        filled.push(index);
                    }
                }
            }
            for j in filled {
                valid[j] = true;
            }
        }
        s.pixels
    }
}

pub fn atlas() -> Vec<u8> {
    let mut pixels = vec![0; WIDTH * WIDTH * 4];
    for k in 0..4 {
        let tile = Sprays::tile(k);
        for (j, p) in tile.into_iter().enumerate() {
            let index = ((k / 2 * TILE + j / TILE) * WIDTH + k % 2 * TILE + j % TILE) * 4;
            pixels[index..index + 4].copy_from_slice(&p);
        }
    }
    pixels
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn atlas_is_reproducible_and_tightly_packed() {
        let first = atlas();
        assert_eq!(first.len(), WIDTH * WIDTH * 4);
        assert!(first == atlas());
        // The bottom two tiles should pack visibly smaller, denser leaves.
        assert_ne!(first[..TILE * 4 * WIDTH], first[TILE * 4 * WIDTH..]);
    }

    #[test]
    fn every_lod_tile_has_a_clear_gutter_and_a_dense_core() {
        for k in 0..4 {
            let image = Sprays::tile(k);
            let mut cover = 0;
            for (i, pixel) in image.iter().enumerate() {
                if pixel[3] > 90 {
                    cover += 1;
                }
                if !(7..TILE - 7).contains(&(i / TILE)) || !(7..TILE - 7).contains(&(i % TILE)) {
                    assert_eq!(pixel[3], 0);
                }
            }
            let area = cover as f32 / (TILE * TILE) as f32;
            assert!((0.23..0.39).contains(&area), "tile {k} area {area}");
        }
    }
}
