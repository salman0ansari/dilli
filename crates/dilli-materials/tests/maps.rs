use dilli_materials::{Material, SizeError, Surface, generate};
use std::collections::BTreeSet;

#[test]
fn invalid_sizes_are_rejected_before_allocation() {
    for size in [0, 32, 127, 129, 1023, 1025, 4096, u32::MAX] {
        assert_eq!(
            generate(Surface::Brick, 0, size).unwrap_err(),
            SizeError(size)
        );
    }
}

#[test]
fn keys_and_metric_repeats_match_street_slots() {
    let keys: BTreeSet<_> = Surface::ALL.into_iter().map(Surface::name).collect();
    assert_eq!(
        keys,
        BTreeSet::from([
            "asphalt",
            "brick",
            "concrete",
            "grass",
            "pavers",
            "plaster",
            "sandstone",
            "shutter",
            "timber"
        ])
    );
    for surface in Surface::ALL {
        let metres = if surface == Surface::Asphalt {
            3.2
        } else {
            2.4
        };
        assert_eq!(surface.repeat_m(), [metres, metres]);
    }
}

fn assert_channels(surface: Surface, maps: &Material, size: usize) {
    assert_eq!(maps.repeat_m, surface.repeat_m());
    assert_eq!((maps.width, maps.height), (size as u32, size as u32));
    for bytes in [&maps.albedo, &maps.normal, &maps.orm] {
        assert_eq!(bytes.len(), 4 * size * size);
        assert!(bytes.as_chunks::<4>().0.iter().all(|p| p[3] == 255));
    }
    let pixels = |data: &[u8]| data.len() / 4;
    let range = |data: &[u8], channel: usize| {
        let values = data.iter().skip(channel).step_by(4);
        values.clone().max().unwrap() - values.min().unwrap()
    };
    assert!(range(&maps.albedo, 0) > 19, "{surface:?}: flat albedo");
    assert!(range(&maps.orm, 1) > 15, "{surface:?}: constant roughness");
    let mut slopes = 0;
    for [r, g, b, _] in maps.normal.as_chunks::<4>().0 {
        let [x, y, z] = [r, g, b].map(|s| f32::from(*s) / 127.5 - 1.);
        let length = (x * x + y * y + z * z).sqrt();
        assert!(
            (length - 1.).abs() < 0.008 && z > 0.,
            "{surface:?}: bad tangent normal"
        );
        slopes += usize::from(x.abs().max(y.abs()) > 0.01);
    }
    assert!(
        slopes > pixels(&maps.normal) / 100,
        "{surface:?}: flat normal map"
    );
    let mut exposed = 0;
    for [ao, roughness, metal, _] in maps.orm.as_chunks::<4>().0 {
        assert!(*ao > 55 && *roughness > 45, "{surface:?}: implausible ORM");
        exposed += usize::from(*metal > 20);
    }
    if surface == Surface::Shutter {
        assert!((1..pixels(&maps.orm) / 4).contains(&exposed));
    } else {
        assert_eq!(exposed, 0, "{surface:?} must be a dielectric");
    }
}

#[test]
fn every_surface_is_reproducible_varied_and_regular() {
    for surface in Surface::ALL {
        let first = generate(surface, u32::MAX, 128).unwrap();
        let again = generate(surface, u32::MAX, 128).unwrap();
        let alternate = generate(surface, 0, 128).unwrap();
        assert!(first == again, "{surface:?} is not deterministic");
        assert!(first.albedo != alternate.albedo);
        assert!(first.normal != alternate.normal);
        assert!(first.orm != alternate.orm);
        assert_channels(surface, &first, 128);
        assert_channels(surface, &alternate, 128);
    }
}

#[test]
fn plaster_seed_preserves_the_white_arcade_and_three_lane_paints() {
    let mut means = Vec::new();
    for seed in 0..4 {
        let m = generate(Surface::Plaster, seed, 128).unwrap();
        let mut sum = [0_u32; 3];
        for rgba in m.albedo.as_chunks::<4>().0 {
            for i in 0..3 {
                sum[i] += u32::from(rgba[i]);
            }
        }
        means.push(sum.map(|v| v / (128 * 128)));
    }
    assert!(means[0][0] > means[0][2] + 45); // cream
    assert!(means[1][1] > means[1][0]); // faded sage
    assert!(means[2][0] > means[2][1] + 35); // ochre
    assert!(means[3].iter().all(|v| *v > 197)); // maintained white
}

#[test]
#[ignore = "runs the full scene bake at both production resolutions"]
fn production_resolution_maps_remain_physical() {
    for size in [512, 1024] {
        for surface in Surface::ALL {
            let m = generate(surface, 3, size).unwrap();
            assert_channels(surface, &m, size as usize);
        }
    }
}
