//! Compare actual GLB buffers, not just counts or glTF JSON declarations.
use dilli_streets::{Batch, Material, Street, export};
use serde_json::{Value, json};

fn batch(material: Material, quads: usize) -> Batch {
    let mut b = Batch {
        material,
        positions: vec![],
        normals: vec![],
        tangents: vec![],
        uvs: vec![],
        colors: vec![],
        indices: vec![],
    };
    for i in 0..quads {
        // Four dense groups straddle grid lines. Interleave visits to the
        // same cell, and add one sparse island.
        let x = if i == 0 {
            300.
        } else {
            ((i / 200) % 4) as f32 * 48. - 96.
        };
        let z = (i % 200) as f32 * 0.1 - 10.;
        let base = b.positions.len() as u32;
        for (u, v) in [(0., 0.), (0., 1.), (1., 1.), (1., 0.)] {
            b.positions
                .push([x + u * 0.4 - 0.2, i as f32 * 0.001, z + v * 0.05]);
            b.normals.push([0., 1., 0.]);
            b.tangents.push([1., 0., 0., -1.]);
            b.uvs.push([u, v]);
            b.colors.push([0.25, u, v, 1.]);
        }
        // Different starting vertices, one shared edge.
        b.indices.extend([0, 1, 2, 2, 3, 0].map(|j| base + j));
    }
    // Retain an unreferenced vertex left behind by a rejected sliver.
    b.positions.push([1., 0., 2.]);
    b.normals.push([0., 1., 0.]);
    b.tangents.push([1., 0., 0., -1.]);
    b.uvs.push([0., 0.]);
    b.colors.push([0.8, 0.4, 0., 1.]);
    b
}

fn fixture(quads: usize) -> Street {
    Street {
        batches: vec![batch(Material::Plaster, quads), batch(Material::Signage, 1)],
        camera: [0., 1.65, 0.],
        target: [1., 1.65, 0.],
        manifest: json!({"circle_center":[0.,0.],"attribution":"fixture"}),
    }
}

fn word(bytes: &[u8]) -> usize {
    u32::from_le_bytes(bytes[..4].try_into().unwrap()) as usize
}

struct Glb<'a> {
    doc: Value,
    bin: &'a [u8],
}

impl<'a> Glb<'a> {
    fn parse(bytes: &'a [u8]) -> Self {
        assert_eq!(&bytes[..4], b"glTF");
        assert_eq!(word(&bytes[8..]), bytes.len());
        let end = 20 + word(&bytes[12..]);
        let doc = serde_json::from_slice(&bytes[20..end]).unwrap();
        assert_eq!(&bytes[end + 4..end + 8], b"BIN\0");
        Self {
            doc,
            bin: &bytes[end + 8..],
        }
    }

    fn bytes(&self, accessor: &Value) -> &[u8] {
        let a = &self.doc["accessors"][n(accessor)];
        let v = &self.doc["bufferViews"][n(&a["bufferView"])];
        let offset = n(&v["byteOffset"]);
        &self.bin[offset..offset + n(&v["byteLength"])]
    }
}

fn n(val: &Value) -> usize {
    val.as_u64().unwrap() as usize
}

#[test]
fn dense_partition_is_lossless_and_source_indices_round_trip() {
    let street = fixture(8000);
    let old = export::glb(&street).unwrap();
    let new = export::spatial_glb(&street).unwrap();
    assert!(new == export::spatial_glb(&street).unwrap());
    let before = Glb::parse(&old);
    let after = Glb::parse(&new);
    assert_eq!(before.doc["asset"], after.doc["asset"]);
    assert_eq!(before.doc["materials"], after.doc["materials"]);
    let meshes = after.doc["meshes"].as_array().unwrap();
    assert!(meshes.len() > 4);
    assert_eq!(after.doc["nodes"].as_array().unwrap().len(), meshes.len());
    let roots = after.doc["scenes"][0]["nodes"].as_array().unwrap();
    assert_eq!(roots.len(), meshes.len());
    for (i, node) in roots.iter().enumerate() {
        assert_eq!(n(&after.doc["nodes"][n(node)]["mesh"]), i);
    }
    for (m, b) in street.batches.iter().enumerate() {
        let mut seen = vec![false; b.indices.len()];
        let mut vertex_count = 0;
        let original = &before.doc["meshes"][0]["primitives"][m]["attributes"];
        for primitive in meshes
            .iter()
            .flat_map(|mesh| mesh["primitives"].as_array().unwrap())
            .filter(|p| n(&p["material"]) == m)
        {
            let attrs = &primitive["attributes"];
            let indices = after.bytes(&primitive["indices"]);
            let layouts = [
                ("POSITION", 12),
                ("NORMAL", 12),
                ("TANGENT", 16),
                ("TEXCOORD_0", 8),
                ("COLOR_0", 8),
            ]
            .map(|(key, stride)| {
                (
                    before.bytes(&original[key]),
                    after.bytes(&attrs[key]),
                    stride,
                )
            });
            vertex_count += layouts[0].1.len() / 12;
            let mut cursor = 0;
            for run in primitive["extras"]["sourceIndexRanges"].as_array().unwrap() {
                let start = n(&run[0]);
                let len = n(&run[1]);
                // Quads crossing cell boundaries must not be torn in half.
                assert_eq!((start % 6, len % 6), (0, 0));
                assert_ne!(len, 0);
                for (j, marker) in seen[start..start + len].iter_mut().enumerate() {
                    assert!(!*marker);
                    *marker = true;
                    let old_id = b.indices[start + j] as usize;
                    let new_id = word(&indices[cursor..]);
                    cursor += 4;
                    for (src, dst, stride) in layouts {
                        let (a, z) = (old_id * stride, new_id * stride);
                        assert_eq!(&src[a..a + stride], &dst[z..z + stride]);
                    }
                }
            }
            assert_eq!(cursor, indices.len());
        }
        assert!(seen.into_iter().all(|s| s));
        assert_eq!(vertex_count, b.positions.len());
    }
}

#[test]
fn sparse_batches_share_a_node_and_preserve_binary_buffers() {
    let street = fixture(10);
    let old = export::glb(&street).unwrap();
    let new = export::spatial_glb(&street).unwrap();
    let before = Glb::parse(&old);
    let after = Glb::parse(&new);
    assert!(before.bin == after.bin);
    assert_eq!(after.doc["nodes"].as_array().unwrap().len(), 1);
    assert_eq!(after.doc["nodes"][0]["name"], "District shared");
    let primitives = &after.doc["meshes"][0]["primitives"];
    assert_eq!(
        primitives[0]["extras"]["sourceIndexRanges"],
        json!([[0, 60]])
    );
    assert_eq!(
        primitives[1]["extras"]["sourceIndexRanges"],
        json!([[0, 6]])
    );
}

#[test]
fn rejects_incomplete_or_dangling_index_and_attribute_streams() {
    let mut street = fixture(3);
    street.batches[0].indices.push(3);
    assert!(export::spatial_glb(&street).is_err());
    street.batches[0].indices.pop();
    street.batches[0].indices[0] = u32::MAX;
    assert!(export::spatial_glb(&street).is_err());
    street.batches[0].indices[0] = 0;
    street.batches[0].colors.pop();
    assert!(export::spatial_glb(&street).is_err());
    street.batches.clear();
    assert!(export::spatial_glb(&street).is_err());
}
