"""Suncrest Plaza. A folded bronze sunrise over a shallow reflecting pool."""

from math import cos, pi, radians, sin, tan, tau

from architecture.geometry import cross, normalized, subtract


TITLE = "Зеркальный бассейн Suncrest"
CATEGORY = "Парки и скверы"

X, Z = 24.0, 7.0
RIM, WATER, BED = .405, .325, .105
COPING = .70
HUB_X, HUB_Y = -1.68, 4.12

# Bearing in the front elevation and reach from the eccentric hub. The short
# western folds curl under the casting, the longest face the morning sun.
RAYS = ((-90, 3.16), (-74, 3.30), (-58, 3.68), (-43, 4.32), (-28, 5.57),
        (-14, 6.75), (0, 7.54), (13, 7.95), (25, 8.29), (36, 9.02),
        (46, 9.77), (56, 10.01), (65, 9.54), (74, 8.01), (84, 6.84),
        (96, 5.17), (110, 4.99), (125, 4.76), (140, 4.63), (155, 4.46),
        (171, 4.24), (187, 4.10), (203, 3.85), (220, 3.61), (237, 3.38),
        (254, 3.21))

# Warm recessed uplights. glTF spots point along their local -Z.
LENSES = ((-2.85, 3.65), (2.40, 3.65), (-.55, -3.65))
LIGHTS = []
for index, (x, z) in enumerate(LENSES):
    tilt = radians(56 if z > 0 else 124)
    LIGHTS.append(({"name": f"Suncrest uplight {index+1}", "translation": (x, WATER, z),
                    "rotation": (sin(tilt/2), 0, 0, cos(tilt/2))},
                   {"type": "spot", "color": (1, .71, .37), "intensity": 4.2, "range": 15,
                    "spot": {"innerConeAngle": .36, "outerConeAngle": .77}}))


def _perimeter(m, mat, inset, width, y0, y1):
    a, b = X-inset, Z-inset
    for side in (-1, 1):
        y = (y0+y1)/2
        m.box(mat, (0, y, side*(b-width/2)), (2*a, y1-y0, width))
        m.box(mat, (side*(a-width/2), y, 0), (width, y1-y0, 2*(b-width)))


def _coping(m, stone, joint, metal):
    # A recessed toe, expansion bed and continuous overflow slot sit behind
    # the individually chamfered blocks. The corner caps belong to the long run.
    _perimeter(m, joint, .071, .628, .0, .292)
    _perimeter(m, stone, .040, .616, .060, .238)
    _perimeter(m, metal, .038, .015, .212, .231)
    _perimeter(m, joint, .026, .639, .267, RIM-.014)
    for edge, length, count in ((Z, X*2, 32), (X, 2*(Z-COPING), 9)):
        step = length/count
        for side in (-1, 1):
            def at(u, y, d):
                if edge == Z:
                    return side*u, y, side*(edge-d)
                return side*(edge-d), y, -side*u

            for i in range(count):
                mid = step*(i+.5)-length/2
                a, b = mid-step/2+.005, mid+step/2-.005
                rings = []
                for y, bevel in ((.257, .019), (.276, 0), (.381, 0), (RIM, .024)):
                    rings.append([at(u, y, d) for u, d in (
                        (a+bevel, bevel), (b-bevel, bevel),
                        (b-bevel, COPING-bevel), (a+bevel, COPING-bevel))])
                for low, high in zip(rings, rings[1:]):
                    for j in range(4):
                        m.quad(stone, low[j-1], low[j], high[j], high[j-1])
                m.quad(stone, *reversed(rings[0]))
                # Set the brass flush with each slab so the two never overlap.
                for d0, d1, material in ((.024, .534, stone), (.534, .561, metal),
                                         (.561, COPING-.024, stone)):
                    m.quad(material, at(a+.024, RIM, d0), at(b-.024, RIM, d0),
                           at(b-.024, RIM, d1), at(a+.024, RIM, d1))


def _basin(m, joint, metal, glaze, lamp):
    m.box(joint, (0, (BED-.01)/2, 0), (47.16, BED-.01, 13.16))
    # Porcelain panels under the water, with a darker double border.
    for i in range(37):
        for j in range(10):
            x, z = (i-18)*1.26, (j-4.5)*1.26
            m.quad(glaze, (x-.626, BED, z+.626), (x+.626, BED, z+.626),
                   (x+.626, BED, z-.626), (x-.626, BED, z-.626))
    _perimeter(m, joint, .682, .115, BED-.02, WATER-.035)
    _perimeter(m, metal, .812, .035, BED-.006, BED+.008)
    for x, z in LENSES:
        m.cyl(joint, (x, .145, z), .232, .09, 24, .203)
        m.cyl(metal, (x, .194, z), .206, .023, 24, .188)
        m.cyl(lamp, (x, .207, z), .152, .012, 24)

    # Intersecting long wind ripples. Use the analytic slope at the vertices
    # so the sky reflection runs smoothly across the entire sheet of water.
    water = m.mat("Suncrest reflecting water", "#64acc6", .085, .42, alpha=.79)
    previous = []
    for j in range(29):
        z = (Z-COPING+.02)*(j/14-1)
        row = []
        for i in range(101):
            x = (X-COPING+.02)*(i/50-1)
            a, b = 1.7*x+2.6*z, .7*x-4.5*z
            y = WATER+.003*sin(a)+.002*sin(b)
            normal = normalized((-.0051*cos(a)-.0014*cos(b), 1, -.0078*cos(a)+.009*cos(b)))
            row.append(((x, y, z), normal))
            if i and previous:
                points, normals = zip(row[i-1], row[i], previous[i], previous[i-1])
                m._face(water, points, normals=normals)
        previous = row


def _pedestal(m, granite, bronze, gold, dark, lamp):
    # Stepped water table, shadow gap, polished plinth and the bronze shoe.
    for material, width, depth, low, high in (
            (granite, 5.42, 2.98, BED-.01, .426), (bronze, 5.31, 2.86, .426, .474),
            (dark, 5.04, 2.58, .474, .565), (lamp, 5.07, 2.61, .512, .541),
            (granite, 5.18, 2.76, .565, .905), (gold, 5.14, 2.72, .905, .943),
            (dark, 4.80, 2.38, .943, 1.032), (bronze, 4.56, 2.12, 1.032, 1.128)):
        m.box(material, (-.88, (low+high)/2, 0), (width, high-low, depth))
    m.profile(dark, ((-3.03, 1.12), (.88, 1.12), (-.89, HUB_Y), (-2.47, HUB_Y)), -.40, .40)
    m.sign("S U N C R E S T", (-.88, .738, 1.388), 2.5, .213, 180, "#ffe09f")


def _hub(m, dark, bronze, gold):
    # Turn the stepped annulus and convex boss about Z. The recess between
    # the bright turned edges leaves the centre in shadow at street level.
    section = ((1.07, 0, dark), (1.07, .82, bronze), (1.025, .94, gold),
               (.946, .99, gold), (.892, .98, dark), (.864, .91, dark),
               (.796, .91, bronze), (.753, 1.016, gold), (.704, 1.036, bronze),
               (.658, 1.012, dark), (.588, 1.09, dark), (.485, 1.18, dark),
               (.323, 1.25, dark), (.151, 1.292, dark), (0, 1.304, dark))
    for side in (-1, 1):
        def at(angle, r, depth):
            return HUB_X+r*cos(angle), HUB_Y+side*r*sin(angle), side*depth

        for i in range(48):
            a, b = i*tau/48, (i+1)*tau/48
            for (r, z, material), (s, w, _) in zip(section, section[1:]):
                points = (at(a, r, z), at(b, r, z), at(b, s, w))
                na, nb = [normalized(((w-z)*cos(t), side*(w-z)*sin(t), side*(r-s)))
                          for t in (a, b)]
                if s:
                    m._face(material, (*points, at(a, s, w)), normals=(na, nb, nb, na))
                else:
                    m._face(material, points, normals=(na, nb, (0, 0, side)))


def _fan(m, dark, bronze, gold, copper):
    # Each casting has a raised rib on both faces. The folds spread and curl
    # backwards at different rates, leaving narrow wedges of sky at the rim.
    # Profile values are transverse offset, relief, finish on the next facet.
    profile = ((-1, .09, copper), (-.86, .19, bronze), (-.22, .89, gold),
               (-.075, 1, gold), (.075, 1, gold), (.24, .83, copper),
               (.91, .16, dark), (1, .08, dark), (1, -.08, copper),
               (.79, -.23, bronze), (.14, -.92, gold), (-.08, -.96, gold),
               (-.22, -.84, copper), (-.92, -.14, dark), (-1, -.09, dark))
    angles = [a for a, _ in RAYS]
    for i, (angle, reach) in enumerate(RAYS):
        left = tan(radians((angle-angles[i-1]) % 360 * .5))
        right = tan(radians((angles[(i+1) % len(RAYS)]-angle) % 360 * .5))
        a = radians(angle)
        rows = []
        for t in (0, .21, .53, .78, .956, 1):
            r = .84+(reach-.84)*t
            flare = .965-.094*t*t
            height = .64+.23*sin(pi*t)-.19*t+.018*(reach-5)
            bend = .27*sin(a*2)*t-.10*(reach-4)*t*t
            row = []
            for u, v, _ in profile:
                radial = r-(.11+.024*reach)*t**5*abs(u)
                across = radial*flare*u*(left if u < 0 else right)
                x = HUB_X+1.12*(radial*cos(a)-across*sin(a))
                y = HUB_Y+radial*sin(a)+across*cos(a)
                row.append((x, y, bend+v*height))
            rows.append(row)
        # Smooth the light along each fold but keep sharp creases between facets.
        for j in range(len(profile)):
            normals = []
            for k, row in enumerate(rows):
                span = subtract(row[j], row[j-1])
                lo, hi = rows[max(k-1, 0)], rows[min(k+1, len(rows)-1)]
                normals.append([normalized(cross(subtract(hi[v], lo[v]), span)) for v in (j-1, j)])
            for base, tip, n0, n1 in zip(rows, rows[1:], normals, normals[1:]):
                m._face(profile[j-1][2], (base[j-1], tip[j-1], tip[j], base[j]),
                        normals=(n0[0], n1[0], n1[1], n0[1]))
        # A small peened end plate closes each tapered casting.
        center = (HUB_X+1.12*reach*cos(a), HUB_Y+reach*sin(a), bend)
        for j in range(len(profile)):
            m.tri(bronze, center, rows[-1][j], rows[-1][j-1])


def _colliders():
    boxes = [((0, BED/2, 0), (2*(X-COPING), BED, 2*(Z-COPING)), 0)]
    for side in (-1, 1):
        boxes.append(((0, RIM/2, side*(Z-COPING/2)), (2*X, RIM, COPING), 0))
        boxes.append(((side*(X-COPING/2), RIM/2, 0), (COPING, RIM, 2*(Z-COPING)), 0))
    # Use short courses instead of blocking the space beneath the outer folds.
    for y0, y1, x0, x1, depth in (
            (BED, .426, -3.59, 1.83, 2.98), (.426, .943, -3.47, 1.71, 2.76),
            (.943, 1.128, -3.28, 1.52, 2.38), (1.128, 1.60, -3.91, 3.68, 1.43),
            (1.60, 1.88, -4.62, 3.82, 1.56), (1.88, 2.8, -5.32, 5.48, 1.65),
            (2.8, 3.8, -6.01, 5.59, 1.68), (3.8, 5.4, -6.28, 6.58, 1.64),
            (5.4, 7.35, -5.62, 6.76, 1.64), (7.35, 8.54, -4.78, 6.47, 1.62),
            (8.54, 9.48, -2.96, 6.53, 1.55), (9.48, 10.74, -1.60, 5.83, 1.49),
            (10.74, 12.06, .02, 4.92, 1.39), (12.06, 12.76, 1.89, 4.63, 1.18),
            (HUB_Y-.86, HUB_Y+.86, HUB_X-.86, HUB_X+.86, 2.33)):
        boxes.append((((x0+x1)/2, (y0+y1)/2, 0), (x1-x0, y1-y0, depth), 0))
    return boxes


COLLIDERS = _colliders()


def build(m):
    stone = m.mat("Suncrest honed limestone", "#efdfbc", .61, finish="concrete")
    granite = m.mat("Suncrest green granite", "#375553", .35, finish="concrete")
    glaze = m.mat("Suncrest blue porcelain", "#71b5bc", .32)
    dark = m.mat("Suncrest oxidised bronze", "#553627", .45, .55)
    copper = m.mat("Suncrest burnished recess", "#b46525", .37, .59)
    bronze = m.mat("Suncrest cast bronze", "#e79a3d", .31, .68)
    gold = m.mat("Suncrest polished ribs", "#ffd379", .23, .71)
    lamp = m.mat("Suncrest inset light", "#ffe4ae", .32, emission=.86)
    _coping(m, stone, granite, bronze)
    _basin(m, granite, bronze, glaze, lamp)
    _pedestal(m, granite, bronze, gold, dark, lamp)
    _fan(m, dark, bronze, gold, copper)
    _hub(m, dark, bronze, gold)
