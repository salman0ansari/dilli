use dilli_streets::{DistrictMap, build, build_palika_preview, export};
use std::{error::Error, fs, path::PathBuf};

fn main() -> Result<(), Box<dyn Error>> {
    let mut args = std::env::args_os().skip(1).map(PathBuf::from).peekable();
    let mut spatial = false;
    let mut garden = false;
    while let Some(flag) = args.peek().and_then(|p| p.to_str()) {
        match flag {
            "--spatial" if !spatial => spatial = true,
            "--palika-terrace" if !garden => garden = true,
            _ => break,
        }
        args.next();
    }
    let (Some(input), Some(output), None) = (args.next(), args.next(), args.next()) else {
        return Err("usage: export [--spatial] [--palika-terrace] INPUT.json OUTPUT.glb".into());
    };
    if input == output.with_extension("json") {
        return Err("output sidecar would overwrite input".into());
    }
    let map: DistrictMap = serde_json::from_slice(&fs::read(input)?)?;
    let street = if garden {
        build_palika_preview(&map)?
    } else {
        build(&map)?
    };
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
