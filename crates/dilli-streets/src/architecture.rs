//! Keep mapped outlines separate from inferred facade dressing. The outer
//! roof line stays on the source vertices, including recesses in the arc.
use super::arcade::{Arcade, SOFFIT, WALKWAY, arcade_detail};
use super::evidence;
use super::geo::{self, v, xz};
use super::mesh::{Builder, V};
use super::{Facade, Feature, Material, Material::*, Point, Scene};
use serde_json::{Value, json};

const B_BLOCK: &str = "way/125439746";
const A_BLOCK: &str = "relation/8478230";

/// These two identities were matched to their tagged public map geometry
/// and exterior references. Similar curvature alone is not an identification.
fn public_label(f: &Feature) -> Option<&'static str> {
    match f.id.as_str() {
        B_BLOCK => Some("B Block"),
        A_BLOCK | "relation/8478230/outer/0" | "relation/8478230/outer/1466173462" => {
            Some("A Block")
        }
        _ => None,
    }
}

fn height(f: &Feature) -> (f32, &'static str) {
    if let Some(h) = f.metres("height").filter(|h| *h <= 800.) {
        return (h, "tagged_height");
    }
    if let Some(levels) = f.metres("building:levels").filter(|l| *l <= 160.) {
        return (levels * 3.35 + 0.25, "estimated_from_levels");
    }
    if f.tag("amenity") == "toilets" {
        return (3.15, "estimated_single_storey_amenity");
    }
    (8.4, "estimated_unmeasured")
}

pub(super) fn wall(
    b: &mut Builder,
    pts: &[Point],
    bottom: f32,
    top: f32,
    inward: bool,
    mat: Material,
    tint: u32,
) {
    let sign = if (geo::area(pts) > 0.) ^ inward {
        -1.
    } else {
        1.
    };
    for (p, q) in pts.iter().zip(pts.iter().cycle().skip(1)) {
        let (a, c) = (v(*p), v(*q));
        if (c - a).length() < 0.01 {
            continue;
        }
        b.panel(
            mat,
            tint,
            (a + c) * 0.5 + V::Y * ((top + bottom) * 0.5),
            (c - a) * sign,
            V::Y * (top - bottom),
        );
    }
}

// A verified arcade is identified explicitly, never just by a plausible
// radius. Find its longest connected park-facing band, preserving setbacks.
fn frontage(pts: &[Point], center: V) -> Vec<usize> {
    let radius = |i: usize| (v(pts[i]) - center).length();
    let min = (0..pts.len()).map(radius).fold(f32::MAX, f32::min);
    let close = |i: usize| radius(i) < min + 7.6;
    let Some(start) = (0..pts.len()).find(|&i| !close(i)) else {
        return vec![];
    };
    let mut run = Vec::new();
    let mut best = Vec::new();
    for n in 1..=pts.len() {
        let i = (start + n) % pts.len();
        if close(i) {
            run.push(i);
        } else if run.len() > best.len() {
            best = std::mem::take(&mut run);
        } else {
            run.clear();
        }
    }
    // Do not dress a radial side wall at either terminus as an arcade.
    let radial = |a: usize, b: usize| {
        let span = (v(pts[a]) - v(pts[b])).length();
        (radius(a) - radius(b)).abs() > 0.65 * span
    };
    while best.len() >= 3 && radial(best[0], best[1]) {
        best.remove(0);
    }
    while best.len() >= 3 && radial(best[best.len() - 2], best[best.len() - 1]) {
        best.pop();
    }
    best
}

// The source outline stays untouched. Only an estimated ground wall is set
// back to leave the covered walkway navigable. Keep the endpoints of short
// undressed returns between two verified runs behind the public frontage.
fn continue_returns(roof: &[Point], walls: &mut [Point], runs: &[Vec<usize>]) {
    for pair in runs.windows(2) {
        let a = *pair[0].last().unwrap();
        let b = pair[1][0];
        for i in a + 1..b {
            let t = (i - a) as f32 / (b - a) as f32;
            let shift = (v(walls[a]) - v(roof[a])) * (1. - t) + (v(walls[b]) - v(roof[b])) * t;
            walls[i] = xz(v(roof[i]) + shift);
        }
    }
    // Some polygons carry a second point a metre or less down the party
    // wall. If the new window line passes it, shift the point too rather
    // than creating a backwards spur or self-intersecting collision loop.
    let n = roof.len();
    for (front, side) in [
        (runs[0][0], n - 1),
        (*runs.last().unwrap().last().unwrap(), 1),
    ] {
        let next = (front + side) % n;
        let dir = v(roof[next]) - v(roof[front]);
        if dir.length() < WALKWAY + 0.25 && (v(walls[next]) - v(walls[front])).length() < WALKWAY {
            walls[next] = xz(v(walls[front]) + dir);
        }
    }
}

// The high massing of a four- or five-level feature is kept, not replaced
// by the lower frontage silhouette. Any setback behind it is an estimate.
fn upper_mass(scene: &mut Scene, roof: &[Point], ground: &[Point], cornice: f32, height: f32) {
    wall(
        &mut scene.b,
        roof,
        SOFFIT,
        cornice,
        false,
        Plaster,
        0xfffefa,
    );
    if height <= cornice {
        return;
    }
    wall(
        &mut scene.b,
        ground,
        cornice,
        height,
        false,
        Plaster,
        0xeae9df,
    );
    for a in 0..roof.len() {
        let c = (a + 1) % roof.len();
        if roof[a] != ground[a] || roof[c] != ground[c] {
            geo::paving(
                &mut scene.b,
                Concrete,
                0xbebdb3,
                [roof[a], roof[c], ground[c], ground[a]].map(|p| v(p) + V::Y * cornice),
            );
        }
    }
}

pub(super) fn building(scene: &mut Scene, f: &Feature) -> Result<Value, String> {
    let roof = geo::ring(&f.points)?;
    let (height, basis) = height(f);
    let center = v(scene.center);
    let label = public_label(f);
    let mut runs = evidence::verified_runs(&f.id, &roof);
    let checked = !runs.is_empty();
    let supplied =
        f.facade == Facade::Colonnade && f.references.iter().any(|r| !r.trim().is_empty());
    if !checked && (label.is_some() || supplied) {
        let run = frontage(&roof, center);
        if run.len() >= 2 {
            runs.push(run);
        }
    }
    // Avoid squeezing full-scale fixtures onto miniature/pathological polygons.
    runs.retain(|run| {
        let span: f32 = run
            .windows(2)
            .map(|pair| (v(roof[pair[1]]) - v(roof[pair[0]])).length())
            .sum();
        height >= 8. && span >= if label.is_some() { 105. } else { 3.2 }
    });
    let mut footprint = roof.clone();
    let arcade = !runs.is_empty();
    let mut fitted = Value::Null;
    let mut cornice = height;
    if arcade {
        if checked {
            cornice = height.min(10.3);
        }
        let mut details = Vec::new();
        for indices in &runs {
            let mut arc = Arcade::fit(&roof, indices, center);
            if checked {
                arc.align_ends(center);
            }
            for (n, &i) in indices.iter().enumerate() {
                footprint[i] = xz(arc.offset(n, -WALKWAY));
            }
            if f.id == B_BLOCK && indices.len() > 19 {
                for (key, index) in [("b-block.arcade", 3), ("b-block.west-walk", 19)] {
                    let p = v(roof[indices[index]]);
                    scene.anchor(
                        key,
                        f,
                        xz(p + (center - p).unit() * 2.),
                        "fitted_public_apron",
                    );
                }
            }
            let mut detail = arcade_detail(scene, &arc, cornice, label);
            detail["source_vertices"] = json!(indices);
            if checked {
                detail["references"] = json!(evidence::SOURCES);
            } else if label.is_none() {
                detail["references"] = json!(f.references);
            }
            details.push(detail);
        }
        if checked {
            continue_returns(&roof, &mut footprint, &runs);
        }
        wall(
            &mut scene.b,
            &footprint,
            -0.03,
            SOFFIT,
            false,
            Plaster,
            0xfffefa,
        );
        upper_mass(scene, &roof, &footprint, cornice, height);
        let columns: u64 = details.iter().filter_map(|x| x["columns"].as_u64()).sum();
        let length: f64 = details
            .iter()
            .filter_map(|x| x["arc_length_m"].as_f64())
            .sum();
        fitted = json!({"method":"fitted_to_source_rim","dimensions":"estimated",
             "setback_m":WALKWAY,"soffit_m":SOFFIT,"cornice_m":cornice,
             "upper_mass_set_back":cornice<height,"columns":columns,"arc_length_m":length,
             "references":details[0]["references"],"runs":details});
    } else {
        if f.tag("amenity") == "toilets" && height > 2.0 {
            // Utility silhouette only. Do not imply an entrance, operator
            // or current use, nor mistake it for a station portal.
            for (low, high, mat, tint) in [
                (-0.03, 0.45, Sandstone, 0xdab7a2),
                (0.45, height - 0.58, Plaster, 0xe1e0ce),
                (height - 0.58, height - 0.28, Steel, 0x494f4b),
                (height - 0.28, height, Concrete, 0xc2c3bc),
            ] {
                wall(&mut scene.b, &roof, low, high, false, mat, tint);
            }
        } else {
            wall(&mut scene.b, &roof, -0.03, height, false, Plaster, 0xd9d4c8);
        }
    }
    for hole in &f.holes {
        wall(
            &mut scene.b,
            &geo::ring(hole)?,
            -0.03,
            height,
            true,
            Plaster,
            if arcade { 0xfffefa } else { 0xd9d4c8 },
        );
    }
    let top = if cornice < height { &footprint } else { &roof };
    geo::surface(&mut scene.b, top, &f.holes, height, Concrete, 0xc8c5bd)?;
    if scene.terrace && f.id == super::palika::FACING {
        // Add only surface relief after the ordinary mesh, using both
        // outlines: the ground wall turns short of the original upper rim.
        fitted["palika_side"] =
            super::arcade::palika_relief(&mut scene.b, &roof, &footprint, height);
    }
    let state = match (arcade, label) {
        (true, Some(_)) => "fitted_colonnade",
        (true, None) => "estimated_colonnade",
        (false, _) => "unverified",
    };
    scene
        .buildings
        .push(json!({"id":f.id,"outer":footprint,"holes":f.holes,
        "height_m":height,"height_basis":basis,"facade":state,"public_label":label}));
    Ok(
        json!({"status":"mapped","height_m":height,"height_basis":basis,"source_facade":f.facade,
        "roof_outline":roof,"facade":state,"public_label":label,"fitting":fitted}),
    )
}
