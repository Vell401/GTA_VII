"""Twin-bay Mesa meter with a shared coin vault and separate curbside flags."""

from math import cos, hypot, pi, sin, tau


TITLE = "Паркомат Mesa"
CATEGORY = "Дорога и парковка"

POD_X = .115
POD_Y = 1.365
COLLIDERS = [
    ((0, .011, 0), (.178, .022, .164), 0),
    ((0, .050, 0), (.112, .056, .112), 0),
    ((0, .492, 0), (.076, .830, .076), 0),
    ((0, .942, 0), (.117, .087, .112), 0),
    ((0, 1.086, -.004), (.202, .209, .177), 0),
    ((0, 1.214, 0), (.261, .065, .166), 0),
    ((-POD_X, 1.347, 0), (.196, .206, .207), 0),
    ((POD_X, 1.347, 0), (.196, .206, .207), 0),
    ((-POD_X, 1.466, 0), (.138, .065, .221), 0),
    ((POD_X, 1.466, 0), (.138, .065, .221), 0),
]


def _clipped(cx, cy, width, height, clip):
    a, b = width / 2, height / 2
    return [(cx + x, cy + y) for x, y in (
        (-a + clip, -b), (a - clip, -b), (a, -b + clip), (a, b - clip),
        (a - clip, b), (-a + clip, b), (-a, b - clip), (-a, -b + clip))]


def _strip(m, mat, first, second):
    for i in range(len(first)):
        m.quad(mat, first[i - 1], first[i], second[i], second[i - 1])


def _cover(m, mat, outline, face, back, front):
    """Convex cover seated against another part. Only the rim and top are exposed."""
    seat = [(x, y, face * back) for x, y in outline]
    top = [(x, y, face * front) for x, y in outline]
    if face < 0:
        _strip(m, mat, top, seat)
        top.reverse()
    else:
        _strip(m, mat, seat, top)
    for i in range(1, len(top) - 1):
        m.tri(mat, top[0], top[i], top[i + 1])


def _shaft(m, paint, zinc, bright, ink):
    m.prism(zinc, _clipped(0, 0, .178, .164, .025), 0, .016)
    m.prism(paint, _clipped(0, 0, .173, .159, .025), .016, .022)
    for x in (-.060, .060):
        for z in (-.055, .055):
            m.cyl(ink, (x, .024, z), .012, .004, 10)
            m.cyl(bright, (x, .030, z), .0095, .009, 6)
    # A flared socket and a visible pinch collar retain the galvanised pipe.
    m.cyl(paint, (0, .034, 0), .060, .024, 20, .057)
    m.cyl(paint, (0, .052, 0), .057, .012, 20, .0455)
    m.cyl(paint, (0, .069, 0), .0455, .022, 20)
    m.cyl(ink, (0, .081, 0), .042, .004, 20)
    m.cyl(zinc, (0, .495, 0), .038, .830, 24)
    m.cyl(ink, (0, .893, 0), .044, .008, 20)
    m.cyl(paint, (0, .917, 0), .0475, .041, 20, .052)


def _vault(m, paint, zinc):
    # Section widths follow the cash can up into the fork under the two dials.
    rows = ((.926, .101, .097, .028), (.950, .121, .113, .030),
            (.985, .181, .147, .029), (1.012, .208, .164, .024),
            (1.183, .208, .164, .024), (1.203, .231, .168, .029),
            (1.227, .298, .173, .037), (1.252, .331, .161, .043))
    rings = [[(x, y, z) for x, z in _clipped(0, 0, w, d, clip)]
             for y, w, d, clip in rows]
    for lower, upper in zip(rings, rings[1:]):
        _strip(m, paint, upper, lower)
    for i in range(1, len(rings[0]) - 1):
        m.tri(paint, rings[0][0], rings[0][i], rings[0][i + 1])
        m.tri(paint, rings[-1][0], rings[-1][i + 1], rings[-1][i])
    for side in (-1, 1):
        fork = [(.027, 1.248), (.156, 1.241), (.190, 1.271),
                (.196, 1.318), (.084, 1.316), (.058, 1.269)]
        m.profile(paint, [(side * x, y) for x, y in fork], -.069, .069)
        # A shallow cast bead on the side of each branch catches the rim light.
        bead = [(.080, 1.263), (.147, 1.252), (.170, 1.276), (.167, 1.287),
                (.144, 1.267), (.085, 1.276)]
        for near, far in ((-.0725, -.068), (.068, .0725)):
            m.profile(zinc, [(side * x, y) for x, y in bead], near, far)


def _pod(m, cx, paint, steel, ink):
    """A pair of daylight hoods, two deep reveals and the split cast shell."""
    arch = [(-.061, -.113), (.061, -.113), (.081, -.100), (.097, -.074),
            (.106, -.035), (.106, .033)]
    arch.extend((.106 * cos(i * pi / 12), .033 + .106 * sin(i * pi / 12))
                for i in range(1, 13))
    arch.extend([(-.106, -.035), (-.097, -.074), (-.081, -.100)])

    def ring(sx, sy, depth, hood=0):
        return [(cx + u * sx, POD_Y + v * sy,
                 depth + hood * max(0, (v + .033) / .172)) for u, v in arch]

    sections = [
        (ink, ring(.83, .84, -.081)), (ink, ring(.86, .87, -.095, -.026)),
        (steel, ring(.91, .92, -.101, -.029)), (paint, ring(.984, .988, -.097, -.023)),
        (paint, ring(1.035, 1.022, -.076, -.009)), (paint, ring(1.047, 1.036, -.004)),
        (ink, ring(1.036, 1.027, -.002)), (ink, ring(1.036, 1.027, .002)),
        (steel, ring(1.047, 1.036, .004)), (paint, ring(1.035, 1.022, .076, .009)),
        (paint, ring(.984, .988, .097, .023)), (steel, ring(.91, .92, .101, .029)),
        (paint, ring(.86, .87, .095, .026)), (ink, ring(.83, .84, .081)),
    ]
    for (_, first), (mat, second) in zip(sections, sections[1:]):
        _strip(m, mat, first, second)
    for face, vertices in ((-1, sections[0][1]), (1, sections[-1][1])):
        for i in range(len(vertices)):
            a, b = vertices[i - 1], vertices[i]
            if face < 0:
                a, b = b, a
            m.tri(ink, (cx, POD_Y, face * .081), a, b)


def _mark(m, mat, cx, face, depth, points):
    """Convex printed shapes, in the reader's coordinates on either face."""
    ring = [(cx + face * u, y, face * depth) for u, y in points]
    if sum(points[i-1][0] * p[1] - p[0] * points[i-1][1] for i, p in enumerate(points)) < 0:
        ring.reverse()
    for i in range(1, len(ring) - 1):
        m.tri(mat, ring[0], ring[i], ring[i + 1])


def _glass_outline(cx, cy, radius, sill):
    outline = [(-radius + .012, sill), (radius - .012, sill),
               (radius, sill + .012), (radius, cy)]
    outline.extend((radius * cos(i * pi / 12), cy + radius * sin(i * pi / 12))
                   for i in range(1, 13))
    outline.append((-radius, sill + .012))
    return [(cx + x, y) for x, y in outline]


def _digit(m, ink, cx, u, y, value):
    # Six-sided LCD segments stop short of one another at the mitres.
    a, b = .0098, .019
    strokes = (((-a, b), (a, b)), ((a, b), (a, 0)), ((a, 0), (a, -b)),
               ((a, -b), (-a, -b)), ((-a, -b), (-a, 0)),
               ((-a, 0), (-a, b)), ((-a, 0), (a, 0)))
    for index in {"0": (0, 1, 2, 3, 4, 5), "3": (0, 1, 2, 3, 6),
                  "6": (0, 2, 3, 4, 5, 6)}[value]:
        (x0, y0), (x1, y1) = strokes[index]
        length = hypot(x1 - x0, y1 - y0)
        dx, dy = (x1 - x0) / length, (y1 - y0) / length
        t = .0020
        ends = ((.0009, 0), (.0009 + t, t), (length - .0009 - t, t),
                (length - .0009, 0), (length - .0009 - t, -t), (.0009 + t, -t))
        _mark(m, ink, cx, -1, .0886, [
            (u + x0 + step * dx - width * dy, y + y0 + step * dy + width * dx)
            for step, width in ends])


def _flag(m, cx, lens, ivory):
    # A traffic-side parking symbol, with a true counter in the bowl of the P.
    rings = []
    for left, radius in ((-.019, .021), (-.011, .013)):
        arc = [(radius * cos(i * pi / 8 - pi / 2),
                1.417 + radius * sin(i * pi / 8 - pi / 2)) for i in range(9)]
        rings.append([(left, 1.417 - radius), *arc, (left, 1.417 + radius)])
    outer, inner = rings
    for i in range(len(outer)):
        _mark(m, ivory, cx, 1, .089, [outer[i-1], outer[i], inner[i], inner[i-1]])
    _mark(m, ivory, cx, 1, .089, [(-.019, 1.374), (-.011, 1.374),
                                  (-.011, 1.396), (-.019, 1.396)])
    # Transverse prisms are moulded into the lower edge of the rear lens.
    for y, length in ((1.348, .083), (1.354, .098), (1.360, .111)):
        a, b = cx - length / 2, cx + length / 2
        low, ridge, high = (y - .0015, .088), (y, .0905), (y + .0015, .088)
        for start, end in ((low, ridge), (ridge, high)):
            m.quad(lens, (a, *start), (b, *start), (b, *end), (a, *end))
        m.tri(lens, (a, *low), (a, *ridge), (a, *high))
        m.tri(lens, (b, *low), (b, *high), (b, *ridge))


def _faces(m, cx, steel, ink, ivory, lcd, green, coral):
    paid = cx > 0
    flag = green if paid else coral
    window = _glass_outline(cx, 1.394, .075, 1.339)
    for face in (-1, 1):
        _cover(m, lcd if face < 0 else flag, window, face, .081, .088)
        # Each porcelain rocker points toward the same physical bay from either side.
        _cover(m, steel, _clipped(cx, 1.309, .144, .044, .010), face, .081, .090)
        _cover(m, ivory, _clipped(cx, 1.309, .136, .038, .008), face, .090, .093)
        out = face if paid else -face
        arrow = [(out * .052, 1.309), (out * .032, 1.321), (out * .032, 1.297)]
        stem = [(out * .032, 1.305), (out * .013, 1.305),
                (out * .013, 1.313), (out * .032, 1.313)]
        _mark(m, ink, cx, face, .094, arrow)
        _mark(m, ink, cx, face, .094, stem)
        m.sign("14" if paid else "15", (cx - face * out * .021, 1.309, face * .094),
               .045, .031, 0 if face < 0 else 180, "#263a3a")

    # The upper row shows time remaining in six-minute divisions. The rear
    # semaphore uses the same state and its high-contrast symbol reads from the road.
    for i in range(10):
        start = (19 + 14.6 * i) * pi / 180
        stop = start + 10 * pi / 180
        outer, inner = .062, (.051 if paid and i < 6 else .058)
        tick = [(r * cos(t), 1.394 + r * sin(t))
                for r, t in ((outer, start), (outer, stop), (inner, stop), (inner, start))]
        _mark(m, ink, cx, -1, .0886, tick)
    for u, value in zip((-.022, .010), "36" if paid else "00"):
        _digit(m, ink, cx, u, 1.378, value)
    m.sign("MIN", (cx - .043, 1.365, -.0887), .026, .009, color="#263a3a")
    _flag(m, cx, flag, ivory)


def _inlet(m, metal, ink, x, y, outer, mouth):
    """Rolled payment slot with an open, flared throat and a recessed black stop."""
    def rim(size, clip, depth):
        return [(u, v, -depth) for u, v in _clipped(x, y, *size, clip)]

    w, h = mouth
    back = rim(mouth, min(w, h) * .19, .088)
    slot = rim(mouth, min(w, h) * .19, .106)
    flare = rim((w + .008, h + .008), min(w, h) * .35, .113)
    lip = rim(outer, .006, .1115)
    seat = rim((outer[0] + .003, outer[1] + .003), .007, .087)
    for mat, first, second in ((ink, back, slot), (metal, slot, flare),
                               (metal, flare, lip), (metal, lip, seat)):
        _strip(m, mat, first, second)
    for i in range(1, len(back) - 1):
        m.tri(ink, back[0], back[i + 1], back[i])


def _hardware(m, paint, zinc, steel, ink, ivory):
    # The two intakes share a removable fascia but have independent throats.
    _cover(m, ink, _clipped(0, 1.105, .174, .149, .014), -1, .081, .087)
    _inlet(m, steel, ink, -.027, 1.106, (.095, .037), (.060, .006))
    _inlet(m, zinc, ink, .057, 1.108, (.035, .057), (.005, .029))
    m.sign("MESA", (0, 1.157, -.088), .071, .016, color="#f1e7cc")
    # Card stripe and coin edge are recessed under the metal lips.
    _mark(m, ivory, -.027, -1, .0876, _clipped(0, 1.060, .026, .016, .002))
    _mark(m, ink, -.027, -1, .0881, [(-.012, 1.0615), (.012, 1.0615),
                                       (.012, 1.0645), (-.012, 1.0645)])
    coin = [(.008 * cos(tau * i / 12), 1.060 + .008 * sin(tau * i / 12))
            for i in range(12)]
    _mark(m, ivory, .057, -1, .0876, coin)
    _mark(m, ink, .057, -1, .0881, [(-.001, 1.0555), (.001, 1.0555),
                                     (.001, 1.0645), (-.001, 1.0645)])

    # Gasketed rear cash door with two hinge knuckles and a keyed cam lock.
    _cover(m, ink, _clipped(0, 1.101, .165, .165, .019), 1, .081, .086)
    _cover(m, zinc, _clipped(0, 1.101, .157, .157, .017), 1, .086, .092)
    _cover(m, paint, _clipped(0, 1.101, .151, .151, .016), 1, .092, .095)
    for y in (1.063, 1.141):
        m.box(zinc, (-.070, y, .094), (.023, .030, .006))
        m.cyl(steel, (-.082, y, .092), .006, .038, 10)
    lock = [(.046 + .0145 * cos(i * tau / 16), 1.114 + .0145 * sin(i * tau / 16))
            for i in range(16)]
    _cover(m, steel, lock, 1, .095, .102)
    _mark(m, ink, 0, 1, .1025, _clipped(.046, 1.114, .0037, .015, .0011))
    for y in (1.052, 1.064):
        _cover(m, paint, _clipped(-.002, y, .064, .005, .002), 1, .095, .098)


def build(m):
    paint = m.mat("Mesa harbour enamel", "#4b756e", .44, .29)
    zinc = m.mat("Mesa dulled galvanising", "#88978e", .51, .65)
    steel = m.mat("Mesa worn nickel edges", "#b8c3b7", .34, .71)
    ink = m.mat("Mesa carbon seal", "#253736", .67, .08)
    ivory = m.mat("Mesa porcelain", "#efdfb9", .44, .10)
    lcd = m.mat("Mesa silver-green LCD", "#b7c5a6", .25, .16)
    green = m.mat("Mesa paid flag", "#4d947a", .35, .17)
    coral = m.mat("Mesa expired flag", "#c56d50", .36, .14)
    _shaft(m, paint, zinc, steel, ink)
    _vault(m, paint, zinc)
    for cx in (-POD_X, POD_X):
        _pod(m, cx, paint, steel, ink)
        _faces(m, cx, steel, ink, ivory, lcd, green, coral)
    _hardware(m, paint, zinc, steel, ink, ivory)
