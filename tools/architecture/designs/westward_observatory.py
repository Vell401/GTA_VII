"""Westward, a hilltop instrument hall with an asymmetric public viewing deck."""
from math import acos, asin, atan, atan2, ceil, cos, degrees, hypot, pi, radians, sin, tan, tau


TITLE = "Обсерватория Westward"
CATEGORY = "Общественное здание"


def outset(plan, distance):
    """Intersect the offset wall lines to keep the width of each course constant."""
    normals = []
    for i, a in enumerate(plan):
        b = plan[(i + 1) % len(plan)]
        dx, dz = b[0] - a[0], b[1] - a[1]
        length = hypot(dx, dz)
        normals.append((dz / length, -dx / length))
    result = []
    for i, (x, z) in enumerate(plan):
        ax, az = normals[i - 1]
        bx, bz = normals[i]
        scale = distance / (1 + ax * bx + az * bz)
        result.append((x + scale * (ax + bx), z + scale * (az + bz)))
    return result


class Wall:
    def __init__(self, m, start, end):
        self.m = m
        self.x, self.z = start
        dx, dz = end[0] - self.x, end[1] - self.z
        self.length = hypot(dx, dz)
        self.dx, self.dz = dx / self.length, dz / self.length
        self.yaw = -degrees(atan2(dz, dx))

    def p(self, u, y, out):
        return (self.x + u * self.dx + out * self.dz, y,
                self.z + u * self.dz - out * self.dx)

    def block(self, mat, u0, u1, y0, y1, back, front):
        self.m.box(mat, self.p((u0 + u1) / 2, (y0 + y1) / 2, (back + front) / 2),
                   (u1 - u0, y1 - y0, front - back), self.yaw)


def build(m):
    stone = m.mat("Mesa limestone", "#d9c3a1", .78, finish="concrete")
    cream = m.mat("Pale mineral stucco", "#e7d9bb", .77, finish="plaster")
    coping = m.mat("Polished shell limestone", "#f0dfbf", .61)
    base = m.mat("Buff granite footing", "#ae997b", .80, finish="concrete")
    paving = m.mat("Warm terrace terrazzo", "#c5b299", .71, finish="concrete")
    shadow = m.mat("Deep umber window reveals", "#393e39", .73)
    bronze = m.mat("Aged cast bronze", "#746247", .42, .53)
    brass = m.mat("Satin brass", "#c29e64", .37, .61)
    panel = m.mat("Petrol enamel", "#254f51", .37, .19)
    glass = m.mat("Ocean gray glazing", "#577e81", .22, .30)
    transom = m.mat("Blue clerestory glass", "#436569", .26, .26)
    wood = m.mat("Oiled white oak", "#9d7654", .59, finish="wood")
    opal = m.mat("Ivory opal glass", "#ffedc5", .36, emission=.36)
    copper = m.mat("Marine patina copper", "#629888", .45, .35)
    copper_shade = m.mat("Oxidized copper sheet", "#5a8e80", .47, .34)
    standing_seam = m.mat("Folded copper ribs", "#87ac96", .42, .42)
    shutter = m.mat("Weathered shutter copper", "#788777", .43, .43)
    small_copper = m.mat("Brown patina copper", "#99785e", .46, .40)
    small_seam = m.mat("Sunlit copper seams", "#b79973", .41, .47)
    chamber = m.mat("Unlit instrument chamber", "#243238", .83)
    lens = m.mat("Coated objective glass", "#4a8398", .16, .40)

    # The long gallery bends around the transit room and terminates in a round deck.
    arc = [(12.1 + 6.2 * cos(-pi / 2 + pi * i / 10),
            6.2 * sin(-pi / 2 + pi * i / 10)) for i in range(1, 11)]
    plan = [(-14.35, -8.1), (-10.30, -8.1), (-1.60, -8.1), (1.55, -8.1),
            (4.38, -6.2), (12.1, -6.2)] + arc + [
                (6.22, 6.2), (4.70, 8.32), (-1.65, 8.32), (-3.70, 9.60),
                (-12.15, 9.60), (-16.06, 7.12), (-17.38, 4.12), (-17.38, -4.43)]
    floor, deck = 1.32, 5.57
    for mat, growth, y0, y1 in (
            (base, .24, 0, .24), (base, .10, .24, 1.08), (stone, .21, 1.08, 1.24),
            (paving, .26, 1.24, floor), (stone, .12, 4.86, 5.03),
            (cream, .29, 5.03, 5.35), (bronze, .27, 5.35, 5.41),
            (paving, .34, 5.41, deck)):
        m.prism(mat, outset(plan, growth), y0, y1)

    def doorway(w, center, width, sill, height, recess, pairs):
        lo, hi = center - width / 2, center + width / 2
        w.block(shadow, lo, lo + .13, sill, sill + height, -recess - .07, .015)
        w.block(shadow, hi - .13, hi, sill, sill + height, -recess - .07, .015)
        w.block(shadow, lo, hi, sill + height - .12, sill + height, -recess - .07, .015)
        leaf_top = sill + min(2.40, height - .20)
        for i in range(pairs * 2):
            start = lo + .12 + i * (width - .24) / (pairs * 2)
            end = lo + .12 + (i + 1) * (width - .24) / (pairs * 2)
            w.block(bronze, start, end, sill, leaf_top, -recess - .14, -recess)
            w.block(glass, start + .075, end - .075, sill + .36, leaf_top - .105,
                    -recess - .04, -recess + .023)
            pull = end - .16 if i % 2 == 0 else start + .16
            w.block(brass, pull - .028, pull + .028, sill + .91, sill + 1.45,
                    -recess + .014, -recess + .12)
        w.block(transom, lo + .12, hi - .12, leaf_top, sill + height - .12,
                -recess - .14, -recess - .047)
        for i in range(1, pairs * 2):
            u = lo + .12 + i * (width - .24) / (pairs * 2)
            w.block(bronze, u - .034, u + .034, leaf_top, sill + height - .12,
                    -recess - .10, -recess + .01)

    for i, a in enumerate(plan):
        w = Wall(m, a, plan[(i + 1) % len(plan)])
        length = w.length
        if i == 1:
            mid = length / 2
            for u0, u1 in ((0, mid - 2.45), (mid + 2.45, length)):
                w.block(stone, u0, u1, floor, 4.86, -1.68, -.94)
            doorway(w, mid, 4.90, floor, 3.40, 1.61, 2)
            for u in (.25, length - .25):
                w.block(stone, u - .24, u + .24, floor, 4.84, -1.14, .09)
                w.block(brass, u - .085, u + .085, 2.46, 3.67, .08, .19)
                w.block(opal, u - .053, u + .053, 2.52, 3.61, .18, .24)
            continue
        if i in (0, 2):
            w.block(cream, 0, length, floor, 4.86, -.72, 0)
            for u in (.21, .53, length - .53, length - .21):
                w.block(stone, u - .07, u + .07, floor, 4.79, -.04, .11)
            for y in (1.77, 2.27):
                w.block(stone, .61, length - .61, y, y + .045, -.025, .04)
            continue
        if i == 17:
            mid = length / 2
            w.block(cream, 0, mid - .98, floor, 4.86, -.60, 0)
            w.block(cream, mid + .98, length, floor, 4.86, -.60, 0)
            w.block(cream, mid - .98, mid + .98, 4.0, 4.86, -.60, 0)
            doorway(w, mid, 1.96, floor, 2.68, .47, 1)
            w.block(paving, mid - 1.09, mid + 1.09, 0, floor, .26, 1.16)
            for step in range(7):
                out = 1.16 + step * .31
                w.block(stone, mid - 1.03, mid + 1.03, 0, floor - .165 * (step + 1),
                        out, out + .31)
            for u in (mid - .97, mid + .97):
                for d, y in ((.58, floor), (1.10, floor), (3.17, .165)):
                    m.beam(bronze, w.p(u, y, d), w.p(u, y + .95, d), .055)
                m.beam(bronze, w.p(u, floor + .95, .58), w.p(u, floor + .95, 1.10), .065)
                m.beam(bronze, w.p(u, floor + .95, 1.10), w.p(u, 1.115, 3.17), .065)
            continue
        bays = max(1, round(length / 3.1))
        for j in range(bays):
            u, v = length * j / bays, length * (j + 1) / bays
            jamb = .16 if 5 <= i < 15 else .31
            w.block(stone, u, v, floor, 2.12, -.65, 0)
            w.block(coping, u, v, 2.12, 2.24, -.64, .095)
            w.block(cream, u, v, 4.31, 4.86, -.67, 0)
            for a0, a1 in ((u, u + jamb), (v - jamb, v)):
                w.block(cream, a0, a1, 2.24, 4.31, -.62, 0)
            lo, hi = u + jamb, v - jamb
            w.block(bronze, lo, hi, 2.24, 4.31, -.56, -.38)
            w.block(glass, lo + .06, hi - .06, 2.30, 3.84, -.41, -.359)
            w.block(transom, lo + .06, hi - .06, 3.91, 4.24, -.41, -.359)
            if v - u > 2.65:
                w.block(bronze, (u + v) / 2 - .036, (u + v) / 2 + .036,
                        2.25, 4.29, -.39, -.29)

    # A two-flight stair meets the recessed doors under a rounded, copper-edged canopy.
    entry_x, landing_z = -5.95, -10.16
    landing = [(entry_x - 4.27, landing_z), (entry_x + 4.27, landing_z),
               (entry_x + 4.57, landing_z + .32), (entry_x + 4.57, -8.36),
               (entry_x - 4.57, -8.36), (entry_x - 4.57, landing_z + .32)]
    m.prism(base, outset(landing, -.035), 0, 1.17)
    m.prism(paving, landing, 1.17, floor)
    treads = (.39, .39, .39, 1.10, .39, .39, .39, .39)
    z = landing_z - sum(treads)
    first_z = z
    for i, depth in enumerate(treads):
        y = floor * (i + 1) / 8
        m.box(stone, (entry_x, y / 2, z + depth / 2), (7.59, y, depth))
        m.box(coping, (entry_x, y - .024, z + .036), (7.62, .062, .105))
        for side in (-1, 1):
            x = entry_x + side * 4.03
            m.box(base, (x, (y + .34) / 2, z + depth / 2), (.48, y + .34, depth))
            m.box(coping, (x, y + .385, z + depth / 2), (.55, .09, depth))
        z += depth
    for side in (-1, 1):
        x = entry_x + side * 3.55
        posts = ((first_z + .13, .165), (first_z + 1.30, .66),
                 (first_z + 2.21, .66), (landing_z + .15, floor))
        for post_z, y in posts:
            m.cyl(bronze, (x, y + .46, post_z), .040, .92, 10)
        for (z0, y0), (z1, y1) in zip(posts, posts[1:]):
            m.beam(brass, (x, y0 + .92, z0 - .025), (x, y1 + .92, z1 + .025), .065)
        x = entry_x + side * 4.04
        m.box(stone, (x, 1.67, landing_z + .55), (.65, .70, .83))
        m.cyl(bronze, (x, 2.115, landing_z + .55), .22, .19, 16)
        m.cyl(opal, (x, 2.445, landing_z + .55), .15, .47, 20)
        m.cyl(brass, (x, 2.71, landing_z + .55), .20, .06, 16)
    canopy = [(entry_x - 4.63, -10.37), (entry_x + 4.63, -10.37),
              (entry_x + 5.08, -10.13), (entry_x + 5.28, -9.73),
              (entry_x + 5.28, -7.70), (entry_x - 5.28, -7.70),
              (entry_x - 5.28, -9.73), (entry_x - 5.08, -10.13)]
    m.prism(wood, canopy, 4.44, 4.56)
    m.prism(panel, outset(canopy, .055), 4.56, 5.18)
    m.prism(coping, outset(canopy, .13), 5.18, 5.34)
    m.sign("WESTWARD  OBSERVATORY", (entry_x, 4.875, -10.445), 7.51, .42)
    for x in (entry_x - 3.29, entry_x + 3.29):
        m.box(opal, (x, 4.421, -9.32), (.080, .038, 1.18))

    # Solid parapet and coping enclose the roof. The eastern bow has a lower
    # seat wall and an open brass guard at eye level for visitors using the sights.
    outside, inside = outset(plan, .215), outset(plan, -.082)
    for i, a in enumerate(outside):
        j = (i + 1) % len(plan)
        bow = 4 <= i <= 15
        height = deck + (.68 if bow else .95)
        strip = [a, outside[j], inside[j], inside[i]]
        m.prism(cream, strip, deck, height - .085)
        m.prism(coping, strip, height - .085, height)
        if bow:
            w = Wall(m, a, outside[j])
            count = max(1, ceil(w.length / 1.90))
            for k in range(count):
                x, _, z = w.p(w.length * k / count + .045, height, -.13)
                m.cyl(bronze, (x, height + .169, z), .036, .338, 8)
            m.beam(brass, w.p(0, deck + 1.02, -.13), w.p(w.length, deck + 1.02, -.13), .067)

    upper = [(-13.73, -5.53), (-10.42, -6.60), (-2.03, -6.60), (.54, -5.36),
             (2.12, -3.08), (2.12, 5.09), (.10, 7.62), (-2.52, 8.80),
             (-9.83, 8.80), (-13.45, 6.52), (-15.02, 3.68), (-15.02, -2.54)]
    for i, a in enumerate(upper):
        w = Wall(m, a, upper[(i + 1) % len(upper)])
        if i == 4:
            mid, width = 2.87, 2.04
            w.block(cream, 0, mid - width / 2, deck, 7.98, -.70, 0)
            w.block(cream, mid + width / 2, w.length, deck, 7.98, -.70, 0)
            doorway(w, mid, width, deck, 7.98 - deck, .52, 1)
        else:
            w.block(cream, 0, w.length, deck, 7.98, -.63, 0)
            if i in (0, 1, 2, 5, 8, 10):
                for y in (6.87, 7.12, 7.37):
                    w.block(stone, .34, w.length - .34, y, y + .085, -.05, .095)
    m.prism(stone, outset(upper, .12), 7.98, 8.16)
    m.prism(coping, outset(upper, .21), 8.16, 8.30)

    def drum(cx, cz, bottom, bearing, radius, count):
        height = bearing - bottom
        n = count * 3

        def collar(mat, low, high, r, upper_r=None):
            m.cyl(mat, (cx, (low + high) / 2, cz), r, high - low, n, upper_r)

        sill, head = bottom + height * .32, bottom + height * .76
        collar(stone, bottom - .025, sill - .15, radius + .37, radius + .13)
        collar(coping, sill - .15, sill, radius + .30)
        collar(shadow, sill, head, radius - .52)
        collar(cream, head, bearing - .43, radius + .15)
        collar(coping, bearing - .43, bearing - .26, radius + .29)
        collar(bronze, bearing - .26, bearing - .11, radius + .045)
        collar(copper_shade, bearing - .11, bearing, radius + .185)
        collar(chamber, bearing - .008, bearing + .027, radius - .045)

        def ring(r, angle):
            return cx + r * cos(angle), cz + r * sin(angle)

        for k in range(count):
            a, b = tau * k / count, tau * (k + 1) / count
            pier = (b - a) * (.22 if count > 10 else .40)
            m.prism(cream, [ring(radius + .14, a - pier / 2), ring(radius + .14, a + pier / 2),
                            ring(radius - .50, a + pier / 2), ring(radius - .50, a - pier / 2)],
                    sill, head)
            for j in range(3):
                left = a + pier / 2 + (b - a - pier) * j / 3
                right = a + pier / 2 + (b - a - pier) * (j + 1) / 3
                x, z = ring(radius - .20, left)
                xx, zz = ring(radius - .20, right)
                m.quad(glass if j == 1 else transom, (x, sill, z), (x, head, z),
                       (xx, head, zz), (xx, sill, zz))
                if j:
                    m.beam(bronze, (x, sill, z), (x, head, z), .072)

    def telescope_dome(cx, cz, bearing, r, h, heading, large):
        # Meridional shutter edges follow two parallel planes through the shell,
        # so the aperture keeps its clear width even as it passes over the zenith.
        direction = radians(heading)
        dc, ds = cos(direction), sin(direction)
        gap = asin(.18 if large else .16)
        arc_steps, cross_steps = (20, 12) if large else (15, 8)
        stop_index = round(arc_steps * .60)
        stops = [pi * j / arc_steps for j in range(arc_steps + 1)]
        end = stops[stop_index]
        skin = copper if large else small_copper
        seam = standing_seam if large else small_seam
        gauge = .22 if large else .12

        def local(u, up, forward):
            return cx + u * dc + forward * ds, bearing + up, cz + u * ds - forward * dc

        def point(a, b, lift=0):
            across = 0 if abs(abs(a) - pi / 2) < 1e-8 else cos(a)
            return local((r + lift) * sin(a), (h + lift) * across * sin(b),
                         (r + lift) * across * cos(b))

        def sheet(a0, a1, divisions, begin):
            for k in range(divisions):
                a = a0 + (a1 - a0) * k / divisions
                aa = a0 + (a1 - a0) * (k + 1) / divisions
                metal = copper_shade if large and k in (3, 7) else skin
                for j in range(begin, arc_steps):
                    b, bb = stops[j:j + 2]
                    for mat, lift in ((metal, 0), (chamber, -gauge)):
                        face = [point(a, b, lift), point(a, bb, lift),
                                point(aa, bb, lift), point(aa, b, lift)]
                        if face[0] == face[1]:
                            del face[1]
                        elif face[2] == face[3]:
                            face.pop()
                        if lift < 0:
                            face.reverse()
                        if len(face) == 3:
                            m.tri(mat, *face)
                        else:
                            m.quad(mat, *face)

        sheet(-pi / 2, -gap, cross_steps, 0)
        sheet(gap, pi / 2, cross_steps, 0)
        sheet(-gap, gap, 4, stop_index)
        for j in range(stop_index):
            b, bb = stops[j:j + 2]
            for side in (-1, 1):
                a = side * gap
                lip = [point(a, b), point(a, bb), point(a, bb, -gauge), point(a, b, -gauge)]
                m.quad(bronze, *(lip if side < 0 else lip[::-1]))
        for i in range(4):
            a, aa = -gap + gap * i / 2, -gap + gap * (i + 1) / 2
            m.quad(bronze, point(a, end), point(aa, end), point(aa, end, -gauge), point(a, end, -gauge))

        # Raised folded gores radiate from the skirt. Each terminates at the
        # actual intersection with the shutter rails or the closed rear crown.
        def polar(phi, altitude, lift):
            return local((r + lift) * cos(altitude) * sin(phi), (h + lift) * sin(altitude),
                         (r + lift) * cos(altitude) * cos(phi))

        ribs = 24 if large else 16
        for k in range(ribs):
            phi = tau * (k + .5) / ribs
            clear = r * sin(gap) + (.11 if large else .06)
            final_u = acos(min(1, clear / (r * abs(sin(phi)))))
            final_back = atan(cos(phi) * tan(end)) if cos(phi) < 0 else 0
            limit = max(final_u, final_back) - .012
            if limit <= .02:
                continue
            pieces = max(1, ceil(limit / radians(9)))
            previous = None
            for j in range(pieces + 1):
                altitude = limit * j / pieces
                half = (.083 if large else .057) / (r * cos(altitude))
                ridge = (polar(phi - half, altitude, -.039), polar(phi, altitude, .12 if large else .075),
                         polar(phi + half, altitude, -.039))
                if previous:
                    for s in (0, 1):
                        m.quad(seam, previous[s], ridge[s], ridge[s + 1], previous[s + 1])
                previous = ridge

        # Both shutter leaves are parked alongside the open slit, proud of the skin.
        peak = .22 if large else .13
        for side in (-1, 1):
            a, aa = sorted((side * gap, side * (gap + .145)))
            for j in range(stop_index + 1):
                b, bb = stops[j:j + 2]
                m.quad(shutter if large else small_seam, point(a, b, peak), point(a, bb, peak),
                       point(aa, bb, peak), point(aa, b, peak))
                m.quad(bronze, point(a, b), point(a, bb), point(a, bb, peak), point(a, b, peak))
                m.quad(bronze, point(aa, b, peak), point(aa, bb, peak), point(aa, bb), point(aa, b))
            for b, reverse in ((0, False), (stops[stop_index + 1], True)):
                face = [point(a, b, peak), point(aa, b, peak), point(aa, b), point(a, b)]
                m.quad(brass, *(face[::-1] if reverse else face))

        # The objective lens is visibly recessed inside its round dew shield.
        tilt = radians(38 if large else 32)
        ct, st = cos(tilt), sin(tilt)

        def barrel(s, radius, t):
            up = radius * sin(t)
            return local(radius * cos(t), s * st + up * ct, s * ct - up * st)

        stations = [(-.06, .070), (.46, .081), (.48, .097), (.56, .097),
                    (.58, .085), (.73, .092), (.76, .120), (.89, .120),
                    (.89, .104), (.83, .099)]
        materials = (chamber, brass, bronze, brass, panel, bronze, panel, brass, shadow)
        sides = 24 if large else 16
        for ((s, rad), (ss, rr)), mat in zip(zip(stations, stations[1:]), materials):
            for j in range(sides):
                t, tt = tau * j / sides, tau * (j + 1) / sides
                m.quad(mat, barrel(s * r, rad * r, t), barrel(ss * r, rr * r, t),
                       barrel(ss * r, rr * r, tt), barrel(s * r, rad * r, tt))
        for j in range(sides):
            m.tri(lens, barrel(.833 * r, 0, 0), barrel(.83 * r, .099 * r, tau * (j + 1) / sides),
                  barrel(.83 * r, .099 * r, tau * j / sides))

    drum(-6.06, 1.16, 8.30, 12.52, 7.22, 16)
    telescope_dome(-6.06, 1.16, 12.52, 7.22, 6.88, 30, True)
    drum(8.35, 2.18, deck, 9.13, 3.19, 8)
    telescope_dome(8.35, 2.18, 9.13, 3.19, 2.65, 70, False)

    # A flush compass rose and fixed public viewers give the bow its purpose.
    cx, cz = 14.19, -.46
    m.cyl(stone, (cx, deck + .012, cz), 1.40, .024, 40)
    for k in range(8):
        a = tau * k / 8
        s, c = sin(a), cos(a)
        reach = 1.27 if k % 2 == 0 else .76
        y = deck + .028
        center, tip = (cx, y, cz), (cx + reach * s, y, cz - reach * c)
        root_l = (cx + .47 * s - .19 * c, y, cz - .47 * c - .19 * s)
        root_r = (cx + .47 * s + .19 * c, y, cz - .47 * c + .19 * s)
        m.tri(brass, center, tip, root_l)
        m.tri(bronze, center, root_r, tip)
    for x, z, angle in ((12.1, -4.16, 17), (15.70, 2.45, 113)):
        dx, dz = sin(radians(angle)), -cos(radians(angle))
        m.cyl(stone, (x, deck + .10, z), .34, .20, 16, .26)
        m.cyl(bronze, (x, deck + .62, z), .12, .85, 16, .088)
        for side in (-1, 1):
            ox, oz = x - side * .14 * dz, z + side * .14 * dx
            m.beam(bronze, (x, deck + .98, z), (ox, deck + 1.33, oz), .09)
            m.beam(panel, (ox - .21 * dx, deck + 1.30, oz - .21 * dz),
                   (ox + .32 * dx, deck + 1.40, oz + .32 * dz), .19)
    for x in (4.65, 8.11):
        for dx in (-.68, .68):
            m.box(stone, (x + dx, deck + .22, -4.03), (.24, .44, .54))
        for z in (-4.25, -4.04, -3.83):
            m.box(wood, (x, deck + .47, z), (1.90, .10, .17))
