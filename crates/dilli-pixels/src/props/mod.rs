use crate::canvas::Canvas;
use crate::palette::Color::{self, *};

mod chai;
mod traffic;
mod tree;

pub(crate) use chai::chai;
pub(crate) use traffic::{cycle, rickshaw};
pub(crate) use tree::tree;

pub(crate) fn lamp(c: &mut Canvas, v: usize) {
    c.oval(1, 51, 16, 55, Shadow);
    c.rect(6, 9, 9, 51, Smoke);
    c.rect(7, 8, 8, 48, Ash);
    c.line((7, 9), (7, 46), Silver);
    c.trace(&[(6, 10), (9, 5), (13, 3), (19, 3)], Smoke);
    c.trace(&[(7, 10), (10, 5), (13, 4), (19, 4)], Ash);
    c.trace(&[(8, 10), (11, 6), (14, 5), (19, 5)], Silver);
    c.line((8, 15), (15, 5), Slate);
    c.rect(5, 15, 10, 16, Slate);
    c.rect(15, 5, 21, 8, Night);
    c.line((13, 7), (22, 7), Night);
    c.line((16, 5), (20, 5), Slate);
    let bulb = if v & 1 == 0 { Chalk } else { Lemon };
    c.oval(15, 8, 21, 10, bulb);
    c.line((16, 8), (20, 8), Milk);
    c.line((17, 10), (19, 10), if v & 1 == 0 { Silver } else { Mango });
    c.rect(4, 21, 9, 28, Night);
    c.rect(4, 21, 8, 27, Slate);
    c.line((4, 21), (8, 21), Chalk);
    c.put(6, 24, Coral);
    c.trace(&[(5, 28), (5, 30), (7, 32), (8, 32)], Night);
    c.rect(6, 34, 9, 40, Oat);
    c.rect(6, 34, 9, 35, Red);
    c.line((6, 39), (8, 37), Clay);
    c.rect(5, 45, 10, 52, Smoke);
    c.rect(5, 45, 8, 51, Ash);
    c.rect(4, 51, 11, 53, Smoke);
    c.line((4, 51), (10, 51), Silver);
    if v >= 2 {
        c.flip();
    }
}
