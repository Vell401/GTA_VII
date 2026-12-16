"""Northspan tidal channel with two level promenade decks."""
from roads.paths import Alignment, PATH_WIDTH, light_route
from roads.profile import BASE, WALK_HEIGHT, RoadProfile, materials
from roads.sections import band, sweep


CANAL = RoadProfile(7, 11.8, 0)
RUN = Alignment(CANAL, 32)
BED = -4.25
WATER = -1.05


def promenade(m, p, side):
    wall = [(7, BED), (7.52, BED), (7.52, -.13), (7, -.13)]
    coping = [(7.03, -.13), (7.52, -.13), (7.52, WALK_HEIGHT),
              (7.035, WALK_HEIGHT), (7, .115), (7, -.10)]
    deck = [(7.52, BASE), (11.8, BASE), (11.8, .125),
            (11.775, WALK_HEIGHT), (7.52, WALK_HEIGHT)]
    sweep(m, RUN, p["pier"], lambda s: wall, side)
    sweep(m, RUN, p["curb"], lambda s: coping, side)
    sweep(m, RUN, p["walk"], lambda s: deck, side)

    # Salt-darkened concrete above the tide and the joint beneath the cap.
    stations = RUN.stations(0, RUN.length)
    for a, b in zip(stations, stations[1:]):
        for material, low, high in ((p["tide"], WATER - .12, -.81), (p["joint"], -.15, -.129)):
            z = side * 6.996
            face = [(a, low, z), (a, high, z), (b, high, z), (b, low, z)]
            m.quad(material, *(face if side > 0 else face[::-1]))

    def strip(material, a, b, u, v, lift):
        band(m, RUN, material, a, b, lambda s: (side * u, side * v),
             lambda s, z: WALK_HEIGHT + lift)

    for u in (7.52, 9.54, 11.02):
        strip(p["joint"], 0, RUN.length, u - .01, u + .01, .003)
    # Half a joint at either socket keeps the two-metre rhythm across tiles.
    for x in range(0, RUN.length + 1, 2):
        a, b = max(0, x - .009), min(RUN.length, x + .009)
        strip(p["joint"], a, b, 7.035, 11.775 if x % 4 == 0 else 7.51, .004)
        profile = [(6.997, -.10), (6.997, .116), (7.035, WALK_HEIGHT + .004)]
        for (u, y), (v, h) in zip(profile, profile[1:]):
            face = [(a, y, side * u), (a, h, side * v), (b, h, side * v), (b, y, side * u)]
            m.quad(p["joint"], *(face if side > 0 else face[::-1]))

    # Slotted deck drains discharge through the wall above the high-water mark.
    for x in range(2, RUN.length, 8):
        strip(p["drain"], x - .33, x + .33, 7.635, 7.885, .006)
        for i in range(-4, 5):
            s = x + .072 * i
            strip(p["metal"], s - .016, s + .016, 7.65, 7.87, .012)
        m.box(p["steel"], (x, -.36, side * 6.97), (.52, .23, .08))
        m.box(p["drain"], (x, -.36, side * 6.927), (.42, .15, .012))


def railing(m, p, side):
    # Stagger the supports half a bay from the ends. Only the continuous
    # members cross a socket, including when a neighbouring tile is reversed.
    for x in range(1, RUN.length, 2):
        z = side * 7.23
        m.box(p["drain"], (x, .173, z), (.21, .046, .24))
        m.box(p["steel"], (x, .702, z), (.073, 1.02, .087))
        m.beam(p["steel"], (x, .92, z), (x, 1.209, side * 7.385), .058)
        m.box(p["drain"], (x, 1.205, side * 7.30), (.115, .034, .26))
    for y in (.34, .55, .76, .97):
        m.box(p["metal"], (RUN.length / 2, y, side * 7.23), (RUN.length, .027, .027))
    handrail = [(7.19, 1.22), (7.41, 1.22), (7.41, 1.278), (7.388, 1.30),
                (7.212, 1.30), (7.19, 1.278)]
    sweep(m, RUN, p["timber"], lambda s: handrail, side)


def build(m):
    p = materials(m)
    p["pier"] = m.mat("Salt washed pier concrete", "#c5c6b7", .85, finish="concrete", double_sided=True)
    p["tide"] = m.mat("Tidal stain", "#66817a", .78, finish="concrete")
    p["timber"] = m.mat("Oiled promenade handrail", "#bc8a59", .59, finish="wood")
    water = m.mat("Northspan tidal water", "#328783", .22, double_sided=True)
    for material, level in ((p["pier"], BED), (water, WATER)):
        band(m, RUN, material, 0, RUN.length, lambda s: (-CANAL.half_road, CANAL.half_road),
             lambda s, z: level)
    for side in (-1, 1):
        promenade(m, p, side)
        railing(m, p, side)


def designs():
    ports = [RUN.port_at(end, "canal") for end in (False, True)]
    cuts = [[[0, -7.3], [RUN.length, -7.3], [RUN.length, 7.3], [0, 7.3]]]
    routes = []
    for side in (-1, 1):
        path = Alignment(CANAL, RUN.length, origin=(0, 0, side * 9.4))
        routes.append(light_route(path, "path", PATH_WIDTH, side=side))
    return {"canal_32": ("Канал с прогулочными берегами", "Каналы и набережные", ports,
                         build, {"cuts": cuts, "routes": routes})}
