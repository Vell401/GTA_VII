"""Golden Stack, a right-hand climbing connector between two coastal freeways."""
from math import atan2, ceil, cos, degrees, pi, sin


TITLE = "Эстакада Golden Stack"
CATEGORY = "Инфраструктура"

LOWER_X, UPPER_Z = 42.0, 40.0
LOWER_HALF, UPPER_HALF, RAMP_HALF = 8.82, 9.60, 3.05
LOWER_Y, UPPER_Y = .34, 8.39
RADIUS = 76.0
LENGTH = pi * RADIUS / 2
CX = LOWER_X - LOWER_HALF - RAMP_HALF - RADIUS
CZ = UPPER_Z - UPPER_HALF - RAMP_HALF - RADIUS
CROSSFALL = .016


def smooth(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


def lower(s, u, h=0.0):
    return LOWER_X + u, LOWER_Y + CROSSFALL * (LOWER_HALF - abs(u)) + h, s


def upper(s, u, h=0.0):
    return -s, UPPER_Y + CROSSFALL * (UPPER_HALF - abs(u)) + h, UPPER_Z + u


def ramp(s, u, h=0.0):
    # Parabolic vertical transitions meet both flat carriageways tangentially.
    ease = 17.0
    along = s - ease / 2
    if s < ease:
        along = s * s / (2 * ease)
    elif s > LENGTH - ease:
        along = LENGTH - ease - (LENGTH - s) ** 2 / (2 * ease)
    height = LOWER_Y - CROSSFALL * RAMP_HALF + (UPPER_Y - LOWER_Y) * along / (LENGTH - ease)
    bank = CROSSFALL + .028 * sin(pi * s / LENGTH) ** 2
    angle = s / RADIUS
    return CX + (RADIUS + u) * cos(angle), height + bank * u + h, CZ + (RADIUS + u) * sin(angle)


def stations(start, end, extra=(), spacing=2.0):
    count = max(1, ceil((end - start) / spacing))
    return sorted({start, end, *(start + (end - start) * i / count for i in range(1, count)),
                   *(s for s in extra if start < s < end)})


def build(m):
    asphalt = m.mat("Basalt freeway wearing course", "#484e50", .94)
    island = m.mat("Weathered gore paving", "#686863", .91)
    cream = m.mat("Salt bleached fascia", "#e0d1b3", .81, finish="concrete")
    gold = m.mat("Honey sandstone box girder", "#bf9d6c", .86, finish="concrete")
    soffit = m.mat("Cool formboard soffit", "#aaa994", .90, finish="concrete")
    pier = m.mat("Fog grey pier concrete", "#b4bdad", .87, finish="concrete")
    plinth = m.mat("Warm abutment concrete", "#ac9d81", .89, finish="concrete")
    rail = m.mat("Burnt orange safety rail", "#d58040", .46, .31)
    steel = m.mat("Sea grey galvanized steel", "#95a5a0", .51, .49)
    dark = m.mat("Bearing graphite", "#384b4c", .73, .19)
    green = m.mat("Pacific green guide enamel", "#20574f", .46, .23)
    back = m.mat("Oxidized sign back", "#597975", .51, .37)
    ivory = m.mat("Reflective ivory", "#f0ebd8", .60, emission=.08)
    white = m.mat("Lane marking ivory", "#e6e2d4", .86)
    amber = m.mat("California amber", "#eab253", .72)
    opal = m.mat("Lantern diffuser", "#ffe4a9", .35, emission=.35)

    def loft(rows, faces, caps=(True, True)):
        # All section rings look in the sweep direction.
        n = len(rows[0])
        for a, b in zip(rows, rows[1:]):
            for i, mat in enumerate(faces):
                if mat:
                    j = (i + 1) % n
                    m.quad(mat, a[i], a[j], b[j], b[i])
        for ring, close in zip((rows[0][::-1], rows[-1]), caps):
            if close:
                centre = tuple(sum(axis) / n for axis in zip(*ring))
                for i in range(n):
                    m.tri(next(mat for mat in faces if mat), centre, ring[i - 1], ring[i])

    def profile(path, steps, outline, faces, caps=(True, True)):
        loft([[path(s, u, h) for u, h in outline(s)] for s in steps], faces, caps)

    def absolute(path, s, u, y):
        x, _, z = path(s, u)
        return x, y, z

    def frame(path, s):
        x, _, z = path(s, 0)
        x1, _, z1 = path(s, 1)
        ux, uz = x1 - x, z1 - z

        def place(along, u, y):
            return x - uz * along + ux * u, y, z + ux * along + uz * u

        return place, degrees(atan2(-uz, ux))

    def pavement(path, steps, bounds, split=False, walls=(True, True), caps=(True, True)):
        rows = []
        for s in steps:
            lo, hi = bounds(s)
            a, b = path(s, lo), path(s, hi)
            a_low = (a[0], max(0.0, a[1] - .42), a[2])
            b_low = (b[0], max(0.0, b[1] - .42), b[2])
            if path is lower:
                a_low, b_low = absolute(path, s, lo, 0), absolute(path, s, hi, 0)
            rows.append([a_low, b_low, b] + ([path(s, 0)] if split else []) + [a])
        faces = [soffit, cream if walls[1] else None, asphalt] + ([asphalt] if split else [])
        loft(rows, faces + [cream if walls[0] else None], caps)

    def band(path, steps, near, far, mat, h=.014):
        for a, b in zip(steps, steps[1:]):
            m.quad(mat, path(a, near(a), h), path(b, near(b), h),
                   path(b, far(b), h), path(a, far(a), h))

    def stripe(path, steps, at, mat, width=.145, h=.014):
        band(path, steps, lambda s: at(s) - width / 2, lambda s: at(s) + width / 2, mat, h)

    def barrier(path, steps, at, top_rail, caps=(True, True)):
        outline = [(-.29, -.018), (.29, -.018), (.29, .175), (.16, .43),
                   (.145, .63), (-.145, .63), (-.16, .43), (-.29, .175)]
        profile(path, steps, lambda s: [(at(s) + u, h) for u, h in outline], [cream] * 8, caps)
        if not top_rail:
            return
        # Folded metal cap on freestanding shoes, leaving daylight above the concrete.
        head = [(-.098, .845), (.098, .845), (.112, .93), (.085, .995), (-.085, .995), (-.112, .93)]
        profile(path, steps, lambda s: [(at(s) + u, h) for u, h in head], [top_rail] * 6, caps)
        for s in stations(steps[0], steps[-1], spacing=4.0)[:-1]:
            t = min(s + .48, steps[-1])
            y = path(t, at(t))[1]
            place, yaw = frame(path, t)
            m.box(steel, place(0, at(t), y + .742), (.115, .234, .145), yaw)

    merge = -CX

    def aux(path, s):
        distance = CZ - s if path is lower else s - merge
        lane = 3.45 if path is lower else 3.60
        return 2 * RAMP_HALF + (lane - 2 * RAMP_HALF) * smooth(distance / 31)

    def main_road(path, half, begin, end, join, shared_first):
        shared = (begin, join) if shared_first else (join, end)
        separate = (join, end) if shared_first else (begin, join)
        approach = -1 if shared_first else 1
        taper_end = join + approach * 31
        branch = sorted({*shared, *stations(min(taper_end, join), max(taper_end, join))})
        trunk = list(separate)
        ends = (True, False) if shared_first else (False, True)
        pavement(path, branch, lambda s: (-half, half), True, (False, True), ends)
        pavement(path, trunk, lambda s: (-half, half), True, (True, True), ends[::-1])
        pavement(path, branch, lambda s: (-half - aux(path, s), -half), False, (True, False), ends)
        all_steps = [begin, end]
        barrier(path, all_steps, lambda s: half - .29, rail if path is upper else steel)
        barrier(path, branch, lambda s: -half - aux(path, s) + .29, rail, ends)
        free = (join + 17.5, end) if shared_first else (begin, join - 17.5)
        barrier(path, free, lambda s: -half + .29, rail if path is upper else steel)
        barrier(path, all_steps, lambda s: 0.0, None)
        divider = 4.06 if path is lower else 4.38
        edge = 7.51 if path is lower else 7.98
        for side in (-1, 1):
            stripe(path, all_steps, lambda s: side * .73, amber)
            for s in range(ceil(begin + 1), int(end), 11):
                stripe(path, [s, min(s + 3.6, end)], lambda t: side * divider, white, .17)
        stripe(path, all_steps, lambda s: edge, white)
        stripe(path, trunk, lambda s: -edge, white)

        def outer_line(s):
            k = smooth(abs(s - join) / 31)
            return -half - aux(path, s) + .87 + k * (half - edge - .87)

        stripe(path, branch, outer_line, white)
        gore_end = join + approach * 23
        taper = stations(min(join, gore_end), max(join, gore_end))

        def taper_line(s):
            return -edge + (-half - RAMP_HALF + 1.99 + edge) * (1 - smooth(abs(s - join) / 23))

        stripe(path, taper, lambda s: -edge, white, .18)
        stripe(path, taper, taper_line, white, .18)
        for d in (2, 6, 10, 14):
            s = join + approach * d
            e = s + approach * 1.45
            a, b = taper_line(s) + .09, -edge - .09
            if b - a > .32:
                q = [path(s, a, .020), path(e, b, .020), path(e + .41, b, .020), path(s + .41, a, .020)]
                m.quad(white, *reversed(q))
        d = 26
        while d < abs(shared[1] - shared[0]):
            a = join + approach * d
            b = join + approach * min(d + 3.6, abs(shared[1] - shared[0]))
            stripe(path, sorted((a, b)), lambda s: -edge, white, .17)
            d += 11

    main_road(lower, LOWER_HALF, -92, 92, CZ, True)
    main_road(upper, UPPER_HALF, -100, 100, merge, False)
    split_d, abut = 17.5, 39.5
    arc = stations(0, LENGTH, (split_d, abut, LENGTH - split_d))
    pavement(ramp, arc, lambda s: (-RAMP_HALF, RAMP_HALF), caps=(False, False))
    barrier(ramp, arc, lambda s: -RAMP_HALF + .29, rail, (False, False))
    inner_arc = [s for s in arc if split_d <= s <= LENGTH - split_d]
    barrier(ramp, inner_arc, lambda s: RAMP_HALF - .29, rail)
    stripe(ramp, arc, lambda s: -RAMP_HALF + .87, white)
    for start, end, paint in ((0, 19, white), (19, LENGTH - 19, amber), (LENGTH - 19, LENGTH, white)):
        stripe(ramp, stations(start, end, arc), lambda s: 1.99, paint)

    # The asphalt gores close the narrow wedges between the diverging structures.
    for is_entry in (True, False):
        steps = [s for s in arc if s <= split_d] if is_entry else [s for s in arc if s >= LENGTH - split_d]
        rows = []
        for s in steps:
            p = ramp(s, RAMP_HALF)
            q = lower(p[2], -LOWER_HALF) if is_entry else upper(-p[0], -UPPER_HALF)
            rows.append([p, q, (q[0], max(0, q[1] - .36), q[2]),
                         (p[0], max(0, p[1] - .36), p[2])])
        for a, b in zip(rows, rows[1:]):
            m.tri(island, a[0], b[0], b[1])
            m.tri(island, a[0], b[1], a[1])
            m.tri(soffit, a[3], a[2], b[2])
            m.tri(soffit, a[3], b[2], b[3])
        end = rows[-1][::-1] if is_entry else rows[0]
        m.quad(cream, *end)

    # The main box has a level soffit and full-depth diaphragms at its open-road ends.
    def upper_box(s, u, h):
        return absolute(upper, s, u, UPPER_Y + h)

    main_box = [(-8.86, -.30), (-7.23, -.64), (-5.35, -1.78),
                (5.35, -1.78), (7.23, -.64), (8.86, -.30)]
    profile(upper_box, [-100, 100], lambda s: main_box, [gold, gold, soffit, gold, gold, soffit])

    def wing(s, u, h=0):
        return upper(s, -UPPER_HALF - aux(upper, s) / 2 + u, h)

    def girder(path, steps, width, caps):
        def outline(s):
            w = width(s)
            return [(-w + .28, -.29), (-w * .68, -.78), (-w * .55, -1.27),
                    (w * .55, -1.27), (w * .68, -.78), (w - .28, -.29)]

        def level(s, u, h):
            return absolute(path, s, u, path(s, 0)[1] + h)

        profile(level, steps, outline, [gold, gold, soffit, gold, gold, soffit], caps)

    girder(ramp, [s for s in arc if s >= abut], lambda s: RAMP_HALF, (True, False))
    girder(wing, stations(merge, 100), lambda s: aux(upper, s) / 2, (False, True))

    # A retaining block rises out of the lower carriageway into a seated span.
    retaining = [s for s in arc if s <= abut]
    rows = []
    for s in retaining:
        up = lambda u: max(.012, ramp(s, u)[1] - .385)
        rows.append([absolute(ramp, s, -2.91, 0), absolute(ramp, s, 2.91, 0),
                     absolute(ramp, s, 2.79, up(2.79)), absolute(ramp, s, -2.79, up(-2.79))])
    loft(rows, [plinth, plinth, soffit, plinth])
    for s in range(18, 40, 4):
        for u in (-2.89, 2.89):
            base = ramp(s, u)[1] - .42
            m.beam(plinth, absolute(ramp, s, u, .04), absolute(ramp, s, u, max(.05, base)), .075)

    def bent(path, s, u, bottom, spread):
        place, yaw = frame(path, s)
        large = spread > 2
        length = 2.95 if large else 1.86
        width = 3.0 if large else 1.44

        def pier_piece(mat, levels):
            rows = []
            for at, y, along, across in levels:
                a, b = along / 2, across / 2
                cut = min(a, b) * .32
                ring = [(-a + cut, -b), (a - cut, -b), (a, -b + cut), (a, b - cut),
                        (a - cut, b), (-a + cut, b), (-a, b - cut), (-a, -b + cut)]
                rows.append([place(x, at + z, y) for x, z in ring])
            loft(rows, [mat] * 8)

        fork = .37 * bottom
        pier_piece(plinth, [(u, 0, length + .85, width + 1.24),
                            (u, .37, length + .85, width + 1.24), (u, .58, length + .44, width + .74)])
        pier_piece(pier, [(u, .55, length + .08, width + .27), (u, fork, length, width)])
        for side in (-1, 1):
            seat = u + side * spread
            leg = 1.42 if large else .69
            pier_piece(pier, [(u + side * width * .23, fork - .18, length, width * .49),
                              (u + side * spread * .67, bottom - 1.35, length - .2, leg),
                              (seat, bottom - .46, length - .08, leg + .16)])
            for mat, y, h, across, along in ((cream, -.355, .25, leg + .39, length + .14),
                                           (dark, -.135, .20, leg + .03, length - .28),
                                           (steel, -.025, .055, leg + .15, length - .18)):
                m.box(mat, place(0, seat, bottom + y), (across, h, along), yaw)

    for x in (-97, -68, -38, -7, 17, 67, 96):
        bent(upper, -x, 0, UPPER_Y - 1.78, 4.2)
    for s in (61, 85, 109):
        bent(ramp, s, 0, ramp(s, 0)[1] - 1.27, 1.24)
    for s in (69, 97):
        bent(wing, s, 0, wing(s, 0)[1] - 1.27, .84)

    def lamp(path, s, u, inward):
        place, yaw = frame(path, s)
        y = path(s, u)[1]
        top = 6.10
        for da, dh, db, dh2, w in ((0, .60, 0, 3.85, .155), (0, 3.85, .21, 5.37, .13),
                                   (.21, 5.37, .77, 5.91, .12), (.77, 5.91, 2.13, top, .11)):
            m.beam(steel, place(0, u + inward * da, y + dh), place(0, u + inward * db, y + dh2), w)
        m.box(green, place(0, u + inward * 2.23, y + top), (.82, .18, .32), yaw)
        m.box(opal, place(0, u + inward * 2.26, y + top - .095), (.65, .055, .25), yaw)

    for s in (-88, -39, 8, 55, 94):
        lamp(upper, s, UPPER_HALF - .29, -1)
    for s in (-79, -33, 12, 72):
        lamp(lower, s, LOWER_HALF - .29, -1)
    for s in (12, 53, 96):
        lamp(ramp, s, -RAMP_HALF + .29, 1)

    def guide(path, s, post, boards):
        place, yaw = frame(path, s)
        y = path(s, post)[1]
        tip = max(u + w / 2 for u, w, *_ in boards) + .34
        m.box(cream, place(0, post, y + .55), (.77, 1.13, .86), yaw)
        m.beam(steel, place(0, post, y + 1.08), place(0, post, y + 7.69), .36)
        for h in (6.90, 7.60):
            m.beam(steel, place(.34, post, y + h), place(.34, tip, y + h), .165)
        bays = stations(post, tip, spacing=1.60)
        for i, (a, b) in enumerate(zip(bays, bays[1:])):
            low, high = (6.93, 7.57) if i % 2 == 0 else (7.57, 6.93)
            m.beam(back, place(.34, a, y + low), place(.34, b, y + high), .104)
        m.beam(steel, place(0, post, y + 4.73), place(.34, post + 2.45, y + 6.91), .17)
        for u, w, first, second, exit_tab in boards:
            m.box(back, place(.01, u, y + 6.91), (w, 2.02, .22), yaw)
            m.box(ivory, place(-.112, u, y + 6.91), (w - .09, 1.94, .055), yaw)
            m.box(green, place(-.151, u, y + 6.91), (w - .20, 1.82, .040), yaw)
            m.sign(first, place(-.179, u, y + 7.28), w - .53, .59, yaw)
            m.sign(second, place(-.181, u + .32, y + 6.52), w - 1.40, .49, yaw)
            # A directional arrow is metalwork on the panel, including at the split.
            ax = u - w / 2 + .65
            def arrow_point(dx, dy):
                if exit_tab:
                    dx, dy = (-dx - dy) / 2**.5, (dx - dy) / 2**.5
                return place(-.181, ax - dx, y + 6.50 + dy)

            m.quad(ivory, *(arrow_point(x, h) for x, h in
                            ((-.07, -.015), (.07, -.015), (.07, .29), (-.07, .29))))
            m.tri(ivory, *(arrow_point(x, h) for x, h in ((-.255, -.015), (0, -.29), (.255, -.015))))
            if exit_tab:
                m.box(amber, place(-.075, u - w / 2 + 1.25, y + 8.18), (2.50, .51, .17), yaw)
                m.sign("EXIT  6", place(-.165, u - w / 2 + 1.25, y + 8.18), 1.99, .32, yaw, "#343d37")

    guide(lower, -76, -LOWER_HALF - aux(lower, -76) + .28,
          [(-10.02, 4.95, "Bayline West", "Marina", True), (-4.35, 5.81, "Civic Center", "Port Blvd", False)])
    guide(upper, -74, -UPPER_HALF + .28, [(-4.44, 7.15, "West Bayline", "Marina   2 mi", False)])
    m.box(green, (42, UPPER_Y - .04, UPPER_Z - UPPER_HALF - .064), (9.16, .88, .16))
    m.sign("GOLDEN STACK", (42, UPPER_Y - .04, UPPER_Z - UPPER_HALF - .151), 8.06, .62)
