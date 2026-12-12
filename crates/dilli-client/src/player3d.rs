//! First-person controls. +X is east, +Y is up and -Z is north.
use dilli_world::{GroundPos, World};
use macroquad::prelude::*;
use std::f32::consts::{FRAC_PI_2, TAU};

pub const PITCH_LIMIT: f32 = 80.0_f32.to_radians();
const EYE_HEIGHT: f32 = 1.65;
const WALK_SPEED: f32 = 3.6;
const RUN_SPEED: f32 = 6.0;
const MAX_DT: f32 = 0.05;
const MOUSE_RADIANS: f32 = 0.0012;

pub struct Player3d {
    pub pos: GroundPos,
    /// Clockwise from north, in radians.
    pub yaw: f32,
    pub pitch: f32,
    // While grabbed, Macroquad accumulates raw motion into the mouse position.
    last_mouse: Option<Vec2>,
}

#[derive(Default)]
struct Controls {
    travel: Vec2, // right, forward
    arrows: Vec2, // right, up
    mouse: Vec2,  // right, down
    run: bool,
}

impl Player3d {
    pub fn new(pos: GroundPos) -> Self {
        Self {
            pos,
            yaw: FRAC_PI_2, // Down the lane, not into the wall of the starting room.
            pitch: 0.0,
            last_mouse: None,
        }
    }

    pub fn forward_xz(&self) -> (f32, f32) {
        let (sin, cos) = self.yaw.sin_cos();
        (sin, -cos)
    }

    pub fn camera(&self) -> Camera3D {
        let position = vec3(self.pos.x, EYE_HEIGHT, self.pos.z);
        let (x, z) = self.forward_xz();
        let (vertical, horizontal) = self.pitch.sin_cos();
        Camera3D {
            position,
            target: position + vec3(x * horizontal, vertical, z * horizontal),
            up: Vec3::Y,
            fovy: 64.0_f32.to_radians(),
            z_near: 0.08,
            z_far: 280.0,
            ..Default::default()
        }
    }

    pub fn mouse_captured(&self) -> bool {
        self.last_mouse.is_some()
    }

    pub fn release_mouse(&mut self) {
        if self.last_mouse.take().is_some() {
            set_cursor_grab(false);
            show_mouse(true);
        }
    }

    pub fn update(&mut self, world: &World, dt: f32) {
        if lost_focus() {
            self.release_mouse();
            return;
        }

        let pointer = Vec2::from(mouse_position()) * screen_dpi_scale();
        if is_key_pressed(KeyCode::Tab) {
            self.release_mouse();
        } else if !self.mouse_captured() && is_mouse_button_pressed(MouseButton::Left) {
            set_cursor_grab(true);
            show_mouse(false);
            self.last_mouse = Some(pointer); // Rebase here; never consume the click as a turn.
        }
        let mouse = if let Some(previous) = self.last_mouse {
            self.last_mouse = Some(pointer);
            pointer - previous
        } else {
            Vec2::ZERO
        };

        use KeyCode::*;
        let key = |code| if is_key_down(code) { 1.0 } else { 0.0 };
        let controls = Controls {
            travel: vec2(key(D) - key(A), key(W) - key(S)),
            arrows: vec2(key(Right) - key(Left), key(Up) - key(Down)),
            mouse,
            run: is_key_down(LeftShift) || is_key_down(RightShift),
        };
        self.step(world, dt, controls);
    }

    fn step(&mut self, world: &World, dt: f32, controls: Controls) {
        if !dt.is_finite() || dt <= 0.0 {
            return;
        }
        let seconds = dt.min(MAX_DT);
        let mut turn = controls.arrows * vec2(2.0, 1.5) * seconds;
        // Mouse motion is already a displacement, not a rate. Ignore stale input
        // after a long pause even if the platform supplied no focus event.
        if dt < 0.25 && controls.mouse.is_finite() {
            turn += controls.mouse * vec2(1.0, -1.0) * MOUSE_RADIANS;
        }
        self.yaw = (self.yaw + turn.x) % TAU;
        self.pitch = (self.pitch + turn.y).clamp(-PITCH_LIMIT, PITCH_LIMIT);

        // Pitch never changes walking speed. The world normalizes diagonal
        // input and slides the player's collision disc along blocked tiles.
        let (x, z) = self.forward_xz();
        let direction = vec2(x, z) * controls.travel.y + vec2(-z, x) * controls.travel.x;
        let speed = if controls.run { RUN_SPEED } else { WALK_SPEED };
        self.pos = world.walk_ground(self.pos, direction.x, direction.y, speed * seconds);
    }
}

// Macroquad clears pressed keys when the window loses focus, but keeps the
// pointer grabbed. Subscribe once per window, not once per Metro arrival.
fn lost_focus() -> bool {
    struct FocusLoss(bool);

    impl miniquad::EventHandler for FocusLoss {
        fn update(&mut self) {}
        fn draw(&mut self) {}
        fn window_minimized_event(&mut self) {
            self.0 = true;
        }
    }

    thread_local! {
        static SUBSCRIBER: usize = utils::register_input_subscriber();
    }
    let mut event = FocusLoss(false);
    SUBSCRIBER.with(|id| utils::repeat_all_miniquad_input(&mut event, *id));
    event.0
}

#[cfg(test)]
mod tests {
    use super::*;

    fn setup() -> (World, Player3d) {
        let world = World::generate(4500);
        let player = Player3d::new(world.ground_center(world.spawn()));
        (world, player)
    }

    #[test]
    fn forward_and_right_follow_heading_even_when_looking_down() {
        let (world, mut player) = setup();
        let start = player.pos;
        player.pitch = -PITCH_LIMIT;
        for (yaw, travel, expected) in [
            (0.0, Vec2::Y, -Vec2::Y),
            (0.0, Vec2::X, Vec2::X),
            (FRAC_PI_2, Vec2::Y, Vec2::X),
            (FRAC_PI_2, Vec2::X, Vec2::Y),
            (FRAC_PI_2, -Vec2::Y, -Vec2::X),
        ] {
            player.pos = start;
            player.yaw = yaw;
            player.step(
                &world,
                MAX_DT,
                Controls {
                    travel,
                    ..Default::default()
                },
            );
            let moved = vec2(player.pos.x - start.x, player.pos.z - start.z);
            assert!(moved.distance(expected * WALK_SPEED * MAX_DT) < 0.0001);
        }
        let camera = player.camera();
        assert_eq!(camera.position.y, EYE_HEIGHT);
        assert!(camera.target.y < camera.position.y);
        assert!((camera.target - camera.position).cross(camera.up).length() > 0.1);
    }

    #[test]
    fn diagonals_and_paused_frames_cannot_increase_speed() {
        let (world, mut player) = setup();
        let start = player.pos;
        let controls = Controls {
            travel: Vec2::ONE,
            mouse: vec2(600.0, 300.0),
            run: true,
            ..Default::default()
        };
        player.step(&world, 5.0, controls);
        let moved = vec2(player.pos.x - start.x, player.pos.z - start.z);
        assert!((moved.length() - RUN_SPEED * MAX_DT).abs() < 0.0001);
        assert_eq!((player.yaw, player.pitch), (FRAC_PI_2, 0.0));
    }

    #[test]
    fn bad_frames_do_not_poison_the_view_and_a_wall_stops_the_eye() {
        let (world, mut player) = setup();
        player.yaw = 0.0;
        let start = player.pos;
        for dt in [f32::NAN, f32::INFINITY, -1.0, 0.0] {
            let controls = Controls {
                travel: Vec2::Y,
                arrows: Vec2::X,
                ..Default::default()
            };
            player.step(&world, dt, controls);
        }
        assert_eq!(player.pos, start);
        assert_eq!(player.yaw, 0.0);
        // The north side of the starting tile is a solid wall.
        for _ in 0..40 {
            let controls = Controls {
                travel: Vec2::Y,
                mouse: Vec2::NAN,
                ..Default::default()
            };
            player.step(&world, MAX_DT, controls);
        }
        let view = player.camera();
        let wall_z = start.z - dilli_world::TILE_SIZE / 2.0;
        assert!(view.position.z < start.z && view.position.z - view.z_near > wall_z);
        assert!(view.target.is_finite() && world.can_stand(player.pos));
    }

    #[test]
    fn mouse_uses_displacement_not_frame_rate_and_arrows_work_without_capture() {
        let (world, mut a) = setup();
        let mut b = Player3d::new(a.pos);
        let mouse = vec2(100.0, -80.0);
        a.step(
            &world,
            0.03,
            Controls {
                mouse,
                ..Default::default()
            },
        );
        for _ in 0..3 {
            b.step(
                &world,
                0.01,
                Controls {
                    mouse: mouse / 3.0,
                    ..Default::default()
                },
            );
        }
        assert!(a.yaw > FRAC_PI_2 && a.pitch > 0.0);
        assert!((a.yaw - b.yaw).abs() < 0.0001 && (a.pitch - b.pitch).abs() < 0.0001);
        for _ in 0..100 {
            b.step(
                &world,
                MAX_DT,
                Controls {
                    arrows: Vec2::ONE,
                    ..Default::default()
                },
            );
        }
        assert!(!b.mouse_captured());
        assert_eq!(b.pitch, PITCH_LIMIT);
        assert!(b.yaw.abs() < TAU && b.yaw != a.yaw);
    }
}
