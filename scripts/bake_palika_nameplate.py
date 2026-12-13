"""Optional offline lettering bake. No fonts or Python needed by the game.

Run from the repo root with Pillow + libraqm and Debian's fonts-noto-core.
The checked-in PNG is a single, opaque enamel face, not a font or an atlas.
Source and SIL OFL: crates/dilli-streets/art/wayfinding/NOTICE.txt
"""
from hashlib import sha256
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont, features

FONTS = Path("/usr/share/fonts/truetype/noto")
LATIN = "NotoSans-Bold.ttf"
HINDI = "NotoSansDevanagari-Bold.ttf"
DIGESTS = {
    LATIN: "e83493c945848ecd4a9ad0f6d19164541a0d3e23a9c952304a00a46e00272ac5",
    HINDI: "77ad688cfe1dc55185bf4edb4db3c614202c65dd23a1463ad0e23fc52bcc9a5c",
}
INK = "#fff7df"
GREEN = "#0a6556"


def lettering(draw, x, text, face, size, colour, limit):
    font = ImageFont.truetype(FONTS / face, size, layout_engine=ImageFont.Layout.RAQM)
    left, top, right, bottom = draw.textbbox((0, 0), text, font)
    if right - left > limit or bottom - top > 267:
        raise ValueError(f"Check typesetting for {text}")
    draw.text((x - (left + right) // 2, 180 - (top + bottom) // 2), text, colour, font)


def bake():
    if not features.check("raqm"):
        raise RuntimeError("libraqm is required for the Devanagari matras")
    for name, wanted in DIGESTS.items():
        if sha256((FONTS / name).read_bytes()).hexdigest() != wanted:
            raise ValueError(f"Check Noto version: {name}")
    board = Image.new("RGB", (3072, 360), GREEN)
    draw = ImageDraw.Draw(board)
    draw.rounded_rectangle((23, 23, 3048, 336), radius=24, outline=INK, width=6)
    draw.rounded_rectangle((1427, 57, 1645, 303), radius=15, fill=INK)
    lettering(draw, 735, "पालिका बाज़ार", HINDI, 200, INK, 1280)
    lettering(draw, 1536, "1", LATIN, 245, GREEN, 172)
    lettering(draw, 2337, "PALIKA BAZAR", LATIN, 172, INK, 1280)
    board.save("godot/assets/palika-bazar.png", compress_level=9)


if __name__ == "__main__":
    bake()
