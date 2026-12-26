"""Rivet Toolroom. A brick tool supplier with a daylight drawing office above."""
from math import cos, sin, sqrt, tau
from types import SimpleNamespace


TITLE = "Магазин инструментов Rivet Toolroom"
CATEGORY = "Магазин"
FLOOR = .040
FRONT, BACK, SIDE = -3.80, 4.50, 5.82
ENTRY = 1.19
DESK = 1.93

# The two pendant lights share one circuit down the centre of the shop.
PENDANTS = (-1.88, 1.62)
LIGHTS = [
    ({"name": f"Rivet shop pendant {i}", "translation": (0, 3.18, z),
      "rotation": (-sqrt(.5), 0, 0, sqrt(.5))},
     {"type": "spot", "color": (1.0, .84, .64), "intensity": 1.85, "range": 7.6,
      "spot": {"innerConeAngle": .47, "outerConeAngle": 1.18}})
    for i, z in enumerate(PENDANTS)
]


def _palette(m):
    return SimpleNamespace(
        brick=m.mat("Rivet red kiln brick", "#bf7053", .83, finish="brick"),
        stucco=m.mat("Rivet warm lime render", "#f0e2c4", .85, finish="plaster"),
        stone=m.mat("Rivet honed aggregate", "#b8b2a1", .78, finish="concrete"),
        wood=m.mat("Waxed ash", "#cc9e66", .62, finish="wood"),
        cream=m.mat("Warm cream lining", "#f2dfb6", .69, emission=.055),
        frame=m.mat("Rivet deep petrol steel", "#204345", .45, .29),
        blue=m.mat("Rivet turquoise enamel", "#318181", .40, .14),
        yellow=m.mat("Rivet crane yellow", "#efae32", .45, .17),
        red=m.mat("Rivet vermilion", "#c74832", .45, .10),
        zinc=m.mat("Rivet weathered zinc", "#7d908f", .58, .36),
        nickel=m.mat("Rivet brushed alloy", "#cad7d6", .26, .64),
        black=m.mat("Rivet blackened castings", "#2a3235", .69, .12),
        joint=m.mat("Rivet slab joint filler", "#746d62", .95),
        plate=m.mat("Clear plate glass", "#bbdede", .12, .04, alpha=.12),
        sky=m.mat("Drafting office glass", "#67939e", .22, .21),
        mist=m.mat("Rivet blue sash glass", "#94b6b8", .25, .16),
        lamp=m.mat("Rivet opal work lights", "#ffe4ac", .29, emission=.88))


def _block(m, mat, x0, x1, y0, y1, z0, z1):
    m.box(mat, ((x0+x1)/2, (y0+y1)/2, (z0+z1)/2), (x1-x0, y1-y0, z1-z0))


class _Wall:
    """Local U follows the elevation. D increases outward from the masonry."""
    def __init__(self, m, x, z, tx, tz):
        self.m = m
        self.x, self.z, self.tx, self.tz = x, z, tx, tz

    def at(self, u, y, d):
        return self.x+u*self.tx+d*self.tz, y, self.z+u*self.tz-d*self.tx

    def box(self, mat, a, b, low, high, inner, outer):
        self.m.box(mat, self.at((a+b)/2, (low+high)/2, (inner+outer)/2),
                   (b-a, high-low, outer-inner), 90 if self.tz else 0)

    def pane(self, mat, a, b, low, high, d):
        self.m.quad(mat, self.at(a, low, d), self.at(a, high, d),
                    self.at(b, high, d), self.at(b, low, d))


def _window(w, p, a, b, low, high, count, clear=False):
    """Glazing in a recessed steel sash. Leave the exterior sill and reveals proud."""
    depth = -.132
    transom = high-.46
    w.box(p.stone, a-.095, b+.095, low-.088, low+.022, -.315, .125)
    w.box(p.frame, a-.023, b+.023, high-.068, high+.036, -.28, .067)
    for x in (a, b):
        w.box(p.frame, x-.06, x+.06, low, high, -.298, .045)
    for y in (low+.055, transom):
        w.box(p.frame, a+.03, b-.03, y-.034, y+.034, -.228, -.027)
    for i in range(count):
        u, v = a+(b-a)*i/count, a+(b-a)*(i+1)/count
        if i:
            w.box(p.frame, u-.033, u+.033, low+.01, high-.019, -.202, -.039)
        glass = p.plate if clear else (p.sky if i % 3 != 1 else p.mist)
        w.pane(glass, u, v, low+.05, high-.035, depth)


def _ground_shell(m, p):
    m.box(p.stone, (0, FLOOR/2, .35), (11.72, FLOOR, 8.38))
    # A shallow approach wedge runs flush into the uninterrupted floor slab.
    for x, sign in ((-1.67, -1), (1.67, 1)):
        tri = [(x, 0, -5.07), (x, FLOOR, -3.84), (x, 0, -3.84)]
        m.tri(p.stone, *(tri if sign > 0 else tri[::-1]))
    m.quad(p.stone, (-1.67, 0, -5.07), (-1.67, FLOOR, -3.84),
           (1.67, FLOOR, -3.84), (1.67, 0, -5.07))
    # Flush control joints have no structural faces. Collision stays on the slab.
    for x in (-3.82, -1.32, 1.32, 3.82):
        m.box(p.joint, (x, FLOOR+.001, .34), (.013, .002, 7.72))
    for z in (-1.789, .624, 3.037):
        m.box(p.joint, (0, FLOOR+.0015, z), (10.998, .002, .013))
    m.box(p.cream, (0, 3.95, .35), (11.64, .30, 8.30))
    f = _Wall(m, 0, FRONT, 1, 0)
    f.box(p.brick, -SIDE, SIDE, 2.85, 3.80, -.32, 0)
    for a, b in ((-SIDE, -5.30), (-1.77, -ENTRY), (ENTRY, 1.77), (5.30, SIDE)):
        f.box(p.brick, a, b, .34, 2.85, -.32, 0)
        f.box(p.frame, a-.02, b+.02, FLOOR, .34, -.33, .052)
        f.box(p.stone, a-.04, b+.04, .335, .411, -.349, .085)
    for a, b in ((-5.30, -1.77), (1.77, 5.30)):
        f.box(p.brick, a, b, FLOOR, .48, -.32, 0)
        _window(f, p, a, b, .48, 2.85, 2, clear=True)
        f.box(p.blue, a+.012, b-.012, .098, .308, -.02, .033)
        for i in range(3):
            u = a+.12+(b-a-.12)*i/3
            f.box(p.frame, u, u+(b-a-.12)/3-.12, .124, .280, .033, .056)

    # The upper track is open. The two leaves park inside their jamb pockets.
    for hand in (-1, 1):
        x = hand*ENTRY
        f.box(p.frame, x-.099, x+.099, FLOOR, 2.88, -.54, .092)
        f.box(p.yellow, x-.071, x+.071, .12, 1.17, .092, .106)
        f.box(p.blue, x-.045, x+.045, .12, 2.54, -.67, -.53)
        m.box(p.nickel, (hand*1.082, 1.13, -3.27), (.067, .41, .059))
    f.box(p.frame, -1.32, 1.32, 2.56, 2.90, -.56, .075)
    f.box(p.blue, -1.09, 1.09, 2.62, 2.79, .075, .096)
    for i in range(6):
        m.box(p.zinc, (0, FLOOR+.002, -3.76+i*.053), (2.064, .004, .022))

    # High side lights admit daylight above the wall benches on both aisles.
    for hand in (-1, 1):
        w = _Wall(m, hand*SIDE, 0, 0, hand)
        lo, hi = sorted((hand*(FRONT+.32), hand*(BACK-.32)))
        for a, b in ((lo, -2.92), (-.93, .93), (2.92, hi)):
            w.box(p.brick, a, b, FLOOR, 3.80, -.32, 0)
        for a, b in ((-2.92, -.93), (.93, 2.92)):
            w.box(p.brick, a, b, FLOOR, 1.92, -.32, 0)
            w.box(p.brick, a, b, 3.06, 3.80, -.32, 0)
            _window(w, p, a, b, 1.92, 3.06, 3, clear=True)
        w.box(p.stone, lo, hi, FLOOR, .33, -.03, .065)
        for s in (-3.15, 0, 3.15):
            w.box(p.brick, s-.139, s+.139, .33, 3.79, 0, .102)
            w.box(p.stone, s-.166, s+.166, 3.53, 3.69, .014, .145)

    # Rear loading door, short drip hood and meter cabinet, facing the yard.
    r = _Wall(m, 0, BACK, -1, 0)
    for a, b in ((-SIDE, -4.54), (-2.32, 2.43), (4.38, SIDE)):
        r.box(p.brick, a, b, FLOOR, 3.80, -.32, 0)
    r.box(p.brick, -4.54, -2.32, FLOOR, 1.65, -.32, 0)
    r.box(p.brick, -4.54, -2.32, 3.04, 3.80, -.32, 0)
    _window(r, p, -4.54, -2.32, 1.65, 3.04, 3, clear=True)
    r.box(p.brick, 2.43, 4.38, 2.67, 3.80, -.32, 0)
    r.box(p.frame, 2.43, 4.38, FLOOR, 2.67, -.24, -.124)
    for a in (2.50, 3.44):
        r.box(p.blue, a, a+.873, FLOOR+.04, 2.55, -.125, -.072)
        r.box(p.mist, a+.12, a+.753, 1.42, 2.27, -.072, -.035)
        r.box(p.zinc, a+.04, a+.833, .103, .32, -.072, -.041)
        r.box(p.blue, a, a+.873, FLOOR+.04, 2.55, -.277, -.239)
        r.box(p.mist, a+.12, a+.753, 1.42, 2.27, -.295, -.277)
        r.box(p.zinc, a+.04, a+.833, .103, .32, -.303, -.276)
        r.box(p.yellow, a+.087, a+.786, 1.03, 1.105, -.371, -.292)
        for u in (a+.171, a+.702):
            r.box(p.frame, u-.045, u+.045, .963, 1.162, -.328, -.269)
    for u in (3.28, 3.53):
        r.box(p.nickel, u-.025, u+.025, .92, 1.25, -.074, .054)
    for u in (2.43, 4.38):
        m.beam(p.frame, r.at(u, 2.70, .01), r.at(u, 2.915, .47), .046)
    r.box(p.zinc, 2.17, 4.64, 2.90, 2.99, -.02, .57)
    r.box(p.yellow, 2.17, 4.64, 2.88, 2.965, .56, .591)
    r.box(p.frame, -.85, .61, .64, 1.96, -.015, .18)
    for u in (-.48, .24):
        r.box(p.zinc, u-.319, u+.319, .702, 1.894, .18, .228)
        for j in range(3):
            r.box(p.frame, u-.21, u+.21, 1.56+j*.068, 1.594+j*.068, .228, .252)
        m.cyl(p.zinc, r.at(u, .352, .083), .047, .626, 8)


def _spanner(m, mat, x, y, z, length):
    """Combination wrench. The tower carries the same open jaw and through-eye as the stock."""
    def at(u, v, d):
        return x+length*u, y+length*v, z+length*d

    outline = [(-.033, .148), (-.033, .748), (-.104, .813), (-.121, .926),
               (-.083, .997), (-.063, .884), (.026, .851), (.081, .963),
               (.124, .899), (.112, .818), (.038, .755), (.033, .148)]
    m.profile(mat, [(x+u*length, y+v*length) for u, v in outline],
              z-.018*length, z+.018*length)
    near, far = [], []
    for i in range(8):
        a = tau*i/8
        for ring, d in ((near, -.022), (far, .022)):
            ring.append([at(r*cos(a), .092+r*sin(a), d) for r in (.092, .049)])
    for i in range(8):
        a, b, c, d = near[i-1], near[i], far[i], far[i-1]
        m.quad(mat, a[0], a[1], b[1], b[0])
        m.quad(mat, d[0], c[0], c[1], d[1])
        m.quad(mat, a[0], b[0], c[0], d[0])
        m.quad(mat, a[1], d[1], c[1], b[1])


def _frontage(m, p):
    # Mitred rain canopy. The braces land on the brick piers beside the door.
    canopy = [(-2.10, -3.72), (-2.10, -4.84), (-1.84, -5.10),
              (1.84, -5.10), (2.10, -4.84), (2.10, -3.72)]
    m.prism(p.frame, canopy, 2.815, 2.875)
    m.prism(p.yellow, canopy, 2.875, 3.075)
    m.prism(p.zinc, [(x*.955, z+.047) for x, z in canopy], 3.075, 3.110)
    for x in (-1.48, 1.48):
        m.beam(p.frame, (x, 2.29, -3.84), (x, 2.845, -4.88), .079)
        m.box(p.frame, (x, 2.31, -3.831), (.178, .271, .095))
        m.box(p.nickel, (x, 2.231, -3.89), (.047, .047, .035))
    for x in (-.68, .68):
        m.cyl(p.lamp, (x, 2.803, -4.45), .116, .027, 12)

    # Riveted fascia with a deep return, blocked out between the original piers.
    f = _Wall(m, 0, FRONT, 1, 0)
    f.box(p.frame, -5.88, 5.88, 3.065, 4.06, -.012, .145)
    f.box(p.blue, -5.83, 5.83, 3.086, 3.143, .144, .219)
    f.box(p.yellow, -5.78, 5.78, 3.980, 4.033, .143, .242)
    m.sign("RIVET  TOOLROOM", (0, 3.617, -3.961), 8.53, .604, color="#fff1cd")
    for hand in (-1, 1):
        x = hand*5.01
        f.box(p.blue, x-.52, x+.52, 3.21, 3.895, .145, .181)
        for k in range(3):
            u = x+(k-1)*.233
            m.beam(p.yellow, (u+.104, 3.325, -4.016), (u-.104, 3.782, -4.016), .114, .064)
        for dx in (-.452, .452):
            for h in (3.28, 3.83):
                m.box(p.nickel, (x+dx, h, -3.998), (.047, .047, .044))
    # The rail wraps all four elevations, supporting the upper-floor overhang.
    m.box(p.stone, (0, 4.135, .30), (11.98, .15, 8.76))
    for hand in (-1, 1):
        m.box(p.frame, (hand*5.857, 3.91, .36), (.138, .30, 8.32))
        m.box(p.blue, (hand*5.88, 3.79, .37), (.151, .08, 8.38))
    m.box(p.frame, (0, 3.91, 4.545), (11.72, .296, .169))


def _office_wall(w, p, a, b, count, fins=False):
    """Cream piers, inset sashes and the projecting brise-soleil of the plan room."""
    w.box(p.stucco, a, b, 4.21, 4.96, -.31, 0)
    w.box(p.stucco, a, b, 7.03, 7.57, -.31, 0)
    step = (b-a)/count
    for i in range(count):
        left, right = a+i*step, a+(i+1)*step
        for s, t in ((left, left+.235), (right-.235, right)):
            w.box(p.stucco, s, t, 4.96, 7.03, -.31, 0)
        _window(w, p, left+.235, right-.235, 4.96, 7.03, 3)
    if fins:
        for i in range(count+1):
            u = a+i*step
            if i in (0, count):
                u += .105 if i == 0 else -.105
            w.box(p.stucco, u-.109, u+.109, 4.43, 7.46, 0, .344)
            w.box(p.blue, u-.042, u+.042, 4.54, 7.36, .34, .373)
            w.m.beam(p.frame, w.at(u, 6.46, .22), w.at(u, 6.95, .725), .063)
        for d in (.425, .682):
            w.box(p.yellow, a-.114, b+.114, 6.964, 7.057, d-.109, d+.109)
        w.box(p.frame, a-.133, b+.133, 6.913, 6.98, .72, .811)
        w.box(p.blue, a-.133, b+.133, 7.235, 7.328, .018, .235)


def _office(m, p):
    # Solid upper floor with individually modelled openings on all elevations.
    _block(m, p.stucco, -5.26, 5.26, 4.21, 7.57, -3.23, 3.93)
    _office_wall(_Wall(m, 0, -3.54, 1, 0), p, -3.14, 5.57, 3, True)
    _office_wall(_Wall(m, 0, 4.24, -1, 0), p, -5.57, 5.57, 3)
    _office_wall(_Wall(m, 5.57, 0, 0, 1), p, -3.23, 3.93, 2)
    _office_wall(_Wall(m, -5.57, 0, 0, -1), p, -3.93, -.34, 1)
    for x in (-5.35, 5.35):
        for y in (.63, 2.58, 4.37, 6.91):
            m.box(p.frame, (x, y, 4.56 if y < 4.1 else 4.34), (.21, .074, .254))
        m.cyl(p.zinc, (x, 1.965, 4.617), .059, 3.85, 10)
        m.cyl(p.zinc, (x, 5.944, 4.36), .059, 3.464, 10)
        m.beam(p.zinc, (x, 3.86, 4.617), (x, 4.24, 4.36), .115)

    # A giant forged combination spanner gives the stair tower its street emblem.
    _block(m, p.brick, -5.77, -3.14, 4.21, 9.17, -4.04, .34)
    _block(m, p.stucco, -5.91, -3.00, 9.17, 9.36, -4.15, .45)
    _block(m, p.frame, -5.95, -2.96, 9.36, 9.442, -4.195, .495)
    _block(m, p.brick, -5.37, -3.54, 9.442, 9.69, -4.06, -3.13)
    _block(m, p.stone, -5.46, -3.45, 9.69, 9.78, -4.139, -3.051)
    m.box(p.frame, (-4.455, 6.781, -4.104), (1.719, 4.354, .192))
    m.box(p.blue, (-4.455, 6.781, -4.208), (1.497, 4.146, .074))
    for x in (-5.37, -3.54):
        m.box(p.stucco, (x, 6.80, -4.14), (.154, 4.71, .306))
    _spanner(m, p.yellow, -4.455, 4.995, -4.305, 3.57)
    # Climbing clerestory treads and cast sills on the return of the stair.
    side = _Wall(m, -5.77, 0, 0, -1)
    for i in range(3):
        u, y = 1.77+i*.881, 5.69+i*.723
        side.box(p.frame, u-.365, u+.365, y-.982, y+.982, 0, .11)
        side.pane(p.mist, u-.29, u+.29, y-.891, y+.891, .117)
        side.box(p.stone, u-.41, u+.41, y-1.026, y-.925, 0, .192)
        side.box(p.frame, u-.309, u+.309, y+.291, y+.346, .099, .163)


def _roof(m, p):
    m.box(p.zinc, (0, 7.653, .35), (11.51, .166, 8.178))
    for x in (-5.661, 5.661):
        m.box(p.frame, (x, 7.765, .35), (.154, .128, 8.174))
    for z in (-3.643, 4.343):
        m.box(p.stucco, (0, 7.804, z), (11.55, .243, .167))
        m.box(p.frame, (0, 7.963, z), (11.59, .081, .221))
    # Repeated northlights have standing seams, closed cheeks and a gutter at the foot.
    a, b = -2.83, 5.38
    for start, peak in ((-3.12, 8.997), (.59, 8.83)):
        end = start+3.455
        m.beam(p.zinc, ((a+b)/2, peak, start), ((a+b)/2, 7.785, end), b-a+.21, .127)
        for x in (a, b):
            side = _Wall(m, x, 0, 0, 1 if x > 0 else -1)
            front, back = (v*side.tz for v in (start, end))
            tri = [side.at(front, 7.736, 0), side.at(front, peak, 0), side.at(back, 7.736, 0)]
            m.tri(p.stucco, *(tri if x > 0 else tri[::-1]))
        for i in range(9):
            x = a+(b-a)*i/8
            m.beam(p.frame, (x, peak+.073, start), (x, 7.858, end), .041, .057)
            m.box(p.frame, (x, (peak+7.736)/2, start), (.075, peak-7.736, .123))
            if i < 8:
                w = _Wall(m, 0, start, 1, 0)
                w.pane(p.mist if i % 3 else p.sky, x, x+(b-a)/8, 7.736, peak, -.043)
        m.box(p.frame, ((a+b)/2, peak, start), (b-a+.23, .144, .193))
        m.box(p.frame, ((a+b)/2, 7.786, end), (b-a+.23, .118, .241))

    # A rooftop extractor with a folded weather cap is tucked behind the tower.
    m.box(p.frame, (-4.28, 7.872, 2.16), (1.53, .272, 1.81))
    m.box(p.zinc, (-4.28, 8.298, 2.16), (1.312, .58, 1.591))
    for i in range(4):
        m.box(p.frame, (-4.28, 8.11+.105*i, 2.976), (1.14, .053, .103))
    m.cyl(p.zinc, (-4.28, 8.783, 2.16), .387, .39, 12)
    m.cyl(p.frame, (-4.28, 9.071, 2.16), .574, .195, 12, top_radius=.311)


def _tool_rail(m, p, x, z, y, count, size):
    """Graduated spanners on individual pins across the rail."""
    for i in range(count):
        length = size*(1-.46*i/(count-1))
        u = x+(i-.5*(count-1))*size*.33
        _spanner(m, p.nickel, u, y-length, z, length)
        m.box(p.yellow, (u-.012, y-.078*length, z+.037), (.027, .031, .142))
    m.box(p.frame, (x, y-.035, z+.083), (count*size*.33+.075, .075, .052))


def _vise(m, p, x, z, y):
    # The moving jaw, short screw and transverse handle are visible from the street.
    m.cyl(p.frame, (x, y+.033, z), .167, .066, 12)
    m.box(p.blue, (x, y+.144, z), (.282, .174, .215))
    m.box(p.frame, (x-.126, y+.17, z), (.572, .089, .138))
    for u in (-.296, .091):
        m.box(p.blue, (x+u, y+.235, z), (.108, .209, .239))
        m.box(p.nickel, (x+u, y+.337, z), (.124, .053, .258))
    m.beam(p.nickel, (x-.392, y+.308, z+.074), (x-.392, y+.063, z-.081), .026)


def _case(m, p, paint, x, y, z, yaw=0):
    """One labelled steel carry case with a recessed joint and open handle."""
    def at(u, v, d):
        return x+u*cos(yaw)+d*sin(yaw), y+v, z+d*cos(yaw)-u*sin(yaw)

    angle = yaw*360/tau
    m.box(paint, at(0, .124, 0), (.48, .248, .29), angle)
    m.box(p.black, at(0, .174, 0), (.491, .023, .302), angle)
    m.box(p.cream, at(.082, .098, -.151), (.175, .058, .017), angle)
    for u in (-.093, .093):
        m.box(p.black, at(u, .277, 0), (.027, .059, .037), angle)
    m.box(p.black, at(0, .311, 0), (.216, .038, .041), angle)


def _outfit(m, p, x, z, jacket, hat):
    """Workwear on full-height shop forms. The safety bands wrap the sleeves."""
    for hand in (-1, 1):
        u = x+hand*.137
        m.box(p.frame, (u, .942, z), (.199, .806, .224))
        shoe = [(u+s, z+t) for s, t in (
            (-.106, .134), (-.112, -.164), (-.078, -.227),
            (.078, -.227), (.112, -.164), (.106, .134))]
        m.prism(p.black, shoe, .412, .548)
        m.prism(p.yellow, shoe, .392, .412)
        m.box(p.wood, (u, .587, z), (.207, .171, .249))
        m.box(p.zinc, (u, .737, z), (.202, .051, .228))
    # Taper the torso into the collar, leaving the sleeve cuffs clear of the pockets.
    body = [(-.262, 1.217), (.262, 1.217), (.224, 1.523), (.251, 1.781),
            (.145, 1.849), (-.145, 1.849), (-.251, 1.781), (-.224, 1.523)]
    m.profile(jacket, [(x+u, y) for u, y in body], z-.152, z+.141)
    m.box(p.nickel, (x, 1.495, z), (.489, .061, .315))
    m.box(p.black, (x, 1.52, z-.161), (.023, .586, .022))
    for hand in (-1, 1):
        for mat, a, b in ((jacket, 0, .57), (p.nickel, .57, .70),
                          (jacket, .70, .91), (p.black, .91, 1)):
            def at(t):
                return x+hand*(.226+.129*t), 1.769-.529*t, z-.082*t

            m.beam(mat, at(a), at(b), .151, .176)
        m.box(p.frame, (x+hand*.131, 1.612, z-.164), (.141, .122, .036))
        m.box(jacket, (x+hand*.131, 1.663, z-.187), (.155, .042, .027))
        m.beam(p.cream, (x+hand*.141, 1.814, z-.169),
               (x+hand*.023, 1.681, z-.169), .052, .029)
    m.cyl(p.black, (x, 1.871, z), .096, .116, 10)
    m.cyl(p.cream, (x, 2.012, z), .092, .214, 10, top_radius=.125)
    m.cyl(hat, (x, 2.123, z-.026), .165, .029, 14)
    m.cyl(hat, (x, 2.179, z), .137, .104, 14, top_radius=.107)
    m.cyl(hat, (x, 2.251, z), .107, .041, 14, top_radius=.061)
    m.box(hat, (x, 2.27, z), (.042, .032, .173))


def _displays(m, p):
    for x in (-3.54, 3.54):
        m.box(p.frame, (x, .184, -2.876), (3.271, .288, 1.086))
        m.box(p.wood, (x, .36, -2.876), (3.338, .064, 1.165))
        m.box(p.frame, (x, 2.739, -2.964), (3.34, .116, .333))
        m.box(p.lamp, (x, 2.672, -2.964), (3.087, .035, .19))
        for dx in (-1.19, 1.19):
            m.box(p.frame, (x+dx, 3.292, -2.964), (.038, 1.036, .038))

    _outfit(m, p, -4.394, -2.88, p.red, p.yellow)
    _outfit(m, p, -2.693, -2.80, p.blue, p.cream)
    for i, mat in enumerate((p.frame, p.yellow, p.blue)):
        m.box(mat, (-3.526, .443+.102*i, -3.019), (.506, .102, .401))
        m.box(p.cream, (-3.526, .443+.102*i, -3.223), (.162, .068, .013))

    # Window workbench and an upright panel in the outer half of the glass.
    m.box(p.red, (3.54, .648, -2.903), (3.146, .512, .862))
    m.box(p.wood, (3.54, .95, -2.906), (3.248, .092, .924))
    for x in (2.498, 3.54, 4.582):
        for y in (.531, .772):
            m.box(p.frame, (x, y, -3.35), (.986, .206, .049))
            m.box(p.nickel, (x, y+.033, -3.386), (.566, .039, .05))
    m.box(p.frame, (4.38, 1.638, -2.541), (1.496, 1.285, .084))
    m.box(p.blue, (4.38, 1.644, -2.593), (1.388, 1.16, .025))
    _tool_rail(m, p, 4.38, -2.705, 2.064, 7, .528)
    _case(m, p, p.yellow, 4.319, .996, -3.042)
    _case(m, p, p.red, 4.836, .996, -3.028)
    _vise(m, p, 2.75, -3.019, .996)


def _racks(m, p):
    # Low shelves leave the upper panes uncovered. Each run has one taller
    # section on the brick pier, lit by a narrow strip under the valance.
    for hand in (-1, 1):
        w = _Wall(m, hand*5.493, 0, 0, -hand)
        a, b = sorted((-hand*3.54, hand*1.83))
        w.box(p.frame, a, b, FLOOR, .23, .019, .741)
        w.box(p.wood, a, b, .053, 1.89, .04, .088)
        for u in (a, -.902, .902, -hand*1.813, b):
            w.box(p.frame, u-.034, u+.034, .22, 1.92, .078, .701)
        for y in (.237, .788, 1.32, 1.83):
            w.box(p.wood, a-.045, b+.045, y, y+.063, .056, .758)
            w.box(p.blue, a-.045, b+.045, y-.011, y+.061, .744, .79)
        for i, u in enumerate((-1.37, -.603, 0, .603, 1.37, -hand*2.236, -hand*3.026)):
            width = .465 if i % 2 else .511
            h = (.383, .335, .422)[i % 3]
            w.box(p.wood, u-width/2, u+width/2, .30, .30+h, .167, .646)
            w.box(p.cream, u-.078, u+.078, .42, .508, .643, .66)
        for i in range(3):
            paint = (p.red, p.yellow, p.blue)[i]
            u = -.564+i*.564
            _case(m, p, paint, *w.at(u, .851, .418), yaw=hand*tau/4)
            for j in range(2):
                x, _, z = w.at(u-.119+.243*j, 0, .404)
                m.cyl(paint, (x, 1.552, z), .109, .338, 8)
                m.cyl(p.nickel, (x, 1.724, z), .115, .032, 8)
                w.box(p.cream, u-.197+.243*j, u-.048+.243*j, 1.467, 1.619, .49, .518)
        # Boxed instruments, folded canvas and replacement kits on the wings.
        for i, center in enumerate((-1.37, 1.37, -hand*2.236, -hand*3.026)):
            for j, y in enumerate((.851, 1.383)):
                for k in range(2 if i % 2 else 3):
                    h = .111 if i % 2 == 0 else .18
                    paint = (p.red, p.blue, p.cream, p.yellow, p.frame)[(i+j+k) % 5]
                    w.box(paint, center-.325, center+.325, y+k*h, y+(k+1)*h-.005, .134, .632)
                    w.box(p.cream, center-.089, center+.089, y+k*h+.026, y+k*h+.07, .632, .65)
        w.box(p.frame, -.847, .847, 1.893, 2.864, 0, .154)
        w.box(p.blue, -.794, .794, 1.932, 2.794, .153, .178)
        for i in range(5):
            u = -.605+i*.302
            w.box(p.wood, u-.021, u+.021, 2.043, 2.602, .178, .224)
            w.box(p.red if i % 2 else p.yellow, u-.037, u+.037, 2.026, 2.226, .174, .234)
            w.box(p.nickel, u-.111, u+.111, 2.526, 2.631, .166, .248)
        w.box(p.frame, -.894, .894, 2.821, 2.935, 0, .47)
        w.box(p.lamp, -.778, .778, 2.804, 2.824, .309, .425)


def _service_wall(m, p):
    m.box(p.frame, (0, .504, 3.84), (4.288, .928, .68))
    m.box(p.wood, (0, 1.017, 3.802), (4.404, .098, .755))
    m.box(p.blue, (0, 1.849, 4.115), (4.341, 1.566, .132))
    m.box(p.frame, (0, 2.857, 4.09), (4.341, .45, .186))
    m.sign("SERVICE", (0, 2.865, 3.98), 2.02, .34, color="#fff4c9")
    for x in (-1.561, 1.561):
        m.box(p.yellow, (x, 2.867, 3.982), (.723, .057, .045))
    _tool_rail(m, p, -1.094, 3.942, 2.443, 9, .626)
    m.box(p.frame, (.485, 2.205, 4.02), (.923, .059, .118))
    for i in range(6):
        x = .146+.136*i
        m.box(p.red if i % 2 else p.yellow, (x, 2.24, 3.925), (.074, .251, .077))
        m.box(p.nickel, (x, 1.949, 3.929), (.026, .337, .026))
    # A sequence of descending carpenter's squares and a rack of spare sockets.
    for i in range(3):
        x, y = 1.174+.194*i, 2.432-.187*i
        m.box(p.nickel, (x, y-.27, 4.006), (.075, .581, .086))
        m.box(p.yellow, ((x+1.983)/2, y, 4.010), (1.983-x, .089, .087))
    m.box(p.frame, (-.172, 1.442, 3.935), (2.16, .067, .28))
    for i in range(10):
        h = .157-.007*i
        m.cyl(p.nickel, (-1.104+i*.201, 1.476+h/2, 3.887), .068-i*.003, h, 8)
    _case(m, p, p.yellow, -1.781, 1.066, 3.713)
    _case(m, p, p.red, 1.622, 1.066, 3.751)


def _counter(m, p):
    # The bullnose is the nearest solid face on the path from the entrance.
    m.box(p.frame, (0, .539, DESK), (4.106, .998, .814))
    m.box(p.black, (0, .111, DESK-.404), (4.066, .142, .059))
    for i in range(4):
        x = -1.524+i*1.016
        m.box(p.blue, (x, .509, DESK-.416), (.982, .624, .066))
        m.box(p.red, (x, .918, DESK-.421), (.982, .149, .074))
        m.box(p.nickel, (x, .924, DESK-.478), (.497, .035, .071))
        m.box(p.frame, (x+.315, .667, DESK-.463), (.163, .04, .044))
    edge = [(-2.127, -.337), (-1.99, -.488), (1.99, -.488),
            (2.127, -.337), (2.127, .464), (-2.127, .464)]
    m.prism(p.wood, [(x, DESK+z) for x, z in edge], 1.025, 1.119)
    m.box(p.yellow, (0, 1.061, DESK-.495), (3.969, .021, .021))
    # Customer-facing total display and the clerk's terminal behind it.
    x = .918
    m.box(p.black, (x, 1.184, DESK), (.677, .13, .455))
    m.box(p.frame, (x, 1.364, DESK), (.125, .32, .114))
    m.box(p.black, (x, 1.574, DESK), (.61, .361, .087))
    m.box(p.sky, (x, 1.574, DESK+.048), (.551, .316, .015))
    m.box(p.blue, (x, 1.57, DESK-.051), (.378, .124, .041))
    for i in range(4):
        m.box(p.lamp, (x-.119+.071*i, 1.57, DESK-.077), (.041, .04, .015))
    m.box(p.frame, (x, 1.151, DESK+.342), (.536, .064, .165))
    # A bench caliper sits open on a dark measuring mat beside the work order.
    m.box(p.frame, (-.756, 1.129, DESK-.048), (.883, .020, .535))
    m.box(p.nickel, (-.733, 1.15, DESK-.056), (.629, .022, .052))
    for dx in (-.996, -.778):
        m.box(p.nickel, (dx, 1.151, DESK-.127), (.045, .024, .193))
    m.box(p.zinc, (-.772, 1.165, DESK-.054), (.123, .041, .109))
    m.box(p.cream, (.051, 1.13, DESK-.113), (.294, .022, .365), -9)
    m.box(p.red, (.263, 1.129, DESK-.163), (.019, .02, .206), 5)


def _lighting(m, p):
    for z in PENDANTS:
        m.box(p.frame, (0, 3.697, z), (11.095, .206, .166))
        m.box(p.blue, (0, 3.589, z), (11.113, .061, .268))
        for x in (-3.72, 0, 3.72):
            m.cyl(p.black, (x, 3.51, z), .024, .31, 8)
            m.cyl(p.yellow, (x, 3.321, z), .285, .202, 12, top_radius=.092)
            m.cyl(p.lamp, (x, 3.218, z), .257, .022, 12)


def build(m):
    p = _palette(m)
    _ground_shell(m, p)
    _frontage(m, p)
    _office(m, p)
    _roof(m, p)
    _displays(m, p)
    _racks(m, p)
    _service_wall(m, p)
    _counter(m, p)
    _lighting(m, p)
