use dilli_streets::{DistrictMap, build, export};
use std::{error::Error, fs, path::PathBuf};

fn main() -> Result<(), Box<dyn Error>> {
    let mut args = std::env::args_os().skip(1).map(PathBuf::from);
    let (Some(input), Some(output), None) = (args.next(), args.next(), args.next()) else {
        return Err("usage: export INPUT.json OUTPUT.glb".into());
    };
    if input == output.with_extension("json") {
        return Err("output sidecar would overwrite input".into());
    }
    let map: DistrictMap = serde_json::from_slice(&fs::read(input)?)?;
    let street = build(&map)?;
    export::write(&street, &output)?;
    let faces = street
        .batches
        .iter()
        .map(|m| m.indices.len() / 3)
        .sum::<usize>();
    println!(
        "{}: {} mapped inputs, {} material batches, {} triangles",
        map.name,
        map.features.len(),
        street.batches.len(),
        faces
    );
    println!("Camera {:?} → {:?}", street.camera, street.target);
    Ok(())
}
