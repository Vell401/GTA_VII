"""Egret beach patrol. The watch room looks seaward (-Z), the open door is landward."""

from math import atan2, ceil, degrees, dist, hypot


TITLE = "Пост спасателей Egret"
CATEGORY = "Чистота и сервис"

DECK = 2.10
HALF_WIDTH, FRONT, REAR = 3.02, -3.05, 2.42
RAIL_X, RAIL_FRONT, RAIL_REAR = HALF_WIDTH - .08, FRONT + .08, REAR - .06
STAIR_X, STAIR_WIDTH = .79, 1.54
STAIR_LEFT, STAIR_RIGHT = STAIR_X - STAIR_WIDTH / 2, STAIR_X + STAIR_WIDTH / 2
RISERS, GOING = 14, .31
RISE = DECK / RISERS
TOE = REAR + (RISERS - 1) * GOING
DOOR_LEFT, DOOR_RIGHT, WALL_BACK = .18, 1.40, .98
DOOR_HEAD, SILL, HEAD = DECK + 2.18, DECK + .97, DECK + 2.24

# The wheelhouse windshield leans out over a five-sided sill.
SILL_PLAN = ((-1.43, -1.36), (1.43, -1.36), (1.92, -.87),
             (1.92, WALL_BACK), (-1.92, WALL_BACK), (-1.92, -.87))
HEAD_PLAN = ((-1.48, -1.62), (1.48, -1.62), (2.01, -1.09),
             (1.92, WALL_BACK), (-1.92, WALL_BACK), (-2.01, -1.09))
PILINGS = (-2.40, -.03, 1.92)
# Each rib gives the two ends of the folded, asymmetric sun visor.
EAVES = ((-2.54, -1.89, 1.12), (-2.16, -2.40, 1.42), (-.46, -2.56, 1.44),
         (1.94, -2.47, 1.39), (2.57, -1.84, 1.13))

RAILS = (((-RAIL_X, RAIL_FRONT), (RAIL_X, RAIL_FRONT)),
         ((-RAIL_X, RAIL_FRONT), (-RAIL_X, RAIL_REAR)),
         ((RAIL_X, RAIL_FRONT), (RAIL_X, RAIL_REAR)),
         ((-RAIL_X, RAIL_REAR), (STAIR_LEFT, RAIL_REAR)),
         ((STAIR_RIGHT, RAIL_REAR), (RAIL_X, RAIL_REAR)))


def _mix(a, b, t):
    return tuple(p + (q - p) * t for p, q in zip(a, b))


def _at(plan, y):
    return plan[0], y, plan[1]


def _soffit(x, z):
    return DECK + 2.40 + .078 * (WALL_BACK - z) + .072 * abs(x + .46)


def _stair_y(z):
    return DECK - (z - REAR) * RISE / GOING


def _wall_box(a, b, low, high, thickness):
    length = dist(a, b)
    yaw = degrees(atan2(a[1] - b[1], b[0] - a[0]))
    return (_at(_mix(a, b, .5), (low + high) / 2), (length, high - low, thickness), yaw)


def _braces():
    for z in (PILINGS[0], PILINGS[-1]):
        for side in (-1, 1):
            yield (side * 2.48, .91, z), (side * 1.47, 1.82, z)
    for x in (-2.48, 2.48):
        for i, (a, b) in enumerate(zip(PILINGS, PILINGS[1:])):
            low, high = (a, b) if i == 0 else (b, a)
            yield (x, .43, low), (x, 1.82, high)


def _collision():
    boxes = [((0, DECK - .095, (FRONT + REAR) / 2),
              (2 * HALF_WIDTH, .19, REAR - FRONT), 0)]
    for z in PILINGS:
        boxes.append(((0, 1.835, z), (5.61, .26, .22), 0))
        for x in (-2.48, 2.48):
            boxes.append(((x, .91, z), (.292, 1.82, .292), 0))
    for a, b in _braces():
        # Short boxes follow the diagonal timbers. The sand between them is clear.
        for j in range(3):
            p, q = _mix(a, b, j / 3), _mix(a, b, (j + 1) / 3)
            boxes.append((_mix(p, q, .5), tuple(abs(v - u) + .115 for u, v in zip(p, q)), 0))
    for a, b in RAILS:
        boxes.append(_wall_box(a, b, DECK + .035, DECK + 1.01, .074))

    for i in range(1, RISERS + 1):
        nose = REAR + (RISERS - i) * GOING
        # An intermediate ledge, one half-rise ahead of each nosing, lets the
        # rounded foot of the 72 cm player capsule climb with move_and_slide.
        top = (i - .5) * RISE
        thickness = min(top, .10)
        boxes.append(((STAIR_X, top - thickness / 2, nose + .055),
                      (STAIR_WIDTH, thickness, .11), 0))
        if i < RISERS:
            depth = GOING - .11
            boxes.append(((STAIR_X, i * RISE - .05, nose - depth / 2),
                          (STAIR_WIDTH, .10, depth), 0))
    for x in (STAIR_LEFT, STAIR_RIGHT):
        for j in range(5):
            z = REAR + (TOE - REAR) * (j + .5) / 5
            boxes.append(((x, _stair_y(z) + .51, z), (.078, 1.11, (TOE - REAR) / 5), 0))

    for i in (0, 1, 2, 4, 5):
        j = (i + 1) % len(SILL_PLAN)
        boxes.append(_wall_box(SILL_PLAN[i], SILL_PLAN[j], DECK, SILL, .14))
        a = _mix(SILL_PLAN[i], HEAD_PLAN[i], .5)
        b = _mix(SILL_PLAN[j], HEAD_PLAN[j], .5)
        boxes.append(_wall_box(a, b, SILL, HEAD + .15, .16))
    for a, b in ((-1.92, DOOR_LEFT + .035), (DOOR_RIGHT - .035, 1.92)):
        boxes.append(_wall_box((a, WALL_BACK), (b, WALL_BACK), DECK, HEAD + .15, .15))
    boxes.append(_wall_box((DOOR_LEFT, WALL_BACK), (DOOR_RIGHT, WALL_BACK),
                           DOOR_HEAD - .034, HEAD + .15, .15))
    boxes.append(((-.48, DECK + 1.08, 1.105), (1.20, 2.16, .08), 0))

    for (x0, f0, b0), (x1, f1, b1) in zip(EAVES, EAVES[1:]):
        x, front, back = (x0 + x1) / 2, (f0 + f1) / 2, (b0 + b1) / 2
        for j in range(3):
            z = front + (back - front) * (j + .5) / 3
            boxes.append(((x, _soffit(x, z) + .068, z),
                          (x1 - x0, .14, (back - front) / 3), 0))
    boxes.extend([
        ((-.10, DECK + .894, -1.026), (2.54, .073, .49), 0),
        ((-.96, DECK + .34, -.22), (.37, .68, .35), 0),
        ((-.96, DECK + .78, -.035), (.34, .29, .065), 0),
        ((-.52, DECK + .425, FRONT - .078), (2.76, .40, .119), 0),
    ])
    return boxes


COLLIDERS = _collision()


def _platform(m, cedar, driftwood, steel):
    for z in PILINGS:
        m.box(driftwood, (0, 1.835, z), (5.61, .26, .22))
        for x in (-2.48, 2.48):
            m.cyl(driftwood, (x, .91, z), .174, 1.82, 10, .148)
            m.cyl(steel, (x, 1.59, z), .156, .078, 10)
    for a, b in _braces():
        m.beam(driftwood, a, b, .137, .174)
    for x in (-2.86, -2.01, -1.17, -.35, .48, 1.30, 2.12, 2.86):
        m.box(driftwood, (x, 1.978, (FRONT + REAR) / 2),
              (.113, .16, REAR - FRONT - .085))
    plank = (REAR - FRONT) / 30
    for i in range(30):
        m.box(cedar, (0, DECK - .035, FRONT + (i + .5) * plank),
              (2 * HALF_WIDTH, .07, plank - .007))
    for z in (FRONT, REAR):
        m.box(cedar, (0, DECK - .137, z), (2 * HALF_WIDTH, .138, .065))
    for x in (-HALF_WIDTH, HALF_WIDTH):
        m.box(cedar, (x, DECK - .137, (FRONT + REAR) / 2), (.056, .138, REAR - FRONT))


def _rails_and_stair(m, cedar, driftwood, metal, shell):
    posts = set()
    for a, b in RAILS:
        bays = ceil(dist(a, b) / 1.55)
        for i in range(bays + 1):
            x, z = (round(v, 5) for v in _mix(a, b, i / bays))
            if (x, z) not in posts:
                m.box(metal, (x, DECK + .47, z), (.070, 1.045, .070))
                posts.add((x, z))
        for h, width, thick, mat in ((.33, .033, .045, metal), (.65, .033, .045, metal),
                                     (.987, .091, .070, cedar)):
            m.beam(mat, _at(a, DECK + h), _at(b, DECK + h), width, thick)
    for i in range(1, RISERS):
        nose = REAR + (RISERS - i) * GOING
        h = i * RISE
        m.box(cedar, (STAIR_X, h - .038, nose - GOING / 2 + .013),
              (STAIR_WIDTH + .035, .076, GOING + .026))
        if i in (1, RISERS - 1):
            m.box(shell, (STAIR_X, h + .001, nose - .022), (STAIR_WIDTH - .09, .002, .043))
    for x in (STAIR_LEFT, STAIR_RIGHT):
        m.beam(driftwood, (x, DECK - .144, REAR - .05), (x, .103, TOE + .045), .118, .205)
        for k in (3, 6, 9, 13):
            z = REAR + GOING * k - .036
            m.box(metal, (x, _stair_y(z) + .44, z), (.066, 1.10, .067))
        for h, width, thick, mat in ((.45, .044, .044, metal), (.987, .087, .069, cedar)):
            m.beam(mat, (x, DECK + h, RAIL_REAR), (x, _stair_y(TOE) + h, TOE), width, thick)


def _panel(m, outside, inside, a, b, c, d, thickness=.105):
    """Closed panel with a,b at the sill and c,d above them, seen along the facade."""
    dx, dz = b[0] - a[0], b[2] - a[2]
    scale = thickness / hypot(dx, dz)
    face = [a, c, d, b]
    back = [(x - dz * scale, y, z + dx * scale) for x, y, z in face]
    m.quad(outside, *face)
    m.quad(inside, *reversed(back))
    for i in range(4):
        m.quad(outside, face[i - 1], back[i - 1], back[i], face[i])


def _wheelhouse(m, enamel, frame, shell, glass):
    for i, a in enumerate(SILL_PLAN):
        j = (i + 1) % len(SILL_PLAN)
        b, c, d = SILL_PLAN[j], HEAD_PLAN[i], HEAD_PLAN[j]
        # Standing at the back, the door and its jambs fill the gap in this band.
        if i != 3:
            _panel(m, enamel, shell, _at(a, DECK), _at(b, DECK), _at(a, SILL), _at(b, SILL))
            m.beam(frame, _at(a, DECK + .067), _at(b, DECK + .067), .118, .095)
            m.beam(shell, _at(a, SILL), _at(b, SILL), .205, .075)
            cuts = {0: (0, .38, 1), 2: (0, .68, 1), 4: (0, .32, 1)}.get(i, (0, 1))
            for start, end in zip(cuts, cuts[1:]):
                low_a, low_b = [_at(_mix(a, b, t), SILL) for t in (start, end)]
                up_a, up_b = [_at(_mix(c, d, t), HEAD) for t in (start, end)]
                if (i == 2 and end == 1) or (i == 4 and start == 0):
                    _panel(m, enamel, shell, low_a, low_b, up_a, up_b)
                else:
                    m.quad(glass, low_a, up_a, up_b, low_b)
                m.beam(frame, low_a, up_a, .069 if start else .088, .09)
            m.beam(frame, _at(c, HEAD), _at(d, HEAD), .12, .077)
        _panel(m, enamel, shell, _at(c, HEAD), _at(d, HEAD),
               _at(c, _soffit(*c) + .008), _at(d, _soffit(*d) + .008))
    # Folded metal louvers on the two opaque aft returns ventilate a battery locker.
    for side in (-1, 1):
        for i in range(4):
            y = SILL + .30 + i * .113
            m.box(frame, (side * 1.952, y, .656), (.057, .055, .39))
            m.box(shell, (side * 1.977, y + .026, .656), (.069, .026, .40))


def _service_door(m, enamel, frame, shell, steel, glass, opal):
    for a, b in ((-1.92, DOOR_LEFT), (DOOR_RIGHT, 1.92)):
        m.box(enamel, ((a + b) / 2, (DECK + HEAD) / 2, WALL_BACK),
              (b - a, HEAD - DECK, .114))
    m.box(enamel, (STAIR_X, (HEAD + DOOR_HEAD) / 2, WALL_BACK),
          (DOOR_RIGHT - DOOR_LEFT, HEAD - DOOR_HEAD, .114))
    for x in (DOOR_LEFT, DOOR_RIGHT):
        m.box(shell, (x, (DECK + DOOR_HEAD) / 2, WALL_BACK),
              (.07, DOOR_HEAD - DECK, .173))
    m.box(shell, (STAIR_X, DOOR_HEAD, WALL_BACK), (1.29, .068, .18))
    m.box(steel, (STAIR_X, DECK + .008, WALL_BACK), (1.22, .016, .19))
    # The sliding leaf rests beside the opening. Its vision light and recessed pull
    # sit below the weather hood and the two carriages on the exposed track.
    left, right, z = -1.08, .12, 1.105
    low, high = DECK + .034, DECK + 2.15
    v0, v1, u0, u1 = DECK + 1.14, DECK + 1.75, -.86, -.24
    for a, b, lo, hi in ((left, right, low, v0), (left, right, v1, high),
                         (left, u0, v0, v1), (u1, right, v0, v1)):
        m.box(frame, ((a + b) / 2, (lo + hi) / 2, z), (b - a, hi - lo, .073))
    m.box(glass, ((u0 + u1) / 2, (v0 + v1) / 2, z), (u1 - u0, v1 - v0, .015))
    for y in (v0, v1):
        m.box(steel, ((u0 + u1) / 2, y, z + .032), (u1 - u0 + .03, .028, .027))
    m.box(steel, (.005, DECK + 1.02, z + .041), (.083, .203, .010))
    m.box(frame, (.005, DECK + 1.02, z + .049), (.046, .148, .009))
    m.box(frame, (.095, DOOR_HEAD + .154, 1.116), (2.81, .083, .105))
    m.box(shell, (.095, DOOR_HEAD + .211, 1.142), (2.88, .036, .201))
    for x in (left + .21, right - .21):
        m.box(steel, (x, DOOR_HEAD + .021, 1.145), (.062, .201, .051))
    # A caged bulkhead lamp and the service plaque mark the entrance at dusk.
    x, y = 1.65, DECK + 1.79
    lens = [(-.081, -.068), (-.061, -.104), (.061, -.104), (.081, -.068),
            (.081, .068), (.061, .104), (-.061, .104), (-.081, .068)]
    m.profile(frame, [(x + u * 1.20, y + v * 1.16) for u, v in lens], 1.029, 1.100)
    m.profile(opal, [(x + u, y + v) for u, v in lens], 1.101, 1.134)
    for dy in (-.059, .059):
        m.box(steel, (x, y + dy, 1.137), (.162, .010, .013))
    m.box(frame, (-1.52, DECK + 1.80, 1.043), (.704, .270, .025))
    m.sign("OCEAN RESCUE", (-1.52, DECK + 1.80, 1.059), .648, .143, 180)


def _visor(m, enamel, shell, cedar, frame):
    rows = []
    for x, front, back in EAVES:
        z_values = (front, front + .18, back)
        under = [_at((x, z), _soffit(x, z)) for z in z_values]
        over = [(u, y + depth, v) for (u, y, v), depth in zip(under, (.063, .13, .153))]
        rows.append((under, over))
    for i, ((a, b), (c, d)) in enumerate(zip(rows, rows[1:])):
        for j in range(2):
            k = j + 1
            m.quad(enamel, b[j], b[k], d[k], d[j])
            m.quad(shell, a[j], c[j], c[k], a[k])
            if i == 0:
                m.quad(shell, a[j], a[k], b[k], b[j])
            if i == len(rows) - 2:
                m.quad(shell, c[j], d[j], d[k], c[k])
        m.quad(shell, a[0], b[0], d[0], c[0])
        m.quad(frame, a[-1], c[-1], d[-1], b[-1])
    for x, front, back in EAVES[1:-1]:
        z0, z1 = front + .18, back - .035
        m.beam(enamel, (x, _soffit(x, z0) + .139, z0),
               (x, _soffit(x, z1) + .162, z1), .035, .021)
    for x in (-1.45, .35, 1.46):
        m.beam(cedar, (x, _soffit(x, -2.29) - .04, -2.29),
               (x, _soffit(x, -1.40) - .04, -1.40), .086, .083)


def _equipment(m, cedar, shell, frame, steel, orange, enamel):
    # Low counter and radio leave a turning space between the door and watch position.
    m.box(cedar, (-.10, DECK + .894, -1.026), (2.54, .073, .49))
    for x in (-1.20, .97):
        m.beam(steel, (x, DECK + .53, -1.23), (x, DECK + .857, -.837), .045, .051)
    m.box(cedar, (-.10, DECK + .954, -1.250), (2.54, .060, .031))
    radio = [(.464, .958), (.490, .930), (.809, .930), (.850, .971),
             (.850, 1.046), (.817, 1.087), (.496, 1.087), (.464, 1.055)]
    m.profile(frame, [(u, DECK + v) for u, v in radio], -1.22, -1.02)
    m.box(enamel, (.580, DECK + 1.031, -1.015), (.159, .047, .011))
    for x in (.520, .550, .581, .612):
        m.box(shell, (x, DECK + 1.027, -1.008), (.014, .018, .003))
    for x in (.696, .750):
        m.box(steel, (x, DECK + 1.025, -1.006), (.032, .043, .030))
    for x in (.53, .58, .63, .68):
        m.box(steel, (x, DECK + .974, -1.015), (.024, .012, .012))
    m.beam(frame, (.80, DECK + 1.071, -1.17), (.83, DECK + 1.37, -1.20), .016)

    chart_y = DECK + .937
    m.box(shell, (-.39, chart_y - .004, -1.012), (.626, .008, .323))
    coast = [(-.68, -.951), (-.58, -.967), (-.508, -1.031), (-.438, -1.039),
             (-.38, -1.104), (-.314, -1.082), (-.258, -1.035), (-.108, -1.021)]
    for a, b in zip(coast, coast[1:]):
        m.quad(enamel, _at(a, chart_y + .002), _at((a[0], -.88), chart_y + .002),
               _at((b[0], -.88), chart_y + .002), _at(b, chart_y + .002))
    for x, z in (coast[1], coast[3], coast[6]):
        m.box(orange, (x, chart_y + .004, z), (.018, .002, .018), 45)
    for x in (-.160, -.145, -.128):
        m.box(frame, (x, chart_y + .002, -1.145), (.007, .002, .020))
    m.cyl(steel, (-.96, DECK + .025, -.22), .146, .05, 12)
    m.cyl(steel, (-.96, DECK + .301, -.22), .039, .503, 10)
    seat = [(-.201, -.12), (-.149, -.185), (.149, -.185), (.201, -.12),
            (.192, .128), (.142, .181), (-.142, .181), (-.192, .128)]
    m.prism(frame, [(-.96 + u, -.22 + v) for u, v in seat], DECK + .513, DECK + .604)
    m.beam(steel, (-.96, DECK + .51, -.18), (-.96, DECK + .79, -.026), .059, .037)
    back = [(-.152, .687), (.152, .687), (.180, .713), (.180, .844),
            (.125, .902), (-.124, .902), (-.180, .844), (-.180, .713)]
    m.profile(frame, [(-.96 + u, DECK + v) for u, v in back], -.065, .002)
    # A rescue can hangs in a formed cradle next to the open service door.
    x, y, z = -1.51, DECK + 1.17, 1.166
    outline = [(-.083, -.433), (.063, -.433), (.122, -.359), (.137, .203),
               (.078, .330), (0, .417), (-.086, .322), (-.140, .192), (-.139, -.302)]
    m.box(steel, (x, y - .142, 1.076), (.245, .066, .145))
    m.profile(orange, [(x + u, y + v) for u, v in outline], z - .047, z + .057)
    for side in (-1, 1):
        grip = [(x + side * u, y + v, z + .016)
                for u, v in ((.104, -.243), (.188, -.171), (.188, .124), (.105, .202))]
        for a, b in zip(grip, grip[1:]):
            m.beam(orange, a, b, .032, .040)


def _rescue_board(m, orange, shell, frame, steel):
    cx, cy, cz = -.52, DECK + .425, FRONT - .078
    widths = ((-1.38, .107), (-1.27, .188), (-.92, .233), (-.35, .252), (.34, .248),
              (.84, .219), (1.13, .161), (1.32, .091), (1.400, .021))
    # A crowned deck, rounded rails and spoon nose give the rescue paddleboard its rocker.
    section = ((0, -.057), (.69, -.048), (.95, -.025), (1, .004), (.91, .033),
               (0, .048), (-.91, .033), (-1, .004), (-.95, -.025), (-.69, -.048))
    rings = []
    for u, w in widths:
        rocker = max(0, u - .72) ** 2 * .106
        rings.append([(cx + u, cy + .052 * u + dy * w, cz - rocker + dz * min(1, w / .125))
                      for dy, dz in section])
    m._face(orange, rings[0][::-1])
    m._face(orange, rings[-1])
    for a, b in zip(rings, rings[1:]):
        for j in range(len(section)):
            k = (j + 1) % len(section)
            m.quad(shell if j in (3, 6) else orange, a[j], a[k], b[k], b[j])
    for u in (-.77, .70):
        x, y = cx + u, cy + u * .052
        m.beam(steel, (x, y - .16, RAIL_FRONT), (x, y - .24, cz - .016), .065, .054)
        m.beam(steel, (x, y - .24, cz - .016), (x, y - .17, cz - .071), .061, .044)
        for side in (-1, 1):
            points = [(x + shift, y + side * h, cz - d)
                      for shift, h, d in ((-.144, .151, .048), (-.103, .174, .084),
                                          (.110, .174, .084), (.147, .151, .048))]
            for a, b in zip(points, points[1:]):
                m.beam(frame, a, b, .024, .026)
    m.sign("RESCUE", (cx, cy, cz - .061), .819, .141)


def _mark_and_pennant(m, enamel, shell, steel, saffron):
    # The raised brow stays visible above the balcony rail from standing eye height.
    x, y, z = -.84, HEAD + .206, HEAD_PLAN[0][1] - .008
    bird = [(-.285, .168), (-.112, .064), (-.008, -.001), (.039, .053),
            (.107, .135), (.222, .161), (.163, .114), (.104, .105), (.065, .014),
            (.148, .005), (.277, -.010), (.143, -.030), (.046, -.037),
            (-.033, -.074), (-.139, -.056), (-.067, -.033), (-.175, .050)]
    m.profile(shell, [(x + u, y + v) for u, v in bird], z - .009, z)
    m.sign("EGRET", (.33, y - .004, z - .005), 1.54, .298)
    x, z = -1.68, .59
    base = _soffit(x, z) + .147
    top = base + 1.33
    m.cyl(steel, (x, base + .035, z), .110, .072, 10, .068)
    m.cyl(steel, (x, (base + top) / 2, z), .028, top - base, 10, .014)
    m.cyl(enamel, (x, top, z), .029, .040, 10, .017)
    stations = ((.018, 0, -.066, -.49), (.25, .048, -.101, -.418),
                (.48, .010, -.084, -.316), (.69, -.053, -.132, -.261),
                (.85, -.103, -.153, -.180))
    rows = [((x - u, top + lo, z + dz), (x - u, top + hi, z + dz))
            for u, dz, hi, lo in stations]
    for (a, b), (c, d) in zip(rows, rows[1:]):
        m.quad(saffron, a, b, d, c)
        m.quad(saffron, c, d, b, a)


def build(m):
    cedar = m.mat("Egret oiled cedar", "#ac8968", .78, finish="wood")
    driftwood = m.mat("Egret weathered pile timber", "#716656", .88, finish="wood")
    enamel = m.mat("Egret tidepool enamel", "#4d9592", .48, .20)
    frame = m.mat("Egret petrol blue frames", "#294a52", .55, .28)
    shell = m.mat("Egret oyster white", "#eee7d2", .54, .14)
    steel = m.mat("Egret bead-blasted alloy", "#a6afaa", .40, .63)
    glass = m.mat("Egret tempered sea glass", "#7eb4ba", .17, .15, alpha=.30)
    orange = m.mat("Egret rescue orange", "#e6653b", .43, .06)
    saffron = m.mat("Egret signal linen", "#f0b547", .84)
    opal = m.mat("Egret watch lamp", "#ffe4a6", .39, emission=.56)
    _platform(m, cedar, driftwood, steel)
    _rails_and_stair(m, cedar, driftwood, steel, shell)
    _wheelhouse(m, enamel, frame, shell, glass)
    _service_door(m, enamel, frame, shell, steel, glass, opal)
    _visor(m, enamel, shell, cedar, frame)
    _equipment(m, cedar, shell, frame, steel, orange, enamel)
    _rescue_board(m, orange, shell, frame, steel)
    _mark_and_pennant(m, enamel, shell, steel, saffron)
