use dilli_lowpoly::{Kind, mesh};
use dilli_world::{District, GroundPos, PoiKind, Point, TILE_SIZE, Tile, World};
use macroquad::models::{Mesh, Vertex, draw_mesh};
use macroquad::prelude::*;

// Leave headroom under Macroquad 0.4's default 5,000-index geometry limit.
const MAX_INDICES: usize = 4_500;
pub const SKY: Color = color_u8!(171, 197, 195, 255);

#[derive(Default)]
pub struct Scene {
    meshes: Vec<Mesh>,
}

struct Batches {
    done: Vec<Mesh>,
    vertices: Vec<Vertex>,
    indices: Vec<u16>,
}

impl Batches {
    fn new() -> Self {
        Self {
            done: Vec::new(),
            vertices: Vec::new(),
            indices: Vec::new(),
        }
    }

    fn flush(&mut self) {
        if !self.indices.is_empty() {
            self.done.push(Mesh {
                vertices: std::mem::take(&mut self.vertices),
                indices: std::mem::take(&mut self.indices),
                texture: None,
            });
        }
    }

    fn reserve(&mut self, verts: usize, index: usize) -> u16 {
        assert!(index <= MAX_INDICES && verts < u16::MAX as usize);
        if self.indices.len() + index > MAX_INDICES
            || self.vertices.len() + verts > u16::MAX as usize
        {
            self.flush();
        }
        self.vertices.len() as u16
    }

    fn quad(&mut self, points: [Vec3; 4], color: Color) {
        let base = self.reserve(4, 6);
        self.vertices
            .extend(points.map(|v| Vertex::new2(v, Vec2::ZERO, color)));
        self.indices.extend([0, 1, 2, 0, 2, 3].map(|i| base + i));
    }

    fn stone(&mut self, center: GroundPos, half_x: f32, half_z: f32, y: f32, color: Color) {
        let GroundPos { x, z } = center;
        self.quad(
            [
                vec3(x - half_x, y, z - half_z),
                vec3(x - half_x, y, z + half_z),
                vec3(x + half_x, y, z + half_z),
                vec3(x + half_x, y, z - half_z),
            ],
            color,
        );
    }

    fn asset(&mut self, kind: Kind, variant: u32, at: GroundPos, scale: Vec3, yaw: f32) {
        let asset = mesh(kind, variant);
        let base = self.reserve(asset.vertices.len(), asset.indices.len());
        let (sin, cos) = yaw.sin_cos();
        self.vertices.extend(asset.vertices.into_iter().map(|v| {
            let [x, y, z] = v.position;
            let (x, z) = (x * scale.x, z * scale.z);
            Vertex {
                position: vec3(
                    at.x + x * cos + z * sin,
                    y * scale.y,
                    at.z + z * cos - x * sin,
                ),
                uv: Vec2::ZERO,
                color: v.color,
                normal: Vec4::ZERO,
            }
        }));
        self.indices
            .extend(asset.indices.into_iter().map(|i| base + i));
    }
}

fn color(tile: Tile, variant: u32, district: District) -> Color {
    let m = (variant % 6) as u8;
    match tile {
        Tile::Road => color_u8!(68 + m, 75 + m, 77 + m, 255),
        Tile::Lane if district == District::RangrezBagh => {
            color_u8!(160 + m, 137 + m, 109 + m, 255)
        }
        Tile::Lane => color_u8!(162 + m, 146 + m, 116 + m, 255),
        Tile::Courtyard => color_u8!(177 + m, 158 + m, 121 + m, 255),
        Tile::Roof => color_u8!(142 + m, 125 + m, 96 + m, 255),
        Tile::Tree => color_u8!(119 + m, 132 + m, 89 + m, 255),
    }
}

fn side_is_road(world: &World, p: Point) -> bool {
    world.tile(p) == Some(Tile::Road)
}

fn hash(p: Point) -> u32 {
    u32::from(p.x).wrapping_mul(97_531) ^ u32::from(p.y).wrapping_mul(173_429)
}

impl Scene {
    pub fn build(world: &World) -> Self {
        let (width, length) = world.ground_size();
        let mut ctx = Batches::new();
        ctx.stone(
            GroundPos::new(width * 0.5, length * 0.5),
            width,
            length,
            -0.04,
            color_u8!(172, 161, 133, 255),
        );
        for (point, tile) in world.tiles() {
            let p = world.ground_center(point);
            let v = hash(point);
            ctx.stone(
                p,
                TILE_SIZE * 0.5,
                TILE_SIZE * 0.5,
                0.0,
                color(tile, v, world.district()),
            );
            if matches!(tile, Tile::Lane | Tile::Courtyard) {
                // Warm paving raised a few centimeters against the asphalt.
                // Vary slabs gently instead of applying an external texture.
                let tint = color(tile, v.rotate_left(11), world.district());
                ctx.stone(p, TILE_SIZE * 0.49, TILE_SIZE * 0.49, 0.008, tint);
            }
            match tile {
                Tile::Road if (point.x + point.y) & 1 == 0 => {
                    let east = point
                        .x
                        .checked_add(1)
                        .is_some_and(|x| side_is_road(world, Point::new(x, point.y)));
                    let south = point
                        .y
                        .checked_add(1)
                        .is_some_and(|z| side_is_road(world, Point::new(point.x, z)));
                    let shape = match (east, south) {
                        (true, false) => Some((1.15, 0.04)),
                        (false, true) => Some((0.04, 1.15)),
                        _ => None,
                    };
                    if let Some((hx, hz)) = shape {
                        ctx.stone(p, hx, hz, 0.018, color_u8!(210, 191, 146, 255));
                    }
                }
                Tile::Tree => ctx.asset(Kind::Tree, v, p, Vec3::splat(4.3), (v % 7) as f32 * 0.7),
                _ => {}
            }
        }
        for building in world.buildings() {
            let o = world.ground_center(building.origin);
            let center = GroundPos::new(
                o.x + (f32::from(building.width) - 1.) * TILE_SIZE * 0.5,
                o.z + (f32::from(building.height) - 1.) * TILE_SIZE * 0.5,
            );
            // A baked, restrained cast shadow grounds the building mass
            // without adding a renderer dependency or sampling a texture.
            let footprint_x = f32::from(building.width) * TILE_SIZE * 0.5;
            let footprint_z = f32::from(building.height) * TILE_SIZE * 0.5;
            ctx.stone(
                GroundPos::new(center.x + 0.65, center.z + 0.91),
                footprint_x + 0.10,
                footprint_z + 0.16,
                0.019,
                color_u8!(42, 46, 44, 58),
            );
            let poi = world.pois().iter().find(|p| {
                p.at.y.checked_sub(1).is_some_and(|y| {
                    world
                        .building_at(Point::new(p.at.x, y))
                        .is_some_and(|lot| lot.origin == building.origin)
                })
            });
            let district = world.district();
            let style = u32::from(building.style);
            let kind = match poi.map(|p| p.kind) {
                Some(PoiKind::Metro) => Kind::Metro,
                Some(PoiKind::Job) if district == District::RangrezBagh => Kind::PrintShop,
                Some(PoiKind::Job) => Kind::Shop,
                Some(PoiKind::Home) => Kind::Home,
                Some(PoiKind::Food) => Kind::Market,
                None if district == District::RangrezBagh && style.is_multiple_of(3) => {
                    Kind::Workshop
                }
                None if style % 3 == 1 => Kind::Shop,
                None => Kind::Home,
            };
            let scale = vec3(
                f32::from(building.width) * TILE_SIZE * 0.94,
                7.6 + f32::from(building.storeys) * 0.7,
                f32::from(building.height) * TILE_SIZE * 0.94,
            );
            ctx.asset(kind, style, center, scale, 0.);
        }
        // Props sit on the far edge of walkable courtyards; door centers stay clear.
        for poi in world.pois() {
            let p = world.ground_center(poi.at);
            let kind = poi.kind;
            let o = GroundPos::new(p.x + 1.75, p.z - 1.8);
            ctx.asset(
                Kind::StreetLight,
                hash(poi.at),
                GroundPos::new(p.x - 1.6, p.z - 1.4),
                Vec3::splat(7.0),
                0.,
            );
            if kind == PoiKind::Food {
                ctx.asset(Kind::ChaiStall, 0, o, Vec3::splat(5.8), 0.);
            }
            if kind == PoiKind::Metro {
                ctx.asset(
                    Kind::ERickshaw,
                    1,
                    o,
                    Vec3::splat(6.4),
                    std::f32::consts::FRAC_PI_2,
                );
            }
        }
        ctx.flush();
        Self { meshes: ctx.done }
    }

    pub fn draw(&self) {
        for geometry in &self.meshes {
            draw_mesh(geometry);
        }
    }
}

// Keep directions in world space and behind actual scenery. Mark nearby
// walkable cells and door thresholds, never draw a route through buildings.
pub fn wayfinding(world: &World, player: GroundPos, path: &[Point]) {
    let nearby = |center: GroundPos| {
        let dx = center.x - player.x;
        let dz = center.z - player.z;
        dx * dx + dz * dz < 38. * 38.
    };
    let marker = color_u8!(245, 173, 79, 255);
    for tile in path.iter().skip(1).take(14) {
        let center = world.ground_center(*tile);
        if !nearby(center) {
            continue;
        }
        draw_cube(
            vec3(center.x, 0.041, center.z),
            vec3(0.31, 0.046, 0.31),
            None,
            marker,
        );
    }
    for point in world.pois() {
        let center = world.ground_center(point.at);
        if !nearby(center) {
            continue;
        }
        let color = match point.kind {
            PoiKind::Home => color_u8!(105, 186, 152, 255),
            PoiKind::Food => color_u8!(236, 156, 79, 255),
            PoiKind::Job => color_u8!(224, 112, 89, 255),
            PoiKind::Metro => color_u8!(107, 165, 190, 255),
        };
        draw_cube_wires(
            vec3(center.x, 0.06, center.z),
            vec3(1.32, 0.04, 1.32),
            color,
        );
    }
}
