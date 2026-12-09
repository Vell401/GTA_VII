"""Crowned Northspan junctions, pedestrian kerb ramps and a residential turning head."""
from dataclasses import dataclass
from functools import partial
from itertools import pairwise
from math import atan2, cos, hypot, pi, sin, sqrt

from architecture.geometry import cross, normalized, subtract
from roads.profile import (
    AVENUE, BASE, CURB_BEVEL, CURB_FACE, CURB_WIDTH, STREET, WALK_HEIGHT,
    RoadProfile, crown, materials,
)


UP = (0, 1, 0)
DOWN = (0, -1, 0)
RAMP_LIP = .012
RAMP_BACK = 2.00


def face(m, mat, *points, normal=UP):
    a, b, c = points[:3]
    n = cross(subtract(b, a), subtract(c, a))
    if sum(v * w for v, w in zip(n, normal)) < 0:
        points = (a, *reversed(points[1:]))
    for i in range(1, len(points) - 1):
        m.tri(mat, points[0], points[i], points[i + 1])


def asphalt(m, palette, *points):
    face(m, palette["asphalt"], *points)
    face(m, palette["asphalt"], *((x, BASE, z) for x, _, z in points), normal=DOWN)


@dataclass(frozen=True)
class WalkRow:
    """A cross-section running from the asphalt edge towards the property line."""
    x: float
    z: float
    nx: float
    nz: float
    width: float
    height: float = WALK_HEIGHT

    def at(self, q, y):
        return self.x + self.nx * q, y, self.z + self.nz * q

    def paving(self, q, lift=0):
        t = min(1., max(0., (q - CURB_WIDTH) / (RAMP_BACK - CURB_WIDTH)))
        return self.at(q, self.height + (WALK_HEIGHT - self.height) * t + lift)

    def section(self):
        return (
            self.at(0, 0), self.at(0, self.height * CURB_FACE / WALK_HEIGHT),
            self.at(CURB_BEVEL, self.height), self.at(CURB_WIDTH, self.height),
            self.at(RAMP_BACK, WALK_HEIGHT), self.at(self.width, WALK_HEIGHT),
            self.at(self.width, BASE), self.at(0, BASE),
        )


def footway(m, palette, rows):
    for a, b in pairwise(rows):
        p, q = a.section(), b.section()
        outer = (a.nx + b.nx, 0, a.nz + b.nz)
        surfaces = (
            ("curb", (-outer[0], 0, -outer[2])), ("curb", UP), ("curb", UP),
            ("walk", UP), ("walk", UP), ("walk", outer), ("walk", DOWN),
        )
        for i, (mat, normal) in enumerate(surfaces):
            face(m, palette[mat], p[i], q[i], q[i + 1], p[i + 1], normal=normal)
        if a.height == WALK_HEIGHT and b.height == WALK_HEIGHT:
            face(m, palette["joint"], a.paving(1.21, .004), a.paving(1.23, .004),
                 b.paving(1.23, .004), b.paving(1.21, .004))


def kerb_joint(m, palette, a, b):
    def line(row):
        return (row.at(-.003, .005), row.at(-.003, row.height * CURB_FACE / WALK_HEIGHT),
                row.at(CURB_BEVEL, row.height + .003), row.at(CURB_WIDTH - .01, row.height + .003))

    p, q = line(a), line(b)
    for i, normal in enumerate(((-a.nx, 0, -a.nz), UP, UP)):
        face(m, palette["joint"], p[i], q[i], q[i + 1], p[i + 1], normal=normal)


def panel_joint(m, palette, a, b):
    for q0, q1a, q1b in (
        (CURB_WIDTH + .014, RAMP_BACK, RAMP_BACK),
        (RAMP_BACK, a.width - .018, b.width - .018),
    ):
        face(m, palette["joint"], a.paving(q0, .003), b.paving(q0, .003),
             b.paving(q1b, .003), a.paving(q1a, .003))


@dataclass(frozen=True)
class Arm:
    dx: int
    dz: int
    profile: RoadProfile
    tangent: float       # station where the corner radius meets the straight kerb
    length: float        # port station, measured from the module origin

    def at(self, s, u, y):
        # With s increasing outwards, +u is the right side for outbound traffic.
        return self.dx * s - self.dz * u, y, self.dz * s + self.dx * u

    def road(self, s, u, lift=0):
        return self.at(s, u, crown(u, self.profile.half_road) + lift)

    def walk(self, s, side, height=WALK_HEIGHT):
        x, _, z = self.at(s, side * self.profile.half_road, 0)
        return WalkRow(x, z, -side * self.dz, side * self.dx,
                       self.profile.half_walk - self.profile.half_road, height)

    def port(self):
        return {"at": list(self.at(self.length, 0, 0)), "out": [self.dx, self.dz],
                "profile": "avenue" if self.profile == AVENUE else "street"}


def stripe(m, mat, arm, s0, s1, u0, u1, lift=.016):
    offsets = (u0, 0, u1) if u0 < 0 < u1 else (u0, u1)
    for a, b in pairwise(offsets):
        face(m, mat, arm.road(s0, a, lift), arm.road(s1, a, lift),
             arm.road(s1, b, lift), arm.road(s0, b, lift))


def tactile_paving(m, mat, arm, side, lo, hi):
    # Separate cast tiles, with raised truncated domes following the crossfall.
    tile_count = round((hi - lo) / .60)
    step = (hi - lo) / tile_count

    def point(s, q, relief):
        return arm.walk(s, side, RAMP_LIP).paving(q, relief)

    ring = ((-1, 0), (0, 1), (1, 0), (0, -1))
    if side < 0:
        ring = ring[::-1]
    crossfall = (WALK_HEIGHT - RAMP_LIP) / (RAMP_BACK - CURB_WIDTH)
    nx, nz = -side * arm.dz, side * arm.dx

    def normals(tilt):
        return [normalized((tilt * (u * arm.dx + v * nx) - crossfall * nx, 1,
                            tilt * (u * arm.dz + v * nz) - crossfall * nz)) for u, v in ring]

    lower, upper = normals(.86), normals(.16)
    for i in range(tile_count):
        left, right = lo + i * step + .009, lo + (i + 1) * step - .009
        face(m, mat, point(left, .34, .004), point(right, .34, .004),
             point(right, .91, .004), point(left, .91, .004))
        for col in range(5):
            s = left + (col + .5) * (right - left) / 5
            for row in range(5):
                q = .34 + (row + .5) * .57 / 5
                bottom = [point(s + u * .025, q + v * .025, .004) for u, v in ring]
                top = [point(s + u * .014, q + v * .014, .012) for u, v in ring]
                m._face(mat, top, normals=upper)
                for j in range(4):
                    m._face(mat, (bottom[j - 1], bottom[j], top[j], top[j - 1]),
                            normals=(lower[j - 1], lower[j], upper[j], upper[j - 1]))


def gutter_grate(m, palette, arm, side, station):
    w = arm.profile.half_road

    def plate(mat, a, b, inner, outer, lift):
        u0, u1 = sorted((side * (w - inner), side * (w - outer)))
        stripe(m, palette[mat], arm, station + a, station + b, u0, u1, lift)

    plate("iron", -.43, .43, .0225, .2675, .008)
    plate("slot", -.38, .38, .049, .241, .012)
    for j in range(8):
        offset = (j - 3.5) * .092
        plate("iron", offset - .017, offset + .017, .046, .244, .017)


def cap_port(m, palette, arm):
    end, w = arm.length, arm.profile.half_road
    axis = (arm.dx, 0, arm.dz)
    for a, b in ((-w, 0), (0, w)):
        face(m, palette["asphalt"], arm.at(end, a, BASE), arm.at(end, b, BASE),
             arm.road(end, b), arm.road(end, a), normal=axis)
    for side in (-1, 1):
        r = arm.walk(end, side)
        face(m, palette["curb"], r.at(0, BASE), r.at(CURB_WIDTH, BASE), r.paving(CURB_WIDTH),
             r.paving(CURB_BEVEL), r.at(0, CURB_FACE), normal=axis)
        face(m, palette["walk"], r.at(CURB_WIDTH, BASE), r.at(r.width, BASE),
             r.paving(r.width), r.paving(CURB_WIDTH), normal=axis)


def approach(m, palette, arm, stop=True):
    p = arm.profile
    w, start, end = p.half_road, arm.tangent, arm.length
    cap_port(m, palette, arm)
    for a, b in ((-w, 0), (0, w)):
        asphalt(m, palette, arm.road(start, a), arm.road(end, a),
                arm.road(end, b), arm.road(start, b))

    # A level strip along the back of the pavement joins the two flared ramp wings.
    zebra0 = start + 1.16
    zebra1 = zebra0 + (3.05 if p == AVENUE else 2.65)
    low, high = zebra0 - .10, zebra1 + .10
    shoulder = .94
    stations = (start, low - shoulder, low, high, high + shoulder, end)

    def height(s):
        t = min(1., max(low - s, s - high, 0.) / shoulder)
        return RAMP_LIP + t * (WALK_HEIGHT - RAMP_LIP)

    for side in (-1, 1):
        footway(m, palette, [arm.walk(s, side, height(s)) for s in stations])
        tactile_paving(m, palette["tactile"], arm, side, zebra0, zebra1)
        gutter_grate(m, palette, arm, side, high + shoulder + .62)
        for distance in range(1, int(end - start), 2):
            s = end - distance
            kerb_joint(m, palette, arm.walk(s - .012, side, height(s - .012)),
                       arm.walk(s + .012, side, height(s + .012)))
        for distance in range(2, int(end - start), 4):
            s = end - distance
            if s > high + shoulder + .10:
                panel_joint(m, palette, arm.walk(s - .014, side), arm.walk(s + .014, side))
        for s in (low - shoulder, high + shoulder):
            panel_joint(m, palette, arm.walk(s - .012, side, height(s - .012)),
                        arm.walk(s + .012, side, height(s + .012)))

    count = round((2 * w - .70) / .92)
    pitch = (2 * w - .70) / count
    for i in range(count):
        u = -w + .35 + (i + .5) * pitch
        stripe(m, palette["white"], arm, zebra0, zebra1, u - .255 * pitch, u + .255 * pitch)

    line_start = zebra1 + .48
    stop_start = zebra1 + 1.20
    if stop:
        stripe(m, palette["white"], arm, stop_start, stop_start + .39, -p.edge_line + .13, -.27)
    for side in (-1, 1):
        for u, mat in ((side * .14, "yellow"), (side * p.edge_line, "white")):
            stripe(m, palette[mat], arm, line_start, end, u - .075, u + .075)
        if p.divider is None:
            continue
        u = side * p.divider
        paint_limit = stop_start + .51 if stop and side < 0 else line_start
        dash_end = end - 2.5
        while dash_end - 3.0 >= paint_limit:
            stripe(m, palette["white"], arm, dash_end - 3.0, dash_end, u - .08, u + .08)
            dash_end -= 8.0


def central_border(m, palette, centre, sample, length, segments):
    # The asphalt fan and the kerb use the same polygonal edge at every station.
    rows = [sample(i / segments) for i in range(segments + 1)]
    for a, b in pairwise(rows):
        asphalt(m, palette, centre, a.at(0, 0), b.at(0, 0))
    footway(m, palette, rows)
    count = max(1, round(length / 2.8))
    for i in range(1, count):
        # Interpolate on the tessellated chord to keep the scoring on the mesh.
        s = i * segments / count
        index = min(int(s), segments - 1)
        a, b = rows[index:index + 2]
        half = .013 * segments / length
        left, right = blend_rows(a, b, s - index - half), blend_rows(a, b, s - index + half)
        kerb_joint(m, palette, left, right)
        panel_joint(m, palette, left, right)


def blend_rows(a, b, t):
    return WalkRow(a.x + (b.x - a.x) * t, a.z + (b.z - a.z) * t,
                   a.nx + (b.nx - a.nx) * t, a.nz + (b.nz - a.nz) * t,
                   a.width + (b.width - a.width) * t)


def corner(a, b, radius, t):
    angle = t * pi / 2
    si, co = sin(angle), cos(angle)
    x, _, z = a.at(a.tangent - radius * si, a.profile.half_road + radius * (1 - co), 0)
    wa = a.profile.half_walk - a.profile.half_road
    wb = b.profile.half_walk - b.profile.half_road
    return WalkRow(x, z, a.dx * si - a.dz * co, a.dz * si + a.dx * co, wa + (wb - wa) * t)


def pave_throat(m, palette, centre, arm):
    w = arm.profile.half_road
    for a, b in ((-w, 0), (0, w)):
        asphalt(m, palette, centre, arm.road(arm.tangent, a), arm.road(arm.tangent, b))


def junction_materials(m):
    palette = materials(m)
    palette["tactile"] = m.mat("Ochre tactile pavers", "#bc8e49", .84)
    palette["iron"] = m.mat("Storm drain iron", "#5a605b", .80, .38)
    palette["slot"] = m.mat("Inset drain shadow", "#2a302f", .91)
    return palette


def build_junction(m, arms, radius):
    palette = junction_materials(m)
    centre = (0, crown(0, arms[0].profile.half_road), 0)
    for i, a in enumerate(arms):
        b = arms[(i + 1) % len(arms)]
        approach(m, palette, a)
        pave_throat(m, palette, centre, a)
        if a.dx * b.dx + a.dz * b.dz == 0:
            central_border(m, palette, centre, partial(corner, a, b, radius), radius * pi / 2, 12)
        else:
            # Continuous back pavement of the T, between the opposing through arms.
            left, right = a.walk(a.tangent, 1), b.walk(b.tangent, -1)
            length = hypot(right.x - left.x, right.z - left.z)
            central_border(m, palette, centre, partial(blend_rows, left, right), length, 1)


TURN_CENTRE = 6.0
TURN_RADIUS = 9.8
TURN_FILLET = 4.4
TURN_Z = STREET.half_road + TURN_FILLET
TURN_DX = sqrt((TURN_RADIUS + TURN_FILLET) ** 2 - TURN_Z ** 2)
TURN_ARM = Arm(-1, 0, STREET, TURN_DX - TURN_CENTRE, 24)


def build_turnaround(m):
    palette = junction_materials(m)
    centre = (TURN_CENTRE, crown(0, STREET.half_road), 0)
    approach(m, palette, TURN_ARM, stop=False)
    pave_throat(m, palette, centre, TURN_ARM)
    # The reverse curves are externally tangent to the circular turning head.
    width = STREET.half_walk - STREET.half_road
    angle = atan2(TURN_Z, TURN_DX)
    for side in (-1, 1):
        def flare(t):
            a = -pi / 2 + t * (pi / 2 - angle)
            return WalkRow(-TURN_ARM.tangent + TURN_FILLET * cos(a),
                           side * (TURN_Z + TURN_FILLET * sin(a)),
                           -cos(a), -side * sin(a), width)
        central_border(m, palette, centre, flare, TURN_FILLET * (pi / 2 - angle), 10)

    def bulb(t):
        a = (pi - angle) * (1 - 2 * t)
        return WalkRow(TURN_CENTRE + TURN_RADIUS * cos(a), TURN_RADIUS * sin(a), cos(a), sin(a), width)

    central_border(m, palette, centre, bulb, 2 * TURN_RADIUS * (pi - angle), 56)


def designs():
    catalog = {}
    for asset_id, title, main, branch, four_way in (
        ("avenue_t", "Т-перекрёсток бульвара", AVENUE, AVENUE, False),
        ("avenue_cross", "Перекрёсток двух бульваров", AVENUE, AVENUE, True),
        ("street_t", "Т-перекрёсток улицы", STREET, STREET, False),
        ("street_cross", "Перекрёсток двух улиц", STREET, STREET, True),
        ("avenue_street_t", "Бульвар с примыканием", AVENUE, STREET, False),
    ):
        radius, length = (4.8, 24) if main == AVENUE else (3.8, 16)
        along = branch.half_road + radius
        across = main.half_road + radius
        arms = [Arm(1, 0, main, along, length), Arm(0, 1, branch, across, length),
                Arm(-1, 0, main, along, length)]
        if four_way:
            arms.append(Arm(0, -1, branch, across, length))
        routes = [{"kind": "road", "points": [a.at(a.tangent + 2.0, 0, 0), a.at(a.length, 0, 0)],
                   "half_width": a.profile.half_walk} for a in arms]
        catalog[asset_id] = (title, "Перекрёстки", [a.port() for a in arms],
                             partial(build_junction, arms=arms, radius=radius), {"routes": routes})
    catalog["street_turnaround"] = ("Разворотная площадка", "Развороты",
                                     [TURN_ARM.port()], build_turnaround,
                                     {"routes": [{"kind": "road", "half_width": STREET.half_walk,
                                                  "points": [TURN_ARM.at(24, 0, 0), TURN_ARM.at(8, 0, 0)]}]})
    return catalog
