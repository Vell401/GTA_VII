"""Azahar's three-place lunch table. The waiter approaches from local -Z."""
from math import cos, pi, radians, sin, tau

from architecture.geometry import cross, normalized, subtract
from streetscape.designs.centro_cafe_terrace import (
    CHAIRS, COLLIDERS as CENTRO_BOXES, TOP, _point, _turn,
)


TITLE = "Терраса траттории Azahar"
CATEGORY = "Скамьи и отдых"
REACH = 1.62
RIBS = 8

# These are interchangeable settings in a row of tables. Keep Centro's complete
# ground layout, including the three rotated rectangles under the hexagonal top.
COLLIDERS = [box for box in CENTRO_BOXES if box[0][1] < 2]
for _i in range(RIBS):
    _angle = (_i+.5)*360/RIBS
    COLLIDERS.append((_point(0, 0, _angle, 0, 2.337, REACH*cos(pi/RIBS)+.008),
                      (2*REACH*sin(pi/RIBS), .23, .04), _angle))
for _angle in (0, 45):
    COLLIDERS.append(((0, 2.557, 0), (2.27, .218, 2.27), _angle))
    COLLIDERS.append(((0, 2.778, 0), (1.51, .224, 1.51), _angle))
COLLIDERS.append(((0, 2.936, 0), (.535, .096, .535), 0))


def _bentwood(m, mat, path, radius, depth, sides=6):
    """Sweep a circular section along a chair bow, smoothing both directions."""
    for i, center in enumerate(path):
        tangent = normalized(subtract(path[min(i+1, len(path)-1)], path[max(i-1, 0)]))
        across = normalized(cross(depth, tangent))
        back = cross(tangent, across)
        ring, normals = [], []
        for k in range(sides):
            a = tau*k/sides
            n = tuple(cos(a)*u+sin(a)*v for u, v in zip(across, back))
            normals.append(n)
            ring.append(tuple(x+radius*y for x, y in zip(center, n)))
        if i:
            for k in range(sides):
                m._face(mat, (prev[k-1], prev[k], ring[k], ring[k-1]),
                        normals=(before[k-1], before[k], normals[k], normals[k-1]))
        prev, before = ring, normals


def _chair(m, chair, beech, laurel, gold, red, cream):
    def at(u, y, v):
        return _point(*chair, u, y, v)

    # Brass shoes protect the splayed feet. The rear legs meet the ends of the bow.
    for side in (-1, 1):
        for end in (-1, 1):
            foot = at(.172*side, .014, .156*end)
            m.cyl(gold, foot, .017, .028, 6, top_radius=.019)
            m.beam(beech, foot, at(.139*side, .397, .144*end), .027)
        m.beam(laurel, at(.156*side, .204, -.15), at(.156*side, .204, .15), .019)
    _turn(m, *chair[:2], 18, (0, .373), (
        (beech, .209, .373), (beech, .216, .383), (beech, .216, .413),
        (red, .212, .427), (cream, .212, .435), (red, .205, .454),
        (red, .188, .465), (red, 0, .465)))

    # Nested steam-bent bows curve back into the sitter's shoulders. The opening
    # between the inner bow and the seat stays clear in the side silhouette.
    depth = _point(0, 0, chair[2], 0, 0, 1)
    for mat, w, h, foot, r in ((beech, .193, .840, .129, .017),
                               (laurel, .128, .813, .045, .011)):
        path = [at(-foot, .405, .145), at(-w, .625, .168)]
        for k in range(11):
            a = k*pi/10
            path.append(at(-w*cos(a), .682+(h-.682)*sin(a), .183+.046*sin(a)))
        path.extend((at(w, .625, .168), at(foot, .405, .145)))
        _bentwood(m, mat, path, r, depth)


def _table(m, laurel, gold, red, china, beech):
    _turn(m, 0, 0, 18, (0, 0), (
        (laurel, .239, 0), (laurel, .244, .021), (gold, .239, .030),
        (laurel, .078, .058), (laurel, .063, .121), (gold, .063, .144),
        (laurel, .046, .159), (laurel, .046, .633), (gold, .062, .648),
        (laurel, .062, .667), (laurel, .163, .705)))

    # Clipped corners on a hexagon fit the same collision as Centro's round top.
    def outline(radius, y):
        return [_point(0, 0, 60*i+a, 0, y, radius)
                for i in range(6) for a in (-3.5, 3.5)]

    lower = outline(.450, .705)
    m._face(laurel, lower[::-1])
    for mat, radius, y in ((beech, .482, .719), (beech, .482, .748),
                           (gold, .482, .757), (gold, .474, TOP),
                           (china, .466, TOP), (laurel, .453, TOP)):
        upper = outline(radius, y)
        for i in range(12):
            m.quad(mat, lower[i-1], lower[i], upper[i], upper[i-1])
        lower = upper

    # Inlaid majolica. Red and green lozenges are cut directly into each tile.
    inner = outline(.403, TOP)
    for i in range(12):
        a, b, c, d = lower[i-1], lower[i], inner[i], inner[i-1]
        if i % 2:
            m.quad(laurel, a, b, c, d)
            continue
        for k in range(6):
            def at(u, v):
                t = (k+u)/6
                return tuple((1-v)*(x+(y-x)*t)+v*(z+(w-z)*t)
                             for x, y, z, w in zip(a, b, d, c))

            p, q, r, s = at(.5, 0), at(1, .5), at(.5, 1), at(0, .5)
            m.quad(red if k % 2 else laurel, p, q, r, s)
            m.tri(china, s, at(0, 0), p)
            m.tri(china, p, at(1, 0), q)
            m.tri(china, q, at(1, 1), r)
            m.tri(china, r, at(0, 1), s)
    m._face(china, inner)
    _turn(m, 0, 0, 12, (.058, TOP), (
        (laurel, .058, .775), (gold, .042, .782), (gold, .032, .804)))


def _cruet(m, x, z, laurel, gold, cream, saffron, leaf):
    _turn(m, x, z, 12, (.033, TOP), (
        (laurel, .041, .774), (laurel, .041, .800)))
    # Orange and leaves printed on the paper band, with no overlapping decals.
    for k in range(12):
        a = _point(x, z, k*30, 0, 0, .041)
        b = _point(x, z, (k+1)*30, 0, 0, .041)
        mirror = k % 4 == 1
        if mirror:
            a, b = b, a

        def patch(mat, *outline):
            pts = [(a[0]+(b[0]-a[0])*t, y, a[2]+(b[2]-a[2])*t)
                   for t, y in outline]
            m._face(mat, pts[::-1] if mirror else pts)

        if k % 4 in (0, 3):
            patch(cream, (0, .800), (1, .800), (1, .882), (0, .882))
            continue
        rows = ((.800, 0), (.815, 0), (.821, .62), (.832, .81),
                (.842, .61), (.848, 0), (.860, .84), (.882, 0))
        for j, ((y, u), (h, v)) in enumerate(zip(rows, rows[1:])):
            ink = leaf if j >= 5 else saffron
            patch(cream, (u, y), (1, y), (1, h), (v, h))
            if u:
                patch(ink, (0, y), (u, y), (v, h))
            if v:
                patch(ink, (0, y), (v, h), (0, h))
    _turn(m, x, z, 12, (.041, .882), (
        (laurel, .041, .929), (laurel, .016, .960), (laurel, .016, 1.029),
        (gold, .020, 1.031), (gold, .020, 1.043), (laurel, .012, 1.044),
        (gold, .013, 1.060), (gold, 0, 1.060)))


def _lunch(m, china, red, laurel, gold, cream, saffron, leaf):
    # Three plates and russet linen rolls with brass rings, set to the chair angles.
    for a in (-88, 93, 2):
        x, _, z = _point(0, 0, a, 0, TOP, .280)
        _turn(m, x, z, 16, (.066, TOP), (
            (china, .115, .782), (china, .115, .787), (laurel, .106, .787),
            (china, .074, .774), (china, 0, .774)))
        # A flared fold either side of the pinched band and a cream hem.
        for mat, edge, w in ((red, -.091, .027), (red, -.028, .021),
                             (gold, -.006, .021), (red, .065, .027),
                             (cream, .073, .027), (red, .084, .027)):
            ring = [_point(x, z, a, -.150+w*cos(k*pi/4), .781+.016*sin(k*pi/4),
                           edge+.009*cos(k*pi/4)) for k in range(8)]
            if edge == -.091:
                m._face(red, ring[::-1])
            else:
                for k in range(8):
                    m.quad(mat, prev[k-1], prev[k], ring[k], ring[k-1])
            prev = ring
        m._face(red, ring)

    _cruet(m, -.111, -.195, laurel, gold, cream, saffron, leaf)

    # A shallow footed bowl of citrus with a couple of leaves still attached.
    x, z = .076, -.230
    _turn(m, x, z, 16, (.057, TOP), (
        (red, .057, .781), (red, .099, .806), (red, .115, .841),
        (china, .108, .841), (china, .093, .812), (china, .052, .788),
        (china, 0, .788)))
    for dx, dz, y in ((-.043, -.029, .836), (.045, -.025, .837),
                      (-.003, .047, .835), (.008, -.003, .903)):
        _turn(m, x+dx, z+dz, 9, (0, y-.042), (
            (saffron, .034, y-.029), (saffron, .044, y),
            (saffron, .035, y+.027), (saffron, .018, y+.041),
            (saffron, 0, y+.039)))
    for a, angle in ((36, .021), (137, -.012), (249, .032)):
        base = _point(x+.008, z-.003, a, 0, .942, 0)
        tip = _point(x+.008, z-.003, a, 0, .941+angle, .072)
        for side in (-1, 1):
            edge = _point(x+.008, z-.003, a, .017*side, .957+angle*.5, .033)
            m.tri(leaf, base, tip, edge)


def _parasol(m, beech, laurel, gold, saffron, cream, red):
    # Each sail spans two colours and carries two elliptical scallops. The cloth
    # bows between the ribs. Adjacent spans meet on a hard crease over the wood.
    half, apothem = REACH*sin(pi/RIBS), REACH*cos(pi/RIBS)
    knots = (.023, .34, .64, 1)
    for i in range(RIBS):
        yaw = (i+.5)*360/RIBS

        def panel(t, u, drop=0):
            sag = sin(pi*u)
            y = 2.973 - (.232+.032*sag)*t - .289*t*t
            return _point(0, 0, yaw, t*half*(2*u-1), y-drop, t*(apothem+.014*sag))

        def normal(t, u):
            sag, slope = sin(pi*u), pi*cos(pi*u)
            out = (half*(2*u-1), -.232-.032*sag-.578*t, apothem+.014*sag)
            across = (2*half, -.032*slope, .014*slope)
            return _point(0, 0, yaw, *normalized(cross(out, across)))

        for a, b in zip(knots, knots[1:]):
            m.beam(beech, panel(a, 0, .023), panel(min(.991, b), 0, .023), .025, .028)
        m.beam(laurel, panel(.031, 0, .665), panel(.64, 0, .043), .019)
        m.box(gold, panel(.64, 0, .043), (.033, .045, .048), yaw-180/RIBS)

        for stripe, mat in enumerate((saffron, cream)):
            for k in range(7):
                phi = pi*k/6
                u = (stripe+.5-.5*cos(phi))*.5
                strip = [panel(t, u) for t in knots]
                norms = [normal(t, u) for t in knots]
                x, y, z = strip[-1]
                hem = y-.090-.110*sin(phi)
                edge = (strip[-1], (x*1.005, hem+.020, z*1.005),
                        (x*1.006, hem, z*1.006))
                if k:
                    for j in range(1, len(knots)):
                        m._face(mat, (prev[j-1], prev[j], strip[j], strip[j-1]),
                                normals=(before[j-1], before[j], norms[j], norms[j-1]))
                    for j, binding in enumerate((mat, red)):
                        m.quad(binding, last[j], last[j+1], edge[j+1], edge[j])
                prev, before, last = strip, norms, edge

    # Hardwood shaft, sliding sleeve, upper spider and turned brass finial.
    m.cyl(beech, (0, 1.86, 0), .032, 2.19, 12)
    _turn(m, 0, 0, 12, (.032, 2.224), (
        (gold, .046, 2.224), (gold, .046, 2.244), (laurel, .046, 2.271),
        (laurel, .068, 2.294), (gold, .068, 2.318), (gold, .032, 2.318)))
    _turn(m, 0, 0, 12, (.032, 2.883), (
        (gold, .066, 2.910), (laurel, .066, 2.961), (gold, .074, 2.977),
        (gold, .074, 2.991), (laurel, .036, 3.005), (gold, .046, 3.042),
        (gold, .028, 3.070), (gold, 0, 3.076)))


def build(m):
    saffron = m.mat("Azahar saffron canvas", "#f7a626", .85, double_sided=True)
    cream = m.mat("Azahar cream canvas", "#fff1d2", .86, double_sided=True)
    red = m.mat("Azahar pimento red", "#c94832", .68, double_sided=True)
    beech = m.mat("Azahar honey beech", "#c98a4f", .46, finish="wood")
    laurel = m.mat("Azahar laurel enamel", "#224937", .37, .16)
    gold = m.mat("Azahar satin brass", "#d4a756", .33, .64)
    china = m.mat("Azahar ivory majolica", "#fff5e0", .24)
    leaf = m.mat("Azahar orange leaf", "#6a953d", .58, double_sided=True)

    _table(m, laurel, gold, red, china, beech)
    for chair in CHAIRS:
        _chair(m, chair, beech, laurel, gold, red, cream)
    _lunch(m, china, red, laurel, gold, cream, saffron, leaf)
    _parasol(m, beech, laurel, gold, saffron, cream, red)
