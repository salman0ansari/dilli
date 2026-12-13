//! Divide dense street detail into cullable meshes. This changes the layout,
//! never the triangles, tint, outward normals or metric UV coordinates.
use super::{Batch, Binary, Street};
use serde_json::{Value, json};
use std::{collections::BTreeMap, io};

const CELL_METRES: f32 = 48.;
const MIN_BATCH: usize = 15_000;
const MIN_CELL: usize = 850;

#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord)]
enum Cell {
    Shared,
    Local(i32, i32),
}

impl Cell {
    fn name(self) -> String {
        match self {
            Self::Shared => "District shared".into(),
            Self::Local(x, z) => format!("District {x} {z}"),
        }
    }
}

// Union triangles that share an indexed vertex. This also keeps both sides
// of a quad together even if the first vertex of each triangle lies across a
// grid boundary. A single remap table may then be reused for every cell.
fn representative(link: &mut [u32], mut i: u32) -> u32 {
    while link[i as usize] != i {
        let next = link[i as usize];
        link[i as usize] = link[next as usize];
        i = next;
    }
    i
}

fn cells(src: &Batch, origin: [f32; 2]) -> Vec<Cell> {
    let tris = src.indices.as_chunks::<3>().0;
    let mut group: Vec<_> = (0..src.positions.len() as u32).collect();
    for tri in tris {
        let roots = tri.map(|v| representative(&mut group, v));
        let root = roots[0].min(roots[1]).min(roots[2]);
        for r in roots {
            group[r as usize] = root;
        }
    }
    let mut counts = BTreeMap::<Cell, usize>::new();
    let mut cells = Vec::with_capacity(tris.len());
    for tri in tris {
        let [x, _, z] = src.positions[representative(&mut group, tri[0]) as usize];
        let key = Cell::Local(
            ((x - origin[0]) / CELL_METRES).floor() as i32,
            ((z - origin[1]) / CELL_METRES).floor() as i32,
        );
        *counts.entry(key).or_default() += 1;
        cells.push(key);
    }
    // Background ribbons and sparse trim stay one draw per material, not a
    // draw per road segment. Heavy close detail remains cullable.
    for key in &mut cells {
        if counts[key] < MIN_CELL {
            *key = Cell::Shared;
        }
    }
    cells
}

type Runs = Vec<[usize; 2]>;

fn partition(src: &Batch, origin: [f32; 2]) -> BTreeMap<Cell, Runs> {
    let mut parts = BTreeMap::<Cell, Runs>::new();
    if src.indices.len() < 3 * MIN_BATCH {
        parts.insert(Cell::Shared, vec![[0, src.indices.len()]]);
        return parts;
    }
    for (n, key) in cells(src, origin).into_iter().enumerate() {
        let ranges = parts.entry(key).or_default();
        if let Some([start, len]) = ranges.last_mut()
            && *start + *len == n * 3
        {
            *len += 3;
        } else {
            ranges.push([n * 3, 3]);
        }
    }
    parts
}

fn append_vertex(src: &Batch, out: &mut Batch, i: usize) {
    out.positions.push(src.positions[i]);
    out.normals.push(src.normals[i]);
    out.tangents.push(src.tangents[i]);
    out.uvs.push(src.uvs[i]);
    out.colors.push(src.colors[i]);
}

fn gather(src: &Batch, runs: &Runs, remap: &mut [u32], unused: &[usize]) -> Batch {
    let mut out = Batch::new(src.material);
    // Tessellation can leave unused vertices after rejecting tiny slivers.
    // Keep their data once too, without introducing any new triangles.
    for &i in unused {
        append_vertex(src, &mut out, i);
    }
    for &[start, len] in runs {
        for &index in &src.indices[start..start + len] {
            let i = index as usize;
            if remap[i] == u32::MAX {
                remap[i] = out.positions.len() as u32;
                append_vertex(src, &mut out, i);
            }
            out.indices.push(remap[i]);
        }
    }
    out
}

fn check(src: &Batch) -> io::Result<()> {
    let n = src.positions.len();
    if n > u32::MAX as usize
        || src.indices.is_empty()
        || !src.indices.len().is_multiple_of(3)
        || src.indices.iter().any(|&i| i as usize >= n)
        || [
            src.normals.len(),
            src.tangents.len(),
            src.colors.len(),
            src.uvs.len(),
        ] != [n; 4]
    {
        return Err(io::Error::new(
            io::ErrorKind::InvalidInput,
            format!(
                "{}: invalid triangle indices or vertex attributes",
                src.material.name()
            ),
        ));
    }
    Ok(())
}

pub(super) fn meshes(street: &Street, bin: &mut Binary) -> io::Result<Vec<Value>> {
    let origin = [0, 1].map(|i| street.manifest["circle_center"][i].as_f64().unwrap_or(0.) as f32);
    let mut parts = BTreeMap::<Cell, Vec<Value>>::new();
    for (mat, src) in street.batches.iter().enumerate() {
        check(src)?;
        let layout = partition(src, origin);
        let single = layout.len() == 1;
        let mut remap = Vec::new();
        let mut unused = Vec::new();
        if !single {
            remap.resize(src.positions.len(), u32::MAX);
            for &index in &src.indices {
                remap[index as usize] = 0;
            }
            unused.extend(
                remap
                    .iter()
                    .enumerate()
                    .filter_map(|(i, &x)| (x == u32::MAX).then_some(i)),
            );
            remap.fill(u32::MAX);
        }
        for (cell, runs) in layout {
            let mut primitive = if single {
                bin.primitive(src, mat)
            } else {
                bin.primitive(&gather(src, &runs, &mut remap, &unused), mat)
            };
            unused.clear();
            // In output order, these runs point to the unchanged, logical
            // per-material index stream referenced in the district sidecar.
            primitive["extras"] = json!({"sourceIndexRanges":runs});
            parts.entry(cell).or_default().push(primitive);
        }
    }
    if parts.is_empty() {
        return Err(io::Error::new(
            io::ErrorKind::InvalidInput,
            "no street material batches",
        ));
    }
    Ok(parts
        .into_iter()
        .map(|(cell, primitives)| json!({"name":cell.name(),"primitives":primitives}))
        .collect())
}
