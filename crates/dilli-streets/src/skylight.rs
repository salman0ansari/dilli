//! A single illustrative shell inside the existing central terrace footprint.
//! DUAC, Public Space Initiatives §2.2.6, printed pp.22–23, survey key 11.
//! Its identification is a spatial inference. Dimensions and details below
//! are authored estimates, never a present-day survey or view underground.
use super::geo::{self, v};
use super::mesh::{Builder, V, linear};
use super::{Feature, Kind, Material, Material::*, Scene};
use serde_json::{Value, json};
use std::f32::consts::{PI, TAU};

pub(super) const ID: &str = "way/1566307660";
const CENTRE: V = V(214.54, 0., 85.02);
const APEX: f32 = 3.42;
const BASIS: &str = "estimated_illustrative_shell";
const REFERENCE: &str = "https://duac.org.in/Upload/City%20Level%20Studies/Landscape%20studies/653972439395802.pdf#page=13";

// Revolve a short (radius, height) profile, also used horizontally for
// the pale round reveals. A final zero radius produces a triangle fan.
struct Sweep {
    origin: V,
    axis: V,
    right: V,
    sides: u32,
}
impl Sweep {
    fn band(&self, b: &mut Builder, material: Material, tint: u32, profile: &[(f32, f32)]) {
        let mesh = &mut b.batches[material as usize];
        let color = linear(tint);
        let up = self.axis.cross(self.right);
        let mut arc = 0.;
        let repeat = TAU * profile[0].0 / 2.4;
        for (i, pair) in profile.windows(2).enumerate() {
            let (r0, z0) = pair[0];
            let (r1, z1) = pair[1];
            let (dr, dz) = (r1 - r0, z1 - z0);
            let next_arc = arc + dr.hypot(dz);
            let start = mesh.positions.len() as u32;
            for j in 0..=self.sides {
                let u = j as f32 / self.sides as f32;
                let (s, c) = if j == self.sides {
                    (0., 1.)
                } else {
                    (TAU * u).sin_cos()
                };
                let radial = self.right * c + up * s;
                let tangent = up * c - self.right * s;
                let slope = |k: usize| {
                    let (r, z) = profile[k];
                    let (u, w) = profile[k + 1];
                    (radial * (w - z) - self.axis * (u - r)).unit()
                };
                let face = slope(i);
                for (r, z, v, other) in [
                    (r0, z0, arc, i.saturating_sub(1)),
                    (r1, z1, next_arc, (i + 1).min(profile.len() - 2)),
                ] {
                    // A fan's closing vertex lies on the rim; the last
                    // centre already belongs to its final triangle.
                    if r == 0. && j == self.sides {
                        continue;
                    }
                    // Blend adjoining curved strips, but keep the squared-off
                    // edges of the metal lip and grille reveals crisp.
                    let sum = face + slope(other);
                    let normal = if r == 0. {
                        self.axis
                    } else if sum.length() > 1.975 {
                        sum.unit()
                    } else {
                        face
                    };
                    mesh.vertex(
                        self.origin + radial * r + self.axis * z,
                        normal,
                        tangent,
                        [u * repeat, -v / 2.4],
                        color,
                    );
                }
                if j < self.sides {
                    let i = start + 2 * j;
                    mesh.indices.extend([i, i + 2, i + 1]);
                    if r1 > 0. {
                        mesh.indices.extend([i + 1, i + 2, i + 3]);
                    }
                }
            }
            arc = next_arc;
        }
    }
}

fn grille(b: &mut Builder, front: V) {
    let right = V::Y.cross(front);
    let centre = CENTRE + V::Y * 1.265;
    let ring = Sweep {
        origin: centre,
        axis: front,
        right,
        sides: 28,
    };
    ring.band(
        b,
        Plaster,
        0xe8e0cf,
        &[(1.035, 2.89), (1.035, 4.34), (0.98, 4.50), (0.84, 4.50)],
    );
    ring.band(
        b,
        Concrete,
        0xc7c1b2,
        &[(0.84, 4.50), (0.79, 4.45), (0.79, 4.29)],
    );
    ring.band(b, Steel, 0x293236, &[(0.79, 4.29), (0., 4.29)]);
    // Slanted horizontal blades end inside the circular lip. The back plate
    // is fully opaque: no opening, simulated interior or new material.
    for k in -5..=5 {
        let h = k as f32 * 0.135;
        let half = (0.79_f32.powi(2) - (h.abs() + 0.044).powi(2)).sqrt();
        b.panel(
            PaintedMetal,
            0x3f494b,
            centre + V::Y * h + front * 4.365,
            right * (half * 2.),
            V::Y * 0.072 - front * 0.026,
        );
    }
}

fn rib(b: &mut Builder, front: V) {
    let right = V::Y.cross(front);
    let profile = [
        (4.61, 0.16),
        (4.56, 0.53),
        (4.41, 1.09),
        (4.13, 1.72),
        (3.76, 2.29),
        (3.54, 2.53),
    ];
    for p in profile.windows(2) {
        let edge = |i: usize| CENTRE + front * p[i].0 + V::Y * p[i].1;
        let middle = (edge(0) + edge(1)) * 0.5;
        let rise = edge(1) - edge(0);
        b.panel(Plaster, 0xf5efe2, middle, right * 0.34, rise);
        for sign in [-1., 1.] {
            b.panel(
                Concrete,
                0xd5cfc4,
                middle + right * (0.17 * sign) - front * 0.34,
                front * (-sign * 0.68),
                rise,
            );
        }
    }
}

pub(super) fn draw(scene: &mut Scene, f: &Feature) -> Result<Value, String> {
    let footprint = geo::ring(&f.points)?;
    if f.kind != Kind::Building
        || f.hidden().is_some()
        || f.tag("building") != "yes"
        || !f.holes.is_empty()
        || !f.tag("height").is_empty()
        || !f.tag("building:levels").is_empty()
        || footprint.len() != 14
        || (geo::area(&footprint) - 71.12).abs() > 0.05
        || footprint
            .iter()
            .any(|p| ((v(*p) - CENTRE).length() - 4.84).abs() > 0.015)
        || !scene.paths.iter().any(|(id, p)| {
            id == "way/1566307658"
                && p.len() == 15
                && p.iter()
                    .all(|p| ((v(*p) - CENTRE).length() - 12.).abs() < 0.20)
        })
    {
        return Err("recheck the Palika circular footprint and its surrounding walk".into());
    }
    let b = &mut scene.b;
    // The fourteen original edges are still the full plinth and body collider.
    super::architecture::wall(b, &footprint, -0.03, 0.16, false, Concrete, 0x8b8074);
    geo::surface(b, &footprint, &[], 0.16, Concrete, 0xd7cfc1)?;
    let body = Sweep {
        origin: CENTRE,
        axis: V::Y,
        right: V::X,
        sides: 48,
    };
    body.band(
        b,
        Concrete,
        0x968c80,
        &[(4.22, 0.16), (4.22, 0.285), (4.13, 0.33)],
    );
    body.band(
        b,
        Plaster,
        0xe1dace,
        &[
            (4.13, 0.33),
            (4.04, 0.99),
            (3.86, 1.63),
            (3.60, 2.15),
            (3.33, 2.38),
        ],
    );
    body.band(
        b,
        PaintedMetal,
        0x394949,
        &[(3.33, 2.38), (3.33, 2.51), (3.69, 2.51), (3.69, 2.565)],
    );
    body.band(
        b,
        Glass,
        0x536f79,
        &[
            (3.69, 2.565),
            (3.27, 2.78),
            (2.62, 3.025),
            (1.93, 3.21),
            (1.2, 3.34),
            (0.58, 3.40),
            (0., APEX),
        ],
    );
    for i in 0..6 {
        let a = (i as f32 + 0.25) * TAU / 6.;
        let ray = |t: f32| V(t.sin(), 0., -t.cos());
        grille(b, ray(a));
        rib(b, ray(a + PI / 6.));
    }
    scene.buildings.push(
        json!({"id":f.id,"outer":footprint,"holes":f.holes,"height_m":APEX,
        "height_basis":BASIS,"facade":BASIS,"public_label":null}),
    );
    Ok(
        json!({"status":"mapped","height_m":APEX,"height_basis":BASIS,"source_facade":f.facade,
        "roof_outline":footprint,"facade":BASIS,"public_label":null,
        "fitting":{"reference":REFERENCE,"basis":"DUAC 2.2.6, existing structures, key 11; central ring correspondence inferred",
        "form":"illustrative low shell within mapped outline","roof_outline_basis":"source footprint, not a surveyed roof edge","dimensions":"estimated","entrance":false,
        "interior":false,"current_condition_verified":false}}),
    )
}
