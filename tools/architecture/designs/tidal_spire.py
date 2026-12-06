"""Coastal office tower with a raking curtain wall and an open, inclined crown."""

from math import ceil, hypot


TITLE = "Башня Tidal Spire"
CATEGORY = "Высотка"


def build(m):
    glass = (
        m.mat("Pacific vision glass", "#31576d", .24, .38),
        m.mat("Pacific blue glass", "#3c6477", .26, .37),
        m.mat("Pacific smoked glass", "#2e5062", .29, .33),
    )
    spandrel = m.mat("Petrol ceramic spandrel", "#263e4b", .40, .25)
    blind = m.mat("Office shade behind glass", "#496975", .38, .23)
    gasket = m.mat("Graphite pressure plates", "#34454b", .35, .50)
    aluminum = m.mat("Brushed marine aluminum", "#afb9b5", .32, .62)
    pewter = m.mat("Pewter folded plate", "#657881", .35, .59)
    bronze = m.mat("Anodized bronze", "#a57d52", .38, .55)
    dark_bronze = m.mat("Oxidized bronze", "#655748", .41, .48)
    sandstone = m.mat("Honed sand-colored concrete", "#c5b69d", .79, finish="concrete")
    limestone = m.mat("Pale limestone facing", "#d0c3ad", .72, finish="concrete")
    base_stone = m.mat("Warm gray paving", "#9d978b", .84, finish="concrete")
    soffit = m.mat("Shadow gray soffit", "#424b4d", .65)
    timber = m.mat("Oiled oak", "#956c46", .53, finish="wood")
    plaster = m.mat("Lobby plaster", "#ded3b9", .8, finish="plaster")
    clear = m.mat("Clear lobby glass", "#96b6bd", .18, .12, alpha=.30)
    light = m.mat("Warm recessed lighting", "#ffe4b2", .34, emission=.64)

    # The transfer slab spans a double-height, through-glazed entrance hall.
    podium = [(-15.4, -14.5), (13.8, -14.5), (19.1, -9.5), (19.1, 8.6),
              (14.4, 13.2), (-14.6, 13.2), (-19.1, 8.9), (-19.1, -10.0)]

    def scaled(poly, factor):
        return [(x * factor, z * factor) for x, z in poly]

    m.prism(base_stone, scaled(podium, 1.035), 0.0, .20)
    m.prism(limestone, scaled(podium, 1.018), .20, .29)
    m.prism(soffit, scaled(podium, 1.006), 7.24, 7.51)
    m.prism(sandstone, podium, 7.50, 9.43)
    m.prism(pewter, scaled(podium, 1.003), 9.43, 9.49)
    m.prism(base_stone, scaled(podium, 1.012), 9.49, 9.60)

    for i, (x, z) in enumerate(podium):
        xx, zz = podium[(i + 1) % len(podium)]
        span = hypot(xx - x, zz - z)
        tx, tz = (xx - x) / span, (zz - z) / span
        nx, nz = tz, -tx
        count = ceil(span / 2.85)
        for j in range(count):
            left = span * j / count + .025
            right = span * (j + 1) / count - .025
            panel = [(x + tx * along + nx * out, z + tz * along + nz * out)
                     for along, out in [(left, .095), (right, .095),
                                        (right, -.025), (left, -.025)]]
            m.prism(limestone if (i + j) % 5 == 0 else sandstone, panel, 7.58, 9.34)

    for x in (-11.6, 11.6):
        for z in (-11.05, 9.6):
            m.box(dark_bronze, (x, .41, z), (1.36, .24, 1.06))
            for hand in (-1, 1):
                end_z = z - .43 if z < 0 else z + .43
                m.beam(limestone, (x + .14 * hand, .49, z),
                       (x + 1.82 * hand, 7.35, end_z), .70, .91)
    for x in (-16.45, 16.45):
        m.box(sandstone, (x, 3.78, .35), (.80, 6.98, 1.55))
        m.box(bronze, (x, .47, .35), (.87, .36, 1.61))

    # Bronze-framed entrance, side glazing and a sheltered oak-lined soffit.
    for j in range(27):
        m.box(timber, ((j - 13) * .55, 7.20, -10.78), (.49, .10, 5.38))
    for x in (-6.2, -3.1, 0, 3.1, 6.2):
        m.box(light, (x, 7.135, -11.8), (.82, .026, .12))
    for left, right in ((-13.0, -2.45), (2.45, 13.0)):
        for j in range(5):
            a = left + (right - left) * j / 5
            b = left + (right - left) * (j + 1) / 5
            m.box(clear, ((a + b) / 2, 3.79, -8.04), (b - a - .075, 6.87, .048))
            m.box(gasket, (a, 3.78, -8.08), (.085, 6.96, .14))
        m.box(gasket, (right, 3.78, -8.08), (.085, 6.96, .14))
        m.box(bronze, ((left + right) / 2, 3.10, -8.10), (right - left, .085, .15))
    for x in (-13.0, 13.0):
        for j in range(5):
            z = -8.02 + 2.75 * j
            m.box(clear, (x, 3.79, z + 1.375), (.05, 6.87, 2.68))
            m.box(gasket, (x, 3.78, z), (.13, 6.96, .09))
        m.box(bronze, (x, 3.10, -1.15), (.15, .085, 13.75))
    m.box(clear, (0, 5.22, -8.04), (4.82, 3.96, .06))
    for x in (-2.32, 2.32):
        m.box(limestone, (x, 1.77, -7.98), (.30, 2.96, 1.28))
        m.box(bronze, (x, 3.78, -8.07), (.10, 6.96, .15))
    m.box(dark_bronze, (0, 3.13, -8.01), (4.92, .23, 1.36))
    for x in (-1.68, -.555, .555, 1.68):
        m.box(clear, (x, 1.67, -7.54), (1.06, 2.72, .07))
    for x in (-2.19, -1.11, 0, 1.11, 2.19):
        m.box(gasket, (x, 1.68, -7.60), (.065, 2.78, .13))
    for x in (-.18, .18):
        m.box(bronze, (x, 1.47, -7.69), (.042, .73, .055))
    m.box(timber, (0, 1.01, 1.25), (5.70, 1.34, 1.0))
    m.box(limestone, (0, 1.68, 1.19), (5.94, .13, 1.19))
    m.box(plaster, (0, 3.77, 6.95), (26.05, 6.96, 2.46))
    for i in range(19):
        m.box(timber, ((i - 9) * .39, 3.59, 5.63), (.15, 6.56, .19))
    for x in (-8.65, 8.65):
        m.box(dark_bronze, (x, .52, .12), (2.82, .44, .65))
        m.box(timber, (x, .81, .12), (3.15, .16, .86))
        m.box(gasket, (x, 1.63, 8.20), (2.12, 2.68, .10))
        for dx in (-.51, .51):
            m.box(pewter, (x + dx, 1.62, 8.275), (.98, 2.55, .07))
    m.box(gasket, (0, 8.45, -14.66), (8.25, 1.04, .11))
    m.sign("TIDAL SPIRE", (.34, 8.45, -14.729), 6.05, .58, color="#f0e2c6")
    m.profile(bronze, [(-3.85, 8.14), (-3.29, 8.75), (-3.50, 8.14)], -14.75, -14.72)
    m.profile(aluminum, [(-3.41, 8.14), (-3.04, 8.58), (-3.10, 8.14)], -14.75, -14.72)

    # The shaft leans west while its eight-sided floor plate gently contracts.
    plan = [(-15.8, -7.0), (-11.5, -11.2), (9.0, -11.2), (15.6, -6.2),
            (14.6, 6.8), (9.2, 10.3), (-11.1, 10.3), (-16.8, 5.8)]
    bays = (2, 8, 3, 5, 2, 7, 3, 5)
    base = 9.60
    floor = 3.66
    crown_depth = 4.62

    def shaft(x, z, y):
        t = (y - base) / 130.0
        return (x * (1 - .082 * t) - 3.8 * t, y, z * (1 - .082 * t) + .90 * t)

    def roof_height(x, z, drop=0.0):
        # Intersection of the leaning envelope with one common inclined plane.
        dx = (-.082 * x - 3.8) / 130
        dz = (-.082 * z + .90) / 130
        return base + (127.5 - .67 * x - .17 * z - drop - base) / (1 + .67 * dx + .17 * dz)

    def roof_point(x, z, drop):
        return shaft(x, z, roof_height(x, z, drop))

    def face_points(side):
        return plan[side], plan[(side + 1) % len(plan)]

    def face_xy(side, u, out=0.0):
        (x, z), (xx, zz) = face_points(side)
        dx, dz = xx - x, zz - z
        length = hypot(dx, dz)
        return x + dx * u + dz / length * out, z + dz * u - dx / length * out

    def field(material, side, u0, u1, lo, hi, out):
        a = face_xy(side, u0, out)
        b = face_xy(side, u1, out)
        corners = [shaft(*a, lo), shaft(*a, hi), shaft(*b, hi), shaft(*b, lo)]
        gaps = [127.5 - .67 * x - .17 * z - crown_depth - y for x, y, z in corners]
        if min(gaps) >= 0:
            m.quad(material, *corners)
        elif max(gaps) > 0:
            clipped = []
            for j, p in enumerate(corners):
                q, before, after = corners[(j + 1) % 4], gaps[j], gaps[(j + 1) % 4]
                if before >= 0:
                    clipped.append(p)
                if (before < 0) != (after < 0):
                    fraction = before / (before - after)
                    clipped.append(tuple(p[k] + (q[k] - p[k]) * fraction for k in range(3)))
            for j in range(1, len(clipped) - 1):
                m.tri(material, clipped[0], clipped[j], clipped[j + 1])

    def post(poly, bottom, top, material, nose):
        lower = [shaft(x, z, bottom(x, z)) for x, z in poly]
        upper = [shaft(x, z, top(x, z)) for x, z in poly]
        for j in range(len(poly)):
            k = (j + 1) % len(poly)
            m.quad(nose if j == 0 else material, lower[j], upper[j], upper[k], lower[k])
        for j in range(1, len(poly) - 1):
            m.tri(nose, upper[0], upper[j + 1], upper[j])
            m.tri(material, lower[0], lower[j], lower[j + 1])

    def fin(side, u, width, reach, bottom, top, material, nose):
        a, b = face_points(side)
        du = width / (2 * hypot(b[0] - a[0], b[1] - a[1]))
        section = [face_xy(side, u - du * .66, reach), face_xy(side, u + du * .66, reach),
                   face_xy(side, u + du, -.03), face_xy(side, u - du, -.03)]
        post(section, bottom, top, material, nose)

    def deck_top(x, z):
        return roof_height(x, z, crown_depth)

    def sill(x, z):
        return base + .23

    for side, count in enumerate(bays):
        a, b = face_points(side)
        m.quad(spandrel, shaft(*a, base), roof_point(*a, crown_depth),
               roof_point(*b, crown_depth), shaft(*b, base))
        span = hypot(b[0] - a[0], b[1] - a[1])
        for level in range(36):
            lo = base + level * floor
            if lo > max(deck_top(*a), deck_top(*b)):
                break
            field(gasket, side, 0, 1, lo + .64, lo + .80, .045)
            # A recessed dark plant floor crosses the east and service elevations.
            if level == 15 and side in (3, 4, 5):
                for slat in range(5):
                    y = lo + 1.06 + slat * .43
                    field(pewter, side, 0, 1, y, y + .14, .11)
                continue
            for j in range(count):
                u0, u1 = j / count + .065 / span, (j + 1) / count - .065 / span
                tone = (j // 2 + side * 3 + level // 5) % 9
                panel = glass[1 if tone in (1, 2) else 2 if tone == 7 else 0]
                field(panel, side, u0, u1, lo + .80, lo + floor - .10, .052)
                if (j // 2 + level * 3 + side * 5) % 19 == 3:
                    field(blind, side, u0 + .02 / span, u1 - .02 / span,
                          lo + 2.67, lo + floor - .15, .076)
        for j in range(1, count):
            sunward = side in (1, 2, 3) and (side == 3 or j % 2 == 0)
            if sunward:
                # The bronze blades pass the slab edges and split at the refuge level.
                joint = base + 15 * floor
                fin(side, j / count, .27, .73, sill, lambda x, z: joint, dark_bronze, bronze)
                fin(side, j / count, .27, .73, lambda x, z: joint + .29, deck_top, dark_bronze, bronze)
            else:
                fin(side, j / count, .13, .22, sill, deck_top, gasket, pewter)

    # Service deck sits below a genuinely open saw-cut crown; posts can be seen
    # through the slot on the skyline. The inclined cap has a folded inner return.
    deck = [roof_point(x, z, crown_depth) for x, z in plan]
    for j in range(1, len(deck) - 1):
        m.tri(soffit, deck[0], deck[j + 1], deck[j])

    def rim(material, outer_scale, inner_scale, bottom_drop, top_drop):
        outer, inner = scaled(plan, outer_scale), scaled(plan, inner_scale)
        for j in range(len(plan)):
            k = (j + 1) % len(plan)
            ob, ot = roof_point(*outer[j], bottom_drop), roof_point(*outer[j], top_drop)
            pb, pt = roof_point(*outer[k], bottom_drop), roof_point(*outer[k], top_drop)
            ib, it = roof_point(*inner[j], bottom_drop), roof_point(*inner[j], top_drop)
            qb, qt = roof_point(*inner[k], bottom_drop), roof_point(*inner[k], top_drop)
            m.quad(material, ob, ot, pt, pb)
            m.quad(material, pb, qb, ib, ob)
            m.quad(material, ot, it, qt, pt)
            m.quad(material, qb, qt, it, ib)

    rim(pewter, 1.008, .988, crown_depth + .12, crown_depth - .22)
    rim(gasket, .997, .981, 3.40, 3.17)
    rim(aluminum, 1.015, .963, .40, -.05)
    for side, count in enumerate(bays):
        for j in range(2 * count):
            fin(side, (j + .45) / (count * 2), .21, .29,
                lambda x, z: roof_height(x, z, crown_depth - .12),
                lambda x, z: roof_height(x, z, .29), pewter, aluminum)

    # Two folded ribs make a double windward prow, rooted in the transfer slab.
    prow = [(-18.1, -9.6), (-16.85, -9.15), (-14.65, -7.45),
            (-15.85, -6.55), (-17.80, -8.5)]
    post(prow, lambda x, z: base, lambda x, z: roof_height(x, z, -1.05), pewter, aluminum)
    fin(0, .65, .61, .91, sill, lambda x, z: roof_height(x, z, -.35), pewter, aluminum)
