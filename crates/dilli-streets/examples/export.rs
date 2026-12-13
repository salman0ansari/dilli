use dilli_streets::{DistrictMap, build, export};
use std::{error::Error, fs, path::PathBuf};

fn main() -> Result<(), Box<dyn Error>> {
    let mut args = std::env::args_os().skip(1).map(PathBuf::from).peekable();
    let spatial = args.next_if(|p| p.as_os_str() == "--spatial").is_some();
    let (Some(input), Some(output), None) = (args.next(), args.next(), args.next()) else {
        return Err("usage: export [--spatial] INPUT.json OUTPUT.glb".into());
    };
    if input == output.with_extension("json") {
        return Err("output sidecar would overwrite input".into());
    }
    let map: DistrictMap = serde_json::from_slice(&fs::read(input)?)?;
    let street = build(&map)?;
    if spatial {
        export::write_spatial(&street, &output)?;
    } else {
        export::write(&street, &output)?;
    }
    let faces = street
        .batches
        .iter()
        .map(|m| m.indices.len() / 3)
        .sum::<usize>();
    println!(
        "{}: {} mapped inputs, {} material batches, {} triangles",
        map.name,
        street.manifest["features"].as_array().map_or(0, Vec::len),
        street.batches.len(),
        faces
    );
    println!("Camera {:?} → {:?}", street.camera, street.target);
    Ok(())
}
