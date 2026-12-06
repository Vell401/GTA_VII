"""Curbside AC charger with a gasketed pedestal, cable saddle and docked plug."""

from math import cos, hypot, pi, sin, tau


TITLE = "Зарядная колонка Seabright"
CATEGORY = "Дорога и парковка"

X, Z = -.077, .022
COLLIDERS = [
    ((X, .011, Z), (.300, .022, .240), 0),
    ((X, .405, Z), (.192, .766, .146), 0),
    ((X, .843, Z), (.237, .110, .170), 0),
    ((X, 1.231, Z), (.300, .666, .209), 0),
    ((.113, .825, -.044), (.146, .066, .116), 0),
    ((.137, 1.150, -.032), (.131, .073, .080), 0),
    ((.212, 1.088, -.032), (.052, .138, .055), 0),
]


def _rounded(x, y, width, height, radius):
    outline = []
    for i, (sx, sy) in enumerate(((1, -1), (1, 1), (-1, 1), (-1, -1))):
        cx = x + sx * (width / 2 - radius)
        cy = y + sy * (height / 2 - radius)
        for j in range(3):
            angle = (i - 1 + j / 2) * pi / 2
            outline.append((cx + radius * cos(angle), cy + radius * sin(angle)))
    return outline


def _housing(m, sea, enamel, seal, steel, status):
    # The upper casting flares out of the extrusion. A narrow all-around
    # status lens sits between two lips so it is visible from a parked car.
    sections = [
        (.022, .222, .174, .020, steel), (.045, .222, .174, .020, steel),
        (.073, .201, .157, .016, sea), (.079, .192, .148, .015, seal),
        (.760, .192, .148, .015, sea), (.795, .204, .155, .018, sea),
        (.871, .288, .207, .028, sea), (.892, .302, .216, .032, sea),
        (.899, .301, .215, .032, seal), (.915, .310, .222, .034, enamel),
        (1.479, .310, .222, .034, enamel), (1.501, .305, .219, .034, enamel),
        (1.506, .296, .211, .032, seal), (1.517, .296, .211, .032, status),
        (1.523, .302, .217, .035, sea), (1.542, .297, .213, .036, sea),
        (1.564, .263, .185, .038, sea),
    ]
    previous = None
    for y, width, depth, radius, material in sections:
        ring = [(x, y, z) for x, z in _rounded(X, Z, width, depth, radius)]
        if previous is None:
            m._face(material, ring)
        else:
            for i in range(len(ring)):
                m.quad(material, previous[i-1], ring[i-1], ring[i], previous[i])
        previous = ring
    m._face(sea, list(reversed(previous)))

    m.prism(steel, _rounded(X, Z, .300, .240, .026), 0, .018)
    m.prism(seal, _rounded(X, Z, .294, .234, .026), .018, .022)
    for dx in (-.122, .122):
        for dz in (-.090, .090):
            m.cyl(steel, (X + dx, .0245, Z + dz), .013, .005, 12)
            m.cyl(steel, (X + dx, .0320, Z + dz), .0095, .010, 6)

    # Front lower service hatch and quarter-turn latch.
    m.profile(seal, _rounded(X, .475, .152, .410, .012), -.055, -.051)
    m.profile(sea, _rounded(X, .475, .144, .401, .009), -.058, -.054)
    m.profile(steel, _rounded(X-.047, .621, .016, .020, .005), -.061, -.057)
    m.box(seal, (X-.047, .621, -.0614), (.007, .0018, .001))

    # Hinged, rain-lipped rear cover with pressed cooling ribs.
    m.profile(seal, _rounded(X, 1.185, .234, .455, .021), .131, .136)
    m.profile(enamel, _rounded(X, 1.185, .227, .446, .018), .135, .143)
    for dx in (-.060, -.030, 0, .030, .060):
        m.profile(enamel, _rounded(X+dx, 1.235, .011, .241, .005), .142, .150)
    for y in (1.035, 1.337):
        m.cyl(steel, (X+.113, y, .143), .0055, .036, 10)
        m.profile(steel, _rounded(X-.090, y, .013, .016, .004), .142, .145)
        m.box(seal, (X-.090, y, .1454), (.002, .008, .001))


def _controls(m, sea, seal, glass, status):
    # The display sits behind its rim. The top of the rim projects forward
    # to shade the glass while the lower edge drains toward the sidewalk.
    rings = []
    for mat, w, h, r, depth, hood in (
        (seal, .269, .222, .024, -.088, 0),
        (seal, .268, .221, .024, -.095, 0),
        (sea, .261, .214, .021, -.102, .017),
        (sea, .227, .164, .013, -.104, .017),
        (seal, .213, .150, .010, -.103, 0),
    ):
        ring = [(x, y, depth - hood * (y - 1.176) / .222)
                for x, y in _rounded(X, 1.287, w, h, r)]
        if rings:
            for i in range(len(ring)):
                m.quad(mat, rings[-1][i], rings[-1][i-1], ring[i-1], ring[i])
        rings.append(ring)
    m._face(glass, list(reversed(rings[-1])))
    m.sign("SEABRIGHT", (X, 1.447, -.0905), .211, .026, color="#285955")
    m.sign("READY", (X-.028, 1.287, -.104), .111, .032, color="#c0f1db")
    bolt = [(.064, 1.321), (.042, 1.283), (.056, 1.283),
            (.049, 1.256), (.078, 1.295), (.063, 1.295)]
    m.profile(status, [(X+x, y) for x, y in bolt], -.1043, -.1033)

    # Rubberised tap pad with three radio arcs moulded into the face.
    m.profile(sea, _rounded(X, 1.094, .117, .083, .016), -.098, -.088)
    m.profile(seal, _rounded(X, 1.094, .103, .070, .012), -.102, -.097)
    for radius in (.011, .020, .029):
        last = None
        for j in range(7):
            angle = -.83 + 1.66 * j / 6
            edge = [(X + .013 - r*cos(angle), 1.094 + r*sin(angle), -.1026)
                    for r in (radius, radius-.0028)]
            if last:
                m.quad(status, last[0], edge[0], edge[1], last[1])
            last = edge


def _cable(m, rubber):
    # A single length runs down from the gland, over the side saddle, then
    # up from its second, slightly lower loop into the boot of the handpiece.
    path = [(.075, .799, .031)]

    def bend(a, b, end, steps):
        start = path[-1]
        for i in range(1, steps+1):
            t = i / steps
            u = 1-t
            path.append(tuple(u**3*p + 3*u*u*t*q + 3*u*t*t*r + t**3*s
                              for p, q, r, s in zip(start, a, b, end)))

    bend((.076, .663, .028), (.040, .400, .039), (.052, .298, .036), 5)
    bend((.059, .187, .032), (.169, .179, .018), (.188, .303, .009), 8)
    bend((.208, .446, -.001), (.203, .681, -.063), (.201, .806, -.069), 6)
    bend((.201, .846, -.071), (.169, .877, -.074), (.1295, .877, -.076), 5)
    bend((.090, .877, -.078), (.058, .846, -.080), (.058, .806, -.081), 5)
    bend((.058, .673, -.086), (.069, .407, -.105), (.077, .300, -.106), 5)
    bend((.086, .142, -.105), (.221, .144, -.090), (.233, .302, -.087), 9)
    bend((.250, .460, -.081), (.268, .797, -.052), (.242, .964, -.030), 7)

    rings = []
    across = (0, 0, 1)
    sides = 8
    for i, point in enumerate(path):
        a = path[max(0, i-1)]
        b = path[min(i+1, len(path)-1)]
        direction = tuple(v-u for u, v in zip(a, b))
        tangent = tuple(v/hypot(*direction) for v in direction)
        projection = sum(u*v for u, v in zip(across, tangent))
        across = tuple(u-projection*v for u, v in zip(across, tangent))
        across = tuple(v/hypot(*across) for v in across)
        x, y, z = tangent
        u, v, w = across
        side = (y*w-z*v, z*u-x*w, x*v-y*u)
        normals = [tuple(a*cos(tau*j/sides) + b*sin(tau*j/sides)
                         for a, b in zip(across, side)) for j in range(sides)]
        ring = [tuple(p+.012*n for p, n in zip(point, normal)) for normal in normals]
        if rings:
            old, old_normals = rings[-1]
            for j in range(sides):
                k = (j+1) % sides
                m._face(rubber, (old[j], old[k], ring[k], ring[j]),
                        normals=(old_normals[j], old_normals[k], normals[k], normals[j]))
        rings.append((ring, normals))


def _barrel(m, mat, y, z, stations):
    """Circular sections of the socket and nozzle directed along X."""
    rings = [[(x, y + r*cos(tau*i/18), z + r*sin(tau*i/18)) for i in range(18)]
             for x, r in stations]
    m._face(mat, list(reversed(rings[0])))
    m._face(mat, rings[-1])
    for a, b in zip(rings, rings[1:]):
        for i in range(18):
            m.quad(mat, a[i-1], a[i], b[i], b[i-1])


def _charging_gear(m, sea, steel, seal, rubber, amber):
    # The semicircular saddle carries the weight of the two loops. Its front
    # flange stands proud of the bearing surface and catches a loose coil.
    m.box(steel, (.093, .834, .001), (.126, .052, .054))
    for mat, r, z0, z1 in ((seal, .060, -.106, -.015), (sea, .073, -.120, -.105)):
        deck = [(.1295 + r*cos(pi*i/16), .806 + r*sin(pi*i/16)) for i in range(17)]
        deck.extend([(.1295-r+.009, .790), (.1295+r-.009, .790)])
        m.profile(mat, deck, z0, z1)
    m.beam(seal, (.037, .846, .031), (.075, .817, .031), .039, .039)
    m.cyl(rubber, (.075, .813, .031), .017, .033, 12, .021)

    # J-shaped handpiece. The nose remains seated in the side socket while
    # the operator can reach the release and put fingers through the guard.
    _barrel(m, seal, 1.149, -.031, ((.069, .062), (.080, .062), (.091, .054)))
    _barrel(m, sea, 1.149, -.031, ((.085, .054), (.101, .053), (.110, .045)))
    _barrel(m, rubber, 1.149, -.031, ((.104, .042), (.112, .042), (.133, .034)))
    head = [(.122, 1.122), (.122, 1.166), (.141, 1.182), (.169, 1.184),
            (.195, 1.176), (.207, 1.160), (.207, 1.139), (.190, 1.131),
            (.155, 1.118), (.137, 1.117)]
    m.profile(amber, head, -.065, .003)
    grip = [(.170, 1.139), (.199, 1.157), (.210, 1.145), (.243, 1.043),
            (.241, 1.025), (.216, 1.017), (.206, 1.032), (.183, 1.102)]
    m.profile(rubber, grip, -.060, -.002)
    guard = [(.128, 1.125), (.140, 1.125), (.152, 1.074), (.164, 1.060),
             (.215, 1.035), (.218, 1.021), (.155, 1.049), (.141, 1.066)]
    m.profile(amber, guard, -.046, -.016)
    m.profile(seal, [(.144, 1.181), (.146, 1.190), (.177, 1.190),
                     (.187, 1.178), (.177, 1.175)], -.049, -.013)
    for t, r in ((0, .017), (1, .018), (2, .019), (3, .020)):
        y = .971 + t*.015
        m.cyl(rubber, (.242 - t*.004, y, -.030), r, .017, 12, r+.002)
    _cable(m, rubber)


def build(m):
    sea = m.mat("Seabright tide enamel", "#397771", .40, .25)
    enamel = m.mat("Seabright oyster shell", "#d9decb", .44, .21)
    steel = m.mat("Seabright brushed anchor steel", "#a0ada8", .37, .69)
    seal = m.mat("Seabright graphite seals", "#2b393a", .66, .05)
    rubber = m.mat("Seabright cable jacket", "#303437", .54, .02)
    glass = m.mat("Seabright smoked LCD", "#1a3840", .22, .21)
    status = m.mat("Seabright opal indicator", "#85dfbe", .36, .12, .30)
    amber = m.mat("Seabright ochre handle", "#d9a24e", .46, .06)
    _housing(m, sea, enamel, seal, steel, status)
    _controls(m, sea, seal, glass, status)
    _charging_gear(m, sea, steel, seal, rubber, amber)
