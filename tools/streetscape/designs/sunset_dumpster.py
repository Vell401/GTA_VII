"""Sunset three-yard commercial bin with folded lift sleeves and two moulded lids."""

from math import cos, radians, sin, tau


TITLE = "Контейнер для отходов Sunset"
CATEGORY = "Чистота и сервис"

CASTERS = ((-.737, -.405, 24), (.737, -.405, -17),
           (-.737, .396, -12), (.737, .396, 19))


def _rim_y(z):
    return 1.435 + .168 * z


COLLIDERS = [
    ((0, .373, -.002), (1.75, .306, 1.037), 0),
    ((0, .924, -.005), (1.794, .796, 1.138), 0),
]
for _a, _b in ((-.612, -.202), (-.202, .203), (.203, .605)):
    _mid = (_a + _b) / 2
    _high = _rim_y(_mid) + .064
    COLLIDERS.append(((0, (1.322 + _high) / 2, _mid),
                      (1.835, _high - 1.322, _b - _a), 0))
for _side in (-1, 1):
    # Separate flanges and web leave the fork opening clear all the way through.
    for _y in (.756, .992):
        COLLIDERS.append(((_side * .974, _y, -.043), (.152, .018, 1.118), 0))
    COLLIDERS.append(((_side * 1.041, .874, -.043), (.016, .22, 1.118), 0))
for _x, _z, _yaw in CASTERS:
    COLLIDERS.append(((_x, .11, _z + .017), (.098, .22, .163), _yaw))


def _band(m, material, a, b):
    for i in range(len(a)):
        m.quad(material, a[i - 1], b[i - 1], b[i], a[i])


def _pan_ring(width, front, back, corner, height):
    points = [(-width + corner, front), (width - corner, front),
              (width, front + corner), (width, back - corner),
              (width - corner, back), (-width + corner, back),
              (-width, back - corner), (-width, front + corner)]
    return [(x, height(z), z) for x, z in points]


def _shell(m, paint, dark, iron):
    sole = _pan_ring(.857, -.467, .474, .061, lambda z: .220)
    heel = _pan_ring(.875, -.484, .491, .054, lambda z: .245)
    knee = _pan_ring(.897, -.574, .564, .046, lambda z: .524)
    lip = _pan_ring(.897, -.574, .564, .046, lambda z: _rim_y(z) - .034)
    for i in range(len(sole)):
        m.tri(dark, (0, .220, 0), sole[i - 1], sole[i])
    _band(m, dark, sole, heel)
    _band(m, paint, heel, knee)
    _band(m, paint, knee, lip)

    # A folded return around the rim gives the plastic skirt a continuous seat.
    roll = _pan_ring(.922, -.596, .581, .044, lambda z: _rim_y(z) - .026)
    crest = _pan_ring(.922, -.596, .581, .044, lambda z: _rim_y(z) + .003)
    inner = _pan_ring(.875, -.551, .539, .040, lambda z: _rim_y(z) + .003)
    lining = [(x, y - .060, z) for x, y, z in inner]
    _band(m, dark, lip, roll)
    _band(m, paint, roll, crest)
    _band(m, dark, crest, inner)
    _band(m, iron, inner, lining)
    for i in range(len(lining)):
        m.tri(iron, (0, _rim_y(0) - .057, 0), lining[i], lining[i - 1])
    m.beam(dark, (0, _rim_y(-.562) - .007, -.562),
           (0, _rim_y(.549) - .007, .549), .032, .022)

    # Tapered pressings fade into each sheet, leaving the central stencil area flat.
    for face_z, direction, centers, top in (
            (-.574, -1, (-.605, .605), 1.243),
            (.564, 1, (-.632, 0, .632), 1.390)):
        for cx in centers:
            previous = None
            for y, base, land, depth in ((.524, .062, .021, 0),
                                         (.594, .109, .058, .034),
                                         (top - .082, .075, .029, .028),
                                         (top, .034, .013, 0)):
                section = [(cx + dx, y, face_z + direction * offset)
                           for dx, offset in ((-base, 0), (-land, depth),
                                              (land, depth), (base, 0))]
                if previous:
                    for j in range(3):
                        quad = (previous[j], section[j], section[j + 1], previous[j + 1])
                        m.quad(paint, *(quad if direction < 0 else quad[::-1]))
                previous = section


def _lift_sleeve(m, side, paint, dark, iron, steel):
    def ring(x0, x1, y0, y1, bevel, z):
        xy = [(x0 + bevel, y0), (x1 - bevel, y0), (x1, y0 + bevel),
              (x1, y1 - bevel), (x1 - bevel, y1), (x0 + bevel, y1),
              (x0, y1 - bevel), (x0, y0 + bevel)]
        points = [(side * x, y, z) for x, y in xy]
        return points if side > 0 else points[::-1]

    # Flared mouth, long channel and rear opening are one continuous hollow sleeve.
    outside = [ring(.896, 1.057, .736, 1.012, .012, -.605),
               ring(.896, 1.057, .736, 1.012, .012, -.578),
               ring(.896, 1.049, .747, 1.001, .009, -.516),
               ring(.896, 1.049, .747, 1.001, .009, .517)]
    throat = [ring(.903, 1.045, .747, 1.001, .007, -.605),
              ring(.905, 1.033, .765, .983, .006, -.516),
              ring(.905, 1.033, .765, .983, .006, .517)]
    for a, b, finish in zip(outside, outside[1:], (dark, paint, paint)):
        _band(m, finish, b, a)
    for a, b in zip(throat, throat[1:]):
        _band(m, iron, a, b)
    _band(m, dark, throat[-1], outside[-1])
    for i in range(len(throat[0])):
        # Abrasion is strongest on the toe and outer cheek of the guide.
        center_y = (outside[0][i][1] + outside[0][i - 1][1]) / 2
        edge = steel if center_y < .754 else iron
        m.quad(edge, outside[0][i - 1], throat[0][i - 1],
               throat[0][i], outside[0][i])

    m.box(dark, (side * .899, .865, -.017), (.015, .326, .975))
    for z in (-.391, .334):
        # Sheared triangular webs tie each pocket to the bin wall underneath.
        web = [(.893, .577), (.908, .583), (1.027, .713),
               (1.039, .747), (.893, .754)]
        m.profile(dark, [(side * x, y) for x, y in web], z - .012, z + .012)


def _lid(m, cx, polymer, rubber):
    # Section widths are measured across each corrugation. Each rib is part of the
    # continuous moulded skin, blending out before the handle and the rear hinge.
    half = .455
    section = [(-half, 0), (-.441, 0)]
    for x in (-.332, -.166, 0, .166, .332):
        section.extend(((x - .066, 0), (x - .040, .038),
                        (x + .035, .038), (x + .064, 0)))
    section.extend(((.441, 0), (half, 0)))

    rows = []
    for z, trim, deck, amplitude in (
            (-.612, .032, .013, 0), (-.592, .014, .029, 0),
            (-.539, 0, .032, 0),
            (-.411, 0, .042, 1), (.335, 0, .043, 1),
            (.437, 0, .039, .72), (.510, 0, .031, 0), (.579, .026, .016, 0)):
        row = []
        for x, rib in section:
            edge_roll = -.010 if abs(x) == half else 0
            crown = .009 * (1 - (x / half) ** 2)
            row.append((cx + x * (1 - trim / half),
                        _rim_y(z) + deck + edge_roll + crown + amplitude * rib, z))
        rows.append(row)

    for near, far in zip(rows, rows[1:]):
        for i in range(1, len(near)):
            m.tri(polymer, near[i - 1], far[i - 1], far[i])
            m.tri(polymer, near[i - 1], far[i], near[i])
    edge = (rows[0] + [row[-1] for row in rows[1:]] + rows[-1][-2::-1]
            + [row[0] for row in reversed(rows[1:-1])])
    bottom = [(x, _rim_y(z) - .010, z) for x, _, z in edge]
    _band(m, polymer, bottom, edge)
    for i in range(len(bottom)):
        m.tri(rubber, (cx, _rim_y(0) - .010, 0), bottom[i - 1], bottom[i])

    # A wrapped hand can pass below the raised grip on each leading edge.
    z = -.549
    y = _rim_y(z) + .041
    grip = [(-.118, -.010), (-.110, .019), (-.093, .045),
            (-.076, .052), (.074, .052), (.092, .047), (.112, .020),
            (.120, -.010), (.091, -.010), (.071, .030), (-.071, .030),
            (-.088, -.010)]
    m.profile(polymer, [(cx + x, y + height) for x, height in grip], z - .022, z + .023)


def _shaft(m, material, x0, x1, y, z, radius, count=10):
    left = [(x0, y + radius * cos(i * tau / count), z + radius * sin(i * tau / count))
            for i in range(count)]
    right = [(x1, py, pz) for _, py, pz in left]
    _band(m, material, right, left)
    for i in range(count):
        m.tri(material, (x0, y, z), left[i], left[i - 1])
        m.tri(material, (x1, y, z), right[i - 1], right[i])


def _caster(m, x, z, yaw, rubber, iron, steel):
    c, s = cos(radians(yaw)), sin(radians(yaw))

    def point(dx, y, dz):
        return (x + c * dx + s * dz, y, z - s * dx + c * dz)

    # The spindle trails the swivel bearing. The shoulders leave a broad flat tread.
    rings = []
    count = 12
    for dx, radius in ((-.042, .018), (-.030, .038), (-.029, .061),
                       (-.014, .084), (.014, .084),
                       (.029, .061), (.030, .038), (.042, .018)):
        rings.append([point(dx, .084 + radius * cos(i * tau / count),
                            .034 + radius * sin(i * tau / count)) for i in range(count)])
    for a, b, finish in zip(rings, rings[1:],
                             (steel, iron, rubber, rubber, rubber, iron, steel)):
        _band(m, finish, b, a)
    for direction, ring in ((-1, rings[0]), (1, rings[-1])):
        center = point(direction * .042, .084, .034)
        for i in range(count):
            cap = (center, ring[i - 1], ring[i])
            m.tri(steel, *(cap if direction > 0 else cap[::-1]))

    m.box(iron, (x, .214, z), (.135, .016, .127))
    m.cyl(steel, (x, .192, z), .039, .033, 10)
    m.box(steel, (x, .173, z), (.087, .016, .072), yaw)
    # The pressed cheeks terminate just above the tyre contact patch.
    plate = [(-.034, .176), (-.033, .146), (.006, .069), (.020, .059),
             (.043, .059), (.057, .076), (.056, .092), (.030, .160), (.024, .176)]
    for side in (-1, 1):
        a = [point(side * .033, y, dz) for dz, y in plate]
        b = [point(side * .041, y, dz) for dz, y in plate]
        if side > 0:
            a, b = b, a
        _band(m, steel, b, a)
        for i in range(len(a)):
            m.tri(steel, point(side * .041 if side > 0 else side * .033, .105, .017),
                  a[i], a[i - 1])
            m.tri(steel, point(side * .033 if side > 0 else side * .041, .105, .017),
                  b[i - 1], b[i])


def _markings(m, dark, primer, steel, ochre):
    # A worn fleet stencil and the setting-sun device occupy one small clear panel.
    z = -.576
    cx, cy = -.221, .949
    for lo, hi in ((0, .016), (.023, .039), (.046, .059)):
        half_lo = (.063 ** 2 - lo ** 2) ** .5
        half_hi = (.063 ** 2 - hi ** 2) ** .5
        m.quad(ochre, (cx - half_lo, cy + lo, z), (cx - half_hi, cy + hi, z),
               (cx + half_hi, cy + hi, z), (cx + half_lo, cy + lo, z))
    m.sign("SUNSET", (.008, .984, z), .270, .065, color="#e2debc")
    m.sign("LB   037", (-.046, .924, z), .157, .031, color="#e2debc")

    # Short contact marks stay on the lip edges and lower rubbed corner of the shell.
    for x, width in ((-.718, .074), (-.614, .040), (.543, .048)):
        y = _rim_y(-.596)
        m.quad(steel, (x, y - .006, -.5968), (x + width * .23, y - .002, -.5968),
               (x + width, y, -.5968), (x + width * .81, y - .004, -.5968))
    for x, y, width, height in ((-.795, .606, .114, .014), (-.759, .588, .043, .009),
                                (.756, .569, .058, .009)):
        m.quad(primer, (x, y, -.575), (x + width * .16, y + height, -.575),
               (x + width, y + height * .42, -.575), (x + width * .79, y + .001, -.575))

    # On a narrow service lane the sleeve cheeks rub first, before the body paint.
    for side, z, y, length, height, finish in (
            (1, -.436, .817, .116, .011, primer), (1, -.414, .823, .044, .005, steel),
            (1, .331, .937, .052, .006, primer), (-1, -.318, .923, .082, .009, primer),
            (-1, .246, .809, .103, .007, steel)):
        x = side * 1.050
        patch = [(x, y, z), (x, y + height, z + .01),
                 (x, y + height * .55, z + length), (x, y + .001, z + length * .82)]
        m.quad(finish, *(patch if side > 0 else patch[::-1]))

    # A threaded washout plug is accessible from the rear kick pan.
    x, y, z = .709, .355, .491 + (.564 - .491) * (.355 - .245) / (.524 - .245)
    for radius, front, back, finish, count in ((.040, -.015, .012, dark, 12),
                                               (.024, .011, .023, steel, 6)):
        ring = [(x + radius * cos(i * tau / count), y + radius * sin(i * tau / count))
                for i in range(count)]
        m.profile(finish, ring, z + front, z + back)


def build(m):
    paint = m.mat("Sunset cypress enamel", "#4b7560", .48, .34)
    dark = m.mat("Sunset rolled green steel", "#365747", .57, .41)
    polymer = m.mat("Sunset graphite polyethylene", "#38403e", .64)
    rubber = m.mat("Sunset tyre rubber", "#282d2c", .86)
    iron = m.mat("Sunset dark hot rolled iron", "#444c47", .64, .48)
    steel = m.mat("Sunset worn zinc and steel", "#96988c", .45, .68)
    primer = m.mat("Sunset exposed oxide primer", "#775c49", .80, .16)
    ochre = m.mat("Sunset faded ochre stencil", "#d0aa69", .74)

    _shell(m, paint, dark, iron)
    for side in (-1, 1):
        _lift_sleeve(m, side, paint, dark, iron, steel)
        _lid(m, side * .465, polymer, rubber)
    pin_y, pin_z = _rim_y(.570) + .017, .600
    _shaft(m, steel, -.920, .920, pin_y, pin_z, .013)
    for x in (-.897, 0, .897):
        m.beam(dark, (x, pin_y - .082, .562), (x, pin_y, pin_z), .035, .034)
        _shaft(m, dark, x - .022, x + .022, pin_y, pin_z, .023)
    for x in (-.775, -.167, .167, .775):
        m.beam(polymer, (x, _rim_y(.538) + .022, .538),
               (x, pin_y, pin_z), .099, .030)
        _shaft(m, polymer, x - .051, x + .051, pin_y, pin_z, .025)

    for x, z, yaw in CASTERS:
        _caster(m, x, z, yaw, rubber, iron, steel)
    _markings(m, dark, primer, steel, ochre)
