"""Coastal pedestrian lamp with a cast gooseneck and a gasketed drop lens."""

from math import cos, degrees, hypot, sin, tau


TITLE = "Фонарь Marina"
CATEGORY = "Освещение и сети"

MAST_Z = .47
DIFFUSER_CENTER = (0.0, 3.55, -.39)

COLLIDERS = [
    ((0, .04, MAST_Z), (.35, .08, .35), 0),
    ((0, .148, MAST_Z), (.247, .136, .239), 0),
    ((0, .568, MAST_Z), (.194, .704, .188), 0),
    ((0, 2.318, MAST_Z), (.126, 2.80, .126), 0),
    ((0, 3.766, .334), (.084, .18, .183), 0),
    ((0, 3.939, .122), (.077, .16, .263), 0),
    ((0, 4.026, -.158), (.070, .091, .329), 0),
    ((0, 3.921, -.374), (.081, .196, .097), 0),
    ((0, 3.582, -.39), (.449, .132, .449), 0),
    ((0, 3.710, -.39), (.307, .125, .307), 0),
    ((0, 3.802, -.39), (.151, .064, .151), 0),
]


def _band(m, mat, first, second):
    """Join two ordered rings. Single-point rings close the ends."""
    for i in range(max(len(first), len(second))):
        if len(first) == 1:
            m.tri(mat, first[0], second[i - 1], second[i])
        elif len(second) == 1:
            m.tri(mat, first[i - 1], second[0], first[i])
        else:
            m.quad(mat, first[i - 1], second[i - 1], second[i], first[i])


def _cast_base(m, mat, rows):
    # Clipped corners leave flat faces for the access cover and four anchor nuts.
    rings = []
    for y, x, z, clip in rows:
        corners = ((-x + clip, -z), (x - clip, -z), (x, -z + clip), (x, z - clip),
                   (x - clip, z), (-x + clip, z), (-x, z - clip), (-x, -z + clip))
        rings.append([(u, y, MAST_Z + v) for u, v in corners])
    _band(m, mat, [(0, rows[0][0], MAST_Z)], rings[0])
    for first, second in zip(rings, rings[1:]):
        _band(m, mat, first, second)
    _band(m, mat, rings[-1], [(0, rows[-1][0], MAST_Z)])


def _pedestal(m, concrete, post, enamel, brass, steel, rubber):
    _cast_base(m, concrete, [(0, .18, .18, .039), (.044, .18, .18, .039),
                             (.052, .172, .172, .038)])
    _cast_base(m, post, [(.052, .153, .153, .026), (.077, .153, .153, .026),
                         (.082, .148, .148, .024)])
    for x in (-.111, .111):
        for offset in (-.111, .111):
            z = MAST_Z + offset
            m.cyl(steel, (x, .085, z), .021, .006, 10)
            m.cyl(steel, (x, .097, z), .0175, .018, 6)
            m.cyl(steel, (x, .108, z), .0087, .004, 6, .0077)
    _cast_base(m, post, [(.082, .135, .129, .056), (.112, .135, .129, .056),
                         (.132, .122, .119, .051), (.202, .097, .094, .028),
                         (.867, .097, .094, .028), (.900, .092, .089, .029),
                         (.951, .071, .071, .037)])

    face = MAST_Z - .094
    door = [(-.050, .354), (.050, .354), (.063, .368), (.063, .702),
            (.046, .724), (-.046, .724), (-.063, .702), (-.063, .368)]
    m.profile(rubber, door, face - .005, face + .001)
    cover = [(x * .91, .539 + (y - .539) * .969) for x, y in door]
    m.profile(enamel, cover, face - .010, face - .004)
    for y in (.402, .672):
        m.box(post, (-.060, y, face - .009), (.015, .034, .018))
    # Quarter-turn socket and the narrow opening for a service hook.
    latch = [(.034 + .012 * cos(i * tau / 8), .626 + .012 * sin(i * tau / 8))
             for i in range(8)]
    m.profile(steel, latch, face - .014, face - .009)
    m.box(rubber, (.034, .626, face - .0145), (.012, .0028, .001))
    m.box(rubber, (.030, .443, face - .0105), (.024, .005, .001))

    m.cyl(brass, (0, .953, MAST_Z), .077, .013, 16)
    m.cyl(post, (0, .973, MAST_Z), .077, .027, 16, .070)
    m.cyl(post, (0, 2.198, MAST_Z), .070, 2.424, 20, .048)
    m.cyl(brass, (0, 3.418, MAST_Z), .060, .016, 16)
    m.cyl(post, (0, 3.566, MAST_Z), .062, .280, 16, .058)
    m.cyl(enamel, (0, 3.722, MAST_Z), .060, .032, 16, .043)


def _arm(m, mat, path, sides):
    # The oval section is perpendicular to the centreline through the entire bend.
    previous = None
    for i, (reach, y, width, thickness) in enumerate(path):
        a = path[max(0, i - 1)]
        b = path[min(i + 1, len(path) - 1)]
        dr, dy = b[0] - a[0], b[1] - a[1]
        length = hypot(dr, dy)
        ring = []
        for j in range(sides):
            angle = tau * j / sides
            edge = thickness * sin(angle) / length
            ring.append((width * cos(angle), y + dr * edge, MAST_Z - reach + dy * edge))
        if previous is None:
            _band(m, mat, [(0, y, MAST_Z - reach)], ring)
        else:
            _band(m, mat, previous, ring)
        previous = ring
    _band(m, mat, previous, [(0, path[-1][1], MAST_Z - path[-1][0])])


def _bracket(m, post):
    _arm(m, post, [
        (.006, 3.633, .047, .058), (.051, 3.662, .047, .057),
        (.117, 3.738, .045, .054), (.208, 3.840, .044, .050),
        (.318, 3.926, .042, .046), (.444, 3.993, .040, .043),
        (.562, 4.035, .039, .040), (.665, 4.052, .038, .038),
        (.739, 4.047, .036, .037), (.799, 4.025, .035, .036),
        (.836, 3.990, .034, .035), (.855, 3.940, .033, .033),
        (.860, 3.884, .033, .032),
    ], 12)
    # A shorter cast web returns to the mast, leaving a tapered opening.
    _arm(m, post, [
        (.002, 3.444, .039, .033), (.087, 3.471, .033, .028),
        (.151, 3.510, .028, .023), (.204, 3.573, .026, .021),
        (.254, 3.662, .025, .020), (.303, 3.774, .024, .021),
        (.358, 3.878, .026, .023), (.426, 3.967, .030, .027),
    ], 10)


def _head(m, enamel, brass, steel, rubber, opal):
    # A continuous section from the bottom of the pressed lens back over the rain cap.
    z = DIFFUSER_CENTER[2]
    sections = [
        (.080, 3.502, opal), (.123, 3.513, opal), (.166, 3.535, opal),
        (.192, 3.555, opal), (.207, 3.577, opal), (.212, 3.598, opal),
        (.215, 3.592, rubber), (.222, 3.592, rubber), (.230, 3.602, steel),
        (.248, 3.607, steel), (.256, 3.597, enamel), (.260, 3.600, brass),
        (.260, 3.612, brass), (.253, 3.622, enamel), (.228, 3.643, enamel),
        (.181, 3.704, enamel), (.132, 3.755, enamel), (.090, 3.779, enamel),
        (.076, 3.783, enamel), (.076, 3.799, rubber), (.093, 3.800, enamel),
        (.093, 3.809, enamel), (.078, 3.824, enamel), (.044, 3.842, enamel),
        (.044, 3.867, steel), (.050, 3.868, brass), (.050, 3.892, brass),
        (.039, 3.897, brass),
    ]
    circle = [(cos(i * tau / 32), sin(i * tau / 32)) for i in range(32)]
    lower = [(0, sections[0][1], z)]
    for radius, y, mat in sections:
        upper = [(radius * x, y, z + radius * w) for x, w in circle]
        _band(m, mat, lower, upper)
        lower = upper
    _band(m, brass, lower, [(0, sections[-1][1], z)])

    for i in range(3):
        angle = tau * (i + .31) / 3
        x, w = sin(angle), cos(angle)
        m.beam(steel, (.229 * x, 3.644, z + .229 * w),
               (.254 * x, 3.616, z + .254 * w), .029, .006)
        m.box(steel, (.255 * x, 3.611, z + .255 * w), (.031, .016, .008),
              degrees(angle))


def build(m):
    concrete = m.mat("Marina granite footing", "#98978b", .88, finish="concrete")
    post = m.mat("Marina maritime green steel", "#3b5958", .48, .39)
    enamel = m.mat("Marina celadon enamel", "#718e85", .37, .36)
    brass = m.mat("Marina weathered bronze", "#a48a63", .46, .70)
    steel = m.mat("Marina satin stainless", "#a7b3af", .36, .75)
    rubber = m.mat("Marina compressed gaskets", "#343f40", .82)
    opal = m.mat("Marina honey opal diffuser", "#ffe4b2", .35, emission=.64)
    _pedestal(m, concrete, post, enamel, brass, steel, rubber)
    _bracket(m, post)
    _head(m, enamel, brass, steel, rubber, opal)
