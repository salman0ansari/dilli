use dilli_streets::{DistrictMap, Material, Street, build, export};
use serde_json::{Value, json};

fn district(features: Value) -> DistrictMap {
    serde_json::from_value(json!({
        "name":"Synthetic fixture","origin":[0.,0.],"source":"test measurements",
        "attribution":"test author","features":features
    }))
    .unwrap()
}

fn sub(a: [f32; 3], b: [f32; 3]) -> [f32; 3] {
    [a[0] - b[0], a[1] - b[1], a[2] - b[2]]
}
fn cross(a: [f32; 3], b: [f32; 3]) -> [f32; 3] {
    [
        a[1] * b[2] - a[2] * b[1],
        a[2] * b[0] - a[0] * b[2],
        a[0] * b[1] - a[1] * b[0],
    ]
}
fn dot(a: [f32; 3], b: [f32; 3]) -> f32 {
    a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
}

fn check_scene(street: &Street) {
    for b in &street.batches {
        let n = b.positions.len();
        assert_eq!(
            [
                b.normals.len(),
                b.tangents.len(),
                b.uvs.len(),
                b.colors.len()
            ],
            [n; 4]
        );
        for i in 0..n {
            let normal = b.normals[i];
            let [x, y, z, sign] = b.tangents[i];
            let tangent = [x, y, z];
            assert!(
                b.positions[i]
                    .iter()
                    .chain(&b.uvs[i])
                    .all(|v| v.is_finite())
            );
            assert!(b.colors[i].iter().all(|v| (0.0..=1.0).contains(v)));
            assert!(dot(normal, tangent).abs() < 0.0001);
            assert!((dot(normal, normal) - 1.).abs() < 0.0001);
            assert!((dot(tangent, tangent) - 1.).abs() < 0.0001);
            assert_eq!(sign, -1.);
        }
        let (faces, tail) = b.indices.as_chunks::<3>();
        assert!(tail.is_empty() && !faces.is_empty());
        for face in faces {
            let [a, c, d] = face.map(|i| b.positions[i as usize]);
            let area = cross(sub(c, a), sub(d, a));
            assert!(
                dot(area, b.normals[face[0] as usize]) > 0.,
                "{:?} {face:?}",
                b.material
            );
        }
    }
}

#[test]
fn preserves_courtyard_holes_and_height_provenance() {
    let map = district(json!([{
        "id":"relation/1/outer/0","kind":"building",
        "points":[[0,0],[10,0],[10,10],[6,10],[6,8],[0,8],[0,0]],
        "holes":[[[1,1],[3,1],[3,3],[1,3],[1,1]]],
        "tags":{"height":"13.25 m","building:levels":"2"},
        "source":"fixture B","references":["local:fixture"]
    }]));
    let street = build(&map).unwrap();
    check_scene(&street);
    let f = &street.manifest["features"][0];
    assert_eq!(f["source"], "fixture B");
    assert_eq!(f["height_basis"], "tagged_height");
    assert_eq!(f["height_m"], 13.25);
    assert_eq!(f["facade"], "unverified");
    assert_eq!(
        street.manifest["buildings"][0]["holes"][0]
            .as_array()
            .unwrap()
            .len(),
        5
    );
    let batch = street
        .batches
        .iter()
        .find(|b| b.material == Material::Concrete)
        .unwrap();
    let mut roof = 0.;
    for face in batch.indices.as_chunks::<3>().0 {
        let [a, c, d] = face.map(|i| batch.positions[i as usize]);
        if a[1] == 13.25 {
            roof += cross(sub(c, a), sub(d, a))[1] * 0.5;
        }
    }
    // 100 - twelve square metres of notch - four of courtyard.
    assert!((roof - 84.).abs() < 0.001);
}

#[test]
fn estimates_are_explicit_and_underground_does_not_surface() {
    let map = district(json!([
        {"id":"way/1","kind":"building","points":[[0,0],[4,0],[4,4],[0,4]],"tags":{"building:levels":"3"}},
        {"id":"way/2","kind":"building","points":[[7,0],[10,0],[10,5],[7,5]]},
        {"id":"way/3","kind":"building","points":[[7,0],[10,0],[10,5],[7,5]],"tags":{"layer":"-2"}},
        {"id":"way/4","kind":"path","points":[[0,2],[2,3]],"tags":{"tunnel":"yes"}},
        {"id":"way/5","kind":"road","points":[[0,4],[3,6]],"tags":{"access":"private"}},
        {"id":"node/6","kind":"landmark","points":[[15,10]],"references":["local:anchor"]}
    ]));
    let street = build(&map).unwrap();
    let f = &street.manifest["features"];
    assert_eq!(f[0]["height_basis"], "estimated_from_levels");
    assert_eq!(f[1]["height_basis"], "estimated_unmeasured");
    for i in 2..5 {
        assert_eq!(f[i]["status"], "omitted");
        assert_eq!(f[i]["primitives"], json!([]));
    }
    assert_eq!(street.manifest["buildings"].as_array().unwrap().len(), 2);
    assert_eq!(street.manifest["landmarks"][0]["asset"], Value::Null);
    assert_eq!(
        street.manifest["landmarks"][0]["references"][0],
        "local:anchor"
    );
}

fn synthetic_ring() -> DistrictMap {
    let arc = |radius: f32, i: i32| {
        let a = i as f32 * 0.11;
        [radius * a.cos(), radius * a.sin()]
    };
    let front: Vec<_> = (-6..=6).map(|i| arc(48., i)).collect();
    let points: Vec<_> = front
        .iter()
        .copied()
        .chain((-6..=6).rev().map(|i| arc(66., i)))
        .collect();
    let mut map = district(json!([
        {"id":"fixture/building","kind":"building","facade":"colonnade","references":["fixture:arcade"],"tags":{"height":"10.5"},"points":points},
        {"id":"fixture/road","kind":"road","tags":{"lanes":"3"},"points":[[20,-36],[20,-24],[21,2],[20,20],[20,20],[16,31]]},
        {"id":"fixture/walk","kind":"path","tags":{"width":"2.15"},"points":[[17,-11],[17,0],[19,1]]}
    ]));
    map.circle_center = Some([0., 0.]);
    map
}

#[test]
fn fitted_arc_tracks_the_rim_and_keeps_a_passage() {
    let map = synthetic_ring();
    let street = build(&map).unwrap();
    check_scene(&street);
    let descriptor = &street.manifest["features"][0];
    assert_eq!(descriptor["facade"], "estimated_colonnade");
    assert!(descriptor["public_label"].is_null());
    assert_eq!(descriptor["fitting"]["dimensions"], "estimated");
    let roof = &descriptor["roof_outline"];
    let walls = &street.manifest["buildings"][0]["outer"];
    for i in 0..13 {
        let radius = |p: &Value| p[0].as_f64().unwrap().hypot(p[1].as_f64().unwrap());
        assert!((radius(&roof[i]) - 48.).abs() < 0.001);
        // Offset lines meet at a miter. Measure the perpendicular gap to
        // the mapped segment rather than a radius at the bend.
        let point = |p: &Value| [p[0].as_f64().unwrap(), p[1].as_f64().unwrap()];
        let [x, z] = point(&roof[i]);
        let [u, w] = point(&roof[if i == 12 { 11 } else { i + 1 }]);
        let [xx, zz] = point(&walls[i]);
        let distance = ((xx - x) * (w - z) - (zz - z) * (u - x)).abs() / (u - x).hypot(w - z);
        assert!((distance - 3.65).abs() < 0.001);
    }
    let count = descriptor["fitting"]["columns"].as_u64().unwrap() as usize;
    assert!(count > 20);
    for rect in &street.manifest["obstacles"].as_array().unwrap()[..count] {
        let mid = |i: usize| (rect[i].as_f64().unwrap() + rect[i + 2].as_f64().unwrap()) * 0.5;
        assert!((48.0..48.24).contains(&mid(0).hypot(mid(1))));
    }
    assert_eq!(
        street.manifest["features"][1]["width_basis"],
        "estimated_from_lanes"
    );
    assert_eq!(
        street.manifest["features"][2]["width_basis"],
        "tagged_width"
    );
}

#[test]
fn glb_is_deterministic_aligned_and_material_keyed() {
    let map = synthetic_ring();
    let street = build(&map).unwrap();
    let data = export::glb(&street).unwrap();
    assert_eq!(data, export::glb(&build(&map).unwrap()).unwrap());
    let u32_at = |i: usize| u32::from_le_bytes(data[i..i + 4].try_into().unwrap()) as usize;
    assert_eq!(&data[..4], b"glTF");
    assert_eq!(u32_at(4), 2);
    assert_eq!(u32_at(8), data.len());
    let len = u32_at(12);
    assert!(len.is_multiple_of(4));
    assert_eq!(&data[16..20], b"JSON");
    assert_eq!(&data[24 + len..28 + len], b"BIN\0");
    assert_eq!(u32_at(20 + len) + 28 + len, data.len());
    let doc: Value = serde_json::from_slice(&data[20..20 + len]).unwrap();
    assert_eq!(doc["asset"]["copyright"], map.attribution);
    for (index, batch) in street.batches.iter().enumerate() {
        assert_eq!(doc["materials"][index]["name"], batch.material.name());
        let mesh = &doc["meshes"][0]["primitives"][index];
        assert_eq!(mesh["material"], index);
        let a = mesh["indices"].as_u64().unwrap() as usize;
        assert_eq!(doc["accessors"][a]["count"], batch.indices.len());
    }
}

#[test]
fn invalid_identity_coordinates_and_flat_polygons_are_rejected() {
    let mut map = synthetic_ring();
    map.features.push(map.features[0].clone());
    assert!(build(&map).is_err());
    map.features.pop();
    map.features[0].points = vec![[0., 0.], [1., 1.], [2., 2.]];
    assert!(build(&map).is_err());
    map.features[0].points[2] = [f32::NAN, 0.];
    assert!(build(&map).is_err());
}

#[test]
fn a_curve_or_stale_object_id_does_not_prove_a_colonnade() {
    let mut map = synthetic_ring();
    map.features[0].references.clear();
    map.features[0].id = "relation/17233578".into();
    let street = build(&map).unwrap();
    assert_eq!(street.manifest["features"][0]["facade"], "unverified");
    assert!(street.manifest["features"][0]["public_label"].is_null());
    assert!(
        !street
            .batches
            .iter()
            .any(|b| b.material == Material::DisplayGlass)
    );
    map.features[0].references.push("  ".into());
    assert!(build(&map).unwrap().manifest["features"][0]["fitting"].is_null());
}

#[test]
fn isolated_display_material_keeps_transoms_and_water_out() {
    let mut map = synthetic_ring();
    map.features.push(
        serde_json::from_value(json!({
            "id":"fixture/pool","kind":"water","points":[[0,0],[3,0],[3,5],[0,5]]
        }))
        .unwrap(),
    );
    for _ in 0..2 {
        let street = build(&map).unwrap();
        check_scene(&street);
        let batch = |mat| street.batches.iter().find(|b| b.material == mat).unwrap();
        for p in &batch(Material::DisplayGlass).positions {
            assert!((0.269..=2.771).contains(&p[1]));
        }
        assert!(batch(Material::Glass).positions.iter().all(|p| p[1] > 3.));
        assert!(
            batch(Material::Water)
                .normals
                .iter()
                .all(|p| p == &[0., 1., 0.])
        );
        map.features[0].points.reverse();
    }
}

#[test]
fn public_crossings_cut_the_fence_but_hidden_ways_do_not() {
    let mut map = district(json!([
        {"id":"way/164675825","kind":"park","points":[[-20,-20],[20,-20],[20,20],[-20,20]]},
        {"id":"way/80499787","kind":"path","points":[[2,2],[33,2]],"tags":{"level":"0"}},
        {"id":"established/duplicate","kind":"path","points":[[33,2],[2,2]]},
        {"id":"private","kind":"path","points":[[2,2],[-32,2]],"tags":{"access":"private"}},
        {"id":"underground","kind":"path","points":[[2,2],[2,33]],"tags":{"level":"-1"}}
    ]));
    map.circle_center = Some([0., 0.]);
    let street = build(&map).unwrap();
    check_scene(&street);
    let m = &street.manifest;
    let gates = m["parks"][0]["gates"].as_array().unwrap();
    assert_eq!(gates.len(), 1);
    assert_eq!(gates[0]["at"], json!([20., 2.]));
    assert_eq!(gates[0]["path_id"], "way/80499787");
    assert_eq!(m["anchors"]["central-park.path"]["at"], json!([2., 2.]));
    let mut run = 0.;
    for span in m["barriers"].as_array().unwrap() {
        let [[x, z], [xx, zz]]: [[f64; 2]; 2] = serde_json::from_value(span.clone()).unwrap();
        run += (xx - x).hypot(zz - z);
        if x == 20. && xx == 20. {
            assert!(z.max(zz) <= -0.75 || z.min(zz) >= 4.75);
        }
    }
    assert!((run - 154.5).abs() < 0.01);
    map.features.truncate(1);
    let only_park = build(&map).unwrap();
    assert_eq!(only_park.manifest["barriers"], json!([]));
}

#[test]
fn approach_requires_a_real_public_surface_endpoint_and_excludes_the_gate() {
    let mut map = district(json!([
        {"id":"way/1465628557","kind":"path","points":[[0,0],[8,0]],"tags":{"highway":"footway","width":"2.4"}},
        {"id":"node/928610585","kind":"landmark","points":[[8,0]],"tags":{"railway":"subway_entrance","level":"0"}}
    ]));
    let street = build(&map).unwrap();
    let area = &street.manifest["approaches"]["rajiv-chowk"];
    assert_eq!(area["station_modelled"], false);
    assert_eq!(area["width_basis"], "tagged_width");
    let polygon: Vec<[f32; 2]> = serde_json::from_value(area["outer"].clone()).unwrap();
    assert!(
        polygon
            .iter()
            .all(|p| p[0] > 0.4 && p[0] < 6.66 && (p[1].abs() - 1.2).abs() < 0.001)
    );
    map.features[0].points.reverse();
    assert_eq!(
        build(&map).unwrap().manifest["approaches"]["rajiv-chowk"],
        *area
    );
    map.features[1].tags.insert("level".into(), "-1".into());
    assert_eq!(build(&map).unwrap().manifest["approaches"], json!({}));
    map.features.pop();
    assert_eq!(build(&map).unwrap().manifest["approaches"], json!({}));
}

#[test]
fn mapped_tree_takes_precedence_over_landscaping_even_if_last() {
    let mut map = synthetic_ring();
    let baseline = build(&map).unwrap();
    let tree = baseline.manifest["trees"][0].clone();
    assert!(!tree.is_null());
    map.features.push(
        serde_json::from_value(json!({
            "id":"fixture/tree","kind":"tree","points":[tree]
        }))
        .unwrap(),
    );
    let street = build(&map).unwrap();
    let sites = street.manifest["tree_sites"].as_array().unwrap();
    assert_eq!(sites[0]["source_id"], "fixture/tree");
    assert_eq!(sites[0]["placement"], "mapped_point");
    let q: [f64; 2] = serde_json::from_value(tree).unwrap();
    for site in &sites[1..] {
        let p: [f64; 2] = serde_json::from_value(site["at"].clone()).unwrap();
        assert!((p[0] - q[0]).hypot(p[1] - q[1]) >= 10.);
    }
}

#[test]
fn crossing_paint_needs_a_tag_and_cuts_require_a_public_shared_node() {
    let mut map = district(json!([
        {"id":"way/23133486","kind":"road","points":[[-30,0],[-10,0],[10,0],[30,0]],"tags":{"lanes":"3"}},
        {"id":"foot/signed","kind":"path","points":[[-10,7],[-10,0],[-10,-7]],"tags":{"footway":"crossing","crossing:markings":"yes"}},
        {"id":"foot/unsigned","kind":"path","points":[[10,7],[10,0],[10,-7]],"tags":{"footway":"crossing"}},
        {"id":"foot/private","kind":"path","points":[[30,7],[30,0],[30,-7]],"tags":{"footway":"crossing","access":"private","crossing:markings":"yes"}},
        {"id":"foot/separate","kind":"path","points":[[20,3],[20,7]],"tags":{"footway":"crossing"}}
    ]));
    let street = build(&map).unwrap();
    check_scene(&street);
    let cuts = street.manifest["crossings"].as_array().unwrap();
    assert_eq!(cuts.len(), 2);
    assert_eq!(cuts[0]["painted"], true);
    assert_eq!(cuts[1]["painted"], false);
    let features = street.manifest["features"].as_array().unwrap();
    assert_eq!(features[1]["primitives"][0]["material"], "enamel");
    assert_eq!(features[2]["primitives"], json!([]));
    assert_eq!(features[3]["status"], "omitted");
    map.features[1]
        .tags
        .insert("crossing:markings".into(), "no".into());
    let unpainted = build(&map).unwrap();
    assert_eq!(unpainted.manifest["features"][1]["primitives"], json!([]));
    assert_eq!(unpainted.manifest["crossings"][0]["painted"], false);
}

#[test]
fn parking_is_estimated_safely_spaced_and_only_on_an_eligible_aisle() {
    let mut map = district(json!([
        {"id":"way/23133486","kind":"road","points":[[125,-24],[125,24]],"tags":{"highway":"tertiary"}},
        {"id":"way/aisle","kind":"road","points":[[148,-20],[148,20]],"tags":{"highway":"service","service":"parking_aisle","surface":"asphalt"}},
        {"id":"foot/walk","kind":"path","points":[[137,0],[159,0]],"tags":{"highway":"footway"}},
        {"id":"tree/last","kind":"tree","points":[[153,10]]}
    ]));
    map.circle_center = Some([0., 0.]);
    let street = build(&map).unwrap();
    check_scene(&street);
    let sites = street.manifest["parking_sites"].as_array().unwrap();
    assert!(sites.len() >= 8);
    for (i, slot) in sites.iter().enumerate() {
        let [x, z]: [f32; 2] = serde_json::from_value(slot["at"].clone()).unwrap();
        let [dx, dz]: [f32; 2] = serde_json::from_value(slot["forward"].clone()).unwrap();
        assert_eq!(slot["source_id"], "way/aisle");
        assert_eq!(slot["placement"], "estimated_parking");
        assert!((dx.hypot(dz) - 1.).abs() < 1e-5);
        assert!(dx * (148. - x) > 0.);
        assert!(z.abs() > 3.6);
        assert!((x - 153.).hypot(z - 10.) > 1.8);
        for other in &sites[..i] {
            let [u, w]: [f32; 2] = serde_json::from_value(other["at"].clone()).unwrap();
            assert!((x - u).abs() > 4.62 || (z - w).abs() > 2.42);
        }
    }
    map.features[1].tags.remove("surface");
    assert_eq!(build(&map).unwrap().manifest["parking_sites"], json!([]));
    map.features[1]
        .tags
        .insert("surface".into(), "asphalt".into());
    map.features[1]
        .tags
        .insert("access".into(), "private".into());
    assert_eq!(build(&map).unwrap().manifest["parking_sites"], json!([]));
}

#[test]
fn an_amenity_hint_never_overrides_a_tagged_height_or_level_count() {
    let mut map = district(json!([{
        "id":"way/utility","kind":"building","points":[[0,0],[6,0],[6,5],[0,5]],
        "tags":{"amenity":"toilets"}
    }]));
    let fitted = build(&map).unwrap();
    check_scene(&fitted);
    let info = &fitted.manifest["buildings"][0];
    assert_eq!(info["height_basis"], "estimated_single_storey_amenity");
    assert_eq!(info["facade"], "unverified");
    assert!(info["public_label"].is_null());
    map.features[0]
        .tags
        .insert("building:levels".into(), "2".into());
    assert_eq!(
        build(&map).unwrap().manifest["buildings"][0]["height_basis"],
        "estimated_from_levels"
    );
    map.features[0].tags.insert("height".into(), "4.5".into());
    let measured = build(&map).unwrap();
    assert_eq!(measured.manifest["buildings"][0]["height_m"], 4.5);
    assert_eq!(
        measured.manifest["buildings"][0]["height_basis"],
        "tagged_height"
    );
}

#[test]
fn wayfinding_is_bilingual_double_sided_and_clears_the_playable_strip() {
    let mut map = district(json!([
        {"id":"way/1465628557","kind":"path","points":[[194.65,-254.95],[200.28,-259.79]],"tags":{"highway":"footway"}},
        {"id":"node/928610585","kind":"landmark","points":[[200.28,-259.79]],"tags":{"railway":"subway_entrance","level":"0"}}
    ]));
    let street = build(&map).unwrap();
    check_scene(&street);
    let fixture = &street.manifest["fixtures"][0];
    assert_eq!(fixture["source_id"], "node/928610585");
    assert_eq!(fixture["station_modelled"], false);
    let text = fixture["label"].as_str().unwrap();
    assert!(text.contains("राजीव चौक") && text.contains("GATE 1"));
    let sign = street
        .batches
        .iter()
        .find(|b| b.material == Material::Signage)
        .unwrap();
    assert!(sign.positions.iter().all(|p| p[1] > 2.32));
    assert!(sign.normals.iter().any(|n| n[0] > 0.5) && sign.normals.iter().any(|n| n[0] < -0.5));
    let [cx, cz]: [f32; 2] = serde_json::from_value(fixture["at"].clone()).unwrap();
    for post in fixture["posts"].as_array().unwrap() {
        let [x, z]: [f32; 2] = serde_json::from_value(post.clone()).unwrap();
        assert!((x - cx).hypot(z - cz) > 1.025 + 0.32 + 0.11 * 2_f32.sqrt());
    }
    assert_eq!(street.manifest["obstacles"].as_array().unwrap().len(), 2);
    map.features[1].tags.insert("level".into(), "-1".into());
    let hidden = build(&map).unwrap();
    assert_eq!(hidden.manifest["fixtures"], json!([]));
    assert_eq!(hidden.manifest["obstacles"], json!([]));
    assert!(
        !hidden
            .batches
            .iter()
            .any(|b| b.material == Material::Signage)
    );
}

#[test]
fn a_mapped_park_flag_is_separate_from_the_story_and_not_guessed_on_other_maps() {
    let mut map: DistrictMap = serde_json::from_str(include_str!(
        "../../../data/connaught-place/ring-excerpt.json"
    ))
    .unwrap();
    map.features
        .retain(|f| f.id == "way/164675825" || f.id == "way/80499787");
    let mounted = build(&map).unwrap();
    check_scene(&mounted);
    let node = mounted.manifest["features"]
        .as_array()
        .unwrap()
        .last()
        .unwrap();
    assert_eq!(node["id"], "node/3686760511");
    assert_eq!(node["placement"], "mapped_point");
    assert_eq!(node["fitting"]["pose"], "illustrative_static_drape");
    let at: [f32; 2] = serde_json::from_value(node["at"].clone()).unwrap();
    assert_eq!(at, [263.66, -75.86]);
    let mast = mounted
        .batches
        .iter()
        .find(|b| b.material == Material::PaintedMetal)
        .unwrap();
    let actual = mast.positions.iter().map(|p| p[1]).fold(0., f32::max);
    assert!((actual - 63.0936).abs() < 0.0001);

    // Same polygon but different projection: no locally fitted object.
    map.origin[1] += 0.01;
    let plain = build(&map).unwrap();
    assert!(plain.batches.iter().all(|b| b.material != Material::Fabric));
    for key in [
        "anchors",
        "approaches",
        "barriers",
        "parks",
        "trees",
        "camera",
        "target",
    ] {
        assert_eq!(plain.manifest[key], mounted.manifest[key]);
    }
    assert_eq!(
        plain.manifest["obstacles"].as_array().unwrap().len() + 1,
        mounted.manifest["obstacles"].as_array().unwrap().len()
    );

    map.origin = [77.2167, 28.6314];
    let mut moved_path = map.clone();
    moved_path
        .features
        .iter_mut()
        .find(|f| f.id == "way/80499787")
        .unwrap()
        .points = vec![[263., -75.86], [265., -75.86]];
    assert_eq!(build(&moved_path).unwrap().manifest["landmarks"], json!([]));
    let mut edited = map.clone();
    edited
        .features
        .iter_mut()
        .find(|f| f.id == "way/164675825")
        .unwrap()
        .points[1][0] += 0.05;
    assert_eq!(build(&edited).unwrap().manifest["landmarks"], json!([]));
    let mut own: dilli_streets::Feature =
        serde_json::from_str(include_str!("../../../data/connaught-place/flagpole.json")).unwrap();
    own.points[0] = [245., -110.];
    map.features.push(own);
    let explicit = build(&map).unwrap();
    assert_eq!(explicit.manifest["landmarks"].as_array().unwrap().len(), 1);
    assert_eq!(
        explicit.manifest["landmarks"][0]["at"],
        json!([245., -110.])
    );
    assert_eq!(explicit.manifest["landmarks"][0]["geometry"], "anchor_only");
}
