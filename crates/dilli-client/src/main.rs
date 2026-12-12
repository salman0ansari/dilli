mod map3d;
mod player3d;
mod save;
mod scene3d;

use dilli_sim::{Action, GameState, Outcome, Shift};
use dilli_world::{District, PoiKind, Point, World};
use macroquad::prelude::*;
use player3d::Player3d;
use scene3d::Scene;
use std::path::PathBuf;

const DARK: Color = color_u8!(23, 29, 28, 235);
const LIGHT: Color = color_u8!(245, 233, 209, 255);
const MUTED: Color = color_u8!(188, 186, 162, 255);
const MARIGOLD: Color = color_u8!(253, 191, 97, 255);
const GREEN: Color = color_u8!(148, 216, 176, 255);
const CORAL: Color = color_u8!(234, 149, 126, 255);
const PLACES: [PoiKind; 4] = [PoiKind::Home, PoiKind::Food, PoiKind::Job, PoiKind::Metro];

fn window() -> Conf {
    Conf {
        window_title: "DILLI | A Delhi Life".into(),
        window_width: 1280,
        window_height: 800,
        window_resizable: true,
        sample_count: 1,
        ..Default::default()
    }
}

struct Run {
    world: World,
    player: Player3d,
    city: Scene,
    game: GameState,
    route: Option<PoiKind>,
    steps: Vec<Point>,
    map_open: bool,
    notice: String,
    path: Option<PathBuf>,
}

fn district(d: District) -> &'static str {
    match d {
        District::East => "East Delhi",
        District::RangrezBagh => "Rangrez Bagh",
    }
}

fn readable(text: String) -> String {
    text.replace('₹', "INR ")
        .replace(['–', '—'], "-")
        .replace('·', "/")
}

impl Run {
    fn open(path: Option<PathBuf>) -> std::io::Result<Self> {
        let saved = if let Some(p) = &path {
            save::load(p)?
        } else {
            None
        };
        let returning = saved.is_some();
        let (world, pos, game) = saved.unwrap_or_else(|| {
            let world = World::generate(save::START_SEED);
            let pos = world.ground_center(world.spawn());
            (world, pos, GameState::new(save::START_SEED))
        });
        let city = Scene::build(&world);
        let player = Player3d::new(pos);
        Ok(Self {
            world,
            player,
            city,
            game,
            path,
            route: None,
            steps: Vec::new(),
            map_open: false,
            notice: if returning {
                "Back in the neighbourhood.".into()
            } else {
                "First morning in Delhi. Press 2 for the chai stall or 3 for a shift.".into()
            },
        })
    }

    fn save(&self) -> std::io::Result<()> {
        let path = self.path.as_deref().ok_or_else(|| {
            std::io::Error::other("No save folder. Set DILLI_SAVE for a separate game.")
        })?;
        save::write(path, &self.world, self.player.pos, &self.game)
    }

    fn commit(&mut self, outcome: Outcome) {
        self.notice = readable(outcome.to_string());
        if let Err(error) = self.save() {
            self.notice.push_str(&format!(" / not saved: {error}"));
        }
    }

    fn action(&mut self, action: Action) {
        match self.game.perform(action) {
            Ok(outcome) => self.commit(outcome),
            Err(error) => self.notice = readable(error.to_string()),
        }
    }

    fn interact(&mut self) {
        match self.world.poi_ground(self.player.pos) {
            Some(PoiKind::Home) => self.action(Action::Rest),
            Some(PoiKind::Food) => self.action(Action::Eat),
            Some(PoiKind::Job) => {
                let shift = if self.world.district() == District::East {
                    Shift::Kirana
                } else {
                    Shift::PrintShop
                };
                match self.game.perform_shift(shift) {
                    Ok(outcome) => self.commit(outcome),
                    Err(error) => self.notice = readable(error.to_string()),
                }
            }
            Some(PoiKind::Metro) => {
                if let Some((world, pos)) = self.world.ride_ground(self.player.pos) {
                    match self.game.perform(Action::Ride) {
                        Ok(outcome) => {
                            self.city = Scene::build(&world);
                            self.world = world;
                            self.player.pos = pos;
                            self.player.yaw = if self.world.district() == District::East {
                                -std::f32::consts::FRAC_PI_2
                            } else {
                                std::f32::consts::FRAC_PI_2
                            };
                            self.player.pitch = 0.0;
                            self.route = None;
                            self.steps.clear();
                            self.commit(outcome);
                            self.notice
                                .insert_str(0, &format!("{} / ", district(self.world.district())));
                        }
                        Err(error) => self.notice = readable(error.to_string()),
                    }
                }
            }
            None => self.notice = "Step onto a marked doorway to use it. M opens the map.".into(),
        }
    }

    fn input(&mut self) {
        let before = (self.world.ground_tile(self.player.pos), self.route);
        if is_key_pressed(KeyCode::M) {
            self.map_open = !self.map_open;
            if self.map_open {
                self.player.release_mouse();
            }
        }
        for (key, poi) in [KeyCode::Key1, KeyCode::Key2, KeyCode::Key3, KeyCode::Key4]
            .into_iter()
            .zip(PLACES)
        {
            if is_key_pressed(key) {
                self.route = (self.route != Some(poi)).then_some(poi);
            }
        }
        if !self.map_open {
            self.player.update(&self.world, get_frame_time());
            if is_key_pressed(KeyCode::E) {
                self.interact();
            }
            if is_key_pressed(KeyCode::Space) {
                self.action(Action::Wait);
            }
            if is_key_pressed(KeyCode::T) {
                if self.world.poi_ground(self.player.pos).is_some() {
                    self.action(Action::Talk);
                } else {
                    self.notice = "Talk at a named place in the neighbourhood.".into();
                }
            }
            if is_key_pressed(KeyCode::R) {
                if self.world.district() == District::East
                    && self.world.poi_ground(self.player.pos) == Some(PoiKind::Home)
                {
                    self.action(Action::PayRent);
                } else {
                    self.notice = "Rent is paid at your room in East Delhi.".into();
                }
            }
        }
        if is_key_pressed(KeyCode::F5) {
            self.notice = self
                .save()
                .map_or_else(|e| format!("Could not save: {e}"), |()| "Saved.".into());
        }
        let at = self.world.ground_tile(self.player.pos);
        if before != (at, self.route) {
            self.steps = at
                .zip(self.route)
                .and_then(|(from, to)| self.world.path(from, self.world.poi(to)))
                .unwrap_or_default();
        }
    }

    fn prompt(&self) -> String {
        let d = self.world.district();
        match self.world.poi_ground(self.player.pos) {
            Some(PoiKind::Home) if d == District::East => "[E] Rest  [T] Talk  [R] Pay rent".into(),
            Some(PoiKind::Home) => "[E] Rest  [T] Talk".into(),
            Some(PoiKind::Food) if self.game.community_meal_available() => {
                "[E] Community meal  /  free".into()
            }
            Some(PoiKind::Food) => format!("[E] Eat  /  INR {}", self.game.meal_price_rupees()),
            Some(PoiKind::Metro) => format!(
                "[E] Metro to {}  /  INR {}",
                district(d.other()),
                self.game.ride_price_rupees()
            ),
            Some(PoiKind::Job) => {
                let shift = if d == District::East {
                    Shift::Kirana
                } else {
                    Shift::PrintShop
                };
                let offer = self.game.shift_offer(shift);
                let wait = offer.opens_in_minutes(self.game.minute);
                if wait > 0 {
                    format!(
                        "{} opens in {}h {}m  [Space] Wait",
                        offer.role,
                        wait / 60,
                        wait % 60
                    )
                } else {
                    format!(
                        "[E] {} shift / INR {}   [T] Talk",
                        offer.role, offer.wage_rupees
                    )
                }
            }
            None => "Walk up to a marked doorway to interact.".into(),
        }
    }

    fn paint(&self) {
        let w = screen_width();
        let h = screen_height();
        draw_rectangle(16., 16., 212., 163., DARK);
        draw_rectangle(16., 16., 212., 3., MARIGOLD);
        draw_text("DILLI", 30., 54., 34., LIGHT);
        draw_text(
            district(self.world.district()).to_uppercase(),
            30.,
            78.,
            15.,
            MARIGOLD,
        );
        draw_text(
            format!("Day {}  /  {}", self.game.day(), self.game.clock()),
            30.,
            102.,
            17.,
            LIGHT,
        );
        draw_text(
            format!(
                "INR {}  /  rent {}",
                self.game.cash_rupees, self.game.rent_due_rupees
            ),
            30.,
            124.,
            16.,
            LIGHT,
        );
        meter(30., 141., "Energy", self.game.energy, GREEN);
        meter(30., 163., "Hunger", self.game.hunger, CORAL);
        draw_line(w * 0.5 - 4., h * 0.5, w * 0.5 + 4., h * 0.5, 2., LIGHT);
        draw_line(w * 0.5, h * 0.5 - 4., w * 0.5, h * 0.5 + 4., 2., LIGHT);
        let top = h - 105.;
        draw_rectangle(16., top, (w - 32.).max(80.), 89., DARK);
        let usable = (w - 58.).max(45.);
        let (prompt, prompt_size) = fit(&self.prompt(), usable, 20.);
        draw_text(prompt, 29., top + 24., prompt_size, MARIGOLD);
        let (notice, notice_size) = fit(&self.notice, usable, 17.);
        draw_text(notice, 29., top + 51., notice_size, LIGHT);
        let help = if w < 570. {
            "WASD move / E use / M map / F5 save"
        } else if self.player.mouse_captured() {
            "WASD walk  /  Tab release mouse  /  M map  /  1-4 routes  /  F5 save"
        } else {
            "WASD walk  /  Click or arrows to look  /  M map  /  1-4 routes  /  F5 save"
        };
        let (help, help_size) = fit(help, usable, 16.);
        draw_text(help, 29., top + 74., help_size, MUTED);
        map3d::draw(
            &self.world,
            self.player.pos,
            self.player.forward_xz(),
            self.route,
            &self.steps,
            self.map_open,
        );
    }
}

fn fit(text: &str, max_width: f32, size: f32) -> (String, f32) {
    let width = measure_text(text, None, size as u16, 1.).width.max(1.);
    let chosen = (size * (max_width / width).min(1.)).clamp(12., size);
    if measure_text(text, None, chosen as u16, 1.).width <= max_width {
        return (text.to_owned(), chosen);
    }
    let mut trimmed = text.to_owned();
    let trailing = measure_text("...", None, chosen as u16, 1.).width;
    while measure_text(&trimmed, None, chosen as u16, 1.).width + trailing > max_width {
        if trimmed.pop().is_none() {
            break;
        }
    }
    trimmed.push_str("...");
    (trimmed, chosen)
}

fn meter(x: f32, y: f32, title: &str, value: u8, color: Color) {
    draw_text(title, x, y, 15., MUTED);
    draw_rectangle(x + 60., y - 8., 110., 5., color_u8!(80, 83, 71, 255));
    draw_rectangle(x + 60., y - 8., 110. * f32::from(value) / 100., 5., color);
}

#[macroquad::main(window)]
async fn main() {
    let mut game = match Run::open(save::default_path()) {
        Ok(run) => run,
        Err(error) => {
            eprintln!("Dilli save not opened: {error}");
            loop {
                clear_background(DARK);
                draw_text("DILLI / SAVE NOT OPENED", 28., 54., 26., MARIGOLD);
                draw_text(error.to_string(), 28., 87., 18., LIGHT);
                draw_text(
                    "Your file is unchanged. Set DILLI_SAVE for a separate game. Esc to quit.",
                    28.,
                    116.,
                    17.,
                    MUTED,
                );
                if is_key_pressed(KeyCode::Escape) || is_quit_requested() {
                    return;
                }
                next_frame().await;
            }
        }
    };
    prevent_quit();
    loop {
        if !is_quit_requested() && is_key_pressed(KeyCode::Escape) {
            if game.map_open {
                game.map_open = false;
                game.paint();
                next_frame().await;
                continue;
            }
            if game.player.mouse_captured() {
                game.player.release_mouse();
                next_frame().await;
                continue;
            }
        }
        if is_key_pressed(KeyCode::Escape) || is_quit_requested() {
            game.player.release_mouse();
            if let Err(error) = game.save() {
                eprintln!("Could not save before quitting: {error}");
            }
            return;
        }
        game.input();
        clear_background(scene3d::SKY);
        set_camera(&game.player.camera());
        game.city.draw();
        scene3d::wayfinding(&game.world, game.player.pos, &game.steps);
        set_default_camera();
        game.paint();
        next_frame().await;
    }
}
