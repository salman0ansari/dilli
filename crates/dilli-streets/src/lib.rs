//! Meter-scale public exteriors over an attributed, projected district excerpt.
//!
//! The mesh is in metres, right-handed, Y up and north along negative Z.
//! Each batch uses outward CCW triangles and linear multiplicative colors.
//! The caller supplies map geometry; no network or renderer is needed.
#![forbid(unsafe_code)]

mod architecture;
pub mod export;
mod geo;
mod mesh;
mod public_realm;

use mesh::Builder;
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
    Rubber,
    Fabric,
    Enamel,
    Signage,
    Grass,
}

impl Material {
    const ALL: [Self; 16] = [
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
        Self::Rubber,
        Self::Fabric,
        Self::Enamel,
        Self::Signage,
        Self::Grass,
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
            Self::Rubber => "rubber",
            Self::Fabric => "fabric",
            Self::Enamel => "enamel",
            Self::Signage => "signage",
            Self::Grass => "grass",
        }
    }

    /// Scalar defaults for the untextured preview; (metallic, roughness).
    pub const fn pbr(self) -> (f32, f32) {
        match self {
            Self::Steel => (0.72, 0.40),
            Self::Aluminium => (0.84, 0.26),
            Self::Shutter => (0.28, 0.57),
            Self::Glass => (0.32, 0.14),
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
    Unknown,
    Fitted,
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
    b: Builder,
    center: Point,
    buildings: Vec<Value>,
    landmarks: Vec<Value>,
    trees: Vec<Point>,
    camera: Option<([f32; 3], [f32; 3])>,
}

impl Scene {
    fn render(&mut self, f: &Feature) -> Result<Value, String> {
        if let Some(reason) = f.hidden() {
            return Ok(json!({"status":"omitted","reason":reason}));
        }
        match f.kind {
            Kind::Building => architecture::building(self, f),
            Kind::Road | Kind::Path => public_realm::road(self, f),
            Kind::Park | Kind::Water => public_realm::park(self, f),
            Kind::Landmark | Kind::Tree => {
                if f.kind == Kind::Tree {
                    self.trees.push(f.points[0]);
                } else {
                    self.landmarks
                        .push(json!({"id":f.id,"at":f.points[0],"name":f.tag("name"),
                        "references":f.references,"asset":null,"geometry":"anchor_only"}));
                }
                Ok(json!({"status":"anchor_only"}))
            }
        }
    }

    fn record(&mut self, f: &Feature, fallback_source: &str) -> Result<Value, String> {
        let first: Vec<_> = self.b.batches.iter().map(|m| m.indices.len()).collect();
        let mut record = self.render(f)?;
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

/// Build surface geometry with measured footprints and explicit estimation flags.
/// Raises an error for malformed coordinates or identity collisions.
pub fn build(map: &DistrictMap) -> Result<Street, String> {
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
    let bounds = map.bounds.unwrap_or_else(|| {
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
    let mut scene = Scene {
        b: Builder::new(),
        center,
        buildings: Vec::new(),
        landmarks: Vec::new(),
        trees: Vec::new(),
        camera: None,
    };
    public_realm::base(&mut scene, extent);
    let mut features = Vec::new();
    for f in &map.features {
        features.push(
            scene
                .record(f, &map.source)
                .map_err(|e| format!("{}: {e}", f.id))?,
        );
    }
    let (camera, target) = scene.camera.unwrap_or((
        [center[0], 1.65, center[1]],
        [center[0], 1.65, center[1] - 10.],
    ));
    let batches: Vec<_> = scene
        .b
        .batches
        .into_iter()
        .filter(|m| !m.indices.is_empty())
        .collect();
    let materials: Vec<_> = batches.iter().map(|b| b.material.name()).collect();
    let manifest = json!({
        "schema":1,"name":map.name,"origin":map.origin,"source":map.source,"attribution":map.attribution,
        "units":"metres","axis":"X east, Y up, Z south","camera":camera,"target":target,
        "bounds":bounds,"circle_center":center,"obstacles":scene.b.obstacles,"buildings":scene.buildings,
        "materials":materials,"features":features,"landmarks":scene.landmarks,"trees":scene.trees,
        "notes":"Mapped ground geometry; fitted arcade, widths, elevations, vegetation and decoration are estimates, not survey data."
    });
    Ok(Street {
        batches,
        camera,
        target,
        manifest,
    })
}
