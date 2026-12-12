//! cargo run --release --example bake -- OUT_DIR [size] [seed]
use dilli_materials::{Surface, generate};
use std::error::Error;
use std::fs::{File, create_dir_all};
use std::io::BufWriter;
use std::path::{Path, PathBuf};

type Result<T> = std::result::Result<T, Box<dyn Error>>;

fn png(path: &Path, pixels: &[u8], size: u32, srgb: bool) -> Result<()> {
    let file = BufWriter::new(File::create(path)?);
    let mut encoder = png::Encoder::new(file, size, size);
    encoder.set_color(png::ColorType::Rgb);
    encoder.set_depth(png::BitDepth::Eight);
    if srgb {
        encoder.set_source_srgb(png::SrgbRenderingIntent::Perceptual);
    }
    let mut writer = encoder.write_header()?;
    let rgb: Vec<_> = pixels
        .as_chunks::<4>()
        .0
        .iter()
        .flat_map(|rgba| &rgba[..3])
        .copied()
        .collect();
    writer.write_image_data(&rgb)?;
    writer.finish()?;
    Ok(())
}

fn main() -> Result<()> {
    let mut args = std::env::args().skip(1);
    let target = PathBuf::from(args.next().ok_or("usage: bake OUT_DIR [size] [seed]")?);
    let size = args
        .next()
        .map(|s| s.parse::<u32>())
        .transpose()?
        .unwrap_or(1024);
    let seed = args
        .next()
        .map(|s| s.parse::<u32>())
        .transpose()?
        .unwrap_or(3);
    if args.next().is_some() {
        return Err("usage: bake OUT_DIR [size] [seed]".into());
    }
    create_dir_all(&target)?;
    for surface in Surface::ALL {
        let m = generate(surface, seed, size)?;
        let key = surface.name();
        for (name, pixels) in [
            ("albedo", &m.albedo),
            ("normal", &m.normal),
            ("orm", &m.orm),
        ] {
            png(
                &target.join(format!("{key}_{name}.png")),
                pixels,
                size,
                name == "albedo",
            )?;
        }
        println!("{key}: {size}px, {:?} m, seed {seed}", m.repeat_m);
    }
    Ok(())
}
