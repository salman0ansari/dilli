//! Two fictional Delhi neighbourhoods connected by the Metro, generated from one seed.
//!
//! Grid coordinates increase east (+x) and south (+y). Routes use cardinal
//! tiles; continuous walking maps south to +z, with +y reserved for elevation.
//! POIs are **outside** their buildings:
//! a player can stand at a door without ever walking through a roof.
//!
//! ```
//! use dilli_world::{PoiKind, World};
//!
//! let city = World::generate(42);
//! let route = city.path(city.spawn(), city.poi(PoiKind::Metro)).unwrap();
//! assert_eq!(route.first(), Some(&city.spawn()));
//! assert_eq!(city.poi_at(*route.last().unwrap()), Some(PoiKind::Metro));
//! ```

#![forbid(unsafe_code)]

mod generation;
mod ground;

pub use ground::{GroundPos, PLAYER_RADIUS, TILE_SIZE};

use std::collections::VecDeque;

pub const WIDTH: u16 = 40;
pub const HEIGHT: u16 = 32;
const AREA: usize = WIDTH as usize * HEIGHT as usize;

/// A save identifies a neighbourhood by this district and its **base** seed.
#[derive(Clone, Copy, Debug, Eq, Hash, PartialEq)]
pub enum District {
    East,
    RangrezBagh,
}

impl District {
    /// The opposite end of the two-station line.
    pub const fn other(self) -> Self {
        match self {
            Self::East => Self::RangrezBagh,
            Self::RangrezBagh => Self::East,
        }
    }

    /// A fixed domain tag gives the print quarter its own reproducible layout
    /// stream. The original district uses the base seed without any mixing.
    pub const fn layout_seed(self, base: u64) -> u64 {
        match self {
            Self::East => base,
            Self::RangrezBagh => base ^ u64::from_be_bytes(*b"RANGREZ!"),
        }
    }
}

#[derive(Clone, Copy, Debug, Eq, Hash, PartialEq, Ord, PartialOrd)]
pub struct Point {
    pub x: u16,
    pub y: u16,
}

impl Point {
    pub const fn new(x: u16, y: u16) -> Self {
        Self { x, y }
    }

    fn index(self) -> usize {
        usize::from(self.y) * usize::from(WIDTH) + usize::from(self.x)
    }
}

#[derive(Clone, Copy, Debug, Eq, Hash, PartialEq)]
pub enum Tile {
    Road,
    Lane,
    Courtyard,
    Roof,
    Tree,
}

impl Tile {
    pub const fn is_walkable(self) -> bool {
        matches!(self, Self::Road | Self::Lane | Self::Courtyard)
    }
}

#[derive(Clone, Copy, Debug, Eq, Hash, PartialEq)]
pub enum PoiKind {
    Home,
    Food,
    Job,
    Metro,
}

impl PoiKind {
    pub const ALL: [Self; 4] = [Self::Home, Self::Food, Self::Job, Self::Metro];
}

#[derive(Clone, Copy, Debug, Eq, Hash, PartialEq)]
pub struct Poi {
    pub kind: PoiKind,
    pub at: Point,
}

/// One rectangular roof plot. The origin is the minimum x/y corner; width
/// and height count tiles. Style is a palette index in 0..=5.
#[derive(Clone, Copy, Debug, Eq, Hash, PartialEq)]
pub struct Building {
    pub origin: Point,
    pub width: u16,
    pub height: u16,
    pub storeys: u8,
    pub style: u8,
}

impl Building {
    pub fn contains(&self, p: Point) -> bool {
        p.x >= self.origin.x
            && p.x - self.origin.x < self.width
            && p.y >= self.origin.y
            && p.y - self.origin.y < self.height
    }
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct World {
    seed: u64,
    district: District,
    tiles: [Tile; AREA],
    buildings: Vec<Building>,
    pois: [Poi; 4],
}

impl World {
    /// Original starting district. Equivalent to `for_district(seed, District::East)`.
    pub fn generate(seed: u64) -> Self {
        Self::for_district(seed, District::East)
    }

    /// Restore a district from the base save seed, not its derived layout seed.
    pub fn for_district(seed: u64, district: District) -> Self {
        generation::generate(seed, district)
    }

    pub const fn district(&self) -> District {
        self.district
    }

    /// From a station door, build the connected district and return its
    /// station as the arrival point. Fares and time are the caller's concern;
    /// the current world is never mutated, even if the player cannot pay.
    ///
    /// ```
    /// use dilli_world::{District, PoiKind, World};
    /// let east = World::generate(4500);
    /// let station = east.poi(PoiKind::Metro);
    /// let (bagh, at) = east.ride(station).unwrap();
    /// assert_eq!(bagh.district(), District::RangrezBagh);
    /// assert_eq!(bagh.poi_at(at), Some(PoiKind::Metro));
    /// assert_eq!(bagh.ride(at), Some((east, station)));
    /// ```
    pub fn ride(&self, from: Point) -> Option<(Self, Point)> {
        if self.poi_at(from) != Some(PoiKind::Metro) {
            return None;
        }
        let destination = Self::for_district(self.seed, self.district.other());
        let arrival = destination.poi(PoiKind::Metro);
        Some((destination, arrival))
    }

    /// The same base seed on both sides of a Metro journey.
    pub const fn seed(&self) -> u64 {
        self.seed
    }

    pub const fn width(&self) -> u16 {
        WIDTH
    }

    pub const fn height(&self) -> u16 {
        HEIGHT
    }

    /// The local home door. Metro travel instead returns the arrival station.
    pub fn spawn(&self) -> Point {
        self.poi(PoiKind::Home)
    }

    /// Out-of-bounds coordinates return None, never a tile in the next row.
    pub fn tile(&self, p: Point) -> Option<Tile> {
        (p.x < WIDTH && p.y < HEIGHT).then(|| self.tiles[p.index()])
    }

    /// Rows from north to south, west to east within each row.
    pub fn tiles(&self) -> impl Iterator<Item = (Point, Tile)> + '_ {
        (0..HEIGHT).flat_map(move |y| {
            (0..WIDTH).map(move |x| {
                let p = Point::new(x, y);
                (p, self.tiles[p.index()])
            })
        })
    }

    /// Stable order by the sum of the far corner’s grid coordinates.
    pub fn buildings(&self) -> &[Building] {
        &self.buildings
    }

    pub fn building_at(&self, p: Point) -> Option<&Building> {
        if self.tile(p) != Some(Tile::Roof) {
            return None;
        }
        self.buildings.iter().find(|b| b.contains(p))
    }

    pub fn pois(&self) -> &[Poi] {
        &self.pois
    }

    pub fn poi(&self, kind: PoiKind) -> Point {
        self.pois[kind as usize].at
    }

    pub fn poi_at(&self, p: Point) -> Option<PoiKind> {
        self.pois.iter().find(|poi| poi.at == p).map(|poi| poi.kind)
    }

    pub fn is_walkable(&self, p: Point) -> bool {
        self.tile(p).is_some_and(Tile::is_walkable)
    }

    /// Accept only one-tile cardinal moves between walkable cells.
    pub fn step(&self, from: Point, dx: i32, dy: i32) -> Option<Point> {
        if !self.is_walkable(from) {
            return None;
        }
        let Point { x, y } = from;
        let to = match (dx, dy) {
            (0, -1) => Point::new(x, y.checked_sub(1)?),
            (1, 0) => Point::new(x + 1, y),
            (0, 1) => Point::new(x, y + 1),
            (-1, 0) => Point::new(x.checked_sub(1)?, y),
            _ => return None,
        };
        self.is_walkable(to).then_some(to)
    }

    /// Shortest legal walking route including both endpoints. Ties are
    /// resolved in stable north, east, south, west order.
    pub fn path(&self, from: Point, to: Point) -> Option<Vec<Point>> {
        if !self.is_walkable(from) || !self.is_walkable(to) {
            return None;
        }
        let mut previous = [None; AREA];
        previous[from.index()] = Some(from);
        let mut queue = VecDeque::from([from]);
        while let Some(p) = queue.pop_front() {
            if p == to {
                let mut route = vec![p];
                let mut cursor = p;
                while cursor != from {
                    cursor = previous[cursor.index()]?;
                    route.push(cursor);
                }
                route.reverse();
                return Some(route);
            }
            for (dx, dy) in [(0, -1), (1, 0), (0, 1), (-1, 0)] {
                if let Some(q) = self.step(p, dx, dy)
                    && previous[q.index()].is_none()
                {
                    previous[q.index()] = Some(p);
                    queue.push_back(q);
                }
            }
        }
        None
    }

    /// A row-major map, with one newline per row, for headless diagnostics.
    pub fn ascii(&self) -> String {
        let mut out = String::with_capacity(AREA + usize::from(HEIGHT));
        for (p, tile) in self.tiles() {
            out.push(match self.poi_at(p) {
                Some(PoiKind::Home) => 'H',
                Some(PoiKind::Food) => 'F',
                Some(PoiKind::Job) => 'J',
                Some(PoiKind::Metro) => 'M',
                None => match tile {
                    Tile::Road => '=',
                    Tile::Lane => '+',
                    Tile::Courtyard => '.',
                    Tile::Roof => '#',
                    Tile::Tree => 't',
                },
            });
            if p.x == WIDTH - 1 {
                out.push('\n');
            }
        }
        out
    }
}
