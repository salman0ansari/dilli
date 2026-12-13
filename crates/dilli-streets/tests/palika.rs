use dilli_streets::{DistrictMap, Kind, Material, Point, build, build_palika_preview};
use serde::Deserialize;
use serde_json::json;

fn map() -> DistrictMap {
    serde_json::from_str(include_str!(
        "../../../data/connaught-place/ring-excerpt.json"
    ))
    .unwrap()
}

#[test]
fn optional_terrace_is_additive_and_not_a_wider_strip() {
    let map = map();
    let old = build(&map).unwrap();
    let new = build_palika_preview(&map).unwrap();
    let a = &old.manifest;
    let b = &new.manifest;
    assert!(a.get("walking_extension").is_none());
    for (k, v) in a.as_object().unwrap() {
        if !matches!(k.as_str(), "features" | "barriers" | "bounds") {
            assert_eq!(&b[k], v, "changed {k}");
        }
    }
    let ext = &b["walking_extension"];
    assert_eq!(ext["base_bounds"], a["bounds"]);
    assert_eq!(ext["gameplay_boundary"]["real_fence"], false);
    let orig = a["features"].as_array().unwrap();
    let after = b["features"].as_array().unwrap();
    assert!(after.starts_with(orig));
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
