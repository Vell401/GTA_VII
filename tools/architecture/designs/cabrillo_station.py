"""Cabrillo. A folded-wing Ocean Line station with an open three-flight stair."""
from math import ceil, dist


TITLE = "Станция Cabrillo"
CATEGORY = "Инфраструктура"


def build(m):
    concrete = m.mat("Salt washed pier concrete", "#bcb9aa", .86, finish="concrete")
    pale = m.mat("Cream precast fascia", "#d8d4c3", .77, finish="concrete")
    paving = m.mat("Warm grey platform flags", "#c2bbab", .84, finish="concrete")
    graphite = m.mat("Graphite bearings and guide plates", "#38464a", .54, .38)
    teal = m.mat("Cabrillo deep teal enamel", "#186661", .40, .32)
    aqua = m.mat("Sea green rib edges", "#68aca2", .42, .32)
    white = m.mat("Ivory folded aluminium", "#e4e6d9", .42, .30)
    zinc = m.mat("Mist green folded aluminium", "#bbcfc7", .41, .32)
    timber = m.mat("Oiled cedar soffit", "#bf9065", .66, finish="wood")
    steel = m.mat("Brushed handrail steel", "#a5b4ab", .38, .52)
    amber = m.mat("Ochre tactile ceramic", "#e1ae4d", .74)
    opal = m.mat("Warm opal lens", "#fff2cd", .33, emission=.33)
    glazing = m.mat("Coastal lift glass", "#80b5b4", .25, .16, alpha=.48)
    map_face = m.mat("Porcelain map face", "#dcdaca", .73)

    def blend(a, b, t):
        return tuple(v + (w - v) * t for v, w in zip(a, b))

    def lower(p, h):
        return p[0], p[1] - h, p[2]

    def clipped(x, z, width, depth, cut):
        l, r, f, b = x - width / 2, x + width / 2, z - depth / 2, z + depth / 2
        return [(l + cut, f), (r - cut, f), (r, f + cut), (r, b - cut),
                (r - cut, b), (l + cut, b), (l, b - cut), (l, f + cut)]

    def longitudinal(mat, section, x0, x1):
        # A convex counter-clockwise (z, y) section along the guideway.
        left = [(x0, y, z) for z, y in section]
        right = [(x1, y, z) for z, y in section]
        for i in range(1, len(left) - 1):
            m.tri(mat, left[0], left[i], left[i + 1])
            m.tri(mat, right[0], right[i + 1], right[i])
        for i in range(len(left)):
            m.quad(mat, left[i - 1], right[i - 1], right[i], left[i])

    def guard(points):
        for a, b in zip(points, points[1:]):
            count = max(1, ceil(dist(a, b) / 1.5))
            for j in range(count):
                x, y, z = blend(a, b, j / count)
                m.box(teal, (x, y + .48, z), (.075, 1.15, .075))
            for height, width, paint in ((.42, .045, steel), (.70, .045, steel), (1.04, .084, steel)):
                m.beam(paint, lower(a, -height), lower(b, -height), width)
        x, y, z = points[-1]
        m.box(teal, (x, y + .48, z), (.075, 1.15, .075))

    def gull(x, y, z, scale):
        outline = [(-.66, .16), (-.34, .27), (0, .05), (.41, .31), (.71, .21),
                   (.41, .13), (.01, -.18), (-.33, .10)]
        m.profile(opal, [(x + u * scale, y + v * scale) for u, v in outline], z - .023, z)

    base, rise, tread, steps = .12, .175, .315, 14
    deck = base + 3 * steps * rise
    front, edge, track = -2.78, 2.76, 4.26

    # Three bents carry both the deck box and the lower straddle-beam bearings.
    for x in (-15.0, 0, 15.0):
        for z, outward in ((-.62, -.42), (2.43, .66)):
            foot = clipped(x, z, 1.67, 1.55, .23)
            m.prism(concrete, foot, 0, .32)
            low = [(u, .32, v) for u, v in clipped(x, z, 1.25, 1.17, .18)]
            high = [(u, 4.70, v) for u, v in clipped(x, z + outward, 1.51, 1.44, .20)]
            for i in range(len(low)):
                m.quad(concrete, low[i - 1], high[i - 1], high[i], low[i])
            m.prism(graphite, clipped(x, z, 1.29, 1.21, .18), .34, .41)
        longitudinal(concrete, [(-3.00, 5.19), (-1.42, 4.49), (3.51, 4.49), (5.16, 5.05),
                                (5.16, 5.29), (-3.00, 5.29)], x - .89, x + .89)
        for z in (-1.24, 1.16):
            m.box(pale, (x, 5.60, z), (1.70, .62, .83))
            m.box(graphite, (x, 5.99, z), (1.35, .18, .68))
        m.box(graphite, (x, 5.39, track), (1.26, .20, .79))

    longitudinal(concrete, [(-2.42, 6.77), (-1.52, 6.06), (1.54, 6.06), (2.44, 6.77),
                            (2.44, 7.03), (-2.42, 7.03)], -19.23, 19.23)
    m.prism(pale, clipped(0, -.01, 39.0, edge - front, .40), 6.91, deck - .11)
    m.prism(paving, clipped(0, -.01, 38.96, edge - front - .04, .40), deck - .11, deck)
    for x0, x1 in ((-23.30, -15.02), (-14.98, -.02), (.02, 14.98), (15.02, 23.30)):
        longitudinal(concrete, [(track - .35, 5.49), (track + .35, 5.49), (track + .45, 5.67),
                                (track + .45, 6.76), (track - .45, 6.76), (track - .45, 5.67)], x0, x1)
        for side in (-1, 1):
            m.box(graphite, ((x0 + x1) / 2, 6.02, track + side * .465), (x1 - x0, .115, .052))
        m.box(steel, ((x0 + x1) / 2, 6.772, track), (x1 - x0, .026, .66))
    m.box(amber, (0, deck + .012, edge - .43), (37.97, .024, .37))
    m.box(white, (0, deck + .013, edge - .12), (38.13, .026, .12))
    for x in range(-18, 19, 3):
        m.box(graphite, (x, 7.132, front - .006), (.032, .43, .017))
        m.box(aqua, (x, deck + .018, edge - .44), (.058, .009, .35))
    for x in (-19.23, 19.23):
        guard([(x, deck, front + .42), (x, deck, edge - .50)])

    # All three flights run west. The upper landing turns into a deliberate break in the deck rail.
    stair_z, stair_w, x, y = -5.17, 3.10, 10.60, base
    outer, inner = stair_z - stair_w / 2, stair_z + stair_w / 2
    travel = [(x, y)]
    for flight in range(3):
        end = x - steps * tread
        top = y + steps * rise
        outline = [(x, max(0, y - .20))]
        for step in range(steps):
            h = y + (step + 1) * rise
            nose = x - step * tread
            outline.extend(((nose, h), (nose - tread, h)))
            m.box(amber, (nose - .048, h + .006, stair_z), (.052, .012, stair_w - .20))
        outline.append((end, top - .33))
        m.profile(paving, outline, outer, inner)
        for z in (outer + .06, inner - .06):
            m.beam(teal, (x - .08, max(.11, y - .16), z), (end, top - .26, z), .145, .22)
        landing = 1.65 if flight < 2 else 2.18
        back = inner if flight < 2 else front + .02
        m.box(pale, (end - landing / 2, top - .16, (outer + back) / 2), (landing, .32, back - outer))
        cx = end - landing / 2
        m.prism(concrete, clipped(cx, stair_z, .91, 1.08, .14), 0, .20)
        m.box(concrete, (cx, (top - .55) / 2 + .10, stair_z), (.58, top - .55, .65))
        m.box(teal, (cx, top - .47, stair_z), (.79, .30, 2.69))
        travel.extend(((end, top), (end - landing, top)))
        x, y = end - landing, top
    guard([(u, v, outer + .06) for u, v in travel] + [(x, deck, front + .01)])
    guard([(u, v, inner - .06) for u, v in travel[:-1]] + [(end, deck, front + .01)])
    for a, b in ((-19.02, -15.88), (-13.32, x), (end, 19.02)):
        guard([(a, deck, front + .07), (b, deck, front + .07)])

    # A two-sided glass lift has its street door on the south and its platform door on the north.
    lx, lz = -14.60, -4.07
    m.prism(paving, clipped(lx, lz - .31, 3.40, 4.04, .22), 0, base)
    for sx in (-1, 1):
        m.box(concrete, (lx + sx * 1.31, 5.13, lz + .54), (.36, 10.26, 1.64))
        m.box(glazing, (lx + sx * 1.33, 5.18, lz - .78), (.08, 9.95, .96))
        m.box(teal, (lx + sx * 1.33, 5.19, lz - 1.30), (.14, 10.11, .16))
        m.box(steel, (lx + sx * .87, 5.14, lz + .29), (.085, 10.03, .094))
    m.box(glazing, (lx, 6.40, lz - 1.29), (2.52, 7.52, .072))
    m.box(zinc, (lx, 3.78, lz + 1.27), (2.56, 7.32, .12))
    m.box(amber, (lx, deck - .24, lz + .18), (1.89, .35, 1.78))
    for h in (2.70, 4.20, 5.75, 7.30, 8.84, 10.15):
        m.box(teal, (lx, h, lz - 1.34), (2.80, .083, .11))
    for floor, side in ((base, -1), (deck, 1)):
        doorz = lz + side * 1.22
        for sx in (-1, 1):
            m.box(pale, (lx + sx * 1.12, floor + 1.26, doorz), (.52, 2.52, .31))
            m.box(steel, (lx + sx * .424, floor + 1.11, doorz - side * .085), (.83, 2.22, .095))
            m.box(graphite, (lx + sx * .424, floor + 1.63, doorz - side * .026), (.46, .35, .038))
        m.box(teal, (lx, floor + 2.40, doorz), (2.73, .36, .34))
        m.sign("LIFT", (lx, floor + 2.41, doorz + side * .181), .77, .22, 0 if side < 0 else 180)
        m.box(amber, (lx + 1.08, floor + 1.12, doorz + side * .17), (.105, .21, .035))
    m.prism(teal, clipped(lx, lz, 3.11, 3.00, .18), 10.18, 10.41)

    # The portal faces the street. Beyond its readers there is room to turn west onto the first tread.
    m.prism(paving, clipped(13.45, -5.87, 5.91, 5.23, .29), 0, base)
    for u in (11.47, 15.63):
        m.prism(teal, clipped(u, -6.94, .36, 1.69, .08), base, 3.27)
        m.box(opal, (u, 2.09, -7.80), (.088, 1.57, .036))
    m.prism(teal, [(10.42, -8.14), (16.69, -8.14), (16.69, -5.10), (16.14, -4.52),
                   (10.91, -4.52), (10.42, -5.00)], 3.22, 3.88)
    m.prism(zinc, clipped(13.55, -6.33, 6.37, 3.73, .15), 3.88, 3.99)
    gull(15.75, 3.54, -8.15, .70)
    m.sign("CABRILLO", (13.19, 3.56, -8.161), 3.58, .48)
    m.box(opal, (13.55, 3.204, -7.82), (3.69, .031, .105))
    for u in (12.27, 14.33):
        m.prism(graphite, clipped(u, -6.90, .28, .90, .07), base, 1.03)
        m.prism(steel, clipped(u, -6.90, .31, .94, .08), 1.03, 1.10)
        m.box(aqua, (u, 1.111, -7.13), (.16, .022, .20))
    m.box(teal, (15.66, 1.62, -5.42), (.22, 3.00, 1.18))
    m.box(map_face, (15.787, 1.71, -5.42), (.035, 1.70, .97))
    for i, z in enumerate((-5.80, -5.56, -5.40, -5.27, -5.06)):
        h = 1.24 + i * .235
        m.box(teal, (15.812, h, z), (.034, .116, .11))
        if i:
            m.beam(aqua, (15.808, prev_h, prev_z), (15.808, h, z), .046)
        prev_z, prev_h = z, h

    # Creased aluminium wings rise from a glazed valley. The staggered tips expose their cedar soffits.
    # Each frame records its valley height, front and rear tips, and their longitudinal sweep.
    frames = [(-18.5, 11.31, -5.08, 13.95, -1.77, 5.45, 13.20, .95),
              (-12.3, 10.98, -4.72, 13.09, -.75, 5.44, 12.76, .42),
              (-6.2, 10.86, -4.22, 12.56, -.20, 5.92, 12.94, .16),
              (0.0, 10.99, -4.40, 12.93, .00, 6.30, 13.67, -.15),
              (6.2, 11.15, -4.79, 13.43, .42, 6.09, 13.24, -.25),
              (12.3, 11.03, -4.86, 13.19, .71, 5.65, 12.79, -.48),
              (18.5, 11.29, -5.42, 14.16, 1.78, 5.75, 13.54, -.99)]

    def wing(frame, side, t):
        fx, level, fz, fy, fs, bz, by, bs = frame
        z, tip, sweep, root = (fz, fy, fs, -.86) if side < 0 else (bz, by, bs, -.17)
        kink = min(t / .49, (1 - t) / .51) * .23
        return fx + sweep * t, level + (tip - level) * t + kink, root + (z - root) * t

    for j, frame in enumerate(frames):
        fx, valley = frame[0], frame[1]
        if 0 < j < len(frames) - 1:
            m.prism(teal, clipped(fx, -.50, .47, .59, .08), deck, deck + .21)
            m.beam(teal, (fx, deck + .12, -.51), (fx, valley - .73, -.51), .28, .34)
            for side in (-1, 1):
                m.beam(aqua, (fx, valley - 1.55, -.51), lower(wing(frame, side, .27), .62), .15)
        m.beam(teal, (fx, valley - .72, -.97), (fx, valley - .72, -.07), .21)
        m.beam(steel, (fx, valley - .08, -.95), (fx, valley - .08, -.08), .13)
        for side in (-1, 1):
            def chord(t, bottom=False):
                return lower(wing(frame, side, t), (.84 - .52 * t) if bottom else .19)
            stops = (0, .24, .49, .74, 1.)
            for k, (a, b) in enumerate(zip(stops, stops[1:])):
                m.beam(teal, chord(a, True), chord(b, True), .135, .17)
                m.beam(steel, chord(a), chord(b), .105)
                m.beam(aqua, chord(a, k % 2 == 0), chord(b, k % 2 == 1), .10)
            for t in (0, .49, 1):
                m.beam(teal, chord(t), chord(t, True), .105)
    for j, (one, two) in enumerate(zip(frames, frames[1:])):
        for side in (-1, 1):
            for t0, t1 in ((0, .49), (.49, 1.0)):
                a, b, c, d = wing(one, side, t0), wing(one, side, t1), wing(two, side, t1), wing(two, side, t0)
                # This ring has an upward normal on the rear wing. Reverse the front wing.
                rim = [a, b, c, d] if side > 0 else [d, c, b, a]
                top_mat = zinc if t0 == 0 else white
                for face in ((0, 1, 2), (0, 2, 3)):
                    m.tri(top_mat, *(rim[i] for i in face))
                    m.tri(timber, *(lower(rim[i], .15) for i in reversed(face)))
                edges = ((a, b, j == 0), (b, c, t1 == 1),
                         (c, d, j == len(frames) - 2), (d, a, t0 == 0))
                for p, q, exposed in edges:
                    if exposed:
                        if side < 0:
                            p, q = q, p
                        m.quad(teal, q, p, lower(p, .15), lower(q, .15))
                for s in (.33, .67):
                    m.beam(steel, lower(blend(a, d, s), -.014), lower(blend(b, c, s), -.014), .042)
            # The spandrel lattice remains visible from the street below the swept eave.
            hi0, hi1 = (lower(wing(f, side, .88), .18) for f in (one, two))
            lo0, lo1 = lower(hi0, .49), lower(hi1, .49)
            m.beam(teal, hi0, hi1, .13)
            m.beam(teal, lo0, lo1, .12)
            m.beam(aqua, lo0, blend(hi0, hi1, .50), .089)
            m.beam(aqua, blend(hi0, hi1, .50), lo1, .089)
        x0, y0, x1, y1 = one[0], one[1], two[0], two[1]
        m.quad(glazing, (x0, y0 - .033, -.87), (x0, y0 - .033, -.16),
               (x1, y1 - .033, -.16), (x1, y1 - .033, -.87))
        for root_z in (-.90, -.12):
            m.beam(teal, (x0, y0 - .70, root_z), (x1, y1 - .70, root_z), .18, .24)
            m.beam(aqua, (x0, y0 - .64, root_z), ((x0 + x1) / 2, (y0 + y1) / 2 - .15, root_z), .10)
            m.beam(aqua, ((x0 + x1) / 2, (y0 + y1) / 2 - .15, root_z), (x1, y1 - .64, root_z), .10)
        m.beam(opal, (x0 + .48, y0 - .12, -.51), (x1 - .48, y1 - .12, -.51), .082)

    # Slatted seats face the stopping position. Suspended destination boards can be read from either side.
    for bx in (-10.55, 3.16, 9.39, 15.88):
        for z in (-1.89, -1.70, -1.51):
            m.box(timber, (bx, deck + .47, z), (2.39, .105, .16))
        for h in (.71, .92):
            m.box(timber, (bx, deck + h, -1.98), (2.39, .151, .099))
        for sx in (-.80, .80):
            m.box(teal, (bx + sx, deck + .23, -1.69), (.105, .46, .49))
            m.box(teal, (bx + sx, deck + .71, -2.04), (.096, .53, .096))
    boards = ((-9.20, frames[1], frames[2], "OCEAN LINE"), (9.20, frames[4], frames[5], "TO BASIN GATE"))
    for bx, first, last, label in boards:
        for sx in (-1.08, 1.08):
            section = blend(first, last, (bx + sx - first[0]) / (last[0] - first[0]))
            soffit = wing(section, 1, (.95 + .17) / (section[5] + .17))[1] - .12
            m.beam(steel, (bx + sx, 10.30, .95), (bx + sx, soffit, .95), .069)
        m.box(teal, (bx, 10.06, .95), (3.41, .52, .19))
        for side in (-1, 1):
            m.sign(label, (bx, 10.07, .95 + side * .107), 2.91, .35, 0 if side < 0 else 180)
    m.box(teal, (11.66, 7.06, front - .07), (7.10, .73, .15))
    m.sign("CABRILLO", (11.16, 7.07, front - .154), 4.23, .48)
    gull(14.20, 7.07, front - .148, .74)
