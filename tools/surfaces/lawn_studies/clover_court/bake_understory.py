"""Bake the original seamless lower layer of the clover court, 1.46 m per tile."""

from pathlib import Path

import numpy as np
from PIL import Image


SIZE = 1024
METRES = 1.46
OUTPUT = Path(__file__).with_name("understory.png")


def bake():
    rng = np.random.default_rng(97037)
    cover = np.zeros((SIZE, SIZE, 4), dtype=np.float32)
    cover[:, :, 0] = 0.41
    depth = np.zeros((SIZE, SIZE), dtype=np.float32)
    px = SIZE / METRES
    for _ in range(round(315 * METRES**2)):
        center = rng.uniform(0, SIZE, 2)
        turn = rng.uniform(0, 2 * np.pi)
        scale = rng.uniform(0.65, 1.24)
        tone = rng.uniform(0.22, 0.77)
        rise = rng.uniform(0.06, 0.89)
        pale = rng.uniform(0.07, 0.58)
        for index in range(3):
            angle = turn + index * 2 * np.pi / 3 + rng.uniform(-0.15, 0.15)
            along = np.array([np.cos(angle), np.sin(angle)])
            across = np.array([-along[1], along[0]])
            origin = center + along * (px * rng.uniform(0.0015, 0.0045))
            length = rng.uniform(0.018, 0.033) * scale * px
            width = length * rng.uniform(0.32, 0.47)
            reach = int(np.ceil(length + width + 3))
            x = np.arange(int(origin[0]) - reach, int(origin[0]) + reach + 1)
            y = np.arange(int(origin[1]) - reach, int(origin[1]) + reach + 1)
            dx, dy = np.meshgrid(x - origin[0], y - origin[1])
            t = (dx * along[0] + dy * along[1]) / length
            side = (dx * across[0] + dy * across[1]) / width

            # Rounded, wide shoulders and an indentation at the tip of each leaflet.
            lobe = np.interp(t, [0.0, 0.19, 0.46, 0.70, 0.87, 0.96, 1.0],
                             [0.0, 0.48, 0.89, 1.0, 0.88, 0.60, 0.0])
            lobe *= 1.0 + 0.10 * np.sin(t * 3.1 + turn) * np.sign(side)
            tip = 1.0 - 0.038 * np.exp(-18.0 * side**2)
            distance = np.minimum.reduce(((lobe - np.abs(side)) * width, t * length,
                                          (tip - t) * length))
            alpha = np.clip(distance + 0.52, 0.0, 1.0)
            if not np.any(alpha):
                continue
            bend = np.clip(side / np.maximum(lobe, 0.14), -1.0, 1.0)
            swell = np.clip(np.sin(np.pi * t), 0.0, 1.0) * (1.0 - 0.53 * np.abs(bend))
            midrib = np.exp(-34.0 * np.abs(side)) * swell
            chevron_axis = t - (0.50 + 0.16 * np.abs(bend))
            chevron = np.exp(-0.5 * (chevron_axis / 0.061)**2) * pale
            chevron *= np.clip(1.18 - np.abs(bend), 0.0, 1.0)
            brightness = np.clip(tone + 0.24 * swell + 0.13 * midrib
                                 + 0.10 * bend * np.sin(angle), 0.0, 1.0)

            indexer = np.ix_(y % SIZE, x % SIZE)
            before = cover[indexer]
            old_depth = depth[indexer]
            surface = rise + 0.10 * swell
            weight = np.where(surface >= old_depth, alpha, alpha * (1.0 - before[:, :, 3]))
            cover[indexer] = np.stack((
                before[:, :, 0] * (1.0 - weight) + brightness * weight,
                before[:, :, 1] * (1.0 - weight) + chevron * weight,
                before[:, :, 2] * (1.0 - weight) + (0.12 + 0.64 * swell) * weight,
                before[:, :, 3] + weight * (1.0 - before[:, :, 3]),
            ), axis=-1)
            depth[indexer] = np.where(alpha > 0.45, np.maximum(old_depth, surface), old_depth)

    Image.fromarray(np.round(cover * 255).astype(np.uint8)).save(OUTPUT, optimize=True)


if __name__ == "__main__":
    bake()
