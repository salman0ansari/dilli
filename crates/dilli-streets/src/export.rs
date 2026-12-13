//! Minimal glTF 2.0 binary writer. No engine bindings or network access.
mod spatial;
use super::{Batch, Material, Street};
use serde_json::{Value, json};
use std::io;
use std::path::Path;

#[derive(Default)]
struct Binary {
    bytes: Vec<u8>,
    views: Vec<Value>,
    accessors: Vec<Value>,
}

impl Binary {
    fn accessor(&mut self, offset: usize, count: usize, shape: &str, format: u32) -> usize {
        let index = self.accessors.len();
        let view = self.views.len();
        let target = if shape == "SCALAR" { 34963 } else { 34962 };
        self.views.push(json!({"buffer":0,"byteOffset":offset,"byteLength":self.bytes.len()-offset,"target":target}));
        self.accessors
            .push(json!({"bufferView":view,"componentType":format,"count":count,"type":shape}));
        index
    }

    fn array<const N: usize>(&mut self, data: &[[f32; N]]) -> usize {
        let offset = self.bytes.len();
        for row in data {
            for component in row {
                self.bytes.extend(component.to_le_bytes());
            }
        }
        self.accessor(offset, data.len(), &format!("VEC{N}"), 5126)
    }

    fn primitive(&mut self, b: &Batch, index: usize) -> Value {
        let pos = self.array(&b.positions);
        let mut lo = b.positions[0];
        let mut hi = lo;
        for p in &b.positions {
            for i in 0..3 {
                lo[i] = lo[i].min(p[i]);
                hi[i] = hi[i].max(p[i]);
            }
        }
        self.accessors[pos]["min"] = json!(lo);
        self.accessors[pos]["max"] = json!(hi);
        let normal = self.array(&b.normals);
        let tangent = self.array(&b.tangents);
        let tex = self.array(&b.uvs);
        let offset = self.bytes.len();
        for color in &b.colors {
            for c in color {
                self.bytes
                    .extend(((c.clamp(0., 1.) * 65535.).round() as u16).to_le_bytes());
            }
        }
        let color = self.accessor(offset, b.colors.len(), "VEC4", 5123);
        self.accessors[color]["normalized"] = json!(true);
        let offset = self.bytes.len();
        for i in &b.indices {
            self.bytes.extend(i.to_le_bytes());
        }
        let indices = self.accessor(offset, b.indices.len(), "SCALAR", 5125);
        json!({"attributes":{"POSITION":pos,"NORMAL":normal,"TANGENT":tangent,"TEXCOORD_0":tex,"COLOR_0":color},"indices":indices,"material":index,"mode":4})
    }
}

fn material(m: Material) -> Value {
    // Neutral linear fallbacks when the game has not yet assigned its maps.
    let (metal, rough) = m.pbr();
    let base = match m {
        Material::Asphalt => [0.13, 0.13, 0.125, 1.],
        Material::Grass => [0.15, 0.24, 0.06, 1.],
        Material::Concrete => [0.53, 0.52, 0.49, 1.],
        Material::Pavers => [0.54, 0.50, 0.46, 1.],
        Material::Plaster => [0.83, 0.815, 0.78, 1.],
        Material::Sandstone => [0.49, 0.24, 0.15, 1.],
        _ => [1., 1., 1., 1.],
    };
    json!({"name":m.name(),"pbrMetallicRoughness":{"baseColorFactor":base,"metallicFactor":metal,"roughnessFactor":rough}})
}

fn chunk(out: &mut Vec<u8>, signature: &[u8; 4], data: &[u8]) {
    out.extend((data.len() as u32).to_le_bytes());
    out.extend(signature);
    out.extend(data);
}

/// Encode an engine-independent standard glTF scene, preserving metre scale.
pub fn glb(street: &Street) -> io::Result<Vec<u8>> {
    let mut bin = Binary::default();
    let shapes: Vec<_> = street
        .batches
        .iter()
        .enumerate()
        .map(|(i, b)| bin.primitive(b, i))
        .collect();
    encode(
        street,
        bin,
        vec![json!({"name":"Mapped street","primitives":shapes})],
        false,
    )
}

/// Encode the same triangles as separate spatial meshes for engine culling.
/// Each primitive carries `extras.sourceIndexRanges` so index ranges in the
/// unchanged sidecar can still be resolved after partitioning.
pub fn spatial_glb(street: &Street) -> io::Result<Vec<u8>> {
    let mut bin = Binary::default();
    let meshes = spatial::meshes(street, &mut bin)?;
    encode(street, bin, meshes, true)
}

fn encode(
    street: &Street,
    bin: Binary,
    meshes: Vec<Value>,
    partitioned: bool,
) -> io::Result<Vec<u8>> {
    let nodes: Vec<_> = meshes
        .iter()
        .enumerate()
        .map(|(i, m)| {
            let name = if partitioned {
                m["name"].as_str().unwrap_or("District")
            } else {
                "District"
            };
            json!({"name":name,"mesh":i})
        })
        .collect();
    let roots: Vec<_> = (0..nodes.len()).collect();
    let mats: Vec<_> = street
        .batches
        .iter()
        .map(|b| material(b.material))
        .collect();
    let manifest = json!({
        "asset":{"version":"2.0","generator":"DILLI metric public exteriors","copyright":street.manifest["attribution"]},
        "scene":0,"scenes":[{"name":"Public exterior","nodes":roots}],
        "nodes":nodes,"meshes":meshes,
        "materials":mats,"accessors":bin.accessors,"bufferViews":bin.views,
        "buffers":[{"byteLength":bin.bytes.len()}]
    });
    let mut json = serde_json::to_vec(&manifest)?;
    while !json.len().is_multiple_of(4) {
        json.push(b' ');
    }
    let total = u32::try_from(28 + json.len() + bin.bytes.len())
        .map_err(|_| io::Error::other("district exceeds GLB size limit"))?;
    let mut out = Vec::with_capacity(total as usize);
    out.extend(*b"glTF");
    out.extend(2u32.to_le_bytes());
    out.extend(total.to_le_bytes());
    chunk(&mut out, b"JSON", &json);
    chunk(&mut out, b"BIN\0", &bin.bytes);
    Ok(out)
}

/// Write a binary model and a sibling JSON provenance/collision manifest.
pub fn write(street: &Street, path: &Path) -> io::Result<()> {
    write_encoded(street, path, glb)
}

/// Write the optional spatial mesh layout and the same JSON sidecar.
pub fn write_spatial(street: &Street, path: &Path) -> io::Result<()> {
    write_encoded(street, path, spatial_glb)
}

fn write_encoded(
    street: &Street,
    path: &Path,
    encoder: fn(&Street) -> io::Result<Vec<u8>>,
) -> io::Result<()> {
    if !path.extension().is_some_and(|e| e == "glb") {
        return Err(io::Error::other("output path must end in .glb"));
    }
    std::fs::write(path, encoder(street)?)?;
    std::fs::write(
        path.with_extension("json"),
        serde_json::to_vec(&street.manifest)?,
    )
}
