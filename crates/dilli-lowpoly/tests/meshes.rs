use dilli_lowpoly::{Kind, Kind::*, Mesh, mesh};
use std::collections::BTreeSet;

const KINDS: [Kind; 12] = [
    Home,
    Shop,
    Market,
    Metro,
    PrintShop,
    Workshop,
    ChaiStall,
    Tree,
    StreetLight,
    Player,
    Cycle,
    ERickshaw,
];

fn variants(kind: Kind) -> u32 {
    if kind == Player { 16 } else { 4 }
}

fn squared_area([a, b, c]: [[f32; 3]; 3]) -> f32 {
    let u = [b[0] - a[0], b[1] - a[1], b[2] - a[2]];
    let v = [c[0] - a[0], c[1] - a[1], c[2] - a[2]];
    let normal = [
        u[1] * v[2] - u[2] * v[1],
        u[2] * v[0] - u[0] * v[2],
        u[0] * v[1] - u[1] * v[0],
    ];
    normal.iter().map(|x| x * x).sum::<f32>() / 4.
}

#[test]
fn every_mesh_fits_one_draw_and_has_valid_flat_shaded_triangles() {
    for kind in KINDS {
        for v in 0..variants(kind) {
            let Mesh { vertices, indices } = mesh(kind, v);
            // The default renderer clamps geometry at these thresholds.
            assert!((3..10_000).contains(&vertices.len()));
            assert!(
                (3..5_000).contains(&indices.len()),
                "{kind:?}: {} indices",
                indices.len()
            );
            let mut used = vec![false; vertices.len()];
            let (triangles, remainder) = indices.as_chunks::<3>();
            assert!(remainder.is_empty());
            for triangle in triangles {
                let tri = triangle.map(|i| {
                    let index = usize::from(i);
                    used[index] = true;
                    vertices[index]
                });
                assert!(
                    tri.iter()
                        .all(|p| p.color == tri[0].color && p.color[3] == 255)
                );
                assert!(
                    squared_area(tri.map(|p| p.position)) > 1.0e-17,
                    "degenerate triangle in {kind:?} variant {v}: {tri:?}"
                );
            }
            assert!(used.into_iter().all(|p| p));
            let palette: BTreeSet<_> = vertices.iter().map(|p| p.color).collect();
            assert!(palette.len() >= 6, "{kind:?}: insufficient contrast");
        }
    }
}

#[test]
fn pavement_anchors_and_physical_extents_are_stable() {
    for kind in KINDS {
        let (limit, min_height, max_height) = match kind {
            Home | Shop | Metro | Market | Workshop | PrintShop => (0.49, 0.5, 1.0),
            ChaiStall => (0.24, 0.27, 0.4),
            Tree => (0.245, 0.5, 0.95),
            StreetLight => (0.2, 0.5, 0.8),
            Cycle => (0.15, 0.10, 0.20),
            ERickshaw => (0.23, 0.19, 0.35),
            Player => (0.06, 0.21, 0.24),
        };
        for v in 0..variants(kind) {
            let m = mesh(kind, v);
            let mut height = 0.0_f32;
            let mut grounded = false;
            for p in &m.vertices {
                let [x, y, z] = p.position;
                assert!(p.position.into_iter().all(f32::is_finite));
                assert!(
                    x.abs() <= limit && z.abs() <= limit,
                    "{kind:?}: {:?}",
                    p.position
                );
                assert!(y >= 0., "{kind:?} below ground");
                grounded |= y == 0.;
                height = height.max(y);
                if kind == Player && y <= 0.014 {
                    // One lot is eight metres, the avatar's collision radius is 36 cm.
                    assert!(x.hypot(z) * 8. <= 0.36);
                }
            }
            assert!(grounded, "{kind:?}: floating");
            assert!(
                (min_height..max_height).contains(&height),
                "{kind:?}: {height}"
            );
        }
    }
}

#[test]
fn all_seeds_are_reproducible_and_extreme_variants_wrap() {
    for kind in KINDS {
        let period = variants(kind);
        for v in 0..period {
            let original = mesh(kind, v);
            assert!(original == mesh(kind, v));
            assert!(original == mesh(kind, v + period));
        }
        assert!(mesh(kind, period - 1) == mesh(kind, u32::MAX));
        let variants = [0, 1, 2, 3].map(|v| mesh(kind, if kind == Player { v * 4 } else { v }));
        for (i, m) in variants.iter().enumerate() {
            assert!(
                !variants[..i].contains(m),
                "{kind:?}: duplicate palette variant"
            );
        }
    }
}

#[test]
fn each_district_landmark_has_unique_geometry_not_just_a_recolor() {
    let shapes = [Home, Shop, Market, Metro, PrintShop, Workshop].map(|kind| {
        mesh(kind, 0)
            .vertices
            .into_iter()
            .map(|p| p.position)
            .collect::<Vec<_>>()
    });
    for (i, shape) in shapes.iter().enumerate() {
        assert!(!shapes[..i].contains(shape));
    }
}

#[test]
fn player_walk_cycles_move_the_limbs_without_changing_the_mesh_budget() {
    for outfit in 0..4 {
        let [rest, left, center, right] =
            [0, 1, 2, 3].map(|frame| mesh(Player, outfit * 4 + frame));
        assert!(rest == center && rest != left && left != right);
        for moving in [left, right] {
            assert_eq!(rest.vertices.len(), moving.vertices.len());
            assert_eq!(rest.indices, moving.indices);
        }
    }
}
