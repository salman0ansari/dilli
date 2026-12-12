//! One byte per pixel while drawing. Color groups run from shade to sunlight.

macro_rules! palette {
    ($($name:ident = $rgba:literal,)+) => {
        #[derive(Clone, Copy, Debug, Eq, PartialEq)]
        #[repr(u8)]
        pub(crate) enum Color { $($name,)+ }

        impl Color {
            pub(crate) fn rgba(self) -> [u8; 4] {
                const SWATCHES: &[[u8; 4]] = &[$(u32::to_be_bytes($rgba),)+];
                SWATCHES[self as usize]
            }
        }
    }
}

palette! {
    Clear = 0x00000000,
    Shadow = 0x29223860,

    Ink = 0x211f32ff,
    Night = 0x303046ff,
    Plum = 0x483549ff,
    Smoke = 0x4b4a60ff,
    Slate = 0x65657aff,
    Ash = 0x918c95ff,
    Silver = 0xb9b2adff,
    Chalk = 0xe1d8beff,
    Milk = 0xfff3d5ff,

    Coffee = 0x543137ff,
    Bark = 0x814836ff,
    Clay = 0xa95b40ff,
    Terra = 0xcf7750ff,
    Peach = 0xe89a65ff,
    Umber = 0x77504bff,
    Khaki = 0x9c755dff,
    Sand = 0xc69b75ff,
    Oat = 0xe4c493ff,
    Cream = 0xffe4acff,

    Wine = 0x712c43ff,
    Brick = 0xa3393eff,
    Red = 0xd64d3eff,
    Coral = 0xf47346ff,
    Rose = 0xec9480ff,
    Bronze = 0xa6692cff,
    Saffron = 0xe48c2bff,
    Mango = 0xffbc39ff,
    Lemon = 0xffe57bff,

    Fir = 0x213c40ff,
    Pine = 0x305442ff,
    Leaf = 0x4b7342ff,
    Moss = 0x789642ff,
    Lime = 0xa8ba4fff,
    Pear = 0xd4d76bff,

    Teal = 0x1b484eff,
    Peacock = 0x206c6aff,
    Jade = 0x329484ff,
    Mint = 0x77c19fff,
    Foam = 0xb7e1bbff,

    Navy = 0x223952ff,
    Ocean = 0x315775ff,
    Denim = 0x427fa3ff,
    Sky = 0x77b4c2ff,
    Ice = 0xb9d8d5ff,

    Earth = 0xcbaa86ff,
    Gravel = 0xb89a7aff,
    Dust = 0xdab892ff,
    Paver = 0xc29378ff,
    Grout = 0xa7816fff,
    Tile = 0xd2a183ff,
    Tar = 0x6d6873ff,
    Patch = 0x625e6dff,
    Fleck = 0x817881ff,
}
