"""Embarcadero. A bronze grip sits in forked castings above marine steel rods."""

from math import cos, hypot, pi, sin, tau


TITLE = "Перила набережной Embarcadero"
CATEGORY = "Ограждения и озеленение"
SNAP_X = 2.80

# The joint falls midway between full posts. Each terminal carries one cheek
# of a rod guide. Two cheeks at a joint have the width of the midspan guide.
POSTS = (-SNAP_X / 4, SNAP_X / 4)
END = SNAP_X / 2 - .0008
GRIP_Y = 1.070
GRIP_Z = -.035
ROD_Z = .012

# Height, tube radius, half-length of the pressed socket in the casting.
RODS = ((.105, .017, .079), (.223, .009, .056), (.341, .009, .052),
        (.459, .009, .048), (.577, .009, .046), (.695, .009, .045),
        (.813, .009, .052), (.931, .012, .102))

COLLIDERS = [
    ((0, GRIP_Y, GRIP_Z), (2 * END, .060, .067), 0),
    # The closely spaced infill stops a walking capsule throughout this span.
    ((0, .518, ROD_Z), (2 * END, .860, .030), 0),
]
for _x in POSTS:
    COLLIDERS.extend([
        ((_x, .018, 0), (.194, .036, .230), 0),
        ((_x, .443, .010), (.081, .816, .076), 0),
        ((_x, .957, -.017), (.212, .204, .060), 0),
    ])


OCTAGON = ((-1, -.62), (-.68, -1), (.68, -1), (1, -.62),
           (1, .62), (.68, 1), (-.68, 1), (-1, .62))
FLAT_BAR = ((-1, -1), (1, -1), (1, 1), (-1, 1))
# A raised bead on the pavement and water faces is part of the cast section.
FLUTED = ((-1, -.60), (-.65, -.82), (-.26, -.82), (-.15, -1), (.15, -1),
          (.26, -.82), (.65, -.82), (1, -.60), (1, .60), (.65, .82),
          (.26, .82), (.15, 1), (-.15, 1), (-.26, .82), (-.65, .82), (-1, .60))


def _casting(m, material, stations, outline=OCTAGON, close_bottom=True, close_top=True):
    rings = [[(x + u * width, y, z + v * depth) for u, v in outline]
             for y, x, z, width, depth in stations]
    for low, high in zip(rings, rings[1:]):
        for i in range(len(outline)):
            j = (i + 1) % len(outline)
            m.quad(material, low[i], high[i], high[j], low[j])
    for ring, station, bottom in ((rings[0], stations[0], True),
                                  (rings[-1], stations[-1], False)):
        if (bottom and not close_bottom) or (not bottom and not close_top):
            continue
        y, x, z = station[:3]
        for i, point in enumerate(ring):
            following = ring[(i + 1) % len(ring)]
            a, b = (point, following) if bottom else (following, point)
            m.tri(material, (x, y, z), a, b)


def _turned_bar(m, y, z, stations, sides, oval=1):
    """Turn section changes and socket collars in the same continuous skin."""
    circle = [(cos(tau * i / sides), sin(tau * i / sides)) for i in range(sides)]
    rings = [[(x, y + radius * c, z + oval * radius * s) for c, s in circle]
             for x, radius, _ in stations]
    for k, ((a, ra, material), (b, rb, _)) in enumerate(zip(stations, stations[1:])):
        slope = (ra - rb) / (b - a)
        normals = []
        for c, s in circle:
            length = hypot(slope, c, s / oval)
            normals.append((slope / length, c / length, s / (oval * length)))
        low, high = rings[k:k + 2]
        for i in range(sides):
            j = (i + 1) % sides
            m._face(material, (low[i], low[j], high[j], high[i]),
                    normals=(normals[i], normals[j], normals[j], normals[i]))
    for ring, (x, _, material), left in ((rings[0], stations[0], True),
                                         (rings[-1], stations[-1], False)):
        for i, point in enumerate(ring):
            following = ring[(i + 1) % sides]
            a, b = (following, point) if left else (point, following)
            m.tri(material, (x, y, z), a, b)


def _saddle(m, material, x):
    # The two lips curl partway up the grip, leaving the crown free for a hand.
    angles = [pi * (.57 + .86 * i / 8) for i in range(9)]
    rings = [[(x + edge, GRIP_Y + radius * cos(a), GRIP_Z + 1.12 * radius * sin(a))
              for a in angles]
             for radius, edge in ((.035, -.029), (.035, .029),
                                  (.0290, -.029), (.0290, .029))]
    outside_l, outside_r, inside_l, inside_r = rings
    for i in range(len(angles) - 1):
        j = i + 1
        m.quad(material, outside_l[i], outside_l[j], outside_r[j], outside_r[i])
        m.quad(material, inside_l[i], inside_l[j], outside_l[j], outside_l[i])
        m.quad(material, inside_r[i], outside_r[i], outside_r[j], inside_r[j])
    for i, left_first in ((0, True), (-1, False)):
        cap = (inside_l[i], outside_l[i], outside_r[i], inside_r[i])
        m.quad(material, *(cap if left_first else reversed(cap)))


def build(m):
    enamel = m.mat("Embarcadero tidewater enamel", "#365854", .44, .42)
    sole = m.mat("Embarcadero joint rubber", "#363f3c", .80, .04)
    bronze = m.mat("Brushed nickel bronze grip", "#c5a77c", .33, .71)
    ferrule = m.mat("Turned bronze sockets", "#9d805a", .43, .64)
    steel = m.mat("Sea weathered stainless rod", "#8d9f9f", .43, .68)
    zinc = m.mat("Matte marine fasteners", "#bcc4b9", .47, .64)

    for x in POSTS:
        _casting(m, sole, ((0, x, 0, .094, .112), (.006, x, 0, .094, .112)), close_top=False)
        _casting(m, enamel, ((.006, x, 0, .094, .112), (.010, x, 0, .097, .115),
                             (.027, x, 0, .097, .115), (.035, x, 0, .088, .106)),
                 close_bottom=False)
        for sx in (-1, 1):
            for sz in (-1, 1):
                bx, bz = x + sx * .065, sz * .077
                m.cyl(zinc, (bx, .0368, bz), .0130, .0036, 8)
                hexagon = [(bx + .0098 * cos(tau * i / 6),
                            bz + .0098 * sin(tau * i / 6)) for i in range(6)]
                m.prism(zinc, hexagon, .0385, .0465)

        _casting(m, enamel, ((.034, x, .010, .069, .074), (.047, x, .010, .074, .078),
                             (.066, x, .011, .067, .066), (.135, x, .014, .053, .051),
                             (.222, x, .015, .041, .039), (.620, x, .012, .031, .031),
                             (.755, x, .009, .031, .033), (.815, x, .005, .038, .037),
                             (.875, x, .001, .045, .038), (.892, x, 0, .040, .033)), FLUTED,
                 close_bottom=False)
        for side in (-1, 1):
            branch = ((.835, .014, .002, .021, .031), (.872, .025, 0, .023, .034),
                      (.902, .045, -.005, .021, .033), (.943, .077, -.014, .018, .029),
                      (.980, .098, -.025, .017, .025), (1.014, .104, -.033, .018, .024),
                      (1.045, .104, GRIP_Z, .024, .024))
            _casting(m, enamel, [(y, x + side * offset, z, width, depth)
                                 for y, offset, z, width, depth in branch], close_top=False)
            _saddle(m, ferrule, x + side * .104)

    # At each end the bronze lip and the rod guides finish within the module.
    # Across a repeat their rounded noses form a 1.6 mm expansion joint.
    _turned_bar(m, GRIP_Y, GRIP_Z, (
        (-END, .0288, ferrule), (-END + .0018, .0315, ferrule),
        (-END + .020, .0315, ferrule), (-END + .022, .030, bronze),
        (END - .022, .030, ferrule), (END - .020, .0315, ferrule),
        (END - .0018, .0315, ferrule), (END, .0288, ferrule)), 20, oval=1.12)

    for x, half_width in ((-END + .0065, .0058), (0, .0116), (END - .0065, .0058)):
        _casting(m, enamel, ((.093, x, ROD_Z, half_width, .014),
                             (.104, x, ROD_Z, half_width, .019),
                             (.928, x, ROD_Z, half_width, .016),
                             (.967, x, .006, half_width, .015),
                             (1.014, x, -.024, half_width, .015),
                             (1.049, x, GRIP_Z, half_width, .017)), FLAT_BAR)

    for y, radius, socket in RODS:
        stations = [(-END, radius, steel)]
        for x in POSTS:
            stations.extend(((x - socket - .004, radius, ferrule),
                             (x - socket, radius + .004, ferrule),
                             (x + socket, radius + .004, ferrule),
                             (x + socket + .004, radius, steel)))
        stations.append((END, radius, steel))
        _turned_bar(m, y, ROD_Z, stations, 6 if radius < .010 else 8)
