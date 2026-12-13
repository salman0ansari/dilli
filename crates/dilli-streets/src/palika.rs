//! Opt-in public terrace preview. No underground geometry, entrances, access
//! grants or assumed grade. The default export still uses the original square.
use super::geo::{self, lateral, paving, v};
use super::mesh::V;
use super::{Bounds, DistrictMap, Feature, Kind, Material::Pavers, Point, Scene, Street};
use serde_json::{Value, json};

pub(super) const FACING: &str = "way/1412503962";
const PARK: &str = "way/485053607";
const POINT: &str = "node/5810150756";
const STEPS: &str = "way/1306311539";
const NORTH: &str = "way/488537316";
const SOUTH: &str = "way/1306311531";
const LOOP: &str = "way/1566307658";
const END: Point = [217.68, 73.29];

/// Extend only the reviewed park footprint beyond the old south wall. This
/// experiment does not grant mission access or change any existing gate.
pub fn build_palika_preview(map: &DistrictMap) -> Result<Street, String> {
    // The side relief belongs to the reviewed end of the F sector only.
    // The existing Inner Circle run verifies the complete ordered outline,
    // including the step on the Palika side. Do not refit a changed map.
    let f = source(map, FACING, Kind::Building)?;
    let rim = geo::ring(&f.points)?;
    if f.tag("building") != "commercial"
        || f.tag("building:levels") != "3"
        || !f.tag("height").is_empty()
        || !f.holes.is_empty()
        || super::evidence::verified_runs(FACING, &rim) != [vec![14, 15, 16]]
    {
        return Err("recheck the Palika-facing outline and estimated levels".into());
    }
    super::build_variant(map, true)
}

fn source<'a>(map: &'a DistrictMap, id: &str, kind: Kind) -> Result<&'a Feature, String> {
    map.features
        .iter()
        .find(|f| f.id == id && f.kind == kind && f.hidden().is_none())
        .ok_or_else(|| format!("missing public Palika feature: {id}"))
}

// Follow the connected part of the lawn south of the original walking extent.
// Only the seam itself remains open. A changed outline needs another review.
fn notch(park: &Feature, cut: f32) -> Result<Vec<Point>, String> {
    let mut ring = geo::ring(&park.points)?;
    let i = ring
        .iter()
        .position(|p| p[1] < cut)
        .ok_or("Palika lawn misses the old boundary")?;
    ring.rotate_left(i);
    ring.push(ring[0]);
    let mut out = Vec::new();
    let mut crosses = 0;
    for pair in ring.windows(2) {
        let [a, b] = [pair[0], pair[1]];
        if (a[1] > cut) != (b[1] > cut) {
            crosses += 1;
            let s = (cut - a[1]) / (b[1] - a[1]);
            out.push([a[0] + s * (b[0] - a[0]), cut]);
        }
        if b[1] > cut {
            out.push(b);
        }
    }
    if crosses != 2 || !park.holes.is_empty() || (geo::area(&out).abs() - 9692.52).abs() > 0.1 {
        return Err("unreviewed Palika terrace extent".into());
    }
    if out[0][0] > out[out.len() - 1][0] {
        out.reverse();
    }
    Ok(out)
}

pub(super) fn append(
    map: &DistrictMap,
    scene: &mut Scene,
    records: &mut Vec<Value>,
    bounds: &mut Bounds,
) -> Result<Value, String> {
    let steps: Feature = serde_json::from_str(include_str!(
        "../../../data/connaught-place/palika-steps.json"
    ))
    .map_err(|e| e.to_string())?;
    let park = source(map, PARK, Kind::Park)?;
    let marker = source(map, POINT, Kind::Landmark)?;
    let path = source(map, LOOP, Kind::Path)?;
    let north = source(map, NORTH, Kind::Path)?;
    let south = source(map, SOUTH, Kind::Path)?;
    let [x0, _, x1, cut] = *bounds;
    if map.origin != [77.2167, 28.6314]
        || !map.attribution.contains("OpenStreetMap")
        || map.bounds.is_some()
        || map.circle_center.is_some()
        || (cut - 50.50064).abs() > 0.001
        || map.features.iter().any(|f| f.id == STEPS)
        || park.tag("leisure") != "park"
        || marker.tag("name") != "Palika Bazaar"
        || marker.points != [[216.39, 71.02]]
        || !path.points.contains(&END)
        || steps.id != STEPS
        || steps.kind != Kind::Path
        || steps.tag("highway") != "steps"
        || steps.tag("step_count") != "4"
        || steps.tag("surface") != "paving_stones"
        || steps.points != [[238.01, 3.56], [237.12, 6.57]]
        || !north
            .points
            .starts_with(&[steps.points[0], [239.37, -1.02]])
        || !south.points.starts_with(&[steps.points[1], [236.78, 7.71]])
        || [north, south].iter().any(|f| {
            f.tag("surface") != "paving_stones" || super::public_realm::road_width(f).0 != 2.05
        })
    {
        return Err("unreviewed Palika alignment; verify the source and levels".into());
    }
    let outline = notch(park, cut)?;
    let left = outline[0];
    let right = outline[outline.len() - 1];
    let old = *bounds;
    // Keep the outer safety wall just beyond the notched collision segments;
    // no parallel wall is placed across the new mouth.
    bounds[3] = outline.iter().map(|p| p[1]).fold(cut, f32::max) + 1.;
    let first = scene.barriers.len();
    scene.barriers.push([[x0, cut], left]);
    scene
        .barriers
        .extend(outline.windows(2).map(|p| [p[0], p[1]]));
    scene.barriers.push([right, [x1, cut]]);
    records.push(scene.record(&steps, &map.source, draw)?);
    Ok(json!({
        "id":"palika-terrace","park":PARK,"landmark":POINT,"junction":STEPS,
        "base_bounds":old,"outline":outline,"seam":[left,right],
        "gameplay_boundary":{"first_barrier":first,"count":scene.barriers.len()-first,"real_fence":false},
        "stop":{"at":END,"source_id":LOOP,"placement":"mapped_path_vertex"},
        "scope":"Public garden exterior only; flat game surface, not real-world access or elevation."
    }))
}

fn draw(scene: &mut Scene, steps: &Feature) -> Result<Value, String> {
    // Share the actual edge directions of the adjoining footways. Interpolate
    // end to end without overlays or z-fighting on the flat walking plane.
    let axis = |id: &str| -> Result<V, String> {
        let pts = &scene
            .paths
            .iter()
            .find(|(key, _)| key == id)
            .ok_or("missing Palika tread end")?
            .1;
        Ok(lateral(pts, 0) * 1.025)
    };
    let a = v(steps.points[0]) + V::Y * 0.025;
    let b = v(steps.points[1]) + V::Y * 0.025;
    let side0 = axis(NORTH)? * -1.;
    let side1 = axis(SOUTH)?;
    let edge = |t: f32| {
        let mid = a + (b - a) * t;
        let side = side0 + (side1 - side0) * t;
        [mid - side, mid + side]
    };
    for tread in 0..4 {
        // The four divisions are mapped, not their precise run, edge
        // treatment or rise. Leave all of them level with the public paths.
        let mut from = edge(tread as f32 / 4.);
        for (end, color) in [(0.055, 0x706960), (0.17, 0xfff8df), (1., 0xe7e1d4)] {
            let to = edge((tread as f32 + end) / 4.);
            paving(
                &mut scene.b,
                Pavers,
                color,
                [from[0], from[1], to[1], to[0]],
            );
            from = to;
        }
    }
    Ok(
        json!({"status":"mapped","surface_class":"steps","source_surface":"paving_stones",
        "step_count":4,"level_basis":"flattened_game_surface_no_surveyed_rise",
        "length_m":(b-a).length(),"width_m":2.05,"width_basis":"estimated_from_adjoining_paths",
        "finish":"illustrative_tread_divisions"}),
    )
}
