"""Bake shared Luma Bay finish maps with Pillow and NumPy.

RGB modulates the authored paint, A holds linear roughness relative to the
material's value. Keep the mean near 0.89 for building_lod.gd. Sources are
the CC0 Poly Haven scans listed in assets/SOURCES.md. All tiles are periodic.
"""

from pathlib import Path

import numpy as np
from PIL import Image


ROOT = Path(__file__).resolve().parents[2] / "assets/surfaces"
OUT = ROOT / "finishes"
SIZE = 512


def scan(name):
    with Image.open(ROOT / f"{name}_albedo.jpg") as image:
        grey = image.convert("L").resize((SIZE, SIZE), Image.Resampling.LANCZOS)
    # Centre the scan on its body colour without baking bright outliers into paint.
    values = np.asarray(grey, dtype=float)
    low, high = np.percentile(values, [1, 99])
    return standardize(values.clip(low, high))


def standardize(field):
    return (field - field.mean()) / field.std()


def noise(rng, w, h):
    # Wrap the source before the cubic interpolation, including the filter margin.
    tile = np.pad(rng.standard_normal((h, w)), 2, mode="wrap")
    source = Image.fromarray(tile.astype("float32"))
    result = source.resize((SIZE, SIZE), Image.Resampling.BICUBIC, box=(2, 2, 2+w, 2+h))
    return standardize(np.asarray(result))


def finish(name, tone, roughness):
    grey = np.rint(227 + tone).clip(0, 255)
    alpha = np.rint(238 + roughness).clip(0, 255)
    rgba = np.stack((grey, grey, grey, alpha), axis=-1).astype("uint8")
    Image.fromarray(rgba).save(OUT / f"{name}.png", optimize=True)


def bake():
    OUT.mkdir(exist_ok=True)
    rng = np.random.default_rng(746)
    plaster = scan("plaster")
    concrete = scan("quay_concrete")
    wood = scan("dock_wood")
    brick = scan("town_brick")
    finish("stucco", plaster * 10, -plaster * 11)
    finish("concrete", concrete * 14, -concrete * 13)
    finish("timber", wood * 13, -wood * 17)
    finish("brick", brick * 17, -brick * 15)

    # Firing variations across clay returns and subtle peel in glossy stoved paint.
    clouds = noise(rng, 6, 8)
    fine = noise(rng, 170, 170)
    finish("clay", 8 * clouds + 6 * plaster, -12 * clouds - 8 * plaster)
    finish("enamel", 3 * clouds + 3 * fine, -9 * clouds - 7 * fine)

    # Wider oxide blooms and narrow rain streaks on coastal sheet metal. The
    # roughest patches coincide with the dark pits, not the clean rolled stock.
    streaks = noise(rng, 90, 6)
    bloom = noise(rng, 11, 13) + 0.6 * noise(rng, 42, 48)
    salt = np.maximum(0, bloom + 0.5 * plaster - 1.3)
    finish("zinc", 8 * bloom + 5 * streaks + 5 * fine - 24 * salt,
           -11 * bloom - 9 * streaks - 7 * plaster + 34 * salt)
    # Rolled metal has a low, continuous ripple under a fine stipple. Normals
    # are OpenGL tangent space, +Y towards the top edge of the image.
    height = 0.95 * noise(rng, 12, 4) + 0.14 * streaks + 0.045 * fine
    dx = np.roll(height, 1, axis=1) - np.roll(height, -1, axis=1)
    dy = np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)
    normal = np.stack((dx, dy, np.full_like(dx, 2)), axis=-1)
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    Image.fromarray(np.rint(127.5 * (1 + normal)).astype("uint8")).save(OUT / "rolled_normal.png")

    # Three metre-wide runs of mineral felt with a narrow, lapped edge.
    grit = scan("asphalt")
    y = np.arange(SIZE)[:, None]
    lap = np.exp(-((y * 3 / SIZE + 0.5) % 1 - 0.5) ** 2 / 0.00015)
    finish("felt", 13 * grit + 6 * clouds - 23 * lap, -11 * grit - 8 * clouds + 13 * lap)


if __name__ == "__main__":
    bake()
