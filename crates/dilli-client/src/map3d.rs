//! North-up neighbourhood map. Draw in screen space after the 3D pass. This module
//! doesn't change the camera, depth state or input capture, or rerun pathfinding.
use dilli_world::{District, GroundPos, PoiKind, Point, TILE_SIZE, Tile, World};
use macroquad::prelude::*;

const INK: Color = color_u8!(23, 29, 28, 255);
const PAPER: Color = color_u8!(255, 243, 212, 255);
const GOLD: Color = color_u8!(253, 191, 97, 255);
const JADE: Color = color_u8!(20, 77, 75, 255);
const SEA: Color = color_u8!(103, 227, 217, 255);
const DIGITS: [&str; 4] = ["1", "2", "3", "4"];

fn place(kind: PoiKind, district: District) -> &'static str {
    match (kind, district) {
        (PoiKind::Home, District::East) => "Room",
        (PoiKind::Home, District::RangrezBagh) => "Rest room",
        (PoiKind::Food, _) => "Chai stall",
        (PoiKind::Job, District::East) => "Kirana",
        (PoiKind::Job, District::RangrezBagh) => "Print shop",
        (PoiKind::Metro, _) => "Metro",
    }
}

struct Layout {
    panel: Rect,
    streets: Rect,
    unit: f32,
    columns: usize,
}

impl Layout {
    fn new(world: &World, screen: Vec2, expanded: bool) -> Self {
        let cols = f32::from(world.width());
        let rows = f32::from(world.height());
        let (panel, pad, top, columns) = if expanded {
            // Reserve room for a second row of keys on narrow displays.
            let wide = screen.x >= 620. && screen.y >= 450.;
            let pad = if wide { 16. } else { 10. };
            let top = if wide { 48. } else { 34. };
            let bottom = if wide { 86. } else { 96. };
            let w = (screen.x - 4. * pad)
                .min((screen.y - top - bottom - 2. * pad) * cols / rows)
                .clamp(1., 1120.);
            let size = vec2(w + 2. * pad, w * rows / cols + top + bottom);
            let origin = ((screen - size) * 0.5).round();
            let columns = if w >= 560. { 4 } else { 2 };
            (
                Rect::new(origin.x, origin.y, size.x, size.y),
                pad,
                top,
                columns,
            )
        } else {
            let w = (screen.x * 0.24).min(screen.y * 0.31).clamp(158., 228.);
            let inset = if screen.x < 640. { 8. } else { 16. };
            let panel = Rect::new(
                screen.x - w - inset,
                inset,
                w,
                62. + (w - 20.) * rows / cols,
            );
            (panel, 10., 32., 0)
        };
        let unit = (panel.w - 2. * pad) / cols;
        let streets = Rect::new(panel.x + pad, panel.y + top, cols * unit, rows * unit);
        Self {
            panel,
            streets,
            unit,
            columns,
        }
    }

    fn project(&self, at: GroundPos) -> Vec2 {
        self.streets.point() + vec2(at.x, at.z) * (self.unit / TILE_SIZE)
    }

    // Move only the number, not the door or the route endpoint. In a compact
    // view an offset label can otherwise hide the next door across the street.
    fn pins(&self, doors: [Vec2; 4], player: Vec2, r: f32) -> [Vec2; 4] {
        let mut pins = doors;
        let a = self.streets;
        let inside = Rect::new(a.x + r, a.y + r, a.w - 2. * r, a.h - 2. * r);
        for (i, door) in doors.into_iter().enumerate() {
            if door.distance(player) < 2. * r + 5. {
                let candidates = [Vec2::Y, -Vec2::Y, -Vec2::X, Vec2::X];
                if let Some(pin) = candidates
                    .into_iter()
                    .map(|d| door + d * (2. * r + 7.))
                    .find(|&p| {
                        inside.contains(p)
                            && p.distance(player) >= 2. * r + 6.
                            && pins.iter().all(|&other| other.distance(p) >= 2. * r + 2.)
                    })
                {
                    pins[i] = pin;
                }
            }
        }
        pins
    }

    fn blocks(&self, world: &World) {
        let a = self.streets;
        let u = self.unit;
        draw_rectangle(a.x, a.y, a.w, a.h, color_u8!(209, 192, 158, 255));
        for (p, tile) in world.tiles() {
            let at = self.project(world.ground_center(p));
            let tint = match tile {
                Tile::Road => PAPER,
                Tile::Lane => color_u8!(235, 217, 182, 255),
                Tile::Tree => {
                    draw_poly(at.x, at.y, 7, u * 0.48, 0., color_u8!(72, 112, 73, 255));
                    continue;
                }
                Tile::Courtyard | Tile::Roof => continue,
            };
            draw_rectangle(at.x - u * 0.5, at.y - u * 0.5, u, u, tint);
        }
        // One shape per actual footprint, not a grid of individual roof cells.
        let shade = (u * 0.14).max(1.);
        for b in world.buildings() {
            let x = a.x + f32::from(b.origin.x) * u;
            let y = a.y + f32::from(b.origin.y) * u;
            let w = f32::from(b.width) * u;
            let h = f32::from(b.height) * u;
            let roof = match b.storeys {
                1 => color_u8!(119, 124, 119, 255),
                2 => color_u8!(99, 111, 111, 255),
                _ => color_u8!(85, 99, 103, 255),
            };
            draw_rectangle(x, y, w, h, color_u8!(64, 78, 82, 255));
            draw_rectangle(x, y, w - shade * 0.5, h - shade, roof);
        }
    }

    fn route(&self, world: &World, player: Vec2, steps: &[Point]) {
        // Trace the same polyline as the street markers, with a dark casing so
        // the ink remains legible on the main road and in darker courtyards.
        let stroke = (self.unit * 0.36).clamp(2., 8.);
        for (width, color) in [(stroke + 2., INK), (stroke, GOLD)] {
            let mut prev = player;
            for &step in steps.iter().skip(1) {
                let p = self.project(world.ground_center(step));
                draw_line(prev.x, prev.y, p.x, p.y, width, color);
                draw_poly(p.x, p.y, 8, width * 0.5, 0., color);
                prev = p;
            }
        }
    }
}

fn text(s: &str, pos: Vec2, size: f32, color: Color) {
    let dim = measure_text(s, None, size as u16, 1.);
    let x = pos.x - dim.width * 0.5;
    let y = pos.y + dim.offset_y - dim.height * 0.5;
    draw_text(s, x.round(), y.round(), size, color);
}

fn badge(p: Vec2, r: f32, kind: PoiKind, selected: bool) {
    let (fill, label) = if selected { (GOLD, INK) } else { (JADE, PAPER) };
    draw_circle(p.x, p.y, r + 1., if selected { INK } else { PAPER });
    draw_circle(p.x, p.y, r, fill);
    text(DIGITS[kind as usize], p, (r * 1.85).round(), label);
}

fn arrow(p: Vec2, forward: Vec2, r: f32, color: Color) {
    let side = vec2(-forward.y, forward.x);
    let back = p - forward * r * 0.68;
    draw_triangle(
        p + forward * r,
        back + side * r * 0.72,
        back - side * r * 0.72,
        color,
    );
}

// A stale cache after a Metro ride or change of destination must not put
// another neighbourhood's route over these streets.
fn checked_path<'a>(
    world: &World,
    pos: GroundPos,
    selected: Option<PoiKind>,
    path: &'a [Point],
) -> &'a [Point] {
    if selected.is_some()
        && path.first().copied() == world.ground_tile(pos)
        && path.last().copied() == selected.map(|k| world.poi(k))
    {
        path
    } else {
        &[]
    }
}

fn distance(world: &World, pos: GroundPos, path: &[Point]) -> Option<f32> {
    let next = world.ground_center(*path.get(1)?);
    let first = (next.x - pos.x).hypot(next.z - pos.z);
    Some(first + (path.len() - 2) as f32 * TILE_SIZE)
}

/// `path` includes the current tile and the selected door (as in `World::path`).
pub fn draw(
    world: &World,
    position: GroundPos,
    forward: (f32, f32),
    selected: Option<PoiKind>,
    path: &[Point],
    expanded: bool,
) {
    let screen = vec2(screen_width(), screen_height());
    if !expanded && (screen.x < 408. || screen.y < 312.) {
        // Keep the vitals and interaction prompt usable in very small windows.
        draw_rectangle(screen.x - 78., 16., 62., 26., INK);
        draw_text("[M] Map", screen.x - 72., 33., 16., PAPER);
        return;
    }
    let map = Layout::new(world, screen, expanded);
    let path = checked_path(world, position, selected, path);
    let panel = map.panel;
    let a = map.streets;
    let big = map.columns == 4;
    if expanded {
        draw_rectangle(0., 0., screen.x, screen.y, color_u8!(8, 17, 24, 187));
    }
    draw_rectangle(panel.x, panel.y, panel.w, panel.h, INK);
    draw_rectangle(panel.x, panel.y, panel.w, 3., GOLD);
    let title = match world.district() {
        District::East => "East Delhi",
        District::RangrezBagh => "Rangrez Bagh",
    };
    let tiny = a.w < 160.;
    let size = if big {
        22.
    } else if tiny {
        15.
    } else {
        17.
    };
    let mid = (panel.y + a.y) * 0.5 + 1.;
    arrow(vec2(a.x + 5., mid), -Vec2::Y, 6., GOLD);
    let label = if tiny {
        format!("N {title}")
    } else {
        format!("N  {title}")
    };
    draw_text(label, a.x + 13., mid + size * 0.27, size, PAPER);
    let key = if expanded && a.w >= 224. {
        "[M] Close"
    } else {
        "[M]"
    };
    let key_width = measure_text(key, None, size as u16, 1.).width;
    draw_text(key, a.right() - key_width, mid + size * 0.27, size, SEA);

    map.blocks(world);
    let player = map.project(position);
    let r = (map.unit * 0.74).clamp(if tiny { 7. } else { 8. }, 13.);
    map.route(world, player, path);
    let doors = PoiKind::ALL.map(|kind| map.project(world.ground_center(world.poi(kind))));
    let pins = map.pins(doors, player, r);
    for poi in world.pois() {
        let i = poi.kind as usize;
        let (door, pin) = (doors[i], pins[i]);
        if door != pin {
            draw_line(door.x, door.y, pin.x, pin.y, 3., INK);
        }
        badge(pin, r, poi.kind, selected == Some(poi.kind));
    }
    let heading = vec2(forward.0, forward.1)
        .try_normalize()
        .unwrap_or(-Vec2::Y);
    arrow(player, heading, r + 5., INK);
    arrow(player, heading, r + 1., SEA);

    if expanded {
        let cell = a.w / map.columns as f32;
        let row = if big { 44. } else { 30. };
        for (i, kind) in PoiKind::ALL.into_iter().enumerate() {
            let p = vec2(
                a.x + (i % map.columns) as f32 * cell + 11.,
                a.bottom() + (i / map.columns) as f32 * row + row * 0.5 + 3.,
            );
            let on = selected == Some(kind);
            badge(p, if big { 11. } else { 8. }, kind, on);
            draw_text(
                place(kind, world.district()),
                p.x + 18.,
                p.y + size * 0.26,
                size,
                if on { GOLD } else { PAPER },
            );
        }
    }
    let at = world.poi_ground(position);
    let status = match selected {
        Some(kind) => {
            let target = place(kind, world.district());
            if at == selected {
                format!("At {target}")
            } else if let Some(m) = distance(world, position, path) {
                format!("{target}  ~{m:.0} m")
            } else {
                format!("{target}  /  no path")
            }
        }
        None => at.map_or_else(
            || {
                if expanded {
                    "On foot".into()
                } else {
                    "1-4  Show route".into()
                }
            },
            |kind| format!("At {}", place(kind, world.district())),
        ),
    };
    let y = panel.bottom() - if big { 17. } else { 12. };
    draw_text(
        &status,
        a.x,
        y,
        size,
        if selected.is_some() { GOLD } else { SEA },
    );
    if expanded {
        let width = measure_text(&status, None, size as u16, 1.).width;
        let hint = if selected.is_some() {
            "Repeat key to clear"
        } else {
            "1-4  Set route"
        };
        let hint_width = measure_text(hint, None, size as u16, 1.).width;
        if a.w > width + hint_width + 16. {
            draw_text(hint, a.right() - hint_width, y, size, PAPER);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn north_is_up_and_positions_are_continuous_in_both_views() {
        let w = World::generate(4500);
        for screen in [
            vec2(1280., 800.),
            vec2(800., 600.),
            vec2(640., 360.),
            vec2(420., 720.),
        ] {
            for open in [false, true] {
                let layout = Layout::new(&w, screen, open);
                let a = layout.streets;
                let p = layout.panel;
                assert!(p.x >= 0. && p.y >= 0. && p.right() <= screen.x && p.bottom() <= screen.y);
                let (east, south) = w.ground_size();
                assert_eq!(layout.project(GroundPos::new(0., 0.)), a.point());
                let far = layout.project(GroundPos::new(east, south));
                assert!(far.distance(vec2(a.right(), a.bottom())) < 0.001);
                let at = w.ground_center(w.spawn());
                let offset =
                    layout.project(GroundPos::new(at.x + 1., at.z - 0.5)) - layout.project(at);
                assert!(offset.distance(vec2(1., -0.5) * layout.unit / TILE_SIZE) < 0.001);
            }
        }
    }

    #[test]
    fn route_length_tracks_subtile_progress_and_handles_arrival() {
        let w = World::generate(4500);
        let path = w.path(w.spawn(), w.poi(PoiKind::Metro)).unwrap();
        let start = w.ground_center(path[0]);
        let next = w.ground_center(path[1]);
        let moved = GroundPos::new(
            start.x + (next.x - start.x) * 0.25,
            start.z + (next.z - start.z) * 0.25,
        );
        let total = (path.len() - 1) as f32 * TILE_SIZE;
        assert_eq!(distance(&w, start, &path), Some(total));
        assert_eq!(distance(&w, moved, &path), Some(total - TILE_SIZE * 0.25));
        assert_eq!(distance(&w, start, &[w.spawn()]), None);
        assert_eq!(distance(&w, start, &[]), None);
    }

    #[test]
    fn compact_labels_clear_the_player_and_neighbouring_doors() {
        for district in [District::East, District::RangrezBagh] {
            for seed in (0..64).chain([4500]) {
                let w = World::for_district(seed, district);
                let map = Layout::new(&w, vec2(640., 360.), false);
                let doors = PoiKind::ALL.map(|kind| map.project(w.ground_center(w.poi(kind))));
                for player in doors {
                    let pins = map.pins(doors, player, 7.);
                    for (i, pin) in pins.iter().enumerate() {
                        assert!(pin.distance(player) >= 19.);
                        assert!(pins[..i].iter().all(|other| pin.distance(*other) >= 16.));
                    }
                }
            }
        }
    }

    #[test]
    fn changing_or_clearing_destination_never_displays_old_route() {
        let w = World::generate(4500);
        let station = w.poi(PoiKind::Metro);
        let pos = w.ground_center(station);
        let target = Some(PoiKind::Job);
        let route = w.path(station, w.poi(PoiKind::Job)).unwrap();
        assert_eq!(checked_path(&w, pos, target, &route), route);
        assert!(checked_path(&w, pos, None, &route).is_empty());
        assert!(checked_path(&w, pos, Some(PoiKind::Food), &route).is_empty());
        let (bagh, arrival) = w.ride_ground(pos).unwrap();
        assert!(checked_path(&bagh, arrival, target, &route).is_empty());
        assert_eq!(place(PoiKind::Job, bagh.district()), "Print shop");
        assert_eq!(place(PoiKind::Job, w.district()), "Kirana");
    }
}
