"""Northspan viaduct deck, graded approach and a two-way quarter-turn interchange."""
from functools import partial
from itertools import pairwise
from math import atan2, degrees, hypot, pi

from architecture.geometry import Model
from roads import junctions, sections
from roads.paths import Alignment, light_route, rounded
from roads.profile import BASE, STREET, WALK_HEIGHT


HEIGHT = 8.0
RAMP_RUN = 112
NODE_DISTANCE = 82
THROUGH_ARM = 14
END = NODE_DISTANCE + THROUGH_ARM
RADIUS = 2 * RAMP_RUN / pi
BRANCH_ARM = NODE_DISTANCE - RADIUS
HALF_WIDTH = STREET.half_walk
SOFFIT = -1.34
CORNER_RADIUS = 3.8
TANGENT = STREET.half_road + CORNER_RADIUS


def compact_grade(s, length):
    """Two level metres at the sockets, 6 m parabolas and a 7.84% grade between."""
    run, curve = length - 4, 6
    x = min(run, max(0, s - 2))
    if x < curve:
        return HEIGHT * x * x / (2 * curve * (run - curve))
    if x > run - curve:
        return HEIGHT - HEIGHT * (run - x) ** 2 / (2 * curve * (run - curve))
    return HEIGHT * (x - curve / 2) / (run - curve)


class CompactRamp(Alignment):
    def level(self, s):
        return compact_grade(s, self.length)


def movement(points, width=STREET.half_road, oneway=False):
    """Carriageway axis, including its merge points. Independent of pole placement."""
    return {"points": [rounded(pt) for pt in points], "half_width": width, "oneway": oneway}


def axis(road):
    return [road.point(s, 0, 0) for s in road.stations(0, road.length)]


class JoinedMesh(Model):
    """Translate a constituent mesh and leave its internal cross-sections open."""
    def __init__(self, owner, origin, joints=()):
        self.owner = owner
        self.origin = origin
        self.joints = joints
        self.materials = owner.materials
        self.lettering = owner.lettering

    def _face(self, mat, points, uvs=None, normals=None):
        x, y, z = self.origin
        moved = [(a + x, b + y, c + z) for a, b, c in points]
        for px, py, pz, dx, dz in self.joints:
            a, b, c = moved[0]
            if (abs((a - px) * dx + (c - pz) * dz) > .00001 or abs(b - py) > 1.5
                    or abs((a - px) * dz - (c - pz) * dx) > HALF_WIDTH + .03):
                continue
            if all(abs((a - px) * dx + (c - pz) * dz) < .00001 for a, _, c in moved):
                return
        self.owner._face(mat, moved, uvs, normals)


def palette(m):
    p = junctions.junction_materials(m)
    p["pier"] = m.mat("Salt washed pier concrete", "#c5c6b7", .85, finish="concrete")
    return p


def road_surface(m, p, road, *, sidewalks=False):
    sections.carriageway(m, road, p, shoulders=not sidewalks)
    sections.markings(m, road, p)
    for side in (-1, 1):
        if sidewalks:
            sections.paving_joints(m, road, p, side)
        for s in range(9 if side > 0 else 21, road.length, 32):
            sections.grate(m, road, p, s, side)


def box_girder(m, p, road):
    girder = [(-2.25, SOFFIT), (2.25, SOFFIT), (4.38, -.93), (5.92, -.52),
              (5.92, -.43), (-5.92, -.43), (-5.92, -.52), (-4.38, -.93)]
    sections.sweep(m, road, p["steel"], lambda s: girder)


def deck(m, p, road):
    box_girder(m, p, road)
    fascia = [(-6.19, -.53), (6.19, -.53), (6.40, -.38),
              (6.40, BASE), (-6.40, BASE), (-6.40, -.38)]
    sections.sweep(m, road, p["curb"], lambda s: fascia)


def guardrail(m, p, rows, *, sidewalks=False):
    """Sweep the outer parapet around both straights and filleted junction edges.

    Each row carries the outer edge (x, road datum, z) and the outward XZ normal.
    """
    def at(row, u, h):
        x, y, z, nx, nz = row
        return (x + nx * u, y + h, z + nz * u)

    base = WALK_HEIGHT if sidewalks else 0
    plinth = [(-.36, base), (-.045, base), (-.045, .48),
              (-.098, .54), (-.315, .54), (-.36, .49)]
    for material, outline in (
        (p["curb"], plinth), (p["steel"], [(-.236, .705), (-.165, .705), (-.165, .765), (-.236, .765)]),
        (p["steel"], [(-.236, .923), (-.165, .923), (-.165, .983), (-.236, .983)]),
        (p["metal"], [(-.255, 1.195), (-.145, 1.195), (-.145, 1.285), (-.255, 1.285)]),
    ):
        for a, b in pairwise(rows):
            for i, (u0, h0) in enumerate(outline):
                u1, h1 = outline[(i + 1) % len(outline)]
                target = ((h1 - h0) * (a[3] + b[3]) / 2, u0 - u1, (h1 - h0) * (a[4] + b[4]) / 2)
                junctions.face(m, material, at(a, u0, h0), at(b, u0, h0),
                               at(b, u1, h1), at(a, u1, h1), normal=target)
        for end, neighbor in ((0, 1), (-1, -2)):
            r, n = rows[end], rows[neighbor]
            junctions.face(m, material, *(at(r, u, h) for u, h in outline),
                           normal=(r[0] - n[0], 0, r[2] - n[2]))

    # Keep stanchion spacing uniform through the tight inner bends of the T.
    station, post = 0.0, 1.0
    for a, b in pairwise(rows):
        length = hypot(b[0] - a[0], b[2] - a[2])
        while post < station + length:
            t = (post - station) / length
            row = tuple(u + (v - u) * t for u, v in zip(a, b))
            yaw = degrees(atan2(row[3], row[4]))
            m.box(p["drain"], at(row, -.20, .87), (.105, .69, .105), yaw)
            post += 2
        station += length


def road_rails(m, p, road):
    for side in (-1, 1):
        rows = []
        for s in road.stations(0, road.length):
            edge = road.point(s, side * HALF_WIDTH, 0)
            center = road.point(s, 0, 0)
            rows.append((*edge, (edge[0] - center[0]) / HALF_WIDTH, (edge[2] - center[2]) / HALF_WIDTH))
        guardrail(m, p, rows)


def pier(m, p, road, s, footing):
    """One flared hammerhead and a pair of steel bearings beneath the box."""
    datum = road.point(s, 0, 0)[1]
    bearing = datum + SOFFIT - .21

    def spot(along, u, y):
        x, _, z = road.point(s + along, u, 0)
        return (x, y, z)

    yaw = -degrees(road.heading(s))
    for u in (-1.6, 1.6):
        m.box(p["drain"], spot(0, u, bearing + .10), (1.24, .24, .88), yaw)
    cap = [(-3.00, -.30), (-1.05, -.99), (1.05, -.99), (3.00, -.30),
           (3.00, 0), (-3.00, 0)]
    sections.sweep(m, road, p["pier"],
                   lambda q: [(u, bearing + h - road.point(q, 0, 0)[1]) for u, h in cap],
                   start=s - .89, end=s + .89)
    # Flat chamfers make the boundary of the column easy to read from below.
    shaft = [(-.63, -1.02), (.63, -1.02), (.83, -.82), (.83, .82),
             (.63, 1.02), (-.63, 1.02), (-.83, .82), (-.83, -.82)]
    ring = [(x, z) for x, _, z in (spot(a, u, 0) for a, u in shaft)]
    m.prism(p["pier"], ring, footing, bearing - .96)
    m.box(p["curb"], spot(0, 0, footing + .19), (1.88, .38, 2.26), yaw)


def expansion_joint(m, p, road, s, *, sidewalks=False):
    edge = STREET.half_road + (.07 if sidewalks else 0)
    height = WALK_HEIGHT + .005 if sidewalks else .008
    for lo, hi, material in ((-.10, -.063, "metal"), (-.063, .063, "slot"), (.063, .10, "metal")):
        for side in (-1, 1):
            sections.band(m, road, p[material], s + lo, s + hi,
                          lambda q: (0, side * STREET.half_road), lambda q, u: road.surface_y(q, u) + .008)
            sections.band(m, road, p[material], s + lo, s + hi,
                          lambda q: (side * edge, side * (HALF_WIDTH - .37)),
                          lambda q, u: height)


def elevated_run(m, p, road, piers, footing):
    road_surface(m, p, road)
    deck(m, p, road)
    road_rails(m, p, road)
    for s in piers:
        pier(m, p, road, s, footing)


def build_rise(m, road):
    p = palette(m)
    piers = (42, 72, 102) if road.angle else (48, 82, 116)
    elevated_run(m, p, road, piers, -.45)
    # Solid approach until there is room for a free-standing bearing seat.
    def abutment(s):
        low = -.73 - road.level(s)
        return [(-5.65, low), (5.65, low), (5.65, -.59),
                (5.44, -.45), (-5.44, -.45), (-5.65, -.59)]
    sections.sweep(m, road, p["pier"], abutment, end=34)
    for s in (34, piers[1]):
        expansion_joint(m, p, road, s)


def build_span(m, road):
    p = palette(m)
    elevated_run(m, p, road, (3.5,), -HEIGHT - .45)
    expansion_joint(m, p, road, 3.5)


def shoulder(m, p, rows):
    for a, b in pairwise(rows):
        junctions.face(m, p["shoulder"], a.at(0, 0), b.at(0, 0), b.at(b.width, 0), a.at(a.width, 0))
        junctions.face(m, p["shoulder"], a.at(a.width, 0), b.at(b.width, 0),
                       b.at(b.width, BASE), a.at(a.width, BASE), normal=(a.nx, 0, a.nz))
        junctions.face(m, p["shoulder"], a.at(0, BASE), b.at(0, BASE),
                       b.at(b.width, BASE), a.at(a.width, BASE), normal=junctions.DOWN)


def cap_port(m, p, arm):
    for side in (-1, 1):
        w, edge = side * arm.profile.half_road, side * arm.profile.half_walk
        for u, v, material in ((0, w, "asphalt"), (w, edge, "shoulder")):
            junctions.face(m, p[material], arm.at(arm.length, u, BASE), arm.at(arm.length, v, BASE),
                           arm.road(arm.length, v), arm.road(arm.length, u),
                           normal=(arm.dx, 0, arm.dz))


def approach(m, p, arm, incoming=None, cap=True):
    """Ramp terminal. Use a stop bar on the incoming lane and no pedestrian crosswalk."""
    start, end = arm.tangent, arm.length
    profile = arm.profile
    if cap:
        cap_port(m, p, arm)
    for side in (-1, 1):
        w, edge = side * profile.half_road, side * profile.edge_line
        junctions.asphalt(m, p, arm.road(start, 0), arm.road(start, w), arm.road(end, w), arm.road(end, 0))
        shoulder(m, p, [arm.walk(s, side) for s in (start, end)])
        junctions.stripe(m, p["white"], arm, start, end, edge - .075, edge + .075)
        if incoming is None:
            u = side * .14
            junctions.stripe(m, p["yellow"], arm, start, end, u - .075, u + .075)
    if incoming is not False:
        right = profile.edge_line - .13 if incoming else -.27
        junctions.stripe(m, p["white"], arm, start + .60, start + .99, .13 - profile.edge_line, right)


def terminal(m, p, arms):
    centre = (0, .055, 0)
    for i, a in enumerate(arms):
        b = arms[(i + 1) % len(arms)]
        junctions.pave_throat(m, p, centre, a)
        rows = [a.walk(a.tangent, 1), b.walk(b.tangent, -1)]
        if a.dx * b.dx + a.dz * b.dz == 0:
            rows[1:1] = [junctions.corner(a, b, CORNER_RADIUS, j / 12) for j in range(1, 12)]
        for left, right in pairwise(rows):
            junctions.asphalt(m, p, centre, left.at(0, 0), right.at(0, 0))
        shoulder(m, p, rows)


def junction_rows(a, b):
    rows = [a.walk(a.length, 1), a.walk(a.tangent, 1)]
    if a.dx * b.dx + a.dz * b.dz == 0:
        rows.extend(junctions.corner(a, b, CORNER_RADIUS, i / 12) for i in range(1, 12))
    rows.extend((b.walk(b.tangent, -1), b.walk(b.length, -1)))
    return [(*r.at(r.width, 0), r.nx, r.nz) for r in rows]


def junction_deck(m, p, arms):
    outline = []
    for i, a in enumerate(arms):
        rows = junction_rows(a, arms[(i + 1) % len(arms)])
        outline.extend((x, z) for x, _, z, _, _ in rows)
        guardrail(m, p, rows)
    m.prism(p["curb"], outline, -.73, BASE)
    through = Alignment(STREET, 2 * THROUGH_ARM, origin=(0, 0, -THROUGH_ARM), bearing=90)
    spur = Alignment(STREET, BRANCH_ARM - 2.25, origin=(-BRANCH_ARM, 0, 0))
    box_girder(m, p, through)
    box_girder(m, p, spur)
    pier(m, p, through, THROUGH_ARM, -HEIGHT - .45)


LOWER = Alignment(STREET, NODE_DISTANCE - THROUGH_ARM + 32, origin=(-NODE_DISTANCE + THROUGH_ARM, 0, 0))
UPPER = Alignment(STREET, LOWER.length, origin=(0, HEIGHT, -32), bearing=90)
RAMP = CompactRamp(STREET, RAMP_RUN, -90, rise=HEIGHT,
                    origin=(-NODE_DISTANCE, 0, BRANCH_ARM), bearing=90)
LOWER_NODE = (-NODE_DISTANCE, 0, 0)
UPPER_NODE = (0, HEIGHT, NODE_DISTANCE)
LOWER_ARMS = (junctions.Arm(1, 0, STREET, TANGENT, THROUGH_ARM),
              junctions.Arm(0, 1, STREET, TANGENT, BRANCH_ARM),
              junctions.Arm(-1, 0, STREET, TANGENT, THROUGH_ARM))
UPPER_ARMS = (junctions.Arm(0, 1, STREET, TANGENT, THROUGH_ARM),
              junctions.Arm(-1, 0, STREET, TANGENT, BRANCH_ARM),
              junctions.Arm(0, -1, STREET, TANGENT, THROUGH_ARM))


def build_interchange(m):
    joints = ((LOWER.origin[0], 0, 0, 1, 0), (0, HEIGHT, -LOWER.origin[0], 0, 1),
              (-NODE_DISTANCE, 0, BRANCH_ARM, 0, 1), (-BRANCH_ARM, HEIGHT, NODE_DISTANCE, 1, 0))
    base = JoinedMesh(m, (0, 0, 0), joints)
    p = palette(base)
    lower_node = JoinedMesh(m, LOWER_NODE, joints)
    upper_node = JoinedMesh(m, UPPER_NODE, joints)
    for node, arms in ((lower_node, LOWER_ARMS), (upper_node, UPPER_ARMS)):
        for arm in arms:
            approach(node, p, arm)
        terminal(node, p, arms)
    junction_deck(upper_node, p, UPPER_ARMS)

    road_surface(base, p, LOWER)
    # The crossing itself spans 40 m between pier centres. Neither column
    # projects into the lower traffic lanes, shoulders or overhead clearance.
    elevated_run(base, p, UPPER, (12, 52, 83), -.45)
    build_rise(base, RAMP)
    for s in (12, 83):
        expansion_joint(base, p, UPPER, s)


def designs():
    category = "Эстакады и развязки"
    parts = {}
    for asset_id, title, road, make in (
        ("viaduct_rise_8", "Эстакада · подъём на 8 м", Alignment(STREET, 128, rise=HEIGHT), build_rise),
        ("viaduct_span_32", "Эстакада · пролёт 32 м", Alignment(STREET, 32), build_span),
    ):
        parts[asset_id] = (title, category, [road.port_at(end, "street") for end in (False, True)],
                           partial(make, road=road), {"routes": [light_route(road, "viaduct", HALF_WIDTH)]})

    lower = Alignment(STREET, END + 32, origin=(-END, 0, 0))
    upper = Alignment(STREET, END + 32, origin=(0, HEIGHT, -32), bearing=90)
    ports = [road.port_at(end, "street") for road in (lower, upper) for end in (False, True)]
    routes = [
        # Leave space for the bridge over the lower road and the two side mouths.
        light_route(lower, "road", HALF_WIDTH, end=END - 12, side=-1),
        light_route(lower, "road", HALF_WIDTH, start=28, end=END - 12, side=1),
        light_route(lower, "road", HALF_WIDTH, start=END + 12),
        {"kind": "tunnel", "points": [[-2, 0, 0], [2, 0, 0]],
         "half_width": HALF_WIDTH, "ceiling": HEIGHT + SOFFIT},
        light_route(upper, "viaduct", HALF_WIDTH, side=-1),
        light_route(upper, "viaduct", HALF_WIDTH, end=UPPER.length, side=1),
        light_route(RAMP, "viaduct", HALF_WIDTH),
    ]
    axes = [movement([ports[0]["at"], LOWER_NODE, ports[1]["at"]]),
            movement([ports[2]["at"], UPPER_NODE, ports[3]["at"]]),
            movement([LOWER_NODE, *axis(RAMP), UPPER_NODE])]
    parts["stack_interchange"] = ("Двухуровневая развязка с дуговым съездом", category, ports,
                                  build_interchange, {"routes": routes, "movement": axes,
                                                      "legacy_extensions": [112 - END, 0, 0, 112 - END]})
    return parts
