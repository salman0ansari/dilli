//! Original, unsurveyed directions at the mapped public-footway approach.
//! The bilingual sign is not a reproduction of any operator's sign or logo.
use super::geo::xz;
use super::mesh::{Builder, V, linear};
use super::{Material::*, Point, Scene};
use lyon_tessellation::{
    BuffersBuilder, FillOptions, FillTessellator, FillVertex, VertexBuffers, math::point,
    path::Path,
};
use serde_json::json;

type Label = Vec<Vec<Vec<Point>>>;

// Polygonized text, not an installed font or a dependency on a text engine.
// Contours are grouped by shaped glyph so holes such as the O stay open.
fn write_line(
    b: &mut Builder,
    label: &Label,
    origin: V,
    normal: V,
    width: f32,
    height: f32,
    ink: u32,
) -> Result<(), String> {
    let (mut lo, mut hi) = ([f32::INFINITY; 2], [f32::NEG_INFINITY; 2]);
    for p in label.iter().flatten().flatten() {
        for a in 0..2 {
            lo[a] = lo[a].min(p[a]);
            hi[a] = hi[a].max(p[a]);
        }
    }
    let scale = (width / (hi[0] - lo[0])).min(height / (hi[1] - lo[1]));
    let right = V::Y.cross(normal);
    let map = |p: Point| {
        origin
            + right * ((p[0] - (lo[0] + hi[0]) * 0.5) * scale)
            + V::Y * ((p[1] - (lo[1] + hi[1]) * 0.5) * scale)
    };
    let batch = &mut b.batches[Signage as usize];
    for glyph in label {
        let mut outline = Path::builder();
        for ring in glyph {
            outline.begin(point(ring[0][0], ring[0][1]));
            for p in &ring[1..] {
                outline.line_to(point(p[0], p[1]));
            }
            outline.close();
        }
        let mut geometry: VertexBuffers<Point, u32> = VertexBuffers::new();
        FillTessellator::new()
            .tessellate_path(
                &outline.build(),
                &FillOptions::default(),
                &mut BuffersBuilder::new(&mut geometry, |v: FillVertex| {
                    let p = v.position();
                    [p.x, p.y]
                }),
            )
            .map_err(|_| "sign glyph tessellation failed".to_owned())?;
        let base = batch.positions.len() as u32;
        for p in &geometry.vertices {
            batch.vertex(
                map(*p),
                normal,
                right,
                [p[0] * 0.001, -p[1] * 0.001],
                linear(ink),
            );
        }
        for &[i, j, k] in geometry.indices.as_chunks::<3>().0 {
            let [a, c, d] = [i, j, k].map(|ix| map(geometry.vertices[ix as usize]));
            let n = (c - a).cross(d - a);
            let area = n.0 * normal.0 + n.2 * normal.2;
            if area.abs() < 1e-8 {
                continue;
            }
            let order = if area > 0. { [i, j, k] } else { [i, k, j] };
            batch.indices.extend(order.map(|ix| ix + base));
        }
    }
    Ok(())
}

pub(super) fn gate(scene: &mut Scene, end: V, along: V, width: f32) -> Result<(), String> {
    if !(1.45..=3.1).contains(&width) {
        return Ok(());
    }
    let labels: [Label; 5] = serde_json::from_str(include_str!("../art/wayfinding/gate.json"))
        .map_err(|e| format!("embedded gate label: {e}"))?;
    let center = end - along * 0.32;
    let spread = (width * 0.5 + 0.30).max(1.56);
    let b = &mut scene.b;
    let mut posts = Vec::new();
    for side in [-1., 1.] {
        let p = center + V::Y.cross(along) * (spread * side);
        b.rod(Steel, 0x414c51, p, p + V::Y * 3.26, 0.046, 12);
        b.rod(Concrete, 0xc9c1aa, p, p + V::Y * 0.17, 0.109, 12);
        b.obstacles
            .push([p.0 - 0.11, p.2 - 0.11, p.0 + 0.11, p.2 + 0.11]);
        posts.push(xz(p));
    }
    b.prism(
        Steel,
        0xc1c4bf,
        center + V::Y * 2.83,
        V(2. * spread + 0.15, 0.93, 0.145),
        along,
    );
    for normal in [along, along * (-1.)] {
        let right = V::Y.cross(normal);
        let face = center + V::Y * 2.83 + normal * 0.077;
        b.panel(
            Signage,
            0x163b51,
            face,
            right * (2. * spread + 0.09),
            V::Y * 0.863,
        );
        b.panel(
            Signage,
            0xf7b831,
            face + normal * 0.006 + right * 1.036,
            right * 1.025,
            V::Y * 0.785,
        );
        let line = |x: f32, y: f32| face + normal * 0.014 + right * x + V::Y * y;
        for (i, (x, y, w, h, ink)) in [
            (-0.50, 0.168, 1.78, 0.300, 0xf8fcfe),
            (-0.50, -0.179, 1.8, 0.227, 0xf8fcfe),
            (0.80, 0.123, 0.406, 0.21, 0x153649),
            (0.80, -0.133, 0.406, 0.165, 0x153649),
            (1.298, 0., 0.338, 0.526, 0x153649),
        ]
        .into_iter()
        .enumerate()
        {
            write_line(b, &labels[i], line(x, y), normal, w, h, ink)?;
        }
    }
    scene.fixtures.push(json!({
        "kind":"wayfinding","source_id":"node/928610585","path_id":"way/1465628557",
        "label":"राजीव चौक / RAJIV CHOWK · गेट / GATE 1","placement":"estimated_public_exterior",
        "at":xz(center),"posts":posts,"clearance_m":2.365,"station_modelled":false
    }));
    Ok(())
}
