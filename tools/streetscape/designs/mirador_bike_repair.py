"""Mirador cycle service stand, viewed and operated from the local -Z sidewalk."""

from math import cos, hypot, pi, radians, sin, tau

from architecture.geometry import cross, normalized, subtract


TITLE = "Стойка велоремонта Mirador"
CATEGORY = "Дорога и парковка"

MAST, PUMP, Z = .198, -.388, .052
BAY_LOW, BAY_HIGH, BAY_BACK = .635, 1.100, .012
ARMS = (MAST - .132, MAST + .132)
DOCK = PUMP + .105
GAUGE = (PUMP, .685, -.016)
GAUGE_AXIS = (0, .6, -.8)

# Section of the casting, including the two folds that shed water above the tool well.
MAST_ROWS = (
    (.020, .254, .205, .020), (.063, .254, .205, .020),
    (.084, .231, .194, .020), (.456, .231, .194, .020),
    (.536, .254, .209, .022), (BAY_LOW, .346, .240, .026),
    (BAY_HIGH, .346, .240, .026), (1.149, .375, .246, .027),
    (1.178, .410, .261, .029), (1.453, .410, .261, .029),
    (1.479, .385, .242, .029),
)

# Two independent rails support the top tube across X. Each rubber sleeve dips at
# the contact patch and turns up at the end so a frame cannot slide off the tips.
# Each station gives Z, Y, outer radius and the material of the next length.
CRADLE = (
    (-.092, 1.259, .019, "steel"), (-.170, 1.259, .019, "rubber"),
    (-.176, 1.259, .030, "rubber"), (-.192, 1.259, .030, "rubber"),
    (-.199, 1.259, .027, "rubber"), (-.231, 1.258, .027, "rubber"),
    (-.279, 1.244, .027, "rubber"), (-.314, 1.239, .027, "rubber"),
    (-.337, 1.239, .027, "rubber"), (-.362, 1.246, .027, "rubber"),
    (-.389, 1.261, .027, "rubber"), (-.411, 1.278, .030, "rubber"),
    (-.428, 1.286, .031, "rubber"), (-.442, 1.288, .028, "rubber"),
    (-.450, 1.288, .019, "rubber"),
)


def _bounds(x0, x1, y0, y1, z0, z1):
    return (((x0+x1)/2, (y0+y1)/2, (z0+z1)/2), (x1-x0, y1-y0, z1-z0), 0)


def _colliders():
    boxes = [((MAST, .010, Z), (.374, .020, .292), 0)]
    for (low, w0, d0, _), (high, w1, d1, _) in zip(MAST_ROWS, MAST_ROWS[1:]):
        w, d = max(w0, w1), max(d0, d1)
        if low != BAY_LOW:
            boxes.append(((MAST, (low+high)/2, Z), (w, high-low, d), 0))
            continue
        # A ray from the sidewalk can pass the mouth and reach the inset backplate.
        front = Z - d/2
        boxes.append(_bounds(MAST-w/2, MAST+w/2, low, high, BAY_BACK, Z+d/2))
        for x0, x1 in ((MAST-w/2, MAST-.130), (MAST+.130, MAST+w/2)):
            boxes.append(_bounds(x0, x1, low, high, front, BAY_BACK))
        for y0, y1 in ((low, .660), (1.075, high)):
            boxes.append(_bounds(MAST-.130, MAST+.130, y0, y1, front, BAY_BACK))
    for x in ARMS:
        boxes.append(_bounds(x-.045, x+.045, 1.214, 1.304, -.114, -.078))
        for start, end in ((0, 1), (1, 5), (5, 10), (10, 14)):
            rows = CRADLE[start:end+1]
            r = max(p[2] for p in rows)
            boxes.append(_bounds(x-r, x+r, min(y-r0 for _, y, r0, _ in rows),
                                 max(y+r0 for _, y, r0, _ in rows), rows[-1][0], rows[0][0]))

    boxes.extend([
        ((PUMP, .015, Z), (.348, .030, .184), 0),
        ((PUMP, .086, Z), (.121, .112, .121), 0),
        ((PUMP, .389, Z), (.088, .494, .088), 0),
        ((PUMP, .649, Z), (.110, .058, .110), 0),
        ((PUMP, .782, Z), (.031, .208, .031), 0),
        ((PUMP, .907, Z), (.322, .045, .045), 0),
        _bounds(PUMP-.066, PUMP+.066, .641, .759, -.086, .022),
        _bounds(PUMP+.025, DOCK+.041, .630, .702, -.029, .067),
        _bounds(DOCK-.025, DOCK+.025, .550, .699, -.105, -.021),
    ])
    return boxes


COLLIDERS = _colliders()


def _clipped(x, y, width, height, clip):
    a, b = width/2, height/2
    return [(x+u, y+v) for u, v in (
        (-a+clip, -b), (a-clip, -b), (a, -b+clip), (a, b-clip),
        (a-clip, b), (-a+clip, b), (-a, b-clip), (-a, -b+clip))]


def _turned(m, origin, axis, section, sides=14):
    """Revolve one section, including annular shoulders, bores and end faces."""
    axis = normalized(axis)
    across = normalized(cross((0, 1, 0) if abs(axis[1]) < .9 else (0, 0, 1), axis))
    up = cross(axis, across)
    radial = [tuple(a*cos(tau*i/sides) + b*sin(tau*i/sides) for a, b in zip(across, up))
              for i in range(sides)]
    rings = [[tuple(p + h*d + r*n for p, d, n in zip(origin, axis, normal))
              for normal in radial] for h, r, _ in section]
    for j, ((h0, r0, mat), (h1, r1, _)) in enumerate(zip(section, section[1:])):
        a, b = rings[j:j+2]
        normals = [normalized(tuple((h1-h0)*n - (r1-r0)*d for n, d in zip(normal, axis)))
                   for normal in radial]
        for i in range(sides):
            k = (i+1) % sides
            if r0 == 0:
                m.tri(mat, a[i], b[k], b[i])
            elif r1 == 0:
                m.tri(mat, a[i], a[k], b[i])
            elif sides <= 6:
                m.quad(mat, a[i], a[k], b[k], b[i])
            else:
                m._face(mat, (a[i], a[k], b[k], b[i]),
                        normals=(normals[i], normals[k], normals[k], normals[i]))


def _tube(m, sections, sides):
    """Carry the cross-section through bends in the sleeves, hose and tethers."""
    directions = [normalized(subtract(b[0], a[0])) for a, b in zip(sections, sections[1:])]
    rings = []
    across = (0, 0, 1) if abs(directions[0][2]) < .85 else (1, 0, 0)
    for i, (point, radius, _) in enumerate(sections):
        tangent = normalized(tuple(a+b for a, b in zip(directions[max(i-1, 0)],
                                                         directions[min(i, len(directions)-1)])))
        up = normalized(cross(tangent, across))
        across = cross(up, tangent)
        normals = [tuple(a*cos(tau*j/sides) + b*sin(tau*j/sides) for a, b in zip(across, up))
                   for j in range(sides)]
        ring = [tuple(p+radius*n for p, n in zip(point, normal)) for normal in normals]
        rings.append((ring, normals))
    for i, ((a, na), (b, nb)) in enumerate(zip(rings, rings[1:])):
        for j in range(sides):
            k = (j+1) % sides
            m._face(sections[i][2], (a[j], a[k], b[k], b[j]), normals=(na[j], na[k], nb[k], nb[j]))
    m._face(sections[0][2], rings[0][0][::-1])
    m._face(sections[-1][2], rings[-1][0])


def _mast(m, coral, well, steel, rubber):
    m.prism(steel, _clipped(MAST, Z, .374, .292, .030), 0, .016)
    m.prism(well, _clipped(MAST, Z, .364, .282, .027), .016, .020)
    for x in (MAST-.152, MAST+.152):
        for z in (Z-.109, Z+.109):
            m.cyl(steel, (x, .024, z), .014, .008, 6)

    rings = [[(u, y, v) for u, v in _clipped(MAST, Z, w, d, cut)]
             for y, w, d, cut in MAST_ROWS]
    for i, (a, b) in enumerate(zip(rings, rings[1:])):
        for j in range(8):
            if j == 0 and MAST_ROWS[i][0] == BAY_LOW:
                continue
            k = (j+1) % 8
            m.quad(coral, a[j], b[j], b[k], a[k])
    m._face(coral, rings[-1][::-1])

    # The front sheet turns into a recessed well. Its sloped lower return drains forward.
    def frame(width, low, high, z):
        return [(MAST+x, y, z) for x, y in ((-width/2, low), (-width/2, high),
                                              (width/2, high), (width/2, low))]

    outside = frame(.294, BAY_LOW, BAY_HIGH, -.068)
    mouth = frame(.260, .660, 1.075, -.068)
    bevel = frame(.252, .667, 1.069, -.062)
    back = frame(.237, .681, 1.059, BAY_BACK)
    for mat, first, second in ((coral, outside, mouth), (steel, mouth, bevel), (well, bevel, back)):
        for j in range(4):
            k = (j+1) % 4
            m.quad(mat, first[j], first[k], second[k], second[j])
    m._face(well, back)
    m.sign("MIRADOR", (MAST, 1.399, -.0793), .273, .048, color="#f6e8ca")

    # Rear service access for the retractors.
    m.profile(rubber, _clipped(MAST, .865, .264, .369, .022), .171, .175)
    m.profile(coral, _clipped(MAST, .865, .253, .359, .019), .175, .181)
    for y in (.747, .986):
        m.cyl(steel, (MAST-.127, y, .180), .006, .032, 10)
    _turned(m, (MAST+.091, .877, .181), (0, 0, 1),
            ((0, .012, steel), (.004, .011, steel), (.004, 0, steel)), 10)
    m.box(well, (MAST+.091, .877, .1854), (.0025, .012, .001))


def _bike_mark(m, mat, side):
    # Screen-printed wheels and frame face both approaches along the sidewalk.
    def point(u, v):
        return (MAST+side*.2057, 1.313+v, Z-side*u)

    for hub in (-.053, .053):
        for i in range(16):
            a, b = tau*i/16, tau*(i+1)/16
            m.quad(mat, point(hub+.031*cos(a), .031*sin(a)), point(hub+.031*cos(b), .031*sin(b)),
                   point(hub+.024*cos(b), .024*sin(b)), point(hub+.024*cos(a), .024*sin(a)))
    crank, seat, fork = (-.005, .006), (-.025, .042), (.037, .042)
    for (u,y), (v,h) in (((-.053, 0), crank), (crank, seat), (seat, (-.053, 0)),
                          (seat, fork), (fork, crank), ((.053, 0), (.033, .058)),
                          ((.033, .058), (.048, .058)), ((-.037, .047), (-.017, .047))):
        length = hypot(v-u, h-y)
        dx, dy = -.0032*(h-y)/length, .0032*(v-u)/length
        m.quad(mat, point(u-dx, y-dy), point(v-dx, h-dy), point(v+dx, h+dy), point(u+dx, y+dy))


def _spanner(m, x, eye_y, scale, lean, steel):
    """A forged combination spanner with an open jaw and a pierced six-point ring."""
    c, s = cos(lean), sin(lean)

    def place(u, v):
        return x+scale*(u*c-v*s), eye_y+scale*(u*s+v*c)

    # The handle joins the ring at its outer shoulder, clear of the actual hole.
    outline = [(-.008, -.013), (-.0068, -.035), (-.0060, -.143), (-.009, -.157),
               (-.017, -.167), (-.020, -.180), (-.017, -.193), (-.011, -.199),
               (-.008, -.197), (-.010, -.183), (-.003, -.176), (.008, -.180),
               (.012, -.194), (.016, -.193), (.020, -.182), (.018, -.168),
               (.010, -.157), (.007, -.145), (.007, -.031), (.009, -.013)]
    m.profile(steel, [place(u, v) for u, v in outline], -.039, -.032)
    outer, inner = [], []
    for i in range(12):
        t = i*tau/12
        outer.append(place(.0187*cos(t), .0187*sin(t)))
        r = .0104 if i % 2 == 0 else .0104*cos(pi/6)
        inner.append(place(r*cos(t), r*sin(t)))
    for i in range(12):
        j = (i+1) % 12
        a, b, d, e = outer[i], outer[j], inner[i], inner[j]
        front, back = -.040, -.031
        m.quad(steel, (*a, front), (*d, front), (*e, front), (*b, front))
        m.quad(steel, (*a, back), (*b, back), (*e, back), (*d, back))
        m.quad(steel, (*a, front), (*b, front), (*b, back), (*a, back))
        m.quad(steel, (*e, front), (*d, front), (*d, back), (*e, back))


def _tools(m, steel, well, rubber):
    for x, y, scale, lean in ((MAST-.073, .946, 1.10, -.058), (MAST+.002, .925, .88, .065)):
        _spanner(m, x, y, scale, lean, steel)
        # The retractor cable ends in a swaged loop through the ring.
        _turned(m, (x-.012, 1.067, -.023), (0, -1, 0),
                ((0, .012, well), (.010, .012, steel), (.014, .007, steel)), 10)
        path = [(x-.012, 1.054, -.023), (x-.012, 1.012, -.024), (x-.009, y+.044, -.026),
                (x-.004, y+.026, -.028), (x-.002, y+.012, -.023), (x-.001, y+.003, -.032),
                (x, y+.004, -.043), (x+.003, y+.011, -.049), (x+.003, y+.026, -.046),
                (x-.004, y+.035, -.028)]
        _tube(m, [(p, .0026, steel) for p in path], 6)
        m.cyl(steel, (x-.005, y+.035, -.028), .0045, .014, 8)

    x = MAST+.079
    # The third station holds a ball-end hex key in a rubber keeper.
    m.box(rubber, (x, .902, -.006), (.032, .027, .036))
    key = [(x, .765, -.028), (x, .909, -.028), (x+.001, .918, -.028),
           (x+.006, .924, -.028), (x+.014, .927, -.028), (x+.042, .927, -.028)]
    _tube(m, [(p, .0043, steel) for p in key], 6)
    m.cyl(rubber, (x, .865, -.028), .009, .063, 10)
    _turned(m, (x, 1.067, -.022), (0, -1, 0),
            ((0, .011, well), (.011, .010, steel), (.014, .006, steel)), 10)
    cord = [(x, 1.054, -.022), (x+.002, 1.010, -.023),
            (x+.010, .969, -.027), (x+.020, .931, -.028)]
    _tube(m, [(p, .0025, steel) for p in cord], 6)
    m.box(steel, (x+.020, .928, -.028), (.009, .012, .011))


def _gauge(m, sea, steel, rubber, ivory, coral):
    # The pressure gauge tilts toward a standing rider. Its rolled lip protects the dial.
    _turned(m, GAUGE, GAUGE_AXIS, (
        (-.043, .020, sea), (-.018, .021, sea), (-.011, .044, sea),
        (.001, .059, sea), (.017, .066, rubber), (.032, .066, steel),
        (.038, .064, steel), (.039, .058, steel), (.035, .055, ivory), (.035, 0, ivory)), 28)

    def face(u, v, h):
        return (GAUGE[0]-u, GAUGE[1]+.8*v+.6*h, GAUGE[2]+.6*v-.8*h)

    for i in range(17):
        a = radians(220 - 260*i/16)
        radius = .035 if i % 2 == 0 else .041
        width = .0018 if i % 2 == 0 else .0009
        c, s = cos(a), sin(a)
        m.quad(rubber, *(face(r*c-t*s, r*s+t*c, .0355)
                         for r, t in ((radius, -width), (.048, -width), (.048, width), (radius, width))))
    # The open chuck leaves the gauge reading zero. A brass counterweight balances the pointer.
    a = radians(220)
    c, s = cos(a), sin(a)
    m._face(coral, [face(r*c-t*s, r*s+t*c, .036)
                    for r, t in ((-.013, -.004), (.030, -.0023), (.042, 0),
                                 (.030, .0023), (-.013, .004))])
    _turned(m, GAUGE, GAUGE_AXIS, ((.036, .0057, steel), (.039, .0053, steel), (.039, 0, steel)), 12)


def _pump(m, sea, coral, steel, rubber, ivory):
    p = PUMP
    m.prism(sea, _clipped(p, Z, .348, .184, .033), 0, .025)
    m.prism(steel, _clipped(p, Z, .341, .177, .031), .025, .030)
    for side in (-1, 1):
        pad_x = p+side*.112
        m.prism(rubber, _clipped(pad_x, Z, .075, .132, .012), .030, .035)
        for z in (Z-.039, Z, Z+.039):
            m.box(rubber, (pad_x, .036, z), (.063, .003, .008))
        m.cyl(steel, (p+side*.154, .033, Z), .0096, .006, 6)
    _turned(m, (p, 0, Z), (0, 1, 0), (
        (.029, .058, sea), (.061, .061, sea), (.094, .061, sea), (.134, .048, sea),
        (.141, .044, sea), (.578, .044, ivory), (.588, .044, sea), (.618, .044, sea),
        (.624, .054, sea), (.659, .055, sea), (.670, .047, steel),
        (.674, .035, rubber), (.674, .022, rubber), (.679, .021, rubber),
        (.679, .0155, steel), (.886, .0155, steel)), 20)
    m.cyl(sea, (p, .887, Z), .026, .035, 14, .024)
    # The replaceable palm grips have raised end flanges and an exposed metal bridge.
    _turned(m, (p, .907, Z), (1, 0, 0), (
        (-.161, 0, rubber), (-.161, .016, rubber), (-.156, .0225, rubber),
        (-.141, .0225, rubber), (-.136, .020, rubber), (-.070, .020, rubber),
        (-.063, .022, rubber), (-.056, .020, steel), (-.055, .013, steel),
        (.055, .013, steel), (.056, .020, rubber), (.063, .022, rubber),
        (.070, .020, rubber), (.136, .020, rubber), (.141, .0225, rubber),
        (.156, .0225, rubber), (.161, .016, rubber), (.161, 0, rubber)), 14)
    _gauge(m, sea, steel, rubber, ivory, coral)

    # A fork on the pump casting carries the chuck by the nose. The parked chuck's
    # lever and grip remain in front of the annular socket, within reach of the rider.
    m.beam(sea, (p+.029, .643, Z), (DOCK, .660, .037), .045, .043)
    _turned(m, (DOCK, .660, .036), (0, 0, -1), (
        (0, .031, sea), (.025, .034, sea), (.052, .041, coral),
        (.059, .041, coral), (.064, .036, coral), (.064, .024, rubber),
        (.058, .022, rubber), (.036, .021, rubber), (.036, 0, rubber)), 16)
    _turned(m, (DOCK, .660, -.082), (0, 0, 1), (
        (-.010, 0, sea), (-.010, .016, sea), (-.003, .024, sea), (.016, .024, sea),
        (.024, .021, steel), (.029, .020, rubber), (.031, .017, rubber), (.066, .017, rubber)), 14)
    boot = [((DOCK, .547, -.092), .012, rubber), ((DOCK, .564, -.094), .015, rubber),
            ((DOCK, .583, -.094), .016, sea), ((DOCK, .618, -.086), .019, sea),
            ((DOCK, .642, -.080), .020, sea), ((DOCK, .661, -.072), .018, sea)]
    _tube(m, boot, 12)
    m.beam(coral, (DOCK, .681, -.067), (DOCK, .690, -.101), .012, .010)

    _turned(m, (p-.045, .638, Z), (-1, -.12, 0), (
        (0, .016, steel), (.022, .017, steel), (.028, .014, rubber),
        (.043, .011, rubber), (.043, .0083, rubber)), 8)
    # One continuous hose runs from the manifold, down around the foot and back to the chuck.
    path = [(p-.087, .633, Z)]
    for a, b, end, steps in (
        ((p-.158, .624, Z), (p-.177, .548, .037), (p-.178, .418, .021), 6),
        ((p-.180, .206, -.002), (p-.156, .111, -.045), (p-.071, .110, -.069), 8),
        ((p+.013, .109, -.092), (p+.079, .158, -.103), (p+.092, .292, -.101), 7),
        ((p+.101, .385, -.100), (DOCK, .493, -.090), (DOCK, .550, -.092), 5),
    ):
        start = path[-1]
        for step in range(1, steps+1):
            t = step/steps
            path.append(tuple((1-t)**3*u + 3*t*(1-t)**2*v + 3*t*t*(1-t)*w + t**3*q
                              for u, v, w, q in zip(start, a, b, end)))
    _tube(m, [(point, .0083, rubber) for point in path], 9)


def build(m):
    coral = m.mat("Mirador persimmon enamel", "#c75d41", .44, .23)
    sea = m.mat("Mirador Pacific green casting", "#437f76", .39, .32)
    well = m.mat("Mirador petrol powder coat", "#294747", .52, .21)
    steel = m.mat("Mirador satin stainless", "#bdc8c0", .36, .72)
    rubber = m.mat("Mirador graphite elastomer", "#323e3d", .76, .02)
    ivory = m.mat("Mirador ivory dial and graphics", "#efe4c6", .48, .09)
    _mast(m, coral, well, steel, rubber)
    for side in (-1, 1):
        _bike_mark(m, ivory, side)
    for x in ARMS:
        _turned(m, (x, 1.259, -.078), (0, 0, -1), (
            (0, .045, steel), (.007, .045, steel), (.013, .037, coral),
            (.029, .030, coral), (.035, .027, steel), (.037, .019, steel)), 16)
        _tube(m, [((x, y, z), r, steel if mat == "steel" else rubber)
                  for z, y, r, mat in CRADLE], 14)
    _tools(m, steel, well, rubber)
    _pump(m, sea, coral, steel, rubber, ivory)
