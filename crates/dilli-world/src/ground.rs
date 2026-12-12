//! Flat-ground player collision. A roof or tree occupies its whole tile.
//! Elevation and the camera are deliberately outside this module.
use super::{HEIGHT, PoiKind, Point, WIDTH, World};

/// Ground units per tile. The map starts at its north-west outer corner.
pub const TILE_SIZE: f32 = 4.0;
/// Radius of the player's horizontal collision disc, in ground units.
pub const PLAYER_RADIUS: f32 = 0.36;

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct GroundPos {
    pub x: f32,
    pub z: f32,
}

impl GroundPos {
    pub const fn new(x: f32, z: f32) -> Self {
        Self { x, z }
    }
}

impl World {
    /// Extent in world units, ordered (east-west, north-south).
    pub const fn ground_size(&self) -> (f32, f32) {
        (WIDTH as f32 * TILE_SIZE, HEIGHT as f32 * TILE_SIZE)
    }

    /// Convert a tile, e.g. a checked legacy save or route waypoint, to its centre.
    pub fn ground_center(&self, tile: Point) -> GroundPos {
        GroundPos::new(
            (f32::from(tile.x) + 0.5) * TILE_SIZE,
            (f32::from(tile.y) + 0.5) * TILE_SIZE,
        )
    }

    /// Locate even a blocked tile. Use `can_stand` before accepting a position.
    pub fn ground_tile(&self, p: GroundPos) -> Option<Point> {
        let (width, depth) = self.ground_size();
        if !(0.0..width).contains(&p.x) || !(0.0..depth).contains(&p.z) {
            return None;
        }
        Some(Point::new(
            (p.x / TILE_SIZE) as u16,
            (p.z / TILE_SIZE) as u16,
        ))
    }

    /// The complete disc must fit within the map and outside every obstacle.
    /// Nearest-point distance handles round corners without a square hitbox.
    pub fn can_stand(&self, p: GroundPos) -> bool {
        let (width, depth) = self.ground_size();
        let r = PLAYER_RADIUS;
        if !(r..=width - r).contains(&p.x) || !(r..=depth - r).contains(&p.z) {
            return false;
        }
        let column = |x: f32| (x / TILE_SIZE) as u16;
        for y in column(p.z - r)..=column(p.z + r).min(HEIGHT - 1) {
            for x in column(p.x - r)..=column(p.x + r).min(WIDTH - 1) {
                if self.is_walkable(Point::new(x, y)) {
                    continue;
                }
                let left = f32::from(x) * TILE_SIZE;
                let top = f32::from(y) * TILE_SIZE;
                let dx = p.x - p.x.clamp(left, left + TILE_SIZE);
                let dz = p.z - p.z.clamp(top, top + TILE_SIZE);
                if dx * dx + dz * dz < r * r {
                    return false;
                }
            }
        }
        true
    }

    /// Apply a displacement, sliding along walls. Each axis moves at most
    /// half a radius at a time, far below a single obstacle's width. Capping
    /// extreme input at one map span keeps a stalled frame bounded.
    pub fn move_ground(&self, from: GroundPos, dx: f32, dz: f32) -> GroundPos {
        if !self.can_stand(from) || !dx.is_finite() || !dz.is_finite() {
            return from;
        }
        let longest = dx.abs().max(dz.abs());
        if longest == 0.0 {
            return from;
        }
        let (width, depth) = self.ground_size();
        let span = longest.min(width.max(depth));
        // Power-of-two subdivisions also keep centre-to-centre tile steps exact.
        let steps = ((span / (PLAYER_RADIUS * 0.5)).ceil() as usize).next_power_of_two();
        let stride = span / steps as f32;
        let sx = dx / longest * stride;
        let sz = dz / longest * stride;
        let mut p = from;
        for _ in 0..steps {
            let before = p;
            p = self.advance_axis(p, GroundPos::new(p.x + sx, p.z));
            p = self.advance_axis(p, GroundPos::new(p.x, p.z + sz));
            if p == before {
                break;
            }
        }
        p
    }

    // An axis interval this short cannot cross an entire blocked tile.
    // Bisect only on contact, so large and small steps stop at the same wall.
    fn advance_axis(&self, mut near: GroundPos, mut far: GroundPos) -> GroundPos {
        if near == far || self.can_stand(far) {
            return far;
        }
        for _ in 0..18 {
            let mid = GroundPos::new((near.x + far.x) * 0.5, (near.z + far.z) * 0.5);
            if mid == near || mid == far {
                break;
            }
            if self.can_stand(mid) {
                near = mid;
            } else {
                far = mid;
            }
        }
        near
    }

    /// Normalise a camera-relative ground direction before applying distance.
    /// Pass speed × elapsed seconds. Diagonal input gives no speed bonus.
    pub fn walk_ground(&self, from: GroundPos, dir_x: f32, dir_z: f32, distance: f32) -> GroundPos {
        let x = f64::from(dir_x);
        let z = f64::from(dir_z);
        let length = x.hypot(z);
        if !length.is_finite() || length == 0.0 || !distance.is_finite() || distance <= 0.0 {
            return from;
        }
        let scale = f64::from(distance) / length;
        self.move_ground(from, (x * scale) as f32, (z * scale) as f32)
    }

    /// Doors activate only while standing legally on the exact marked tile.
    pub fn poi_ground(&self, at: GroundPos) -> Option<PoiKind> {
        if !self.can_stand(at) {
            return None;
        }
        self.poi_at(self.ground_tile(at)?)
    }

    /// Same station and fare semantics as [World::ride], in continuous units.
    ///
    /// ```
    /// use dilli_world::{World, PoiKind};
    /// let east = World::generate(4500);
    /// let stop = east.ground_center(east.poi(PoiKind::Metro));
    /// let (bagh, arrival) = east.ride_ground(stop).unwrap();
    /// assert_eq!(bagh.poi_ground(arrival), Some(PoiKind::Metro));
    /// assert_eq!(bagh.ride_ground(arrival), Some((east, stop)));
    /// ```
    pub fn ride_ground(&self, from: GroundPos) -> Option<(Self, GroundPos)> {
        if self.poi_ground(from) != Some(PoiKind::Metro) {
            return None;
        }
        let (next, door) = self.ride(self.ground_tile(from)?)?;
        let arrival = next.ground_center(door);
        Some((next, arrival))
    }
}
