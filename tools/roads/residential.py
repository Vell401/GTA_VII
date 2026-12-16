"""Northspan residential street with two recessed rows of parallel parking."""
from functools import partial

from roads import sections
from roads.profile import STREET, WALK_HEIGHT, RoadProfile, materials


LENGTH = 48
BEGIN = 8
BAY_WIDTH = 2.50
BAY_COUNT = 5
BAY_LENGTH = (LENGTH - 2 * BEGIN) / BAY_COUNT
KERB = STREET.half_road + BAY_WIDTH
TAPER = [i / 2 for i in range(3, 2 * BEGIN + 1)]
RINGS = TAPER + list(range(BEGIN + 4, LENGTH - BEGIN, 4)) + [LENGTH - s for s in reversed(TAPER)]


class ParkingStreet(sections.Road):
    def profile_at(self, s):
        # Leave level, straight sockets and keep the lane lines on their original axes.
        taper = sections.ease((min(s, self.length - s) - 1.5) / (BEGIN - 1.5))
        extra = BAY_WIDTH * taper
        return RoadProfile(STREET.half_road + extra, STREET.half_walk + extra, STREET.edge_line)

    def stations(self, a, b):
        # Use the same rings for the slab, kerbs, paint and light route.
        return [a, *(s for s in RINGS if a < s < b), b]


def bay_lines(m, road, p, side):
    white = p["white"]
    inner = STREET.half_road
    for i in range(BAY_COUNT + 1):
        x = BEGIN + i * BAY_LENGTH
        sections.band(m, road, white, x - .06, x + .06,
                      lambda s: (side * inner, side * (KERB - .35)),
                      lambda s, u: road.surface_y(s, u) + .016)
        # T-shaped ends read as individual spaces beside the continuous edge line.
        a = x - (.54 if i else .06)
        b = x + (.54 if i < BAY_COUNT else .06)
        sections.stripe(m, road, white, a, b, lambda s: side * (inner - .06), .12)

    # Keep the swept entry to either pocket clear with diagonal end hatching.
    for end in (False, True):
        for x, depth in ((3.85, .90), (5.05, 1.60), (6.25, 2.12)):
            points = [(x, inner), (x + .19, inner),
                      (x + .19 + depth * .58, inner + depth), (x + depth * .58, inner + depth)]
            sections.road_patch(m, road, white,
                                [(road.length - s if end else s, side * u) for s, u in points], .016)


def charging_mark(m, road, p):
    x, u = road.length / 2, KERB - BAY_WIDTH / 2
    paint = m.mat("Charging bay paint", "#328975", .78)
    pad = [(-1.16, -.70), (-1.04, -.82), (1.04, -.82), (1.16, -.70),
           (1.16, .70), (1.04, .82), (-1.04, .82), (-1.16, .70)]
    bolt = [(-.93, .26), (.12, -.51), (.12, -.08), (.91, -.32),
            (-.13, .52), (-.13, .08)]
    for mat, shape, height in ((paint, pad, .012), (p["white"], bolt, .018)):
        sections.road_patch(m, road, mat, [(x + dx, u + du) for dx, du in shape], height)


def build(road, m):
    sections.build(road, m)
    p = materials(m)
    for side in (-1, 1):
        bay_lines(m, road, p, side)
    charging_mark(m, road, p)


def fittings(road):
    items = []
    for asset, side, bay, shift in (
        ("juniper", 1, 0, -.14), ("caprietta", 1, 1, .24), ("dunlin", 1, 4, -.18),
        ("headland_crossover", -1, 1, -.21), ("kestrel", -1, 3, .16), ("surfside", -1, 4, -.10),
    ):
        x = round(BEGIN + (bay + .5) * BAY_LENGTH + shift, 3)
        u = side * (KERB - BAY_WIDTH / 2)
        items.append({"id": asset, "at": [x, round(road.surface_y(x, u), 6), u], "yaw": -90 * side})
    # Meters straddle two spaces. Leave the outer strip clear for the lamp bases.
    for asset, side, x in (("mesa_parking_meter", 1, 14.4), ("mesa_parking_meter", -1, 33.6),
                           ("seabright_charging_post", 1, 26.65)):
        items.append({"id": asset, "at": [x, WALK_HEIGHT, side * (KERB + .55)],
                      "yaw": 0 if side > 0 else 180})
    return items


def designs():
    road = ParkingStreet(STREET, LENGTH)
    stations = road.stations(0, road.length)
    route = {"kind": "road", "points": [[s, 0, 0] for s in stations], "half_width": STREET.half_walk,
             "widths": [round(road.profile_at(s).half_walk, 6) for s in stations]}
    return {"street_parking_48": ("Жилая улица с парковкой", "Прямые", road.ports(),
                                  partial(build, road), {"routes": [route], "fittings": fittings(road)})}
