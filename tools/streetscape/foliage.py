"""Tile the project's original coastal sprig atlas for the dense interior of a clipped hedge."""
from functools import lru_cache
from io import BytesIO
from pathlib import Path
from random import Random

from PIL import Image, ImageChops, ImageFilter, ImageOps


@lru_cache(maxsize=1)
def _tufts():
    source = Path(__file__).resolve().parents[2] / "assets/landscape/shore_pine_spray.png"
    with Image.open(source) as image:
        sprig = image.convert("RGBA").crop((90, 8, 368, 315))
    levels = ImageOps.autocontrast(sprig.convert("L"), mask=sprig.getchannel("A"))
    rng = Random(1073)
    span = 512
    tile = Image.new("L", (span, span), 97)
    for layer in range(3):
        pitch = (37, 45, 54)[layer]
        sprig_ink = ImageOps.colorize(levels, (55 + layer * 9,) * 3, (196 + 15 * layer,) * 3)
        sprig_ink.putalpha(sprig.getchannel("A"))
        for y in range(0, span, pitch):
            for x in range(0, span, pitch):
                length = rng.randrange(67, 117)
                ink = sprig_ink.resize((length, int(length * .88)), Image.Resampling.LANCZOS)
                ink = ink.rotate(rng.uniform(-74, 74), Image.Resampling.BICUBIC, expand=True)
                ink_l, alpha = ink.convert("L"), ink.getchannel("A")
                at_x = x + rng.randrange(-18, 19) - ink.width // 2
                at_y = y + rng.randrange(-18, 19) - ink.height // 2
                for dy in (-span, 0, span):
                    for dx in (-span, 0, span):
                        tile.paste(ink_l, (at_x + dx, at_y + dy), alpha)
    return tile


def cypress_tile(normal):
    tile = _tufts()
    if normal:
        height = tile.filter(ImageFilter.GaussianBlur(1.05))
        dx = ImageChops.subtract(ImageChops.offset(height, 1, 0), ImageChops.offset(height, -1, 0), .8, 128)
        dy = ImageChops.subtract(ImageChops.offset(height, 0, -1), ImageChops.offset(height, 0, 1), .8, 128)
        image = Image.merge("RGB", (dx, dy, Image.new("L", tile.size, 249)))
    else:
        image = tile.convert("RGB")
    data = BytesIO()
    image.save(data, format="JPEG", quality=91, subsampling=0)
    return data.getvalue()
