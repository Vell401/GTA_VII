"""Side-running Ocean Line guideways and the Marea cut-and-cover road tunnel."""
from functools import partial
from math import ceil, cos, floor, radians, sin, tau

from architecture.geometry import polygon
from roads.profile import AVENUE, BASE, STREET, WALK_HEIGHT, materials
from roads.sections import Road, band, carriageway, ease, grate, markings, paving_joints, sweep


class Alignment(Road):
    def stations(self, a, b):
        # Straight meshes can also be bent in the workshop. Pavement, longitudinal
        # framing and handrails all need intermediate rings, even on a flat tangent.
        step = 1 if self.angle else 2
        return [a, *(i * step for i in range(floor(a / step) + 1, ceil(b / step))), b]


GUIDE_AXIS = 10.75
TRACK_SPACING = 2.45       # Ocean Line uses two 0.97 m beams, 4.90 m on centre.
TRACK_TOP = 11.50          # Above the street datum, including the beam itself.
VERGE_EDGE = 12.45
RAIL_START = "avenue_rail_start"
RAIL_END = "avenue_rail_end"
TUNNEL = "street_tunnel"
PORTAL_X = 92
WALL_IN = STREET.half_walk
WALL_OUT = WALL_IN + .52
ROOF_TOP = 6.08
SOFFIT = ((-WALL_IN, 3.10), (-5.76, 4.35), (-4.75, 5.08), (-3.10, 5.39),
          (0, 5.52), (3.10, 5.39), (4.75, 5.08), (5.76, 4.35), (WALL_IN, 3.10))
LAMP_OFFSET = 5.67
LAMP_HEIGHT = 4.05
LAMP_TILT = radians(32)


def palette(m):
    p = materials(m)
    p["pier"] = m.mat("Salt washed pier concrete", "#c5c6b7", .85, finish="concrete")
    p["iron"] = m.mat("Storm drain iron", "#5a605b", .80, .38)
    p["slot"] = m.mat("Inset drain shadow", "#2a302f", .91)
    p["enamel"] = m.mat("Ocean teal vitreous enamel", "#28877e", .38, .20)
    p["amber"] = m.mat("Traffic amber reflector", "#f0aa4f", .36, .12, emission=.12)
    return p


def street_surface(m, road, p):
    tunnel = road.start == STREET
    carriageway(m, road, p, shoulders=tunnel)
    markings(m, road, p)
    for side in (-1, 1):
        if not tunnel:
            paving_joints(m, road, p, side)
        for s in range(6 if side > 0 else 14, road.length, 32):
            grate(m, road, p, s, side)


def rect(left, right, bottom, top):
    return [(left, bottom), (right, bottom), (right, top), (left, top)]


def strip(m, road, material, left, right, bottom, top, start, end):
    sweep(m, road, material, lambda s: rect(left, right, bottom, top), start=start, end=end)


def tube(m, road, material, offset, height, radius, start, end):
    circle = [(offset + radius * cos(tau * i / 8), height + radius * sin(tau * i / 8)) for i in range(8)]
    sweep(m, road, material, lambda s: circle, start=start, end=end)


def block(m, road, material, station, offset, height, size):
    m.box(material, road.point(station, offset, height), size, -road.angle * station / road.length)


def swept_outline(m, road, material, outline, start, end):
    # A fan across a concave U-shaped headwall would close the carriageway.
    contour, cap = polygon(outline)
    previous = None
    for s in road.stations(start, end):
        ring = [road.point(s, u, h) for u, h in contour]
        if previous is None:
            for a, b, c in cap:
                m.tri(material, ring[a], ring[b], ring[c])
        else:
            for j in range(len(ring)):
                i = j - 1
                m.quad(material, previous[i], ring[i], ring[j], previous[j])
        previous = ring
    for a, b, c in cap:
        m.tri(material, previous[c], previous[b], previous[a])


def sample_route(road, kind, half_width, start, end, **settings):
    stations = [start, *(s for s in range(4, road.length, 4) if start < s < end), end]
    return {"kind": kind, "half_width": half_width,
            "points": [[round(v, 6) for v in road.point(s, 0, 0)] for s in stations], **settings}


def guide_verge(m, road, p, start, end):
    edge = AVENUE.half_walk
    avenue_start = start > 0
    avenue_end = end < road.length
    first = 2 if avenue_start else 0
    last = road.length - 2 if avenue_end else road.length

    def outside(s):
        factor = 1.0
        if avenue_start:
            factor = ease((s - first) / 12)
        if avenue_end:
            factor = ease((last - s) / 12)
        return edge + (VERGE_EDGE - edge) * factor

    def ring(s):
        return [road.point(s, u, h) for u, h in rect(edge, outside(s), BASE, WALK_HEIGHT)]

    previous = ring(first)
    for s in road.stations(first, last)[1:]:
        current = ring(s)
        # Bottom, outside and top meet the existing sidewalk. At the tapered
        # nose one triangle collapses and Model.tri discards it.
        for i in range(3):
            m.tri(p["walk"], previous[i], current[i], current[i + 1])
            m.tri(p["walk"], previous[i], current[i + 1], previous[i + 1])
        previous = current
    for s, cap in ((first, ring(first)), (last, previous[::-1])):
        if outside(s) > edge:
            m.quad(p["walk"], *cap)
    for s in range(2, road.length, 4):
        if first < s < last:
            band(m, road, p["joint"], s - .014, s + .014, lambda x: (edge, outside(x)),
                 lambda x, u: WALK_HEIGHT + .004)


def guide_girder(m, road, p, side, start, end):
    u = GUIDE_AXIS + side * TRACK_SPACING
    section = [(-.405, -1.02), (.405, -1.02), (.485, -.92), (.485, -.045),
               (.44, 0), (-.44, 0), (-.485, -.045), (-.485, -.92)]
    sweep(m, road, p["pier"], lambda s: [(u + z, TRACK_TOP + h) for z, h in section],
          start=start, end=end)
    strip(m, road, p["iron"], u - .40, u + .40, TRACK_TOP, TRACK_TOP + .012, start, end)
    trim = u + side * .49
    strip(m, road, p["white"], trim - .04, trim + .04, TRACK_TOP - .325, TRACK_TOP - .155, start, end)

    def bottom(s):
        distance = abs((s % 32) - 16)
        return TRACK_TOP - 1.60 - .36 * max(0, 1 - distance / 6)

    sweep(m, road, p["pier"], lambda s: rect(u - .40, u + .40, bottom(s), TRACK_TOP - 1.015),
          start=start, end=end)
    sweep(m, road, p["curb"], lambda s: [(u - .47, bottom(s) - .12), (u + .47, bottom(s) - .12),
                                          (u + .525, bottom(s) - .065), (u + .525, bottom(s) + .025),
                                          (u - .525, bottom(s) + .025), (u - .525, bottom(s) - .065)],
          start=start, end=end)


def guide_bent(m, road, p, s):
    u = GUIDE_AXIS
    footprint = [(-.86, -.85), (.86, -.85), (1.04, -.67), (1.04, .67),
                 (.86, .85), (-.86, .85), (-1.04, .67), (-1.04, -.67)]
    outline = [road.point(s + x, u + z, 0)[::2] for x, z in footprint]
    m.prism(p["pier"], outline, WALK_HEIGHT - .025, .59)
    m.cyl(p["pier"], road.point(s, u, (TRACK_TOP - 3.32 + .57) / 2), .73,
          TRACK_TOP - 3.32 - .57, segments=16, top_radius=.79)
    m.cyl(p["enamel"], road.point(s, u, 2.86), .763, .17, segments=16)
    corbel = [(-.67, -3.48), (.67, -3.48), (2.78, -2.76), (3.03, -2.64),
              (3.03, -2.42), (-3.03, -2.42), (-3.03, -2.64), (-2.78, -2.76)]
    sweep(m, road, p["pier"], lambda x: [(u + v, TRACK_TOP + h) for v, h in corbel],
          start=s - .88, end=s + .88)
    for side in (-1, 1):
        center = u + side * TRACK_SPACING
        for material, height, size in ((p["curb"], -2.355, (1.71, .17, 1.27)),
                                       (p["slot"], -2.21, (1.31, .14, .87)),
                                       (p["metal"], -2.11, (1.49, .08, 1.01))):
            block(m, road, material, s, center, TRACK_TOP + height, size)
    block(m, road, p["drain"], s, u - .765, 1.48, (.74, 1.05, .24))
    block(m, road, p["metal"], s, u - .901, 1.48, (.65, .95, .045))
    for h in (1.68, 1.75, 1.82):
        block(m, road, p["slot"], s, u - .929, h, (.46, .027, .025))
    block(m, road, p["drain"], s + .22, u - .946, 1.37, (.045, .15, .043))


def guide_walk(m, road, p, start, end):
    u, y = GUIDE_AXIS, TRACK_TOP
    strip(m, road, p["steel"], u - .605, u + .605, y + .34, y + .54, start, end)
    strip(m, road, p["drain"], u - .33, u + .33, y - .98, y - .69, start, end)
    for side in (-1, 1):
        for h, radius in ((1.51, .045), (1.08, .027)):
            tube(m, road, p["metal"], u + side * .55, y + h, radius, start, end)
    for s in range(2, road.length, 4):
        if start < s < end:
            for side in (-1, 1):
                block(m, road, p["metal"], s, u + side * .55, y + 1.015, (.085, .98, .075))
    for s in range(4, road.length, 8):
        if start + .20 < s < end - .20:
            block(m, road, p["steel"], s, u, y - 1.06, (.28, .26, 5.34))
            block(m, road, p["steel"], s, u, y - .28, (.23, 1.44, .45))
            for side in (-1, 1):
                m.beam(p["drain"], road.point(s, u + side * .23, y + .34),
                       road.point(s, u + side * 1.59, y - .96), .105)


def guide_terminal(m, road, p, tip, direction):
    # The guide beams continue past the buffer faces. The central staff walkway
    # closes with a transverse railing just short of the exposed end.
    u, y = GUIDE_AXIS, TRACK_TOP
    end = tip + direction * .22
    for h in (1.08, 1.51):
        block(m, road, p["metal"], end, u, y + h, (.085, .075, 1.18))
    for side in (-1, 1):
        block(m, road, p["metal"], end, u + side * .55, y + 1.015, (.085, .99, .075))
        rail = u + side * TRACK_SPACING
        anchor, nose = tip + direction * .55, tip + direction * 2.53
        block(m, road, p["drain"], (anchor + nose) / 2, rail, y + .11, (2.39, .21, .87))
        for edge in (-.26, .26):
            m.beam(p["steel"], road.point(anchor, rail + edge, y + .19),
                   road.point(nose, rail + edge, y + .94), .16, .20)
        block(m, road, p["drain"], nose, rail, y + .72, (.32, 1.01, .87))
        block(m, road, p["amber"], nose + direction * .184, rail, y + .83, (.065, .32, .75))
    board = tip + direction * .28
    block(m, road, p["drain"], board, u, y - 1.14, (.48, .73, 5.62))
    m.sign("OCEAN LINE", road.point(board - direction * .254, u, y - 1.14),
           3.89, .35, 90 * direction)


def monorail(road, start, end, m):
    p = palette(m)
    street_surface(m, road, p)
    guide_verge(m, road, p, start, end)
    for side in (-1, 1):
        guide_girder(m, road, p, side, start, end)
    guide_walk(m, road, p, start, end)
    for s in range(16, road.length, 32):
        guide_bent(m, road, p, s)
    if start:
        guide_terminal(m, road, p, start, 1)
    if end < road.length:
        guide_terminal(m, road, p, end, -1)


def bore(inset=0, bottom=BASE):
    skin = [(u * (WALL_IN - inset) / WALL_IN, h - inset) for u, h in SOFFIT]
    return [(-WALL_IN + inset, bottom), *skin, (WALL_IN - inset, bottom)]


def shell_profile(width, top, inset=0):
    return [(-width, BASE), *bore(inset), (width, BASE), (width, top), (-width, top)]


def arch_rib(m, road, p, s):
    edge = bore(.105, .002) + bore(0, .002)[::-1]
    swept_outline(m, road, p["curb"], edge, s - .13, s + .13)
    joint = bore(.018, .005) + bore(0, .005)[::-1]
    swept_outline(m, road, p["joint"], joint, s + .14, s + .195)


def tunnel_guides(m, road, p, start):
    # A service handrail, a teal enamel course and amber studs follow the grade
    # on both emergency shoulders. Keep the shallow ends of the retaining wings bare.
    for side in (-1, 1):
        sweep(m, road, p["enamel"], lambda s: rect(WALL_IN - .055, WALL_IN + .005, .42, .76),
              side=side, start=start)
        tube(m, road, p["metal"], side * (WALL_IN - .215), 1.08, .035, start, road.length)
        for s in range(2, road.length, 4):
            if s < start:
                continue
            block(m, road, p["drain"], s, side * (WALL_IN - .10), 1.025, (.065, .075, .23))
            block(m, road, p["amber"], s, side * (WALL_IN - .069), .59, (.22, .066, .035))


def call_box(m, road, p, s, side):
    u = WALL_IN - .17
    block(m, road, p["drain"], s, side * u, 1.93, (.60, .85, .27))
    block(m, road, p["enamel"], s, side * (u - .15), 1.94, (.54, .77, .05))
    block(m, road, p["amber"], s, side * (u - .185), 1.78, (.155, .13, .06))
    m.sign("SOS", road.point(s, side * (u - .181), 2.10), .39, .16,
           (0 if side > 0 else 180) - road.angle * s / road.length)


def tunnel_lamp(m, road, p, s, side):
    # Longitudinal extrusions keep the diffuser parallel to the grade and bank
    # its lower face inward. The light marker uses this same optical normal.
    lateral = (cos(LAMP_TILT), -side * sin(LAMP_TILT))
    up = (side * sin(LAMP_TILT), cos(LAMP_TILT))

    def tilted(width, lower, upper):
        return [(side * LAMP_OFFSET + lateral[0] * u + up[0] * h,
                 LAMP_HEIGHT + lateral[1] * u + up[1] * h)
                for u, h in rect(-width / 2, width / 2, lower, upper)]

    for dx in (-.48, .48):
        block(m, road, p["metal"], s + dx, side * 5.65, 4.41, (.095, .48, .095))
    sweep(m, road, p["drain"], lambda x: tilted(.40, .045, .205), start=s - .76, end=s + .76)
    sweep(m, road, p["lens"], lambda x: tilted(.292, 0, .050), start=s - .664, end=s + .664)


def optics(road, start):
    # Keep the 8 m rhythm and handedness through the lower portal joint.
    for s in range(4, road.length, 8):
        if s >= start + 2:
            yield s, (1 if (s // 8) % 2 == 0 else -1)


def tunnel_lights(road, start):
    lights = []
    for s, side in optics(road, start):
        angle = radians(road.angle) * s / road.length
        # A portal luminaire is also pitched by the local road grade.
        grade = (road.level(s + .01) - road.level(s - .01)) / .02
        along = cos(LAMP_TILT) * grade
        across = -side * sin(LAMP_TILT)
        length = (1 + along * along) ** .5
        beam = ((along * cos(angle) - across * sin(angle)) / length, -cos(LAMP_TILT) / length,
                (along * sin(angle) + across * cos(angle)) / length)
        center = road.point(s, side * LAMP_OFFSET, LAMP_HEIGHT)
        lights.append({"at": [round(c + .055 * v, 6) for c, v in zip(center, beam)],
                       "beam": [round(v, 6) for v in beam]})
    return lights


def portal_wings(m, road, p):
    start = 4
    for side in (-1, 1):
        def wall(s):
            top = WALK_HEIGHT + .23 * ease((s - start) / 10) - road.level(s)
            return rect(WALL_IN, WALL_OUT, BASE, top)

        def coping(s):
            top = wall(s)[2][1]
            return [(WALL_IN - .028, top - .052), (WALL_OUT + .035, top - .052),
                    (WALL_OUT + .035, top + .048), (WALL_OUT - .013, top + .092),
                    (WALL_IN + .021, top + .092), (WALL_IN - .028, top + .047)]

        sweep(m, road, p["pier"], wall, side=side, start=start, end=PORTAL_X)
        sweep(m, road, p["curb"], coping, side=side, start=start, end=PORTAL_X)
        guard_u = side * (WALL_OUT - .20)
        for h, radius in ((.80, .029), (1.16, .046)):
            circle = [(guard_u + radius * cos(i * tau / 8), h + radius * sin(i * tau / 8)) for i in range(8)]
            sweep(m, road, p["metal"], lambda s: [(u, y - road.level(s)) for u, y in circle],
                  start=14, end=PORTAL_X)
        for s in range(14, PORTAL_X, 3):
            block(m, road, p["drain"], s, guard_u, .816 - road.level(s), (.083, .71, .09))
        for s in range(22, PORTAL_X, 6):
            top = wall(s)[2][1]
            height = top - WALK_HEIGHT - .09
            block(m, road, p["joint"], s, side * (WALL_IN - .006), WALK_HEIGHT + height / 2,
                  (.036, height, .025))


def headwall(m, road, p):
    x = PORTAL_X
    top = .56 - road.level(x)
    swept_outline(m, road, p["curb"], shell_profile(WALL_OUT + .24, top, .095), x - .56, x + .74)
    # The front brow, nameboard and clearance plate face the driver descending the cut.
    strip(m, road, p["steel"], -WALL_OUT - .33, WALL_OUT + .33, top - .21, top + .015, x - .71, x + .68)
    for u, text, width, height in ((0, "MAREA TUNNEL", 4.28, .45), (4.85, "4.8 M", .94, .36)):
        block(m, road, p["drain"], x - .588, u, 6.06, (.085, height + .15, width + .26))
        m.sign(text, road.point(x - .644, u, 6.06), width, height, 90)
    for side in (-1, 1):
        for h in (1.65, 1.95, 2.25):
            block(m, road, p["amber"], x - .577, side * (WALL_IN + .19), h, (.066, .12, .29))


def tunnel(road, start, m):
    p = palette(m)
    p["lens"] = m.mat("Marea sealed tunnel diffuser", "#ffedcb", .32, emission=.85)
    street_surface(m, road, p)
    if start:
        portal_wings(m, road, p)
        headwall(m, road, p)
    swept_outline(m, road, p["pier"], shell_profile(WALL_OUT, ROOF_TOP), start, road.length)
    tunnel_guides(m, road, p, 28 if start else 0)
    for s in range(start + 8, road.length, 16):
        arch_rib(m, road, p, s)
    for s in range(start + 16, road.length, 32):
        call_box(m, road, p, s, -1)
    for s, side in optics(road, start):
        tunnel_lamp(m, road, p, s, side)


def designs():
    parts = {}
    for key, title, length, angle, start, end in (
            ("avenue_monorail_entry", "Проспект · начало монорельса", 32, 0, 12, 32),
            ("avenue_monorail_straight_32", "Проспект · монорельс сбоку, 32 м", 32, 0, 0, 32),
            ("avenue_monorail_curve_left_45", "Монорельс · дуга 45° влево", 64, -45, 0, 64),
            ("avenue_monorail_curve_right_45", "Монорельс · дуга 45° вправо", 64, 45, 0, 64),
            ("avenue_monorail_exit", "Проспект · окончание монорельса", 32, 0, 0, 20)):
        road = Alignment(AVENUE, length, angle=angle)
        ports = road.ports()
        if start == 0:
            ports[0].update(profile=RAIL_START, mate=RAIL_END)
        if end == length:
            ports[1].update(profile=RAIL_END, mate=RAIL_START)
        route = sample_route(road, "rail_road", AVENUE.half_walk, 0, length, side=-1)
        parts[key] = (title, "Монорельс", ports, partial(monorail, road, start, end), {"routes": [route]})

    for key, title, road, start in (
            ("street_tunnel_portal", "Мареа · съезд под землю и выезд", Alignment(STREET, 120, rise=-8), PORTAL_X),
            ("street_tunnel_straight_32", "Тоннель · крытая прямая 32 м", Alignment(STREET, 32), 0),
            ("street_tunnel_curve_left_45", "Тоннель · дуга 45° влево", Alignment(STREET, 32, -45), 0),
            ("street_tunnel_curve_right_45", "Тоннель · дуга 45° вправо", Alignment(STREET, 32, 45), 0)):
        ports = road.ports()
        ports[1]["profile"] = TUNNEL
        routes, extras = [], {}
        if start:
            routes.append(sample_route(road, "road", STREET.half_walk, 0, start, side=-1))
            # The cut edges run inside the retaining wall and behind the portal brow.
            outer = (WALL_IN + WALL_OUT) / 2
            extras["cuts"] = [[[4, -outer], [start, -outer], [start, outer], [4, outer]]]
        else:
            ports[0]["profile"] = TUNNEL
        routes.append(sample_route(road, "tunnel", STREET.half_walk, start, road.length))
        extras.update(routes=routes, lights=tunnel_lights(road, start))
        parts[key] = (title, "Тоннели", ports, partial(tunnel, road, start), extras)
    return parts
