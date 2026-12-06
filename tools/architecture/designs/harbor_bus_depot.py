"""Bayline Coach Terminal. Three eastbound berths wrap a sheltered concourse."""
from math import atan2, cos, degrees, hypot, pi, sin, tau
from random import Random


TITLE = "Автовокзал Bayline"
CATEGORY = "Инфраструктура"

BAY_STARTS = (-27.60, -9.20, 9.20)
BAY_PITCH = 18.40
FACE_RUN = 16.15
HEEL_Z, TOE_Z = -1.60, -6.02
APRON_FRONT = -14.45
FLOOR = .28


class Face:
    """A facade between two plan points, with positive offsets towards the street."""

    def __init__(self, m, start, end):
        self.m = m
        self.x, self.z = start
        dx, dz = end[0] - self.x, end[1] - self.z
        self.length = hypot(dx, dz)
        self.tx, self.tz = dx / self.length, dz / self.length
        self.yaw = degrees(atan2(-dz, dx))

    def p(self, u, y, d=0):
        return self.x + u * self.tx + d * self.tz, y, self.z + u * self.tz - d * self.tx

    def box(self, mat, u, y, d, w, h, depth):
        self.m.box(mat, self.p(u, y, d), (w, h, depth), self.yaw)

    def pane(self, mat, a, b, low, high_a, high_b, d=0):
        self.m.quad(mat, self.p(a, low, d), self.p(a, high_a, d),
                    self.p(b, high_b, d), self.p(b, low, d))


def rounded_path(points, cut=.62):
    """Trim the sharp ends of the boarding noses with short tangent curves."""
    path = [points[0]]
    for a, corner, b in zip(points, points[1:], points[2:]):
        def tangent(p):
            dx, dz = p[0] - corner[0], p[1] - corner[1]
            fraction = min(.29, cut / hypot(dx, dz))
            return corner[0] + dx * fraction, corner[1] + dz * fraction

        lo, hi = tangent(a), tangent(b)
        for i in range(5):
            t = i / 4
            path.append(tuple((1 - t)**2 * lo[k] + 2 * t * (1 - t) * corner[k]
                              + t**2 * hi[k] for k in (0, 1)))
    return path + [points[-1]]


def build(m):
    asphalt = m.mat("Basalt coach apron", "#676965", .94, finish="concrete")
    curb = m.mat("Honed buff curb", "#cabca3", .81, finish="concrete")
    floor = m.mat("Shell aggregate concourse", "#dacdb7", .77, finish="concrete")
    ivory = m.mat("Ivory vitreous enamel", "#f7e9c9", .36, .19)
    yellow = m.mat("Butter yellow enamel", "#e7b647", .31, .26)
    ink = m.mat("Deep Pacific coach enamel", "#224e4c", .39, .29)
    steel = m.mat("Patinated tubular steel", "#506961", .45, .49)
    copper = m.mat("Folded honey copper", "#ae7855", .47, .44)
    brass = m.mat("Satin golden alloy", "#d0a469", .34, .57)
    deck = m.mat("Warm aluminium canopy deck", "#e1d8bd", .57, .32)
    oak = m.mat("Waxed western cedar", "#ac7754", .65, finish="wood")
    mortar = m.mat("Cream lime mortar", "#b8ac92", .87, finish="plaster")
    stones = [m.mat("Riverstone " + name, color, .86, finish="concrete") for name, color in (
        ("umber", "#a58b73"), ("flax", "#c5ad8c"), ("shell", "#d2c2a8"),
        ("taupe", "#aa9e8c"), ("driftwood", "#ba9d82"))]
    glass = m.mat("Clear aquamarine plate glass", "#9ac4c3", .18, .16, alpha=.19)
    clerestory = m.mat("Blue heat absorbing clerestory", "#74a7aa", .23, .22, alpha=.54)
    paint = m.mat("Warm road marking", "#eee1ba", .84)
    lamp = m.mat("Opal station lighting", "#fff1c8", .37, emission=.26)
    carton = m.mat("Kraft parcel board", "#c09762", .91)
    tape = m.mat("Paper parcel tape", "#ead2a1", .84)
    dial = m.mat("Bottle green dial hands", "#203b39", .30, .30)
    rng = Random(54012)

    # Each long face takes a full-size coach with its right-hand doors at the kerb.
    # The coach points out towards the clear lane. Both ends of the apron are open.
    teeth = [(BAY_STARTS[0], HEEL_Z)]
    for start in BAY_STARTS:
        teeth.extend(((start + FACE_RUN, TOE_Z), (start + BAY_PITCH, HEEL_Z)))
    curbline = rounded_path([(-32.8, 3.25), (-30.3, .04), *teeth,
                             (30.55, -.89), (32.90, 1.80)])
    border = curbline + [(32.9, 12.60), (31.7, 13.95), (-31.45, 13.95), (-32.8, 12.58)]
    m.prism(curb, border, 0, FLOOR - .055)
    m.prism(floor, border, FLOOR - .055, FLOOR)
    apron = [(-36.8, APRON_FRONT), (36.8, APRON_FRONT), (36.8, 1.85)]
    apron += [(x, z + .08) for x, z in reversed(curbline)] + [(-36.8, 3.30)]
    m.prism(asphalt, apron, 0, .055)

    def stripe(a, b, y, width, mat=paint):
        dx, dz = b[0] - a[0], b[1] - a[1]
        length = hypot(dx, dz)
        nx, nz = -.5 * width * dz / length, .5 * width * dx / length
        m.quad(mat, (a[0]-nx, y, a[1]-nz), (a[0]+nx, y, a[1]+nz),
               (b[0]+nx, y, b[1]+nz), (b[0]-nx, y, b[1]-nz))

    # Mitered margins follow the curve, including the rounded ends of each island.
    def margin(offset):
        path = []
        for i, (x, z) in enumerate(curbline):
            a, b = curbline[max(0, i-1)], curbline[min(i+1, len(curbline)-1)]
            dx, dz = b[0]-a[0], b[1]-a[1]
            length = hypot(dx, dz)
            path.append((x - offset * dz / length, FLOOR + .003, z + offset * dx / length))
        return path

    inside, outside = margin(.57), margin(.20)
    for i in range(1, len(curbline)):
        m.quad(yellow, outside[i-1], inside[i-1], inside[i], outside[i])
    for start in BAY_STARTS:
        bay = Face(m, (start, HEEL_Z), (start + FACE_RUN, TOE_Z))
        for u in (1.25, 15.35):
            bay.box(paint, u, .059, 2.69, .14, .007, 1.21)
        for u in (2.02, 6.20, 10.44, 14.60):
            bay.box(paint, u, .060, 3.23, 1.62, .007, .14)
        for j in range(9):
            bay.box(curb, 12.62 + .25 * j, FLOOR + .008, -.39, .061, .010, .28)
    for x in (-31.65, 31.65):
        arrow = [(-2.22, -.19), (.44, -.19), (.44, -.65), (2.20, 0),
                 (.44, .65), (.44, .19), (-2.22, .19)]
        m.prism(paint, [(x + u, -11.92 + z) for u, z in arrow], .056, .064)
    for x in range(-28, 29, 8):
        stripe((x - 1.29, -9.36), (x + 1.29, -9.36), .061, .12)
    # Public east entrance, grades down to the adjacent passenger pavement.
    ramp = [(32.89, 0), (36.28, 0), (36.28, .026), (32.89, FLOOR)]
    m.profile(floor, ramp, 6.16, 9.79)
    for z in (6.12, 9.74):
        m.profile(curb, [(32.89, .004), (36.30, .004), (36.30, .073),
                         (32.89, FLOOR + .087)], z, z + .083)

    # Hand-set river cobbles have an exposed bed joint and a slightly crowned face.
    def masonry(f, a, b, bottom, top):
        f.box(mortar, (a + b)/2, (bottom + top)/2, -.15, b-a, top-bottom, .31)
        rows = max(1, round((top-bottom)/.37))
        for j in range(rows):
            y0, y1 = bottom + j*(top-bottom)/rows + .019, bottom + (j+1)*(top-bottom)/rows - .015
            left = a
            while left < b - .001:
                w = min(rng.uniform(.64, 1.18), b - left)
                if b - left - w < .42:
                    w = b - left
                l, r, h = left + .019, left + w - .017, y1 - y0
                ring = [(l+.17*w, y0), (r-.19*w, y0), (r, y0+.25*h), (r-.015*w, y1-.26*h),
                        (r-.18*w, y1), (l+.16*w, y1), (l, y1-.25*h), (l, y0+.30*h)]
                u, y = (l+r)/2, (y0+y1)/2
                relief = rng.uniform(.066, .105)
                back = [f.p(s, t, .003) for s, t in ring]
                cap = [f.p(u + (s-u)*.90, y + (t-y)*.77, relief) for s, t in ring]
                mat = rng.choice(stones)
                for k in range(1, len(cap)-1):
                    m.tri(mat, cap[0], cap[k+1], cap[k])
                for k in range(len(cap)):
                    m.quad(mat, back[k-1], cap[k-1], cap[k], back[k])
                left += w

    def bench(x, z, places, yaw=0):
        angle = yaw * pi / 180
        def p(u, y, v):
            return x + u*cos(angle) + v*sin(angle), FLOOR + y, z - u*sin(angle) + v*cos(angle)
        width = places * .64
        m.box(steel, p(0, .35, .02), (width-.18, .11, .13), yaw)
        for u in (-width*.34, width*.34):
            m.box(steel, p(u, .046, .01), (.14, .09, .65), yaw)
            m.beam(steel, p(u, .08, .03), p(u, .37, .01), .10)
        for j in range(places):
            u = (j - (places-1)/2)*.64
            m.box(oak, p(u, .444, -.055), (.605, .10, .51), yaw)
            m.beam(oak, p(u, .48, .156), p(u, .94, .275), .605, .080)
        for u in (-width/2, width/2):
            m.beam(steel, p(u, .36, .02), p(u, .68, -.055), .053)
            m.box(brass, p(u, .70, -.028), (.076, .067, .41), yaw)

    # Low stone dispatch room with a recessed service window and rear door.
    west = Face(m, (-26.5, 4.32), (-10.55, 4.32))
    for a, b in ((0, 3.74), (12.30, west.length)):
        masonry(west, a, b, FLOOR, 3.81)
    masonry(west, 3.74, 12.30, FLOOR, 1.28)
    west.box(oak, 8.02, 3.24, -.12, 8.56, 1.14, .31)
    west.box(ink, 8.02, 1.33, .09, 8.70, .12, .55)
    west.pane(glass, 3.76, 12.28, 1.39, 2.70, 2.70, -.28)
    for u in (3.77, 6.58, 9.45, 12.26):
        west.box(steel, u, 2.04, -.23, .074, 1.36, .11)
    west.box(ivory, 8.02, 2.77, .032, 8.62, .12, .26)
    west.box(ink, 7.94, 3.29, .052, 6.20, .66, .12)
    m.sign("DISPATCH", west.p(7.94, 3.29, .123), 4.42, .48)
    m.box(mortar, (-26.33, 2.04, 7.79), (.34, 3.52, 6.95))
    m.box(mortar, (-18.50, 2.05, 11.18), (15.90, 3.54, .32))
    m.box(mortar, (-10.73, 2.04, 7.79), (.33, 3.52, 6.96))
    m.box(ink, (-23.40, 1.49, 11.368), (1.34, 2.42, .095))
    m.box(brass, (-22.98, 1.39, 11.45), (.17, .086, .11))
    for x in (-18.47, -15.28):
        m.box(steel, (x, 2.42, 11.37), (2.42, .95, .09))
        for y in (2.14, 2.31, 2.48, 2.65):
            m.box(ivory, (x, y, 11.45), (2.22, .056, .13))
    m.box(oak, (-18.56, 3.83, 7.75), (17.04, .18, 8.02))
    m.box(copper, (-18.56, 4.00, 7.75), (17.18, .18, 8.18))

    # Two copper roof planes meet in a north-draining valley over the glazed lounge.
    valley_x = -2.20
    def roof_y(x):
        return 5.91 + (.099*(valley_x-x) if x < valley_x else .108*(x-valley_x))

    def underside(f, u):
        return roof_y(f.p(u, 0)[0]) - .31

    def glazing(f, count, entry=None, sill=.53):
        for j in range(count):
            a, b = j*f.length/count, (j+1)*f.length/count
            mid = (a+b)/2
            ha, hb = underside(f, a), underside(f, b)
            if j == entry:
                header, recess = 2.91, -.69
                for side in (a, b):
                    f.box(steel, side, (FLOOR+header)/2, recess/2, .14, header-FLOOR, -recess)
                    f.box(oak, side, 1.54, recess+.04, .106, 2.48, .13)
                f.box(oak, mid, header-.072, recess/2, b-a, .15, -recess)
                f.pane(glass, a+.08, b-.08, FLOOR+.055, header-.14, header-.14, recess)
                for side in (a+.08, mid-.035, mid+.035, b-.08):
                    f.box(steel, side, 1.55, recess, .068, 2.52, .11)
                f.box(steel, mid, FLOOR+.15, recess+.023, b-a-.18, .22, .11)
                for u in ((a+mid)/2, (mid+b)/2):
                    f.box(brass, u, 1.29, recess+.081, (b-a)*.39, .064, .093)
                f.pane(glass, a+.06, b-.06, header, 3.65, 3.65)
            else:
                f.box(mortar, mid, (FLOOR+sill)/2, -.080, b-a, sill-FLOOR, .25)
                f.pane(glass, a+.043, b-.043, sill, 3.65, 3.65)
                f.box(steel, mid, sill, 0, b-a, .082, .14)
            f.pane(clerestory, a+.046, b-.046, 3.69, ha, hb)
            f.box(steel, mid, 3.665, .014, b-a, .11, .17)
            f.box(ink, a, (ha+FLOOR)/2, .022, .107, ha-FLOOR, .17)
            m.beam(ink, f.p(a, ha-.034), f.p(b, hb-.034), .12)
        h = underside(f, f.length)
        f.box(ink, f.length, (h+FLOOR)/2, .022, .11, h-FLOOR, .17)

    front_z, rear_z, end_x = 2.76, 11.77, 28.43
    glazing(Face(m, (-10.55, front_z), (valley_x, front_z)), 3)
    glazing(Face(m, (valley_x, front_z), (23.55, front_z)), 8, entry=2)
    corner = Face(m, (23.55, front_z), (end_x, 5.82))
    glazing(corner, 2, entry=1)
    entry_mid = corner.length * .75
    corner.box(ink, entry_mid, 3.24, .085, 2.67, .43, .14)
    m.sign("COACH TERMINAL", corner.p(entry_mid, 3.24, .166), 2.42, .28, corner.yaw)
    side = Face(m, (end_x, 5.82), (end_x, rear_z))
    glazing(side, 2, sill=.80)
    masonry(side, 0, side.length, FLOOR, .78)
    for u in (.32, 1.39, 2.46, 3.53, 4.60, 5.64):
        side.box(copper, u, 6.28, .23, .106, 3.60, .65)
    side.box(steel, side.length/2, 4.50, .33, side.length, .11, .12)
    rear = Face(m, (end_x, rear_z), (21.5, rear_z))
    masonry(rear, 0, rear.length, FLOOR, 3.24)
    rear.pane(clerestory, 0, rear.length, 3.24, underside(rear, 0), underside(rear, rear.length))
    for u in (0, 2.31, 4.62, rear.length):
        h = underside(rear, u)
        rear.box(ink, u, (h+3.24)/2, .035, .12, h-3.24, .17)
    glazing(Face(m, (21.5, rear_z), (valley_x, rear_z)), 7, entry=3, sill=.78)
    glazing(Face(m, (valley_x, rear_z), (-10.55, rear_z)), 3, sill=1.08)
    end = Face(m, (-10.55, rear_z), (-10.55, front_z))
    end.box(mortar, end.length/2, 2.01, -.055, end.length, 3.46, .28)
    end.pane(clerestory, 0, end.length, 3.74, underside(end, 0), underside(end, end.length))
    for j in range(4):
        u = j*end.length/3
        end.box(ink, u, (3.74+underside(end, u))/2, .013, .12, underside(end, u)-3.74, .19)

    front, back, left, right = 1.82, 12.78, -11.81, 30.05
    bevel_x, bevel_z = 24.36, 5.22
    outline = [(left, front), (valley_x, front), (bevel_x, front), (right, bevel_z),
               (right, back), (valley_x, back), (left, back)]
    for piece in ((outline[0], outline[1], outline[5], outline[6]), outline[1:6]):
        high = [(x, roof_y(x), z) for x, z in piece]
        low = [(x, roof_y(x)-.31, z) for x, z in piece]
        for i in range(1, len(piece)-1):
            m.tri(copper, high[0], high[i+1], high[i])
            m.tri(oak, low[0], low[i], low[i+1])
    for (x, z), (u, v) in zip(outline, outline[1:]+outline[:1]):
        h, k = roof_y(x), roof_y(u)
        for mat, low, high in ((ink, -.31, -.23), (yellow, -.23, -.055), (brass, -.055, 0)):
            m.quad(mat, (x,h+low,z), (x,h+high,z), (u,k+high,v), (u,k+low,v))
    for j in range(9):
        z = front+.34+j*1.25
        east = right if z >= bevel_z else bevel_x+(right-bevel_x)*(z-front)/(bevel_z-front)
        for x in (left+.055, east-.055):
            m.beam(brass, (x, roof_y(x)+.018, z),
                   (valley_x, roof_y(valley_x)+.018, z), .048)
    m.box(steel, (valley_x, roof_y(valley_x)+.030, (front+back)/2), (.20, .068, back-front))
    m.box(steel, (valley_x,5.78,back-.08), (.38,.28,.35))
    m.beam(copper, (valley_x,5.69,back-.10), (valley_x,5.25,12.03), .14)
    m.cyl(copper, (valley_x,2.78,12.03), .074, 4.98, 10)

    # Interior joinery remains visible through the street corner and the waiting-room glass.
    for x, z, n, yaw in ((-6.82, 4.45, 4, 0), (3.15, 5.42, 4, 0),
                         (9.30, 5.42, 4, 0), (12.86, 7.26, 3, -90)):
        bench(x, z, n, yaw)
    def counter(x, z, width, label):
        m.box(ink, (x, .44, z), (width-.12, .30, .88))
        m.box(oak, (x, .92, z), (width, .77, .98))
        m.box(steel, (x, 1.30, z-.012), (width+.15, .12, 1.15))
        m.box(brass, (x, 1.337, z-.572), (width+.13, .085, .075))
        m.box(mortar, (x, 2.24, z+2.10), (width+.28, 3.92, .17))
        m.box(ink, (x, 3.42, z+1.99), (width-.38, .69, .12))
        m.sign(label, (x, 3.42, z+1.915), width-.78, .48)
    counter(-5.65, 8.96, 7.48, "TICKETS")
    for x in (-8.05, -5.66, -3.27):
        m.box(ivory, (x, 1.38, 8.57), (.44, .055, .30))
        m.box(steel, (x+.95, 1.97, 8.79), (.052, 1.29, .094))
        m.quad(glass, (x-.99, 1.58, 8.79), (x-.99, 2.55, 8.79),
               (x+.92, 2.55, 8.79), (x+.92, 1.58, 8.79))
    m.box(steel, (-5.66, 2.59, 8.79), (7.28, .089, .096))
    counter(21.33, 8.77, 8.16, "PARCELS")
    m.box(oak, (24.96, .72, 7.62), (.89, .86, 1.58))
    m.box(steel, (24.96, 1.19, 7.62), (1.02, .10, 1.64))
    for h in (.69, 1.47, 2.25):
        m.box(oak, (21.33, h, 10.36), (7.18, .09, .58))
    for x in (17.78, 20.14, 22.50, 24.88):
        m.box(steel, (x, 1.54, 10.38), (.081, 2.22, .57))
    def parcel(x, bottom, z, w, h, d):
        m.box(carton, (x, bottom+h/2, z), (w, h, d))
        m.box(tape, (x, bottom+h/2+.006, z-.005), (.078, h+.014, d+.010))
    for x, bottom, w, h in ((18.47,.74,.85,.39), (19.45,.74,.71,.37), (21.07,1.52,1.08,.38),
                            (23.56,.74,.89,.46), (24.34,1.52,.68,.48), (18.94,2.30,1.01,.32)):
        parcel(x, bottom, 10.30, w, h, .44)
    parcel(23.73, 1.364, 8.85, .91, .39, .61)
    parcel(24.93, 1.242, 7.59, .66, .33, .56)
    for x in (-7.15, 2.40, 11.42, 20.46):
        h = roof_y(x)-.33
        for z in (5.0, 9.62):
            m.beam(steel, (x, h, z), (x, h-.54, z), .044)
        m.box(ink, (x, h-.58, 7.31), (.23, .13, 4.92))
        m.box(lamp, (x, h-.65, 7.31), (.18, .051, 4.82))

    # The canopy follows the noses. A central gutter and paired steel arms collect each fold.
    canopy = rounded_path([(-29.25, -1.22), *teeth, (28.92, -1.38)])
    canopy = [(x, z-.23) for x, z in canopy]
    gutter_z, inside_z = .38, 3.16
    def canopy_y(z):
        return 4.77 + (.102*(gutter_z-z) if z < gutter_z else .090*(z-gutter_z))

    def roof_edge(p, q, outside):
        x,z = p
        u,v = q
        if not outside:
            x,z,u,v = u,v,x,z
        for mat, low, high in ((ink, -.31, -.23), (yellow, -.23, -.052), (ivory, -.052, 0)):
            m.quad(mat, (x,canopy_y(z)+low,z), (x,canopy_y(z)+high,z),
                   (u,canopy_y(v)+high,v), (u,canopy_y(v)+low,v))

    for (x,z), (u,v) in zip(canopy, canopy[1:]):
        for za,zb,va,vb in ((z,gutter_z,v,gutter_z), (gutter_z,inside_z,gutter_z,inside_z)):
            corners = [(x,canopy_y(za),za), (x,canopy_y(zb),zb),
                       (u,canopy_y(vb),vb), (u,canopy_y(va),va)]
            m.quad(deck, *corners)
            m.quad(oak, *[(a,h-.31,b) for a,h,b in reversed(corners)])
        roof_edge((x,z), (u,v), True)
        roof_edge((x,inside_z), (u,inside_z), False)
    for index in (0, -1):
        x,z = canopy[index]
        roof_edge((x,z), (x,gutter_z), index == -1)
        roof_edge((x,gutter_z), (x,inside_z), index == -1)
    m.box(ink, (-.165, 4.43, gutter_z), (58.17, .23, .29))
    for number, start in enumerate(BAY_STARTS, 1):
        bay = Face(m, (start, HEEL_Z), (start+FACE_RUN, TOE_Z))
        for u in (2.82, 11.55):
            x, _, front_edge = bay.p(u, 0, .17)
            m.box(curb, (x,.42,gutter_z), (.53,.28,.62))
            m.box(ink, (x,1.86,gutter_z), (.25,2.70,.30))
            for reach in (front_edge+.52, inside_z-.24):
                m.beam(ink, (x,2.75,gutter_z), (x,canopy_y(reach)-.38,reach), .19,.24)
                m.beam(steel, (x,4.42,gutter_z), (x,canopy_y(reach)-.34,reach), .16,.23)
            m.box(steel, (x,2.76,gutter_z), (.30,.29,.34))
        for u in (2.16, 6.23, 10.36, 14.53):
            x, _, z = bay.p(u, 0, .17)
            for reach in (z, inside_z):
                m.beam(brass, (x,canopy_y(reach)+.012,reach),
                       (x,canopy_y(gutter_z)+.012,gutter_z), .048)
        x, _, z = bay.p(12.37, 0, -.18)
        y = canopy_y(z)+.89
        for off in (-.64, .64):
            m.box(ink, (x+off, y-.70, z), (.10,.75,.12))
        m.box(brass, (x,y,z), (2.18,1.65,.21), -8)
        m.box(ink, (x,y+.018,z), (2.08,1.52,.25), -8)
        for facing, sign in ((-8,-1), (172,1)):
            angle = -8*pi/180
            m.sign(f"{number:02}", (x+sign*.136*sin(angle), y+.015, z+sign*.136*cos(angle)),
                   1.85, 1.24, facing, "#fff0bc")
        # A second blade faces along the passenger walkway below the roof.
        sx, sz = start+11.31, -.53
        for dz in (-.35,.35):
            m.box(steel, (sx,4.26,sz+dz), (.060,.65,.060))
        m.box(ink, (sx,3.63,sz), (.14,.96,1.20))
        for sign in (-1,1):
            m.sign(f"{number:02}", (sx+sign*.083,3.63,sz), 1.05,.74,
                   -90*sign, "#fff0bc")
        for xoff in (4.58, 13.38):
            x = start+xoff
            soffit = canopy_y(1.95)-.31
            m.box(steel, (x, soffit-.051, 1.95), (2.48,.13,.26))
            m.box(lamp, (x, soffit-.124, 1.95), (2.34,.052,.20))
    for x in (-23.35, -16.30, -3.50, 15.10):
        bench(x, 1.48, 4)

    # Observatory-style porcelain clock in a tapered, two-sided enamel road pylon.
    cx, cz, cy = -13.68, 3.99, 10.32
    blade = [(-1.03,FLOOR),(.99,FLOOR),(.38,6.86),(1.05,9.43),(.90,10.89),
             (.24,12.12),(-.29,14.06),(-.65,14.36),(-.80,11.97),
             (-1.28,10.16),(-1.02,8.77),(-.54,6.36)]
    m.profile(ink, [(cx+u,y) for u,y in blade], cz-.40, cz+.40)
    accent = [(-.84,.39),(-.56,.39),(-.30,6.42),(-.76,8.91),
              (-.87,9.08),(-.90,8.68),(-.43,6.36)]
    for z in (cz-.454,cz+.393):
        m.profile(yellow, [(cx+u,h) for u,h in accent], z, z+.061)
    def circle(x, y, radius, count=40):
        return [(x+radius*cos(tau*j/count), y+radius*sin(tau*j/count)) for j in range(count)]
    m.profile(copper, circle(cx,cy,1.96), cz-.56, cz+.56)
    for side in (-1, 1):
        def plate(mat, ring, lo, hi):
            a,b = sorted((cz+side*lo,cz+side*hi))
            m.profile(mat,ring,a,b)
        plate(brass,circle(cx,cy,1.86),.555,.623)
        plate(ink,circle(cx,cy,1.77),.617,.668)
        plate(lamp,circle(cx,cy,1.64),.659,.692)
        for j in range(12):
            a = tau*j/12
            for offset in ((-.070,.070) if j%3 == 0 else (0,)):
                def index(r):
                    return cx+r*sin(a)+offset*cos(a), cy+r*cos(a)-offset*sin(a), cz+side*.724
                m.beam(dial, index(1.29 if j%3 == 0 else 1.36), index(1.53), .076)
        for a,length,w,d in ((-pi/3,.88,.093,.752),(pi*.40,1.28,.070,.801)):
            hand = [(cx+side*(r*sin(a)+s*cos(a)), cy+r*cos(a)-s*sin(a))
                    for r,s in ((-.18,0),(.07,w),(length*.70,w*.68),
                                (length,0),(length*.70,-w*.68),(.07,-w))]
            plate(dial,hand,d,d+.035)
        plate(brass,circle(cx,cy,.126,16),.829,.883)
    m.box(curb, (cx,.42,cz), (2.45,.28,1.20))

    # Name marquee and one protected public timetable face the arriving passengers.
    mx = 14.90
    for x in (mx-4.40,mx+4.40):
        m.box(steel, (x,6.13,2.63), (.15,1.43,.57))
    m.box(brass, (mx,6.22,2.38), (11.62,1.41,.22))
    m.box(ink, (mx,6.22,2.25), (11.47,1.27,.15))
    m.sign("B A Y L I N E", (mx,6.22,2.16), 9.47,1.04, color="#fff0c8")
    for sign in (-1, 1):
        for i in range(3):
            m.box(yellow, (mx+sign*(4.88+i*.09),6.42-i*.16,2.158), (.94-i*.17,.054,.047))
    bx, bz = -25.10, 3.44
    for x in (bx-1.47, bx+1.47):
        m.box(ink, (x,1.68,bz+.07), (.13,2.78,.16))
    m.box(brass, (bx,1.96,bz), (3.30,1.94,.19))
    m.box(ink, (bx,1.96,bz-.104), (3.17,1.81,.06))
    m.sign("DEPARTURES", (bx,2.57,bz-.15), 2.67,.31)
    for i,label in enumerate(("01   PALM BEACH", "02   CIVIC PIER", "03   LOMAS")):
        y = 2.17-i*.32
        m.sign(label, (bx,y,bz-.151), 2.62,.21, color="#f0d7a2")
        m.box(brass, (bx,y-.15,bz-.14), (2.79,.018,.036))
