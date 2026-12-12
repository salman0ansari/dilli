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
