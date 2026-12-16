"""Northspan diamond. The lower street keeps its two through lanes at grade."""
from math import atan2, cos, sin

from architecture.geometry import Model
from roads import interchanges as bridge, junctions, sections
from roads.paths import Alignment, light_route
from roads.profile import BASE, STREET, RoadProfile


HEIGHT = bridge.HEIGHT
HALF_X, HALF_Z = 184, 84
NODE_Z, ARM = 62, 14
RUN = bridge.RAMP_RUN
SPLIT_X = ARM + RUN
SHOULDER = STREET.half_walk - STREET.half_road
SLIP = RoadProfile(2.20, 2.20 + SHOULDER, 1.85)
SPLIT_Z = STREET.half_walk + SLIP.half_walk
RADIUS = bridge.CORNER_RADIUS


class Run(Alignment):
    # Fixed assemblies never bend in the workshop. Keep 8 m panels on flats.
    stations = sections.Road.stations


class SlipRoad(Run):
    """Stationed by the horizontal run toward the bridge, with level tangents."""
    def level(self, s):
        return bridge.compact_grade(s, self.length)

    def stations(self, a, b):
        return [s for s in super().stations(a, b)
                if s in (a, b) or s <= 16 or s >= self.length - 16 or s % 4 == 0]

    def heading(self, s):
        t = s / self.length
        return atan2((NODE_Z - SPLIT_Z) * 6 * t * (1 - t) / self.length, -1)

    def point(self, s, u, h):
        # Joints, grates and bearing seats follow the same chords as the deck.
        step = 2 if s <= 16 or s >= self.length - 16 else 4
        if s % step:
            t = s % step / step
            start = s - s % step
            a, b = self.point(start, u, h), self.point(start + step, u, h)
            return tuple(x + (y - x) * t for x, y in zip(a, b))
        a = self.heading(s)
        z = SPLIT_Z + (NODE_Z - SPLIT_Z) * sections.ease(s / self.length)
        return SPLIT_X - s - u * sin(a), self.level(s) + h, z + u * cos(a)


RAMP = SlipRoad(SLIP, RUN, rise=HEIGHT)
LOWER = Run(STREET, 2 * SPLIT_X, origin=(-SPLIT_X, 0, 0))
UPPER = Run(STREET, 2 * (NODE_Z - ARM), origin=(0, HEIGHT, ARM - NODE_Z), bearing=90)


class Quadrant(Model):
    """Mirror the same shoulder and girder seams, including winding and smooth normals."""
    def __init__(self, owner, sx, sz):
        self.owner, self.materials, self.lettering = owner, owner.materials, owner.lettering
        self.sx, self.sz = sx, sz

    def _face(self, mat, points, uvs=None, normals=None):
        def reflect(values):
            return [(self.sx * x, y, self.sz * z) for x, y, z in values]
        points = reflect(points)
        if normals:
            normals = reflect(normals)
        if self.sx != self.sz:
            points.reverse()
            if uvs:
                uvs = uvs[::-1]
            if normals:
                normals.reverse()
        self.owner._face(mat, points, uvs, normals)


def widening(s):
    # First add a full auxiliary lane, then open a painted gore between lanes.
    width = sections.ease((s - 4) / 28)
    inner = STREET.half_road + 2 * SHOULDER * sections.ease((s - 32) / 22)
    return inner, inner + 2 * SLIP.half_road * width


def grade_lane(m, p, uphill):
    arm = junctions.Arm(1, 0, STREET, 0, HALF_X)
    w = STREET.half_road
    junctions.asphalt(m, p, arm.road(SPLIT_X, 0), arm.road(HALF_X, 0),
                      arm.road(HALF_X, w), arm.road(SPLIT_X, w))
    junctions.stripe(m, p["yellow"], arm, SPLIT_X, HALF_X, .065, .215)
    edge = STREET.edge_line
    junctions.stripe(m, p["white"], arm, SPLIT_X, HALF_X - 32, edge - .075, edge + .075)
    for s in (10, 18, 26):
        junctions.stripe(m, p["white"], arm, HALF_X - s - 3, HALF_X - s, edge - .075, edge + .075)

    # The separator grows from the existing asphalt edge, so neither the
    # pavement nor its collision mesh has an internal wall across the merge.
    rows = []
    for s in range(0, HALF_X - SPLIT_X + 1, 2):
        x = HALF_X - s
        inner, outer = widening(s)
        half = (outer - inner) / 2
        rows.append(junctions.WalkRow(x, outer, 0, 1, SHOULDER))
        ring = [(x, 0, w), (x, 0, inner), (x, .055 * half / SLIP.half_road, inner + half),
                (x, 0, outer)]
        if s:
            if s > 32:
                junctions.asphalt(m, p, prev[0], ring[0], ring[1], prev[1])
            if s > 4:
                for j in (1, 2):
                    junctions.asphalt(m, p, prev[j], ring[j], ring[j + 1], prev[j + 1])
            for idx, offset in ((3, -.35), (1, .35)):
                if idx == 1 and s <= 32:
                    continue
                a, _, b = prev[idx]
                z = ring[idx][2]
                junctions.face(m, p["white"], (a, .025, b + offset - .075),
                               (a, .025, b + offset + .075), (x, .025, z + offset + .075),
                               (x, .025, z + offset - .075))
        prev = ring
    bridge.shoulder(m, p, rows)
    for s in (40, 43, 46, 49, 52, 55):
        x = HALF_X - s
        z = widening(s)[0] - .18
        mid = (w + z) / 2
        tip = x + (.68 if uphill else -.68)
        for side in (w + .18, z):
            junctions.face(m, p["white"], (x, .015, side), (x - .35, .015, side),
                           (tip - .35, .015, mid), (tip, .015, mid))


def ramp_girder(m, p, road):
    section = [(-2.25, bridge.SOFFIT), (2.25, bridge.SOFFIT), (4.39, -.54),
               (4.39, -.43), (-4.39, -.43), (-4.39, -.54)]
    sections.sweep(m, road, p["steel"], lambda s: section)


def slip_road(m, p, uphill):
    top = (ARM, HEIGHT, NODE_Z, 1, 0)
    road = bridge.JoinedMesh(m, (0, 0, 0), ((SPLIT_X, 0, SPLIT_Z, 1, 0), top))
    # The rail starts here, so its exposed lower end still needs a cap.
    parapet = bridge.JoinedMesh(m, (0, 0, 0), (top,))
    sections.carriageway(road, RAMP, p, shoulders=True)
    for side in (-1, 1):
        sections.stripe(m, RAMP, p["white"], 0, RUN, lambda s: side * SLIP.edge_line, .15)
        for s in range(10 if side > 0 else 26, RUN, 32):
            sections.grate(m, RAMP, p, s, side)
        rail = []
        for s in RAMP.stations(0, RUN):
            a = RAMP.heading(s)
            rail.append((*RAMP.point(s, side * SLIP.half_walk, 0), -side * sin(a), side * cos(a)))
        bridge.guardrail(parapet, p, rail)
    arrow = [(-2, -.15), (.48, -.15), (.24, -.77), (2, 0), (.24, .77), (.48, .15), (-2, .15)]
    for s in (10, RUN / 2, RUN - 10):
        sections.road_patch(m, RAMP, p["white"], [(s + (a if uphill else -a), u) for a, u in arrow], .025)

    ramp_girder(road, p, RAMP)
    fascia = [(-4.69, -.53), (4.69, -.53), (4.90, -.38), (4.90, BASE), (-4.90, BASE), (-4.90, -.38)]
    sections.sweep(road, RAMP, p["curb"], lambda s: fascia)

    def abutment(s):
        bottom = -.73 - RAMP.level(s)
        return [(-4.24, bottom), (4.24, bottom), (4.24, -.58), (4.08, -.45), (-4.08, -.45), (-4.24, -.58)]
    sections.sweep(road, RAMP, p["pier"], abutment, end=34)
    for s in (42, 70, 98):
        bridge.pier(m, p, RAMP, s, -.45)


def upper_node(m, p, side):
    z = side * NODE_Z
    joints = ((0, HEIGHT, z - side * ARM, 0, 1),)
    node = bridge.JoinedMesh(m, (0, HEIGHT, z), joints)
    arms = [junctions.Arm(1, 0, SLIP, STREET.half_road + RADIUS, ARM),
            junctions.Arm(0, 1, STREET, SLIP.half_road + RADIUS, HALF_Z - NODE_Z if side > 0 else ARM),
            junctions.Arm(-1, 0, SLIP, STREET.half_road + RADIUS, ARM),
            junctions.Arm(0, -1, STREET, SLIP.half_road + RADIUS, HALF_Z - NODE_Z if side < 0 else ARM)]
    bridge.terminal(node, p, arms)
    outline = []
    for i, a in enumerate(arms):
        b = arms[(i + 1) % 4]
        if a.dx:
            bridge.approach(node, p, a, incoming=a.dx != side, cap=False)
            ramp_girder(node, p, Run(SLIP, ARM - 2.25, origin=(2.25 * a.dx, 0, 0),
                                     bearing=0 if a.dx > 0 else 180))
        else:
            bridge.approach(node, p, a)
        rows = bridge.junction_rows(a, b)
        bridge.guardrail(node, p, rows)
        outline.extend((x, z) for x, _, z, _, _ in rows)
    # The slab projects below the adjacent fascia. Keep its short end faces.
    m.prism(p["curb"], [(x, z + dz) for x, dz in outline], HEIGHT - .73, HEIGHT + BASE)
    through = Run(STREET, arms[1].length + arms[3].length, origin=(0, 0, -arms[3].length), bearing=90)
    bridge.box_girder(node, p, through)
    bridge.pier(node, p, through, arms[3].length, -HEIGHT - .45)


def build(m):
    p = bridge.palette(m)
    joints = tuple((side * SPLIT_X, 0, 0, 1, 0) for side in (-1, 1))
    joints += tuple((0, HEIGHT, side * (NODE_Z - ARM), 0, 1) for side in (-1, 1))
    base = bridge.JoinedMesh(m, (0, 0, 0), joints)
    bridge.road_surface(base, p, LOWER)
    bridge.elevated_run(base, p, UPPER, (10, 30, 66, 86), -.45)
    for s in (10, 86):
        bridge.expansion_joint(base, p, UPPER, s)
    for sx in (-1, 1):
        bridge.cap_port(m, p, junctions.Arm(sx, 0, STREET, 0, HALF_X))
        upper_node(m, p, sx)
        for sz in (-1, 1):
            quadrant = Quadrant(m, sx, sz)
            grade_lane(quadrant, p, sx != sz)
            slip_road(quadrant, p, sx != sz)


def movement():
    merge = HALF_X - 8
    yield bridge.movement([(x, 0, 0) for x in (-HALF_X, -merge, merge, HALF_X)])
    yield bridge.movement([(0, HEIGHT, z) for z in (-HALF_Z, -NODE_Z, NODE_Z, HALF_Z)])
    branch = []
    for s in range(8, HALF_X - SPLIT_X, 2):
        offset = sum(widening(s)) / 2 * sections.ease((s - 8) / 24)
        branch.append((HALF_X - s, 0, offset))
    branch.extend(bridge.axis(RAMP))
    branch.append((0, HEIGHT, NODE_Z))
    for sx in (-1, 1):
        for sz in (-1, 1):
            points = [(sx * x, y, sz * z) for x, y, z in branch]
            yield bridge.movement(points if sx != sz else points[::-1], SLIP.half_road, True)


def designs():
    lower = Run(STREET, 2 * HALF_X, origin=(-HALF_X, 0, 0))
    upper = Run(STREET, 2 * HALF_Z, origin=(0, HEIGHT, -HALF_Z), bearing=90)
    ports = [road.port_at(end, "street") for road in (lower, upper) for end in (False, True)]
    routes = [{"kind": "tunnel", "points": [[-2, 0, 0], [2, 0, 0]],
               "half_width": STREET.half_walk, "ceiling": HEIGHT + bridge.SOFFIT},
              light_route(upper, "viaduct", STREET.half_walk, start=HALF_Z - NODE_Z + 9, end=HALF_Z + NODE_Z - 9)]
    for sx in (-1, 1):
        routes.append(light_route(Run(STREET, HALF_Z - NODE_Z, origin=(0, HEIGHT, sx * NODE_Z),
                                      bearing=sx * 90), "viaduct", STREET.half_walk, start=9))
        stations = range(0, HALF_X - SPLIT_X + 1, 2)
        routes.append({"kind": "road", "points": [[sx * (HALF_X - s), 0, 0] for s in stations],
                       "widths": [widening(s)[1] + SHOULDER for s in stations], "half_width": STREET.half_walk})
        routes.append({"kind": "road", "points": [[sx * (SPLIT_X - 1), 0, 0], [sx * 12, 0, 0]],
                       "half_width": STREET.half_walk})
        for sz in (-1, 1):
            route = light_route(RAMP, "viaduct", SLIP.half_walk, side=-sx * sz)
            route["points"] = [[sx * x, y, sz * z] for x, y, z in route["points"]]
            routes.append(route)
    extras = {"routes": routes, "movement": list(movement()),
              "legacy_extensions": [208 - HALF_X] * 2 + [96 - HALF_Z] * 2}
    return {"diamond_interchange": ("Развязка · ромб", "Эстакады и развязки", ports, build, extras)}
