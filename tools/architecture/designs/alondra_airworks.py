"""Alondra Airworks, a coastal sheet-metal hangar for light-aircraft maintenance."""

from bisect import bisect_right
from math import acos, copysign, cos, dist, pi, radians, sin, sqrt, tau
from random import Random

from architecture.geometry import cross, normalized, subtract


TITLE = "Авиамастерская Alondra"
CATEGORY = "Промзона"
FLOOR = .043
FRONT, BACK, APRON = -10.15, 11.15, -13.55
HALF_SPAN, RISE, SPRING = 11.68, 8.55, .35
DOOR_HALF_SPAN, HEADER = 8.02, 6.21
SILL_ANGLE, HEAD_ANGLE = .285, .443
BAYS = (FRONT, -7.10, -3.98, -.86, 2.26, 5.38, 8.50, BACK)
LAMP_CENTRES = ((-3.68, 5.68, -5.76), (3.68, 5.68, -5.76),
                (-3.68, 5.68, 3.45), (3.68, 5.68, 3.45))
LIGHTS = [({"name": f"Alondra fluorescent {i + 1}", "translation": (x, y-.11, z),
            "rotation": (-sqrt(.5), 0, 0, sqrt(.5))},
           {"type": "spot", "color": (1, .87, .70), "intensity": 3.2, "range": 13,
            "spot": {"innerConeAngle": .44, "outerConeAngle": 1.03}})
          for i, (x, y, z) in enumerate(LAMP_CENTRES)]


def _materials(m):
    values = {
        "floor": ("Alondra trowelled slab", "#b3a995", .91, 0),
        "joint": ("Alondra flush expansion joints", "#77736a", .95, 0),
        "line": ("Alondra flush airside ochre", "#dbab53", .88, 0),
        "number": ("Alondra flush bay stencil", "#d8cdb5", .88, 0),
        "zinc": ("Blue zinc, old stock", "#829398", .65, .33),
        "salt": ("Sun-bleached galvanising", "#9ba6a2", .72, .29),
        "slate": ("Blue-grey replacement sheet", "#6e8087", .61, .35),
        "inside": ("Warm back of galvanised sheet", "#96958a", .74, .24),
        "iron": ("Oiled structural angle", "#515651", .65, .39),
        "oxide": ("Oxide along folded edges", "#a56b47", .85, .12),
        "rust": ("Deep iron oxide", "#784e39", .92, .08),
        "green": ("Old hangar door enamel", "#315c58", .66, .23),
        "paint": ("Faded hangar door enamel", "#416c66", .70, .20),
        "edge": ("Hangar door frame enamel", "#47635a", .66, .24),
        "black": ("Oily graphite and inset rubber", "#32342f", .77, .12),
        "nickel": ("Machined aluminium fittings", "#a4a8a2", .38, .56),
        "cream": ("Ivory enamel and instrument marks", "#ebe0c1", .58, .08),
        "yellow": ("Shop equipment safety yellow", "#d7a24a", .66, .18),
        "red": ("Crimson tool chest powder coat", "#a54734", .54, .23),
        "olive": ("Old compressor enamel", "#687d68", .59, .25),
        "timber": ("Oiled fir on worktops and cleats", "#a77b51", .80, 0),
        "card": ("Alondra kraft parts cartons", "#b29a75", .88, 0),
        "tire": ("Alondra vulcanised tyre rubber", "#30302d", .91, 0),
        "airframe": ("Alondra Courier yellow lacquer", "#eeb43d", .41, .15),
        "gold": ("Alondra Courier lower gold enamel", "#c98e2e", .51, .15),
        "stripe": ("Alondra Courier deep petrol trim", "#294c4f", .44, .18),
    }
    finishes = {"floor": "concrete", "timber": "wood"}
    mats = {key: m.mat(*values[key], finish=finishes.get(key)) for key in values}
    mats["wireglass"] = m.mat("Alondra smoked industrial glazing", "#a0b7b3", .33, .10,
                               alpha=.44)
    mats["canopy"] = m.mat("Alondra Courier clear blue-grey canopy", "#96b6bb", .19, .07,
                            alpha=.32)
    mats["lamp"] = m.mat("Alondra warm fluorescent diffusers", "#fff1c9", .28, emission=.96)
    return mats


def _paint(m, material, a, b, width, lift=.006):
    """One upward-facing paint strip on the continuous concrete slab."""
    dx, dz = b[0]-a[0], b[1]-a[1]
    length = dist(a, b)
    nx, nz = dz*width/(2*length), -dx*width/(2*length)
    y = FLOOR+lift
    m.quad(material, (a[0]-nx, y, a[1]-nz), (b[0]-nx, y, b[1]-nz),
           (b[0]+nx, y, b[1]+nz), (a[0]+nx, y, a[1]+nz))


def _slab(m, mat):
    end = 11.45
    m.box(mat["floor"], (0, FLOOR/2, (APRON+end)/2), (24, FLOOR, end-APRON))
    for z in (-10.0, -5.12, -.16, 4.77, 9.72):
        _paint(m, mat["joint"], (-11.91, z), (11.91, z), .017, .0025)
    for x in (-7.82, -2.63, 2.63, 7.82):
        _paint(m, mat["joint"], (x, APRON+.07), (x, end-.08), .019, .0025)
    for side in (-1, 1):
        x = side*7.52
        _paint(m, mat["line"], (x, APRON+.20), (x, -10.91), .095)
        for z in (-9.8, -6.75, -3.70, -.65, 2.40, 5.45):
            _paint(m, mat["line"], (x, z), (x, z+1.77), .087)
        _paint(m, mat["line"], (x, 7.3), (side*4.77, 7.3), .087)
        for j in range(5):
            x = side*(8.41+j*.58)
            _paint(m, mat["line"], (x, -11.86), (x+side*.56, -10.91), .105)
    for a, b in (((-6.64, -12.64), (-6.64, -11.52)),
                 ((-6.08, -12.64), (-6.08, -11.52)),
                 ((-6.59, -12.64), (-6.13, -12.64)),
                 ((-6.59, -11.52), (-6.13, -11.52)),
                 ((-5.62, -12.69), (-5.62, -11.52)),
                 ((-5.84, -12.39), (-5.62, -12.64))):
        _paint(m, mat["number"], a, b, .067)


def _arch(angle, z, offset=0):
    return (cos(angle)*(HALF_SPAN+offset), SPRING+sin(angle)*(RISE+offset), z)


def _height(x, offset=0):
    return SPRING+(RISE+offset)*sqrt(max(0, 1-(x/(HALF_SPAN+offset))**2))


def _band(m, material, angles, z0, z1, outer, inner):
    for start, end in zip(angles, angles[1:]):
        a, b, c, d = (_arch(t, z, outer) for t, z in ((start, z0), (end, z0), (end, z1), (start, z1)))
        e, f, g, h = (_arch(t, z, inner) for t, z in ((start, z0), (end, z0), (end, z1), (start, z1)))
        m.quad(material, a, b, c, d)
        m.quad(material, h, g, f, e)
        m.quad(material, a, e, f, b)
        m.quad(material, d, c, g, h)


def _rust_flake(m, material, a, b, c, rng):
    normal = normalized(cross(subtract(b, a), subtract(c, a)))
    left = rng.uniform(.04, .27)
    right = left+rng.uniform(.08, .31)
    tip = rng.uniform(.14, .67)
    points = [tuple(x+(y-x)*u+(z-x)*v+.0028*n for x, y, z, n in zip(a, b, c, normal))
              for u, v in ((left, .053), (right, .062), (.91-tip, tip))]
    m.tri(material, *points)


def _shell(m, mat, angles, rng):
    zinc = (mat["zinc"], mat["zinc"], mat["zinc"], mat["salt"], mat["slate"])
    for i, (lo, hi) in enumerate(zip(BAYS, BAYS[1:])):
        windows = i in (1, 3, 5)
        runs = (lo, lo+.45, hi-.45, hi) if windows else (lo, hi)
        for k, (z0, z1) in enumerate(zip(runs, runs[1:])):
            count = round((z1-z0)/.34)
            pitch = (z1-z0)/count
            for start, end in zip(angles, angles[1:]):
                mid = (start+end)/2
                if windows and k == 1 and SILL_ANGLE < min(mid, pi-mid) < HEAD_ANGLE:
                    continue
                m.quad(mat["inside"], _arch(start, z1, -.115), _arch(end, z1, -.115),
                       _arch(end, z0, -.115), _arch(start, z0, -.115))
            for j in range(count):
                seq = ((0, 0), (.39, .061), (1, 0))
                sheet = rng.choice(zinc)
                for (u, du), (v, dv) in zip(seq, seq[1:]):
                    a, b = z0+(j+u)*pitch, z0+(j+v)*pitch
                    for start, end in zip(angles, angles[1:]):
                        band = min((start+end)/2, pi-(start+end)/2)
                        if windows and k == 1 and SILL_ANGLE < band < HEAD_ANGLE:
                            continue
                        p, q, r, s = (_arch(t, z, d) for t, z, d in
                                      ((start, a, du), (end, a, du), (end, b, dv), (start, b, dv)))
                        m.quad(sheet, p, q, r, s)
                        if rng.random() < (.30 if band < .13 else .056 if band < .42 else .013):
                            _rust_flake(m, rng.choice((mat["oxide"], mat["rust"])), p, q, r, rng)

        # A full-depth mullioned sash occupies each genuine opening in the curved sheet.
        if windows:
            z0, z1 = runs[1:3]
            for sill, head in ((SILL_ANGLE, HEAD_ANGLE), (pi-HEAD_ANGLE, pi-SILL_ANGLE)):
                mid = (sill+head)*.5
                for a, b in ((sill, mid), (mid, head)):
                    m.quad(mat["wireglass"], _arch(a, z0, -.053), _arch(b, z0, -.053),
                           _arch(b, z1, -.053), _arch(a, z1, -.053))
                for angle, width in ((sill, .092), (mid, .048), (head, .073)):
                    m.beam(mat["iron"], _arch(angle, z0-.024, -.036),
                           _arch(angle, z1+.024, -.036), width, .15)
                for j in range(5):
                    z = z0+(z1-z0)*j/4
                    _band(m, mat["iron"], (sill, mid, head), z-.038, z+.038, .035, -.139)

    for side in (-1, 1):
        m.box(mat["floor"], (side*11.57, .215, (FRONT+BACK)/2), (.40, .43, BACK-FRONT))
        for t in (.20, .52, .87, 1.21):
            angle = t if side > 0 else pi-t
            m.beam(mat["iron"], _arch(angle, FRONT+.07, -.183),
                   _arch(angle, BACK-.07, -.183), .096, .081)
    for z in BAYS:
        _band(m, mat["iron"], angles, z-.094, z+.094, -.106, -.340)
        for a, b in zip(angles, angles[1:]):
            m.quad(mat["slate"], _arch(a, z+.124, -.359), _arch(b, z+.124, -.359),
                   _arch(b, z-.124, -.359), _arch(a, z-.124, -.359))
        for side in (-1, 1):
            m.box(mat["iron"], (side*11.33, .273, z), (.41, .40, .36))
            for x in (11.17, 11.42):
                m.cyl(mat["nickel"], (side*x, .487, z), .039, .035, 8)
    for z in (FRONT-.012, BACK+.012):
        _band(m, mat["oxide"], angles, z-.107, z+.107, .087, .040)
        _band(m, mat["zinc"], angles, z-.113, z+.113, .039, -.051)


def _gable(m, mat, angles, z, rng):
    front = z == FRONT
    direction = -1 if front else 1
    outer, inner = z+direction*.019, z-direction*.14
    curve = sorted((_arch(t, z)[0], _arch(t, z)[1]) for t in angles)
    xs = [x for x, _ in curve]

    def roof(x):
        index = max(0, min(len(curve)-2, bisect_right(xs, x)-1))
        (a, y0), (b, y1) = curve[index:index+2]
        return y0+(y1-y0)*(x-a)/(b-a)

    def face(material, a, b, ya, yb, low, depth, inward=False):
        points = ((a, low, depth), (a, ya, depth), (b, yb, depth), (b, low, depth))
        m.quad(material, *(reversed(points) if front == inward else points))

    half = DOOR_HALF_SPAN if front else 3.16
    stations = sorted(set(xs + [-half, half] + [-HALF_SPAN+i*HALF_SPAN/32 for i in range(1, 64)]))
    for a, b in zip(stations, stations[1:]):
        mid = (a+b)/2
        if b-a < 1e-6:
            continue
        top = (roof(a), roof(b))
        if abs(mid) < half:
            bands = ((HEADER, *top),) if front else ((FLOOR, 3.42, 3.42), (4.76, *top))
        else:
            bands = ((FLOOR, *top),)
        for low, ya, yb in bands:
            metal = rng.choice((mat["zinc"], mat["zinc"], mat["salt"], mat["slate"]))
            face(metal, a, b, ya, yb, low, outer)
            face(mat["inside"], a, b, ya, yb, low, inner, True)
            if b-a < .11 or min(ya, yb)-low < .25:
                continue
            m.beam(metal, (a+.030, low+.041, outer+direction*.011),
                   (a+.030, min(ya, yb)-.022, outer+direction*.011), .037, .063)
            if rng.random() < .61:
                h = min(min(ya, yb)-low-.025, rng.uniform(.18, .99))
                face(rng.choice((mat["oxide"], mat["rust"])), a+.046, a+.087,
                     low+h, low+h*rng.uniform(.25, .75), low+.016, outer+direction*.006)
    if not front:
        m.box(mat["wireglass"], (0, 4.09, z-.061), (6.32, 1.34, .018))
        for i in range(9):
            m.box(mat["iron"], ((i-4)*.79, 4.09, z-.06), (.056, 1.45, .16))
        for y in (3.42, 4.10, 4.76):
            m.box(mat["iron"], (0, y, z-.06), (6.54, .073, .16))


def _axle(m, material, a, b, radius, tip_radius=None, sides=14, caps=(True, True)):
    """A tapered circular fitting with its axis on the two attachment points."""
    end_radius = radius if tip_radius is None else tip_radius
    axis = normalized(subtract(b, a))
    u = normalized(cross((0, 1, 0) if abs(axis[1]) < .97 else (0, 0, 1), axis))
    v = cross(axis, u)
    normals, first, last = [], [], []
    slope = (radius-end_radius)/dist(a, b)
    for i in range(sides):
        t = i*tau/sides
        radial = tuple(cos(t)*h+sin(t)*k for h, k in zip(u, v))
        first.append(tuple(p+radius*d for p, d in zip(a, radial)))
        last.append(tuple(p+end_radius*d for p, d in zip(b, radial)))
        normals.append(normalized(tuple(n+slope*d for n, d in zip(radial, axis))))
    for i in range(sides):
        j = (i+1) % sides
        m._face(material, (first[i], first[j], last[j], last[i]),
                normals=(normals[i], normals[j], normals[j], normals[i]))
        if caps[0]:
            m.tri(material, a, first[j], first[i])
        if caps[1]:
            m.tri(material, b, last[i], last[j])


def _front(m, mat):
    m.box(mat["iron"], (0, HEADER+.13, FRONT-.18), (23.55, .36, .34))
    m.box(mat["slate"], (0, HEADER+.31, FRONT-.28), (23.49, .082, .67))
    for i in range(3):
        m.box(mat["iron"], (0, HEADER+.212, FRONT-.32-.17*i), (23.34, .088, .045))
    for side in (-1, 1):
        jamb = side*(DOOR_HALF_SPAN+.067)
        m.box(mat["iron"], (jamb, (FLOOR+HEADER)/2, FRONT-.025), (.135, HEADER-FLOOR, .36))
        m.box(mat["iron"], (side*11.52, 3.22, FRONT-.152), (.19, 6.36, .33))
        for j in range(3):
            x, z = side*(9.69+.235*j), FRONT-.32-.17*j
            lo, hi, bottom, top = x-1.54+.06*j, x+1.54-.06*j, .088+.044*j, 6.17
            m.box(mat["green"], (x, (bottom+top)/2, z), (hi-lo, top-bottom, .082))
            for k in range(10):
                left = lo+.036+(hi-lo-.072)*k/10
                right = lo+.036+(hi-lo-.072)*(k+1)/10
                m.box(mat["paint"] if (k+j)%5 in (0, 3) else mat["green"],
                      ((left+right)/2, (bottom+top)/2, z-.054), (right-left-.015, top-bottom-.04, .027))
            for y in (bottom+.11, 3.27, top-.105):
                m.box(mat["edge"], (x, y, z-.079), (hi-lo, .116, .053))
            for edge in (lo+.06, hi-.06):
                m.box(mat["edge"], (edge, (bottom+top)/2, z-.082), (.116, top-bottom, .051))
            m.beam(mat["edge"], (x-side*1.41, bottom+.19, z-.089),
                   (x+side*1.41, 3.16, z-.089), .084, .050)
            m.beam(mat["edge"], (x+side*1.41, 3.36, z+.058),
                   (x-side*1.41, top-.18, z+.058), .079, .050)
            if j == 2:
                for k in range(8):
                    x0 = lo+.13+.351*k
                    m.quad(mat["oxide"], (x0, bottom+.043, z-.074),
                           (x0-.02, bottom+.18+.113*(k%3), z-.074),
                           (x0+.055, bottom+.20+.051*(k%4), z-.074),
                           (x0+.068, bottom+.043, z-.074))
                grip = x-side*1.16
                m.beam(mat["nickel"], (grip, 1.08, z-.19), (grip, 1.36, z-.19), .037)
                for y in (1.08, 1.36):
                    m.beam(mat["nickel"], (grip, y, z-.187), (grip, y, z-.058), .037)
        for x in (side*7.94, side*11.59):
            m.cyl(mat["yellow"], (x, .47, FRONT-.91), .093, .852, 14)
            m.cyl(mat["black"], (x, .80, FRONT-.91), .095, .14, 14)
            m.cyl(mat["yellow"], (x, .925, FRONT-.91), .094, .063, 14, .071)
        feed_x = side*11.30
        m.box(mat["slate"], (feed_x, 1.30, FRONT-.22), (.39, .50, .20))
        m.beam(mat["nickel"], (feed_x-.04, .09, FRONT-.247), (feed_x-.04, 1.05, FRONT-.247), .037)
        m.box(mat["cream"], (feed_x, 1.33, FRONT-.327), (.24, .12, .016))

    m.box(mat["green"], (0, 7.61, FRONT-.141), (5.95, .89, .22))
    m.box(mat["edge"], (0, 8.061, FRONT-.185), (6.04, .047, .22))
    m.box(mat["edge"], (0, 7.158, FRONT-.185), (6.04, .047, .22))
    m.sign("ALONDRA AIRWORKS", (.47, 7.62, FRONT-.255), 4.54, .51, color="#f0e2bd")
    for i in range(3):
        x, y = -2.21+i*.09, 7.48+i*.16
        m.quad(mat["cream"], (x-.475+i*.025, y-.049, FRONT-.252), (x-.34, y+.044, FRONT-.252),
               (x+.26, y+.044, FRONT-.252), (x+.11, y-.049, FRONT-.252))
    for x in (-4.35, 4.35):
        path = ((x, 7.03, FRONT-.05), (x, 7.12, FRONT-.28), (x, 7.08, FRONT-.49),
                (x, 6.91, FRONT-.54))
        for a, b in zip(path, path[1:]):
            _axle(m, mat["iron"], a, b, .034, sides=8)
        m.cyl(mat["green"], (x, 6.86, FRONT-.54), .24, .129, 18, .068)
        m.cyl(mat["lamp"], (x, 6.794, FRONT-.54), .205, .025, 18)


def _fixtures(m, mat):
    for x, y, z in LAMP_CENTRES:
        for dx in (-.77, .77):
            top = _height(x+dx, -.19)
            m.box(mat["iron"], (x+dx, (y+top)/2, z), (.028, top-y, .028))
            m.box(mat["iron"], (x+dx, top-.038, z), (.22, .074, .26))
        m.box(mat["iron"], (x, y+.055, z), (2.19, .106, .36))
        m.box(mat["cream"], (x, y-.002, z), (2.07, .056, .312))
        for dz in (-.077, .077):
            _axle(m, mat["lamp"], (x-.979, y-.051, z+dz), (x+.979, y-.051, z+dz), .031, sides=10)
    for x, z, tall in ((-2.59, -1.61, .63), (2.97, 6.82, .47)):
        y = _height(x, .061)
        m.cyl(mat["oxide"], (x, y-.08, z), .426, .33, 18, .367)
        m.cyl(mat["slate"], (x, y+tall/2-.035, z), .261, tall+.07, 18)
        m.cyl(mat["black"], (x, y+tall+.044, z), .229, .18, 18)
        m.cyl(mat["zinc"], (x, y+tall+.177, z), .461, .13, 18, .315)


def _wheel(m, mat, at, x, y, z, radius, width, sides=16):
    sections = ((-.50, .79), (-.36, 1), (.36, 1), (.50, .79))
    for i, ((a, r0), (b, r1)) in enumerate(zip(sections, sections[1:])):
        _axle(m, mat["tire"], at((x+a*width, y, z)), at((x+b*width, y, z)),
              radius*r0, radius*r1, sides, caps=(i == 0, i == 2))
    for direction in (-1, 1):
        rim = x+direction*width*.502
        _axle(m, mat["nickel"], at((rim, y, z)), at((rim+direction*.019, y, z)), radius*.55, sides=sides)
        _axle(m, mat["black"], at((rim+direction*.020, y, z)), at((rim+direction*.036, y, z)),
              radius*.235, sides=10)


AIRFOIL = ((0, 0), (.037, .048), (.143, .088), (.318, .103), (.54, .082), (.77, .044),
           (.92, .017), (1, 0), (.87, -.017), (.65, -.038), (.34, -.057), (.13, -.053), (.033, -.031))


def _airfoil(m, mat, at, sections, side):
    rows = [[at((side*x, y+rise*chord, z+t*chord)) for t, rise in AIRFOIL]
            for x, y, z, chord in sections]
    size = len(AIRFOIL)
    normals = []
    for i, row in enumerate(rows):
        outer, inner = rows[min(i+1, len(rows)-1)], rows[max(i-1, 0)]
        shading = []
        for j in range(size):
            first = normalized(subtract(row[j], row[j-1]))
            last = normalized(subtract(row[(j+1)%size], row[j]))
            chord = tuple(a+b for a, b in zip(first, last))
            shading.append(normalized(tuple(side*n for n in cross(chord, subtract(outer[j], inner[j])))))
        normals.append(shading)
    for i, (a, b) in enumerate(zip(rows, rows[1:])):
        for j in range(size):
            k = (j+1)%size
            material = mat["stripe"] if i == len(rows)-2 else mat["gold"] if j in (6, 7, 8) else mat["airframe"]
            vertices = (a[j], a[k], b[k], b[j])
            shading = (normals[i][j], normals[i][k], normals[i+1][k], normals[i+1][j])
            m._face(material, vertices[::side], normals=shading[::side])
            if j == 5 and 1 < i < len(rows)-2:
                # The aileron hinge line follows the upper skin's dihedral and taper.
                def raised(p, q, n, t):
                    return tuple(a+(b-a)*t+c*.0028 for a, b, c in zip(p, q, n))
                strip = (raised(a[j], a[k], normals[i][j], .022), raised(a[j], a[k], normals[i][j], .092),
                         raised(b[j], b[k], normals[i+1][j], .092), raised(b[j], b[k], normals[i+1][j], .022))
                m.quad(mat["gold"], *strip[::side])
    tip = rows[-1]
    center = tuple(sum(axis)/size for axis in zip(*tip))
    for i in range(size):
        m.tri(mat["stripe"], center, tip[i], tip[(i+side)%size])


def _fuselage(m, mat, at):
    stations = ((-3.78, 1.49, .19, .21), (-3.69, 1.49, .35, .29), (-3.34, 1.49, .51, .40),
                (-2.70, 1.46, .59, .485), (-2.27, 1.43, .625, .535), (-1.60, 1.42, .655, .557),
                (-.67, 1.39, .656, .540), (.54, 1.32, .585, .524), (1.16, 1.23, .478, .430),
                (2.10, 1.11, .326, .282), (3.12, 1.00, .202, .176), (3.66, .96, .13, .116),
                (3.88, .96, .083, .086))
    profile = [(copysign(abs(sin(i*tau/24))**.68, sin(i*tau/24)),
                copysign(abs(cos(i*tau/24))**.73, cos(i*tau/24))) for i in range(24)]
    rows = [[at((w*x, y+h*dy, z)) for x, dy in profile] for z, y, w, h in stations]
    shading = []
    for i, row in enumerate(rows):
        lo, hi = rows[max(0, i-1)], rows[min(len(rows)-1, i+1)]
        shading.append([normalized(cross(subtract(hi[j], lo[j]), subtract(row[(j+1)%24], row[j-1])))
                        for j in range(24)])
    for i, (near, far) in enumerate(zip(rows, rows[1:])):
        for j in range(24):
            if 4 <= i < 7 and (j < 3 or j >= 21):
                continue
            k = (j+1)%24
            material = mat["airframe"]
            if 6 <= j <= 17:
                material = mat["gold"]
            if i >= 2 and j in (4, 5, 18, 19):
                material = mat["stripe"]
            if 2 <= i < 11 and j in (3, 20):
                material = mat["cream"]
            m._face(material, (near[j], far[j], far[k], near[k]),
                    normals=(shading[i][j], shading[i+1][j], shading[i+1][k], shading[i][k]))
    for i in range(24):
        k = (i+1)%24
        m.tri(mat["black"], at((0, stations[0][1], stations[0][0])), rows[0][i], rows[0][k])
        m.tri(mat["airframe"], at((0, stations[-1][1], stations[-1][0])), rows[-1][k], rows[-1][i])

    upper = ((.439, 2.406, -1.60), (.477, 2.438, -1.19), (.475, 2.439, -.618), (.404, 2.307, .535))
    roof = [[], []]
    for side in (-1, 1):
        index = 3*side
        tops = [at((side*x, y, z)) for x, y, z in upper]
        belt = [row[index] for row in rows[4:8]]
        roof[0 if side < 0 else 1].extend(tops)
        for i in range(3):
            points = (belt[i], belt[i+1], tops[i+1], tops[i])
            m.quad(mat["canopy"], *(reversed(points) if side > 0 else points))
            m.beam(mat["airframe"], tops[i], tops[i+1], .056)
            m.beam(mat["airframe"], belt[i], belt[i+1], .052)
        for i in range(4):
            m.beam(mat["airframe"], belt[i], tops[i], .076 if i in (0, 3) else .049)
    left, right = roof
    for i in range(3):
        m.quad(mat["airframe"], left[i], left[i+1], right[i+1], right[i])
    for s, low, high in ((0, rows[4], (left[0], at((0, 2.439, -1.652)), right[0])),
                         (-1, rows[7], (left[-1], at((0, 2.337, .556)), right[-1]))):
        bottom = (low[-3], low[0], low[3])
        for i in (0, 1):
            points = (bottom[i], high[i], high[i+1], bottom[i+1])
            m.quad(mat["canopy"], *(points if s == 0 else reversed(points)))
            m.beam(mat["airframe"], high[i], high[i+1], .057)
            m.beam(mat["stripe"], bottom[i], bottom[i+1], .039)
        m.beam(mat["airframe"], bottom[1], high[1], .043)


def _propeller(m, mat, at):
    y = 1.49
    _axle(m, mat["black"], at((0, y, -3.751)), at((0, y, -3.882)), .221, .183, 20)
    _axle(m, mat["nickel"], at((0, y, -3.880)), at((0, y, -4.051)), .177, .151, 24)
    _axle(m, mat["cream"], at((0, y, -4.050)), at((0, y, -4.216)), .151, .068, 24)
    _axle(m, mat["cream"], at((0, y, -4.215)), at((0, y, -4.251)), .068, .025, 24)
    for angle in (radians(35), radians(215)):
        sections = ((.115, -.050, .082, -.006), (.32, -.072, .133, 0), (.64, -.093, .099, .018),
                    (.884, -.076, .073, .045), (1.012, -.047, .035, .063), (1.047, -.020, .002, .067))
        ribs = []
        for r, lo, hi, sweep in sections:
            ribs.append([at((r*sin(angle)+t*cos(angle), y+r*cos(angle)-t*sin(angle),
                             -4.007+sweep+t*.29+thick)) for t, thick in
                         ((lo, -.012), (hi, -.018), (hi, .013), (lo, .024))])
        for i, (a, b) in enumerate(zip(ribs, ribs[1:])):
            for j in range(4):
                k = (j+1)%4
                m.quad(mat["cream"] if i >= 3 else mat["black"], a[j], b[j], b[k], a[k])
        m.quad(mat["cream"], *reversed(ribs[-1]))


def _aircraft(m, mat):
    plane_yaw = -12
    angle = radians(plane_yaw)
    c, s = cos(angle), sin(angle)

    def at(p):
        x, y, z = p
        return (.36+c*x+s*z, y, -.38-s*x+c*z)

    def box(material, point, size, yaw=0):
        m.box(mat[material], at(point), size, yaw+plane_yaw)

    _fuselage(m, mat, at)
    main = ((0, 2.407, -1.842, 1.93), (.723, 2.407, -1.842, 1.93), (2.05, 2.443, -1.799, 1.84),
            (3.43, 2.492, -1.728, 1.70), (4.72, 2.540, -1.605, 1.44), (5.16, 2.561, -1.466, 1.21),
            (5.38, 2.562, -1.330, .94), (5.48, 2.562, -1.158, .53))
    tail = ((0, 1.069, 2.711, 1.08), (.69, 1.08, 2.84, .99),
            (1.41, 1.105, 3.01, .79), (1.64, 1.114, 3.13, .55), (1.72, 1.114, 3.29, .31))
    fin = ((1.009, 0, 2.48, 1.43), (1.384, 0, 2.675, 1.25), (2.025, 0, 3.012, .94),
           (2.405, 0, 3.215, .737), (2.575, 0, 3.350, .544), (2.643, 0, 3.519, .288))
    _airfoil(m, mat, lambda p: at((-p[1], p[0], p[2])), fin, 1)
    for side in (-1, 1):
        _airfoil(m, mat, at, main, side)
        _airfoil(m, mat, at, tail, side)
        for a, b, width, depth in (
            ((side*.457, 1.132, -1.04), (side*3.23, 2.405, -1.386), .081, .073),
            ((side*.492, 1.151, -.631), (side*3.23, 2.405, -.341), .062, .069),
            ((side*.127, .93, 2.97), (side*1.092, 1.051, 3.304), .037, .039),
            ((side*.421, .98, -1.71), (side*1.205, FLOOR+.322, -1.387), .095, .097),
            ((side*.349, .914, -.969), (side*1.171, FLOOR+.327, -1.387), .066, .059),
        ):
            m.beam(mat["nickel"] if width < .076 else mat["gold"], at(a), at(b), width, depth)
        _wheel(m, mat, at, side*1.196, FLOOR+.322, -1.387, .322, .205)
        for z in (-1.684, -1.087):
            box("yellow", (side*1.196, FLOOR+.048, z), (.278, .095, .121))
        box("black", (side*.435, 1.895, -2.078), (.29, .20, .099), -side*11)
        for i in range(4):
            x = side*(.349+.051*i)
            _axle(m, mat["cream"], at((x, 1.929, -2.13)), at((x, 1.929, -2.141)), .023, sides=10)
            _axle(m, mat["black"], at((x, 1.929, -2.142)), at((x, 1.929, -2.148)), .017, sides=10)
        box("black", (side*.315, 1.562, -.875), (.389, .144, .437))
        box("black", (side*.315, 1.817, -.634), (.351, .417, .111), -side*3)
        box("black", (side*.315, 2.019, -.592), (.248, .149, .105))
        m.beam(mat["cream"], at((side*.233, 2.017, -.653)), at((side*.437, 1.694, -.703)), .033)
        box("nickel", (side*.568, 1.899, -1.294), (.063, .034, .183))
        box("black", (side*.577, 1.357, -2.58), (.049, .117, .277))
        for dz in (-.086, 0, .086):
            box("nickel", (side*.593, 1.356, -2.577+dz), (.035, .091, .019))
        a = (side*.404, 1.067, -2.48)
        b = (side*.459, 1.012, -2.324)
        _axle(m, mat["nickel"], at(a), at(b), .042, sides=12)
        _axle(m, mat["black"], at(b), at((side*.473, 1.003, -2.289)), .033, sides=12)
        m.sign("LB-04", at((side*.102, 1.84, 3.424)), .45, .123, plane_yaw-90*side, color="#253c3c")
        _axle(m, mat["red"] if side < 0 else mat["olive"], at((side*5.347, 2.57, -1.267)),
              at((side*5.397, 2.57, -1.309)), .046, .022, 10)
    _wheel(m, mat, at, 0, FLOOR+.133, 3.48, .133, .095, sides=12)
    m.beam(mat["iron"], at((0, .909, 3.04)), at((0, .301, 3.27)), .067)
    m.beam(mat["iron"], at((0, .318, 3.24)), at((0, .188, 3.48)), .063)
    _axle(m, mat["iron"], at((0, 2.51, .25)), at((0, 2.85, .44)), .012, .007, 8)
    _propeller(m, mat, at)


def _placement(m, mat, x, z, yaw):
    t = radians(yaw)
    c, s = cos(t), sin(t)

    def at(p):
        u, y, v = p
        return x+c*u+s*v, FLOOR+y, z-s*u+c*v

    def box(material, p, size):
        m.box(mat[material], at(p), size, yaw)

    return at, box


def _crate(box, x, z, bottom, width, depth, height, timber):
    material = "timber" if timber else "card"
    box(material, (x, bottom+height/2, z), (width, height, depth))
    if timber:
        for u in (-width*.36, width*.36):
            box("timber", (x+u, bottom+height*.48, z-depth*.5-.019), (.090, height, .045))
            box("timber", (x+u, bottom+.039, z), (.118, .080, depth+.039))
        for h in (.28, .61, .83):
            box("rust", (x, bottom+height*h, z-depth*.5-.003), (width-.012, .012, .008))
    box("cream", (x-width*.13, bottom+height*.7, z-depth*.5-.026), (width*.27, .075, .011))
    box("black", (x-width*.13, bottom+height*.71, z-depth*.5-.032), (width*.177, .018, .006))


def _bench(m, mat, x, z, yaw, width, pegboard=True):
    at, box = _placement(m, mat, x, z, yaw)
    for u in (-width/2+.088, width/2-.088):
        for v in (-.386, .301):
            box("iron", (u, .495, v), (.076, .990, .077))
        box("iron", (u, .205, -.044), (.068, .069, .78))
    box("timber", (0, .969, -.032), (width, .129, .872))
    box("edge", (0, .226, -.014), (width-.137, .061, .731))
    box("iron", (width*.280, .707, -.111), (width*.396, .375, .644))
    for y in (.608, .719, .830):
        box("olive", (width*.280, y, -.442), (width*.383, .100, .024))
        box("nickel", (width*.280, y+.018, -.463), (.277, .026, .035))
    _crate(box, -width*.286, -.021, .257, .512, .495, .358, True)
    _crate(box, -.115, .022, .257, .453, .411, .291, False)

    # A cast bench vice, with its exposed screw and jaws facing the work edge.
    u = -width*.318
    m.cyl(mat["iron"], at((u, 1.076, -.25)), .139, .094, 12)
    box("olive", (u, 1.174, -.233), (.24, .136, .302))
    for v in (-.378, -.178):
        box("iron", (u, 1.239, v), (.240, .088, .085))
        box("nickel", (u, 1.291, v), (.225, .029, .061))
    _axle(m, mat["iron"], at((u, 1.145, -.45)), at((u, 1.145, -.32)), .029, sides=10)
    _axle(m, mat["nickel"], at((u-.145, 1.145, -.459)), at((u+.145, 1.145, -.459)), .016, sides=8)
    box("olive", (width*.274, 1.092, .035), (.426, .120, .311))
    box("cream", (width*.274, 1.142, .031), (.364, .024, .197))
    for i, size in enumerate((.059, .082, .050)):
        u = width*.323+i*.104
        m.cyl(mat[("red", "nickel", "yellow")[i]], at((u, 1.034+size, .231)), size*.54, size*2, 10)
        m.cyl(mat["black"], at((u, 1.043+size*2, .231)), size*.32, .021, 8)
    if pegboard:
        box("olive", (0, 1.615, .307), (width-.289, .856, .071))
        for v in (-.35, .35):
            box("iron", (0, 1.615+v, .263), (width-.238, .039, .035))
        for i in range(10):
            u = (i-4.5)*(width-.52)/10
            for h in (1.36, 1.50, 1.64, 1.78, 1.92):
                m.quad(mat["black"], *(at((u+dx, h+dy, .267)) for dx, dy in
                                       ((-.012, -.012), (-.012, .012), (.012, .012), (.012, -.012))))
        for i in range(5):
            u, end = -.44+i*.206, 1.371+.069*(i%3)
            m.beam(mat["nickel"], at((u-.032, end, .200)), at((u+.027, 1.823, .200)), .042, .027)
            m.beam(mat["nickel"], at((u-.04, 1.810, .201)), at((u+.085, 1.850, .201)), .034, .028)
            box("black", (u-.031, end, .192), (.061, .110, .037))
        box("red", (-width*.363, 1.701, .191), (.171, .273, .128))


def _chest(m, mat, x, z, yaw, mobile=True):
    at, box = _placement(m, mat, x, z, yaw)
    if mobile:
        box("iron", (0, .15, 0), (1.25, .085, .642))
        box("red", (0, .601, 0), (1.19, .846, .582))
        box("black", (0, 1.042, 0), (1.24, .062, .636))
        for y in (.278, .429, .580, .731, .882):
            box("red", (0, y, -.308), (1.14, .134, .079))
            box("nickel", (0, y+.029, -.357), (.982, .026, .032))
    else:
        for y in (.154, .508, .894):
            box("olive", (0, y, 0), (1.18, .066, .581))
            box("yellow", (0, y+.038, -.281), (1.167, .067, .055))
        for u in (-.55, .55):
            for v in (-.261, .261):
                box("iron", (u, .56, v), (.049, .910, .051))
        _crate(box, .204, .021, .189, .53, .355, .241, False)
        box("black", (-.264, .96, .018), (.316, .076, .307))
        box("red", (.207, .992, -.038), (.411, .122, .265))
    for u in (-.48, .48):
        for v in (-.225, .225):
            _wheel(m, mat, at, u, .069, v, .069, .060, 12)
    m.beam(mat["nickel"], at((.66, .90, -.234)), at((.66, .90, .234)), .033)
    for v in (-.234, .234):
        m.beam(mat["nickel"], at((.66, .90, v)), at((.57, .90, v)), .033)


def _rack(m, mat, x, z, yaw, rng, tyres=False):
    at, box = _placement(m, mat, x, z, yaw)
    for u in (-1.20, 1.20):
        for v in (-.344, .344):
            box("iron", (u, 1.283, v), (.071, 2.55, .074))
            box("nickel", (u, .024, v), (.149, .048, .123))
    m.beam(mat["edge"], at((-1.15, .252, .365)), at((1.15, 2.50, .365)), .047)
    for i, y in enumerate((.17, .812, 1.461, 2.133)):
        box("timber", (0, y, 0), (2.366, .063, .750))
        box("edge", (0, y-.031, -.370), (2.417, .094, .061))
        if tyres and i == 1:
            for u, scale in ((-.86, .87), (-.375, .93), (.081, .80)):
                _wheel(m, mat, at, u, y+.031+.286*scale, .037, .286*scale, .168, 12)
            _crate(box, .741, .025, y+.032, .542, .438, .338, False)
            continue
        for j in range(3+i%2):
            u = (j-(1+i%2/2))*(.718 if i%2 == 0 else .556)+rng.uniform(-.041, .041)
            w, h = rng.uniform(.388, .521), rng.uniform(.208, .442 if i < 3 else .306)
            _crate(box, u, rng.uniform(-.04, .081), y+.032, w, rng.uniform(.354, .466), h, (i+j)%3 == 0)
            if i == 2 and j%2 == 0:
                m.cyl(mat["olive"], at((u+.091, y+h+.103, .070)), .073, .140, 10)
                m.cyl(mat["black"], at((u+.091, y+h+.178, .070)), .032, .021, 8)


def _ladder(m, mat):
    at, box = _placement(m, mat, -9.05, 2.059, 18)
    for side in (-1, 1):
        m.beam(mat["yellow"], at((side*.427, .076, -.659)), at((side*.269, 2.447, .272)), .063, .095)
        m.beam(mat["nickel"], at((side*.397, .071, .703)), at((side*.269, 2.333, .231)), .058, .078)
        m.beam(mat["iron"], at((side*.363, 1.017, -.273)), at((side*.357, 1.017, .520)), .044, .057)
        for x, z in ((.428, -.655), (.396, .700)):
            box("black", (side*x, .058, z), (.097, .116, .121))
    for h in (.346, .672, .998, 1.324, 1.650, 1.976):
        z = -.664+.391*h
        width = .832-.132*h
        box("nickel", (0, h, z), (width, .049, .192))
        box("black", (0, h+.027, z-.048), (width-.042, .008, .041))
    box("yellow", (0, 2.331, .247), (.625, .082, .409))


def _compressor(m, mat):
    at, box = _placement(m, mat, 9.82, 7.24, 90)
    sections = ((-.906, .143), (-.785, .295), (-.616, .357), (.616, .357), (.785, .295), (.906, .143))
    for i, ((a, r0), (b, r1)) in enumerate(zip(sections, sections[1:])):
        _axle(m, mat["olive"], at((a, .495, .03)), at((b, .495, .03)),
              r0, r1, 18, caps=(i == 0, i == 4))
    for u in (-.532, .532):
        for v in (-.233, .233):
            box("iron", (u, .137, v), (.105, .231, .123))
            box("tire", (u, .032, v), (.186, .064, .188))
    box("iron", (-.083, .864, .019), (1.150, .099, .484))
    _axle(m, mat["slate"], at((-.573, 1.043, .021)), at((-.103, 1.043, .021)), .189, sides=16)
    for i in range(7):
        u = -.532+i*.061
        _axle(m, mat["iron"], at((u, 1.043, .021)), at((u+.019, 1.043, .021)), .202, sides=14)
    box("slate", (.241, 1.047, .029), (.373, .289, .319))
    for v in (-.066, .128):
        m.cyl(mat["iron"], at((.288, 1.227, v)), .112, .174, 12)
        for y in (1.182, 1.227, 1.271):
            m.cyl(mat["slate"], at((.288, y, v)), .135, .024, 12)
    for a, b in zip(((.435, 1.214, -.024), (.584, 1.261, -.041), (.720, 1.050, -.049)),
                    ((.584, 1.261, -.041), (.720, 1.050, -.049), (.667, .770, -.067))):
        _axle(m, mat["nickel"], at(a), at(b), .025, sides=8)
    _axle(m, mat["iron"], at((.59, .894, -.269)), at((.59, .894, -.336)), .095, sides=16)
    _axle(m, mat["cream"], at((.59, .894, -.334)), at((.59, .894, -.345)), .079, sides=16)
    m.beam(mat["black"], at((.59, .891, -.351)), at((.629, .935, -.351)), .013)


def _engine_stand(m, mat):
    at, box = _placement(m, mat, 4.93, 9.01, -9)
    for x in (-.557, .557):
        box("red", (x, .145, 0), (.115, .105, 1.103))
        for z in (-.420, .420):
            _wheel(m, mat, at, x, .071, z, .071, .060, 12)
    box("red", (0, .734, .281), (.125, 1.228, .126))
    m.beam(mat["red"], at((0, .221, -.290)), at((0, .734, .275)), .078)
    box("red", (0, .182, .281), (1.117, .113, .106))
    _axle(m, mat["nickel"], at((0, 1.203, .254)), at((0, 1.203, -.306)), .195, .247, 18)
    _axle(m, mat["slate"], at((0, 1.203, -.301)), at((0, 1.203, -.397)), .224, .155, 18)
    _axle(m, mat["nickel"], at((0, 1.203, -.400)), at((0, 1.203, -.498)), .086, sides=16)
    for i in range(5):
        angle = i*tau/5

        def radial(r, z=0):
            return at((sin(angle)*r, 1.203+cos(angle)*r, z))

        _axle(m, mat["iron"], radial(.175), radial(.506), .105, .095, 10)
        for j in range(5):
            h = .320+j*.041
            _axle(m, mat["nickel"], radial(h-.011), radial(h+.011), .143-j*.005, sides=10)
        _axle(m, mat["black"], radial(.503), radial(.562), .094, .074, 10)
        m.beam(mat["nickel"], radial(.153, -.274), radial(.537, -.117), .029)


def _shop(m, mat, rng):
    _chest(m, mat, -8.67, -7.42, -23, False)
    _chest(m, mat, 8.73, -6.31, 74)
    for x, z, yaw, width in ((9.99, -3.58, 90, 2.95), (-10.07, -2.72, -90, 2.63),
                              (-9.83, 5.75, -90, 2.97), (-.62, 10.41, 0, 3.78)):
        _bench(m, mat, x, z, yaw, width)
    for x, z, yaw, tyres in ((10.39, .041, 90, True), (10.35, 3.624, 90, False),
                             (-10.09, -.102, -90, False), (6.86, 10.53, 0, False)):
        _rack(m, mat, x, z, yaw, rng, tyres)
    _ladder(m, mat)
    _compressor(m, mat)
    _engine_stand(m, mat)
    for x, z, yaw in ((-8.42, 8.79, 10), (7.94, 8.39, -7)):
        at, box = _placement(m, mat, x, z, yaw)
        _crate(box, 0, 0, .03, 1.04, .831, .668, True)
        _crate(box, -.13, .06, .705, .561, .543, .373, False)
        m.cyl(mat["olive"], at((.817, .448, .111)), .271, .895, 16)
        for y in (.091, .299, .655, .879):
            m.cyl(mat["edge"], at((.817, y, .111)), .285, .047, 16)
        m.cyl(mat["black"], at((.920, .912, .166)), .048, .034, 10)
    m.box(mat["iron"], (-5.133, 1.162, BACK-.209), (1.133, 2.303, .149))
    m.box(mat["green"], (-5.133, 1.162, BACK-.300), (1.017, 2.218, .076))
    m.box(mat["nickel"], (-4.741, 1.099, BACK-.351), (.110, .040, .048))
    m.box(mat["edge"], (-5.133, 2.553, BACK-.252), (.88, .241, .103))
    m.sign("EXIT", (-5.133, 2.553, BACK-.31), .61, .17)
    m.box(mat["slate"], (-.62, 2.751, BACK-.249), (2.70, .455, .159))
    m.sign("ENGINE INSPECTION", (-.62, 2.751, BACK-.332), 2.421, .262)


def build(m):
    mat = _materials(m)
    rng = Random(9346)
    shoulder = acos(DOOR_HALF_SPAN/HALF_SPAN)
    angles = sorted({i*pi/32 for i in range(33)} |
                    {SILL_ANGLE, HEAD_ANGLE, pi-HEAD_ANGLE, pi-SILL_ANGLE, shoulder, pi-shoulder})
    _slab(m, mat)
    _shell(m, mat, angles, rng)
    for z in (FRONT, BACK):
        _gable(m, mat, angles, z, rng)
    _front(m, mat)
    _fixtures(m, mat)
    _aircraft(m, mat)
    _shop(m, mat, rng)
