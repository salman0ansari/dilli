use dilli_pixels::{Sprite, SpriteKind, SpriteKind::*, sprite};

const KINDS: [SpriteKind; 13] = [
    Home,
    Shop,
    Market,
    Metro,
    ChaiStall,
    Cycle,
    ERickshaw,
    Tree,
    StreetLight,
    Player,
    Ground,
    Path,
    Road,
];

fn pixels(s: &Sprite) -> &[[u8; 4]] {
    let (px, tail) = s.rgba.as_chunks::<4>();
    assert!(tail.is_empty());
    px
}

#[test]
fn every_variant_is_a_bounded_nonempty_rgba_image() {
    for kind in KINDS {
        let count = if kind == Player { 64 } else { 4 };
        for v in 0..count {
            let s = sprite(kind, v);
            let (w, h) = (usize::from(s.width), usize::from(s.height));
            assert_eq!((s.width, s.height), kind.size());
            assert_eq!(s.rgba.len(), w * h * 4);
            assert!(s.rgba.len() <= 96 * 96 * 4);
            let px = pixels(&s);
            let opaque = px.iter().filter(|p| p[3] == 255).count();
            assert!(opaque > w * h / 10, "{kind:?} {v}: barely visible");
            if matches!(kind, Ground | Path | Road) {
                assert_eq!(opaque, w * h);
            } else {
                assert_eq!(px[0], [0; 4]);
                assert_eq!(px[w - 1], [0; 4]);
                assert!(
                    px.iter().any(|p| (1..255).contains(&p[3])),
                    "missing contact shadow"
                );
                assert!(
                    px[..w * (h / 4)].iter().any(|p| p[3] == 255),
                    "{kind:?}: top missing"
                );
                assert!(
                    px[w * (h - 4)..].iter().any(|p| p[3] == 255),
                    "{kind:?}: floating"
                );
                assert!(px.iter().all(|p| p[3] != 0 || *p == [0; 4]));
            }
        }
    }
}

#[test]
fn synthesis_is_repeatable_and_wraps_even_at_extreme_inputs() {
    for kind in KINDS {
        let period = if kind == Player { 64 } else { 4 };
        for v in 0..period {
            let original = sprite(kind, v);
            assert!(original == sprite(kind, v));
            assert!(original == sprite(kind, v + period));
        }
        assert!(sprite(kind, u32::MAX) == sprite(kind, period - 1));
    }
}

#[test]
fn marked_variations_are_not_duplicates() {
    for kind in KINDS {
        let stride = if kind == Player { 16 } else { 1 };
        let variants = [0, 1, 2, 3].map(|i| sprite(kind, i * stride));
        for (i, variant) in variants.iter().enumerate() {
            assert!(
                !variants[..i].contains(variant),
                "{kind:?}: duplicated variant {i}"
            );
        }
    }
}

#[test]
fn actor_gait_and_orientation_survive_at_native_size() {
    for outfit in [0, 16, 32, 48] {
        for facing in [0, 4, 8, 12] {
            let id = outfit + facing;
            let pose = sprite(Player, id);
            let a = sprite(Player, id + 1);
            let b = sprite(Player, id + 3);
            assert!(a != b && pose != a && pose != b);
        }
        for frame in 0..4 {
            let west = sprite(Player, outfit + 4 + frame);
            let east = sprite(Player, outfit + 8 + frame);
            for (i, p) in pixels(&west).iter().enumerate() {
                assert_eq!(p, &pixels(&east)[i ^ 15]);
            }
        }
    }
}

#[test]
fn adjacent_tile_variants_have_identical_edge_treatment() {
    for kind in [Ground, Path, Road] {
        let first = sprite(kind, 0);
        for v in 1..4 {
            let other = sprite(kind, v);
            for (i, p) in pixels(&first).iter().enumerate() {
                if matches!(i % 16, 0 | 15) || matches!(i / 16, 0 | 15) {
                    assert_eq!(p, &pixels(&other)[i], "{kind:?} {v}: unstable edge");
                }
            }
        }
    }
}

#[test]
fn landmarks_have_distinct_silhouettes_without_relying_on_color() {
    let buildings = [Home, Shop, Market, Metro].map(|kind| sprite(kind, 0));
    for (i, a) in buildings.iter().enumerate() {
        for b in &buildings[..i] {
            let changed = pixels(a)
                .iter()
                .zip(pixels(b))
                .filter(|(p, q)| (p[3] == 255) != (q[3] == 255))
                .count();
            assert!(changed > 100, "only {changed} silhouette pixels changed");
        }
    }
}
