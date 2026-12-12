//! A fictional East Delhi neighbourhood, generated entirely from a seed.
//!
//! Grid coordinates increase east (+x) and south (+y). Movement is cardinal,
//! independent of the camera projection. POIs are **outside** their buildings:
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

use std::collections::VecDeque;

pub const WIDTH: u16 = 40;
pub const HEIGHT: u16 = 32;
const AREA: usize = WIDTH as usize * HEIGHT as usize;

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
    tiles: [Tile; AREA],
    buildings: Vec<Building>,
    pois: [Poi; 4],
}

impl World {
    pub fn generate(seed: u64) -> Self {
        generation::generate(seed)
    }

    pub const fn seed(&self) -> u64 {
        self.seed
    }

    pub const fn width(&self) -> u16 {
        WIDTH
    }

    pub const fn height(&self) -> u16 {
        HEIGHT
    }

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

    /// Back to front by isometric depth of the far (+x,+y) corner.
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
