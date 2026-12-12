use super::field::{Field, ramp, rgb};

pub const SIZE: usize = 512;

/// Weathered grey-brown bark. The UV seam goes round the trunk once; a
/// nominal 1.8 metre section repeats along the grain.
pub fn bake() -> (Vec<u8>, Vec<u8>) {
    let mut albedo = Vec::with_capacity(SIZE * SIZE * 4);
    let mut normals = Vec::with_capacity(SIZE * SIZE * 4);
    let mut heights = Vec::with_capacity(SIZE * SIZE);
    let mm = 1800. / SIZE as f32;
    for y in 0..SIZE {
        for x in 0..SIZE {
            let f = Field {
                u: (x as f32 + 0.5) / SIZE as f32,
                v: (y as f32 + 0.5) / SIZE as f32,
                texel_mm: mm,
                seed: 3409,
            };
            let bent = f.shifted(
                0.018 * f.stripes(8, 3, 3) + 0.0034 * f.fbm(17, 4),
                0.025 * f.stripes(8, 3, 9),
            );
            let broad = bent.stripes(17, 4, 12);
            let fibre = bent.stripes(81, 14, 17);
            let flakes = bent.fbm(24, 21);
            let speckle = f.fbm(112, 28);
            let scale = Field {
                u: bent.u * 4.,
                ..bent
            };
            let (gap, pigment) = scale.aggregate(12, 39);
            let groove = ramp(0.14, 0.018, gap + 0.065 * speckle + 0.029 * fibre);
            let crack = ramp(-0.49, -0.88, fibre + 0.32 * broad + 0.16 * flakes);
            let lichen = ramp(0.68, 1.27, f.fbm(7, 45) + 0.23 * speckle);
            let color = rgb(0x66584c)
                .mix(rgb(0x968675), pigment * 0.79)
                .offset(
                    12. * broad + 9. * fibre + 13. * flakes + 12. * speckle
                        - 22. * groove
                        - 24. * crack,
                )
                .mix(rgb(0xa49b7f).offset(12. * speckle), lichen * 0.73);
            albedo.extend(color.rgba());
            heights.push(
                (1.6 * broad + 1.2 * fibre + 1.4 * flakes + 0.45 * speckle
                    - 2.7 * groove
                    - 1.8 * crack)
                    / f.texel_mm,
            );
        }
    }
    let at = |x: usize, y: usize| heights[(y % SIZE) * SIZE + x % SIZE];
    for y in 0..SIZE {
        for x in 0..SIZE {
            let dx = at(x + SIZE - 1, y) - at(x + 1, y);
            let dy = at(x, y + 1) - at(x, y + SIZE - 1);
            let inv = 127.5 / (4. + dx * dx + dy * dy).sqrt();
            normals.extend([dx, dy, 2.].map(|v| (127.5 + v * inv).round() as u8));
            normals.push(255);
        }
    }
    (albedo, normals)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn opaque_tile_has_relief_and_reproducible_grain() {
        let (color, normals) = bake();
        let (again, repeated) = bake();
        assert_eq!(color.len(), SIZE * SIZE * 4);
        assert_eq!(normals.len(), color.len());
        assert!(again == color && repeated == normals);
        let mut lo = u8::MAX;
        let mut hi = 0;
        let mut tilted = 0;
        for (c, n) in color.chunks_exact(4).zip(normals.chunks_exact(4)) {
            assert_eq!((c[3], n[3]), (255, 255));
            lo = lo.min(c[1]);
            hi = hi.max(c[1]);
            let [x, y, z] = [n[0], n[1], n[2]].map(|v| f32::from(v) / 127.5 - 1.);
            let length_squared = x * x + y * y + z * z;
            assert!((0.982..1.018).contains(&length_squared) && z > 0.);
            if z < 0.985 {
                tilted += 1;
            }
        }
        assert!(hi - lo > 70);
        assert!(tilted > SIZE * SIZE / 9);
    }
}
