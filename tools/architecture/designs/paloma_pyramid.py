"""Folded limestone office tower above a public passage to the harbor."""

from math import hypot


TITLE = "Башня Paloma Prism"
CATEGORY = "Высотка"


def build(m):
    chalk = m.mat("Pale shell limestone", "#e4d8c0", .73, finish="concrete")
    sand = m.mat("Buff shell limestone", "#cbbb9d", .74, finish="concrete")
    cut = m.mat("Honed limestone arris", "#ded2b7", .51)
    bronze = m.mat("Brushed silicon bronze", "#a57b4e", .38, .57)
    umber = m.mat("Brown patinated bronze", "#695443", .42, .48)
    joint = m.mat("Limestone panel joint", "#867963", .86)
    frame = m.mat("Deep umber window frames", "#303431", .43, .46)
    spandrel = m.mat("Petrol spandrel enamel", "#344749", .40, .31)
    glass = [m.mat("Blue smoked vision glass", "#3b5860", .24, .38),
             m.mat("Silver olive vision glass", "#52655e", .27, .33),
             m.mat("Deep fjord vision glass", "#304950", .26, .36)]
    copper = m.mat("Rolled copper in the cleft", "#966649", .43, .53)
    roof = m.mat("Dark zinc roof pans", "#59625f", .51, .39)
    floor = m.mat("Warm gray arcade terrazzo", "#a79d88", .64, finish="concrete")
    teal = m.mat("Verde marble", "#45615a", .38, .11)
    oak = m.mat("Quarter-sawn white oak", "#a57c51", .55, finish="wood")
    plaster = m.mat("Warm alabaster plaster", "#ddcfb3", .77, finish="plaster")
    clear = m.mat("Lobby low-iron glass", "#a1c3bd", .18, .16, alpha=.26)
    light = m.mat("Opal glass light", "#ffdfa7", .35, emission=.70)

    plan = [(-22.0, -11.8), (-4.3, -15.5), (17.6, -14.3), (22.4, -9.6),
            (16.1, 4.35), (3.9, 19.74), (-5.3, 19.75), (-15.05, 9.95),
            (-24.03, -6.1)]
    bays = (4, 5, 1, 3, 4, 2, 3, 4, 1)
    base, storey = 11.20, 3.64
    split = base + 34 * storey
    west_cut, east_cut = -5.20, 5.80

    def edges(ring):
        return zip(ring, ring[1:] + ring[:1])

    def mix(a, b, t):
        return tuple(v + (w - v) * t for v, w in zip(a, b))

    def normal(a, b):
        dx, dz = b[0] - a[0], b[1] - a[1]
        span = hypot(dx, dz)
        return dz / span, -dx / span

    normals = [normal(a, b) for a, b in edges(plan)]
    miters = []
    for i, n in enumerate(normals):
        p = normals[i - 1]
        div = 1 + p[0] * n[0] + p[1] * n[1]
        miters.append(((p[0] + n[0]) / div, (p[1] + n[1]) / div))

    def station(side, u, relief):
        k = (side + 1) % len(plan)
        x, z = mix(plan[side], plan[k], u)
        dx, dz = mix(miters[side], miters[k], u)
        # Nominal line, folded face, and inner edge of the continuous roof flashing.
        return x, z, x + relief * dx, z + relief * dz, x - 1.08 * dx, z - 1.08 * dz

    def world(xz, y):
        t = (y - base) / (174.0 - base)
        scale = 1 - .795 * t
        return xz[0] * scale + 4.15 * t, y, xz[1] * scale + 1.80 * t

    def axis(p):
        return p[0] + .69 * p[1]

    def summit(p, wing):
        if wing == -1:
            return 159.0 - .41 * p[0] - .27 * p[1]
        if wing == 1:
            return 152.8 + .29 * p[0] - .17 * p[1]
        return split

    def span(mat, a, b, low, high, ha, hb):
        # Clip each ordered strip in its own elevation before applying the taper.
        if low >= max(ha, hb):
            return
        if high <= min(ha, hb):
            m.quad(mat, world(a, low), world(a, high), world(b, high), world(b, low))
            return
        poly = [(0., low), (0., high), (1., high), (1., low)]
        face = []
        for (u, y), (v, h) in edges(poly):
            da, db = ha + (hb - ha) * u - y, ha + (hb - ha) * v - h
            if da >= 0:
                face.append(world(mix(a, b, u), y))
            if da * db < 0:
                t = da / (da - db)
                face.append(world(mix(a, b, u + (v - u) * t), y + (h - y) * t))
        for j in range(1, len(face) - 1):
            m.tri(mat, face[0], face[j], face[j + 1])

    def draw_strip(kind, side, bay, a, b, wing):
        ha, hb = summit(a, wing) - .42, summit(b, wing) - .42
        pa, pb = a[2:4], b[2:4]
        def wall(mat, low, high):
            span(mat, pa, pb, low, high, ha, hb)

        if kind == "window":
            level = 0
            while base + level * storey < max(ha, hb):
                y = base + level * storey
                plant = level in (12, 25, 34) and side in (3, 4, 6, 7)
                wall(spandrel, y, y + .69)
                wall(bronze if level % 6 == 0 else frame, y + .69, y + .82)
                if plant:
                    for slat in range(4):
                        h = y + .82 + slat * .705
                        wall(umber, h, h + .21)
                        wall(frame, h + .21, h + .705)
                else:
                    tint = (level // 3 + bay * 2 + side) % 9
                    wall(glass[1 if tint in (1, 2) else 2 if tint == 6 else 0],
                         y + .82, y + storey)
                level += 1
        elif kind in (chalk, sand):
            y = base
            while y < max(ha, hb):
                end = y + 3 * storey
                wall(kind, y, end - .075)
                wall(joint, end - .075, end)
                y = end
        else:
            wall(kind, base, 178.)

    stations = []
    for side, count in enumerate(bays):
        def crest(index):
            return 1.25 if index in (0, count) else .99 if index % 2 == 0 else .69

        for bay in range(count):
            left, right = crest(bay), crest(bay + 1)
            profile = [(0., left), (.045, left - .095), (.195, .36), (.243, .36),
                       (.292, -.51), (.708, -.51), (.757, .36), (.805, .36),
                       (.955, right - .095), (1., right)]
            bands = (bronze if left > 1.2 else cut, chalk, cut, umber, "window",
                     bronze, cut, sand, bronze if right > 1.2 else cut)
            points = [station(side, (bay + u) / count, d) for u, d in profile]
            stations.extend(points[:-1])
            for kind, a, b in zip(bands, points, points[1:]):
                ka, kb = axis(a), axis(b)
                cuts = [0., 1.]
                for limit in (west_cut, east_cut):
                    if min(ka, kb) < limit < max(ka, kb):
                        cuts.append((limit - ka) / (kb - ka))
                cuts.sort()
                for lo, hi in zip(cuts, cuts[1:]):
                    p, q = mix(a, b, lo), mix(a, b, hi)
                    key = (axis(p) + axis(q)) * .5
                    draw_strip(kind, side, bay, p, q, -1 if key < west_cut else 1 if key > east_cut else 0)

    def clip(loop, limit, sign):
        result = []
        for a, b in edges(loop):
            da, db = (axis(a) - limit) * sign, (axis(b) - limit) * sign
            if da >= 0:
                result.append(a)
            if da * db < 0:
                result.append(mix(a, b, da / (da - db)))
        return result

    wings = [(-1, clip(stations, west_cut, -1)),
             (0, clip(clip(stations, west_cut, 1), east_cut, -1)),
             (1, clip(stations, east_cut, 1))]
    for wing, ring in wings:
        # The central terrace is genuinely open to the sky between the two blades.
        hub = tuple(sum(p[k] for p in ring) / len(ring) for k in range(6))
        crown = world(hub[4:6], summit(hub, wing) - .14)
        for a, b in edges(ring):
            ha, hb = summit(a, wing), summit(b, wing)
            oa, ob = a[2:4], b[2:4]
            ia, ib = a[4:6], b[4:6]
            topa, topb = world(ia, ha), world(ib, hb)
            m.tri(roof, topa, crown, topb)
            cut_edge = any(abs(axis(a) - limit) + abs(axis(b) - limit) < 1e-6
                           for limit in (west_cut, east_cut))
            if cut_edge:
                if wing:
                    for p, q, h in ((oa, ia, ha), (ib, ob, hb)):
                        m.quad(umber, world(p, split), world(p, h), world(q, h), world(q, split))
                    for i in range(10):
                        f, g = i / 10, (i + 1) / 10
                        p, q = mix(ia, ib, f), mix(ia, ib, g)
                        hp, hq = ha + (hb - ha) * f, ha + (hb - ha) * g
                        m.quad(copper if i % 4 else umber, world(p, split), world(p, hp),
                               world(q, hq), world(q, split))
                        if i:
                            m.beam(bronze, world(p, split), world(p, hp), .092, .15)
            else:
                outera, outerb = world(oa, ha), world(ob, hb)
                m.quad(bronze, world(oa, ha - .42), outera, outerb, world(ob, hb - .42))
                m.quad(cut, outera, topa, topb, outerb)

    def footprint(relief, y):
        return [world(station(i, 0, relief)[2:4], y)[::2] for i in range(len(plan))]

    m.prism(floor, footprint(1.15, .12), 0., .12)
    m.prism(cut, footprint(.91, .21), .12, .21)
    deck = .21
    plaza = footprint(.91, deck)
    for side, u, v in ((1, .035, .335), (5, .15, .80)):
        edge = plaza[side], plaza[(side + 1) % len(plaza)]
        nx, nz = normals[side]
        a, b = [mix(*edge, t) for t in (u, v)]
        ramp = [(p[0] + nx * reach, h, p[1] + nz * reach)
                for p, reach, h in ((a, -.08, .214), (b, -.08, .214),
                                    (b, 3.04, .008), (a, 3.04, .008))]
        m.quad(floor, *ramp)
        for p, q in edges(ramp):
            m.quad(cut, (p[0], 0., p[2]), (q[0], 0., q[2]), q, p)
    m.prism(umber, footprint(.48, 9.18), 9.07, 9.27)
    lower, upper = footprint(.48, 9.27), footprint(1.30, 11.02)
    for (a, b), (p, q) in zip(edges(lower), edges(upper)):
        m.quad(sand, (a[0], 9.27, a[1]), (p[0], 11.02, p[1]),
               (q[0], 11.02, q[1]), (b[0], 9.27, b[1]))
    m.prism(bronze, footprint(1.32, base), 11.02, base)

    # Six splayed bents carry the transfer slab. The rear pair straddles the passage.
    def pier(foot, targets, width):
        (ax, az), (bx, bz) = targets
        length = hypot(bx - ax, bz - az)
        tx, tz = (bx - ax) / length, (bz - az) / length
        fx, fz = foot
        shape = [(-.50, -.28), (-.32, -.50), (.32, -.50), (.50, -.28),
                 (.50, .28), (.32, .50), (-.32, .50), (-.50, .28)]
        def section(x, z, w, d):
            return [(x + u * w * tx - v * d * tz, z + u * w * tz + v * d * tx)
                    for u, v in shape]
        def rises(low, y, high, h):
            for j, ((a, b), (p, q)) in enumerate(zip(edges(low), edges(high))):
                m.quad((cut, chalk, sand, cut, sand, chalk, cut, bronze)[j],
                       (a[0], y, a[1]), (p[0], h, p[1]), (q[0], h, q[1]), (b[0], y, b[1]))
        sx, sz = fx + ((ax + bx) * .5 - fx) * .30, fz + ((az + bz) * .5 - fz) * .30
        shoe = section(fx, fz, width, 1.35)
        m.prism(umber, section(fx, fz, width + .12, 1.47), deck, .49)
        rises(shoe, .49, section(sx, sz, width, 1.15), 3.24)
        for side, (x, z) in zip((-1, 1), targets):
            root = section(sx + side * width * .25 * tx, sz + side * width * .25 * tz,
                           width * .5, 1.15)
            rises(root, 3.28, section(x, z, 1.25, 1.15), 9.13)
        m.prism(cut, section(sx, sz, width, 1.15), 3.24, 3.28)

    pier((-15.4, -11.6), [(-20.9, -11.8), (-7.15, -14.1)], 2.2)
    pier((12.9, -11.0), [(5.4, -14.3), (19.8, -11.0)], 2.2)
    pier((15.0, 3.1), [(20.9, -5.7), (9.0, 12.0)], 1.95)
    pier((-16.6, 4.55), [(-22.5, -2.35), (-10.0, 13.6)], 1.95)
    pier((3.55, 16.3), [(2.25, 19.15), (6.0, 16.3)], 1.15)
    pier((-6.15, 16.55), [(-8.1, 15.8), (-3.15, 19.10)], 1.15)

    # Brass inlays trace a flush route below a shallow folded oak vault.
    for x in (-3.37, 2.65):
        m.box(bronze, (x, .213, 1.7), (.10, .012, 32.7))
    vault = [(-4.10, 7.57), (-3.77, 7.57), (-.50, 8.53), (2.96, 7.68),
             (3.54, 7.68), (3.54, 9.09), (-4.10, 9.09)]
    m.profile(oak, vault, -13.1, 13.8)
    for z in (-11.6, -7.7, -3.8, .1, 4., 7.9, 11.8):
        for x, y, end, ey in ((-3.70, 7.56, -.50, 8.49), (-.50, 8.49, 2.93, 7.65)):
            m.beam(umber, (x, y, z), (end, ey, z), .15, .11)
        m.box(light, (-.50, 8.42, z), (.58, .08, .20))

    west = [(-17.4, -8.1), (-6.35, -8.1), (-4.10, -5.48), (-4.10, 7.85),
            (-6.05, 10.77), (-14.2, 2.76), (-17.4, -3.15)]
    m.prism(teal, west, deck, 7.88)
    for x in (-15.35, -12.22):
        m.box(umber, (x, 1.72, -8.15), (2.64, 3.02, .16))
        for dx in (-.60, .60):
            m.box(bronze, (x + dx, 1.65, -8.245), (1.13, 2.78, .075))
        m.box(light, (x, 3.42, -8.175), (.26, .09, .12))
    for z in (-3.3, .15, 3.60):
        m.box(cut, (-4.01, 3.77, z), (.26, 4.56, 2.71))
        for j in range(3):
            m.beam(bronze if j == 1 else teal, (-3.84, 2.32 + j * .48, z - .93),
                   (-3.84, 4.26 + j * .44, z + .93), .18, .095)
    for z in (-2.47, 3.61):
        for dz in (-1.02, 1.02):
            m.box(umber, (-3.71, .42, z + dz), (.48, .42, .19))
        m.box(oak, (-3.62, .68, z), (.73, .15, 2.9))

    east = [(3.54, -8.03), (14.33, -8.03), (17.32, -4.43), (13.10, 3.78),
            (6.63, 10.24), (3.54, 10.24)]
    m.prism(cut, east, 7.60, 9.09)
    def at(r, h):
        return r[0], h, r[1]

    for i, (a, b) in enumerate(edges(east)):
        dx, dz = b[0] - a[0], b[1] - a[1]
        length = hypot(dx, dz)
        count = max(1, round(length / 2.35))
        for j in range(count):
            p, q = mix(a, b, j / count), mix(a, b, (j + 1) / count)
            m.beam(frame, at(p, deck), at(p, 7.64), .10)
            if i == 0 and j == 2:
                mid = mix(p, q, .5)
                for leaf, end in ((p, mid), (mid, q)):
                    m.quad(clear, at(leaf, deck), at(leaf, 2.79), at(end, 2.79), at(end, deck))
                m.beam(bronze, at(mid, deck), at(mid, 2.79), .055)
                for hand in (-.14, .14):
                    m.box(bronze, (mid[0] + hand, 1.54, p[1] - .07), (.045, .63, .075))
                m.quad(clear, at(p, 2.85), at(p, 7.59), at(q, 7.59), at(q, 2.85))
            else:
                m.quad(clear, at(p, deck), at(p, 7.59), at(q, 7.59), at(q, deck))
        for h, w in ((.28, .12), (2.82, .11), (5.45, .075)):
            m.beam(bronze if h == 2.82 else frame, at(a, h), at(b, h), w)

    m.box(plaster, (8.12, 3.84, 3.74), (8.80, 7.26, 1.04))
    m.box(oak, (7.36, 3.78, 3.18), (6.63, 7.12, .14))
    counter = [(5.32, -2.45), (9.81, -2.45), (10.53, -1.76),
               (10.53, -.98), (5.32, -.98)]
    m.prism(teal, counter, deck, 1.19)
    m.prism(cut, counter, 1.19, 1.32)
    m.box(frame, (8.42, 1.56, -1.37), (.74, .41, .085))
    for x in (11.57, 14.19):
        m.box(umber, (x, .45, -4.44), (.23, .48, .70))
    m.box(oak, (12.88, .75, -4.44), (3.24, .14, .90))
    m.box(umber, (8.93, 3.48, -8.13), (7.15, 1.06, .20))
    m.sign("PALOMA PRISM", (9.17, 3.48, -8.244), 5.46, .52, color="#f4dfb1")
    m.profile(bronze, [(5.68, 3.13), (5.86, 3.81), (6.08, 3.26)], -8.255, -8.235)
    m.profile(cut, [(6.00, 3.14), (6.23, 3.65), (6.39, 3.19)], -8.255, -8.235)
