"""Mission dual-stream receptacle, with front service access and a folded rain visor."""

from math import atan2, cos, hypot, pi, sin, tau


TITLE = "Урна для раздельного сбора Mission"
CATEGORY = "Чистота и сервис"
COLLIDERS = [
    ((0, .073, 0), (.982, .146, .486), 0),
    ((-.487, .519, -.001), (.036, .765, .473), 0),
    ((.487, .519, -.001), (.036, .765, .473), 0),
    ((0, .588, .237), (.95, .904, .030), 0),
    ((0, .455, -.252), (.938, .637, .030), 0),
    ((0, .796, -.232), (.962, .047, .058), 0),
    ((0, 1.007, .192), (.962, .051, .094), 0),
    ((0, .905, -.017), (.068, .048, .310), 0),
    ((0, 1.207, -.008), (1.105, .055, .565), 0),
]


def rounded_rect(cx, cy, width, height, radius, steps=3):
    outline = []
    for corner, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        x = cx + sx * (width / 2 - radius)
        y = cy + sy * (height / 2 - radius)
        for j in range(steps + 1):
            angle = (corner + j / steps) * pi / 2
            outline.append((x + radius * cos(angle), y + radius * sin(angle)))
    return outline


def band(m, material, a, b):
    for i in range(len(a)):
        m.quad(material, a[i - 1], b[i - 1], b[i], a[i])


def deck_height(z):
    return .916 + .49 * z


def visor_height(z):
    return 1.224 - .115 * z


def deck_half(m, side, enamel, steel, rubber, inside):
    # Each coloured stamping reaches the cabinet seam. Cast rays against its six
    # actual outside edges so both panels meet exactly, including their corner folds.
    face = [(0, -.263), (.472, -.263), (.510, -.225),
            (.510, .219), (.472, .257), (0, .257)]
    face = [(side * x, z) for x, z in face]
    if side < 0:
        face.reverse()
    cx, cz = side * .252, -.034
    edges = []
    for (x0, z0), (x1, z1) in zip(face, face[1:] + face[:1]):
        nx, nz = z1 - z0, x0 - x1
        edges.append((nx, nz, nx * (x0 - cx) + nz * (z0 - cz)))
    angles = {round(i * tau / 32, 10) for i in range(32)}
    angles.update(round(atan2(z - cz, x - cx) % tau, 10) for x, z in face)
    rays = [(cos(angle), sin(angle)) for angle in sorted(angles)]
    outer = []
    for dx, dz in rays:
        radius = min(dist / (nx * dx + nz * dz) for nx, nz, dist in edges
                     if nx * dx + nz * dz > 1e-8)
        x, z = cx + dx * radius, cz + dz * radius
        outer.append((x, deck_height(z), z))

    recycle = side > 0
    width, length, exponent = (.178, .178, 2) if recycle else (.335, .217, 4)
    slope = hypot(1, .49)

    def aperture(spread, offset=0, level=None):
        half_x = width / 2 + spread
        half_z = (length / 2 + spread) / slope
        result = []
        for dx, dz in rays:
            radius = (abs(dx / half_x) ** exponent + abs(dz / half_z) ** exponent) ** (-1 / exponent)
            x, z = cx + dx * radius, cz + dz * radius
            result.append((x, deck_height(z) + offset if level is None else level, z))
        return result

    lip = aperture(.012)
    under = [(x, y - .011, z) for x, y, z in outer]
    for i in range(len(outer)):
        if abs(outer[i - 1][0]) + abs(outer[i][0]) > 1e-7:
            m.quad(steel, under[i - 1], outer[i - 1], outer[i], under[i])
    band(m, enamel, outer, lip)
    band(m, steel, lip, aperture(.007, .005))
    band(m, steel, aperture(.007, .005), aperture(0, .001))
    band(m, steel, aperture(0, .001), aperture(0, -.012))
    # A flared drop sleeve carries each stream into its own removable tub.
    outlet = aperture(.013, level=.708)
    band(m, inside, aperture(0, -.012), outlet)
    band(m, rubber, outlet, aperture(.017, level=.708))
    band(m, inside, aperture(.017, level=.708), aperture(.006, -.011))
    band(m, inside, aperture(.006, -.011), under)


def liner(m, cx, inside, steel):
    def section(width, depth, y):
        return [(x, y, z) for x, z in rounded_rect(cx, -.004, width, depth, .031, 2)]

    bottom = section(.358, .326, .142)
    rim = section(.423, .404, .676)
    inner_rim = section(.403, .384, .681)
    inner_bottom = section(.350, .318, .151)
    band(m, inside, bottom, section(.411, .392, .658))
    band(m, inside, section(.411, .392, .658), rim)
    band(m, steel, rim, section(.423, .404, .681))
    band(m, steel, section(.423, .404, .681), inner_rim)
    band(m, inside, inner_rim, inner_bottom)
    for i in range(len(bottom)):
        m.tri(inside, (cx, .151, -.004), inner_bottom[i], inner_bottom[i - 1])
        m.tri(inside, (cx, .142, -.004), bottom[i - 1], bottom[i])


def visor(m, enamel, metal, shadow):
    def rim(width, depth, radius, down):
        return [(x, visor_height(z) - down, z)
                for x, z in rounded_rect(0, -.007, width, depth, radius, 5)]

    underside = rim(1.102, .557, .054, .031)
    fold = rim(1.125, .579, .06, .021)
    edge = rim(1.125, .579, .06, .007)
    top = rim(1.111, .566, .056, 0)
    band(m, shadow, underside, fold)
    band(m, metal, fold, edge)
    band(m, enamel, edge, top)
    for i in range(len(top)):
        m.tri(enamel, (0, visor_height(-.007), -.007), top[i], top[i - 1])
        m.tri(shadow, (0, visor_height(-.007) - .031, -.007), underside[i - 1], underside[i])

    # Pierced triangular brackets allow light and a side view under the visor.
    outside = [(.074, deck_height(.074) - .004), (.215, deck_height(.215) - .004),
               (.236, visor_height(.236) - .030), (-.143, visor_height(-.143) - .030),
               (-.157, visor_height(-.157) - .046), (.039, 1.071)]
    opening = [(.107, 1.032), (.177, 1.070), (.189, 1.147),
               (-.068, 1.178), (-.062, 1.171), (.087, 1.088)]
    for side in (-1, 1):
        a = side * .469 - .012
        b = a + .024
        front = [(a, y, z) for z, y in outside]
        back = [(b, y, z) for z, y in outside]
        inner_a = [(a, y, z) for z, y in opening]
        inner_b = [(b, y, z) for z, y in opening]
        band(m, metal, inner_a, front)
        band(m, metal, back, inner_b)
        band(m, metal, front, back)
        band(m, metal, inner_b, inner_a)


def build(m):
    body = m.mat("Mission deep tidal enamel", "#345d55", .36, .29)
    blue = m.mat("Mission bottle blue enamel", "#286e95", .35, .29)
    grey = m.mat("Mission graphite enamel", "#525c55", .40, .26)
    ivory = m.mat("Mission fog porcelain", "#e7e5ce", .37, .23)
    steel = m.mat("Mission brushed stainless", "#a9b5b1", .35, .78)
    cast = m.mat("Mission satin cast alloy", "#768581", .48, .67)
    inside = m.mat("Mission charcoal liner", "#273433", .79, .04)
    rubber = m.mat("Mission black seals", "#202825", .85)

    # Bolted feet, an inset anchor plinth, and a wraparound stainless kick pan.
    for x in (-.356, .356):
        m.prism(rubber, rounded_rect(x, 0, .185, .386, .032), 0, .030)
    m.prism(inside, rounded_rect(0, 0, .929, .458, .042), .022, .094)
    m.prism(steel, rounded_rect(0, -.003, 1.014, .514, .045), .085, .137)

    # Folded back and sides terminate at door jambs. The front service opening
    # is 924 mm wide, so both 423 mm liners can slide out over the sill.
    case = [(.461, -.257), (.475, -.257), (.505, -.223), (.505, .216),
            (.468, .252), (-.468, .252), (-.505, .216), (-.505, -.223),
            (-.475, -.257), (-.461, -.257)]
    inner = [(x - (.009 if x > 0 else -.009), z - (.009 if z > 0 else -.009))
             for x, z in case]
    def wall(points, top):
        return [(x, deck_height(z) - .009 if top else .132, z) for x, z in points]
    low, high = wall(case, False), wall(case, True)
    low_inner, high_inner = wall(inner, False), wall(inner, True)
    for i in range(1, len(case)):
        m.quad(body, low[i - 1], high[i - 1], high[i], low[i])
        m.quad(inside, low_inner[i], high_inner[i], high_inner[i - 1], low_inner[i - 1])
        m.quad(body, high[i - 1], high_inner[i - 1], high_inner[i], high[i])
    for i in (0, -1):
        jamb = [low[i], low_inner[i], high_inner[i], high[i]]
        m.quad(body, *(jamb if i == 0 else jamb[::-1]))
    m.box(body, (0, .760, -.250), (.944, .046, .022))
    m.box(rubber, (0, .743, -.258), (.916, .010, .015))
    for side, enamel in ((1, blue), (-1, grey)):
        liner(m, side * .243, inside, steel)
        deck_half(m, side, enamel, steel, rubber, inside)
    m.beam(rubber, (0, deck_height(-.260) + .001, -.260),
           (0, deck_height(.254) + .001, .254), .006, .002)

    # The closed common service door is a separate folded panel. Its hinge
    # axis sits ahead of the jamb so the leaf can swing past the cabinet.
    m.profile(body, rounded_rect(0, .437, .937, .592, .015), -.268, -.253)
    m.profile(steel, rounded_rect(0, .181, .917, .062, .009), -.271, -.267)
    for y in (.228, .646):
        m.box(cast, (-.452, y, -.270), (.044, .079, .006))
        m.box(cast, (-.481, y, -.262), (.026, .082, .008))
        for offset, length in ((-.031, .024), (0, .035), (.031, .024)):
            m.cyl(steel, (-.472, y + offset, -.275), .009, length, 10)
    # A raised nickel cam-lock bezel surrounds the slightly recessed key socket.
    bezel, socket = [], []
    for i in range(12):
        angle = pi / 2 + i * tau / 12
        dx, dy = cos(angle), sin(angle)
        bezel.append((.423 + .0165 * dx, .398 + .0165 * dy, -.279))
        radius = .0045 / max(-dy, abs(dx) * cos(pi / 6) + dy / 2)
        socket.append((.423 + radius * dx, .398 + radius * dy, -.279))
    gasket = [(.423 + .021 * cos(i * tau / 16), .398 + .021 * sin(i * tau / 16)) for i in range(16)]
    m.profile(rubber, gasket, -.272, -.267)
    band(m, steel, [(x, y, -.271) for x, y, _ in bezel], bezel)
    band(m, steel, bezel, socket)
    band(m, cast, socket, [(x, y, -.272) for x, y, _ in socket])

    # Raised stream pictograms survive salt and abrasion; the colours match the apertures.
    for cx, enamel, label in ((.252, blue, "BOTTLES + CANS"), (-.252, grey, "LANDFILL")):
        m.profile(enamel, rounded_rect(cx, .560, .339, .205, .021), -.275, -.267)
        m.sign(label, (cx, .494, -.2765), .298, .034, color="#f4f1d9")
    def mark(cx, cy, outline, pigment=ivory, face=-.279):
        m.profile(pigment, [(cx + x, cy + y) for x, y in outline], face, face + .005)
    mark(.270, .587, [(-.019, -.041), (.019, -.041), (.022, -.037), (.022, .010),
                       (.010, .026), (.009, .044), (-.009, .044), (-.010, .026),
                       (-.022, .010), (-.022, -.037)])
    mark(.270, .637, [(-.011, -.004), (.011, -.004), (.011, .004), (-.011, .004)])
    mark(.216, .575, [(-.019, -.029), (.019, -.029), (.021, -.024), (.021, .023),
                       (.018, .029), (-.018, .029), (-.021, .023), (-.021, -.024)])
    mark(-.252, .584, [(-.023, -.038), (.023, -.038), (.029, .020), (-.029, .020)])
    mark(-.252, .584, [(-.035, .025), (.035, .025), (.035, .032), (.013, .032),
                       (.009, .040), (-.009, .040), (-.013, .032), (-.035, .032)])
    for x in (-.260, -.244):
        mark(x, .575, [(-.002, -.019), (.002, -.019), (.002, .018), (-.002, .018)],
             grey, -.280)

    # Shallow pressed ribs protect the door and stiffen the long fixed back sheet.
    for x in (-.353, -.145, .145, .353):
        m.profile(body, rounded_rect(x, .332, .020, .174, .009), -.2715, -.267)
    for x in (-.322, .322):
        m.profile(body, rounded_rect(x, .523, .036, .664, .014), .251, .258)
    visor(m, ivory, cast, inside)
