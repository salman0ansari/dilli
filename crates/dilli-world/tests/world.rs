use dilli_world::{District, HEIGHT, PoiKind, Point, Tile, WIDTH, World};
use std::collections::VecDeque;

const AREA: usize = (WIDTH * HEIGHT) as usize;

fn seeds() -> impl Iterator<Item = u64> {
    (0..256).chain([
        2026,
        4_500,
        1 << 32,
        1 << 63,
        0x1234_5678_9abc_def0,
        u64::from_be_bytes(*b"RANGREZ!"),
        u64::MAX - 1,
        u64::MAX,
    ])
}

fn cities() -> impl Iterator<Item = World> {
    seeds().flat_map(|seed| {
        [District::East, District::RangrezBagh].map(|d| World::for_district(seed, d))
    })
}

#[test]
fn known_seeds_keep_their_layout() {
    // FNV-1a over the diagnostic pins both collision geometry and door
    // positions without depending on a platform or Rust's default hasher.
    for (seed, east, bagh) in [
        (0, 0xf1ad_3e3c_c4d2_9952, 0xf988_6dd9_038e_4171),
        (42, 0x3709_1cec_f24d_69a1, 0x9a11_5643_d687_97ea),
        (2026, 0x8fe2_7478_c4d3_43e6, 0xafb4_268a_86a4_199a),
        (4_500, 0x7a1e_6d3f_5bc3_8555, 0xedbd_6908_cdc5_028f),
        (u64::MAX, 0x513f_0593_fe6d_32f7, 0xff84_e60a_17c2_a565),
    ] {
        for (district, expected) in [(District::East, east), (District::RangrezBagh, bagh)] {
            let city = World::for_district(seed, district);
            assert_eq!(city.seed(), seed);
            assert_eq!(city.district(), district);
            assert_eq!(city, World::for_district(seed, district));
            let map = city.ascii();
            assert_eq!(map.lines().count(), city.height() as usize);
            assert!(map.lines().all(|line| line.len() == city.width() as usize));
            let hash = map.bytes().fold(0xcbf2_9ce4_8422_2325_u64, |hash, b| {
                (hash ^ u64::from(b)).wrapping_mul(0x100_0000_01b3)
            });
            assert_eq!(hash, expected, "{district:?} seed {seed}\n{map}");
        }
    }
}

#[test]
fn roads_are_continuous_and_market_doors_face_the_pavement() {
    for seed in seeds() {
        let city = World::generate(seed);
        let road = |x, y| city.tile(Point::new(x, y)) == Some(Tile::Road);
        let rows: Vec<_> = (0..HEIGHT)
            .filter(|&y| (0..WIDTH).all(|x| road(x, y)))
            .collect();
        let cols: Vec<_> = (0..WIDTH)
            .filter(|&x| (0..HEIGHT).all(|y| road(x, y)))
            .collect();
        assert_eq!(rows.len(), 2);
        assert_eq!(cols.len(), 2);
        assert_eq!(rows[1], rows[0] + 1);
        assert_eq!(cols[1], cols[0] + 1);
        let food = city.poi(PoiKind::Food);
        let job = city.poi(PoiKind::Job);
        assert_eq!(food.y + 1, rows[0]);
        assert_eq!(job.y + 1, rows[0]);
        assert!(food.x < job.x && job.x < cols[0]);
        assert!(city.poi(PoiKind::Metro).x > cols[1]);
        assert!(city.spawn().y > rows[1]);
        for x in food.x..=job.x {
            assert!(city.is_walkable(Point::new(x, food.y)));
        }
    }
}

fn index(p: Point) -> usize {
    usize::from(p.y * WIDTH + p.x)
}

#[test]
fn buildings_cover_only_their_own_roof_tiles_in_painter_order() {
    for city in cities() {
        let seed = city.seed();
        let mut covered = [false; AREA];
        let mut previous = (0, 0, 0);
        for b in city.buildings() {
            let Point { x, y } = b.origin;
            let order = (x + y + b.width + b.height, y, x);
            assert!(order > previous);
            previous = order;
            assert!((1..=3).contains(&b.storeys));
            assert!(b.style <= 5);
            assert!(b.width >= 2 && x + b.width <= WIDTH);
            assert!(b.height >= 2 && y + b.height <= HEIGHT);
            for px in x..x + b.width {
                for py in y..y + b.height {
                    let p = Point::new(px, py);
                    assert!(!covered[index(p)], "overlap at {p:?}, seed {seed}");
                    covered[index(p)] = true;
                    assert!(b.contains(p));
                }
            }
        }
        let minimum = match city.district() {
            District::East => AREA / 2,
            District::RangrezBagh => AREA * 2 / 5, // the garden takes more open space
        };
        assert!(covered.iter().filter(|&&yes| yes).count() > minimum);
        for (i, (p, tile)) in city.tiles().enumerate() {
            assert_eq!(i, index(p));
            assert_eq!(city.tile(p), Some(tile));
            assert_eq!(covered[i], tile == Tile::Roof);
            assert_eq!(
                city.is_walkable(p),
                !matches!(tile, Tile::Roof | Tile::Tree)
            );
        }
    }
}

// Independent distance field: don't use World::step or World::path to find
// neighbours here. A shared collision bug must not validate its own route.
fn distances(city: &World) -> [u16; AREA] {
    let mut dist = [u16::MAX; AREA];
    dist[index(city.spawn())] = 0;
    let mut queue = VecDeque::from([city.spawn()]);
    while let Some(p) = queue.pop_front() {
        for q in [
            Point::new(p.x.wrapping_sub(1), p.y),
            Point::new(p.x + 1, p.y),
            Point::new(p.x, p.y.wrapping_sub(1)),
            Point::new(p.x, p.y + 1),
        ] {
            if city.is_walkable(q) && dist[index(q)] == u16::MAX {
                dist[index(q)] = dist[index(p)] + 1;
                queue.push_back(q);
            }
        }
    }
    dist
}

#[test]
fn no_islands_and_all_doors_have_shortest_walkable_routes() {
    for city in cities() {
        let seed = city.seed();
        let start = city.spawn();
        assert_eq!(start, city.poi(PoiKind::Home));
        let dist = distances(&city);
        for (p, tile) in city.tiles() {
            assert_eq!(
                dist[index(p)] != u16::MAX,
                tile.is_walkable(),
                "{p:?} seed {seed}"
            );
        }
        assert_eq!(city.pois().len(), PoiKind::ALL.len());
        for (poi, kind) in city.pois().iter().zip(PoiKind::ALL) {
            let end = poi.at;
            assert_eq!(poi.kind, kind);
            assert_eq!(city.poi(kind), end);
            assert_eq!(city.poi_at(end), Some(kind));
            assert_eq!(city.tile(end), Some(Tile::Courtyard));
            let roof = city.building_at(Point::new(end.x, end.y - 1)).unwrap();
            assert_eq!(roof.origin.x + roof.width / 2, end.x);
            assert_eq!(roof.origin.y + roof.height, end.y);
            let path = city.path(start, end).unwrap();
            assert_eq!(path.first(), Some(&start));
            assert_eq!(path.last(), Some(&end));
            assert_eq!(path.len() - 1, usize::from(dist[index(end)]));
            for edge in path.windows(2) {
                let (a, b) = (edge[0], edge[1]);
                let dx = i32::from(b.x) - i32::from(a.x);
                let dy = i32::from(b.y) - i32::from(a.y);
                assert_eq!(city.step(a, dx, dy), Some(b));
                assert_eq!(city.step(b, -dx, -dy), Some(a));
            }
        }
    }
}

#[test]
fn edges_obstacles_and_invalid_moves_do_not_wrap_or_teleport() {
    let city = World::generate(42);
    let start = city.spawn();
    for p in [
        Point::new(WIDTH, 0),
        Point::new(0, HEIGHT),
        Point::new(u16::MAX, u16::MAX),
        Point::new(0, u16::MAX),
    ] {
        assert_eq!(city.tile(p), None);
        assert_eq!(city.building_at(p), None);
        assert_eq!(city.poi_at(p), None);
        assert!(!city.is_walkable(p));
        assert_eq!(city.step(p, -1, 0), None);
        assert_eq!(city.path(start, p), None);
        assert_eq!(city.path(p, start), None);
    }
    for (dx, dy) in [
        (0, 0),
        (2, 0),
        (-1, 1),
        (1, 1),
        (0, -2),
        (i32::MIN, i32::MAX),
    ] {
        assert_eq!(city.step(start, dx, dy), None);
    }
    for (p, tile) in city.tiles() {
        if !tile.is_walkable() {
            assert!(city.path(p, p).is_none());
        }
        for (dx, dy) in [(-1, 0), (1, 0), (0, -1), (0, 1)] {
            let q = Point::new(p.x.wrapping_add_signed(dx), p.y.wrapping_add_signed(dy));
            let expected = (tile.is_walkable() && city.is_walkable(q)).then_some(q);
            assert_eq!(city.step(p, dx.into(), dy.into()), expected);
        }
    }
}

#[test]
fn shortest_path_ties_are_resolved_north_before_east() {
    let city = World::generate(42);
    let y = city.poi(PoiKind::Food).y + 1;
    let a = Point::new(0, y + 1);
    let b = Point::new(1, y);
    assert_eq!(city.path(a, b), Some(vec![a, Point::new(0, y), b]));
}

#[test]
fn only_the_station_connects_the_districts_and_round_trips_restore_the_map() {
    for seed in seeds() {
        let east = World::generate(seed);
        assert_eq!(east, World::for_district(seed, District::East));
        assert_eq!(District::East.layout_seed(seed), seed);
        assert_ne!(District::RangrezBagh.layout_seed(seed), seed);
        let station = east.poi(PoiKind::Metro);
        let (bagh, destination) = east.ride(station).unwrap();
        assert_eq!(bagh, World::for_district(seed, District::RangrezBagh));
        assert_eq!(bagh.seed(), seed);
        assert_eq!(bagh.poi_at(destination), Some(PoiKind::Metro));
        assert_ne!(destination, bagh.spawn());
        let (back, returned) = bagh.ride(destination).unwrap();
        assert_eq!(returned, station);
        assert_eq!(back, east);

        for city in [&east, &bagh] {
            let door = city.poi(PoiKind::Metro);
            for (p, _) in city.tiles() {
                if p != door {
                    assert!(city.ride(p).is_none(), "boarded from {p:?}, seed {seed}");
                }
            }
            assert!(city.ride(Point::new(u16::MAX, u16::MAX)).is_none());
            for kind in PoiKind::ALL {
                let stop = city.poi(kind);
                assert!(city.path(door, stop).is_some());
                assert!(city.path(stop, door).is_some());
            }
        }
    }
}

#[test]
fn rangrez_has_a_closed_ring_road_around_a_walkable_garden_crossing() {
    for seed in seeds() {
        let city = World::for_district(seed, District::RangrezBagh);
        // Discover the ring from actual road tiles, not the layout generator.
        let (mut west, mut east, mut north, mut south) = (WIDTH, 0, HEIGHT, 0);
        for (p, tile) in city.tiles() {
            if tile == Tile::Road {
                west = west.min(p.x);
                east = east.max(p.x);
                north = north.min(p.y);
                south = south.max(p.y);
            }
        }
        assert!(0 < west && west < east && east < WIDTH - 1);
        assert!(0 < north && north < south && south < HEIGHT - 1);
        assert_eq!(city.poi(PoiKind::Job).y + 1, north);
        assert_eq!(city.poi(PoiKind::Food).y + 2, south);
        let mut garden_trees = 0;
        for (p, tile) in city.tiles() {
            let outer = (west..=east).contains(&p.x) && (north..=south).contains(&p.y);
            let inner =
                (west + 2..=east - 2).contains(&p.x) && (north + 2..=south - 2).contains(&p.y);
            assert_eq!(tile == Tile::Road, outer && !inner, "{p:?} seed {seed}");
            let across = p.y == HEIGHT / 2 || p.y + 1 == HEIGHT / 2;
            let along = p.x == WIDTH / 2 || p.x + 1 == WIDTH / 2;
            if inner && (across || along) {
                assert_eq!(tile, Tile::Lane);
            }
            if inner && (west + 8..=east - 8).contains(&p.x) && tile == Tile::Tree {
                garden_trees += 1;
            }
        }
        assert_eq!(garden_trees, 8);
    }
}
