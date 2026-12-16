"""Reversible road sections, laid out by centreline distance in metres."""
from dataclasses import dataclass
from functools import partial
from math import ceil, cos, floor, radians, sin, sqrt, tau

from architecture.geometry import polygon
from roads.profile import (AVENUE, BASE, CURB_BEVEL, CURB_FACE, CURB_WIDTH, STREET,
                           WALK_HEIGHT, RoadProfile, crown, materials)


def ease(value):
    t = min(1.0, max(0.0, value))
    return t * t * (3 - 2 * t)


@dataclass(frozen=True)
class Road:
    start: RoadProfile
    length: int
    angle: int = 0           # Degrees toward +Z, clockwise when viewed from above.
    end: RoadProfile | None = None
    rise: float = 0.0
    approach: bool = False

    def profile_at(self, s):
        if self.end is None:
            return self.start
        t = ease((s - 8) / (self.length - 16))
        def between(a, b):
            return a + (b - a) * t
        return RoadProfile(between(self.start.half_road, self.end.half_road),
                           between(self.start.half_walk, self.end.half_walk),
                           between(self.start.edge_line, self.end.edge_line))

    def level(self, s):
        if not self.rise:
            return 0.0
        # Two 12 m parabolic vertical curves meet a constant grade. The first
        # and last 4 m are level, so either end also fits another ramp.
        run = self.length - 8
        x = min(run, max(0, s - 4))
        curve = 12.0
        if x < curve:
            distance = x * x / (2 * curve)
        elif x > run - curve:
            distance = run - curve - (run - x) ** 2 / (2 * curve)
        else:
            distance = x - curve / 2
        return distance * self.rise / (run - curve)

    def point(self, s, u, h):
        if not self.angle:
            return s, self.level(s) + h, u
        curvature = radians(self.angle) / self.length
        sine, cosine = sin(curvature * s), cos(curvature * s)
        return (sine / curvature - u * sine, self.level(s) + h,
                (1 - cosine) / curvature + u * cosine)

    def stations(self, a, b):
        step = 1 if self.angle else 2 if self.end or self.rise or self.approach else 8
        return [a, *(i * step for i in range(floor(a / step) + 1, ceil(b / step))), b]

    def surface_y(self, s, u):
        return crown(u, self.profile_at(s).half_road)

    def ports(self):
        def clean(values):
            return [round(v, 9) if abs(v) > 1e-9 else 0 for v in values]
        def key(profile):
            return "avenue" if profile == AVENUE else "street"
        angle = radians(self.angle)
        return [{"at": [0, 0, 0], "out": [-1, 0], "profile": key(self.start)},
                {"at": clean(self.point(self.length, 0, 0)),
                 "out": clean((cos(angle), sin(angle))), "profile": key(self.end or self.start)}]


def sweep(m, road, material, outline, side=1, start=0, end=None, faces=None):
    """Extrude a convex (outward offset, height) section along the alignment."""
    stations = road.stations(start, road.length if end is None else end)
    rings = []
    for s in stations:
        ring = [road.point(s, side * u, h) for u, h in outline(s)]
        rings.append(ring if side > 0 else ring[::-1])
    n = len(rings[0])
    for a, b in zip(rings, rings[1:]):
        for i in range(n):
            j = (i + 1) % n
            m.quad(faces[i] if faces else material, a[i], b[i], b[j], a[j])
    for cap in (rings[0], rings[-1][::-1]):
        for j in range(1, n - 1):
            m.tri(material, cap[0], cap[j], cap[j + 1])


def band(m, road, material, start, end, span, height):
    """A top face or decal; span(s) returns its two lateral offsets."""
    previous = None
    for s in road.stations(start, end):
        a, b = sorted(span(s))
        pair = (road.point(s, a, height(s, a)), road.point(s, b, height(s, b)))
        if previous is not None:
            m.quad(material, *previous, pair[1], pair[0])
        previous = pair


def stripe(m, road, material, start, end, offset, width, lift=.016):
    band(m, road, material, start, end, lambda s: (offset(s) - width / 2, offset(s) + width / 2),
         lambda s, u: road.surface_y(s, u) + lift)


def road_patch(m, road, material, points, lift):
    ring, triangles = polygon(points)
    vertices = [road.point(s, u, road.surface_y(s, u) + lift) for s, u in ring]
    for a, b, c in triangles:
        m.tri(material, vertices[c], vertices[b], vertices[a])


def carriageway(m, road, p, shoulders=False):
    def pavement(s):
        profile = road.profile_at(s)
        w = profile.half_road
        if shoulders:
            edge = profile.half_walk
            return [(-edge, BASE), (edge, BASE), (edge, 0), (w, 0),
                    (0, .055), (-w, 0), (-edge, 0)]
        return [(-w, BASE), (w, BASE), (w, 0), (0, .055), (-w, 0)]

    if shoulders:
        # One slab with no concealed vertical faces under the edge lines.
        sweep(m, road, p["asphalt"], pavement,
              faces=[p["shoulder"]] * 3 + [p["asphalt"]] * 2 + [p["shoulder"]] * 2)
        return

    def kerb(s):
        w = road.profile_at(s).half_road
        return [(w, BASE), (w + CURB_WIDTH, BASE), (w + CURB_WIDTH, WALK_HEIGHT),
                (w + CURB_BEVEL, WALK_HEIGHT), (w, CURB_FACE)]

    def footway(s):
        profile = road.profile_at(s)
        inside, outside = profile.half_road + CURB_WIDTH, profile.half_walk
        return [(inside, BASE), (outside, BASE), (outside, WALK_HEIGHT), (inside, WALK_HEIGHT)]

    sweep(m, road, p["asphalt"], pavement)
    for side in (-1, 1):
        sweep(m, road, p["curb"], kerb, side)
        sweep(m, road, p["walk"], footway, side)


def paving_joints(m, road, p, side):
    def walk_span(s):
        profile = road.profile_at(s)
        return side * (profile.half_road + CURB_WIDTH), side * profile.half_walk
    def lengthwise(s):
        w = road.profile_at(s).half_road + 1.22
        return side * (w - .01), side * (w + .01)
    def joint_height(s, u):
        return WALK_HEIGHT + .004

    band(m, road, p["joint"], 0, road.length, lengthwise, joint_height)
    for s in range(2, road.length, 4):
        band(m, road, p["joint"], s - .014, s + .014, walk_span, joint_height)
    # Each separate length of kerbstone also has a joint across its bevel and face.
    for s in range(1, road.length, 2):
        a, b = s - .012, s + .012
        def line(t):
            w = road.profile_at(t).half_road
            return [road.point(t, side * (w + u), h) for u, h in
                    ((-.004, .012), (-.004, CURB_FACE), (CURB_BEVEL, WALK_HEIGHT + .004),
                     (CURB_WIDTH, WALK_HEIGHT + .004))]
        front, back = line(a), line(b)
        for i in range(3):
            quad = (front[i], front[i + 1], back[i + 1], back[i])
            m.quad(p["joint"], *(quad if side > 0 else quad[::-1]))


def grate(m, road, p, station, side):
    def axis(s):
        return side * (road.profile_at(s).half_road - .145)
    stripe(m, road, p["iron"], station - .43, station + .43, axis, .245, .008)
    stripe(m, road, p["slot"], station - .38, station + .38, axis, .192, .012)
    for i in range(8):
        x = station + (i - 3.5) * .092
        stripe(m, road, p["iron"], x - .017, x + .017, axis, .198, .017)


def utility_cover(m, road, p, s, u):
    def ring(radius, height):
        points = []
        for i in range(24):
            a = tau * i / 24
            x, z = s + radius * cos(a), u + radius * sin(a)
            points.append(road.point(x, z, road.surface_y(x, z) + height))
        return points

    outer, rim, lid = ring(.384, .007), ring(.349, .012), ring(.318, .011)
    center = road.point(s, u, road.surface_y(s, u) + .011)
    for i in range(24):
        j = i - 1
        m.quad(p["slot"], outer[j], rim[j], rim[i], outer[i])
        m.quad(p["iron"], rim[j], lid[j], lid[i], rim[i])
        m.tri(p["iron"], center, lid[i], lid[j])
    for offset in (-.17, -.085, 0, .085, .17):
        half = sqrt(.254 ** 2 - offset ** 2)
        stripe(m, road, p["slot"], s - half, s + half, lambda x: u + offset, .015, .015)
    for side in (-1, 1):
        stripe(m, road, p["slot"], s - .039, s + .039, lambda x: u + side * .264, .027, .015)


def markings(m, road, p):
    for side in (-1, 1):
        stripe(m, road, p["yellow"], 0, road.length, lambda s: side * .14, .15)
        stripe(m, road, p["white"], 0, road.length, lambda s: side * road.profile_at(s).edge_line, .15)
        divider = road.start.divider
        if divider:
            for s in range(4, road.length, 8):
                if road.profile_at(s).half_road - divider >= 2.2:
                    stripe(m, road, p["white"], s - 1.5, s + 1.5, lambda x: side * divider, .16)
    if road.end:
        # Right-hand traffic. Only the +X, outside lane needs a merge arrow.
        arrow = [(-2.40, -.15), (-1.20, -.15), (-.50, -.28), (.91, -.85), (.59, -1.23),
                 (2.43, -1.29), (1.24, .16), (1.03, -.34), (-.39, .16), (-1.20, .21), (-2.40, .21)]
        offsets = [z for x, z in arrow]
        arrow_centre = (min(offsets) + max(offsets)) / 2
        for s in (10, 23):
            u = (road.profile_at(s).edge_line + road.start.divider) / 2 - arrow_centre
            road_patch(m, road, p["white"], [(s + x, u + z) for x, z in arrow], .020)


def approach_structure(m, road, p, end, piers):
    concrete = m.mat("Salt washed pier concrete", "#c5c6b7", .85, finish="concrete")
    # A continuous prestressed box has the same depth at connecting ends,
    # including the city-facing end of the steel bridge approach.
    girder = [(-4.75, -1.36), (4.75, -1.36), (7.85, -.90), (9.73, -.48),
              (9.73, -.40), (-9.73, -.40), (-9.73, -.48), (-7.85, -.90)]
    # Seat the fascia inside the slab. The exposed faces meet at BASE; the
    # small return above it is behind the footway's outer face on both sides.
    edge = AVENUE.half_walk
    lip = [(-10.56, -.50), (10.56, -.50), (edge, -.37), (edge, BASE),
           (edge - .03, BASE + .02), (-edge + .03, BASE + .02), (-edge, BASE), (-edge, -.37)]
    sweep(m, road, concrete, lambda s: girder, end=end)
    sweep(m, road, p["curb"], lambda s: lip, end=end)

    for s in piers:
        cap_y = road.level(s) - 1.57
        cap = [(-6.20, -.32), (-4.65, -.83), (4.65, -.83), (6.20, -.32),
               (6.20, 0), (-6.20, 0)]
        sweep(m, road, p["curb"], lambda x: [(u, cap_y + h - road.level(x)) for u, h in cap],
              start=s - .98, end=s + .98)
        for side in (-1, 1):
            u = side * 3.65
            m.box(p["drain"], (s, cap_y + .15, u), (1.42, .30, 1.12))
            # Chamfered shafts extend below the road datum by the depth of a
            # Northspan abutment, so a second rising section can stand on grade.
            shaft = [(s + x, u + z) for x, z in
                     ((-.63, -.93), (.63, -.93), (.82, -.74), (.82, .74),
                      (.63, .93), (-.63, .93), (-.82, .74), (-.82, -.74))]
            m.prism(concrete, shaft, -9.65, cap_y - .80)


def pedestrian_rail(m, road, p):
    rail_u = road.start.half_walk - .46
    plinth = [(rail_u - .17, .14), (rail_u + .18, .14),
              (rail_u + .18, .52), (rail_u - .17, .52)]

    for side in (-1, 1):
        sweep(m, road, p["curb"], lambda s: plinth, side)
        for level, size in ((.67, .065), (.85, .065), (1.03, .065), (1.24, .12)):
            lo, hi = rail_u - size / 2, rail_u + size / 2
            bottom, top = level - size / 2, level + size / 2
            rail = [(lo, bottom), (hi, bottom), (hi, top), (lo, top)]
            material = p["metal"] if level == 1.24 else p["steel"]
            sweep(m, road, material, lambda s: rail, side)
        for s in range(2, road.length, 2):
            m.box(p["drain"], road.point(s, side * rail_u, .88), (.10, .72, .13))
        # Two half-posts make one at a ramp joint. The original Northspan
        # deck already supplies the entire post at the bridge end of the approach.
        ends = (.025,) if road.approach else (.025, road.length - .025)
        for s in ends:
            m.box(p["drain"], road.point(s, side * rail_u, .88), (.05, .72, .13))


def bridge_approach(m, road, p):
    # From the city slab into the exact haunched box and precast fascia of the
    # original Northspan GLB. The cross-sections are constant over the last 8 m.
    girder = [(-5.4, -2.20), (5.4, -2.20), (8.80, -1.32), (10.72, -.60),
              (10.72, -.39), (-10.72, -.39), (-10.72, -.60), (-8.80, -1.32)]
    fascia = [(-10.85, -.59), (10.85, -.59), (11.00, -.42), (11.00, -.08),
              (10.92, -.03), (-10.92, -.03), (-11.00, -.08), (-11.00, -.42)]
    def into_deck(s, final):
        f = ease((s - 4) / 20)
        return [(u * (.97 + .03 * f), (1 - f) * (-.22 + .02 * h) + f * h) for u, h in final]
    steel, dark = p["steel"], p["drain"]
    approach_structure(m, road, p, 16, (15,))
    sweep(m, road, steel, lambda s: into_deck(s, girder), start=4,
          faces=[dark, steel, steel, dark, steel, dark, steel, steel])
    sweep(m, road, p["curb"], lambda s: into_deck(s, fascia), start=4)

    for side in (-1, 1):
        def barrier(s):
            f = ease((s - 5) / 13)
            # The barrier shoe covers the approaching kerb. Its uphill nose is
            # flush with the pavement and grows into the original bridge profile.
            contour = [(-.32, -.035), (.32, -.035), (.32, .22), (.16, .60),
                       (.12, .98), (-.12, .98), (-.16, .60), (-.32, .22)]
            return [(7.38 + v * (.18 + .82 * f), h if h < 0 else .15 + (h - .15) * f)
                    for v, h in contour]
        sweep(m, road, p["curb"], barrier, side, 5)
        # A low cast nameplate faces the footway at each abutment cheek.
        m.box(p["metal"], road.point(24, side * 7.535, .74), (1.15, .235, .042))
        m.box(dark, road.point(24, side * 7.559, .74), (1.11, .197, .014))
        m.sign("NORTHSPAN", road.point(24, side * 7.571, .74), .87, .116, 180 if side > 0 else 0,
               "#f5ead1")
        for x in (23.50, 24.50):
            m.box(p["metal"], road.point(x, side * 7.567, .74), (.024, .024, .015))

    # A black seal sits between two galvanized nosings. Divide at the camber
    # peak so the joint follows both slopes of the road.
    for side in (-1, 1):
        def span(s):
            return 0, side * AVENUE.half_road
        for lo, hi, material in ((27.89, 27.927, p["metal"]), (27.927, 28.073, p["slot"]),
                                 (28.073, 28.11, p["metal"])):
            band(m, road, material, lo, hi, span, lambda s, u: road.surface_y(s, u) + .008)


def build(road, m):
    p = materials(m)
    p["iron"] = m.mat("Storm drain iron", "#5a605b", .80, .38)
    p["slot"] = m.mat("Inset drain shadow", "#2a302f", .91)
    carriageway(m, road, p)
    markings(m, road, p)
    for side in (-1, 1):
        paving_joints(m, road, p, side)
        for s in range(6 if side > 0 else 14, road.length, 32):
            if not road.approach or s < 10:
                grate(m, road, p, s, side)
    if road.length == 32 and not (road.angle or road.approach):
        utility_cover(m, road, p, 21, -1.85)
    if road.rise:
        approach_structure(m, road, p, road.length, (12, 36, 60))
    if road.approach:
        bridge_approach(m, road, p)
    if road.rise or road.approach:
        pedestrian_rail(m, road, p)


def designs():
    rows = [
        ("avenue_straight_32", "Авеню · прямая 32 м", "Прямые", Road(AVENUE, 32)),
        ("avenue_straight_16", "Авеню · прямая 16 м", "Прямые", Road(AVENUE, 16)),
        ("avenue_curve_left_45", "Авеню · 45° влево", "Повороты", Road(AVENUE, 32, -45)),
        ("avenue_curve_right_45", "Авеню · 45° вправо", "Повороты", Road(AVENUE, 32, 45)),
        ("street_straight_32", "Жилая улица · прямая 32 м", "Прямые", Road(STREET, 32)),
        ("street_curve_left_90", "Улица · 90° влево", "Повороты", Road(STREET, 32, -90)),
        ("street_curve_right_90", "Улица · 90° вправо", "Повороты", Road(STREET, 32, 90)),
        ("avenue_to_street", "Переход 4 → 2 полосы", "Переходы", Road(AVENUE, 64, end=STREET)),
        ("avenue_ramp_4", "Авеню · подъём на 4 м", "Подъёмы и подходы", Road(AVENUE, 72, rise=4)),
        ("northspan_approach", "Подход к мосту Northspan", "Подъёмы и подходы", Road(AVENUE, 32, approach=True)),
    ]
    result = {}
    for key, title, category, road in rows:
        stations = range(0, road.length + 1, 4)
        route = {"kind": "viaduct" if road.rise or road.approach else "road",
                 "points": [[round(v, 6) for v in road.point(s, 0, 0)] for s in stations],
                 "half_width": road.start.half_walk}
        if road.end:
            route["widths"] = [round(road.profile_at(s).half_walk, 5) for s in stations]
        result[key] = (title, category, road.ports(), partial(build, road), {"routes": [route]})
    return result

