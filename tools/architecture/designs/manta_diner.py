"""Manta, a boomerang coffee shop beneath a folded porcelain-enamel canopy."""

from math import atan2, cos, degrees, hypot, radians, sin, tau


TITLE = "Закусочная Manta"
CATEGORY = "Магазин"


class Bay:
    """Measure along a facade (u) and inwards from its face (v)."""

    def __init__(self, model, start, end):
        self.m = model
        self.x, self.z = start
        dx, dz = end[0] - self.x, end[1] - self.z
        self.length = hypot(dx, dz)
        self.tx, self.tz = dx / self.length, dz / self.length
        self.yaw = -degrees(atan2(dz, dx))

    def p(self, u, y, v):
        return self.x + u * self.tx - v * self.tz, y, self.z + u * self.tz + v * self.tx

    def box(self, mat, u, y, v, w, h, d):
        self.m.box(mat, self.p(u, y, v), (w, h, d), self.yaw)

    def rod(self, mat, a, b, w, d=None):
        self.m.beam(mat, self.p(*a), self.p(*b), w, d)

    def slab(self, mat, outline, bottom, top):
        points = [self.p(u, 0, v) for u, v in outline]
        self.m.prism(mat, [(x, z) for x, _, z in points], bottom, top)

    def face(self, mat, outline, v0, v1):
        """Extrude a convex elevation through the bay, independent of its rotation."""
        ring = list(outline)
        if sum(a[0]*b[1] - a[1]*b[0] for a, b in zip(ring, ring[1:] + ring[:1])) < 0:
            ring.reverse()
        front = [self.p(u, y, v0) for u, y in ring]
        back = [self.p(u, y, v1) for u, y in ring]
        for i in range(1, len(ring) - 1):
            self.m.tri(mat, front[0], front[i+1], front[i])
            self.m.tri(mat, back[0], back[i], back[i+1])
        for i in range(len(ring)):
            self.m.quad(mat, front[i-1], front[i], back[i], back[i-1])

    def pane(self, mat, u0, u1, y0, h0, h1, v=0):
        self.m.quad(mat, self.p(u0, y0, v), self.p(u0, h0, v),
                    self.p(u1, h1, v), self.p(u1, y0, v))


def interpolate(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def round_rect(u0, u1, v0, v1, radius):
    points = []
    for u, v, start in ((u1-radius, v0+radius, -90), (u1-radius, v1-radius, 0),
                        (u0+radius, v1-radius, 90), (u0+radius, v0+radius, 180)):
        for j in range(5):
            angle = radians(start + j * 22.5)
            points.append((u + radius * cos(angle), v + radius * sin(angle)))
    return points


def build(m):
    mint = m.mat("Surf mist baked enamel", "#a2d9c6", .39, .24)
    sea = m.mat("Lagoon structural steel", "#2d6869", .43, .40)
    enamel = m.mat("Tangerine porcelain", "#e57743", .36, .20)
    ivory = m.mat("Custard laminate", "#f4e3bf", .32)
    chrome = m.mat("Satin polished nickel", "#d0d9d4", .24, .73)
    iron = m.mat("Graphite hardware", "#344749", .48, .43)
    wood = m.mat("Honey fir soffit", "#c89a64", .70, finish="wood")
    brick = m.mat("Biscuit brick", "#b48767", .86, finish="brick")
    ceramic = m.mat("Seafoam ceramic", "#86b7aa", .38)
    mortar = m.mat("Warm kitchen plaster", "#dbcdb0", .82, finish="plaster")
    stone = m.mat("Sand shell terrazzo", "#d3c4a9", .63, finish="concrete")
    band = m.mat("Deep green terrazzo inlay", "#49817c", .51)
    cherry = m.mat("Tomato red booth vinyl", "#c9443b", .36)
    welt = m.mat("Cherry upholstery edging", "#943c37", .40)
    glass = m.mat("Clear plate glass", "#a4d5d3", .13, .045, alpha=.12)
    smoke = m.mat("Sea glass clerestory", "#85b8b2", .19, .06, alpha=.28)
    opal = m.mat("Malted milk opal glass", "#ffe4a3", .28, emission=.54)
    tube = m.mat("Apricot neon tube", "#ff9f59", .25, emission=.88)

    a, b, c = (-11.0, -1.25), (1.10, -5.35), (3.33, -4.58)
    d, e, f, g = (10.20, 3.30), (5.65, 7.15), (.30, 1.74), (-9.0, 4.76)
    perimeter = (a, b, c, d, e, f, g)
    west, entry, east, end, kitchen, lounge, tip = [
        Bay(m, start, finish) for start, finish in zip(perimeter, perimeter[1:] + perimeter[:1])
    ]

    # Each wing pitches up from the entrance. A second fold kicks the leading edge
    # above the glass, exposing the timber soffit when viewed from the footpath.
    sections = [
        ((-14.65, 6.33, -2.15), (-12.20, 5.16, 1.32), (-10.22, 4.87, 6.18)),
        ((2.42, 4.04, -7.10), (1.56, 3.43, -3.52), (-.06, 3.61, 3.28)),
        ((13.50, 7.51, 4.65), (10.40, 5.87, 6.13), (5.84, 5.12, 8.34)),
    ]
    triangles = []
    edges = set()
    thickness = .29

    def lift(point, amount):
        return point[0], point[1] + amount, point[2]

    for left, right in zip(sections, sections[1:]):
        for row in (0, 1):
            p, q, r, s = left[row], right[row], right[row+1], left[row+1]
            for triangle in ((p, q, r), (p, r, s)):
                triangles.append(triangle)
                t0, t1, t2 = triangle
                m.tri(mint, t0, t2, t1)
                m.tri(wood, *(lift(point, -thickness) for point in triangle))
                for v0, v1 in zip(triangle, triangle[1:] + triangle[:1]):
                    edges.add(tuple(sorted(((v0[0], v0[2]), (v1[0], v1[2])))))
            for j in range(1, 8):
                t = j / 8
                seam = [lift(interpolate(v0, v1, t), .016) for v0, v1 in ((p, q), (p, r), (s, r))]
                for v0, v1 in zip(seam, seam[1:]):
                    m.beam(mint, v0, v1, .055, .060)
        m.beam(chrome, lift(left[1], .016), lift(right[1], .016), .085, .046)
    rim = ([row[0] for row in sections] + [sections[-1][1]] +
           [row[2] for row in reversed(sections)] + [sections[0][1]])
    for p, q in zip(rim, rim[1:] + rim[:1]):
        for mat, lo, hi in ((ivory, -thickness, -.232), (enamel, -.232, -.060), (chrome, -.060, 0)):
            m.quad(mat, lift(p, lo), lift(p, hi), lift(q, hi), lift(q, lo))

    def ceiling(frame, u, v):
        x, _, z = frame.p(u, 0, v)
        for (x0, h0, z0), (x1, h1, z1), (x2, h2, z2) in triangles:
            det = (z1-z2)*(x0-x2) + (x2-x1)*(z0-z2)
            s = ((z1-z2)*(x-x2) + (x2-x1)*(z-z2)) / det
            t = ((z2-z0)*(x-x2) + (x0-x2)*(z-z2)) / det
            if min(s, t, 1-s-t) >= -1e-6:
                return s*h0 + t*h1 + (1-s-t)*h2 - thickness
        raise ValueError(f"Point outside Manta roof: {x:.2f}, {z:.2f}")

    def folds(frame, u0, u1, v):
        x, _, z = frame.p(u0, 0, v)
        cuts = {u0, u1}
        for (x0, z0), (x1, z1) in edges:
            dx, dz = x1-x0, z1-z0
            det = frame.tx*dz - frame.tz*dx
            if abs(det) < 1e-8:
                continue
            u = u0 + ((x0-x)*dz - (z0-z)*dx) / det
            t = ((x0-x)*frame.tz - (z0-z)*frame.tx) / det
            if u0+1e-5 < u < u1-1e-5 and 0 <= t <= 1:
                cuts.add(u)
        return sorted(cuts)

    def to_roof(frame, mat, u0, u1, low, v, deep):
        cuts = folds(frame, u0, u1, v)
        for u, w in zip(cuts, cuts[1:]):
            frame.face(mat, [(u, low), (w, low), (w, ceiling(frame, w, v) + .022),
                             (u, ceiling(frame, u, v) + .022)], v, v + deep)

    recess = .86
    inside = [entry.p(u, 0, recess) for u in (0, entry.length)]
    footprint = [a, b, (inside[0][0], inside[0][2]), (inside[1][0], inside[1][2]), c, d, e, f, g]
    m.prism(iron, footprint, .00, .112)
    m.prism(stone, footprint, .112, .195)

    def glazing(frame, u0, u1, count):
        center = (u0 + u1) / 2
        span = u1 - u0
        for mat, y, height, depth in ((sea, .307, .224, .20), (mint, .512, .186, .214),
                                       (chrome, .644, .078, .266)):
            frame.box(mat, center, y, .045, span, height, depth)
        frame.box(chrome, center, .412, -.077, span, .042, .046)
        frame.box(sea, center, 2.55, 0, span, .078, .111)
        for i in range(count + 1):
            u = u0 + span * i / count
            h = ceiling(frame, u, 0)
            frame.box(chrome, u, (.681+h) / 2, 0, .076, h-.681, .096)
            if i == count:
                break
            lo, hi = u+.037, u0+span*(i+1)/count-.037
            frame.pane(glass, lo, hi, .681, 2.520, 2.520, .012)
            cuts = folds(frame, lo, hi, .012)
            for u, w in zip(cuts, cuts[1:]):
                h0, h1 = ceiling(frame, u, .012), ceiling(frame, w, .012)
                frame.pane(smoke, u, w, 2.58, h0-.066, h1-.066, .012)
                frame.rod(sea, (u, h0-.037, 0), (w, h1-.037, 0), .096, .085)

    glazing(west, 0, west.length, 6)
    glazing(east, 0, east.length, 5)
    glazing(end, 0, 3.52, 2)
    glazing(tip, .91, tip.length, 3)
    to_roof(end, brick, 3.52, end.length, .195, -.015, .225)
    to_roof(tip, brick, 0, .91, .195, -.015, .225)

    # Recessed double doors underneath the low point of the fold.
    for outside, inner in zip((b, c), inside):
        reveal = Bay(m, outside, (inner[0], inner[2]))
        to_roof(reveal, wood, 0, reveal.length, .191, -.052, .104)
    length = entry.length
    for u in (.045, length / 2, length-.045):
        entry.box(sea, u, 1.41, recess, .084, 2.44, .145)
    for i in range(2):
        u0, u1 = length * i / 2+.05, length*(i+1)/2-.05
        entry.pane(glass, u0, u1, .385, 2.485, 2.485, recess)
        entry.box(chrome, (u0+u1)/2, .295, recess, u1-u0, .20, .09)
        entry.box(chrome, (u0+u1)/2, 2.51, recess, u1-u0, .075, .09)
        latch = u1-.085 if i == 0 else u0+.085
        entry.box(chrome, latch, 1.23, recess-.095, .044, .415, .072)
    entry.box(enamel, length/2, 2.64, recess, length, .22, .165)
    for u0, u1 in zip((0, length/2), (length/2, length)):
        entry.pane(smoke, u0, u1, 2.75, ceiling(entry, u0, recess), ceiling(entry, u1, recess), recess)
    entry.box(sea, length/2, 2.64, recess-.095, 1.13, .193, .037)
    m.sign("ENTRANCE", entry.p(length/2, 2.64, recess-.12), .975, .135, entry.yaw)
    entry.face(stone, [(-.07, .018), (length+.07, .018), (length+.07, .196), (-.07, .196)],
               -.52, recess+.028)
    for u in (0, length):
        entry.rod(chrome, (u, .198, -.49), (u, .198, recess-.08), .052, .018)
    # The approach meets the terrazzo threshold without a step.
    front_ramp = [entry.p(u, .018, -1.97) for u in (-.07, length+.07)]
    back_ramp = [entry.p(u, .196, -.52) for u in (-.07, length+.07)]
    m.quad(stone, front_ramp[0], back_ramp[0], back_ramp[1], front_ramp[1])
    for i in (0, 1):
        back_foot = entry.p((-.07, length+.07)[i], .018, -.52)
        points = [front_ramp[i], back_foot, back_ramp[i]]
        m.tri(stone, *(points if i == 0 else reversed(points)))

    # Raking bents couple the long cantilevers to their footings. The raised arms
    # continue inside the glass to the soffit, clear of the booths and counter.
    for frame, stations, lean in ((west, (2.12, 8.52), -.66), (east, (2.08, 8.34), .72)):
        for station in stations:
            top = station + lean
            h = ceiling(frame, top, -1.12)
            frame.box(stone, station, .13, -.44, .46, .26, .53)
            frame.box(chrome, station, .286, -.44, .34, .058, .40)
            frame.rod(sea, (station, .31, -.44), (top, h-.085, -1.12), .19, .25)
            frame.rod(enamel, (station-.067, .32, -.535), (top-.067, h-.09, -1.215), .047, .065)
            for v0, v1 in ((-1.12, .15), (.15, 2.15), (2.15, 4.04)):
                frame.rod(sea, (top, ceiling(frame, top, v0)-.105, v0),
                          (top, ceiling(frame, top, v1)-.105, v1), .20, .235)

    # The service side has a real recessed delivery door and high kitchen lights.
    to_roof(lounge, brick, 0, lounge.length, .195, -.025, .24)
    service_door = 2.06
    for u0, u1 in ((0, service_door-.58), (service_door+.58, kitchen.length)):
        to_roof(kitchen, mortar, u0, u1, .195, -.025, .23)
    to_roof(kitchen, mortar, service_door-.58, service_door+.58, 2.49, -.025, .23)
    kitchen.box(sea, service_door, 1.34, .16, 1.14, 2.29, .080)
    kitchen.box(iron, service_door, 1.91, .107, .45, .45, .046)
    kitchen.box(smoke, service_door, 1.91, .075, .36, .36, .020)
    kitchen.box(chrome, service_door+.41, 1.22, .082, .16, .046, .088)
    kitchen.box(stone, service_door, .103, -.34, 1.46, .19, .88)
    kitchen.box(sea, service_door, 2.66, -.36, 1.55, .12, .91)
    for u in (3.66, 5.18, 6.69):
        kitchen.box(iron, u, 2.43, -.047, 1.21, .68, .067)
        kitchen.box(ceramic, u, 2.43, -.095, 1.115, .565, .044)
        for offset in (-.18, 0, .18):
            kitchen.box(chrome, u, 2.43+offset, -.131, 1.13, .039, .070)
    for u in (1.71, 5.30, 8.18):
        lounge.box(ceramic, u, 1.81, .226, 1.61, .87, .04)
        lounge.box(wood, u, 1.81, .257, 1.44, .71, .037)
        # A small hand-laid harlequin tile panel faces the tables.
        for j, mat in enumerate((ivory, enamel, sea)):
            x = u - .46 + .46*j
            lounge.face(mat, [(x-.185, 1.81), (x, 1.56), (x+.185, 1.81), (x, 2.06)],
                        .279, .30)

    def pendant(frame, u, v, bottom):
        top = ceiling(frame, u, v)
        for mat, y, r, h, r2 in ((iron, (bottom+.30+top)/2, .025, top-bottom-.30, .025),
                                  (sea, bottom+.226, .278, .15, .12),
                                  (opal, bottom+.083, .135, .166, .278)):
            m.cyl(mat, frame.p(u, y, v), r, h, 20, top_radius=r2)

    for u in (1.61, 4.77, 7.93, 11.09):
        for side in (-1, 1):
            seat = u + side*.94
            west.box(sea, seat, .357, 1.07, .46, .325, 1.36)
            outline = round_rect(seat-.303, seat+.303, .27, 1.88, .085)
            west.slab(welt, outline, .515, .585)
            west.slab(cherry, outline, .585, .688)
            back = seat + side*.245
            silhouette = [(back+side*x, y) for x, y in
                          ((-.075, .61), (.074, .61), (.153, 1.24), (.117, 1.305),
                           (-.027, 1.305), (-.072, 1.25))]
            west.face(cherry, silhouette, .263, 1.889)
            west.box(ivory, back-.041*side, 1.23, 1.077, .042, .031, 1.631)
        m.cyl(chrome, west.p(u, .222, 1.10), .253, .055, 20)
        m.cyl(iron, west.p(u, .562, 1.10), .068, .645, 16)
        top = round_rect(u-.53, u+.53, .32, 1.91, .145)
        west.slab(chrome, top, .884, .928)
        west.slab(ivory, top, .928, .953)
        west.box(chrome, u, 1.063, .635, .123, .22, .157)
        west.box(ivory, u, 1.141, .630, .102, .066, .161)
        pendant(west, u, 1.13, 2.34)

    # Bullnose counter and swivel stools face the long plate-glass return.
    for mat, u0, u1, v0, v1, r, y0, y1 in (
        (iron, 1.13, 9.24, 2.55, 3.44, .34, .195, .34),
        (ceramic, 1.05, 9.32, 2.45, 3.51, .38, .34, 1.12),
        (enamel, .97, 9.40, 2.36, 3.62, .43, 1.12, 1.193),
        (chrome, .94, 9.43, 2.33, 3.65, .455, 1.193, 1.249),
        (ivory, .96, 9.41, 2.35, 3.63, .435, 1.249, 1.278),
    ):
        east.slab(mat, round_rect(u0, u1, v0, v1, r), y0, y1)
    east.box(chrome, 5.18, .77, 2.441, 7.41, .059, .041)
    for j in range(7):
        u = 1.67 + 1.15*j
        for mat, y, r, h, r2 in ((chrome, .247, .218, .104, .16), (chrome, .528, .067, .49, .067),
                                  (iron, .762, .135, .059, .15), (chrome, .809, .245, .058, .264),
                                  (cherry, .880, .264, .084, .235)):
            m.cyl(mat, east.p(u, y, 1.63), r, h, 22, top_radius=r2)
    for u in (2.40, 5.06, 7.72):
        pendant(east, u, 2.92, 2.47)
        east.box(chrome, u, 1.37, 3.18, .16, .184, .24)
    for j in range(12):
        u = 1.09 + .723*j
        east.slab(band, [(u-.20,.63), (u,.47), (u+.20,.63), (u,.79)], .195, .202)
    for v in (.37, .88):
        east.box(band, 5.07, .200, v, 8.89, .008, .041)

    # A pass-through, working shelf and espresso machine occupy the kitchen wall.
    for u0, u1, low in ((.91, 2.13, .195), (2.13, 6.67, 2.25), (6.67, 9.32, .195)):
        to_roof(east, ceramic, u0, u1, low, 4.65, .14)
    east.box(ceramic, 4.40, .722, 4.72, 4.54, 1.054, .14)
    east.box(chrome, 4.40, 1.30, 4.69, 4.77, .098, .54)
    east.box(chrome, 4.40, 2.245, 4.66, 4.68, .076, .28)
    east.box(iron, 4.49, 1.52, 5.60, 3.52, .45, .58)
    east.box(chrome, 4.49, 1.76, 5.60, 3.71, .047, .69)
    for u in (2.59, 2.96, 3.33):
        for j in range(3):
            m.cyl(ivory, east.p(u, 1.368+j*.035, 4.62), .149, .034, 16, top_radius=.171)
    east.box(sea, 7.81, 1.81, 4.545, 1.56, .80, .130)
    m.sign("COFFEE", east.p(7.81, 1.99, 4.468), 1.26, .25, east.yaw)
    m.sign("PIE  /  SHAKES", east.p(7.81, 1.68, 4.468), 1.28, .17, east.yaw, "#ffcb91")
    east.box(iron, 8.33, 1.34, 3.07, .90, .12, .47)
    east.box(chrome, 8.33, 1.63, 3.13, .85, .45, .29)
    east.box(enamel, 8.33, 1.87, 3.13, .90, .058, .335)
    for u in (8.09, 8.47):
        east.box(iron, u, 1.56, 2.94, .14, .11, .13)
        m.cyl(ivory, east.p(u, 1.442, 2.93), .063, .088, 12, top_radius=.078)
    for u, radius in ((3.85, .34), (6.02, .22)):
        v = 5.30
        h = ceiling(east, u, v) + thickness
        east.box(iron, u, h+.085, v, 2.66*radius, .48, 2.66*radius)
        m.cyl(chrome, east.p(u, h+.44, v), radius*.84, .39, 20)
        m.cyl(chrome, east.p(u, h+.69, v), radius*1.28, .14, 20, top_radius=radius*.92)
        m.cyl(iron, east.p(u, h+.779, v), radius*.70, .041, 20)

    # The freestanding pylon is angled toward approaching cars. Its bent tubes
    # form a slanted MANTA signature, with a dimensional star on the upper pin.
    sign = Bay(m, (-11.57, -7.64), (-10.62, -7.33))
    sign.slab(stone, round_rect(-.71,.71,-.43,.43,.12), 0, .15)
    sign.face(sea, [(-.38,.15), (-.10,.15), (.56,6.64), (.19,7.24)], -.10,.10)
    sign.face(enamel, [(.17,.15), (.33,.15), (1.52,8.54), (1.31,8.44)], -.008,.113)
    outer = [(-2.49,5.63), (-2.19,7.27), (2.38,7.54), (2.11,5.91)]
    inner = [(-2.33,5.78), (-2.05,7.13), (2.22,7.39), (1.98,6.05)]
    sign.face(ivory, outer, -.168,.171)
    sign.face(sea, inner, -.207,.203)
    small = [(-1.40,4.89), (-1.30,5.46), (1.69,5.63), (1.57,5.05)]
    sign.face(enamel, small, -.133,.140)
    m.sign("D I N E R", sign.p(.13,5.26,-.148), 2.22,.39,sign.yaw)
    m.sign("D I N E R", sign.p(.13,5.26,.153), 2.22,.39,sign.yaw+180)
    m.sign("MANTA", sign.p(-.04,6.55,.215), 3.57,.96,sign.yaw+180)
    alphabet = {
        "M": [[(0,0),(.02,1),(.48,.43),(.91,1),(.90,0)]],
        "A": [[(0,0),(.42,1),(.57,1),(.91,0)],[(.18,.39),(.76,.39)]],
        "N": [[(.03,0),(.03,1),(.87,0),(.87,1)]],
        "T": [[(0,1),(.96,1)],[(.48,1),(.48,0)]],
    }
    for index, letter in enumerate("MANTA"):
        for stroke in alphabet[letter]:
            path = []
            for x, y in stroke:
                u = 1.87 - .735*index - .675*x - .095*y
                path.append((u, 6.04 + .058*u + .95*y, -.263))
            for p, q in zip(path, path[1:]):
                sign.rod(opal, p, q, .085)
    sx, sy = 1.35, 8.47
    for j, length in enumerate((1.44,.68,1.79,.88,1.10,.65,1.22,.72,1.54,.87,1.15,.62)):
        angle = radians(12 + 30*j)
        dx, dy = cos(angle), sin(angle)
        def ray(s, w):
            return sx+s*dx-w*dy, sy+s*dy+w*dx
        sign.face(enamel if j%2 else chrome,
                  [ray(.12,-.062), ray(length*.42,-.084), ray(length,0),
                   ray(length*.42,.084), ray(.12,.062)], -.097,.062)
        p, q = ray(.18,0), ray(length*.80,0)
        sign.rod(opal if j%2 else tube, (*p,-.122), (*q,-.122), .041)
    for mat, r, v0, v1 in ((sea,.238,-.134,.103), (opal,.171,-.161,-.13)):
        ring = [(sx+r*cos(tau*i/28), sy+r*sin(tau*i/28)) for i in range(28)]
        sign.face(mat, ring, v0, v1)
