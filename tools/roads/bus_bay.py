"""Northspan street with an Ocean Line pullout on the eastbound (+Z) kerb."""
from math import ceil, floor

from roads import sections
from roads.profile import BASE, CURB_BEVEL, CURB_FACE, CURB_WIDTH, STREET, WALK_HEIGHT, RoadProfile, materials


LENGTH = 56
KERB = STREET.half_road + 3.20
THROUGH = sections.Road(STREET, LENGTH)


class BaySide(sections.Road):
    def profile_at(self, s):
        # Two metres of ordinary street at either joint. The footway fans
        # out ahead of the lay-by and keeps its full depth behind the kiosk.
        end = min(s, self.length - s)
        edge = STREET.half_walk + 6.50 * sections.ease((end - 2) / 15)
        kerb = STREET.half_road + (KERB - STREET.half_road) * sections.ease((end - 3) / 15)
        return RoadProfile(kerb, edge, STREET.edge_line)

    def stations(self, a, b):
        return [a, *range(floor(a) + 1, ceil(b)), b]


BAY = BaySide(STREET, LENGTH)


def pavement(m, p):
    # One continuous asphalt crown. The opposite gutter stays on its usual axis.
    def crown(s):
        w = BAY.profile_at(s).half_road
        return [(-STREET.half_road, BASE), (w, BASE), (w, 0), (0, .055), (-STREET.half_road, 0)]

    sections.sweep(m, BAY, p["asphalt"], crown)
    for side, road in ((-1, THROUGH), (1, BAY)):
        def kerb(s):
            w = road.profile_at(s).half_road
            return [(w, BASE), (w + CURB_WIDTH, BASE), (w + CURB_WIDTH, WALK_HEIGHT),
                    (w + CURB_BEVEL, WALK_HEIGHT), (w, CURB_FACE)]

        def walk(s):
            profile = road.profile_at(s)
            a, b = profile.half_road + CURB_WIDTH, profile.half_walk
            return [(a, BASE), (b, BASE), (b, WALK_HEIGHT), (a, WALK_HEIGHT)]

        sections.sweep(m, road, p["curb"], kerb, side)
        sections.sweep(m, road, p["walk"], walk, side)
        sections.paving_joints(m, road, p, side)
        sections.stripe(m, road, p["yellow"], 0, LENGTH, lambda s: side * .14, .15)
        for x in (18, 38):
            sections.grate(m, road, p, x, side)
    sections.utility_cover(m, THROUGH, p, 12, -1.72)
    sections.utility_cover(m, BAY, p, 43, 1.72)


def boarding(m, p):
    # Red paint wraps the face and bevel of each individual precast stone.
    red = m.mat("Transit red kerb paint", "#cb5543", .75)
    for x in range(20, 37, 2):
        def edge(s):
            return [(s, h, KERB + u) for u, h in (
                (-.005, .012), (-.005, CURB_FACE), (CURB_BEVEL, WALK_HEIGHT + .005),
                (CURB_WIDTH - .025, WALK_HEIGHT + .005))]
        a, b = edge(x - .98), edge(x + .98)
        for i in range(3):
            m.quad(red, a[i], a[i + 1], b[i + 1], b[i])

    # Longitudinal saw cuts divide the widened platform into walking,
    # waiting and boarding strips. Keep both door landings free of posts.
    for offset in (2.24, 4.12):
        sections.band(m, BAY, p["joint"], 14, 42,
                      lambda s: (KERB + offset - .01, KERB + offset + .01),
                      lambda s, u: WALK_HEIGHT + .004)
    tactile = m.mat("Ochre tactile pavers", "#bc8e49", .84)
    # Baylink's front and centre doors are 3.89 m apart.
    for door in (29.60, 33.49):
        for tile in range(4):
            x = door + (tile - 1.5) * .60
            sections.band(m, BAY, tactile, x - .291, x + .291, lambda s: (KERB + .34, KERB + .91),
                          lambda s, u: WALK_HEIGHT + .006)
            for col in range(-2, 3):
                for row in range(-2, 3):
                    center = (x + col * .116, WALK_HEIGHT + .010, KERB + .625 + row * .114)
                    m.cyl(tactile, center, .025, .008, 6, top_radius=.014)


def markings(m, p):
    white = p["white"]
    sections.stripe(m, THROUGH, white, 0, LENGTH, lambda s: -STREET.edge_line, .15)
    for a, b in [(0, 5), (52, LENGTH)] + [(x, x + 1) for x in range(6, 51, 2)]:
        sections.stripe(m, BAY, white, a, b, lambda s: STREET.edge_line, .15)
    for x in (19, 37):
        sections.band(m, BAY, white, x - .08, x + .08, lambda s: (3.53, KERB - .32),
                      lambda s, u: BAY.surface_y(s, u) + .016)

    # Stretched road alphabet read from the +X lane, with clipped corners.
    def paint(z, shape):
        sections.road_patch(m, BAY, white, [(28 + x, z + u) for u, x in shape], .016)

    paint(3.91, [(0, -1.6), (.17, -1.6), (.17, 1.6), (0, 1.6)])
    paint(3.91, [(.17, -1.6), (.54, -1.6), (.69, -1.35), (.69, -.24), (.57, 0),
                 (.69, .24), (.69, 1.35), (.54, 1.6), (.17, 1.6), (.17, 1.28), (.47, 1.28),
                 (.52, 1.18), (.52, .26), (.47, .16), (.17, .16), (.17, -.16),
                 (.47, -.16), (.52, -.26), (.52, -1.18), (.47, -1.28), (.17, -1.28)])
    paint(4.79, [(0, 1.6), (0, -1.28), (.16, -1.6), (.53, -1.6), (.69, -1.28), (.69, 1.6),
                 (.52, 1.6), (.52, -1.12), (.45, -1.26), (.24, -1.26), (.17, -1.12), (.17, 1.6)])
    paint(5.67, [(.69, .94), (.69, 1.34), (.55, 1.6), (.14, 1.6), (0, 1.34), (0, .20),
                 (.12, -.04), (.52, -.29), (.52, -1.26), (.17, -1.26), (.17, -.96), (0, -.96),
                 (0, -1.34), (.14, -1.6), (.55, -1.6), (.69, -1.34), (.69, -.20), (.57, .04),
                 (.17, .29), (.17, 1.26), (.52, 1.26), (.52, .94)])


def build(m):
    p = materials(m)
    p["iron"] = m.mat("Storm drain iron", "#5a605b", .80, .38)
    p["slot"] = m.mat("Inset drain shadow", "#2a302f", .91)
    pavement(m, p)
    boarding(m, p)
    markings(m, p)


def designs():
    route = {"kind": "road", "points": [[0, 0, 0], [LENGTH, 0, 0]],
             "half_width": STREET.half_walk, "side": -1}
    fittings = [
        {"id": "ocean_bus_shelter", "at": [27.2, WALK_HEIGHT, 10.0], "yaw": 0},
        {"id": "ocean_ticket_kiosk", "at": [22.9, WALK_HEIGHT, 10.3], "yaw": 0},
        {"id": "juniper_stop_post", "at": [35.8, WALK_HEIGHT, 7.65], "yaw": 0},
    ]
    return {"street_bus_bay": ("Автобусный карман с остановкой", "Прямые", BAY.ports(), build,
                               {"routes": [route], "fittings": fittings})}
