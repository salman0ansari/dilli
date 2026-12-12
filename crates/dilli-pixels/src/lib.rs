//! Dilli's original, dependency-free pixel art.
//!
//! Synthesize a sprite once per kind and variant, then cache it in the renderer.
//! Props and actors are anchored at the bottom center. Ground textures are opaque,
//! seamless squares for mapping onto the world's 2:1 isometric diamonds.
//!
//! ```
//! use dilli_pixels::{sprite, SpriteKind};
//! let walk_east = sprite(SpriteKind::Player, 2 * 4 + 1);
//! assert_eq!(walk_east.rgba.len(), 16 * 24 * 4);
//! ```

#![forbid(unsafe_code)]

mod buildings;
mod canvas;
mod ground;
mod palette;
mod player;
mod props;

use canvas::Canvas;

/// A logical asset, independent of texture IDs, the window system and the GPU.
#[derive(Clone, Copy, Debug, Eq, Hash, Ord, PartialEq, PartialOrd)]
pub enum SpriteKind {
    Home,
    Shop,
    Market,
    Metro,
    ChaiStall,
    Cycle,
    ERickshaw,
    Tree,
    StreetLight,
    Player,
    Ground,
    Path,
    Road,
}

impl SpriteKind {
    /// Source pixel size, before zoom or projection.
    pub const fn size(self) -> (u16, u16) {
        use SpriteKind::*;
        match self {
            Home | Shop | Market | Metro => (96, 96),
            ChaiStall => (48, 48),
            Cycle => (32, 24),
            ERickshaw => (48, 32),
            Tree => (48, 64),
            StreetLight => (24, 56),
            Player => (16, 24),
            Ground | Path | Road => (16, 16),
        }
    }
}

/// Top-to-bottom, tightly packed straight-alpha RGBA8 pixels. No premultiplication.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct Sprite {
    pub width: u16,
    pub height: u16,
    pub rgba: Vec<u8>,
}

/// Draw a new sprite. All variants are stable and wrap within their art set.
///
/// `Player` uses `outfit * 16 + direction * 4 + frame`. Directions are
/// south, west, east, north. Frames 0 and 2 are centered; 1 and 3 are strides.
/// Other sprites have four variations, selected with the two low bits.
pub fn sprite(kind: SpriteKind, variant: u32) -> Sprite {
    use SpriteKind::*;
    let (width, height) = kind.size();
    let mut c = Canvas::new(width, height);
    let v = (variant & 3) as usize;
    match kind {
        Home => buildings::home(&mut c, v),
        Shop => buildings::shop(&mut c, v),
        Market => buildings::market(&mut c, v),
        Metro => buildings::metro(&mut c, v),
        ChaiStall => props::chai(&mut c, v),
        Cycle => props::cycle(&mut c, v),
        ERickshaw => props::rickshaw(&mut c, v),
        Tree => props::tree(&mut c, v),
        StreetLight => props::lamp(&mut c, v),
        Player => player::draw(&mut c, variant),
        Ground => ground::earth(&mut c, v),
        Path => ground::paving(&mut c, v),
        Road => ground::asphalt(&mut c, v),
    }
    Sprite {
        width,
        height,
        rgba: c.rgba(),
    }
}
