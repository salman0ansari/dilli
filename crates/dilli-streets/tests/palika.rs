use dilli_streets::{
    Batch, DistrictMap, Kind, Material, Point, Street, build, build_palika_preview,
};
use serde::Deserialize;
use serde_json::{Value, json};

fn map() -> DistrictMap {
    serde_json::from_str(include_str!(
        "../../../data/connaught-place/ring-excerpt.json"
    ))
    .unwrap()
}

const CENTRE: &str = "way/1566307660";

fn checked_parts<'a>(scene: &'a Street, part: &Value) -> (&'a Batch, &'a [u32]) {
    let mesh = scene
        .batches
        .iter()
        .find(|mesh| mesh.material.name() == part["material"].as_str().unwrap())
        .unwrap();
    let start = part["first_index"].as_u64().unwrap() as usize;
    let count = part["index_count"].as_u64().unwrap() as usize;
    (mesh, &mesh.indices[start..start + count])
}

// A local replacement can shift the subsequent batch offsets. Comparing
// indexed attributes, not just counts, catches unrelated geometry changes.
fn same_draw(old: &Street, new: &Street, original: &Value, variant: &Value) {
    let mut before = original.clone();
    let before_parts = before["primitives"].take();
    let mut after = variant.clone();
    let after_parts = after["primitives"].take();
    assert_eq!(before, after);
    let a = before_parts.as_array().unwrap();
    let b = after_parts.as_array().unwrap();
    assert_eq!(a.len(), b.len());
    for (s, t) in a.iter().zip(b) {
        let (left, p) = checked_parts(old, s);
        let (right, q) = checked_parts(new, t);
        assert_eq!(left.material, right.material);
        assert_eq!(p.len(), q.len());
        for (&u, &v) in p.iter().zip(q) {
            let (i, j) = (u as usize, v as usize);
            assert_eq!(left.positions[i], right.positions[j]);
            assert_eq!(left.normals[i], right.normals[j]);
            assert_eq!(left.tangents[i], right.tangents[j]);
            assert_eq!(left.uvs[i], right.uvs[j]);
            assert_eq!(left.colors[i], right.colors[j]);
        }
    }
}

fn shell_limits(new: &Street, feature: &Value) {
    let outer: Vec<Point> = serde_json::from_value(feature["roof_outline"].clone()).unwrap();
    assert_eq!(feature["height_basis"], "estimated_illustrative_shell");
    assert_eq!(feature["fitting"]["entrance"], false);
    let mut apex = f32::NEG_INFINITY;
    let mut size = 0;
    for part in feature["primitives"].as_array().unwrap() {
        let (mesh, indices) = checked_parts(new, part);
        size += indices.len() / 3;
        for &ix in indices {
            let [x, y, z] = mesh.positions[ix as usize];
            assert!(x.is_finite() && y.is_finite() && z.is_finite());
            apex = apex.max(y);
            // Every vertex must lie in all half-planes of the source ring.
            for (a, b) in outer.iter().zip(outer.iter().cycle().skip(1)) {
                assert!((b[0] - a[0]) * (z - a[1]) - (b[1] - a[1]) * (x - a[0]) >= -0.001);
            }
        }
    }
    assert!((apex - 3.42).abs() < 0.0001 && (1..4096).contains(&size));
}

#[test]
fn optional_terrace_keeps_the_previous_walk_and_all_unrelated_geometry() {
    let map = map();
    let old = build(&map).unwrap();
    let new = build_palika_preview(&map).unwrap();
    let a = &old.manifest;
    let b = &new.manifest;
    assert!(a.get("walking_extension").is_none());
    for (k, v) in a.as_object().unwrap() {
        if !matches!(k.as_str(), "features" | "barriers" | "bounds" | "buildings") {
            assert_eq!(&b[k], v, "changed {k}");
        }
    }
    let ext = &b["walking_extension"];
    assert_eq!(ext["base_bounds"], a["bounds"]);
    assert_eq!(ext["gameplay_boundary"]["real_fence"], false);
    let orig = a["features"].as_array().unwrap();
    let after = b["features"].as_array().unwrap();
    let old_buildings = a["buildings"].as_array().unwrap();
    let new_buildings = b["buildings"].as_array().unwrap();
    assert_eq!(old_buildings.len(), new_buildings.len());
    for (x, y) in old_buildings.iter().zip(new_buildings) {
        if x["id"] == CENTRE {
            for key in ["id", "outer", "holes", "public_label"] {
                assert_eq!(x[key], y[key]);
            }
            assert_eq!(y["height_basis"], "estimated_illustrative_shell");
        } else {
            assert_eq!(x, y);
        }
    }
    for (x, y) in orig.iter().zip(after) {
        if x["id"] == CENTRE {
            assert_eq!(x["id"], y["id"]);
            assert_eq!(x["roof_outline"], y["roof_outline"]);
            shell_limits(&new, y);
        } else {
            same_draw(&old, &new, x, y);
        }
    }
    assert_eq!(after.len(), orig.len() + 1);
    let steps = after.last().unwrap();
    assert_eq!(steps["id"], "way/1306311539");
    assert_eq!(steps["step_count"], 4);
    assert_eq!(steps["surface_class"], "steps");
    assert_eq!(steps["source_surface"], "paving_stones");
    assert_eq!(
        steps["level_basis"],
        "flattened_game_surface_no_surveyed_rise"
    );
    let old_edges = a["barriers"].as_array().unwrap();
    let new_edges = b["barriers"].as_array().unwrap();
    assert!(new_edges.starts_with(old_edges));
    let outline = ext["outline"].as_array().unwrap();
    let bounds = &a["bounds"];
    let mut chain = vec![json!([bounds[0], bounds[3]])];
    chain.extend_from_slice(outline);
    chain.push(json!([bounds[2], bounds[3]]));
    assert_eq!(
        new_edges[old_edges.len()..],
        chain.windows(2).map(|s| json!(s)).collect::<Vec<_>>()
    );
    assert_eq!(ext["seam"], json!([outline.first(), outline.last()]));
    let old_z = bounds[3].as_f64().unwrap();
    assert!(outline.iter().all(|p| p[1].as_f64().unwrap() >= old_z));
    assert!(outline.iter().any(|p| p[1].as_f64().unwrap() > 156.7));
    assert_eq!(old.batches.len(), new.batches.len());
    for (left, right) in old.batches.iter().zip(&new.batches) {
        assert_eq!(left.material, right.material);
        if [
            Material::Plaster,
            Material::Concrete,
            Material::Steel,
            Material::Glass,
            Material::PaintedMetal,
        ]
        .contains(&left.material)
        {
            // Every non-shell draw in these batches was compared independently above.
            continue;
        }
        assert!(right.positions.starts_with(&left.positions));
        assert!(right.indices.starts_with(&left.indices));
        assert!(right.colors.starts_with(&left.colors));
        let pavers = left.material == Material::Pavers;
        assert_eq!(
            right.indices.len() - left.indices.len(),
            if pavers { 72 } else { 0 }
        );
        if pavers {
            for ix in &right.indices[left.indices.len()..] {
                let i = *ix as usize;
                assert!(i >= left.positions.len());
                assert_eq!(right.positions[i][1], 0.025);
                assert_eq!(right.normals[i], [0., 1., 0.]);
            }
        }
    }
}

#[derive(Deserialize)]
struct Walk {
    outward: Vec<Point>,
    r#loop: Vec<Point>,
    r#return: Vec<Point>,
}

#[test]
fn every_leg_uses_shared_path_vertices_including_the_new_junction() {
    let mut map = map();
    let trip: Walk =
        serde_json::from_str(include_str!("../../../godot/tests/palika-route.json")).unwrap();
    let join = serde_json::from_str(include_str!(
        "../../../data/connaught-place/palika-steps.json"
    ))
    .unwrap();
    map.features.push(join);
    assert_eq!(trip.outward.last(), trip.r#loop.first());
    assert_eq!(trip.r#loop.first(), trip.r#loop.last());
    assert_eq!(trip.r#loop.last(), trip.r#return.first());
    assert_eq!(trip.r#return.last(), trip.outward.first());
    let mut metres = 0.;
    let mut joins = 0;
    for leg in [&trip.outward, &trip.r#loop, &trip.r#return] {
        for edge in leg.windows(2) {
            let f = map
                .features
                .iter()
                .find(|f| {
                    f.kind == Kind::Path
                        && f.points
                            .windows(2)
                            .any(|p| p == edge || p == [edge[1], edge[0]])
                })
                .expect("unmapped shortcut");
            if f.id == "way/1306311539" {
                joins += 1;
            }
            metres += (edge[1][0] - edge[0][0]).hypot(edge[1][1] - edge[0][1]);
        }
    }
    assert_eq!(joins, 2);
    assert!((metres - 377.419).abs() < 0.002);
}

#[test]
fn changed_geometry_or_an_already_present_junction_needs_a_refit() {
    let mut map = map();
    let idx = map
        .features
        .iter()
        .position(|f| f.id == "way/1306311531")
        .unwrap();
    let old = map.features[idx].points[0];
    map.features[idx].points[0][0] += 0.1;
    assert!(build_palika_preview(&map).is_err());
    map.features[idx].points[0] = old;
    let p = map
        .features
        .iter_mut()
        .find(|f| f.id == "way/485053607")
        .unwrap();
    p.points[1][0] += 1.;
    assert!(build_palika_preview(&map).is_err());
    let mut map = crate::map();
    map.features.push(
        serde_json::from_str(include_str!(
            "../../../data/connaught-place/palika-steps.json"
        ))
        .unwrap(),
    );
    assert!(build_palika_preview(&map).is_err());
}

#[test]
fn shell_requires_the_mapped_footprint_and_unmeasured_height() {
    for change in ["footprint", "height", "path"] {
        let mut map = map();
        let id = if change == "path" {
            "way/1566307658"
        } else {
            CENTRE
        };
        let f = map.features.iter_mut().find(|f| f.id == id).unwrap();
        if change == "height" {
            f.tags.insert("height".into(), "1.8".into());
        } else {
            f.points[1][1] += 1.;
        }
        assert!(build_palika_preview(&map).is_err());
    }
}
