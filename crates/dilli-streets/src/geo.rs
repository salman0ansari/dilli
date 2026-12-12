//! Projection-independent metre geometry on the XZ plane.
use super::mesh::{Builder, V, linear};
use super::{Material, Point};
use lyon_tessellation::{
    BuffersBuilder, FillOptions, FillTessellator, FillVertex, VertexBuffers, math::point,
    path::Path,
};

pub(super) fn v(p: Point) -> V {
    V(p[0], 0., p[1])
}
pub(super) fn xz(p: V) -> Point {
    [p.0, p.2]
}

/// Algebraic least-squares centre using a translation to avoid large products.
pub(super) fn circle(points: &[Point]) -> Option<Point> {
    let n = points.len() as f64;
    let mean = |axis: usize| points.iter().map(|p| f64::from(p[axis])).sum::<f64>() / n;
    let (mx, my) = (mean(0), mean(1));
    let (mut xx, mut xy, mut yy, mut bx, mut by) = (0., 0., 0., 0., 0.);
    for p in points {
        let (x, y) = (f64::from(p[0]) - mx, f64::from(p[1]) - my);
        xx += x * x;
        xy += x * y;
        yy += y * y;
        bx += x * (x * x + y * y) * 0.5;
        by += y * (x * x + y * y) * 0.5;
    }
    let det = xx * yy - xy * xy;
    (det.abs() > 1.0e-10).then_some([
        (mx + (bx * yy - by * xy) / det) as f32,
        (my + (by * xx - bx * xy) / det) as f32,
    ])
}

pub(super) fn line(points: &[Point]) -> Vec<Point> {
    let mut path = points.to_vec();
    path.dedup_by(|p, q| (v(*p) - v(*q)).length() < 0.01);
    path
}

pub(super) fn area(points: &[Point]) -> f64 {
    points
        .iter()
        .zip(points.iter().cycle().skip(1))
        .map(|(p, q)| f64::from(p[0]) * f64::from(q[1]) - f64::from(p[1]) * f64::from(q[0]))
        .sum::<f64>()
        * 0.5
}

pub(super) fn ring(points: &[Point]) -> Result<Vec<Point>, String> {
    let mut p = line(points);
    if p.len() > 1 && (v(p[0]) - v(p[p.len() - 1])).length() < 0.01 {
        p.pop();
    }
    if p.len() < 3 || area(&p).abs() < 0.01 {
        return Err("degenerate polygon".into());
    }
    Ok(p)
}

/// Even-odd tessellation preserves inner courtyards and concave mapped outlines.
pub(super) fn surface(
    b: &mut Builder,
    outer: &[Point],
    holes: &[Vec<Point>],
    h: f32,
    mat: Material,
    tint: u32,
) -> Result<(), String> {
    let mut geometry: VertexBuffers<Point, u32> = VertexBuffers::new();
    let mut path = Path::builder();
    for boundary in std::iter::once(outer).chain(holes.iter().map(Vec::as_slice)) {
        let pts = ring(boundary)?;
        path.begin(point(pts[0][0], pts[0][1]));
        for p in &pts[1..] {
            path.line_to(point(p[0], p[1]));
        }
        path.close();
    }
    FillTessellator::new()
        .tessellate_path(
            &path.build(),
            &FillOptions::default(),
            &mut BuffersBuilder::new(&mut geometry, |vertex: FillVertex| {
                let p = vertex.position();
                [p.x, p.y]
            }),
        )
        .map_err(|_| "surface tessellation failed".to_string())?;
    let batch = &mut b.batches[mat as usize];
    let start = batch.positions.len() as u32;
    for p in &geometry.vertices {
        batch.vertex(
            v(*p) + V::Y * h,
            V::Y,
            V::X,
            [p[0] / 2.4, p[1] / 2.4],
            linear(tint),
        );
    }
    for f in geometry.indices.as_chunks::<3>().0 {
        let [a, c, d] = [f[0], f[1], f[2]].map(|i| v(geometry.vertices[i as usize]));
        let cross = (c - a).cross(d - a).1;
        if cross.abs() <= 1.0e-7 {
            continue;
        }
        let tri = if cross > 0. {
            [f[0], f[1], f[2]]
        } else {
            [f[0], f[2], f[1]]
        };
        batch.indices.extend(tri.map(|i| i + start));
    }
    Ok(())
}

/// Mitered lateral offset with bounded joins at extremely sharp turns.
pub(super) fn lateral(line: &[Point], i: usize) -> V {
    let closed = line.first() == line.last();
    let last = line.len() - 1;
    let before = if i > 0 {
        i - 1
    } else if closed {
        last - 1
    } else {
        0
    };
    let after = if i < last {
        i + 1
    } else if closed {
        1
    } else {
        last
    };
    let incoming = v(line[i]) - v(line[before]);
    let outgoing = v(line[after]) - v(line[i]);
    if before == i {
        return outgoing.unit().cross(V::Y);
    }
    if after == i {
        return incoming.unit().cross(V::Y);
    }
    let a = incoming.unit();
    let c = outgoing.unit();
    let sum = a + c;
    if sum.length() < 0.4 {
        return a.cross(V::Y);
    }
    let normal = sum.unit().cross(V::Y);
    normal * (2. / sum.length()).min(1.75)
}

/// Project a planar strip in world UVs, independent of segment count or bend.
pub(super) fn paving(b: &mut Builder, mat: Material, tint: u32, points: [V; 4]) {
    let batch = &mut b.batches[mat as usize];
    let start = batch.positions.len() as u32;
    let repeat = if mat == Material::Asphalt { 3.2 } else { 2.4 };
    let color = linear(tint);
    for p in points {
        batch.vertex(p, V::Y, V::X, [p.0 / repeat, p.2 / repeat], color);
    }
    for [a, c, d] in [[0, 1, 2], [0, 2, 3]] {
        let normal = (points[c] - points[a]).cross(points[d] - points[a]).1;
        if normal.abs() < 1.0e-7 {
            continue;
        }
        let indices = if normal > 0. { [a, c, d] } else { [a, d, c] };
        batch.indices.extend(indices.map(|i| start + i as u32));
    }
}

/// Distance to a finite segment, including repeated input vertices.
pub(super) fn clearance(p: Point, a: Point, b: Point) -> f32 {
    let u = v(p) - v(a);
    let leg = v(b) - v(a);
    let d = leg.0 * leg.0 + leg.2 * leg.2;
    if d < 0.000_001 {
        return u.length();
    }
    let t = ((u.0 * leg.0 + u.2 * leg.2) / d).clamp(0., 1.);
    (u - leg * t).length()
}
