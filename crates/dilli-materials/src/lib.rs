//! Deterministic, tileable street surfaces. No textures, file I/O, game engine
//! or global random state are used to synthesize these maps.
//!
//! Bake once, cache by material/seed/size, and enable repeat plus mipmaps on
//! upload. UV (0,0) is the top left of a tile, U right, V down. Albedo has
//! no baked lighting. Normal and occlusion maps use a physical height field.
//!
//! ```
//! use dilli_materials::{Surface, generate};
//! let wall = generate(Surface::Brick, 3, 128).unwrap();
//! assert_eq!(wall.repeat_m, [2.4, 2.4]);
//! assert_eq!(wall.albedo.len(), 128 * 128 * 4);
//! ```
#![forbid(unsafe_code)]

mod field;
mod fractures;
mod surfaces;

use field::Field;
use std::fmt;

/// Identifiers correspond to the street mesh's material slots.
#[derive(Clone, Copy, Debug, Eq, PartialEq, Hash)]
pub enum Surface {
    Asphalt,
    Plaster,
    Brick,
    Shutter,
    Concrete,
    Pavers,
    Sandstone,
    Timber,
    Grass,
}

impl Surface {
    pub const ALL: [Self; 9] = [
        Self::Asphalt,
        Self::Plaster,
        Self::Brick,
        Self::Shutter,
        Self::Concrete,
        Self::Pavers,
        Self::Sandstone,
        Self::Timber,
        Self::Grass,
    ];

    pub const fn name(self) -> &'static str {
        match self {
            Self::Asphalt => "asphalt",
            Self::Plaster => "plaster",
            Self::Brick => "brick",
            Self::Shutter => "shutter",
            Self::Concrete => "concrete",
            Self::Pavers => "pavers",
            Self::Sandstone => "sandstone",
            Self::Timber => "timber",
            Self::Grass => "grass",
        }
    }

    /// World dimensions of one full UV repeat, in metres.
    pub const fn repeat_m(self) -> [f32; 2] {
        match self {
            Self::Asphalt => [3.2; 2],
            _ => [2.4; 2],
        }
    }
}

/// A complete set of tightly packed, row-major RGBA8 channels.
#[derive(Clone, Debug, PartialEq)]
pub struct Material {
    pub width: u32,
    pub height: u32,
    pub repeat_m: [f32; 2],
    /// Base color, sRGB. Alpha is opaque.
    pub albedo: Vec<u8>,
    /// Tangent-space OpenGL (+Y) XYZ normal, linear data, remapped to 0..=255.
    pub normal: Vec<u8>,
    /// Linear: R = ambient occlusion, G = perceptual roughness, B = metallic.
    pub orm: Vec<u8>,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct SizeError(pub u32);

impl fmt::Display for SizeError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(
            f,
            "tile size must be a power of two from 128 to 2048, got {}",
            self.0
        )
    }
}

impl std::error::Error for SizeError {}

fn byte(value: f32) -> u8 {
    (value.clamp(0., 1.) * 255.).round() as u8
}

/// Generate a square seamless tile; use 512 for iteration, 1024 for close-up
/// detail. Plaster uses the two low seed bits to select cream, sage, ochre
/// or weathered white respectively. All seeds are valid.
///
/// # Errors
///
/// Returns [`SizeError`] unless size is a power of two in 128..=2048.
pub fn generate(surface: Surface, seed: u32, size: u32) -> Result<Material, SizeError> {
    if !size.is_power_of_two() || !(128..=2048).contains(&size) {
        return Err(SizeError(size));
    }
    let n = size as usize;
    let repeat_m = surface.repeat_m();
    let mut maps = Material {
        width: size,
        height: size,
        repeat_m,
        albedo: Vec::with_capacity(n * n * 4),
        normal: Vec::with_capacity(n * n * 4),
        orm: Vec::with_capacity(n * n * 4),
    };
    let mut relief = Vec::with_capacity(n * n);
    let texel_mm = repeat_m[0] * 1000. / n as f32;
    let cuts = fractures::mask(surface, seed, n, texel_mm);
    for y in 0..n {
        for x in 0..n {
            let field = Field {
                u: (x as f32 + 0.5) / n as f32,
                v: (y as f32 + 0.5) / n as f32,
                seed,
                texel_mm,
            };
            let crack = cuts.as_ref().map_or(0., |m| m[y * n + x]);
            let sample = surfaces::sample(surface, field, crack);
            maps.albedo.extend(sample.base.rgba());
            maps.orm.extend([
                byte(sample.ao),
                byte(sample.roughness),
                byte(sample.metallic),
                255,
            ]);
            relief.push(sample.height_mm);
        }
    }
    finish_relief(&mut maps, &relief, texel_mm);
    Ok(maps)
}

fn finish_relief(maps: &mut Material, h: &[f32], texel_mm: f32) {
    let n = maps.width as usize;
    let mask = n - 1;
    let get = |x: usize, y: usize| h[(y & mask) * n + (x & mask)];
    for y in 0..n {
        for x in 0..n {
            let i = y * n + x;
            let (left, right) = (get(x + n - 1, y), get(x + 1, y));
            let (up, down) = (get(x, y + n - 1), get(x, y + 1));
            // PNG rows run downward; tangent +Y points up. Keep the slope
            // in millimetres so a higher-resolution bake isn't flatter.
            let normal = [left - right, down - up, 2. * texel_mm];
            let scale = 0.5 / normal.iter().map(|s| s * s).sum::<f32>().sqrt();
            let [r, g, b] = normal.map(|s| byte(s * scale + 0.5));
            maps.normal.extend([r, g, b, 255]);
            // A cavity is darker than its neighbours on *both* sides.
            // Sloped but otherwise flat steel should not receive fake shade.
            let mut deficit = 0.;
            for step in [1, 3, 7] {
                let horizontal = get(x + n - step, y) + get(x + step, y);
                let vertical = get(x, y + n - step) + get(x, y + step);
                let curvature = (horizontal + vertical) * 0.25 - h[i];
                deficit += (curvature / (texel_mm * step as f32)).clamp(0., 1.);
            }
            let ao = &mut maps.orm[i * 4];
            *ao = (f32::from(*ao) * (1. - 0.13 * deficit)).round() as u8;
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn height_derivatives_wrap_and_use_opengl_tangent_y() {
        let mut m = Material {
            width: 8,
            height: 8,
            repeat_m: [1.; 2],
            albedo: vec![],
            normal: vec![],
            orm: vec![255; 8 * 8 * 4],
        };
        let h: Vec<f32> = (0..64).map(|i| (i / 8 + i % 8) as f32).collect();
        finish_relief(&mut m, &h, 1.);
        let texels = m.normal.as_chunks::<4>().0;
        // An interior ramp rises to the right and down: normal points
        // toward -X and +Y. At the wrap, both gradients reverse.
        assert!(texels[9][0] < 80 && texels[9][1] > 170);
        assert!(texels[0][0] > 170 && texels[0][1] < 80);
        assert_eq!(texels[9], texels[18]);
    }

    #[test]
    fn base_fields_are_periodic_on_both_axes() {
        for key in Surface::ALL {
            for i in 0..24 {
                let p = Field {
                    u: ((i * 21 + 7) % 32) as f32 / 32.,
                    v: ((i * 13 + 9) % 32) as f32 / 32.,
                    seed: 3,
                    texel_mm: 2.4,
                };
                let base = surfaces::sample(key, p, 0.);
                for offset in [(0., 1.), (1., 0.), (-1., -1.)] {
                    let q = surfaces::sample(key, p.shifted(offset.0, offset.1), 0.);
                    assert!(
                        (base.height_mm - q.height_mm).abs() < 0.012,
                        "{key:?} at {i}"
                    );
                    assert!((base.roughness - q.roughness).abs() < 0.002);
                    assert!((base.metallic - q.metallic).abs() < 0.002);
                    assert!((base.ao - q.ao).abs() < 0.002);
                    for (a, b) in base.base.rgba().into_iter().zip(q.base.rgba()) {
                        assert!(a.abs_diff(b) <= 1, "{key:?} at {i}");
                    }
                }
            }
        }
    }
}
