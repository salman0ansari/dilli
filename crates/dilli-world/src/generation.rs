use super::{AREA, Building, District, HEIGHT, Poi, PoiKind, Point, Tile, WIDTH, World};

// SplitMix64 keeps the same stream across architectures and library versions.
// Visual noise has its own stream so a palette change cannot move a doorway.
struct Dice(u64);

impl Dice {
    fn pick(&mut self, low: u16, high: u16) -> u16 {
        self.0 = self.0.wrapping_add(0x9e37_79b9_7f4a_7c15);
        let mut n = self.0;
        n = (n ^ (n >> 30)).wrapping_mul(0xbf58_476d_1ce4_e5b9);
        n = (n ^ (n >> 27)).wrapping_mul(0x94d0_49bb_1331_11eb);
        n ^= n >> 31;
        low + (n % (u64::from(high - low) + 1)) as u16
    }

    // A staggered cut close to the middle; neither side can become a sliver.
    fn cut(&mut self, available: u16, minimum: u16) -> u16 {
        let middle = available / 2;
        self.pick(
            minimum.max(middle - 1),
            (available - minimum).min(middle + 1),
        )
    }
}

#[derive(Clone, Copy)]
struct Rect {
    x: u16,
    y: u16,
    w: u16,
    h: u16,
}

impl Rect {
    // Exclusive bounds keep the width of the streets between blocks explicit.
    fn bounds(x: u16, y: u16, right: u16, bottom: u16) -> Self {
        Self {
            x,
            y,
            w: right - x,
            h: bottom - y,
        }
    }

    fn paint(self, grid: &mut [Tile; AREA], tile: Tile) {
        for y in self.y..self.y + self.h {
            let start = Point::new(self.x, y).index();
            grid[start..start + usize::from(self.w)].fill(tile);
        }
    }
}

struct Plan {
    grid: [Tile; AREA],
    buildings: Vec<Building>,
    doors: [Option<Point>; 4],
    layout: Dice,
    palette: Dice,
}

impl Plan {
    // Each block has a through-court connecting opposite streets. Short
    // alleys open into it. A tree only ever uses half a double-width alley.
    // Even edge blocks therefore have a walking route onto the street grid.
    fn block(&mut self, site: Rect, venue: Option<PoiKind>) {
        site.paint(&mut self.grid, Tile::Courtyard);
        let turn = venue.is_none() && self.layout.pick(0, 1) == 1;
        let (w, h) = if turn {
            (site.h, site.w)
        } else {
            (site.w, site.h)
        };
        let local = |x, y, w, h| {
            let (x, y, w, h) = if turn { (y, x, h, w) } else { (x, y, w, h) };
            Rect {
                x: site.x + x,
                y: site.y + y,
                w,
                h,
            }
        };

        // Market counters open onto pavement at the southern edge.
        // Home and metro doors open onto a deeper central courtyard.
        let market = matches!(venue, Some(PoiKind::Food | PoiKind::Job));
        let pavement = u16::from(market);
        let court = if venue.is_some() && !market { 2 } else { 1 };
        let top = self.layout.cut(h - pavement - court, 2);
        let bottom = h - pavement - court - top;
        let shade_south = self.layout.pick(0, 1) == 1;
        for (south, y, height) in [(false, 0, top), (true, top + court, bottom)] {
            let shaded = south == shade_south;
            let gap = if shaded { 2 } else { self.layout.pick(0, 1) };
            let left = self.layout.cut(w - gap, if w >= 8 { 3 } else { 2 });
            if shaded {
                let tree_x = left + self.layout.pick(0, 1);
                let tree_y = y + self.layout.pick(0, height - 1);
                local(tree_x, tree_y, 1, 1).paint(&mut self.grid, Tile::Tree);
            }
            let door = venue.filter(|_| south == market);
            self.roof(local(0, y, left, height), door);
            self.roof(local(left + gap, y, w - gap - left, height), None);
        }
    }

    fn roof(&mut self, plot: Rect, venue: Option<PoiKind>) {
        plot.paint(&mut self.grid, Tile::Roof);
        if let Some(kind) = venue {
            self.doors[kind as usize] = Some(Point::new(plot.x + plot.w / 2, plot.y + plot.h));
        }
        let storeys = match venue {
            Some(PoiKind::Food | PoiKind::Job) => 1,
            Some(PoiKind::Home | PoiKind::Metro) => 2,
            None => self.palette.pick(1, 3) as u8,
        };
        self.buildings.push(Building {
            origin: Point::new(plot.x, plot.y),
            width: plot.w,
            height: plot.h,
            storeys,
            style: self.palette.pick(0, 5) as u8,
        });
    }
}

pub(super) fn generate(seed: u64, district: District) -> World {
    let layout_seed = district.layout_seed(seed);
    let mut plan = Plan {
        grid: [Tile::Lane; AREA],
        buildings: Vec::with_capacity(64),
        doors: [None; 4],
        layout: Dice(layout_seed),
        palette: Dice(layout_seed ^ 0x4f21_e1a8_17dd_53cd),
    };

    match district {
        District::East => east_delhi(&mut plan),
        District::RangrezBagh => rangrez_bagh(&mut plan),
    }
    plan.buildings.sort_unstable_by_key(|b| {
        (
            b.origin.x + b.origin.y + b.width + b.height,
            b.origin.y,
            b.origin.x,
        )
    });
    World {
        seed,
        district,
        tiles: plan.grid,
        buildings: plan.buildings,
        pois: PoiKind::ALL.map(|kind| Poi {
            kind,
            at: plan.doors[kind as usize].expect("each venue has a designated block"),
        }),
    }
}

fn east_delhi(plan: &mut Plan) {
    // Two uninterrupted, two-tile-wide roads. Each side gets its own
    // staggered lane junctions instead of mirroring one rigid grid.
    let road_x = plan.layout.pick(28, 30);
    let road_y = plan.layout.pick(14, 16);
    Rect {
        x: road_x,
        y: 0,
        w: 2,
        h: HEIGHT,
    }
    .paint(&mut plan.grid, Tile::Road);
    Rect {
        x: 0,
        y: road_y,
        w: WIDTH,
        h: 2,
    }
    .paint(&mut plan.grid, Tile::Road);

    // Bounds leave at least six rows and eight columns per block: four
    // 2x2-or-larger buildings with room for the alleys and a front court.
    for east in [false, true] {
        let north = plan.layout.pick(6, road_y - 7);
        let south = plan.layout.pick(road_y + 8, HEIGHT - 7);
        let bands = [
            (0, north),
            (north + 1, road_y),
            (road_y + 2, south),
            (south + 1, HEIGHT),
        ];
        for (row, (y, end)) in bands.into_iter().enumerate() {
            let site = |x, right| Rect {
                x,
                y,
                w: right - x,
                h: end - y,
            };
            if east {
                plan.block(
                    site(road_x + 2, WIDTH),
                    (row == 1).then_some(PoiKind::Metro),
                );
            } else {
                let first = plan.layout.pick(8, 10);
                let second = plan.layout.pick(first + 9, road_x - 9);
                let venue = match row {
                    1 => Some(PoiKind::Food),
                    2 => Some(PoiKind::Home),
                    _ => None,
                };
                plan.block(site(0, first), None);
                plan.block(site(first + 1, second), venue);
                plan.block(site(second + 1, road_x), (row == 1).then_some(PoiKind::Job));
            }
        }
    }
}

// Rangrez Bagh: a ring road around a tree-lined walking court. The northern
// print workshop and the southern food counter face opposite legs of the loop.
fn rangrez_bagh(plan: &mut Plan) {
    let west = plan.layout.pick(8, 9);
    let east = plan.layout.pick(29, 30);
    let north = plan.layout.pick(6, 7);
    let south = plan.layout.pick(23, 24);
    let left = west + 2;
    let top = north + 2;
    Rect::bounds(west, north, east + 2, south + 2).paint(&mut plan.grid, Tile::Road);
    Rect::bounds(left, top, east, south).paint(&mut plan.grid, Tile::Courtyard);

    // Residential belts beyond the ring. The lanes between plots open onto
    // the ring at both ends, including when a side block turns ninety degrees.
    for (y, end) in [(0, north), (south + 2, HEIGHT)] {
        let middle = plan.layout.pick(18, 21);
        let workshop = (y == 0).then_some(PoiKind::Job);
        plan.block(Rect::bounds(0, y, west, end), None);
        plan.block(Rect::bounds(west + 1, y, middle, end), None);
        plan.block(Rect::bounds(middle + 1, y, east + 1, end), workshop);
        plan.block(Rect::bounds(east + 2, y, WIDTH, end), None);
    }
    for (x, end) in [(0, west), (east + 2, WIDTH)] {
        let split = plan.layout.pick(15, 16);
        plan.block(Rect::bounds(x, top, end, split), None);
        plan.block(Rect::bounds(x, split + 1, end, south), None);
    }

    // Four compact blocks frame the garden. The middle two rows and columns
    // are reserved footpaths, never road traffic, roofs or tree trunks.
    let garden_left = left + 6;
    let garden_right = east - 6;
    plan.block(
        Rect::bounds(left, top, garden_left, top + 6),
        Some(PoiKind::Metro),
    );
    plan.block(Rect::bounds(garden_right, top, east, top + 6), None);
    plan.block(
        Rect::bounds(left, south - 6, garden_left, south),
        Some(PoiKind::Food),
    );
    plan.block(
        Rect::bounds(garden_right, south - 6, east, south),
        Some(PoiKind::Home),
    );
    Rect::bounds(left, 15, east, 17).paint(&mut plan.grid, Tile::Lane);
    Rect::bounds(19, top, 21, south).paint(&mut plan.grid, Tile::Lane);
    for x in [garden_left + 1, garden_right - 2] {
        for y in [top + 1, top + 4, south - 5, south - 2] {
            plan.grid[Point::new(x, y).index()] = Tile::Tree;
        }
    }
}
