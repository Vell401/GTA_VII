"""Removable quay bollard with a flush bayonet socket and a cast lifting eye."""

from math import atan2, cos, hypot, pi, sin, tau


TITLE = "Съёмный столбик Harbor"
CATEGORY = "Дорога и парковка"

COLLIDERS = [
    ((0, .077, 0), (.150, .154, .150), 0),
    ((0, .3655, 0), (.141, .423, .141), 0),
    ((0, .669, 0), (.150, .184, .150), 0),
    ((0, .804, 0), (.148, .086, .100), 0),
    ((0, .877, 0), (.196, .060, .090), 0),
]


def _radial(angle, radius, y):
    return radius * sin(angle), y, -radius * cos(angle)


def _join(m, material, a, b):
    for i in range(len(a)):
        j = (i + 1) % len(a)
        m.quad(material, a[i], b[i], b[j], a[j])


def _turn(m, rows, sides=20):
    """Round horizontal sections, including the shoulders facing up or down."""
    angles = [tau*i / sides for i in range(sides)]
    for (r, y, material), (s, h, _) in zip(rows, rows[1:]):
        slope = hypot(h-y, s-r)
        normals = [_radial(angle, (h-y)/slope, (r-s)/slope) for angle in angles]
        a = [_radial(angle, r, y) for angle in angles]
        b = [_radial(angle, s, h) for angle in angles]
        for i in range(sides):
            j = (i + 1) % sides
            m._face(material, (a[i], b[i], b[j], a[j]),
                    normals=(normals[i], normals[i], normals[j], normals[j]))


def _receiver(m, iron, zinc, dark):
    # The only permanently mounted part is the thin plate. Its two clearance
    # notches run through the inner lip, leaving the spigot visible in the bore.
    sides = 32
    angles = [tau*i / sides for i in range(sides)]
    inner = [.0775 + .010 * max(0, 1 - max(0, abs(cos(a))-.133) / .125)
             for a in angles]
    ground = [_radial(a, .132, 0) for a in angles]
    rim = [_radial(a, .1295, .0028) for a in angles]
    opening = [_radial(a, r, .0028) for a, r in zip(angles, inner)]
    floor = [_radial(a, r-.0018, .0005) for a, r in zip(angles, inner)]
    _join(m, zinc, ground, rim)
    _join(m, zinc, opening, floor)
    _join(m, dark, floor, [_radial(a, .068, .0005) for a in angles])

    # Split the machined face around each countersink. Its screws sit below the
    # plane of the rim, so a wheel crossing the empty sleeve would meet no head.
    for sector in range(8):
        middle = sector * sides // 8
        half = sides // 16
        indices = [(middle+j) % sides for j in range(-half, half+1)]
        if sector % 2 == 0:
            for i, j in zip(indices, indices[1:]):
                m.quad(iron, rim[i], opening[i], opening[j], rim[j])
            continue
        cx, _, cz = _radial(angles[middle], .105, 0)
        outline = [rim[i] for i in reversed(indices)]
        outline.append(_radial(angles[indices[0]], .104, .0028))
        outline.extend(opening[i] for i in indices)
        outline.append(_radial(angles[indices[-1]], .104, .0028))
        directions = [(x-cx, z-cz) for x, _, z in outline]
        directions = [(x/hypot(x, z), z/hypot(x, z)) for x, z in directions]

        def bolt_ring(radius, level):
            return [(cx + radius*x, level, cz + radius*z) for x, z in directions]

        bore = bolt_ring(.0086, .0028)
        seat = bolt_ring(.0066, .0013)
        head = bolt_ring(.0060, .0022)
        for material, a, b in ((iron, outline, bore), (zinc, bore, seat), (dark, seat, head)):
            for i in range(len(a)):
                j = (i + 1) % len(a)
                m.quad(material, a[i], a[j], b[j], b[i])
        # Clip both lands of the slotted screw head out of the same top face.
        angle = sector * .81
        across = [(x-cx)*cos(angle) + (z-cz)*sin(angle) for x, _, z in head]
        for sign in (-1, 1):
            land = []
            for i, p in enumerate(head):
                j = i-1
                u, v = across[j]*sign - .00063, across[i]*sign - .00063
                if (u > 0) != (v > 0):
                    land.append(tuple((v*a-u*b)/(v-u) for a, b in zip(head[j], p)))
                if v > 0:
                    land.append(p)
            m._face(zinc, land)
        m._face(dark, bolt_ring(.0061, .00148))


def _shaft(m, paint):
    # Broad flutes are pressed into the eight flats. Each flute narrows and
    # climbs back into the parent metal at both ends.
    levels = ((.139, .0740, 0, .60), (.182, .0711, .0006, .60), (.213, .0708, .0053, 1),
              (.521, .0699, .0053, 1), (.548, .0702, .0021, .78),
              (.565, .0711, 0, .65), (.587, .0720, 0, .60))
    rows = []
    for y, apothem, depth, width in levels:
        ring = []
        section = ((-22.5, 0), (-17*width, 0), (-11*width, 1),
                   (11*width, 1), (17*width, 0))
        for face in range(8):
            for offset, recess in section:
                delta = offset * pi / 180
                r = (apothem - depth*recess) / cos(delta)
                if offset == -22.5:
                    r -= .0014
                ring.append(_radial(face*tau/8 + delta, r, y))
        rows.append(ring)
    for a, b in zip(rows, rows[1:]):
        _join(m, paint, a, b)


def _lens(m, lens, edge, low, high):
    # Four curved, individually bevelled lenses fit between the retaining ribs.
    for section in range(4):
        mid = tau*section / 4
        rows = []
        for level, radius, spread in ((low, .0743, .686),
                                      (low+.003, .0793, .722), (high-.003, .0793, .722),
                                      (high, .0743, .686)):
            rows.append([_radial(mid + spread*(j/3-1), radius, level) for j in range(7)])
        for a, b in zip(rows, rows[1:]):
            for i in range(6):
                m.quad(lens, a[i], b[i], b[i+1], a[i+1])
        # Close the two exposed end returns in the narrow gaps between lenses.
        for i, forward in ((0, False), (-1, True)):
            side = [row[i] for row in rows]
            m._face(edge, side if forward else side[::-1])


def _lock(m, iron, paint, brass, zinc, dark):
    # A shrouded cylinder rides on the removable shoe above the exposed spigot.
    # Its carrier sinks into the casting, including at the edges of its oval pad.
    directions = [(cos(tau*i/16), sin(tau*i/16)) for i in range(16)]

    def oval(rx, ry, z):
        return [(x*rx, .095 + y*ry, z) for x, y in directions]

    surfaces = ((.027, .036, -.063, paint), (.033, .040, -.077, iron),
                (.031, .039, -.086, iron), (.027, .034, -.090, paint),
                (.020, .020, -.0908, zinc), (.0173, .0173, -.0924, dark),
                (.0159, .0159, -.0918, brass), (.0144, .0144, -.0944, brass),
                (.0022, .0081, -.0944, iron), (.0017, .0076, -.0904, dark))
    rings = [oval(rx, ry, z) for rx, ry, z, _ in surfaces]
    for row, a, b in zip(surfaces, rings, rings[1:]):
        _join(m, row[-1], a, b)
    m._face(dark, rings[-1][::-1])


def _seal(m, iron, brass):
    # The small foundry shield is bedded on the front flat. A beacon and two
    # coursed wave crests form the port stamp in shallow relief.
    outline = [(-.022, .426), (-.017, .431), (.017, .431), (.022, .426),
               (.022, .401), (.016, .391), (0, .383), (-.016, .391), (-.022, .401)]
    rings = [[(x*sx, .408 + (y-.408)*sy, z) for x, y in reversed(outline)]
             for sx, sy, z in ((1, 1, -.0628), (1, 1, -.0719),
                               (.93, .92, -.0738), (.78, .78, -.0747))]
    for surface, a, b in zip((iron, iron, brass), rings, rings[1:]):
        _join(m, surface, a, b)
    m._face(iron, rings[-1][::-1])
    mark = [(-.007, .403), (-.004, .415), (-.006, .416), (-.006, .419),
            (0, .423), (.006, .419), (.006, .416), (.004, .415), (.007, .403)]
    m.profile(brass, mark, -.0762, -.0744)
    wave = [(-.013, .400), (-.006, .402), (.004, .399), (.013, .402),
            (.012, .399), (.004, .396), (-.006, .399), (-.012, .397)]
    m.profile(brass, wave, -.0762, -.0744)


def _crown(m, iron, rubbed):
    # The hand can pass right through the rounded eye. The crown broadens above
    # the grip like a little quay cleat and draws in again at the neck.
    left = ((0, .907), (-.049, .905), (-.081, .899), (-.102, .888),
            (-.110, .877), (-.111, .866), (-.106, .858), (-.095, .852),
            (-.087, .835), (-.081, .813), (-.069, .792), (-.059, .774),
            (-.047, .757), (0, .753))
    outline = list(left) + [(-x, y) for x, y in reversed(left[1:-1])]
    angles = [atan2((y-.851)/.059, x/.109) for x, y in outline]

    def depth(y):
        return .047 + .011*max(0, min(1, (.846-y)/.085))

    def outside(scale, inset, side):
        return [(x*scale, .843 + (y-.843)*scale, side*(depth(y)-inset))
                for x, y in outline]

    def aperture(rx, ry, inset, side):
        points = []
        for a in angles:
            c, s = cos(a), sin(a)
            x = rx * (1 if c >= 0 else -1) * abs(c)**.76
            y = .851 + ry * (1 if s >= 0 else -1) * abs(s)**.78
            points.append((x, y, side*(depth(y)-inset)))
        return points

    back = outside(.947, 0, 1)
    front_mouth = aperture(.064, .028, 0, -1)
    near_throat = aperture(.0585, .023, .009, -1)
    far_throat = aperture(.0585, .023, .009, 1)
    rear_mouth = aperture(.064, .028, 0, 1)
    rings = (back, outside(.984, .003, 1), outside(1, .010, 1),
             outside(1, .010, -1), outside(.984, .003, -1), outside(.947, 0, -1),
             front_mouth, near_throat, far_throat, rear_mouth, back)
    for band, (a, b) in enumerate(zip(rings, rings[1:])):
        for i in range(len(outline)):
            j = (i + 1) % len(outline)
            # Only the underside of the grip has been burnished by use.
            worn = 6 <= band <= 8 and near_throat[i][1] > .864 and near_throat[j][1] > .864
            m.quad(rubbed if worn else iron, a[i], b[i], b[j], a[j])


def build(m):
    paint = m.mat("Harbor deep petrol enamel", "#38636a", .46, .26)
    iron = m.mat("Harbor graphite cast iron", "#435353", .61, .47)
    dark = m.mat("Harbor socket and seal", "#293535", .78, .22)
    zinc = m.mat("Harbor weathered nickel steel", "#95a198", .43, .71)
    rubbed = m.mat("Harbor burnished iron", "#657672", .39, .63)
    brass = m.mat("Harbor silicon bronze", "#b69866", .39, .67)
    ivory = m.mat("Harbor pearl reflector", "#f0e2bc", .33, .10, emission=.055)
    amber = m.mat("Harbor amber reflector", "#e7a24f", .33, .12, emission=.045)

    _receiver(m, iron, zinc, dark)
    _turn(m, ((.0710, .0004, zinc), (.0710, .017, zinc), (.0734, .021, zinc),
              (.0734, .031, dark), (.0722, .038, iron),
              (.0785, .043, iron), (.0800, .049, paint), (.0784, .128, paint),
              (.0808, .135, iron), (.0808, .147, iron), (.0788, .152, paint),
              (.0716, .152, paint)))
    _lock(m, iron, paint, brass, zinc, dark)
    _shaft(m, paint)
    _seal(m, iron, brass)
    _turn(m, ((.0690, .575, paint), (.0770, .575, paint), (.0805, .581, iron),
              (.0805, .588, iron), (.0756, .594, paint), (.0756, .636, iron),
              (.0783, .639, iron), (.0756, .644, paint), (.0756, .708, paint),
              (.0835, .716, iron), (.0835, .727, iron), (.0715, .734, paint),
              (.0648, .748, iron), (.0704, .766, iron), (.0704, .772, iron),
              (.0610, .775, iron), (.0400, .775, iron)))
    _lens(m, amber, iron, .607, .626)
    _lens(m, ivory, iron, .647, .704)
    _crown(m, iron, rubbed)
