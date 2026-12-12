//! A 16-pixel-wide hand-drawn actor. Layer poses to keep the bag on the
//! same shoulder through the walk cycle; mirror only the complete side view.

use crate::canvas::Canvas;
use crate::palette::Color::{self, *};

type Row = &'static [u8; 16];

const FRONT: &[Row] = &[
    b"......OOOO......",
    b"....OO++##OO....",
    b"...O+######O....",
    b"...O##OOO###O...",
    b"...O#bpppOO#O...",
    b"...ObpOppOpsO...",
    b"...ObpOppOpsO...",
    b"....ObpsssbO....",
    b".....OOssOO.....",
    b"....OhhbbjgO....",
    b"...OhhjjgtjdO...",
    b"..OhhjjgtjdddO..",
    b"..OhjjgtjjdddO..",
    b"..ObsattjjdbsO..",
    b"...OOtgtaadOO...",
    b"....OaaadddO....",
];

const BACK: &[Row] = &[
    b"......OOOO......",
    b"....OO++##OO....",
    b"....O######+O...",
    b"...O########O...",
    b"...O########O...",
    b"...Ob######bO...",
    b"...Ob#####ObO...",
    b"....OO####OO....",
    b".....ObbbbO.....",
    b"....OgdhhhhO....",
    b"...OdtgjjjhhO...",
    b"..OddjtgjjjhhO..",
    b"..OddjjtgjjhhO..",
    b"..OsbdjjtgtssO..",
    b"...OOdddattOO...",
    b"....OdddaaaO....",
];

const SIDE: &[Row] = &[
    b"......OOOOO.....",
    b"....OO++###OO...",
    b"....O######+O...",
    b"...O#######OO...",
    b"...O#####bppO...",
    b"...O###bspOpO...",
    b"....O##bspOppO..",
    b"....O##bppssO...",
    b".....ObbbsOO....",
    b"....OhhhhdgO....",
    b"....OhjjjjgtO...",
    b"...OddjjjjdtO...",
    b"...OaddhjjdaO...",
    b"...OtadhhjdO....",
    b"...OgabpssdO....",
    b"....OaObbdO.....",
];

const SWING_FORWARD: &[Row] = &[
    b"...OddjhhjdtO...",
    b"...OadjhhjjtO...",
    b"...OtadjhhjpsO..",
    b"...OgatdjhhsbO..",
    b"....OaadddOOO...",
];

const SWING_BACK: &[Row] = &[
    b"...OdhhjjjdtO...",
    b"..OhhhjjjjdaO...",
    b".OpshhdtjjdO....",
    b".ObbaattjddO....",
    b"..OOOaadddO.....",
];

const STAND: &[Row] = &[
    b"....OnffnnnO....",
    b"....OfnnnnnO....",
    b"....OfnOOnnO....",
    b"....OnnOOnnO....",
    b"...OOaaOOaaOO...",
    b"...OeeelOleeO...",
    b"...OOOOOOOOOO...",
];

const STEP: &[Row] = &[
    b"....OnffnnnO....",
    b"....OfnnOfnO....",
    b"....OfnOOnaO....",
    b"...OOfnOOlelO...",
    b"...OnaaOOOOOO...",
    b"...OeeelO.......",
    b"...OOOOOO.......",
];

const SIDE_STAND: &[Row] = &[
    b".....OfnnnO.....",
    b".....OfnnnO.....",
    b".....OfnnnO.....",
    b".....OfnnnO.....",
    b".....OaanaOO....",
    b".....OeeeleO....",
    b".....OOOOOOO....",
];

const SIDE_STEP: &[Row] = &[
    b"....OnfffnnO....",
    b"...OOfnnOnnO....",
    b"..OlnfnOOnnnO...",
    b"..OeaOO..OnnO...",
    b"...OO....OaaOO..",
    b".........OeeeO..",
    b".........OOOOO..",
];

const SIDE_REACH: &[Row] = &[
    b"....OnnffnnO....",
    b"...OOnnnOfnO....",
    b"..OlnnnOOffnO...",
    b"..OeaOO..OffO...",
    b"...OO....OaaOO..",
    b".........OeeeO..",
    b".........OOOOO..",
];

fn layer(c: &mut Canvas, y: i32, rows: &[Row], coat: [Color; 3], mirror: bool) {
    for (v, row) in rows.iter().enumerate() {
        for (u, glyph) in row.iter().enumerate() {
            let color = match glyph {
                b'.' => continue,
                b'O' => Ink,
                b'#' => Night,
                b'+' => Smoke,
                b'b' => Bark,
                b's' => Terra,
                b'p' => Peach,
                b'd' => coat[0],
                b'j' => coat[1],
                b'h' => coat[2],
                b'a' => Coffee,
                b't' => Saffron,
                b'g' => Lemon,
                b'n' => Navy,
                b'f' => Denim,
                b'e' => Milk,
                b'l' => Silver,
                _ => unreachable!("unknown actor swatch"),
            };
            let x = if mirror { 15 - u } else { u };
            c.put(x as i32, y + v as i32, color);
        }
    }
}

pub(crate) fn draw(c: &mut Canvas, variant: u32) {
    let coat = [
        [Teal, Jade, Mint],
        [Brick, Red, Coral],
        [Bronze, Saffron, Mango],
        [Ocean, Denim, Sky],
    ][((variant >> 4) & 3) as usize];
    let direction = (variant >> 2) & 3;
    let frame = variant & 3;
    let walking = frame & 1 != 0;
    c.oval(2, 21, 13, 23, Shadow);
    let head = [FRONT, SIDE, SIDE, BACK][direction as usize];
    let legs = match (direction, frame) {
        (1 | 2, 1) => SIDE_STEP,
        (1 | 2, 3) => SIDE_REACH,
        (1 | 2, _) => SIDE_STAND,
        (_, 1 | 3) => STEP,
        _ => STAND,
    };
    let bob = i32::from(!walking);
    layer(
        c,
        16,
        legs,
        coat,
        frame == 3 && (direction == 0 || direction == 3),
    );
    if walking && (direction == 1 || direction == 2) {
        layer(c, 0, &head[..11], coat, false);
        layer(
            c,
            11,
            if frame == 1 {
                SWING_FORWARD
            } else {
                SWING_BACK
            },
            coat,
            false,
        );
    } else {
        layer(c, bob, head, coat, false);
    }
    if direction == 1 {
        c.flip();
    }
}
