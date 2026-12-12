mod save;

use dilli_pixels::{SpriteKind, sprite};
use dilli_sim::{Action, GameState};
use dilli_world::{PoiKind, Point, Tile, World};
use macroquad::prelude::*;
use std::path::{Path, PathBuf};

const SOOT: Color = color_u8!(22, 25, 29, 255);
const CHALK: Color = color_u8!(247, 235, 204, 255);
const FOG: Color = color_u8!(174, 170, 154, 255);
const SAFFRON: Color = color_u8!(253, 185, 89, 255);
const MINT: Color = color_u8!(151, 213, 178, 255);
const BRICK: Color = color_u8!(229, 143, 123, 255);
const POIS: [PoiKind; 4] = [PoiKind::Home, PoiKind::Food, PoiKind::Job, PoiKind::Metro];

fn window() -> Conf {
    Conf {
        window_title: "DILLI • East Delhi".into(),
        window_width: 1280,
        window_height: 800,
        high_dpi: true,
        window_resizable: true,
        sample_count: 1,
        ..Default::default()
    }
}

struct Run {
    world: World,
    game: GameState,
    pos: Point,
    route: Option<PoiKind>,
    route_steps: Vec<Point>,
    camera: Vec2,
    direction: usize,
    step_ready: f64,
    message: String,
    path: Option<PathBuf>,
}

impl Run {
    fn new(path: Option<PathBuf>) -> std::io::Result<Self> {
        let saved = match path.as_deref() {
            Some(path) => save::load(path)?,
            None => None,
        };
        let returning = saved.is_some();
        let (world, pos, game) = saved.unwrap_or_else(|| {
            let world = World::generate(save::START_SEED);
            let pos = world.spawn();
            let game = GameState::new(save::START_SEED);
            (world, pos, game)
        });
        Ok(Self {
            world,
            game,
            pos,
            path,
            route: None,
            route_steps: Vec::new(),
            camera: project(pos),
            direction: 0,
            step_ready: 0.,
            message: if returning {
                "Welcome back to the neighbourhood.".into()
            } else {
                "A new morning. Press 2 for food or 3 for work.".into()
            },
        })
    }

    fn save(&self) -> std::io::Result<()> {
        match self.path.as_deref() {
            Some(p) => save::write(p, &self.world, self.pos, &self.game),
            None => Err(std::io::Error::other(
                "No user data directory. Set DILLI_SAVE to use a save.",
            )),
        }
    }

    fn use_action(&mut self, action: Action) {
        match self.game.perform(action) {
            Ok(outcome) => {
                self.message = printable(&outcome.to_string());
                if let Err(error) = self.save() {
                    self.message = format!("{} / not saved: {error}", self.message);
                }
            }
            Err(error) => self.message = printable(&error.to_string()),
        }
    }

    fn input(&mut self) {
        let t = get_time();
        let prior = (self.pos, self.route);
        let directions = [
            (KeyCode::Down, KeyCode::S, 0, 1, 0),
            (KeyCode::Left, KeyCode::A, -1, 0, 1),
            (KeyCode::Right, KeyCode::D, 1, 0, 2),
            (KeyCode::Up, KeyCode::W, 0, -1, 3),
        ];
        for (arrow, letter, dx, dy, facing) in directions {
            let pressed = is_key_pressed(arrow) || is_key_pressed(letter);
            if pressed || (t >= self.step_ready && (is_key_down(arrow) || is_key_down(letter))) {
                self.direction = facing;
                self.step_ready = t + if pressed { 0.18 } else { 0.11 };
                if let Some(pos) = self.world.step(self.pos, dx, dy) {
                    self.pos = pos;
                }
                break;
            }
        }
        for (key, poi) in [KeyCode::Key1, KeyCode::Key2, KeyCode::Key3, KeyCode::Key4]
            .into_iter()
            .zip(POIS)
        {
            if is_key_pressed(key) {
                self.route = (self.route != Some(poi)).then_some(poi);
            }
        }
        if prior != (self.pos, self.route) {
            self.route_steps = self
                .route
                .and_then(|kind| self.world.path(self.pos, self.world.poi(kind)))
                .unwrap_or_default();
        }
        let poi = self.world.poi_at(self.pos);
        if is_key_pressed(KeyCode::E) {
            if let Some(poi) = poi {
                self.use_action(action_for(poi));
            } else {
                self.message = "Stand on a named place and press E.".into();
            }
        }
        if is_key_pressed(KeyCode::T) {
            if poi.is_some() {
                self.use_action(Action::Talk);
            } else {
                self.message = "Go to a named place to talk.".into();
            }
        }
        if is_key_pressed(KeyCode::R) {
            if poi == Some(PoiKind::Home) {
                self.use_action(Action::PayRent);
            } else {
                self.message = "Rent is paid at your room. Press 1 for directions.".into();
            }
        }
        if is_key_pressed(KeyCode::F5) {
            self.message = match self.save() {
                Ok(()) => "Neighbourhood saved.".into(),
                Err(error) => format!("Could not save: {error}"),
            };
        }
        self.camera = self
            .camera
            .lerp(project(self.pos), (get_frame_time() * 14.).min(1.));
    }
}

fn action_for(poi: PoiKind) -> Action {
    match poi {
        PoiKind::Home => Action::Rest,
        PoiKind::Food => Action::Eat,
        PoiKind::Job => Action::Work,
        PoiKind::Metro => Action::Ride,
    }
}

fn name(poi: PoiKind) -> &'static str {
    match poi {
        PoiKind::Home => "Room",
        PoiKind::Food => "Chai stall",
        PoiKind::Job => "Kirana",
        PoiKind::Metro => "Metro",
    }
}

fn project(p: Point) -> Vec2 {
    let (x, y) = (f32::from(p.x), f32::from(p.y));
    vec2((x - y) * 24., (x + y) * 12.)
}

struct Atlas {
    roofs: Vec<Texture2D>,
    places: [Texture2D; 4],
    trees: [Texture2D; 2],
    people: [[Texture2D; 4]; 4],
}

impl Atlas {
    fn new() -> Self {
        let tex = |kind, v| {
            let art = sprite(kind, v);
            let t = Texture2D::from_rgba8(art.width, art.height, &art.rgba);
            t.set_filter(FilterMode::Nearest);
            t
        };
        Self {
            roofs: (0..6)
                .map(|v| {
                    tex(
                        if v % 3 == 1 {
                            SpriteKind::Shop
                        } else {
                            SpriteKind::Home
                        },
                        v,
                    )
                })
                .collect(),
            places: [
                tex(SpriteKind::Home, 2),
                tex(SpriteKind::ChaiStall, 0),
                tex(SpriteKind::Shop, 2),
                tex(SpriteKind::Metro, 0),
            ],
            trees: [tex(SpriteKind::Tree, 0), tex(SpriteKind::Tree, 1)],
            people: std::array::from_fn(|d| {
                std::array::from_fn(|s| tex(SpriteKind::Player, (d * 4 + s) as u32))
            }),
        }
    }
}

fn paint_texture(t: &Texture2D, anchor: Vec2, width: f32, height: f32, tint: Color) {
    draw_texture_ex(
        t,
        (anchor.x - width * 0.5).round(),
        (anchor.y - height).round(),
        tint,
        DrawTextureParams {
            dest_size: Some(vec2(width, height)),
            ..Default::default()
        },
    );
}

fn draw_world(run: &Run, atlas: &Atlas) {
    let anchor = vec2(screen_width() * 0.54, screen_height() * 0.49) - run.camera;
    let screen = |p| anchor + project(p);
    let in_view = |p: Vec2| {
        p.x > -220. && p.y > -60. && p.x < screen_width() + 220. && p.y < screen_height() + 220.
    };
    for (tile, terrain) in run.world.tiles() {
        let p = screen(tile);
        if !in_view(p) {
            continue;
        }
        let material = match terrain {
            Tile::Road => color_u8!(90, 103, 102, 255),
            Tile::Lane => color_u8!(150, 135, 104, 255),
            Tile::Courtyard => color_u8!(173, 153, 114, 255),
            Tile::Roof => color_u8!(112, 100, 79, 255),
            Tile::Tree => color_u8!(117, 130, 94, 255),
        };
        diamond(p, material);
        if terrain == Tile::Road && (tile.x + tile.y) % 2 == 0 {
            draw_line(
                p.x - 6.,
                p.y - 3.,
                p.x + 6.,
                p.y + 3.,
                1.,
                color_u8!(194, 178, 143, 190),
            );
        }
        let speck = u32::from(tile.x).wrapping_mul(29731) ^ u32::from(tile.y).wrapping_mul(11171);
        draw_rectangle(
            p.x + (speck % 19) as f32 - 9.,
            p.y + ((speck >> 7) % 9) as f32 - 4.,
            2.,
            1.,
            color_u8!(51, 49, 49, 50),
        );
    }

    for tile in run.route_steps.iter().skip(1) {
        let p = screen(*tile);
        draw_line(p.x - 6., p.y, p.x + 6., p.y, 2., SAFFRON);
        draw_line(p.x, p.y - 3., p.x, p.y + 3., 2., SAFFRON);
    }

    let mut props: Vec<(Point, u8, &Texture2D, f32, f32)> = Vec::new();
    for building in run.world.buildings() {
        let end = Point::new(
            building.origin.x + building.width - 1,
            building.origin.y + building.height - 1,
        );
        if !in_view(screen(end)) {
            continue;
        }
        let kind = POIS.into_iter().position(|poi| {
            let at = run.world.poi(poi);
            at.y.checked_sub(1).is_some_and(|y| {
                run.world
                    .building_at(Point::new(at.x, y))
                    .is_some_and(|b| b.origin == building.origin)
            })
        });
        let width = (f32::from(building.width + building.height) * 21.).clamp(72., 174.);
        let height = (width * 0.67 + f32::from(building.storeys) * 8.).min(170.);
        let texture = kind.filter(|&i| i != 1).map_or(
            &atlas.roofs[usize::from(building.style) % atlas.roofs.len()],
            |i| &atlas.places[i],
        );
        props.push((end, 0, texture, width, height));
    }
    for (tile, t) in run.world.tiles() {
        if t == Tile::Tree && in_view(screen(tile)) {
            props.push((
                tile,
                1,
                &atlas.trees[usize::from((tile.x + tile.y) % 2)],
                46.,
                60.,
            ));
        }
    }
    props.push((run.world.poi(PoiKind::Food), 1, &atlas.places[1], 39., 39.));
    let frame = if get_time() < run.step_ready {
        (get_time() * 12.) as usize % 4
    } else {
        0
    };
    props.push((run.pos, 2, &atlas.people[run.direction][frame], 26., 39.));
    props.sort_by_key(|(p, layer, _, _, _)| (p.x + p.y, p.y, *layer));
    let player_bottom = screen(run.pos) + vec2(0., 9.);
    let player_depth = (run.pos.x + run.pos.y, run.pos.y, 2);
    for (p, layer, texture, w, h) in props {
        let bottom = screen(p) + vec2(0., 9.);
        if layer > 0 {
            draw_ellipse(
                bottom.x,
                bottom.y - 1.,
                w * 0.33,
                4.,
                0.,
                color_u8!(22, 25, 29, 84),
            );
        }
        let in_front = (p.x + p.y, p.y, layer) > player_depth;
        let overlaps_player = (bottom.x - player_bottom.x).abs() < w * 0.5 + 12.
            && bottom.y > player_bottom.y - 39.
            && bottom.y - h < player_bottom.y;
        let tint = if in_front && overlaps_player {
            color_u8!(255, 255, 255, 104)
        } else {
            WHITE
        };
        paint_texture(texture, bottom, w, h, tint);
    }
    for poi in POIS {
        let p = screen(run.world.poi(poi));
        if !in_view(p) {
            continue;
        }
        let s = name(poi);
        let w = measure_text(s, None, 17, 1.).width;
        let selected = run.route == Some(poi) || run.world.poi(poi) == run.pos;
        draw_rectangle((p.x - w * 0.5 - 7.).round(), p.y + 14., w + 14., 22., SOOT);
        draw_text(
            s,
            p.x - w * 0.5,
            p.y + 30.,
            17.,
            if selected { SAFFRON } else { CHALK },
        );
    }
}

fn diamond(p: Vec2, c: Color) {
    let north = p + vec2(0., -12.);
    let south = p + vec2(0., 12.);
    draw_triangle(p + vec2(-24., 0.), south, north, c);
    draw_triangle(p + vec2(24., 0.), north, south, c);
}

fn printable(text: &str) -> String {
    text.replace('₹', "INR ")
        .replace(['–', '—'], "-")
        .replace('·', "/")
}

fn meter(x: f32, y: f32, label: &str, value: u8, color: Color) {
    draw_text(label, x, y, 16., FOG);
    draw_text(format!("{value}%"), x + 125., y, 16., CHALK);
    draw_rectangle(x, y + 6., 160., 3., color_u8!(64, 67, 66, 255));
    draw_rectangle(x, y + 6., 160. * f32::from(value) / 100., 3., color);
}

fn minimap(run: &Run) {
    let cols = f32::from(run.world.width());
    let rows = f32::from(run.world.height());
    let unit = (166. / cols).min(122. / rows);
    let x = 33.;
    let y = 273.;
    draw_rectangle(18., 243., 205., rows * unit + 54., SOOT);
    draw_text("THE BLOCK", x, 263., 14., FOG);
    let dot = |p: Point| vec2(x + f32::from(p.x) * unit, y + f32::from(p.y) * unit);
    for (p, t) in run.world.tiles() {
        let color = match t {
            Tile::Road => color_u8!(118, 128, 126, 255),
            Tile::Lane | Tile::Courtyard => color_u8!(107, 101, 85, 255),
            Tile::Roof => color_u8!(62, 57, 51, 255),
            Tile::Tree => color_u8!(79, 95, 70, 255),
        };
        let pos = dot(p);
        draw_rectangle(pos.x, pos.y, unit, unit, color);
    }
    for p in &run.route_steps {
        let pos = dot(*p);
        draw_rectangle(pos.x, pos.y, unit, unit, SAFFRON);
    }
    for poi in POIS {
        let pos = dot(run.world.poi(poi));
        draw_circle(pos.x + unit * 0.5, pos.y + unit * 0.5, unit * 0.85, MINT);
    }
    let player = dot(run.pos);
    draw_circle(
        player.x + unit * 0.5,
        player.y + unit * 0.5,
        unit * 1.02,
        CHALK,
    );
    draw_text("1-4  Show route", x, y + rows * unit + 17., 13., FOG);
}

fn hud(run: &Run) {
    let (w, h) = (screen_width(), screen_height());
    draw_rectangle(18., 18., 205., 214., SOOT);
    draw_rectangle(18., 18., 205., 3., SAFFRON);
    draw_text("D I L L I", 33., 57., 34., CHALK);
    draw_text("EAST DELHI  /  YOUR FIRST BLOCK", 33., 81., 13., FOG);
    draw_text(
        format!("Day {}  /  {}", run.game.day(), run.game.clock()),
        33.,
        102.,
        16.,
        CHALK,
    );
    draw_text(
        format!("INR {}", run.game.cash_rupees),
        33.,
        133.,
        26.,
        SAFFRON,
    );
    draw_text(
        format!("Rent due: INR {}", run.game.rent_due_rupees),
        33.,
        157.,
        16.,
        FOG,
    );
    meter(33., 181., "Energy", run.game.energy, MINT);
    meter(33., 211., "Hunger", run.game.hunger, BRICK);
    if h > 530. && w > 660. {
        minimap(run);
    }
    if let Some(poi) = run.route {
        let steps = run.route_steps.len().saturating_sub(1);
        let target = if steps > 0 {
            format!("{}  /  {} steps", name(poi), steps)
        } else if run.world.poi(poi) == run.pos {
            format!("{}  /  arrived", name(poi))
        } else {
            format!("{}  /  no route", name(poi))
        };
        draw_rectangle(w - 236., 18., 218., 34., SOOT);
        draw_text(&target, w - 226., 41., 17., SAFFRON);
    }
    let base = h - 116.;
    draw_rectangle(18., base, (w - 36.).max(32.), 98., SOOT);
    let context = run.world.poi_at(run.pos).map(|p| {
        format!(
            "[E] {}   [T] Talk{}",
            action_for(p).label(),
            if p == PoiKind::Home {
                "   [R] Pay rent"
            } else {
                ""
            }
        )
    });
    let context = context
        .as_deref()
        .unwrap_or("Walk to a marked place to act.");
    draw_text(context, 33., base + 25., 20., SAFFRON);
    let msg = run.message.lines().next().unwrap_or_default();
    let text_size = if w < 740. { 15. } else { 19. };
    let shown = if measure_text(msg, None, text_size as u16, 1.).width > w - 70. {
        let mut short = String::new();
        for ch in msg.chars() {
            if measure_text(&short, None, text_size as u16, 1.).width > w - 105. {
                break;
            }
            short.push(ch);
        }
        short.push_str("...");
        short
    } else {
        msg.to_owned()
    };
    draw_text(&shown, 33., base + 53., text_size, CHALK);
    draw_text(
        "WASD / arrows to walk     1 Room  ·  2 Chai  ·  3 Work  ·  4 Metro     F5 save",
        33.,
        base + 81.,
        if w < 740. { 13. } else { 16. },
        FOG,
    );
}

#[macroquad::main(window)]
async fn main() {
    let path = save::default_path();
    let mut run = match Run::new(path.clone()) {
        Ok(run) => run,
        Err(error) => {
            let name = path
                .as_deref()
                .and_then(Path::file_name)
                .and_then(|s| s.to_str())
                .unwrap_or("save");
            let message = format!("Could not open {name}: {error}");
            eprintln!("{message}");
            while !is_key_pressed(KeyCode::Escape) {
                clear_background(SOOT);
                draw_text("DILLI  /  SAVE NOT OPENED", 28., 56., 26., SAFFRON);
                draw_text(&message, 28., 92., 18., CHALK);
                draw_text(
                    "Your file is unchanged. Use DILLI_SAVE for a separate game.",
                    28.,
                    121.,
                    17.,
                    FOG,
                );
                draw_text("Esc to close", 28., 151., 17., FOG);
                next_frame().await;
            }
            return;
        }
    };
    prevent_quit();
    let atlas = Atlas::new();
    loop {
        if is_key_pressed(KeyCode::Escape) || is_quit_requested() {
            if let Err(error) = run.save() {
                eprintln!("Could not save before quitting: {error}");
            }
            return;
        }
        run.input();
        clear_background(color_u8!(52, 65, 63, 255));
        draw_world(&run, &atlas);
        hud(&run);
        next_frame().await;
    }
}
