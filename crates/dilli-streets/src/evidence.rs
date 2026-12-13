//! Reference-checked, park-facing runs in the supplied Connaught Place
//! excerpt only. Both plans confirm the block sequence, not exact columns.
//! The survey of eligible outer vertices is recorded in fitted-frontages.md.
//! Do not guess a street profile merely from the radius or a nearby landmark.
use crate::Point;

pub(super) const SOURCES: [&str; 2] = [
    "https://duac.org.in/Upload/City%20Level%20Studies/Transport%20studies/653965875707532.pdf#page=31",
    "https://www.ndmc.gov.in/public_notice/Combine%20Drawing_Parking11032017.pdf#page=82",
];

/// A compact change detector, not a signature for data authentication.
/// Hash cleaned exterior vertices in order, rounded to source centimetres.
/// Updated/simplified/reversed rings must be rechecked before dressing.
pub(super) fn shape_id(outer: &[Point]) -> u64 {
    outer.iter().flatten().fold(0xcbf2_9ce4_8422_2325, |h, v| {
        let scaled = (v * 100.).round() as i32;
        (h ^ u64::from(scaled as u32)).wrapping_mul(0x100_0000_01b3)
    })
}

pub(super) fn verified_runs(id: &str, outer: &[Point]) -> Vec<Vec<usize>> {
    let (checked, runs): (u64, &[(usize, usize)]) = match id {
        "relation/17233578" => (0xe07a35fa9fe262f1, &[(1, 7)]),
        "relation/15671354" => (0x9065e233cc718270, &[(2, 10)]),
        "relation/16792966" => (0x87bcdfb4cea4651f, &[(7, 9), (10, 11), (12, 16)]),
        "way/1412503965" => (0xdf4532640bba7693, &[(0, 1), (2, 4)]),
        "way/1412503961" => (0x570944861bf14be7, &[(2, 3)]),
        "relation/19324580" => (
            0xf6db7fe74b3e23e3,
            &[(12, 13), (15, 17), (18, 19), (21, 23)],
        ),
        "way/1412503966" => (0x2d62fdbfe22c2119, &[(2, 3)]),
        "way/1412503969" => (0x837fa9dfb10bce95, &[(2, 3)]),
        "way/1412503962" => (0x9428640f9d38dd2e, &[(14, 16)]),
        _ => return vec![],
    };
    if shape_id(outer) != checked || runs.iter().any(|&(_, end)| end >= outer.len()) {
        return vec![];
    }
    runs.iter().map(|&(a, b)| (a..=b).collect()).collect()
}
