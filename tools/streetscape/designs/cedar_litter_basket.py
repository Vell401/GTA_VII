"""Cedar park basket in oiled oak, marine enamel and spun zinc sheet."""
from math import cos, degrees, hypot, pi, sin, sqrt, tan, tau


TITLE = "Парковая урна Cedar"
CATEGORY = "Чистота и сервис"

COLLIDERS = [
    ((0, .079, 0), (.337, .158, .239), yaw) for yaw in (0, 90)
]
# Two tiers follow the flare. A dropped object can pass down the centre to
# the bottom pan, while a walking capsule meets the outside of the staves.
for _lo, _hi, _inner, _outer in ((.158, .467, .148, .211), (.467, .814, .181, .246)):
    for _i in range(8):
        _a = tau * _i / 8
        _r = (_inner + _outer) * .5
        COLLIDERS.append((
            (_r * sin(_a), (_hi + _lo) * .5, -_r * cos(_a)),
            (2 * _outer * tan(pi / 8), _hi - _lo, _outer - _inner), -degrees(_a)))


def _point(angle, radius, height, tangent=0):
    return (radius * sin(angle) + tangent * cos(angle), height,
            -radius * cos(angle) + tangent * sin(angle))


def _turned(m, angles, start, steps):
    """Turn a radial section, preserving round highlights and sharp folds."""
    for mat, radius, height in steps:
        old_radius, old_height = start
        dy, dr = height - old_height, radius - old_radius
        length = hypot(dy, dr)
        normals = [_point(a, dy / length, -dr / length) for a in angles]
        old = [_point(a, old_radius, old_height) for a in angles]
        new = [_point(a, radius, height) for a in angles]
        for i in range(len(angles)):
            j = (i + 1) % len(angles)
            if old_radius == 0:
                m.tri(mat, old[i], new[i], new[j])
            elif radius == 0:
                m.tri(mat, old[i], new[i], old[j])
            else:
                m._face(mat, (old[i], new[i], new[j], old[j]),
                        normals=(normals[i], normals[i], normals[j], normals[j]))
        start = (radius, height)


def _outside(y):
    return .202 + (.263 - .202) * (y - .096) / (.771 - .096)


def _stave(m, oak, pin, index):
    angle = index * tau / 18
    rings = []
    for y, width, end_bevel in ((.096, .052, 0), (.768, .066, 0), (.771, .066, .0025)):
        w = width * .5 - end_bevel
        front = _outside(y) - end_bevel
        rear = _outside(y) - .020 + end_bevel
        corner = .003
        section = ((-w + corner, rear), (w - corner, rear), (w, rear + corner),
                   (w, front - corner), (w - corner, front), (-w + corner, front),
                   (-w, front - corner), (-w, rear + corner))
        rings.append([_point(angle, r, y, u) for u, r in section])

    # Unroll the timber along its length, using a different part of the shared
    # grain texture on each board. Both ends get separate end-grain caps.
    grain_u = (index * 29 % 53) / 53
    grain_v = (index * 17 % 41) / 41
    uv_widths = [grain_u]
    for i, p in enumerate(rings[1]):
        q = rings[1][(i + 1) % 8]
        uv_widths.append(uv_widths[-1] + hypot(q[0] - p[0], q[2] - p[2]) / .77)
    for low, high in zip(rings, rings[1:]):
        for i in range(8):
            j = (i + 1) % 8
            quad = (low[i], low[j], high[j], high[i])
            u = (uv_widths[i], uv_widths[i + 1], uv_widths[i + 1], uv_widths[i])
            m._face(oak, quad, [(s, grain_v - p[1] / .82) for s, p in zip(u, quad)])
    for cap in (rings[0][::-1], rings[-1]):
        for i in range(1, len(cap) - 1):
            m.tri(oak, cap[0], cap[i], cap[i + 1])

    for h in (.128, .740):
        tip = _point(angle, _outside(h) + .0021, h)
        head = []
        for j in range(8):
            a = -tau * j / 8
            y = h + .0048 * sin(a)
            head.append(_point(angle, _outside(y) + .00025, y, .0048 * cos(a)))
        for j in range(8):
            m.tri(pin, tip, head[j], head[(j + 1) % 8])


def _liner(m, zinc, inner, bright):
    # Pierce two opposed obround handholds through the removable pail. The
    # return faces expose the sheet thickness even when viewed from above.
    outside, inside = .198, .1955
    low, high, carry = .674, .761, .722
    half_bar, cap = .028, .013
    centres = (pi / 4, pi * 1.25)
    angles = {round(i * tau / 24, 12) for i in range(24)}
    for centre in centres:
        for end in (-1, 1):
            for step in range(4):
                arc = half_bar + cap * sin(step * pi / 6)
                angles.add(round(centre + end * arc / outside, 12))
    angles = sorted(angles)

    def clearance(angle):
        s = min(abs(angle - centre) for centre in centres) * outside
        end = max(0, s - half_bar)
        return sqrt(cap * cap - end * end) if end < cap - 1e-9 else 0

    def wall(mat, a, b, radius, lo_a, lo_b, hi_a, hi_b, inward):
        face = [_point(a, radius, lo_a), _point(a, radius, hi_a),
                _point(b, radius, hi_b), _point(b, radius, lo_b)]
        normals = [_point(t, -1 if inward else 1, 0) for t in (a, a, b, b)]
        if inward:
            face.reverse()
            normals.reverse()
        m._face(mat, face, normals=normals)

    for i, a in enumerate(angles):
        b = angles[i + 1] if i + 1 < len(angles) else tau
        ca, cb = clearance(a), clearance(b)
        heights = [(low, low, carry - ca, carry - cb),
                   (carry + ca, carry + cb, high, high)]
        if clearance((a + b) * .5) > 0:
            for sign in (-1, 1):
                ya, yb = carry + sign * ca, carry + sign * cb
                edge = (_point(a, outside, ya), _point(a, inside, ya),
                        _point(b, inside, yb), _point(b, outside, yb))
                m.quad(bright, *(edge if sign < 0 else edge[::-1]))
        for heights_at_edge in heights:
            wall(zinc, a, b, outside, *heights_at_edge, False)
            wall(inner, a, b, inside, *heights_at_edge, True)

    _turned(m, angles, (0, .151), (
        (zinc, .151, .151), (zinc, .157, .158), (zinc, outside, low)))
    _turned(m, angles, (inside, low), (
        (inner, .154, .169), (inner, .144, .159), (inner, 0, .159)))
    _turned(m, angles, (outside, high), (
        (zinc, .204, .764), (bright, .205, .770), (bright, .2005, .774),
        (inner, inside, .770), (inner, inside, high)))


def _park_badge(m, enamel, brass):
    # Small die-struck leaf medallion fixed to the front oak stave.
    h = .577
    outline = ((0, .026), (.017, .020), (.019, .011), (.017, -.009),
               (.012, -.018), (0, -.026), (-.012, -.018), (-.017, -.009),
               (-.019, .011), (-.017, .020))

    def place(u, v, relief):
        return _point(0, _outside(h + v) + relief, h + v, u)

    back = [place(x, y, .0003) for x, y in outline]
    rim = [place(x, y, .0025) for x, y in outline]
    face = [place(x * .87, y * .89, .0031) for x, y in outline]
    for i in range(len(rim)):
        j = (i + 1) % len(rim)
        m.quad(brass, back[i], back[j], rim[j], rim[i])
        m.quad(brass, rim[i], rim[j], face[j], face[i])
        m.tri(enamel, place(0, 0, .0031), face[i], face[j])
    leaf = ((-.007, -.011), (-.009, -.002), (-.005, .006),
            (.006, .013), (.008, .015), (.008, .005), (.003, -.005))
    for i, (x, y) in enumerate(leaf):
        nx, ny = leaf[(i + 1) % len(leaf)]
        m.tri(brass, place(0, .001, .0048), place(x, y, .0032), place(nx, ny, .0032))


def build(m):
    oak = [m.mat("Cedar " + name, color, .61, finish="wood") for name, color in (
        ("honey oak", "#b98152"), ("oiled heartwood", "#a7724b"),
        ("sun-mellowed oak", "#c08c61"))]
    enamel = m.mat("Cedar coastal green enamel", "#41645b", .40, .32)
    shoe = m.mat("Cedar cast iron shoe", "#35443f", .58, .48)
    brass = m.mat("Cedar rubbed bronze edges", "#ad9270", .39, .69)
    zinc = m.mat("Cedar zinc pail exterior", "#62706c", .56, .53)
    inner = m.mat("Cedar matte zinc pail interior", "#62706a", .66, .35)
    bright = m.mat("Cedar bright zinc folds", "#a4ada5", .38, .68)
    base_angles = [i * tau / 20 for i in range(20)]
    rim_angles = [i * tau / 32 for i in range(32)]

    _turned(m, base_angles, (0, 0), (
        (shoe, .179, 0), (shoe, .188, .008), (shoe, .188, .026),
        (shoe, .165, .042), (shoe, .165, .066), (enamel, .204, .085),
        (enamel, .205, .096), (enamel, .185, .098), (shoe, .189, .152),
        (shoe, 0, .152)))
    order = (0, 1, 0, 2, 0, 1, 0, 0, 2, 1, 0, 2, 0, 1, 0, 2, 1, 0)
    for i, color in enumerate(order):
        _stave(m, oak[color], brass, i)

    # The upper casting grips the boards from behind. Its shallow dish drops
    # towards a 416 mm opening, wide enough to lift out the rolled pail rim.
    _turned(m, rim_angles, (.242, .716), (
        (shoe, .246, .770), (enamel, .267, .775), (enamel, .274, .784),
        (enamel, .274, .801), (brass, .268, .810), (enamel, .252, .814),
        (enamel, .210, .801), (enamel, .208, .795), (enamel, .208, .786),
        (shoe, .237, .774), (shoe, .237, .716), (shoe, .242, .716)))
    _liner(m, zinc, inner, bright)
    _park_badge(m, enamel, brass)
