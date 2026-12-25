"""Bayglass sidewalk flower cart. The stepped display faces local -Z."""

from math import cos, pi, sin, tau
from random import Random

from architecture.geometry import cross, normalized, subtract


TITLE = "Стойка с букетами Bayglass"
CATEGORY = "Уличная торговля"

SHELVES = ((.464, -.229, .312), (.827, .154, .324))

# The chassis, shelf trays, rear planking and slate block the sidewalk route.
# Pail handles, paper and foliage can brush past the visitor.
COLLIDERS = [
    ((0, .200, -.002), (1.630, .064, .750), 0),
    ((0, .431, -.231), (1.590, .064, .338), 0),
    ((0, .794, .155), (1.590, .064, .347), 0),
    ((0, .526, .329), (1.526, .590, .056), 0),
    ((-.344, .363, -.410), (.345, .158, .031), 0),
]


def _offset(point, direction, distance):
    return tuple(p + d * distance for p, d in zip(point, direction))


def _beveled_box(m, mat, center, size, bevel):
    x, y, z = center
    w, h, d = (v / 2 for v in size)
    rings = []
    for level, inset in ((-h, bevel), (-h + bevel, 0), (h - bevel, 0), (h, bevel)):
        a, b = w - inset, d - inset
        c = bevel * .50
        plan = ((a, -b+c), (a, b-c), (a-c, b), (-a+c, b),
                (-a, b-c), (-a, -b+c), (-a+c, -b), (a-c, -b))
        rings.append([(x + u, y + level, z + v) for u, v in plan])
    for low, high in zip(rings, rings[1:]):
        for i in range(len(low)):
            m.quad(mat, low[i-1], high[i-1], high[i], low[i])
    for i in range(1, 7):
        m.tri(mat, rings[0][0], rings[0][i], rings[0][i+1])
        m.tri(mat, rings[-1][0], rings[-1][i+1], rings[-1][i])


def _lathe(m, center, axis, right, steps, profile):
    """Make a radial section, including returned lips and inward-facing walls."""
    across = cross(right, axis)
    radial = [tuple(u*cos(i*tau/steps) + v*sin(i*tau/steps) for u, v in zip(right, across))
              for i in range(steps)]
    rings = [[_offset(_offset(center, axis, h), direction, r) for direction in radial]
             for h, r, _ in profile]
    for (low, r0, _), (high, r1, mat), a, b in zip(profile, profile[1:], rings, rings[1:]):
        normals = [normalized(tuple(n*(high-low) + t*(r0-r1) for n, t in zip(direction, axis)))
                   for direction in radial]
        for j in range(steps):
            i = j-1
            if not r0:
                m.tri(mat, a[i], b[i], b[j])
            elif not r1:
                m.tri(mat, a[i], b[i], a[j])
            else:
                m._face(mat, (a[i], b[i], b[j], a[j]),
                        normals=(normals[i], normals[i], normals[j], normals[j]))


def _pipe(m, mat, points, radius, reference, steps=6):
    previous = None
    for i, point in enumerate(points):
        along = normalized(subtract(points[min(i+1, len(points)-1)], points[max(0, i-1)]))
        right = normalized(cross(along, reference))
        across = cross(right, along)
        normals = [tuple(u*cos(j*tau/steps) + v*sin(j*tau/steps) for u, v in zip(right, across))
                   for j in range(steps)]
        ring = [_offset(point, direction, radius) for direction in normals]
        if previous is not None:
            old, old_normals = previous
            for j in range(steps):
                m._face(mat, (old[j-1], ring[j-1], ring[j], old[j]),
                        normals=(old_normals[j-1], normals[j-1], normals[j], old_normals[j]))
        previous = ring, normals


def _caster(m, enamel, metal, rubber, x, z, turn, brake):
    y = .063
    axis = (cos(turn), 0, sin(turn))
    _lathe(m, (x, y, z), axis, (0, 1, 0), 16, (
        (-.027, 0, metal), (-.027, .025, metal), (-.023, .034, metal),
        (-.021, .051, rubber), (-.014, .063, rubber), (.014, .063, rubber),
        (.021, .051, rubber), (.023, .034, rubber), (.027, .025, metal), (.027, 0, metal),
    ))
    m.cyl(metal, (x, .145, z), .039, .030, 12)
    m.box(enamel, (x, .170, z), (.108, .024, .100))
    for side in (-1, 1):
        start = _offset((x, .133, z), axis, side*.028)
        end = _offset((x, y, z), axis, side*.035)
        m.beam(metal, start, end, .016, .043)
    if brake:
        m.box(enamel, (x, .139, z-.041), (.062, .016, .062))
        m.box(rubber, (x, .150, z-.060), (.045, .007, .019))


def _cart(m, c):
    paint, wood, zinc, slate = (c[key] for key in ("enamel", "wood", "zinc", "slate"))
    for x in (-.731, .731):
        _caster(m, paint, zinc, slate, x, -.294, .16 + .31*x, True)
        _caster(m, paint, zinc, slate, x, .281, .11 - .39*x, False)
    for z in (-.353, .324):
        _beveled_box(m, paint, (0, .201, z), (1.650, .059, .060), .005)
    for x in (-.792, .792):
        m.box(paint, (x, .201, -.013), (.056, .059, .679))
        m.box(paint, (x, .331, -.345), (.045, .282, .048))
        m.box(paint, (x, .518, .313), (.048, .675, .052))
        m.beam(paint, (x, .454, -.269), (x, .823, .115), .042, .046)
        m.beam(paint, (x, .224, .140), (x, .445, -.273), .033)
        for y, z, depth in SHELVES:
            _beveled_box(m, paint, (x, y-.030, z), (.061, .080, depth+.025), .006)
            outer_x = x + (.029 if x > 0 else -.029)
            m.beam(zinc, (outer_x, y-.037, z-.072), (outer_x, y-.037, z+.072), .009)

    for z in (-.282, -.175, -.068, .039, .146, .253):
        m.box(wood, (0, .221, z), (1.531, .024, .102))
    for y, z, depth in SHELVES:
        for seam in (-.375, -.125, .125, .375):
            _beveled_box(m, wood, (0, y-.012, z + seam*depth),
                         (1.530, .024, depth*.25-.005), .003)
        for edge in (-1, 1):
            _beveled_box(m, paint, (0, y-.026, z+edge*depth*.49),
                         (1.610, .060, .036), .004)

    # Rear slats keep the vases out of the street when the cart is rolled indoors.
    for y in (.318, .422, .526, .630, .734):
        _beveled_box(m, wood, (0, y, .331), (1.545, .093, .032), .004)
    for side in (-1, 1):
        m.beam(paint, (side*.712, .246, .355), (side*.237, .780, .355), .029)
        for y in (.318, .734):
            m.box(zinc, (side*.730, y, .350), (.015, .015, .009))
        m.box(zinc, (side*.292, .837, .351), (.077, .035, .064))
    _pipe(m, zinc, [(-.292,.841,.364), (-.292,.884,.397), (-.263,.896,.404),
                   (.263,.896,.404), (.292,.884,.397), (.292,.841,.364)], .012, (0, 1, 0), 8)
    _lathe(m, (0, .896, .404), (1, 0, 0), (0, 1, 0), 12, (
        (-.207, 0, wood), (-.207, .015, wood), (-.189, .021, wood),
        (.189, .021, wood), (.207, .015, wood), (.207, 0, wood),
    ))

    # The slate hangs below the front tray on two clips.
    x, y, z = -.344, .363, -.410
    for dx in (-.127, .127):
        m.box(zinc, (x+dx, .433, -.401), (.021, .053, .024))
    _beveled_box(m, wood, (x, y, z), (.345, .158, .025), .005)
    _beveled_box(m, slate, (x, y, z-.014), (.319, .132, .010), .002)
    m.sign("BAYGLASS", (x, y+.018, z-.0191), .253, .045, color="#f2ead4")
    m.beam(c["cream"], (x-.054, y-.033, z-.0195), (x+.057, y-.033, z-.0195), .0025, .001)
    for side in (-1, 1):
        m.tri(c["cream"], (x+side*.021,y-.032,z-.0196), (x+side*.046,y-.019,z-.0196),
              (x+side*.029,y-.019,z-.0196))


def _pail(m, c, x, y, z, radius, height, swing):
    zinc, slate = c["zinc"], c["slate"]
    _lathe(m, (x, y, z), (0, 1, 0), (1, 0, 0), 12, (
        (0, 0, zinc), (0, radius*.72, zinc), (.016, radius*.762, zinc),
        (height-.030, radius*.957, zinc), (height-.024, radius*1.011, zinc),
        (height-.009, radius*1.016, zinc), (height, radius*.993, zinc),
        (height, radius*.935, zinc),
        (height-.098, radius*.822, zinc), (height-.098, 0, slate),
    ))
    for side in (-1, 1):
        m.box(zinc, (x+side*radius, y+height-.039, z), (.015, .035, .025))
    points = [(x+radius*1.05*cos(i*pi/8), y+height-.035+swing*sin(i*pi/8),
               z-.088*sin(i*pi/8)) for i in range(9)]
    _pipe(m, zinc, points, .0034, (0, .088, swing), 5)
    return x, y+height, z


def _sleeve(m, kraft, band, mouth, turn):
    x, y, z = mouth
    rings = []
    for r, lift, ripple in ((.034, -.083, 0), (.057, .025, .09), (.097, .121, .18)):
        ring = []
        for i in range(11):
            theta = turn + i*tau/11
            crease = 1 + ripple*cos(2.4*i)
            flap = (1 + cos(theta+.57))**4 / 16
            ring.append((x + r*crease*cos(theta), y + lift + .38*lift*flap,
                         z + r*crease*sin(theta) - lift*.16))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for i in range(len(a)):
            m.quad(kraft, a[i-1], b[i-1], b[i], a[i])
    m.beam(band, (x-.018, y+.018, z-.049), (x+.017, y+.029, z-.061), .006, .009)


def _leaf(m, top, shade, base, angle, reach, rise, width, arch):
    x, y, z = base
    dx, dz = cos(angle), sin(angle)
    bands = (top, shade, shade, shade)
    rings = []
    stations = ((.34, .91), (.72, .76)) if width < .022 else ((.24, .65), (.52, 1), (.78, .68))
    for t, swell in stations:
        width_at = width*swell
        u, v = -dz*width_at, dx*width_at
        px, py, pz = x+dx*reach*t, y+rise*t+arch*sin(pi*t), z+dz*reach*t
        rings.append(((px-u, py, pz-v), (px, py+.28*width_at, pz),
                      (px+u, py-.14*width_at, pz+v), (px, py-.24*width_at, pz)))
    tip = (x+dx*reach, y+rise, z+dz*reach)
    for i, mat in enumerate(bands):
        j = (i+1) % 4
        m.tri(mat, base, rings[0][j], rings[0][i])
        for a, b in zip(rings, rings[1:]):
            m.quad(mat, a[i], a[j], b[j], b[i])
        m.tri(mat, rings[-1][i], rings[-1][j], tip)


def _cup(m, mat, center, up, radius, height, width, count, turn, rng):
    across = normalized(cross(up, (0, 0, 1)))
    other = cross(across, up)
    for i in range(count):
        angle = turn + (i+rng.uniform(-.13, .13))*tau/count
        radial = tuple(u*cos(angle)+v*sin(angle) for u, v in zip(across, other))
        tangent = cross(radial, up)
        reach = radius*rng.uniform(.89, 1.10)
        lift = height*rng.uniform(.86, 1.12)
        skew = rng.uniform(-.13, .13)
        base = _offset(center, radial, .13*reach)
        rings = []
        for run, rise, swell in ((.49, .19, .79), (.825, .69, 1), (1, 1, .77)):
            ring = []
            for side in (-1, 0, 1):
                p = _offset(center, radial, reach*(run-.08*abs(side)*run))
                p = _offset(p, tangent, width*swell*(side+skew))
                ring.append(_offset(p, up, lift*rise + .19*width*swell*abs(side)))
            rings.append(ring)
        for j in range(2):
            m.tri(mat, base, rings[0][j+1], rings[0][j])
            for a, b in zip(rings, rings[1:]):
                m.quad(mat, a[j], a[j+1], b[j+1], b[j])


def _bloom(m, c, head, angle, kind, size, rng):
    x, y, z = head
    up = normalized((.33*cos(angle), 1, -.29 + .20*sin(angle)))
    color = c[kind]
    # The compact base keeps each flower a solid colour patch at middle distance.
    m.cyl(color, (x, y+.017, z), .43*size, .041, 8, top_radius=.59*size)
    if kind == "gold":
        _cup(m, color, head, up, size, size*.64, size*.50, 4, angle, rng)
        m.cyl(c["cream"], (x, y+.026, z), size*.20, .012, 7, top_radius=size*.25)
    else:
        for reach, rise, width, count, shift in ((1, .52, .43, 7, 0), (.76, .71, .35, 6, .39),
                                               (.47, .83, .25, 4, .71)):
            _cup(m, color, head, up, size*reach, size*rise, size*width, count, angle+shift, rng)


def _floret(m, mat, x, y, z, size):
    tips = [(x+size*cos(i*pi/2), y, z+size*sin(i*pi/2)) for i in range(4)]
    for i in range(len(tips)):
        m.tri(mat, (x, y+size*.87, z), tips[i], tips[i-1])
        m.tri(mat, (x, y-size*.80, z), tips[i-1], tips[i])


def _lilac(m, c, start, bend, top, phase, rng):
    m.beam(c["dark"], start, bend, .0055)
    m.beam(c["leaf"], bend, top, .0045)
    x, y, z = top
    for tier, size in enumerate((.015, .015, .013, .010, .007)):
        for j in range(4 if tier < 4 else 3):
            a = phase + tier*1.64 + j*pi/2
            _floret(m, c["violet"], x + size*.82*cos(a) - .007*(4-tier),
                    y-.025*(4-tier) + rng.uniform(-.003, .003), z+size*.82*sin(a),
                    size*rng.uniform(.90, 1.10))


def _bird(m, c, head, direction, size):
    x, y, z = head
    # A horizontal boat-shaped spathe supports the pointed orange crest.
    _leaf(m, c["leaf"], c["dark"], (x-.047*cos(direction), y-.013, z-.047*sin(direction)),
          direction, size*1.18, size*.19, size*.14, size*.08)
    for i in range(5):
        step = .13 + .17*i
        a = (x + .082*step*cos(direction), y+.012+.014*i, z + .082*step*sin(direction))
        _leaf(m, c["gold"], c["gold"], a, direction-.40+.24*i, size*(.22+.08*i),
              size*(.91-.081*i), size*(.079-.007*i), size*.064)
    _leaf(m, c["violet"], c["violet"], (x, y+.024, z), direction-.28,
          size*.82, size*.20, size*.071, size*.027)


def _arrange(m, c, mouth, kind, phase, rng):
    x, y, z = mouth
    greens = c["leaf"], c["dark"]
    for i in range(6):
        angle = phase+i*2.39
        start = (x+.035*cos(angle), y+.038+rng.uniform(-.025,.060), z+.032*sin(angle))
        if kind == "bird":
            reach, rise, width = (.128, .326-.027*i, .036)
        else:
            reach, rise, width = (.105+.018*sin(2*i+phase), .132-.011*(i % 3), .018)
        _leaf(m, *greens, start, angle, reach, rise, width, .044)

    if kind == "bird":
        stems = ((-.143, .226, -.014, 3.04), (-.039, .330, .003, .22),
                 (.072, .256, -.040, .09), (.127, .282, .027, 2.92))
        for i, (dx, lift, dz, direction) in enumerate(stems):
            base = (x+.018*(i-1.5), y-.061, z+.016*sin(i))
            head = (x+dx, y+lift, z+dz)
            m.beam(c["dark"], base, head, .012)
            _bird(m, c, head, direction, .142+.007*(i % 3))
        return

    for i in range(6 if kind in ("gold", "violet") else 5):
        angle = phase+i*2.399
        reach = (.018, .059, .106, .090, .111, .078)[i]
        dip = (0, .086, .071, .123, .044, .105)[i]
        height = (.401 if kind == "violet" else .329)-dip+rng.uniform(-.018, .018)
        base = (x+.026*cos(angle), y-.068, z+.023*sin(angle))
        top = (x+reach*cos(angle), y+height, z+.79*reach*sin(angle))
        bend = ((base[0]+top[0])*.48 + x*.04, y+height*.48, (base[2]+top[2])*.5)
        if kind == "violet":
            _lilac(m, c, base, bend, top, angle, rng)
        else:
            m.beam(c["dark"], base, bend, .0065)
            m.beam(c["leaf"], bend, top, .0055)
            size = (.054 if kind == "gold" else .066)*rng.uniform(.78, 1.09)
            _bloom(m, c, top, angle, kind, size, rng)
        _leaf(m, *greens, bend, angle-.24, .072+.008*(i % 3), .084, .013, .029)


def build(m):
    palette = {
        "enamel": m.mat("Bayglass turquoise powder coat", "#318c83", .47, .20),
        "wood": m.mat("Bayglass oiled cypress slats", "#c4915c", .68, finish="cypress"),
        "slate": m.mat("Bayglass chalk slate and rubber", "#2d3634", .84),
        "zinc": m.mat("Bayglass spun galvanised steel", "#b3c2c0", .40, .65),
        "kraft": m.mat("Bayglass pleated brown paper", "#d2a770", .87, double_sided=True),
        "dark": m.mat("Bayglass deep leaf green", "#315c3d", .74),
        "leaf": m.mat("Bayglass laurel green", "#70904a", .61),
        "coral": m.mat("Bayglass coral peonies", "#e45779", .58, double_sided=True),
        "cream": m.mat("Bayglass shell-pink petals", "#ffd1bb", .59, double_sided=True),
        "gold": m.mat("Bayglass California poppy orange", "#f6a21e", .52, double_sided=True),
        "violet": m.mat("Bayglass violet florets and bracts", "#9b76c9", .63),
    }
    _cart(m, palette)
    rng = Random(54071)
    rows = (
        ((-.558, .115, .208, "coral", .42, False), (-.195, .108, .201, "gold", 2.12, False),
         (.170, .113, .223, "cream", 3.40, True), (.537, .110, .212, "violet", 1.73, False)),
        ((-.522, .124, .229, "violet", 1.23, False), (.016, .126, .225, "bird", 2.40, False),
         (.521, .122, .222, "coral", 4.65, True)),
    )
    for (y, z, _), row in zip(SHELVES, rows):
        for i, (x, radius, h, kind, phase, wrap) in enumerate(row):
            mouth = _pail(m, palette, x, y, z, radius, h, .065 if i == 1 else -.089)
            if wrap:
                _sleeve(m, palette["kraft"], palette["dark"], mouth, phase)
            _arrange(m, palette, mouth, kind, phase, rng)

    # Ready-cut wrapping sheets are weighted under a spare slate offcut.
    for i in range(4):
        m.box(palette["kraft"], (.413+i*.008, .238+i*.003, .119-i*.006),
              (.306, .003, .236), yaw=-6+i*2)
    m.box(palette["slate"], (.481, .257, .085), (.113, .017, .077), yaw=11)
