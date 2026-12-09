"""Bake the seamless 72 cm turf detail tile. R: leaf value, G: straw, BA: normal XZ."""
from itertools import product
from math import cos, sin, tau
from pathlib import Path
from random import Random

from PIL import Image, ImageDraw


SIZE = 1024
PERIOD_M = .72
HI_RES = SIZE * 2
PIXELS_PER_M = HI_RES / PERIOD_M
OUTPUT = Path(__file__).resolve().parents[2] / "assets/surfaces/courtyard_turf_blades.png"


def unorm(value):
    return round(255 * min(1., max(0., value)))


def offsets(coord):
    if coord < .10:
        return (0, HI_RES)
    if coord > PERIOD_M - .10:
        return (0, -HI_RES)
    return (0,)


def blade(draw, rng, root, heading, length, width, value, straw, copies):
    along = (cos(heading), sin(heading))
    across = (-along[1], along[0])
    bend = length * rng.uniform(-.48, .48)
    tip = rng.uniform(.32, .62) if rng.random() < .52 else .05
    fold = rng.uniform(.23, .63)
    lean = rng.uniform(-.25, .05)
    sections = []
    for t, breadth in [(0., .24), (.19, .9), (.46, 1.), (.70, .83), (.87, .64), (1., tip)]:
        center = tuple((root[k] + t * length * along[k] + t * t * bend * across[k])
                       * PIXELS_PER_M for k in range(2))
        radius = width * .5 * breadth * PIXELS_PER_M
        left = tuple(center[k] - radius * across[k] for k in range(2))
        right = tuple(center[k] + radius * across[k] for k in range(2))
        sections.append((left, center, right))

    for i, (start, end) in enumerate(zip(sections, sections[1:])):
        t = (i + .5) / (len(sections) - 1)
        tone = unorm(value + .46 * t)
        chaff = unorm(straw + max(0., t - .5) * .66)
        for half, sign in ((0, -1), (1, 1)):
            tilt = tuple(across[k] * sign * fold + along[k] * (lean + .19 * t) for k in range(2))
            colour = (tone, chaff, unorm(.5 + .5 * tilt[0]), unorm(.5 + .5 * tilt[1]))
            quad = (start[half], start[half + 1], end[half + 1], end[half])
            for dx, dy in copies:
                draw.polygon([(x + dx, y + dy) for x, y in quad], fill=colour)


def bake():
    rng = Random(19776)
    tile = Image.new("RGBA", (HI_RES, HI_RES), (42, 43, 128, 128))
    draw = ImageDraw.Draw(tile)
    # Short shaded leaves below loose fans of longer, partly clipped leaves.
    for tufts, length_scale, canopy_value in [(860, .73, .19), (820, 1., .31)]:
        for _ in range(tufts):
            x, y = rng.random() * PERIOD_M, rng.random() * PERIOD_M
            copies = list(product(offsets(x), offsets(y)))
            lay = .9 * sin(tau * x / PERIOD_M) + .64 * cos(tau * y / PERIOD_M)
            heading = lay + rng.gauss(0., 1.25)
            tone = canopy_value + rng.uniform(-.10, .10)
            tuft_straw = rng.uniform(.38, .68) if rng.random() < .11 else rng.uniform(.02, .24)
            for _ in range(rng.randint(6, 11)):
                root = (x + rng.uniform(-.002, .002), y + rng.uniform(-.002, .002))
                blade(draw, rng, root, heading + rng.gauss(0., 1.07),
                      rng.triangular(.015, .062, .038) * length_scale, rng.uniform(.0024, .0056),
                      tone + rng.uniform(-.07, .08), tuft_straw + rng.uniform(-.07, .1), copies)
    # All four channels carry independent data; resize without premultiplying by normal Z.
    channels = [band.resize((SIZE, SIZE), Image.Resampling.LANCZOS) for band in tile.split()]
    Image.merge("RGBA", channels).save(OUTPUT, compress_level=9)


if __name__ == "__main__":
    bake()
