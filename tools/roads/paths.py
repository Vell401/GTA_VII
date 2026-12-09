"""Northspan pedestrian passages, park trails and street-side entrances."""
from dataclasses import dataclass
from functools import partial
from itertools import pairwise
from math import ceil, cos, dist, floor, pi, radians, sin, tan, tau

from roads import sections
from roads.junctions import face
from roads.profile import AVENUE, BASE, STREET, WALK_HEIGHT, materials


PATH_WIDTH = 2.40       # Half widths to the outside of the flush edging.
PARK_WIDTH = 1.80
WIDTHS = {"path": PATH_WIDTH, "park": PARK_WIDTH}
EDGING = {"path": .24, "park": .14}


@dataclass(frozen=True)
class Alignment(sections.Road):
    """A road centreline in the local coordinate system of a multipart model."""
    origin: tuple = (0, 0, 0)
    bearing: float = 0.0

    def point(self, s, u, h):
        x, y, z = super().point(s, u, h)
        a = radians(self.bearing)
        return (self.origin[0] + x * cos(a) - z * sin(a), self.origin[1] + y,
                self.origin[2] + x * sin(a) + z * cos(a))

    def heading(self, s):
        return radians(self.bearing + self.angle * s / self.length)

    def stations(self, a, b):
        # Straight meshes can also be bent by the workshop's free-curve tool.
        step = 1 if self.angle else 2
        return [a, *(i * step for i in range(floor(a / step) + 1, ceil(b / step))), b]

    def port_at(self, end, profile):
        station = self.length if end else 0
        a = self.heading(station)
        outward = 1 if end else -1
        return {"at": rounded(self.point(station, 0, 0)),
                "out": rounded((outward * cos(a), outward * sin(a))), "profile": profile}


def rounded(values):
    return [round(v, 8) if abs(v) > 1e-8 else 0 for v in values]


def light_route(road, kind, half_width, start=0, end=None, side=None):
    end = road.length if end is None else end
    steps = max(1, ceil((end - start) / 4)) if road.angle or road.rise else 1
    row = {"kind": kind, "half_width": half_width,
           "points": [rounded(road.point(start + (end - start) * i / steps, 0, 0))
                      for i in range(steps + 1)]}
    if side is not None:
        row["side"] = side
    return row


def path_materials(m):
    p = materials(m)
    p["path"] = m.mat("Harbor clay pavers", "#c58d72", .91, finish="brick")
    p["park"] = m.mat("Compacted park gravel", "#c2a678", .97, finish="plaster")
    return p


def constant(value):
    return lambda s: value


def paved_run(m, p, road, width, edging, fields):
    """Lay the centre and the two beveled edge courses at a common finished level."""
    def interior(s):
        u = width(s) - edging(s)
        return [(-u, BASE), (u, BASE), (u, WALK_HEIGHT), (-u, WALK_HEIGHT)]

    for kind, a, b in fields:
        sections.sweep(m, road, p[kind], interior, start=a, end=b)

    def edge(s):
        w = width(s)
        return [(w - edging(s), BASE), (w, BASE), (w, WALK_HEIGHT - .023),
                (w - .023, WALK_HEIGHT), (w - edging(s), WALK_HEIGHT)]

    def score(s, u):
        return WALK_HEIGHT + .003

    for side in (-1, 1):
        sections.sweep(m, road, p["curb"], edge, side)
        sections.band(m, road, p["joint"], 0, road.length,
                      lambda s: (side * (width(s) - edging(s) - .014),
                                 side * (width(s) - edging(s) + .014)), score)
        for s in range(1, road.length, 2):
            sections.band(m, road, p["joint"], s - .009, s + .009,
                          lambda q: (side * (width(q) - edging(q)), side * (width(q) - .023)), score)


def passage_arcade(m, p):
    """A cantilevered shade walk and low masonry screen along the landward edge."""
    timber = m.mat("Oiled cedar sunblades", "#a47d54", .76, finish="wood")
    for x in (4, 8, 12, 16, 20):
        m.box(p["curb"], (x, .33, -2.20), (.41, .36, .34))
        m.box(p["steel"], (x, 1.74, -2.20), (.21, 2.60, .19))
        m.box(p["drain"], (x, 3.03, -1.56), (.16, .18, 1.63))
        m.beam(p["steel"], (x, 2.35, -2.14), (x, 2.98, -1.25), .095)
    for x in (6, 10, 14, 18):
        m.box(p["path"], (x, .53, -2.23), (3.66, .76, .24))
        m.box(p["curb"], (x, .94, -2.23), (3.72, .10, .31))
    for z in (-2.23, -.82):
        m.box(p["steel"], (12, 3.15, z), (16.40, .15, .12))
    for i in range(48):
        m.box(timber, (4.17 + i / 3, 3.25, -1.51), (.14, .16, 1.71))
    m.box(p["drain"], (4.71, .66, -2.097), (.86, .23, .046))
    m.sign("PASEO", (4.71, .66, -2.072), .62, .13, 180)


def build_run(m, road, kind, arcade=False):
    p = path_materials(m)
    w, edge = WIDTHS[kind], EDGING[kind]
    paved_run(m, p, road, constant(w), constant(edge), [(kind, 0, road.length)])
    if arcade:
        passage_arcade(m, p)


def build_threshold(m, road):
    p = path_materials(m)

    def blend(s):
        return sections.ease((s - 2) / (road.length - 4))

    def width(s):
        return PATH_WIDTH + (PARK_WIDTH - PATH_WIDTH) * blend(s)

    def edge(s):
        return EDGING["path"] + (EDGING["park"] - EDGING["path"]) * blend(s)

    paved_run(m, p, road, width, edge, [("path", 0, 5.70), ("curb", 5.70, 6.30),
                                        ("park", 6.30, road.length)])
    for u in (-1.20, -.40, .40, 1.20):
        sections.band(m, road, p["joint"], 5.70, 6.30, lambda s: (u - .009, u + .009),
                      lambda s, v: WALK_HEIGHT + .003)


@dataclass(frozen=True)
class WalkArm:
    angle: float
    length: int

    def at(self, s, u):
        return (s * cos(self.angle) - u * sin(self.angle), s * sin(self.angle) + u * cos(self.angle))

    def port(self, kind):
        x, z = self.at(self.length, 0)
        return {"at": rounded((x, 0, z)), "out": rounded(self.at(1, 0)), "profile": kind}


def junction_edge(a, b, half_width, radius, inset):
    """The back edge from one socket to the next, with a circular inside corner."""
    gap = (b.angle - a.angle) % tau
    w = half_width - inset
    edge = [a.at(a.length, w)]
    if gap < pi - 1e-6:
        tangent = (half_width + radius) / tan(gap / 2)
        cx, cz = a.at(tangent, half_width + radius)
        count = ceil((pi - gap) / radians(7.5))
        for i in range(count + 1):
            angle = a.angle - pi / 2 - (pi - gap) * i / count
            edge.append((cx + (radius + inset) * cos(angle), cz + (radius + inset) * sin(angle)))
    edge.append(b.at(b.length, -w))
    return edge


def rim(m, p, outer, inner):
    def point(xz, y):
        return (xz[0], y, xz[1])

    travelled, next_joint = 0.0, 1.0
    for (a, b), (c, d) in zip(pairwise(outer), pairwise(inner)):
        length = dist(a, b)
        face(m, p["curb"], point(a, WALK_HEIGHT), point(b, WALK_HEIGHT),
             point(d, WALK_HEIGHT), point(c, WALK_HEIGHT))
        face(m, p["curb"], point(a, BASE), point(b, BASE), point(d, BASE), point(c, BASE),
             normal=(0, -1, 0))
        face(m, p["curb"], point(a, BASE), point(b, BASE), point(b, WALK_HEIGHT), point(a, WALK_HEIGHT),
             normal=(a[0] - c[0], 0, a[1] - c[1]))
        while next_joint < travelled + length - .01:
            t = (next_joint - travelled) / length
            if t > .01 / length:
                corners = []
                for start, finish, k in ((a, b, -.009), (a, b, .009), (c, d, .009), (c, d, -.009)):
                    f = t + k / length
                    corners.append((start[0] + (finish[0] - start[0]) * f, WALK_HEIGHT + .003,
                                    start[1] + (finish[1] - start[1]) * f))
                face(m, p["joint"], *corners)
            next_joint += 2
        travelled += length

    for end, offset in ((0, 1), (-1, -2)):
        a, b = outer[end], inner[end]
        nx, nz = a[0] - outer[offset][0], a[1] - outer[offset][1]
        face(m, p["curb"], point(a, BASE), point(b, BASE), point(b, WALK_HEIGHT),
             point(a, WALK_HEIGHT), normal=(nx, 0, nz))


def build_walk_junction(m, kind, arms):
    p = path_materials(m)
    w, edge = WIDTHS[kind], EDGING[kind]
    radius = 1.65 if kind == "path" else 1.35
    core = []
    for i, a in enumerate(arms):
        b = arms[(i + 1) % len(arms)]
        outer = junction_edge(a, b, w, radius, 0)
        inner = junction_edge(a, b, w, radius, edge)
        core.extend(inner)
        rim(m, p, outer, inner)
    m.prism(p[kind], core, BASE, WALK_HEIGHT)
    if kind == "park":
        # The marker is on the paved nose between the outgoing trails.
        tip = (w + radius) / sin(arms[0].angle) - radius
        x = tip - .30
        m.box(p["curb"], (x, .27, 0), (.36, .24, .38))
        m.box(p["steel"], (x, .85, 0), (.15, 1.04, .18))
        m.box(p["drain"], (x, 1.31, 0), (.18, .24, .40))
        m.sign("BAY TRAIL", (x - .093, 1.31, 0), .33, .09, 90)


def build_access(m, road, apron):
    sections.build(road, m)
    p = path_materials(m)

    def width(s):
        return PATH_WIDTH + 1.16 * (1 - sections.ease(s / 4))

    paved_run(m, p, apron, width, constant(EDGING["path"]), [("path", 0, apron.length)])


def designs():
    parts = {}
    for asset_id, title, kind, length, angle in (
        ("path_straight_16", "Мощёный проход · 16 м", "path", 16, 0),
        ("path_block_passage", "Сквозной пассаж с перголой", "path", 24, 0),
        ("path_curve_45", "Мощёный проход · поворот 45°", "path", 12, 45),
        ("park_straight_24", "Парковая аллея · 24 м", "park", 24, 0),
        ("park_curve_45", "Парковая дорожка · поворот 45°", "park", 16, 45),
    ):
        road = Alignment(STREET, length, angle)
        arcade = asset_id == "path_block_passage"
        ports = [road.port_at(end, kind) for end in (False, True)]
        parts[asset_id] = (title, "Пешеходные дорожки", ports,
                           partial(build_run, road=road, kind=kind, arcade=arcade),
                           {"routes": [light_route(road, kind, WIDTHS[kind], side=1 if arcade else None)]})

    for asset_id, title, kind, bearings, arm_length in (
        ("path_t", "Т-стык мощёных проходов", "path", (0, 90, 180), 10),
        ("park_fork", "Парковая развилка", "park", (36, 180, 324), 14),
    ):
        arms = [WalkArm(radians(a), arm_length) for a in bearings]
        routes = []
        for i, a in enumerate(bearings):
            arm = Alignment(STREET, arm_length, bearing=a)
            # Keep the mouths of all three paths open. The park lights run on
            # the outside of each diverging branch, away from the marker.
            side = (1, 1, -1)[i] if kind == "park" else (-1, 1, 1)[i]
            routes.append(light_route(arm, kind, WIDTHS[kind], start=3.5, side=side))
        parts[asset_id] = (title, "Пешеходные дорожки", [a.port(kind) for a in arms],
                           partial(build_walk_junction, kind=kind, arms=arms), {"routes": routes})

    threshold = Alignment(STREET, 12)
    parts["path_to_park"] = ("Переход с брусчатки на гравий", "Пешеходные дорожки",
                             [threshold.port_at(False, "path"), threshold.port_at(True, "park")],
                             partial(build_threshold, road=threshold),
                             {"routes": [light_route(threshold, "path", PATH_WIDTH, end=5.7),
                                         light_route(threshold, "park", PARK_WIDTH, start=6.3)]})
    for name, profile, title in (("street", STREET, "Выход с улицы в пассаж"),
                                 ("avenue", AVENUE, "Выход с авеню в пассаж")):
        road = Alignment(profile, 32)
        apron = Alignment(STREET, 6, origin=(16, 0, profile.half_walk), bearing=90)
        parts[name + "_path_access"] = (title, "Пешеходные дорожки",
            [road.port_at(False, name), road.port_at(True, name), apron.port_at(True, "path")],
            partial(build_access, road=road, apron=apron),
            {"routes": [light_route(road, "road", profile.half_walk, side=-1),
                        light_route(apron, "path", PATH_WIDTH)]})
    return parts
