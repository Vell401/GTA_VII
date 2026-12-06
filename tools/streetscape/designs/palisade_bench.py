"""Palisade. Oiled timber over three curved saddles and pierced bronze end frames."""
from bisect import bisect_right
from math import cos, dist, hypot, sin, tau


TITLE = "Скамья Palisade"
CATEGORY = "Скамьи и отдых"

# Low feet, seat, reclining back and the two cast arms. The space in front
# of the seat stays clear all the way to its rounded lip.
COLLIDERS = [
    ((0, .418, -.056), (1.848, .076, .501), 0),
    ((0, .550, .213), (1.848, .247, .097), 0),
    ((0, .785, .282), (1.848, .235, .111), 0),
]
for _side in (-1, 1):
    COLLIDERS.append(((_side * .942, .526, -.012), (.069, .297, .476), 0))
    for _foot_z in (-.248, .243):
        COLLIDERS.append(((_side * .898, .192, _foot_z), (.095, .384, .125), 0))


# The upper face is specified in (depth, height) from the waterfall nose
# across the slightly raked seat and up through the lumbar curve.
CONTACT = (
    (-.319, .427), (-.315, .444), (-.305, .457), (-.288, .464),
    (-.257, .465), (-.155, .455), (-.039, .442), (.056, .432),
    (.098, .431), (.129, .436), (.151, .446), (.168, .462),
    (.181, .486), (.193, .526), (.200, .565), (.204, .604),
    (.212, .652), (.235, .721), (.266, .812), (.297, .908),
)


def _loft(m, mat, rings, worn=None, worn_faces=(), grain=None):
    """Closed loft with rings wound towards the last station."""
    if grain is not None:
        # The existing dock-wood texture runs along V. Unwrap the long edges
        # as one ribbon so the grain turns with each plank's rounded shoulder.
        perimeter = [grain * .263]
        ring = rings[1]
        for i, p in enumerate(ring):
            perimeter.append(perimeter[-1] + dist(p, ring[(i + 1) % len(ring)]) / .96)
    for station, (a, b) in enumerate(zip(rings, rings[1:])):
        for i in range(len(a)):
            j = (i + 1) % len(a)
            surface = worn if (station, i) in worn_faces else mat
            face = (a[i], a[j], b[j], b[i])
            if grain is None:
                m.quad(surface, *face)
            else:
                spans = (perimeter[i], perimeter[i + 1], perimeter[i + 1], perimeter[i])
                uv = [(u, p[0] / .96 + grain * .419) for p, u in zip(face, spans)]
                m._face(surface, face, uv)
    for ring in (list(reversed(rings[0])), rings[-1]):
        center = tuple(sum(axis) / len(ring) for axis in zip(*ring))
        for i, p in enumerate(ring):
            m.tri(mat, center, p, ring[(i + 1) % len(ring)])


def _casting(m, mat, x, stations, wear=None, wear_faces=()):
    # Faceted, filleted casting section; widths swell at the bearing points.
    section = ((.64, 1), (-.64, 1), (-1, .53), (-1, -.53),
               (-.64, -1), (.64, -1), (1, -.53), (1, .53))
    rings = []
    for i, (z, y, width, thick) in enumerate(stations):
        before = stations[max(0, i - 1)]
        after = stations[min(i + 1, len(stations) - 1)]
        dz, dy = after[0] - before[0], after[1] - before[1]
        length = hypot(dz, dy)
        rings.append([(x + u * width / 2, y + v * thick * dz / (2 * length),
                       z - v * thick * dy / (2 * length)) for u, v in section])
    _loft(m, mat, rings, wear, wear_faces)


def build(m):
    cedar = [m.mat(name, shade, .55, finish="wood") for name, shade in (
        ("Honey oiled hardwood", "#ba8256"), ("Quarter sawn heartwood", "#a76e48"),
        ("Sun mellowed hardwood", "#c08a60"))]
    bronze = m.mat("Palisade patinated casting", "#40534e", .48, .54)
    wear = m.mat("Hand polished bronze", "#9d8561", .35, .63)
    rail = m.mat("Dark bronze structural tube", "#374741", .55, .50)
    brass = m.mat("Satin silicon bronze fasteners", "#ac916d", .41, .61)

    lengths = [0.0]
    for a, b in zip(CONTACT, CONTACT[1:]):
        lengths.append(lengths[-1] + dist(a, b))

    def point(s):
        i = min(len(CONTACT) - 2, max(0, bisect_right(lengths, s) - 1))
        t = (s - lengths[i]) / (lengths[i + 1] - lengths[i])
        a, b = CONTACT[i:i + 2]
        return a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t

    def skin(s, offset=0):
        z, y = point(s)
        za, ya = point(max(0, s - .009))
        zb, yb = point(min(lengths[-1], s + .009))
        dz, dy = zb - za, yb - ya
        length = hypot(dz, dy)
        return z - offset * dy / length, y + offset * dz / length

    def head(x, s):
        # A flush carriage bolt. Its edge seats on the timber at any rake.
        around = []
        for i in range(8):
            angle = tau * i / 8
            u, v = cos(angle), -sin(angle)
            z, y = skin(s + .0065 * v, .0003)
            around.append((x + .0065 * u, y, z))
        z, y = skin(s, .0020)
        for i in range(8):
            m.tri(brass, (x, y, z), around[i], around[(i + 1) % 8])

    count = 14
    gap = .008
    pitch = (lengths[-1] + gap) / count
    width = pitch - gap
    order = (1, 0, 0, 2, 0, 1, 0, 2, 0, 1, 2, 0, 0, 1)
    for index in range(count):
        s = index * pitch
        # Broad contact face, eased long edges and a shallow chamfer on both ends.
        outline = [(0, -.009), (.003, -.003), (.008, 0), (width * .5, 0),
                   (width - .007, 0), (width - .002, -.003), (width, -.008),
                   (width, -.030), (width - .004, -.034), (.005, -.034), (0, -.029)]
        profile = [skin(s + u, v) for u, v in outline]
        zc = sum(p[0] for p in profile) / len(profile)
        yc = sum(p[1] for p in profile) / len(profile)
        rings = [[(x, yc + (y - yc) * scale, zc + (z - zc) * scale)
                  for z, y in profile] for x, scale in (
                      (-.924, .89), (-.921, 1), (.921, 1), (.924, .89))]
        _loft(m, cedar[order[index]], rings, grain=index)
        for x in (-.889, .889):
            head(x, s + width / 2)

    # Three saddles carry the slats; two cross tubes carry the middle saddle.
    for x in (-.898, 0, .898):
        width = .072 if x else .043
        samples = (.068, .206, .385, .463, .500, .537, .578,
                   .620, .685, .765, .875, lengths[-1] - .023)
        thick = .040 if x else .033
        cradle = [(*skin(s, -.033 - thick / 2), width, thick) for s in samples]
        _casting(m, bronze if x else rail, x, cradle)
    for s in (.135, .440):
        z, y = skin(s, -.090)
        m.box(rail, (0, y, z), (1.849, .049, .044))

    front_leg = ((-.248, .019, .070, .076), (-.233, .071, .063, .056),
                 (-.194, .169, .051, .043), (-.168, .253, .052, .043),
                 (-.172, .305, .059, .048), (-.194, .350, .066, .059),
                 (-.231, .400, .070, .063))
    rear_leg = ((.243, .019, .070, .076), (.228, .068, .064, .058),
                (.192, .155, .053, .045), (.149, .239, .051, .044),
                (.125, .303, .057, .055), (.121, .354, .067, .066),
                (.132, .391, .070, .062))
    arch = ((-.176, .222, .045, .045), (-.142, .259, .045, .045),
            (-.097, .284, .043, .037), (-.046, .294, .042, .033),
            (.006, .292, .042, .033), (.065, .276, .043, .039),
            (.111, .250, .044, .044), (.154, .221, .046, .045))
    arm = ((-.193, .340, .050, .054), (-.206, .453, .041, .041),
           (-.239, .552, .044, .038), (-.258, .606, .049, .038),
           (-.256, .631, .057, .040), (-.238, .649, .066, .037),
           (-.196, .657, .073, .034), (-.096, .663, .074, .032),
           (.013, .667, .069, .032), (.105, .676, .060, .034),
           (.181, .699, .052, .039), (.248, .729, .051, .047),
           (.278, .745, .059, .052))
    for side in (-1, 1):
        x = side * .898
        for z in (-.248, .243):
            shoe = ((-.045, -.066), (.045, -.066), (.054, -.051),
                    (.054, .051), (.042, .066), (-.042, .066),
                    (-.054, .051), (-.054, -.051))
            m.prism(bronze, [(x + u, z + v) for u, v in shoe], 0, .018)
            for v in (-.049, .049):
                m.cyl(brass, (x, .021, z + v), .009, .006, 6)
        for path in (front_leg, rear_leg, arch):
            _casting(m, bronze, x, path)
        # Cast return arm. The smoother, warmer crown follows actual hand contact.
        _casting(m, bronze, side * .942, arm, wear, {(i, 0) for i in range(5, 10)})
