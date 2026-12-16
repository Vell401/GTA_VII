"""Northspan hillside street. The cut is on -Z, the overlook on +Z."""
from random import Random

from roads.paths import light_route
from roads.profile import STREET
from roads.sections import Road, sweep
from roads.interchanges import palette, road_surface


ROAD = Road(STREET, 32)


def retaining_wall(m, p):
    # A continuous solid backs the split stone. Keep the relief out of the
    # collision mesh so a visitor can slide along the wall on tight bends.
    bottom = -.01
    m.box(p["curb"], (16, (bottom + .36) / 2, -6.11), (32, .36 - bottom, .58))
    m.box(p["curb"], (16, 1.26, -6.17), (32, 1.82, .42))
    m.box(p["joint"], (16, 1.26, -5.96), (32, 1.80, .018))
    stones = [m.mat("Ridge sandstone " + name, color, .93, finish="concrete")
              for name, color in (("buff", "#ba9d7e"), ("ash", "#a0907e"),
                                  ("honey", "#c5aa88"), ("sienna", "#a57f64"))]
    rng = Random(231)
    for row in range(5):
        y = .36 + row * .36
        x = 0
        while x < ROAD.length:
            end = x + rng.uniform(.72, 1.40)
            if end > ROAD.length - .52:
                end = ROAD.length
            stone = rng.choice(stones)
            face = rng.uniform(-5.914, -5.876)
            # Individual battered edges leave recessed, staggered mortar beds.
            corners = [(x + .009, y + .009, -5.954), (end - .009, y + .009, -5.954),
                       (end - .009, y + .351, -5.954), (x + .009, y + .351, -5.954)]
            front = [(a + i * rng.uniform(.014, .042), b + j * rng.uniform(.012, .032), face)
                     for (a, b, _), (i, j) in zip(corners, ((1, 1), (-1, 1), (-1, -1), (1, -1)))]
            m.quad(stone, *front)
            for k in range(4):
                m.quad(stone, corners[k - 1], corners[k], front[k], front[k - 1])
            x = end

    coping = [(5.83, 2.16), (6.4, 2.16), (6.4, 2.28), (6.37, 2.31),
              (5.86, 2.31), (5.83, 2.28)]
    sweep(m, ROAD, p["curb"], lambda s: coping, side=-1)
    for x in range(1, ROAD.length, 2):
        joint = [(5.827, 2.16), (5.827, 2.281), (5.859, 2.313), (6.37, 2.313)]
        for (u, y), (v, h) in zip(joint, joint[1:]):
            m.quad(p["joint"], (x - .01, y, -u), (x + .01, y, -u),
                   (x + .01, h, -v), (x - .01, h, -v))


def chevron(m, p, x):
    # Both approaches see the arrow pointing away from the drop, towards -Z.
    m.box(p["metal"], (x, 1.55, 6.26), (.065, .66, .065))
    m.box(p["drain"], (x, 1.78, 6.10), (.066, .72, .55))
    for side in (-1, 1):
        m.box(p["amber"], (x + side * .035, 1.78, 6.10), (.008, .68, .51))
        for half in (-1, 1):
            height = 1.78 + half * .31
            points = [(x + side * .044, y, z) for y, z in
                      ((1.78, 5.89), (height, 6.12), (height, 6.31), (1.78, 6.08))]
            m.quad(p["ink"], *(points if side == half else points[::-1]))


def overlook(m, p):
    # Folded galvanized W-beam over a continuous spine bolted to the slab.
    m.box(p["curb"], (16, .17, 6.19), (32, .36, .42))
    m.box(p["steel"], (16, .785, 6.165), (32, .38, .080))
    folds = [(6.14, .596), (6.036, .66), (6.036, .706), (6.112, .768),
             (6.112, .802), (6.036, .864), (6.036, .91), (6.14, .974)]
    for (z, y), (v, h) in zip(folds, folds[1:]):
        m.quad(p["metal"], (0, y, z), (0, h, v), (32, h, v), (32, y, z))
    top = [(6.18, 1.17), (6.34, 1.17), (6.34, 1.25), (6.32, 1.27),
           (6.20, 1.27), (6.18, 1.25)]
    sweep(m, ROAD, p["metal"], lambda s: top)
    for x in range(1, ROAD.length, 2):
        m.box(p["steel"], (x, .76, 6.26), (.105, .84, .13))
        m.box(p["drain"], (x, .374, 6.26), (.235, .054, .235))
        m.box(p["drain"], (x, .785, 6.108), (.058, .042, .027))
        if x % 4 == 1:
            m.box(p["drain"], (x, 1.04, 6.135), (.145, .15, .16))
            for side in (-1, 1):
                m.box(p["amber"], (x + side * .076, 1.04, 6.122), (.017, .104, .095))
    for x in (9, 25):
        chevron(m, p, x)


def build(m):
    p = palette(m)
    road_surface(m, p, ROAD)
    p["amber"] = m.mat("Amber reflector film", "#ffb72b", .36, emission=.24)
    p["ink"] = m.mat("Black chevron ink", "#1a2428", .68)
    retaining_wall(m, p)
    overlook(m, p)


def designs():
    route = light_route(ROAD, "road", STREET.half_walk, side=-1)
    return {"mountain_32": ("Горная дорога · 32 м", "Подъёмы и подходы", ROAD.ports(),
                            build, {"routes": [route]})}
