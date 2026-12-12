//! Offline atlas bake for the shared, estimated street-tree meshes.
//! cargo run --release --example bake_trees -- OUT_DIR
mod bark;
#[path = "../../src/field.rs"]
mod field;
mod leaves;

use std::error::Error;
use std::fs::{File, create_dir_all};
use std::io::BufWriter;
use std::path::Path;

type Result<T> = std::result::Result<T, Box<dyn Error>>;

fn write(path: &Path, pixels: &[u8], size: u32, color: bool) -> Result<()> {
    let output = BufWriter::new(File::create(path)?);
    let mut encoder = png::Encoder::new(output, size, size);
    encoder.set_color(png::ColorType::Rgba);
    encoder.set_depth(png::BitDepth::Eight);
    if color {
        encoder.set_source_srgb(png::SrgbRenderingIntent::Perceptual);
    }
    let mut writer = encoder.write_header()?;
    writer.write_image_data(pixels)?;
    writer.finish()?;
    Ok(())
}

fn main() -> Result<()> {
    let arg = std::env::args_os()
        .nth(1)
        .ok_or("usage: bake_trees OUT_DIR")?;
    let folder = Path::new(&arg);
    create_dir_all(folder)?;
    let leaves = leaves::atlas();
    write(
        &folder.join("foliage.png"),
        &leaves,
        leaves::WIDTH as u32,
        true,
    )?;
    let (base, relief) = bark::bake();
    write(
        &folder.join("bark_albedo.png"),
        &base,
        bark::SIZE as u32,
        true,
    )?;
    write(
        &folder.join("bark_normal.png"),
        &relief,
        bark::SIZE as u32,
        false,
    )?;
    Ok(())
}
