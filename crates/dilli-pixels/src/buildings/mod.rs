//! The near corner of a building sits at the foot of its 96×96 frame.
//! The front elevation runs down and right; the shaded return runs up
//! and right. Project small local elevations, then layer projecting objects
//! (sun shades, balconies, rooftop tanks, crates) in screen coordinates.

use crate::canvas::Canvas;
use crate::palette::Color::{self, *};

mod home;
mod market;
mod metro;
mod shop;

pub(crate) use home::home;
pub(crate) use market::market;
pub(crate) use metro::metro;
pub(crate) use shop::shop;

/// An isometric cuboid. The origin is the left corner of the top face.
/// Both horizontal lengths are measured in projected pixels.
fn block(
    c: &mut Canvas,
    (x, y): (i32, i32),
    w: i32,
    d: i32,
    h: i32,
    [top, front, side]: [Color; 3],
) {
    let (u, v) = (x + w, y + w / 2);
    let (r, s) = (u + d, v - d / 2);
    c.poly(&[(x, y), (u, v), (u, v + h), (x, y + h)], front);
    c.poly(&[(u, v), (r, s), (r, s + h), (u, v + h)], side);
    c.poly(&[(x, y), (x + d, y - d / 2), (r, s), (u, v)], top);
}

fn footprint(c: &mut Canvas) {
    c.poly(&[(1, 67), (38, 49), (94, 76), (56, 95)], Shadow);
}

fn brickwork(c: &mut Canvas, (x, y): (i32, i32), w: i32, h: i32, shade: bool) {
    let [mortar, red, dark, light] = if shade {
        [Umber, Bark, Coffee, Clay]
    } else {
        [Khaki, Clay, Bark, Terra]
    };
    c.rect(x, y, x + w - 1, y + h - 1, mortar);
    for j in (0..h).step_by(3) {
        let mut i = -(j % 6);
        while i < w {
            let tone = match (i * 7 + j * 11).rem_euclid(13) {
                0 | 1 => dark,
                2..=4 => light,
                _ => red,
            };
            c.rect(
                x + i.max(0),
                y + j,
                x + (i + 4).min(w - 1),
                y + (j + 1).min(h - 1),
                tone,
            );
            i += 6;
        }
    }
}

fn grille(c: &mut Canvas, (x, y): (i32, i32), w: i32, h: i32, light: bool) {
    let (u, v) = (x + w - 1, y + h - 1);
    c.rect(x - 1, y, u + 1, v + 1, Umber);
    c.rect(x, y, u, v, Night);
    c.rect(
        x + 1,
        y + 1,
        u - 1,
        v - 1,
        if light { Bronze } else { Ocean },
    );
    c.rect(x + 1, y + 3, u - 1, v - 2, if light { Mango } else { Sky });
    for i in ((x + 2)..u).step_by(3) {
        c.line((i, y + 1), (i, v - 1), Night);
    }
    c.line((x, y + h / 2), (u, y + h / 2), Night);
    c.line((x - 1, v + 1), (u + 1, v + 1), Sand);
    c.rect(x - 2, y - 2, u + 2, y - 1, Coffee);
    c.line((x - 2, y - 2), (u + 2, y - 2), Oat);
}

fn ac(c: &mut Canvas, x: i32, y: i32) {
    c.rect(x + 1, y + 1, x + 10, y + 7, Coffee);
    c.rect(x, y, x + 9, y + 5, Silver);
    c.line((x, y), (x + 9, y), Milk);
    c.rect(x + 1, y + 1, x + 5, y + 4, Smoke);
    c.rect(x + 2, y + 2, x + 4, y + 3, Ash);
    c.rect(x + 7, y + 1, x + 8, y + 3, Slate);
    c.put(x + 8, y + 4, Red);
}

fn tank(c: &mut Canvas, x: i32, y: i32) {
    c.oval(x - 1, y + 12, x + 18, y + 17, Umber);
    c.oval(x, y + 10, x + 15, y + 15, Ink);
    c.rect(x, y + 3, x + 15, y + 12, Ink);
    c.rect(x + 1, y + 3, x + 10, y + 13, Night);
    c.rect(x + 2, y + 3, x + 4, y + 13, Smoke);
    for dy in [6, 10] {
        c.trace(
            &[
                (x, y + dy - 1),
                (x + 4, y + dy),
                (x + 11, y + dy),
                (x + 15, y + dy - 1),
            ],
            Ink,
        );
        c.line((x + 2, y + dy - 1), (x + 5, y + dy - 1), Slate);
    }
    c.oval(x, y + 1, x + 15, y + 5, Smoke);
    c.line((x + 3, y + 2), (x + 11, y + 2), Slate);
    c.oval(x + 4, y, x + 11, y + 3, Ink);
    c.line((x + 5, y), (x + 10, y), Ash);
    c.line((x + 1, y + 3), (x + 1, y + 4), Ash);
}

fn pot(c: &mut Canvas, x: i32, y: i32) {
    c.rect(x - 2, y - 3, x + 2, y, Bark);
    c.rect(x - 2, y - 3, x, y - 1, Terra);
    c.line((x - 3, y - 3), (x + 3, y - 3), Peach);
    c.trace(&[(x - 3, y - 6), (x, y - 4), (x + 3, y - 7)], Pine);
    c.line((x, y - 4), (x, y - 9), Leaf);
    c.line((x - 3, y - 7), (x - 1, y - 6), Lime);
    c.line((x + 1, y - 6), (x + 3, y - 8), Moss);
    c.line((x, y - 7), (x - 1, y - 9), Moss);
}

/// A 2:1 run of cloth, pitched from the high back edge to the low front.
/// Each fabric strip continues into its own hanging strip of fringe.
fn canopy(
    c: &mut Canvas,
    (x, y): (i32, i32),
    w: i32,
    reach: i32,
    drop: i32,
    stripe: i32,
    colors: [[Color; 2]; 2],
) {
    let mut i = 0;
    while i < w {
        let j = (i + stripe).min(w);
        let [top, hem] = colors[((i / stripe) % 2) as usize];
        let (u, v) = (x + i, y + i / 2);
        let (r, s) = (x + j, y + j / 2);
        c.poly(
            &[(u, v), (u + reach, v - drop), (r + reach, s - drop), (r, s)],
            top,
        );
        c.poly(&[(u, v), (r, s), (r, s + 2), (u, v + 2)], hem);
        c.line((u + 1, v + 3), (r - 1, s + 2), hem);
        i = j;
    }
    c.line(
        (x + reach, y - drop),
        (x + w + reach, y + w / 2 - drop),
        Cream,
    );
}
