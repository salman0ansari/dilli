use dilli_world::{
    District, GroundPos, PLAYER_RADIUS as R, PoiKind, Point, TILE_SIZE as S, Tile, World,
};

fn cities() -> impl Iterator<Item = World> {
    (0..8)
        .chain([42, 4_500, 1 << 63, u64::MAX])
        .flat_map(|seed| {
            [District::East, District::RangrezBagh]
                .map(|district| World::for_district(seed, district))
        })
}

fn close(value: f32, expected: f32) {
    assert!(
        (value - expected).abs() < 0.0001,
        "got {value}, expected {expected}"
    );
}

#[test]
fn legacy_tiles_round_trip_and_blocked_centres_stay_blocked() {
    for world in cities() {
        let (width, depth) = world.ground_size();
        assert_eq!((width, depth), (160., 128.));
        for (p, tile) in world.tiles() {
            let at = world.ground_center(p);
            assert_eq!(at.x, f32::from(p.x) * S + S / 2.);
            assert_eq!(at.z, f32::from(p.y) * S + S / 2.);
            assert_eq!(world.ground_tile(at), Some(p));
            assert_eq!(world.can_stand(at), tile.is_walkable());
            assert_eq!(world.poi_ground(at), world.poi_at(p));
        }
        for pos in [
            GroundPos::new(width, 0.),
            GroundPos::new(0., depth),
            GroundPos::new(-0.01, depth / 2.),
            GroundPos::new(width / 2., -0.01),
            GroundPos::new(f32::NAN, 1.),
            GroundPos::new(1., f32::INFINITY),
        ] {
            assert_eq!(world.ground_tile(pos), None);
            assert!(!world.can_stand(pos));
            assert!(world.poi_ground(pos).is_none());
            assert!(world.ride_ground(pos).is_none());
        }
    }
}

#[test]
fn camera_input_is_normalised_and_invalid_motion_is_a_no_op() {
    let world = World::generate(4_500);
    let p = world.ground_center(world.spawn());
    for (dx, dz) in [
        (1., 0.),
        (1., 1.),
        (-3., 4.),
        (f32::MAX, -f32::MAX),
        (0., f32::MIN_POSITIVE),
    ] {
        let q = world.walk_ground(p, dx, dz, 1.);
        close((q.x - p.x).hypot(q.z - p.z), 1.);
    }
    for (dx, dz, distance) in [
        (0., 0., 1.),
        (1., 1., -1.),
        (1., 1., 0.),
        (1., 1., f32::NAN),
        (1., 1., f32::INFINITY),
        (1., f32::NAN, 1.),
        (f32::NEG_INFINITY, 0., 1.),
    ] {
        assert_eq!(world.walk_ground(p, dx, dz, distance), p);
    }
    assert_eq!(world.move_ground(p, f32::NAN, 2.), p);
    assert_eq!(world.move_ground(p, 1., f32::INFINITY), p);
    let roof = GroundPos::new(p.x, p.z - S);
    assert!(!world.can_stand(roof));
    assert_eq!(world.move_ground(roof, 0., S), roof);
}

#[test]
fn wall_slide_preserves_tangent_motion_without_tunnelling() {
    for world in cities() {
        // Every home door has a wall on its northern edge, with frontage to the west.
        let p = world.ground_center(world.spawn());
        let contact = p.z - S / 2. + R;
        let slide = world.move_ground(p, -S, -S);
        close(slide.x, p.x - S);
        close(slide.z, contact);
        assert!(world.can_stand(slide));
        let fast = world.move_ground(p, 0., -f32::MAX);
        close(fast.z, contact);
        assert!(world.can_stand(fast));
        assert!(!world.can_stand(GroundPos::new(fast.x, fast.z - 0.001)));
        close(world.move_ground(fast, 0., 0.75).z, fast.z + 0.75);
    }
}

#[test]
fn a_tree_blocks_fast_crossings_but_its_corner_has_circular_clearance() {
    let world = World::generate(4_500);
    let trunk = Point::new(36, 4);
    assert_eq!(world.tile(trunk), Some(Tile::Tree));
    let corner = |offset: f32| GroundPos::new(36. * S - R * offset, 4. * S - R * offset);
    assert!(world.can_stand(corner(0.8)));
    assert!(!world.can_stand(corner(0.6)));
    // Both endpoints are clear, but there is a whole tree tile between them.
    let p = world.ground_center(Point::new(36, 3));
    let q = world.ground_center(Point::new(36, 5));
    assert!(world.can_stand(p) && world.can_stand(q));
    close(world.move_ground(p, 0., q.z - p.z).z, 4. * S - R);
    close(world.move_ground(q, 0., p.z - q.z).z, 5. * S + R);
}

#[test]
fn both_road_axes_stop_a_full_radius_inside_map_edges() {
    let world = World::generate(4_500);
    let (width, depth) = world.ground_size();
    let x = (0..world.width())
        .find(|&x| (0..world.height()).all(|y| world.tile(Point::new(x, y)) == Some(Tile::Road)))
        .unwrap();
    let p = world.ground_center(Point::new(x, world.poi(PoiKind::Food).y + 1));
    for (dx, dz, expected_x, expected_z) in [
        (-f32::MAX, 0., R, p.z),
        (f32::MAX, 0., width - R, p.z),
        (0., -f32::MAX, p.x, R),
        (0., f32::MAX, p.x, depth - R),
    ] {
        let stop = world.move_ground(p, dx, dz);
        close(stop.x, expected_x);
        close(stop.z, expected_z);
        assert!(world.can_stand(stop));
    }
}

#[test]
fn every_tile_route_can_be_walked_continuously_and_returns_to_the_station() {
    for world in cities() {
        let metro = world.poi(PoiKind::Metro);
        let start = world.ground_center(metro);
        for poi in world.pois() {
            let mut pos = start;
            for (from, to) in [(metro, poi.at), (poi.at, metro)] {
                for step in world.path(from, to).unwrap().into_iter().skip(1) {
                    let next = world.ground_center(step);
                    pos = world.walk_ground(pos, next.x - pos.x, next.z - pos.z, S);
                    assert_eq!(pos, next);
                    assert!(world.can_stand(pos));
                }
                assert_eq!(world.poi_ground(pos), world.poi_at(to));
            }
            assert_eq!(pos, start);
        }
    }
}

#[test]
fn metro_requires_legal_entry_and_arrives_centred_in_the_other_district() {
    for world in cities() {
        let door = world.poi(PoiKind::Metro);
        let centre = world.ground_center(door);
        let inside = GroundPos::new(centre.x - S / 2. + 0.01, centre.z);
        let outside = GroundPos::new(inside.x - 0.02, centre.z);
        let clipped = GroundPos::new(centre.x, centre.z - S / 2. + 0.1);
        assert!(world.can_stand(outside));
        assert_eq!(world.ground_tile(clipped), Some(door));
        assert_eq!(world.poi_ground(clipped), None);
        for p in [outside, clipped, world.ground_center(world.spawn())] {
            assert!(world.ride_ground(p).is_none());
        }
        let (next, at) = world.ride_ground(inside).unwrap();
        assert_eq!(next.district(), world.district().other());
        assert_eq!(next.seed(), world.seed());
        assert_eq!(at, next.ground_center(next.poi(PoiKind::Metro)));
        assert_eq!(next.ride_ground(at), Some((world, centre)));
    }
}
