//! West-facing stepped flank east of the terrace. A shallow, closed exterior,
//! not a second arcade. See fitted-frontages.md for evidence and limits.
use super::{Frame, SOFFIT};
use crate::geo::v;
use crate::mesh::{Builder, V};
use crate::{Material::*, Point};
use serde_json::{Value, json};

// A folded plaster reveal surrounds an opaque divided sash. The back, frame
// and glass meet at shared boundaries rather than stacking coplanar decals.
fn sash(b: &mut Builder, f: Frame, width: f32, upper: bool, bay: usize) {
    let (sill, lintel, lip, inset) = if upper {
        (5.88, 8.58, 0.183, 0.035)
    } else {
        (0.74, 3.78, 0.078, 0.021)
    };
    let rect = |pad: f32, depth| {
        let w = width * 0.5 - pad;
        let (lo, hi) = (sill + pad, lintel - pad);
        [
            f.at(-w, lo, depth),
            f.at(w, lo, depth),
            f.at(w, hi, depth),
            f.at(-w, hi, depth),
        ]
    };
    let mut prev = rect(0., -0.02);
    for (pad, depth, tint) in [
        (0., lip, 0xc6c0b4),
        (0.13, lip, 0xfffdf4),
        (0.18, inset, 0x978f80),
    ] {
        let next = rect(pad, depth);
        for j in 0..4 {
            let k = (j + 1) % 4;
            b.face(Plaster, tint, [prev[j], prev[k], next[k], next[j]]);
        }
        prev = next;
    }
    let (lo, hi) = (sill + 0.18, lintel - 0.18);
    let w = width - 0.36;
    // Keep material transitions edge-to-edge, including the central stile.
    let panes = [0x29373b, 0x516460, 0x344248, 0x5b5346, 0x26353b];
    // Pale divisions on the upper sash, darker framing at street
    // level. This hierarchy survives the haze from across the terrace.
    let (mat, trim) = if upper {
        (Plaster, 0xf2f1e8)
    } else {
        (Steel, 0x5a5850)
    };
    let transom = if upper { 0.055 } else { 0.049 };
    let split = hi - 0.59;
    for (y0, y1, bar) in [
        (lo, lo + 0.08, true),
        (lo + 0.08, split - transom, false),
        (split - transom, split + transom, true),
        (split + transom, hi - 0.08, false),
        (hi - 0.08, hi, true),
    ] {
        let mut strip = |a: f32, c: f32, mat, tint| {
            b.face(
                mat,
                tint,
                [
                    f.at(a, y0, inset),
                    f.at(c, y0, inset),
                    f.at(c, y1, inset),
                    f.at(a, y1, inset),
                ],
            )
        };
        if bar {
            strip(-w * 0.5, w * 0.5, mat, trim);
            continue;
        }
        let mut x = -w * 0.5;
        for i in 0..4 {
            let a = x + if i == 2 {
                0.098
            } else if i == 0 {
                0.081
            } else {
                0.052
            };
            let c = w * ((i + 1) as f32 / 4. - 0.5) - if i == 3 { 0.081 } else { 0. };
            strip(x, a, mat, trim);
            let shade = if y0 > split {
                0x647877
            } else {
                panes[(bay * 3 + i / 2) % panes.len()]
            };
            strip(a, c, Glass, shade);
            x = c;
        }
        strip(x, w * 0.5, mat, trim);
    }
    f.block(
        b,
        Plaster,
        0xf8f6ef,
        V(0., sill - 0.062, lip * 0.5 - 0.01),
        V(width + 0.14, 0.124, lip + 0.02),
    );
}

pub(crate) fn draw(b: &mut Builder, roof: &[Point], ground: &[Point], height: f32) -> Value {
    let mut spans = Vec::new();
    for i in 10..=12 {
        for (rim, upper) in [(ground, false), (roof, true)] {
            let (a, c) = (v(rim[i]), v(rim[i + 1]));
            let span = (c - a).length();
            // The reviewed ring has positive signed area; its exterior here
            // faces west, south across the setback, then west again.
            let normal = V::Y.cross((c - a).unit());
            let f = Frame {
                p: (a + c) * 0.5,
                normal,
            };
            let band = |b: &mut Builder, y, h, depth: f32, tint| {
                f.block(
                    b,
                    Plaster,
                    tint,
                    V(0., y, depth * 0.5 - 0.015),
                    V(span - 0.66, h, depth + 0.03),
                )
            };
            if upper {
                // Two stepped courses flank a recessed shadow line. Keep
                // the parapet cap inside the original level-derived height.
                band(b, SOFFIT + 0.10, 0.20, 0.27, 0xf5f2e7);
                band(b, SOFFIT + 0.42, 0.44, 0.08, 0x8e8778);
                band(b, SOFFIT + 0.71, 0.14, 0.24, 0xfffdf5);
                band(b, height - 1.50, 0.13, 0.15, 0x847d71);
                band(b, height - 1.31, 0.25, 0.26, 0xfbf9f1);
                band(b, height - 1.11, 0.15, 0.32, 0xfffef6);
                band(b, height - 0.136, 0.242, 0.18, 0xc6c2b7);
            } else {
                band(b, 0.25, 0.48, 0.071, 0xaaa595);
                band(b, 4.19, 0.33, 0.051, 0x8b8272);
            }
            // The short transverse step carries the bands only. Do not
            // manufacture windows, a corner entrance or a path across it.
            if i == 11 {
                continue;
            }
            let bays = ((span - 1.40) / 3.24).round() as usize;
            let pitch = (span - 1.40) / bays as f32;
            for j in 0..bays {
                let centre = (j as f32 + 0.5 - bays as f32 * 0.5) * pitch;
                let bay = Frame {
                    p: f.at(centre, 0., 0.),
                    normal,
                };
                sash(b, bay, pitch - 0.68, upper, i + j);
            }
            for j in 0..=bays {
                let x = (j as f32 - bays as f32 * 0.5) * pitch;
                if upper {
                    f.block(b, Plaster, 0xfffef9, V(x, 6.97, 0.085), V(0.32, 3.54, 0.22));
                    f.block(b, Plaster, 0xf4f2e9, V(x, 5.36, 0.110), V(0.49, 0.29, 0.27));
                    f.block(b, Plaster, 0xf4efe2, V(x, 8.61, 0.102), V(0.48, 0.18, 0.26));
                } else {
                    f.block(
                        b,
                        Plaster,
                        0xfffdf7,
                        V(x, 2.32, 0.024),
                        V(0.38, 3.62, 0.108),
                    );
                }
            }
            spans.push(json!({"source_vertices":[i,i+1],"upper":upper,"bays":bays}));
        }
    }
    json!({
        "basis":"F-sector exterior vocabulary on two mapped west runs; not a surveyed elevation",
        "references":[
            "https://duac.org.in/Upload/City%20Level%20Studies/Landscape%20studies/653972439395802.pdf#page=9",
            "https://commons.wikimedia.org/wiki/File:Colonnade_of_f_block.JPG"
        ],
        "dimensions":"estimated","windows":spans,"bands_only":[11,12],
        "entrance":false,"interior":false,"arcade":false,"current_condition_verified":false
    })
}
