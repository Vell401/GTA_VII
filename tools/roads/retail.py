"""Northspan shopfronts and a pair of recessed local bus stops."""
from math import ceil, floor

from roads import sections
from roads.profile import BASE, CURB_BEVEL, CURB_FACE, CURB_WIDTH, STREET, WALK_HEIGHT, RoadProfile, materials


class RetailStreet(sections.Road):
    def profile_at(self, s):
        # Match the adjoining street for two metres. The walk widens before the
        # vehicle bay starts, leaving a continuous line of shopfronts behind it.
        end = min(s, self.length - s)
        edge = STREET.half_walk + 2.60 * sections.ease((end - 2) / 8)
        bay = STREET.half_road + 2.70 * sections.ease((end - 14) / 10)
        return RoadProfile(bay, edge, STREET.edge_line)

    def stations(self, a, b):
        return [a, *range(floor(a) + 1, ceil(b)), b]


ROAD = RetailStreet(STREET, 64)

# The pads extend from the back of the walk to the rear walls. The buildings
# retain their own doorsteps and projecting signs when the kit places them.
SHOPS = (
    # id, x, z, yaw, pad left, pad right, pad depth
    ("seafoam_cycles", 20.5, 14.9, 0, 13.6, 27.8, 10.4),
    ("sienna_tailor", 32.5, 15.6, 0, 27.8, 36.8, 12.5),
    ("side_b_records", 37.5, -17.25, 180, 32.4, 42.6, 14.4),
)


def sidewalk(m, p, side):
    sections.paving_joints(m, ROAD, p, side)

    def level(s, u):
        return WALK_HEIGHT + .004

    # Additional slab cuts on the broad sections, with a continuous running
    # course of narrow terracotta tiles along the storefronts.
    for x in range(4, ROAD.length, 4):
        profile = ROAD.profile_at(x)
        sections.band(m, ROAD, p["joint"], x - .009, x + .009,
                      lambda s: (side * (profile.half_road + CURB_WIDTH), side * profile.half_walk), level)
    for x in (10, 54):
        sections.band(m, ROAD, p["joint"], x - 6, x + 6,
                      lambda s: (side * 6.19, side * 6.21), level)
    for i in range(88):
        x = 10 + i * .50
        sections.band(m, ROAD, p["clay"], x + .008, x + .492,
                      lambda s: (side * 8.29, side * 8.61), lambda s, u: WALK_HEIGHT + .006)


def bus_stencil(m, p, side):
    # Stretched letters on the crown, read in the direction of traffic.
    def stroke(u0, u1, x0, x1):
        a, b = sorted((32 + side * x0, 32 + side * x1))
        sections.band(m, ROAD, p["white"], a, b, lambda s: (side * u0, side * u1),
                      lambda s, u: ROAD.surface_y(s, u) + .016)

    for u in (3.94, 4.68, 5.42):
        stroke(u, u + .56, -1.32, -1.09)
    for u in (3.94, 5.42):
        stroke(u, u + .56, 1.09, 1.32)
        stroke(u + .13, u + .43, -.115, .115)
    stroke(3.94, 4.07, -1.09, 1.09)
    stroke(4.37, 4.50, -1.09, 1.09)
    stroke(4.68, 4.81, -1.09, 1.32)
    stroke(5.11, 5.24, -1.09, 1.32)
    stroke(5.42, 5.55, -.115, 1.09)
    stroke(5.85, 5.98, -1.09, .115)


def stop(m, p, side):
    sections.stripe(m, ROAD, p["yellow"], 0, ROAD.length, lambda s: side * .14, .15)
    for a, b in [(0, 14), (50, 64)] + [(s, s + 1) for s in range(15, 50, 2)]:
        sections.stripe(m, ROAD, p["white"], a, b, lambda s: side * STREET.edge_line, .15)
    for x in (24, 40):
        sections.band(m, ROAD, p["white"], x - .08, x + .08,
                      lambda s: (side * 3.50, side * 6.05), lambda s, u: ROAD.surface_y(s, u) + .016)
    bus_stencil(m, p, side)

    # Paint follows the face, chamfer and top of each kerbstone, clear of joints.
    w = ROAD.profile_at(32).half_road
    def edge(s):
        return [(s, h, side * (w + u)) for u, h in (
            (-.005, .015), (-.005, CURB_FACE), (CURB_BEVEL, WALK_HEIGHT + .005),
            (CURB_WIDTH - .04, WALK_HEIGHT + .005))]

    for x in range(24, 41, 2):
        a, b = edge(max(24, x - .98)), edge(min(40, x + .98))
        for i in range(3):
            quad = (a[i], a[i + 1], b[i + 1], b[i])
            m.quad(p["yellow"], *(quad if side > 0 else quad[::-1]))


def build(m):
    p = materials(m)
    p["iron"] = m.mat("Storm drain iron", "#5a605b", .80, .38)
    p["slot"] = m.mat("Inset drain shadow", "#2a302f", .91)
    p["clay"] = m.mat("Terracotta walk inlay", "#b57359", .84, finish="brick")
    sections.carriageway(m, ROAD, p)
    for side in (-1, 1):
        sidewalk(m, p, side)
        stop(m, p, side)
        for x in (7, 26, 38, 57):
            sections.grate(m, ROAD, p, x, side)
    sections.utility_cover(m, ROAD, p, 12, -1.85)
    sections.utility_cover(m, ROAD, p, 52, 1.85)
    for _, _, z, _, left, right, depth in SHOPS:
        side = 1 if z > 0 else -1
        m.box(p["walk"], ((left + right) / 2, (BASE + WALK_HEIGHT) / 2, side * (9 + depth / 2)),
              (right - left, WALK_HEIGHT - BASE, depth))
        for x in range(ceil(left / 2) * 2, ceil(right), 2):
            sections.band(m, ROAD, p["joint"], x - .009, x + .009,
                          lambda s: (side * 9, z), lambda s, u: WALK_HEIGHT + .004)


def designs():
    stations = range(0, ROAD.length + 1, 2)
    route = {"kind": "road", "points": [[s, 0, 0] for s in stations],
             "half_width": STREET.half_walk,
             "widths": [round(ROAD.profile_at(s).half_walk, 5) for s in stations]}
    fittings = [{"id": name, "at": [x, WALK_HEIGHT, z], "yaw": yaw} for name, x, z, yaw, *_ in SHOPS]
    fittings += [
        {"id": "juniper_stop_post", "at": [38, WALK_HEIGHT, 7.03], "yaw": 0},
        {"id": "juniper_stop_post", "at": [26, WALK_HEIGHT, -7.03], "yaw": 180},
        {"id": "palisade_bench", "at": [32.5, WALK_HEIGHT, 7.18], "yaw": 0},
    ]
    return {"street_retail_64": ("Торговая улица · 64 м", "Прямые", ROAD.ports(), build,
                                 {"routes": [route], "fittings": fittings})}
