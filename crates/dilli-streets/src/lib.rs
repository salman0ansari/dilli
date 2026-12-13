//! Meter-scale public exteriors over an attributed, projected district excerpt.
//!
//! The mesh is in metres, right-handed, Y up and north along negative Z.
//! Each batch uses outward CCW triangles and linear multiplicative colors.
//! The caller supplies map geometry; no network or renderer is needed.
#![forbid(unsafe_code)]

mod arcade;
mod architecture;
mod curb;
mod evidence;
pub mod export;
mod flag;
mod geo;
mod mesh;
mod palika;
mod park;
mod parking;
mod public_realm;
mod skylight;
mod wayfinding;

use mesh::Builder;
pub use palika::build_palika_preview;
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};
use std::collections::{BTreeMap, BTreeSet};

/// The name is also the stable glTF material name. Tiled textures repeat every
/// 2.4 m except for asphalt (3.2 m).
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum Material {
    Asphalt,
    Brick,
    Plaster,
    Shutter,
    Concrete,
    Pavers,
    Sandstone,
    Timber,
    Steel,
    Aluminium,
    Glass,
    DisplayGlass,
    Water,
    Rubber,
    Fabric,
    Enamel,
    Signage,
    Grass,
    PaintedMetal,
}

impl Material {
    const ALL: [Self; 19] = [
        Self::Asphalt,
        Self::Brick,
        Self::Plaster,
        Self::Shutter,
        Self::Concrete,
        Self::Pavers,
        Self::Sandstone,
        Self::Timber,
        Self::Steel,
        Self::Aluminium,
        Self::Glass,
        Self::DisplayGlass,
        Self::Water,
        Self::Rubber,
        Self::Fabric,
        Self::Enamel,
        Self::Signage,
        Self::Grass,
        Self::PaintedMetal,
    ];

    pub const fn name(self) -> &'static str {
        match self {
            Self::Asphalt => "asphalt",
            Self::Brick => "brick",
            Self::Plaster => "plaster",
            Self::Shutter => "shutter",
            Self::Concrete => "concrete",
            Self::Pavers => "pavers",
            Self::Sandstone => "sandstone",
            Self::Timber => "timber",
            Self::Steel => "steel",
            Self::Aluminium => "aluminium",
            Self::Glass => "glass",
            Self::DisplayGlass => "display_glass",
            Self::Water => "water",
            Self::Rubber => "rubber",
            Self::Fabric => "fabric",
            Self::Enamel => "enamel",
            Self::Signage => "signage",
            Self::Grass => "grass",
            Self::PaintedMetal => "painted_metal",
        }
    }

    /// Scalar defaults for the untextured preview; (metallic, roughness).
    pub const fn pbr(self) -> (f32, f32) {
        match self {
            Self::Steel => (0.72, 0.40),
            Self::PaintedMetal => (0.21, 0.45),
            Self::Aluminium => (0.84, 0.26),
            Self::Shutter => (0.28, 0.57),
            Self::Glass | Self::DisplayGlass => (0.32, 0.14),
            Self::Water => (0.01, 0.12),
            Self::Enamel => (0.10, 0.33),
            Self::Rubber => (0., 0.63),
            Self::Signage => (0., 0.58),
            Self::Asphalt | Self::Timber => (0., 0.82),
            _ => (0., 0.92),
        }
    }
}

#[derive(Debug)]
pub struct Batch {
    pub material: Material,
    pub positions: Vec<[f32; 3]>,
    pub normals: Vec<[f32; 3]>,
    pub tangents: Vec<[f32; 4]>,
    pub uvs: Vec<[f32; 2]>,
    pub colors: Vec<[f32; 4]>,
    pub indices: Vec<u32>,
}

/// Easting and southing from the declared local projection origin, in metres.
pub type Point = [f32; 2];
/// Minimum x,z followed by maximum x,z.
pub type Bounds = [f32; 4];

/// Coordinates are already projected. The generator never contacts a map service.
#[derive(Clone, Debug, Deserialize, Serialize)]
pub struct DistrictMap {
    pub name: String,
    /// Reference longitude and latitude, in degrees.
    pub origin: [f64; 2],
    pub source: String,
    pub attribution: String,
    pub features: Vec<Feature>,
    #[serde(default)]
    pub bounds: Option<Bounds>,
    #[serde(default)]
    pub circle_center: Option<Point>,
}

#[derive(Clone, Copy, Debug, Deserialize, Serialize, Eq, PartialEq)]
#[serde(rename_all = "snake_case")]
pub enum Kind {
    Building,
    Road,
    Path,
    Park,
    Water,
    Landmark,
    Tree,
}

#[derive(Clone, Copy, Debug, Default, Deserialize, Serialize, Eq, PartialEq)]
#[serde(rename_all = "snake_case")]
pub enum Facade {
    #[default]
    #[serde(alias = "unverified")]
    Unknown,
    Fitted,
    #[serde(alias = "estimated_colonnade", alias = "fitted_colonnade")]
    Colonnade,
}

#[derive(Clone, Debug, Deserialize, Serialize)]
pub struct Feature {
    /// Source identity, e.g. way/123 or relation/456/outer/0.
    pub id: String,
    pub kind: Kind,
    pub points: Vec<Point>,
    #[serde(default)]
    pub holes: Vec<Vec<Point>>,
    #[serde(default)]
    pub tags: BTreeMap<String, String>,
    #[serde(default)]
    pub source: Option<String>,
    #[serde(default)]
    pub references: Vec<String>,
    #[serde(default)]
    pub facade: Facade,
}

impl Feature {
    fn tag(&self, key: &str) -> &str {
        self.tags.get(key).map_or("", String::as_str)
    }

    fn hidden(&self) -> Option<&'static str> {
        let below = |key| {
            self.tag(key)
                .split(';')
                .filter_map(|s| s.trim().parse::<f32>().ok())
                .any(|n| n < 0.)
        };
        if below("layer")
            || below("level")
            || self.tag("location") == "underground"
            || matches!(self.tag("tunnel"), "yes" | "building_passage" | "culvert")
            || (self.kind == Kind::Building && self.tag("building:levels") == "0")
        {
            return Some("not_public_surface");
        }
        if matches!(self.kind, Kind::Road | Kind::Path)
            && matches!(self.tag("access"), "private" | "no")
        {
            return Some("restricted_access");
        }
        None
    }

    fn metres(&self, key: &str) -> Option<f32> {
        let s = self.tag(key).trim();
        let value = s
            .strip_suffix('m')
            .unwrap_or(s)
            .trim()
            .parse::<f32>()
            .ok()?;
        (value.is_finite() && value > 0.).then_some(value)
    }
}

/// Collision and provenance remain inspectable without parsing the glTF.
#[derive(Debug)]
pub struct Street {
    pub batches: Vec<Batch>,
    pub camera: [f32; 3],
    pub target: [f32; 3],
    pub manifest: Value,
}

struct Scene {
    terrace: bool,
    b: Builder,
    center: Point,
    buildings: Vec<Value>,
    parks: Vec<Value>,
    barriers: Vec<[Point; 2]>,
    paths: Vec<(String, Vec<Point>)>,
    inner: Option<(Vec<Point>, f32)>,
    entries: Vec<curb::Entry>,
    junctions: Vec<(Point, f32)>,
    fixtures: Vec<Value>,
    bays: Vec<parking::Bay>,
    landmarks: Vec<Value>,
    anchors: BTreeMap<String, Value>,
    gate_one: Option<Point>,
    approaches: BTreeMap<String, Value>,
    // Source nodes remain distinct from estimated tree dressing.
    mapped_trees: Vec<(Point, String)>,
    trees: Vec<Point>,
    camera: Option<([f32; 3], [f32; 3])>,
}

impl Scene {
    fn anchor(&mut self, key: &str, source: &Feature, point: Point, placement: &str) {
        self.anchors.insert(
            key.into(),
            json!({"at":point,"source_id":source.id,"placement":placement}),
        );
    }

    fn render(&mut self, f: &Feature) -> Result<Value, String> {
        if let Some(reason) = f.hidden() {
            return Ok(json!({"status":"omitted","reason":reason}));
        }
        match f.kind {
            Kind::Building => architecture::building(self, f),
            Kind::Road | Kind::Path => public_realm::road(self, f),
            Kind::Park | Kind::Water => park::draw(self, f),
            Kind::Landmark | Kind::Tree => {
                if f.kind == Kind::Tree {
                    self.mapped_trees.push((f.points[0], f.id.clone()));
                } else {
                    self.landmarks
                        .push(json!({"id":f.id,"at":f.points[0],"name":f.tag("name"),
                        "category":f.tag("railway"),"references":f.references,"asset":null,"geometry":"anchor_only"}));
                }
                Ok(json!({"status":"anchor_only"}))
            }
        }
    }

    fn record(
        &mut self,
        f: &Feature,
        fallback_source: &str,
        draw: fn(&mut Self, &Feature) -> Result<Value, String>,
    ) -> Result<Value, String> {
        let first: Vec<_> = self.b.batches.iter().map(|m| m.indices.len()).collect();
        let mut record = draw(self, f)?;
        let ranges:Vec<_>=self.b.batches.iter().zip(first).filter_map(|(b,offset)|{
            let count=b.indices.len()-offset;
            (count>0).then(||json!({"material":b.material.name(),"first_index":offset,"index_count":count}))
        }).collect();
        record["id"] = json!(f.id);
        record["kind"] = json!(f.kind);
        record["source"] = json!(f.source.as_deref().unwrap_or(fallback_source));
        record["references"] = json!(f.references);
        record["primitives"] = json!(ranges);
        Ok(record)
    }
}

/// Build surface geometry with mapped footprints and explicit estimation flags.
/// Raises an error for malformed coordinates or identity collisions.
pub fn build(map: &DistrictMap) -> Result<Street, String> {
    build_variant(map, false)
}

fn build_variant(map: &DistrictMap, terrace: bool) -> Result<Street, String> {
    if map.features.is_empty() || map.source.is_empty() || map.attribution.is_empty() {
        return Err("missing source, attribution, or features".into());
    }
    if map.origin.iter().any(|v| !v.is_finite())
        || map.origin[0].abs() > 180.
        || map.origin[1].abs() > 90.
        || map
            .circle_center
            .is_some_and(|center| center.iter().any(|v| !v.is_finite()))
    {
        return Err("invalid projection or circle origin".into());
    }
    let mut extent = [
        f32::INFINITY,
        f32::INFINITY,
        f32::NEG_INFINITY,
        f32::NEG_INFINITY,
    ];
    let mut ids = BTreeSet::new();
    for f in &map.features {
        if f.id.is_empty() || !ids.insert(&f.id) {
            return Err(format!("invalid or duplicate id: {}", f.id));
        }
        if f.points.is_empty() {
            return Err(format!("{}: empty geometry", f.id));
        }
        for p in f.points.iter().chain(f.holes.iter().flatten()) {
            for axis in 0..2 {
                if !p[axis].is_finite() || p[axis].abs() > 100_000. {
                    return Err(format!("{}: requires finite local metres", f.id));
                }
                extent[axis] = extent[axis].min(p[axis]);
                extent[axis + 2] = extent[axis + 2].max(p[axis]);
            }
        }
    }
    let inner = map.features.iter().find(|f| f.id == "way/23133486");
    let center = map
        .circle_center
        .or_else(|| inner.and_then(|road| geo::circle(&road.points)))
        .unwrap_or([(extent[0] + extent[2]) * 0.5, (extent[1] + extent[3]) * 0.5]);
    let mut bounds = map.bounds.unwrap_or_else(|| {
        if inner.is_some() {
            [
                center[0] - 205.,
                center[1] - 205.,
                center[0] + 205.,
                center[1] + 205.,
            ]
        } else {
            [
                extent[0] - 3.,
                extent[1] - 3.,
                extent[2] + 3.,
                extent[3] + 3.,
            ]
        }
    });
    if bounds.iter().any(|v| !v.is_finite()) || bounds[0] >= bounds[2] || bounds[1] >= bounds[3] {
        return Err("invalid local walking bounds".into());
    }
    let road = inner.filter(|f| f.kind == Kind::Road && f.hidden().is_none());
    let mut junctions = Vec::new();
    if let Some(road) = road {
        for f in map
            .features
            .iter()
            .filter(|f| f.kind == Kind::Road && f.hidden().is_none() && f.id != curb::INNER)
        {
            for &p in &f.points {
                if road.points.contains(&p) {
                    junctions.push((p, public_realm::road_width(f).0 * 0.5 + 0.6));
                }
            }
        }
    }
    let mut scene = Scene {
        terrace,
        inner: road.map(|f| (geo::line(&f.points), public_realm::road_width(f).0 * 0.5)),
        entries: curb::entries(map),
        junctions,
        fixtures: Vec::new(),
        bays: Vec::new(),
        b: Builder::new(),
        center,
        buildings: Vec::new(),
        parks: Vec::new(),
        barriers: Vec::new(),
        paths: map
            .features
            .iter()
            .filter(|f| f.kind == Kind::Path && f.hidden().is_none())
            .map(|f| (f.id.clone(), geo::line(&f.points)))
            .collect(),
        landmarks: Vec::new(),
        anchors: BTreeMap::new(),
        gate_one: map
            .features
            .iter()
            .find(|f| {
                f.kind == Kind::Landmark
                    && f.id == "node/928610585"
                    && f.hidden().is_none()
                    && f.tag("railway") == "subway_entrance"
                    && f.tag("level") == "0"
            })
            .map(|f| f.points[0]),
        approaches: BTreeMap::new(),
        mapped_trees: Vec::new(),
        trees: Vec::new(),
        camera: None,
    };
    public_realm::base(&mut scene, extent);
    let mut features = Vec::new();
    for f in &map.features {
        let draw = if scene.terrace && f.id == skylight::ID {
            skylight::draw
        } else {
            Scene::render
        };
        features.push(
            scene
                .record(f, &map.source, draw)
                .map_err(|e| format!("{}: {e}", f.id))?,
        );
    }
    if let Some(point) = flag::supplement(map)? {
        features.push(scene.record(&point, &map.source, flag::draw)?);
    }
    let extension = terrace
        .then(|| palika::append(map, &mut scene, &mut features, &mut bounds))
        .transpose()?;
    let (camera, target) = scene.camera.unwrap_or((
        [center[0], 1.65, center[1]],
        [center[0], 1.65, center[1] - 10.],
    ));
    let mut trees: Vec<_> = scene.mapped_trees.iter().map(|(p, _)| *p).collect();
    let mut tree_sites: Vec<_> = scene
        .mapped_trees
        .iter()
        .map(|(at, id)| json!({"at":at,"source_id":id,"placement":"mapped_point"}))
        .collect();
    for &p in &scene.trees {
        // Generated decoration must not intrude on a path, a recessed walk,
        // or another fixture. Never move an actual mapped tree to make room.
        let crowded = scene.b.obstacles.iter().any(|&[x, z, u, w]| {
            p[0] > x - 0.85 && p[0] < u + 0.85 && p[1] > z - 0.85 && p[1] < w + 0.85
        }) || scene.paths.iter().any(|(_, path)| {
            path.windows(2)
                .any(|s| geo::clearance(p, s[0], s[1]) < 1.55)
        }) || map
            .features
            .iter()
            .filter(|f| f.kind == Kind::Building && f.hidden().is_none())
            .any(|f| {
                f.points
                    .iter()
                    .zip(f.points.iter().cycle().skip(1))
                    .any(|(&a, &b)| geo::clearance(p, a, b) < 4.55)
            });
        if crowded {
            continue;
        }
        if trees.iter().enumerate().any(|(i, q)| {
            let keep_out = if i < scene.mapped_trees.len() {
                10.
            } else {
                5.8
            };
            (geo::v(*q) - geo::v(p)).length() < keep_out
        }) {
            continue;
        }
        trees.push(p);
        tree_sites.push(json!({"at":p,"placement":"estimated_landscaping"}));
    }
    let parking_sites = parking::select(&mut scene, map, &trees);
    let batches: Vec<_> = scene
        .b
        .batches
        .into_iter()
        .filter(|m| !m.indices.is_empty())
        .collect();
    let materials: Vec<_> = batches.iter().map(|b| b.material.name()).collect();
    let mut manifest = json!({
        "crossings":scene.entries,"fixtures":scene.fixtures,"parking_sites":parking_sites,
        "schema":1,"name":map.name,"origin":map.origin,"source":map.source,"attribution":map.attribution,
        "units":"metres","axis":"X east, Y up, Z south","camera":camera,"target":target,
        "bounds":bounds,"circle_center":center,"obstacles":scene.b.obstacles,"buildings":scene.buildings,"parks":scene.parks,"barriers":scene.barriers,
        "materials":materials,"features":features,"landmarks":scene.landmarks,"trees":trees,"tree_sites":tree_sites,"anchors":scene.anchors,"approaches":scene.approaches,
        "notes":"Mapped ground geometry; fitted arcade, widths, elevations, vegetation and decoration are estimates, not survey data."
    });
    if let Some(preview) = extension {
        manifest["walking_extension"] = preview;
    }
    Ok(Street {
        batches,
        camera,
        target,
        manifest,
    })
}
