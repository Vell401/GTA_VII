"""Mirto. A glazed street trough with trailing bougainvillea for café terraces."""
from math import cos, pi, sin, tau
from random import Random

from architecture.geometry import cross, normalized, subtract


TITLE = "Вазон с бугенвиллеей Mirto"
CATEGORY = "Ограждения и озеленение"

# Two inscribed boxes below the soil and a hollow rim above it. The shoots
# trail over both long sides without widening the obstacle on the sidewalk.
FEET = [(i*.59, j*.241) for i in (-1, 1) for j in (-1, 1)]
COLLIDERS = [
    ((0, .247, 0), (1.224, .354, .552), 0),
    ((0, .247, 0), (1.400, .354, .376), 0),
]
for _side in (-1, 1):
    COLLIDERS.extend([
        ((0, .453, _side*.286), (1.224, .058, .032), 0),
        ((_side*.710, .453, 0), (.032, .058, .376), 0),
    ])
for _x, _z in FEET:
    COLLIDERS.append(((_x, .035, _z), (.100, .070, .048), 0))


def _majolica(m, sea, clay, side):
    # Hand-set lozenges and an eight-point rosette. Embed their edges in
    # the sloping wall so only their raised glazed faces meet the light.
    def point(x, y, relief=0):
        radius = .102 + (y-.119) * (.117-.102) / (.425-.119)
        return (side*x, y, side*(.188 + radius + relief))

    def tile(x, width, height, count, mat):
        peak = point(x, .263, .009)
        outline = []
        for i in range(count):
            angle = tau*i/count
            scale = .66 if count == 16 and i % 2 else 1
            outline.append(point(x + width*scale*cos(angle), .263 + height*scale*sin(angle), -.0005))
        for i in range(count):
            m.tri(mat, peak, outline[i-1], outline[i])

    tile(0, .103, .103, 16, sea)
    for sign in (-1, 1):
        for i in range(4):
            tile(sign*(.150 + i*.126), .041+.004*i, .066-.011*i, 4, clay if i % 2 == 0 else sea)


def _trough(m, ivory, sea, clay, soil):
    for x, z in FEET:
        m.box(clay, (x, .035, z), (.100, .070, .048))
    # Shared corner centres keep the radiused mouldings parallel through
    # the foot, the tapered bowl and the inward return of the rolled lip.
    plan = []
    for i, (x, z) in enumerate(((.612, -.188), (.612, .188), (-.612, .188), (-.612, -.188))):
        for j in range(4):
            angle = (i-1 + j/3)*pi/2
            plan.append((x, z, cos(angle), sin(angle)))
    profile = (
        (.070, .089, clay), (.089, .106, clay), (.108, .106, sea),
        (.119, .102, ivory), (.425, .117, ivory), (.435, .117, sea),
        (.435, .129, clay), (.444, .136, ivory), (.473, .136, sea),
        (.486, .125, ivory), (.486, .086, ivory), (.473, .078, ivory),
        (.424, .078, clay),
    )
    rings = [[(x+r*u, y, z+r*v) for x, z, u, v in plan] for y, r, _ in profile]
    for (lo, r0, _), (hi, r1, mat), a, b in zip(profile, profile[1:], rings, rings[1:]):
        normals = [normalized((u*(hi-lo), r0-r1, v*(hi-lo))) for _, _, u, v in plan]
        for i in range(len(plan)):
            m._face(mat, (a[i-1], b[i-1], b[i], a[i]),
                    normals=(normals[i-1], normals[i-1], normals[i], normals[i]))
    for i in range(1, len(plan)-1):
        m.tri(clay, rings[0][0], rings[0][i], rings[0][i+1])
        m.tri(soil, rings[-1][0], rings[-1][i+1], rings[-1][i])
    for side in (-1, 1):
        _majolica(m, sea, clay, side)


def _offset(p, direction, length):
    return tuple(x + u*length for x, u in zip(p, direction))


def _stem(m, mat, path, radius):
    previous = None
    for i, p in enumerate(path):
        along = normalized(subtract(path[min(i+1, len(path)-1)], path[max(i-1, 0)]))
        right = normalized(cross(along, (1, 0, 0)))
        up = cross(right, along)
        r = radius*(1 - .66*i/(len(path)-1))
        ring = [_offset(p, direction, r) for direction in (right, up)] + [
            _offset(p, direction, -r) for direction in (right, up)]
        if previous:
            for j in range(4):
                m.quad(mat, previous[j-1], ring[j-1], ring[j], previous[j])
        previous = ring
    m.quad(mat, *reversed(ring))


def _fold(m, mat, center, edge):
    # Share vertices within each half, retaining a crisp midrib between them.
    half = len(edge)//2
    for start in (0, half):
        rim = [edge[(start+i) % len(edge)] for i in range(half+1)]
        offsets = [subtract(p, center) for p in rim]
        faces = [normalized(cross(a, b)) for a, b in zip(offsets, offsets[1:])]
        middle = normalized(tuple(map(sum, zip(*faces))))
        normals = [faces[0]]
        for n1, n2 in zip(faces, faces[1:]):
            normals.append(normalized(tuple(a+b for a, b in zip(n1, n2))))
        normals.append(faces[-1])
        for i in range(half):
            m._face(mat, (center, rim[i], rim[i+1]), normals=(middle, normals[i], normals[i+1]))


def _leaf(m, mat, p, a, length, rng):
    # Ovate, folded leaves turn down the face of the planter at the spill.
    if abs(p[2]) > .255:
        above_lip = abs(p[2]) < .335
        vertical = abs(sin(a)) if above_lip else sin(a)
        drop = .16 if above_lip else -.35
        forward = (cos(a), drop + .80*vertical, rng.uniform(-.13, .13))
        across = (-vertical, cos(a), 0)
        normal = (0, 0, 1 if p[2] > 0 else -1)
    else:
        rise = max(rng.uniform(-.58, .54), (.50-p[1])/length + .085)
        forward = (cos(a), rise, sin(a))
        across = (-sin(a), 0, cos(a))
        normal = (0, 1, 0)
    width = rng.uniform(.26, .40)

    def point(t, u, h):
        return tuple(v + length*(t*f + u*width*w + h*n)
                     for v, f, w, n in zip(p, forward, across, normal))

    ridge = point(.44, 0, .23)
    edge = (p, point(.31, 1, .10), point(.68, .69, .08), point(1, 0, -.06),
            point(.62, -.81, .10), point(.29, -.88, .04))
    _fold(m, mat, ridge, edge)


def _flower(m, colors, p, axis, size, rng, bud=False):
    # Three papery bracts share a short tube with a tiny ivory flower.
    rose, pink, ivory = colors
    right = normalized(cross(axis, (1, 0, 0)))
    other = cross(axis, right)
    phase = rng.uniform(0, tau)
    tips = []
    for k in range(3):
        a = phase + k*tau/3
        out = tuple(cos(a)*u + sin(a)*v for u, v in zip(right, other))
        across = cross(axis, out)
        r = size*rng.uniform(.85, 1.10)
        mat = pink if rng.random() < .39 else rose

        def point(t, w, h):
            return tuple(x + r*(t*u + w*v + h*n) for x, u, v, n in zip(p, out, across, axis))

        crease = point(.50, 0, .22)
        edge = (p, point(.50, -.64, .52), point(1, .09, .69), point(.52, .57, .42))
        _fold(m, mat, crease, edge)
        tips.append(point(.16, 0, .55))
    if not bud:
        for k in range(3):
            m.tri(ivory, p, tips[k-1], tips[k])


def _spray(m, greens, flowers, path, rng):
    phase = rng.uniform(0, tau)
    for start, end in zip(path, path[1:]):
        along = subtract(end, start)
        for j in range(5):
            point = _offset(start, along, .13 + .19*j)
            phase += 2.40
            _leaf(m, rng.choice(greens), point, phase, rng.uniform(.105, .159), rng)
    # Terminal clusters extend back over the lip on the trailing stems.
    start, end = path[-2:]
    along = subtract(end, start)
    for i in range(5):
        phase += 2.4
        p = _offset(start, along, .16 + .21*i)
        if abs(p[2]) > .28:
            axis = normalized((.31*cos(phase), .31*sin(phase), 1 if p[2] > 0 else -1))
            size = rng.uniform(.049, .053)
        else:
            axis = normalized((cos(phase), rng.uniform(.23, 1), sin(phase)))
            size = rng.uniform(.072, .091)
        _flower(m, flowers, p, axis, size, rng, bud=i == 4)
    if len(path) == 4:
        for t in (.37, .82):
            p = _offset(path[1], subtract(path[2], path[1]), t)
            axis = normalized((sin(phase), .68, 1 if p[2] > 0 else -1))
            _flower(m, flowers, p, axis, .064, rng)
            phase += 2.4


def build(m):
    ivory = m.mat("Mirto shell glaze", "#ffedc8", .38)
    sea = m.mat("Mirto lagoon majolica", "#157985", .26)
    clay = m.mat("Mirto fired terracotta", "#c46b40", .74)
    wood = m.mat("Mirto bark and mulch", "#58412d", .93)
    greens = (m.mat("Mirto mature leaves", "#285733", .74, double_sided=True),
              m.mat("Mirto young leaves", "#638537", .62, double_sided=True))
    flowers = (m.mat("Mirto carmine bracts", "#d31966", .62, double_sided=True),
               m.mat("Mirto fuchsia bracts", "#ff509e", .57, double_sided=True), ivory)
    _trough(m, ivory, sea, clay, wood)
    # A few shed bracts rest in the gaps visible from the street.
    for i, (x, z) in enumerate(((-.599, -.127), (-.565, -.16), (-.231, .173),
                                 (.122, -.187), (.550, .197), (.564, .147))):
        a = i * 2.4
        edge = [(x + u*cos(a)-v*sin(a), y, z + u*sin(a)+v*cos(a))
                for u, y, v in ((0, .423, 0), (.024, .429, .018),
                                (.057, .432, 0), (.032, .427, -.016))]
        _fold(m, flowers[i % 2], (x+.025*cos(a), .425, z+.025*sin(a)), edge)
    rng = Random(23109)
    for x, z, branches in (
        (-.44, .016, (
            ((-.556, .674, .051), (-.651, .807, .11)),
            ((-.414, .783, .094), (-.493, 1.002, .051)),
            ((-.332, .753, .013), (-.221, .901, -.072)),
            ((-.518, .641, -.177), (-.602, .715, -.227)),
            ((-.386, .622, .175), (-.285, .770, .245)),
            ((-.426, .587, -.214), (-.461, .545, -.351), (-.538, .292, -.349)),
        )),
        (-.018, -.025, (
            ((-.136, .641, -.145), (-.211, .704, -.239)),
            ((-.133, .661, .104), (-.068, .847, .142)),
            ((.042, .711, -.077), (.135, .874, -.113)),
            ((.128, .641, .134), (.20, .702, .236)),
            ((-.024, .612, .211), (.016, .534, .352), (.086, .358, .35)),
            ((-.032, .586, -.202), (.021, .541, -.348), (-.029, .424, -.349)),
        )),
        (.437, .033, (
            ((.31, .737, .082), (.264, .965, .140)),
            ((.452, .727, -.041), (.539, .915, -.112)),
            ((.546, .654, .025), (.65, .804, .103)),
            ((.544, .627, -.16), (.620, .678, -.234)),
            ((.297, .629, -.177), (.233, .728, -.224)),
            ((.408, .586, -.216), (.351, .535, -.351), (.288, .335, -.349)),
            ((.50, .563, .213), (.551, .533, .353), (.612, .418, .35)),
        )),
    ):
        base = (x, .545, z)
        _stem(m, wood, ((x-.018, .411, z+.012), base), .032)
        for i in range(10):
            point = (x-.004, .49+.006*i, z+.003)
            _leaf(m, greens[0], point, i*2.40 + 4*x, rng.uniform(.18, .24), rng)
        for branch in branches:
            path = (base, *branch)
            _stem(m, wood, path, .013)
            _spray(m, greens, flowers, path, rng)
