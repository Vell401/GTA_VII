"""A Streamline Moderne villa built into a terraced coastal hillside."""
from math import atan2, ceil, cos, degrees, hypot, pi, sin, tau


TITLE = "Дом Foxtail"
CATEGORY = "Жильё"


def build(m):
    stucco = m.mat("Foxtail oyster stucco", "#efe6d2", .85, finish="plaster")
    ivory = m.mat("Warm ivory bullnose", "#f7edd6", .58)
    sandstone = m.mat("Buff board-formed concrete", "#b8a78d", .88, finish="concrete")
    cap = m.mat("Honed shell limestone", "#d9c8a9", .74, finish="concrete")
    earth = m.mat("Decomposed granite", "#a58b6b", .98, finish="concrete")
    tile = m.mat("Apricot terrace tile", "#c89275", .76)
    terne = m.mat("Verdigris edge flashing", "#668079", .45, .47)
    frame = m.mat("Petrol blue steel sash", "#344e50", .39, .46)
    nickel = m.mat("Satin nickel pipework", "#afbbb0", .33, .62)
    glass = m.mat("Bent sea-green window glass", "#7dadae", .14, .14, alpha=.39)
    clerestory = m.mat("Upper lights with coastal tint", "#8db5b2", .20, .14, alpha=.63)
    obscure = m.mat("Reeded seafoam glass", "#779a96", .33, .22)
    cedar = m.mat("Honey redwood", "#a67551", .70, finish="wood")
    walnut = m.mat("Oiled dark jambs", "#795641", .64, finish="wood")
    brass = m.mat("Aged brass fittings", "#b19a69", .37, .55)
    clay = m.mat("Persimmon enamel", "#ba6548", .50)
    canvas = m.mat("Sun ochre canvas", "#d5a25c", .90)
    linen = m.mat("Flax canvas", "#e7d6b3", .92)
    opal = m.mat("Opal porch lamps", "#ffe4ab", .30, emission=.26)
    sage = m.mat("Blue agave leaves", "#729487", .82)
    green = m.mat("Agave shaded leaf", "#526f61", .87)

    def box(mat, xa, xb, ya, yb, za, zb):
        m.box(mat, ((xa+xb)/2, (ya+yb)/2, (za+zb)/2), (xb-xa, yb-ya, zb-za))

    # Paths run around the building, with a unit outward normal at each point.
    def line(a, b, steps=1):
        dx, dz = b[0]-a[0], b[1]-a[1]
        length = hypot(dx, dz)
        return [(a[0]+dx*i/steps, a[1]+dz*i/steps, dz/length, -dx/length)
                for i in range(steps+1)]

    def arc(x, z, radius, start, end, steps):
        angles = [(start+(end-start)*i/steps)*pi/180 for i in range(steps+1)]
        return [(x+radius*cos(a), z+radius*sin(a), cos(a), sin(a)) for a in angles]

    def outline(shape):
        west, east, front, back, bow, fillet = shape
        corners = [arc(east-bow, front+bow, bow, -90, 0, 12),
                   arc(east-fillet, back-fillet, fillet, 0, 90, 3),
                   arc(west+fillet, back-fillet, fillet, 90, 180, 3),
                   arc(west+fillet, front+fillet, fillet, 180, 270, 3)]
        return [part for i, corner in enumerate(corners)
                for part in (line(corners[i-1][-1], corner[0]), corner)]

    def point(p, d=0):
        return p[0]+d*p[2], p[1]+d*p[3]

    def vertex(p, y, d=0):
        x, z = point(p, d)
        return x, y, z

    def band(mat, path, low, high, inner, outer):
        m.prism(mat, [point(p, outer) for p in path]+[point(p, inner) for p in reversed(path)],
                low, high)

    def clip(poly, axis, bound, side):
        out = []
        for a, b in zip(poly, poly[1:]+poly[:1]):
            inside_a, inside_b = side*(a[axis]-bound) >= 0, side*(b[axis]-bound) >= 0
            if inside_a != inside_b:
                f = (bound-a[axis])/(b[axis]-a[axis])
                out.append(tuple(a[j]+(b[j]-a[j])*f for j in (0, 1)))
            if inside_b:
                out.append(b)
        return out

    stair_hole = (-5.40, -3.17, .05, 3.28)

    def clear_stair(poly):
        xa, xb, za, zb = stair_hole
        if (all(x <= xa for x, z in poly) or all(x >= xb for x, z in poly) or
                all(z <= za for x, z in poly) or all(z >= zb for x, z in poly)):
            return (poly,)
        middle = clip(clip(poly, 1, za, 1), 1, zb, -1)
        return (clip(poly, 1, za, -1), clip(poly, 1, zb, 1),
                clip(middle, 0, xa, -1), clip(middle, 0, xb, 1))

    def slab(mat, shape, d, low, high, cut=False):
        poly = [point(p, d) for part in outline(shape) for p in part[:-1]]
        if not cut:
            m.prism(mat, poly, low, high)
            return
        for patch in clear_stair(poly):
            m.prism(mat, patch, low, high)

    def fixed(mat, path, u, y, inset, width, height, depth):
        x, z, nx, nz = path[0]
        m.box(mat, (x-nz*u+nx*inset, y, z+nx*u+nz*inset), (width, height, depth),
              degrees(atan2(-nx, -nz)))

    def sash(path, low, high, posts, clear=glass):
        transom = high-min(.36, (high-low)*.27)
        for a, b in zip(path, path[1:]):
            for mat, y0, y1 in ((clear, low+.025, transom), (clerestory, transom, high-.025)):
                m.quad(mat, vertex(a, y0, -.112), vertex(a, y1, -.112),
                       vertex(b, y1, -.112), vertex(b, y0, -.112))
        for y, h in ((low+.029, .058), (transom, .048), (high-.029, .058)):
            band(frame, path, y-h/2, y+h/2, -.170, -.028)
        for p in posts:
            m.box(frame, vertex(p, (low+high)/2, -.082), (.059, high-low, .135),
                  degrees(atan2(-p[2], -p[3])))

    def entry(path, floor, height, patio=False):
        width = hypot(path[-1][0]-path[0][0], path[-1][1]-path[0][1])
        inset = .19 if patio else .43
        for u in (.045, width-.045):
            fixed(cap, path, u, floor+height/2, -inset/2, .09, height, inset+.065)
        fixed(cap, path, width/2, floor+height-.054, -inset/2, width, .108, inset+.066)
        fixed(cap, path, width/2, floor+.023, -inset/2, width, .046, inset+.19)
        for u in (.115, width-.115):
            fixed(walnut, path, u, floor+height/2, -inset, .082, height-.06, .105)
        fixed(walnut, path, width/2, floor+height-.123, -inset, width-.15, .076, .105)
        if patio:
            for u in (width*.27, width*.73):
                fixed(glass, path, u, floor+height/2, -inset-.02, width*.445, height-.25, .02)
                for y, h in ((.17, .20), (height-.20, .10), (height*.68, .047)):
                    fixed(frame, path, u, floor+y, -inset+.016, width*.445, h, .065)
            fixed(frame, path, width/2, floor+height/2, -inset+.025, .078, height-.15, .078)
            for u in (width/2-.093, width/2+.093):
                fixed(brass, path, u, floor+.98, -inset+.07, .034, .20, .055)
        else:
            leaf = width-.79
            fixed(walnut, path, .15+leaf/2, floor+height/2, -inset-.02, leaf, height-.13, .080)
            for i in range(7):
                fixed(cedar, path, .15+(i+.5)*leaf/7, floor+height/2, -inset+.027,
                      leaf/7-.014, height-.14, .032)
            fixed(obscure, path, width-.39, floor+height/2, -inset-.018, .485, height-.20, .039)
            for i in range(7):
                fixed(nickel, path, width-.605+i*.072, floor+height/2, -inset+.017, .015, height-.24, .025)
            fixed(frame, path, width-.672, floor+height/2, -inset, .076, height-.11, .13)
            for y in (.89, 1.24):
                fixed(brass, path, leaf-.035, floor+y, -inset+.088, .048, .052, .10)
            fixed(brass, path, leaf-.035, floor+1.065, -inset+.142, .040, .41, .042)

    def wall(a, b, floor, top, openings=(), mat=stucco):
        path = line(a, b)
        length = hypot(b[0]-a[0], b[1]-a[1])
        def segment(u, v, n=1):
            def at(t):
                return a[0]+(b[0]-a[0])*t/length, a[1]+(b[1]-a[1])*t/length
            return line(at(u), at(v), n)
        cursor = 0
        for u, v, sill, head, kind in openings:
            if u > cursor:
                band(mat, segment(cursor, u), floor, top, -.20, 0)
            run = segment(u, v, max(1, round((v-u)/1.12)))
            if sill > 0:
                band(mat, run, floor, floor+sill, -.20, 0)
            band(mat, run, floor+head, top, -.20, 0)
            if kind in ("entry", "patio"):
                entry(run, floor+sill, head-sill, kind == "patio")
            else:
                sash(run, floor+sill, floor+head, run, obscure if kind == "privacy" else glass)
                band(cap, run, floor+sill-.064, floor+sill, -.23, .092)
            cursor = v
        if cursor < length:
            band(mat, segment(cursor, length), floor, top, -.20, 0)

    lower = (-6.55, 5.79, -4.55, 4.42, 2.77, .48)
    upper = (-5.93, 3.47, -2.40, 4.03, 1.99, .42)
    main_y, upper_y, roof_y = 3.00, 5.99, 8.91

    for level, shape, floor, roof in ((0, lower, main_y, upper_y), (1, upper, upper_y, roof_y)):
        west, east, front, back, radius, fillet = shape
        front_edge, bow, side, rear_corner, rear, west_corner, flank, front_corner = outline(shape)
        top = roof-.315
        start, stop = (-3.81, .10) if level == 0 else (-2.03, 1.62)
        straight = line((start, front), bow[0], ceil((east-radius-start)/1.22))
        turn = line(bow[-1], (east, stop), max(1, round((stop-front-radius)/1.13)))
        ribbon = straight[:-1]+bow[:-1]+turn
        mullions = straight[:-1]+bow[::3]+turn[1:]
        sill, head = floor+.73, floor+2.28
        band(stucco, ribbon, floor, sill, -.217, 0)
        band(stucco, ribbon, head, top, -.217, 0)
        sash(ribbon, sill, head, mullions)
        band(ivory, ribbon, sill-.074, sill+.008, -.219, .103)
        band(terne, ribbon, head+.056, head+.090, -.014, .181)
        band(ivory, ribbon, head+.090, head+.168, -.215, .194)
        wall(front_edge[0], (start, front), floor, top,
             ((.43, 2.55, 0, 2.36, "patio"),) if level else ())
        wall((east, stop), side[-1], floor, top,
             ((.82, 2.89, 0, 2.40, "entry"),) if not level else ((.32, 1.56, 1.05, 2.22, "privacy"),))
        wall(rear[0], rear[-1], floor, top,
             ((.54, 2.91, .90, 2.24, "window"), (4.02, 5.24, 1.13, 2.24, "privacy"))
             if level else ((.68, 3.14, .88, 2.27, "window"), (4.10, 5.99, 0, 2.34, "patio"),
                            (7.14, 9.40, 1.00, 2.25, "window")))
        wall(flank[0], flank[-1], floor, top,
             ((.39, 2.43, 1.32, 2.27, "privacy"), (3.10, 4.83, .91, 2.27, "window"))
             if level else ((.42, 2.35, 1.32, 2.27, "privacy"), (3.60, 6.42, .90, 2.27, "window")))
        for corner in (rear_corner, west_corner, front_corner):
            band(stucco, corner, floor, top, -.20, 0)
        for mat, d, low, high in ((cap, .18, top, roof-.248), (ivory, .286, roof-.248, roof-.092),
                                  (terne, .249, roof-.092, roof-.056), (cap, .228, roof-.056, roof)):
            slab(mat, shape, d, low, high, cut=True)

    # The garage threshold is below the garden terraces, with a drained apron.
    base = (-6.35, 5.32, -3.97, 4.25, 2.26, .32)
    parts = outline(base)
    slab(sandstone, base, 0, 0, .13)
    slab(cap, lower, .065, 2.755, 2.866)
    slab(stucco, lower, .083, 2.866, main_y)
    for part in parts[1:]:
        band(sandstone, part, .13, 2.755, -.23, 0)
    west_pier, east_pier, face = -5.51, -.51, base[2]
    for xa, xb in ((parts[0][0][0], west_pier), (east_pier, parts[0][-1][0])):
        box(sandstone, xa, xb, .13, 2.755, face, face+.27)
    box(sandstone, west_pier, east_pier, 2.46, 2.755, face, face+.64)
    for x in (west_pier+.057, east_pier-.057):
        m.box(cap, (x, 1.285, face+.232), (.114, 2.345, .56))
    box(cap, west_pier, east_pier, 2.372, 2.46, face-.051, face+.54)
    xa, xb, door_z = west_pier+.111, east_pier-.111, face+.48
    box(walnut, xa, xb, .131, 2.374, door_z, door_z+.11)
    for i in range(18):
        x = xa+i*(xb-xa)/18
        box(cedar, x+.007, x+(xb-xa)/18-.007, .153, 1.937, door_z-.040, door_z+.002)
    for y in (.662, 1.178, 1.690):
        m.box(walnut, ((xa+xb)/2,y,door_z-.045), (xb-xa,.021,.014))
    for i in range(8):
        x = xa+i*(xb-xa)/8
        box(obscure, x+.033, x+(xb-xa)/8-.033, 2.012, 2.291, door_z-.038, door_z-.011)
    for x in (xa+.22, xb-.22):
        m.box(brass, (x, .77, door_z-.076), (.152, .032, .077))
    box(walnut, west_pier+.113, east_pier-.113, .060, .131, face-.04, door_z+.08)

    def grade(x0, x1, z0, z1, y0, y1, mat):
        p = [(x0, .003, z0), (x1, .003, z0), (x1, .003, z1), (x0, .003, z1)]
        q = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z1), (x0, y1, z1)]
        m.quad(mat, *reversed(q))
        m.quad(mat, *p)
        for i in range(4):
            m.quad(mat, p[i-1], q[i-1], q[i], p[i])

    for z0, z1, y0, y1 in ((-7.49, -6.31, .035, .292), (-6.31, -4.20, .292, .095),
                            (-4.20, face+.50, .095, .135)):
        grade(west_pier-.18, east_pier+.18, z0, z1, y0, y1, cap)
    box(frame, west_pier+.015, east_pier-.015, .096, .112, -4.246, -4.139)
    for i in range(29):
        x = west_pier+.12+i*(east_pier-west_pier-.24)/28
        m.quad(nickel,(x-.017,.120,-4.240),(x-.017,.120,-4.145),
               (x+.017,.120,-4.145),(x+.017,.120,-4.240))
        m.quad(nickel,(x-.017,.112,-4.240),(x-.017,.120,-4.240),
               (x+.017,.120,-4.240),(x+.017,.112,-4.240))
    for x in (west_pier-.287, east_pier+.287):
        grade(x-.115, x+.115, -7.46, face, .146, .73, sandstone)
        a = (x, .170, -7.46)
        m.beam(cap, a, (x, .754, face), .274, .055)
    m.box(frame, (-6.12, 1.89, face-.046), (.33, .41, .095))
    m.sign("27", (-6.12, 1.90, face-.098), .257, .219, color="#e7d9b8")

    # Successive cut-and-fill terraces leave a daylit slot below the entry bridge.
    def terrace(poly, y, planted=True):
        m.prism(sandstone, poly, 0, y-.10)
        m.prism(cap, poly, y-.10, y)
        if planted:
            cx, cz = (sum(p[k] for p in poly)/len(poly) for k in (0, 1))
            inner = [(cx+(x-cx)*.88, cz+(z-cz)*.84) for x, z in poly]
            m.prism(earth, inner, y, y+.026)

    terrace([(-.18, -5.24), (2.12, -5.47), (4.44, -4.59), (4.72, -3.08),
             (3.44, -3.44), (2.47, -3.955), (-.18, -3.955)], .65)
    terrace([(6.12,-4.23), (7.36,-4.64), (8.63,-4.67), (8.63,-2.62), (6.59,-2.38)], .61)
    terrace([(6.63,-2.38), (8.63,-2.62), (8.63,-.93), (7.12,-.66)], 1.34)
    terrace([(7.19,-.66), (8.63,-.93), (8.63,.69), (7.49,.96)], 2.09)
    high_bank = [(8.32,.68), (10.02,.68), (10.02,4.90), (9.74,5.17), (8.32,5.17)]
    terrace(high_bank, main_y, False)
    rear_bank = [(-6.20,4.205), (8.35,4.205), (8.35,5.17), (-5.88,5.17), (-6.20,4.91)]
    terrace(rear_bank, main_y-.017, False)
    tread_width = .311
    for i in range(17):
        z, y = .68-(17-i)*tread_width, (i+1)*main_y/17
        box(sandstone, 8.64, 10.02, 0, y-.052, z, z+tread_width)
        box(cap, 8.62, 10.04, y-.052, y, z-.026, z+tread_width)
        if i in (0, 4, 8, 12, 16):
            m.cyl(terne, (9.94, y+.444, z+.123), .034, .896, 10)
    for h in (.48, .917):
        m.beam(nickel, (9.94, main_y/17+h, .68-17*tread_width+.123),
               (9.94, main_y+h, .68-tread_width+.123), .048 if h < .6 else .067)
    z0, z1 = .82, 3.08
    bridge = [(5.66,z0), (8.52,z0+.12), (8.52,z1-.12), (5.66,z1)]
    m.prism(terne, bridge, 2.77, 2.82)
    m.prism(cap, bridge, 2.82, main_y)
    for z in (z0+.32, z1-.32):
        box(frame, 5.59, 8.55, 2.63, 2.781, z-.065, z+.065)
    canopy = (5.66, 6.46, .71, 3.19, .40, .19)
    slab(cedar, canopy, 0, 5.394, 5.45)
    slab(ivory, canopy, .042, 5.45, 5.55)
    m.cyl(frame, (6.03, 5.354, 1.14), .121, .084, 16)
    m.cyl(opal, (6.03, 5.291, 1.14), .100, .043, 16)

    # Both exposed roofs are walkable. Two real return flights lead all the way
    # from the house to the small companionway on the upper sun deck.
    for floor, above in ((main_y, upper_y), (upper_y, roof_y)):
        rise, run, start = (above-floor)/18, .278, .05
        landing = start+run*9
        for i in range(9):
            for left, right, z, y in ((-5.384, -4.327, start+i*run, floor+(i+1)*rise),
                                      (-4.246, -3.185, start+(8-i)*run, floor+(i+10)*rise)):
                box(cedar, left, right, y-.103, y, z-.012, z+run+.004)
        box(cedar, -5.384, -3.185, floor+9*rise-.14, floor+9*rise, landing, 3.27)
        for x, reverse in ((-4.354, False), (-4.219, True)):
            lo, hi = (above, floor+9*rise) if reverse else (floor, floor+9*rise)
            for t in (0, .48, 1):
                y, z = lo+(hi-lo)*t, start+(landing-start)*t
                m.box(frame, (x, y+.44, z), (.045, .88, .045))
            m.beam(cedar, (x, lo+.90, start), (x, hi+.90, landing), .062)
        for x in (-5.29, -4.44):
            m.beam(walnut, (x, floor+.03, start), (x, floor+9*rise-.11, landing), .076, .135)
        for x in (-4.13, -3.30):
            m.beam(walnut, (x, above-.105, start), (x, floor+9*rise-.12, landing), .076, .135)

    cabin = (-5.62, -2.93, -1.37, 3.48, .26, .18)
    front, corner, side, corner2, back, corner3, west, corner4 = outline(cabin)
    ceiling, cy, cx, radius = roof_y+2.18, roof_y+1.27, -4.30, .423
    xa, xb, z = front[0][0], front[-1][0], cabin[2]
    for sign, edge in ((-1, roof_y), (1, ceiling)):
        arch = [(cx+radius*cos(pi*i/20), cy+sign*radius*sin(pi*i/20)) for i in range(21)]
        m.profile(stucco, [(xa, edge), (xb, edge), (xb, cy)]+arch+[(xa, cy)], z, z+.18)
    ring = [(cos(tau*i/32), sin(tau*i/32)) for i in range(32)]
    m.profile(obscure, [(cx+.379*x, cy+.379*y) for x, y in ring], z+.049, z+.079)
    for i, (x, y) in enumerate(ring):
        x1, y1 = ring[(i+1) % len(ring)]
        for mat, r0, z0, r1, z1 in ((brass, .460, z+.002, .449, z-.035),
                                     (brass, .449, z-.035, .363, z-.033),
                                     (frame, .363, z-.033, .372, z+.063)):
            m.quad(mat, (cx+r0*x, cy+r0*y, z0), (cx+r1*x, cy+r1*y, z1),
                   (cx+r1*x1, cy+r1*y1, z1), (cx+r0*x1, cy+r0*y1, z0))
    m.box(nickel, (cx, cy-.055, z+.026), (.715, .029, .044))
    for part in (corner, corner2, back, corner3, west, corner4):
        band(stucco, part, roof_y, ceiling, -.18, 0)
    start_z, end_z = -1.035, -.015
    for a, b in ((side[0], (cabin[1], start_z)), ((cabin[1], end_z), side[-1])):
        band(stucco, line(a, b), roof_y, ceiling, -.18, 0)
    opening = line((cabin[1], start_z), (cabin[1], end_z))
    band(stucco, opening, roof_y+2.065, ceiling, -.18, 0)
    fixed(frame, opening, .51, roof_y+1.024, -.088, 1.015, 2.046, .110)
    fixed(clay, opening, .51, roof_y+1.021, -.037, .886, 1.954, .050)
    fixed(brass, opening, .837, roof_y+.978, .015, .104, .032, .075)
    slab(ivory, cabin, .135, ceiling, ceiling+.124)
    slab(terne, cabin, .105, ceiling+.124, ceiling+.175)
    for x in (-4.90, -3.58):
        m.cyl(terne, (x, ceiling+.269, 2.89), .144, .190, 16)
        m.cyl(nickel, (x, ceiling+.383, 2.89), .196, .059, 16, .139)

    # The rail horizontals are bent tube, continuous through the prow and corners.
    def guard(points, floor, closed=False):
        n = len(points)
        edges = list(zip(points, points[1:]+([points[0]] if closed else [])))
        lengths = [hypot(b[0]-a[0], b[1]-a[1]) for a, b in edges]
        tangents = [((b[0]-a[0])/s, (b[1]-a[1])/s) for (a, b), s in zip(edges, lengths)]
        for dy, rad, mat in ((.405, .022, nickel), (.685, .024, nickel), (1.016, .038, terne)):
            sides = 6
            rings = []
            for i, (x, z) in enumerate(points):
                u = tangents[i-1] if i or closed else tangents[0]
                v = tangents[i % len(edges)] if i+1 < n or closed else tangents[-1]
                dx, dz = u[0]+v[0], u[1]+v[1]
                length = hypot(dx, dz)
                nx, nz = dz/length, -dx/length
                miter = 1/max(.65, nx*u[1]-nz*u[0])
                rings.append([(x+rad*nx*miter*cos(tau*j/sides), floor+dy+rad*sin(tau*j/sides),
                               z+rad*nz*miter*cos(tau*j/sides)) for j in range(sides)])
            for a, b in zip(rings, rings[1:]+([rings[0]] if closed else [])):
                for j in range(sides):
                    m.quad(mat, a[j-1], a[j], b[j], b[j-1])
            if not closed:
                for j in range(1, sides-1):
                    m.tri(mat, rings[0][0], rings[0][j+1], rings[0][j])
                    m.tri(mat, rings[-1][0], rings[-1][j], rings[-1][j+1])
        distance = sum(lengths)
        bays = ceil(distance/1.43)
        i, past = 0, 0
        for j in range(bays+(0 if closed else 1)):
            s = distance*j/bays
            while i < len(edges)-1 and s > past+lengths[i]:
                past += lengths[i]
                i += 1
            x = edges[i][0][0]+tangents[i][0]*(s-past)
            z = edges[i][0][1]+tangents[i][1]*(s-past)
            for k in range(6):
                a, b = tau*k/6, tau*(k+1)/6
                p = (x+.032*cos(a),z+.032*sin(a))
                q = (x+.032*cos(b),z+.032*sin(b))
                m.quad(terne,(p[0],floor+.033,p[1]),(p[0],floor+1.018,p[1]),
                       (q[0],floor+1.018,q[1]),(q[0],floor+.033,q[1]))
            m.box(nickel, (x, floor+.031, z), (.108, .062, .108))

    ring = outline(lower)
    lower_walk = [(-5.92,-1.71), (lower[0]-.025,-1.71)]
    for part in (ring[7], ring[0], ring[1], ring[2], ring[3]):
        lower_walk.extend(point(p,.025) for p in part[:-1])
    lower_walk += [point(ring[3][-1],.025), (2.79,4.445), (2.79,4.018)]
    guard(lower_walk, upper_y)
    guard([point(p,.024) for part in outline(upper) for p in part[:-1]], roof_y, True)
    guard([(5.82,.909), (8.39,1.016)], main_y)
    guard([(8.39,2.886), (5.82,2.989)], main_y)
    guard([(9.93,.75), (9.93,4.84), (9.66,5.068), (-5.81,5.068), (-6.10,4.84),
           (-6.10,4.43)], main_y-.017)

    # Scored roof paving stays behind the projecting limestone coping.
    tile_alt = m.mat("Burnished apricot tile", "#ca967a", .74)
    for shape, y, covered in ((lower, upper_y, upper), (upper, roof_y, cabin)):
        paving = [point(p,.086) for part in outline(shape) for p in part[:-1]]
        for j in range(ceil((shape[3]-shape[2]+.20)/.575)):
            z = shape[2]-.10+j*.575
            strip = clip(clip(paving, 1, z+.009, 1), 1, z+.566, -1)
            if len(strip) < 3:
                continue
            for i in range(ceil((shape[1]-shape[0]+.72)/.575)):
                x = shape[0]-.38+i*.575+(j % 2)*.2875
                if (covered[0]+.04 < x < covered[1]-covered[4]-.59 and
                        covered[2]+.04 < z < covered[3]-.59):
                    continue
                piece = clip(clip(strip, 0, x+.009, 1), 0, x+.566, -1)
                for patch in clear_stair(piece):
                    for k in range(1,len(patch)-1):
                        sub = (patch[0], patch[k+1], patch[k])
                        m.tri(tile_alt if (i*3+j*7) % 8 < 3 else tile,
                              *((px, y+.007, pz) for px,pz in sub))

    # A striped canvas shade covers the two terrace doors; its folding bronze
    # arms return to wall pivots clear of the door swing.
    xa, xb, f = -5.37, -2.77, upper[2]
    hood = [(f+.032, upper_y+2.50), (f-.16, upper_y+2.48),
            (f-.96, upper_y+2.18), (f-1.02, upper_y+2.10), (f-1.02, upper_y+1.98)]
    for i in range(9):
        a = xa+(xb-xa)*i/9
        b = xa+(xb-xa)*(i+1)/9
        for left, right, mat in ((a, b-.060, canvas), (b-.060, b, linen)):
            for (za, ya), (zb, yb) in zip(hood, hood[1:]):
                points = [(left,ya,za), (right,ya,za), (right,yb,zb), (left,yb,zb)]
                m.quad(mat,*points)
                if za != zb:
                    m.quad(mat,*[(x,y-.020,z) for x,y,z in reversed(points)])
        for x in (a, b) if i in (0,8) else ():
            if xa < x < xb:
                continue
            m.beam(brass, (x,upper_y+1.85,f-.034), (x,upper_y+2.10,f-.98), .041)
    m.beam(cedar, (xa-.035,upper_y+2.117,f-.997), (xb+.035,upper_y+2.117,f-.997), .064)

    def lounger(x, z, yaw, upholstery):
        angle = yaw*pi/180
        def place(u, v, h):
            return (x+u*cos(angle)+v*sin(angle), roof_y+h, z-u*sin(angle)+v*cos(angle))
        for u in (-.356, .356):
            m.beam(cedar, place(u,-.76,.09), place(u,.66,.36), .068, .083)
            m.beam(cedar, place(u,-.58,.03), place(u,-.65,.32), .067)
            m.beam(cedar, place(u,.63,.03), place(u,.51,.49), .067)
            m.beam(cedar, place(u,.06,.36), place(u,.76,.98), .066)
            m.beam(cedar, place(u,-.17,.54), place(u,.47,.585), .072, .057)
            m.beam(nickel, place(u,-.14,.28), place(u,-.14,.53), .033)
        for a,b in (((-.78,.349),(-.20,.295)), ((-.20,.295),(.11,.345)),
                    ((.11,.345),(.76,.922))):
            m.beam(upholstery, place(0,*a), place(0,*b), .633, .056)
        m.beam(linen, place(0,.63,.861), place(0,.74,.959), .540, .079)
    lounger(-1.39, .87, -13, canvas)
    lounger(.42, 1.20, -8, linen)
    m.cyl(terne, (-.44,roof_y+.205,.71), .053,.392,12)
    m.cyl(cedar, (-.44,roof_y+.428,.71), .296,.056,24)
    m.cyl(terne, (-.44,roof_y+.045,.71), .199,.066,14)

    # A few furnishings give the bent panes depth when viewed from the terrace.
    for x in (-.53, 1.91):
        box(walnut, x-.09,x+.09,main_y,main_y+.26,-2.67,-1.77)
    box(cedar,-.79,2.18,main_y+.24,main_y+.40,-2.81,-1.70)
    box(clay,-.79,2.18,main_y+.40,main_y+.92,-1.88,-1.65)
    for i in range(3):
        m.box(linen,(-.30+i*.969,main_y+.498,-2.32),(.944,.18,.84))
    for x in (-.83,2.22):
        m.box(clay,(x,main_y+.58,-2.20),(.157,.44,1.14))
    m.cyl(brass,(3.14,main_y+.731,-1.53),.025,1.44,12)
    m.cyl(walnut,(3.14,main_y+.062,-1.53),.243,.11,20)
    m.cyl(linen,(3.14,main_y+1.53,-1.53),.268,.294,24,.179)
    box(cedar,-1.56,1.57,main_y+.18,main_y+.82,.97,1.38)
    for x in (-1.50,-.05,1.50):
        box(walnut,x-.045,x+.045,main_y+.78,main_y+1.99,1.04,1.365)
    for h in (1.27,1.92):
        box(cedar,-1.56,1.57,main_y+h,main_y+h+.052,1.014,1.38)
    for i in range(8):
        x = -.94+i*.099
        m.box((clay,linen,frame)[i%3],(x,main_y+1.454,1.13),(.082,.304-(i%3)*.035,.166))
    box(cedar,-.33,1.36,upper_y+.14,upper_y+.44,-.44,1.72)
    box(linen,-.35,1.38,upper_y+.44,upper_y+.65,-.47,1.70)
    box(walnut,-.46,1.49,upper_y+.18,upper_y+1.17,1.62,1.76)
    for x in (.12,.93):
        m.box(linen,(x,upper_y+.74,1.30),(.70,.17,.45))

    def agave(x, y, z, scale, phase, flowering=False):
        for i in range(14):
            angle = phase+i*2.400
            inner = i >= 9
            length = (.39 if inner else .73)*(1+.12*sin(i*1.83))
            height = (.79 if inner else .55)*(1+.14*cos(i*2.35))
            rows = []
            for t, w in ((0,.034),(.38,.115),(.74,.086),(1,0)):
                dist = length*(t**1.45)
                h = .07+height*(1.55*t-.59*t*t)
                def v(width, lift):
                    return (x+scale*(dist*cos(angle)-width*sin(angle)),y+scale*(h+lift),
                            z+scale*(dist*sin(angle)+width*cos(angle)))
                rows.append([v(-w, 0), v(0, w*.64), v(w, 0)])
            for a,b in zip(rows,rows[1:-1]):
                m.quad(sage, a[0], a[1], b[1], b[0])
                m.quad(green, a[1], a[2], b[2], b[1])
                m.quad(green, a[2], a[0], b[0], b[2])
            last, tip = rows[-2], rows[-1][0]
            for j, mat in enumerate((sage, green, green)):
                m.tri(mat, last[j], last[(j+1)%3], tip)
        if flowering:
            bloom = (.04,.036,.039,.079,.095,.102,.099,.085,.064,.043,.012)
            rings = []
            for i,r in enumerate(bloom):
                t = i/(len(bloom)-1)
                cx, cy = .76*t*t, .44+2.36*t-1.59*t*t
                vx, vy = 1.52*t, 2.36-3.18*t
                total = hypot(vx,vy)
                dx, dy = -vy/total, vx/total
                rings.append([(x+scale*(cx+dx*r*cos(a)), y+scale*(cy+dy*r*cos(a)),
                               z+scale*(.15*t+r*sin(a))) for a in [tau*j/8 for j in range(8)]])
            for i,(a,b) in enumerate(zip(rings, rings[1:])):
                for j in range(8):
                    m.quad(green if i<2 else flower, a[j-1],a[j],b[j],b[j-1])
    flower = m.mat("Foxtail agave florets", "#aaa478", .90)
    for x,y,z,s,p,spike in ((.68,.677,-4.56,.84,.35,False),(1.83,.677,-4.65,.95,1.3,True),
                             (3.45,.677,-4.24,.67,.9,False),(7.63,.636,-3.52,.83,2.2,False),
                             (7.85,1.366,-1.73,.85,.58,True),(7.94,2.116,.13,.62,.9,False)):
        agave(x,y,z,s,p,spike)
    m.cyl(clay,(1.89,roof_y+.244,2.88),.275,.476,20,.355)
    m.cyl(earth,(1.89,roof_y+.490,2.88),.319,.033,20)
    agave(1.89,roof_y+.504,2.88,.75,2.4)
