//! Low-poly Delhi, built entirely from code. No textures, external files,
//! renderer, simulation or global RNG. Build once and cache per variant.
//!
//! Coordinates are right-handed, Y up, +Z toward the street. One unit is a
//! nominal eight-metre lot. Model origins are centered at pavement level.
//! Triangles have counterclockwise exterior winding and opaque baked color.
//!
//! ```
//! use dilli_lowpoly::{Kind, mesh};
//! let room = mesh(Kind::Home, 0);
//! assert_eq!(room.indices.len() % 3, 0);
//! ```
#![forbid(unsafe_code)]
mod buildings;
mod geometry;
mod paint;
mod props;

use geometry::Builder;

/// Models face +Z. Vehicles are parked parallel to the street.
#[derive(Clone, Copy, Debug, Eq, Hash, PartialEq)]
pub enum Kind {
    Home,
    Shop,
    Market,
    Metro,
    PrintShop,
    Workshop,
    ChaiStall,
    Tree,
    StreetLight,
    Player,
    Cycle,
    ERickshaw,
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Vertex {
    pub position: [f32; 3],
    pub color: [u8; 4],
}

#[derive(Clone, Debug, Default, PartialEq)]
pub struct Mesh {
    pub vertices: Vec<Vertex>,
    pub indices: Vec<u16>,
}

/// Build a deterministic model. The low two bits select the variant.
/// For a player, these are walk frames (0 and 2 standing, 1 and 3 striding);
/// the next two bits select the outfit. Rotate the player in the renderer.
pub fn mesh(kind: Kind, variant: u32) -> Mesh {
    use Kind::*;
    let mut b = Builder::default();
    let v = (variant & 3) as usize;
    match kind {
        Home => buildings::home(&mut b, v),
        Shop => buildings::shop(&mut b, v),
        Market => buildings::market(&mut b, v),
        Metro => buildings::metro(&mut b, v),
        PrintShop => buildings::print_shop(&mut b, v),
        Workshop => buildings::workshop(&mut b, v),
        ChaiStall => props::chai(&mut b, v),
        Tree => props::tree(&mut b, v),
        StreetLight => props::lamp(&mut b, v),
        Player => props::player(&mut b, v, ((variant >> 2) & 3) as usize),
        Cycle => props::cycle(&mut b, v),
        ERickshaw => props::rickshaw(&mut b, v),
    }
    b.finish()
}
