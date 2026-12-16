"""Toro auto salvage yard, with a pedestal material handler above the sorting bays."""

from math import ceil, cos, dist, radians, sin, tau
from random import Random
from types import SimpleNamespace

from architecture.geometry import cross, normalized, polygon, subtract


TITLE = "Двор металлолома Toro"
CATEGORY = "Промзона"

GRADE = .12
FRONT, BACK, WEST, EAST = -9.60, 10.36, -14.18, 14.18
GATE_LEFT, GATE_RIGHT = -3.76, 2.46
OFFICE_FRONT, OFFICE_BACK = -9.03, -5.91
OFFICE_LEFT, OFFICE_RIGHT = -13.49, -6.68


def _spot(name, location, pitch, strength, reach):
    return ({"name": name, "translation": location,
             "rotation": (sin(pitch / 2), 0, 0, cos(pitch / 2))},
            {"type": "spot", "color": (1, .84, .65), "intensity": strength, "range": reach,
             "spot": {"innerConeAngle": .37, "outerConeAngle": .80}})


YARD_LIGHTS = ((12.86, 5.57, -.17), (-12.60, 5.66, 8.44))
DOOR_LIGHT = (-8.60, 2.96, OFFICE_FRONT - .27)
LIGHTS = [_spot("Toro office entry", DOOR_LIGHT, -1.29, 1.37, 7.0)]
LIGHTS.extend(_spot(f"Toro sorting area {i}", p, -.98, 3.8, 14.0)
              for i, p in enumerate(YARD_LIGHTS, start=1))


def _finishes(m):
    return SimpleNamespace(
        foundation=m.mat("Toro precast slab edge", "#8f8574", .91, finish="concrete"),
        concrete=m.mat("Toro sun-bleached apron", "#aaa18b", .92, finish="concrete"),
        yard=m.mat("Toro dusty sorting pad", "#79736a", .94, finish="concrete"),
        fill=m.mat("Toro compacted fines and patchwork", "#87806e", .96, finish="concrete"),
        seam=m.mat("Toro slab scores and drain slots", "#5c574e", .91),
        stain=m.mat("Toro mineral oil and rubber", "#605951", .93, finish="concrete"),
        steel=m.mat("Toro mill scale steel", "#4a4b45", .63, .37),
        zinc=m.mat("Toro salt dulled galvanising", "#8e9287", .59, .54),
        chrome=m.mat("Toro bright polished rods", "#bbc4be", .27, .73),
        rubber=m.mat("Toro rubber hoses and sidewalls", "#302e2a", .85),
        rust=m.mat("Toro oxide exposed to sea air", "#81543a", .83, .20),
        dark_rust=m.mat("Toro deep rust at folds", "#654333", .93, .12),
        pale_rust=m.mat("Toro chalked orange oxide", "#a6704c", .83, .13),
        fence=tuple(m.mat(f"Toro fence steel {i + 1}", color, .64, .31)
                    for i, color in enumerate(("#aba395", "#9ba09a", "#9c9284", "#8a9490"))),
        red=tuple(m.mat(f"Toro red office siding {i + 1}", color, .73, .20)
                  for i, color in enumerate(("#ac5943", "#bc6249", "#9c523d"))),
        trim=m.mat("Toro putty painted frames", "#c2af8d", .64, .11),
        roof=m.mat("Toro warm grey standing seams", "#838478", .70, .29),
        liner=m.mat("Toro cream office lining", "#c1b899", .87),
        timber=m.mat("Toro used Douglas fir", "#907452", .83, finish="wood"),
        faded_paint=m.mat("Toro worn traffic ochre", "#c1a14f", .80),
        yellow=m.mat("Toro handler saffron enamel", "#e4aa34", .49, .24),
        golden=m.mat("Toro handler bright panel edges", "#f1bd52", .42, .20),
        amber=m.mat("Toro cast gold and faded paint", "#ae762b", .63, .30),
        glass=m.mat("Toro dusty office glass", "#83a19e", .22, .10, alpha=.42),
        cab_glass=m.mat("Toro blue green cab glazing", "#507978", .19, .20, alpha=.55),
        lamp=m.mat("Toro warm work light lens", "#fff0c7", .26, emission=.91),
        beacon=m.mat("Toro amber safety beacon", "#ef963c", .35, emission=.26),
        cream=m.mat("Toro enamel signs and paint marks", "#d8c49d", .72, .03),
        marine=m.mat("Toro sea green bin enamel", "#557479", .75, .21),
        teal=m.mat("Toro old aqua car enamel", "#6e9790", .57, .20),
        red_car=m.mat("Toro bleached vermilion car enamel", "#b65c45", .57, .17),
        mustard=m.mat("Toro dusty golden car enamel", "#baa36d", .62, .18),
        ivory=m.mat("Toro sun faded ivory car enamel", "#c6ba9b", .58, .15),
        blue=m.mat("Toro faded harbour blue car enamel", "#637f89", .58, .21),
        car_glass=m.mat("Toro cracked automotive glass", "#4a6360", .46, .23, alpha=.59),
        red_lens=m.mat("Toro scavenged ruby tail lenses", "#8e3f31", .42, .17),
    )


def _frame(x, z, yaw=0, y=0):
    angle = radians(yaw)
    c, s = cos(angle), sin(angle)

    def at(u, h, v):
        return x + c*u + s*v, y + h, z - s*u + c*v

    return at


def _lerp(a, b, t):
    return tuple(u + (v-u)*t for u, v in zip(a, b))


def _rod(m, mat, a, b, radius, sides=10):
    axis = normalized(subtract(b, a))
    reference = (0, 1, 0) if abs(axis[1]) < .99 else (1, 0, 0)
    u = normalized(cross(reference, axis))
    v = cross(axis, u)
    offsets = [tuple(radius * (u[k] * cos(tau*i/sides) + v[k] * sin(tau*i/sides)) for k in range(3))
               for i in range(sides)]
    low, high = [[tuple(x+y for x, y in zip(center, d)) for d in offsets] for center in (a, b)]
    for j in range(sides):
        i = j - 1
        m.quad(mat, low[i], low[j], high[j], high[i])
        m.tri(mat, a, low[j], low[i])
        m.tri(mat, b, high[i], high[j])


def _profile(m, mat, at, shape, low, high):
    ring, cap = polygon(shape)
    back = [at(u, h, low) for u, h in ring]
    front = [at(u, h, high) for u, h in ring]
    for a, b, c in cap:
        m.tri(mat, back[c], back[b], back[a])
        m.tri(mat, front[a], front[b], front[c])
    for i in range(len(ring)):
        m.quad(mat, back[i-1], back[i], front[i], front[i-1])


def _ribs(m, mat, edge, at, start, end, bottom, top, pitch):
    """An enclosed sheet with trapezoidal ribs on both faces."""
    count = ceil((end-start) / pitch)
    fold = []
    for i in range(count):
        x = start + i*(end-start)/count
        step = (end-start)/count
        fold.extend((x + t*step, depth) for t, depth in ((0, 0), (.17, -.042), (.48, -.042), (.67, 0)))
    fold.append((end, 0))
    for (u, a), (v, b) in zip(fold, fold[1:]):
        al, ar = at(u, bottom, a), at(v, bottom, b)
        bl, br = at(u, top, a), at(v, top, b)
        cl, cr = at(u, bottom, a+.021), at(v, bottom, b+.021)
        dl, dr = at(u, top, a+.021), at(v, top, b+.021)
        m.quad(mat, al, bl, br, ar)
        m.quad(mat, cl, cr, dr, dl)
        m.quad(edge, bl, dl, dr, br)
        m.quad(edge, al, ar, cr, cl)
    m.quad(edge, at(start, bottom, 0), at(start, bottom, .021),
           at(start, top, .021), at(start, top, 0))
    m.quad(edge, at(end, bottom, 0), at(end, top, 0),
           at(end, top, .021), at(end, bottom, .021))


def _site(m, f):
    left, right = GATE_LEFT-.06, GATE_RIGHT+.04
    foot, crest, apron = -11.02, -10.16, .133
    notch = [(left, foot), (left, crest), (right, crest), (right, foot)]
    footprint = [(-14.76, -10.58), (-14.30, foot), *notch, (14.33, foot), (14.76, -10.58),
                 (14.76, 10.61), (14.42, 10.98), (-14.42, 10.98), (-14.76, 10.61)]
    m.prism(f.foundation, footprint, 0, .093)
    m.prism(f.yard, footprint, .093, GRADE)
    m.prism(f.concrete, [(-14.74, -10.58), (-14.29, foot), *notch, (14.32, foot),
                         (14.74, -10.58), (14.74, -9.84), (right, -9.84), (right, -4.58),
                         (left, -4.58), (left, -9.53), (-14.74, -9.53)], GRADE, apron)
    m.quad(f.concrete, (left, 0, foot), (left, apron, crest), (right, apron, crest), (right, 0, foot))
    m.tri(f.concrete, (left, 0, foot), (left, 0, crest), (left, apron, crest))
    m.tri(f.concrete, (right, 0, foot), (right, apron, crest), (right, 0, crest))
    m.prism(f.fill, [(2.57, -8.97), (13.94, -8.79), (13.94, 8.29), (10.02, 10.21),
                     (4.11, 9.8), (2.88, 3.42), (3.45, -.67)], GRADE, .125)
    m.prism(f.fill, [(-13.95, -.79), (-10.77, -1.06), (-7.15, .55), (-6.89, 8.59),
                     (-9.74, 10.25), (-14.02, 10.20)], GRADE, .125)
    for x in (-11.55, -7.46, 6.40, 10.46):
        m.box(f.seam, (x, .135, -10.40), (.021, .003, 1.12))

    def mark(mat, x, z, width, length, height=.134):
        a, b = x-width/2, z-length/2
        c, d = x+width/2, z+length/2
        m.quad(mat, (a, height, b), (a, height, d), (c, height, d), (c, height, b))

    for z in (-8.90, -6.43):
        mark(f.seam, -.66, z, 6.28, .026)
    mark(f.steel, -.63, -9.62, 5.67, .31)
    for i in range(53):
        mark(f.rubber, -3.38+i*.106, -9.62, .031, .205, .135)
    for x in (-2.72, 1.42):
        mark(f.seam, x, -7.48, .028, 3.76)
        for z in (-8.76, -7.28, -5.79):
            mark(f.faded_paint, x, z, .10, .84, .135)
    mark(f.faded_paint, -.64, -8.12, .18, .78)
    m.tri(f.faded_paint, (-1.0, .135, -7.86), (-.64, .135, -7.38), (-.28, .135, -7.86))
    for x, z, size, yaw in ((-6.28, -.75, 1.85, 26), (3.9, -3.02, 1.45, -19), (9.67, 2.36, 1.31, 78),
                            (-.62, 1.85, 2.03, -21), (-5.85, 5.30, 2.20, 54), (4.88, 8.57, 1.52, 23)):
        place = _frame(x, z, yaw)
        ring = [(-.93, -.13), (-.59, -.35), (.17, -.31), (.83, -.16), (.70, .24),
                (.24, .38), (-.79, .19)]
        plan = [(a, b) for a, _, b in (place(u*size, 0, v*size) for u, v in ring)]
        m.prism(f.stain, plan, .126, .129)


def _perimeter(m, f):
    def run(x, z, yaw, length, count, height, palette):
        at = _frame(x, z, yaw)
        span = length / count
        m.beam(f.foundation, at(0, .23, .017), at(length, .23, .017), .23, .21)
        for i in range(count):
            u, v = i*span + .06, (i+1)*span - .06
            steel = f.fence[(i + palette) % len(f.fence)]
            _ribs(m, steel, f.zinc, at, u, v, .255, height - .07, .184)
            for h in (.38, height-.16):
                m.beam(f.steel, at(u, h, .065), at(v, h, .065), .082, .084)
            m.beam(f.rust, at(u, .288, -.018), at(v, .288, -.018), .087, .108)
            m.beam(f.zinc, at(u, height-.056, -.011), at(v, height-.056, -.011), .111, .078)
            if (i + palette) % 3 == 1:
                m.box(steel, at(v-.58, .92, -.054), (.96, .65, .041), yaw)
                for p in (v-1.00, v-.16):
                    for h in (.64, 1.20):
                        m.box(f.rust, at(p, h, -.080), (.025, .025, .021), yaw)
            # Runoff follows the rib crest under the most exposed seams.
            pitch = (v-u) / ceil((v-u)/.184)
            for side in (-1, 1):
                depth = -.0435 if side == -1 else -.0195
                for rib in (0, 3, 5, 9):
                    a = u + (rib + .19) * pitch
                    b = a + pitch*.27
                    if b > v:
                        break
                    top = .49 + .14*((i + rib + palette) % 4)
                    points = (at(a, .31, depth), at(a + pitch*.06, top, depth),
                              at(b, top-.11, depth), at(b, .33, depth))
                    m.quad(f.pale_rust if rib % 2 else f.rust, *(points if side == -1 else points[::-1]))
        for i in range(count+1):
            u = i*span
            m.box(f.foundation, at(u, .18, .008), (.31, .12, .32), yaw)
            m.box(f.steel, at(u, (height+.24)/2, .002), (.136, height-.14, .146), yaw)
            m.box(f.rust, at(u, .43, .001), (.153, .34, .163), yaw)
            m.box(f.zinc, at(u, height+.064, .002), (.176, .064, .178), yaw)

    # The office is in a recess on the public side of the fence.
    recess_x, recess_z = -6.08, -5.24
    run(WEST, recess_z, 0, recess_x-WEST, 4, 1.67, 2)
    run(recess_x, recess_z, 90, recess_z-FRONT, 2, 1.76, 3)
    run(recess_x, FRONT, 0, GATE_LEFT-recess_x, 1, 1.76, 2)
    run(GATE_RIGHT, FRONT, 0, EAST-GATE_RIGHT, 5, 1.76, 0)
    run(EAST, FRONT, -90, BACK-FRONT, 9, 1.92, 0)
    run(EAST, BACK, 180, EAST-WEST, 12, 2.04, 1)
    run(WEST, BACK, 90, BACK-recess_z, 7, 1.96, 2)

    # A cantilevered sliding leaf sits beside the drive, behind the guide posts.
    at = _frame(GATE_RIGHT + .11, FRONT - .17)
    leaf = 6.42
    _ribs(m, f.fence[1], f.zinc, at, .11, leaf-.11, .26, 1.44, .196)
    m.beam(f.steel, at(0, .23, 0), at(leaf, .23, 0), .116)
    m.beam(f.steel, at(0, 1.46, 0), at(leaf, 1.46, 0), .09)
    for u in (0, 3.24, leaf):
        m.beam(f.steel, at(u, .23, 0), at(u, 1.46, 0), .096)
    for u in (.55, 5.71):
        m.box(f.steel, at(u, 1.025, -.075), (.41, .12, .15))
        m.box(f.faded_paint, at(u, 1.025, -.155), (.38, .08, .015))

    for x in (GATE_LEFT-.03, GATE_RIGHT+.07):
        for z in (FRONT-.43, FRONT+.52):
            m.cyl(f.steel, (x, .153, z), .142, .045, 12)
            m.cyl(f.yellow, (x, .59, z), .090, .85, 12)
            m.cyl(f.steel, (x, .466, z), .092, .15, 12)
            m.cyl(f.steel, (x, .790, z), .092, .15, 12)
            m.cyl(f.golden, (x, 1.028, z), .09, .029, 12, top_radius=.078)
    for x in (GATE_LEFT-.11, GATE_RIGHT+.07):
        m.box(f.rust, (x, 1.19, FRONT+.025), (.22, 1.94, .22))
        m.box(f.steel, (x, 2.178, FRONT+.025), (.26, .075, .26))
    m.box(f.steel, (10.28, 1.265, FRONT-.103), (2.57, .698, .07))
    m.box(f.faded_paint, (10.28, 1.001, FRONT-.144), (2.44, .065, .012))
    m.sign("TORO  /  MATERIALS", (10.28, 1.397, FRONT-.145), 2.29, .238, color="#f3dfaf")
    m.sign("KEEP ACCESS CLEAR", (10.28, 1.163, FRONT-.145), 2.12, .163, color="#d7cdb5")
    m.box(f.steel, (GATE_LEFT-.26, 1.626, FRONT-.164), (.52, .31, .06))
    m.sign("IN", (GATE_LEFT-.26, 1.626, FRONT-.199), .41, .224, color="#f5cb6b")


def _guard(m, f, a, b, spacing=1.16):
    def above(p, h):
        return p[0], p[1]+h, p[2]

    for h, width in ((.53, .046), (1.04, .068)):
        m.beam(f.yellow, above(a, h), above(b, h), width)
    count = ceil(dist(a, b) / spacing)
    for i in range(count+1):
        p = _lerp(a, b, i/count)
        m.beam(f.amber, p, above(p, 1.039), .055)


def _office(m, f):
    left, right, front, back = OFFICE_LEFT, OFFICE_RIGHT, OFFICE_FRONT, OFFICE_BACK
    x, z = (left+right)/2, (front+back)/2
    floor, head = .57, 3.19
    low, high = 1.38, 2.50
    win_left, win_right = left + .62, left + 3.33
    door_left, door_right = -9.18, -8.02
    m.box(f.steel, (x, .445, z), (right-left+.11, .24, back-front+.13))
    m.box(f.timber, (x, .551, z), (right-left-.08, .042, back-front-.09))
    for p in (left+.38, x, right-.38):
        for q in (front+.32, back-.32):
            m.box(f.foundation, (p, .255, q), (.63, .27, .67))
    at = _frame(0, front)
    for a, b in ((left, win_left), (win_right, door_left), (door_right, right)):
        _ribs(m, f.red[0], f.rust, at, a, b, floor, head, .173)
    for a, b, bottom, top, color in ((win_left, win_right, floor, low, 1),
                                     (win_left, win_right, high, head, 0),
                                     (door_left, door_right, 2.69, head, 1)):
        _ribs(m, f.red[color], f.rust, at, a, b, bottom, top, .173)
    for p, q, yaw, width in ((right, front, -90, back-front),
                             (right, back, 180, right-left), (left, back, 90, back-front)):
        _ribs(m, f.red[2], f.rust, _frame(p, q, yaw), 0, width, floor, head, .173)
    m.box(f.liner, (x, 1.88, back-.043), (right-left-.16, 2.63, .07))
    for p in (left+.040, right-.040):
        m.box(f.liner, (p, 1.88, z), (.067, 2.63, back-front-.16))
    for p in (left, right):
        for q in (front, back):
            m.box(f.trim, (p, 1.843, q), (.108, 2.63, .113))
    m.box(f.trim, (x, .600, front-.035), (right-left, .073, .116))
    m.box(f.steel, (x, 3.172, z), (right-left+.25, .143, back-front+.28))
    # Shallow pitch, shadow under the eave and folded metal seams.
    m.quad(f.roof, (left-.18, 3.265, front-.22), (left-.18, 3.394, back+.20),
           (right+.18, 3.394, back+.20), (right+.18, 3.265, front-.22))
    m.quad(f.roof, (left-.18, 3.223, front-.22), (right+.18, 3.223, front-.22),
           (right+.18, 3.352, back+.20), (left-.18, 3.352, back+.20))
    for a, b, u, v in ((left-.18, front-.22, right+.18, front-.22),
                       (right+.18, back+.20, left-.18, back+.20),
                       (left-.18, back+.20, left-.18, front-.22),
                       (right+.18, front-.22, right+.18, back+.20)):
        ya = 3.265 + .129*(b-front+.22)/(back-front+.42)
        yb = 3.265 + .129*(v-front+.22)/(back-front+.42)
        m.quad(f.roof, (a, ya-.042, b), (a, ya, b), (u, yb, v), (u, yb-.042, v))
    for i in range(22):
        p = left-.12 + i*.334
        m.beam(f.zinc, (p, 3.273, front-.20), (p, 3.401, back+.18), .035, .034)
    for p in (left+.12, right-.13):
        m.beam(f.zinc, (p, .14, back+.11), (p, 3.342, back+.11), .078)
    m.beam(f.zinc, (left-.13, 3.234, front-.234), (right+.13, 3.234, front-.234), .089, .087)

    window_x = (win_left+win_right)/2
    for h in (low, high):
        m.box(f.trim, (window_x, h, front-.035), (win_right-win_left+.16, .093, .16))
    for p in (win_left, window_x, win_right):
        m.box(f.trim, (p, (low+high)/2, front-.016), (.090, high-low, .112))
    for a, b in ((win_left, window_x), (window_x, win_right)):
        m.quad(f.glass, (a+.04, low+.041, front+.010), (a+.04, high-.04, front+.010),
               (b-.04, high-.04, front+.010), (b-.04, low+.041, front+.010))
        m.box(f.zinc, ((a+b)/2, 1.93, front-.028), (b-a-.07, .038, .081))
    m.box(f.trim, (window_x, low-.06, front-.116), (win_right-win_left+.22, .060, .299))
    m.box(f.steel, (window_x-.15, .973, front+.59), (2.77, .814, .81))
    m.box(f.timber, (window_x-.15, 1.411, front+.59), (2.87, .082, .87))
    m.box(f.cream, (window_x-.34, 1.459, front+.61), (.36, .018, .27), yaw=11)
    m.box(f.steel, (window_x+.70, 1.662, front+.92), (.47, .364, .14))
    m.box(f.marine, (window_x+.70, 1.683, front+.843), (.405, .280, .016))
    m.box(f.steel, (window_x-.47, 2.02, back-.34), (2.25, 2.78, .43))
    for h in (.90, 1.33, 1.76, 2.25, 2.56):
        m.box(f.timber, (window_x-.46, h, back-.52), (2.19, .06, .48))
        for i in range(5):
            p = window_x-1.28 + i*.36
            height = .16 + .031*(i % 3)
            m.box((f.trim, f.cream, f.marine)[i % 3], (p, h+.036+height/2, back-.57), (.28, height, .26))

    dx = (door_left+door_right)/2
    m.box(f.steel, (dx, 1.593, front+.035), (1.11, 2.12, .096))
    m.box(f.marine, (dx, 1.516, front-.023), (1.00, 1.93, .033))
    for p in (door_left, door_right):
        m.box(f.trim, (p, 1.63, front-.016), (.101, 2.13, .153))
    m.box(f.trim, (dx, 2.69, front-.016), (1.25, .121, .153))
    m.box(f.steel, (dx, 2.114, front-.051), (.75, .53, .042))
    m.box(f.cab_glass, (dx, 2.11, front-.077), (.645, .423, .017))
    m.box(f.zinc, (door_left+.228, 1.224, front-.087), (.146, .056, .084))
    m.box(f.trim, (dx, .582, front-.105), (1.17, .03, .164))
    m.box(f.steel, (window_x+.08, 2.876, front-.085), (3.37, .499, .08))
    m.box(f.rust, (window_x+.08, 2.652, front-.13), (3.25, .05, .016))
    m.sign("TORO AUTO SALVAGE", (window_x+.08, 2.902, front-.130), 3.15, .339, color="#f2daba")
    m.sign("OFFICE", (dx, 1.721, front-.045), .62, .130, color="#e7d6b3")

    platform_z = front-.38
    m.box(f.steel, (dx, .520, platform_z), (1.48, .106, .76))
    m.box(f.foundation, (dx, .173, platform_z-.65), (1.70, .103, 1.53))
    for i in range(2):
        m.box(f.zinc, (dx, .255+i*.148, front-1.20+i*.296), (1.37, .073, .288))
        for p in (dx-.62, dx+.62):
            m.box(f.steel, (p, .220+i*.10, front-1.20+i*.296), (.082, .18+i*.105, .276))
    for p in (dx-.69, dx+.69):
        _guard(m, f, (p, .281, front-1.23), (p, .573, front-.67))
        _guard(m, f, (p, .573, front-.67), (p, .573, front-.10))
    lx, ly, lz = DOOR_LIGHT
    m.beam(f.steel, (lx, ly+.093, front-.031), (lx, ly+.093, lz), .082)
    m.box(f.steel, (lx, ly+.056, lz+.057), (.31, .094, .221))
    m.box(f.lamp, (lx, ly+.003, lz+.057), (.252, .025, .159))
    m.box(f.trim, (right+.19, 1.51, z+.37), (.43, .57, .90))
    for i in range(7):
        m.box(f.steel, (right+.413, 1.31+i*.064, z+.37), (.025, .023, .704))
    for q in (z+.04, z+.68):
        m.beam(f.steel, (right+.042, 1.00, q), (right+.36, 1.27, q), .056)
    m.beam(f.zinc, (right+.071, .66, z+.97), (right+.071, 2.43, z+.97), .040)
    m.box(f.steel, (right+.096, 2.28, z+.97), (.12, .39, .335))
    m.box(f.steel, (right+.11, 1.95, back-.26), (.24, .378, .26))
    m.box(f.cream, (right+.238, 1.95, back-.26), (.024, .274, .19))


def _handler_stairs(m, f):
    front, back = -4.01, -2.89
    center = (front+back)/2
    for x0, x1, y0, y1, count in ((-12.14, -9.05, GRADE, 2.11, 11),
                                    (-7.92, -4.83, 2.11, 4.15, 11)):
        run = (x1-x0) / count
        rise = (y1-y0) / count
        for i in range(count):
            x = x0 + run*(i+.5)
            y = y0 + rise*(i+1)
            m.box(f.zinc, (x, y-.040, center), (run-.014, .08, 1.00))
            m.box(f.amber, (x-run*.39, y-.032, center), (.043, .071, 1.04))
            for u in (-.060, .003, .064):
                m.box(f.steel, (x+u, y+.003, center), (.014, .006, .91))
        for z in (front, back):
            m.beam(f.steel, (x0, y0+.060, z), (x1, y1-.119, z), .13, .259)
            _guard(m, f, (x0, y0+.032, z), (x1, y1, z), 1.04)
    m.box(f.steel, (-8.485, 2.027, center), (1.13, .167, 1.22))
    for z in (front, back):
        _guard(m, f, (-9.05, 2.11, z), (-7.92, 2.11, z))
        for x, top in ((-8.52, 2.027), (-5.03, 3.98)):
            m.box(f.steel, (x, (top+GRADE)/2, z), (.16, top-GRADE, .17))
            m.box(f.foundation, (x, .21, z), (.44, .18, .43))
            m.beam(f.steel, (x, top-.86, z), (x-.72, top-.05, z), .093)


def _cylinder(m, f, foot, end, size):
    gland = _lerp(foot, end, .59)
    sleeve = _lerp(foot, end, .66)
    _rod(m, f.steel, foot, gland, size, 14)
    _rod(m, f.amber, gland, sleeve, size*1.07, 14)
    _rod(m, f.chrome, sleeve, end, size*.48, 12)


def _line(m, mat, route, radius):
    for a, b in zip(route, route[1:]):
        _rod(m, mat, a, b, radius, 6)


def _grapple(m, f, x, z):
    m.cyl(f.amber, (x, 8.29, z), .255, .36, 16, top_radius=.202)
    for dx in (-.24, .24):
        _rod(m, f.steel, (x+dx*.61, 8.35, z), (x+dx*1.28, 7.77, z), .073)
        _rod(m, f.zinc, (x+dx*1.28, 7.77, z-.128), (x+dx*1.28, 7.77, z+.128), .090)
    m.cyl(f.zinc, (x, 7.87, z), .292, .125, 18)
    m.cyl(f.steel, (x, 7.64, z), .304, .345, 18, top_radius=.248)
    m.cyl(f.rust, (x, 7.35, z), .513, .277, 20, top_radius=.433)
    m.cyl(f.steel, (x, 7.20, z), .398, .217, 20, top_radius=.505)
    claw = [(.24, 7.36), (.56, 7.51), (.96, 7.41), (1.31, 7.19), (1.56, 6.87),
            (1.67, 6.54), (1.59, 6.20), (1.36, 5.94), (1.39, 6.23), (1.37, 6.46),
            (1.26, 6.71), (1.07, 6.88), (.80, 7.00), (.42, 6.99), (.25, 7.13)]
    for i in range(5):
        at = _frame(x, z, 18 + 72*i)
        _profile(m, f.steel, at, claw, -.132, .132)
        _profile(m, f.rust, at, [(.41, 7.20), (.60, 7.41), (.93, 7.32), (1.24, 7.11),
                                 (1.47, 6.84), (1.55, 6.59), (1.42, 6.75), (1.14, 6.98),
                                 (.86, 7.10), (.57, 7.09)], -.151, .151)
        _profile(m, f.zinc, at, [(1.37, 5.94), (1.57, 6.21), (1.60, 6.32),
                                 (1.40, 6.23)], -.138, .138)
        _rod(m, f.zinc, at(.45, 7.24, -.197), at(.45, 7.24, .197), .104, 12)
        _cylinder(m, f, at(.14, 7.61, 0), at(.87, 7.30, 0), .104)
        _line(m, f.rubber, [at(.17, 7.70, .10), at(.42, 7.76, .12),
                             at(.57, 7.65, .12), at(.61, 7.47, .12)], .026)


def _handler(m, f):
    x, z = -4.02, -.28
    m.box(f.foundation, (x, .271, z), (3.61, .303, 3.51))
    m.cyl(f.steel, (x, .469, z), 1.46, .098, 24)
    m.cyl(f.steel, (x, 2.088, z), 1.15, 3.19, 28, top_radius=.924)
    m.cyl(f.amber, (x, .66, z), 1.31, .23, 24, top_radius=1.18)
    for i in range(10):
        at = _frame(x, z, 36*i)
        _profile(m, f.steel, at, [(1.08, .518), (1.38, .518), (1.125, 1.31), (1.065, 1.31)], -.059, .059)
        m.cyl(f.zinc, at(1.335, .565, 0), .064, .096, 6)
    m.cyl(f.rust, (x, 3.683, z), 1.03, .14, 28)
    m.cyl(f.zinc, (x, 3.798, z), 1.098, .105, 28)
    m.cyl(f.steel, (x, 3.926, z), 1.11, .143, 28)
    for i in range(28):
        yaw = i*360/28
        at = _frame(x, z, yaw)
        m.box(f.rust, at(1.119, 3.92, 0), (.074, .089, .079), yaw)
        if i % 2 == 0:
            m.cyl(f.chrome, at(.945, 4.011, 0), .033, .045, 6)
    m.box(f.faded_paint, (x, 2.15, z-1.071), (.515, .292, .04))
    m.sign("SWING", (x, 2.15, z-1.094), .45, .146, color="#3d3729")
    _handler_stairs(m, f)
    deck = [(-6.48, -2.85), (-4.78, -2.85), (-4.78, -4.01), (-2.47, -4.01),
            (-2.22, -3.70), (-2.22, .77), (-2.55, 1.01), (-6.48, 1.01), (-6.73, .68), (-6.73, -2.59)]
    m.prism(f.steel, deck, 3.995, 4.153)
    for i in range(6):
        m.box(f.zinc, (-3.50, 4.158, -3.88 + i*.183), (2.20, .018, .031))
    for a, b in zip(deck, deck[1:] + deck[:1]):
        if a == (-4.78, -2.85):
            continue  # Crossover at the head of the fixed stair.
        _guard(m, f, (a[0], 4.153, a[1]), (b[0], 4.153, b[1]), 1.24)
        m.beam(f.amber, (a[0], 4.226, a[1]), (b[0], 4.226, b[1]), .044, .108)

    ballast = [(-6.39, -1.88), (-4.88, -1.88), (-4.42, -1.41), (-4.42, .22),
               (-4.67, .69), (-6.41, .69), (-6.55, .38), (-6.55, -1.57)]
    m.prism(f.amber, ballast, 4.17, 4.55)
    m.prism(f.yellow, ballast, 4.55, 5.69)
    m.box(f.golden, (-5.52, 5.72, -.56), (1.82, .083, 2.06))
    m.box(f.steel, (-5.57, 5.115, -1.895), (1.40, .722, .032))
    m.box(f.steel, (-5.57, 5.115, .704), (1.40, .722, .032))
    for i in range(6):
        for v in (-1.917, .727):
            m.box(f.amber, (-5.57, 4.843+i*.104, v), (1.27, .036, .037))
    m.box(f.steel, (-5.55, 4.76, -1.925), (1.14, .195, .031))
    m.sign("MH-12", (-5.55, 4.76, -1.943), 1.01, .144, color="#fbe3ab")
    m.beam(f.steel, (-5.97, 5.74, .40), (-5.97, 6.41, .40), .12)
    _rod(m, f.zinc, (-5.97, 6.32, .40), (-5.97, 6.52, .24), .080)
    m.box(f.steel, (-5.11, 5.765, -.38), (.637, .045, .545))
    for i in range(7):
        m.box(f.zinc, (-5.366+i*.086, 5.795, -.38), (.039, .026, .46))

    # Offset raised cab leaves the operator a clear view past the boom's heel.
    near, far = -2.84, -1.11
    top = [(-4.83, 6.51), (-2.89, 6.51), (-2.76, 6.35), (-2.86, 6.25), (-4.84, 6.25)]
    floor = [(-4.83, 4.35), (-3.13, 4.35), (-2.95, 4.57), (-2.96, 4.87), (-4.83, 4.87)]
    m.profile(f.yellow, floor, near-.04, far+.04)
    m.profile(f.golden, top, near-.097, far+.061)
    for v in (near, far):
        rear, toe, brow, crown = ((-4.81, 4.82, v), (-2.98, 4.83, v),
                                   (-2.83, 6.31, v), (-4.81, 6.31, v))
        pane = (rear, crown, brow, toe)
        m.quad(f.cab_glass, *(pane if v == near else pane[::-1]))
        for a, b in ((rear, crown), (crown, brow), (brow, toe), (toe, rear),
                     ((-3.66, 4.82, v), (-3.66, 6.30, v)), ((-4.81, 5.08, v), (-2.96, 5.08, v))):
            m.beam(f.steel, a, b, .077, .081)
    m.quad(f.cab_glass, (-2.98, 4.83, near), (-2.83, 6.31, near),
           (-2.83, 6.31, far), (-2.98, 4.83, far))
    m.quad(f.cab_glass, (-4.81, 4.83, far), (-4.81, 6.31, far),
           (-4.81, 6.31, near), (-4.81, 4.83, near))
    for v in (near, far):
        m.beam(f.steel, (-2.95, 5.025, v), (-2.95, 5.025, (near+far)/2), .056)
    m.beam(f.rubber, (-2.95, 5.24, -2.51), (-2.89, 5.74, -1.76), .034)
    m.box(f.steel, (-3.96, 4.988, -1.96), (.68, .225, .69))
    m.box(f.steel, (-4.263, 5.366, -1.96), (.16, .759, .64))
    m.box(f.marine, (-4.160, 5.372, -1.96), (.073, .64, .547))
    m.box(f.steel, (-3.217, 4.986, -1.96), (.43, .23, 1.156))
    for v in (-2.23, -1.69):
        _rod(m, f.steel, (-3.44, 5.051, v), (-3.416, 5.211, v-.027), .029)
        m.cyl(f.rubber, (-3.416, 5.238, v-.027), .058, .07, 8)
    m.box(f.zinc, (-3.81, 5.127, near-.078), (.184, .057, .093))
    m.cyl(f.steel, (-3.78, 6.54, -2.35), .132, .059, 16)
    m.cyl(f.beacon, (-3.78, 6.645, -2.35), .120, .151, 14, top_radius=.096)
    for v in (-2.66, -1.29):
        m.box(f.steel, (-2.762, 6.295, v), (.231, .158, .298))
        m.box(f.lamp, (-2.638, 6.285, v), (.026, .093, .231))

    # Closed box sections with reinforced side plates and visible hinge pins.
    arm_z = -.35
    main = [(-3.62, 4.85), (-3.49, 5.50), (-2.78, 7.24), (.26, 9.94), (2.56, 11.39),
            (3.25, 11.42), (3.58, 11.06), (3.49, 10.64), (3.02, 10.25), (.78, 8.93),
            (-1.62, 6.57), (-2.54, 4.88)]
    jib = [(2.75, 10.67), (3.00, 11.15), (3.37, 11.23), (4.38, 10.65), (6.42, 9.33),
           (7.94, 8.96), (8.14, 8.60), (7.88, 8.34), (7.47, 8.37), (6.22, 8.69),
           (4.10, 9.75), (3.22, 10.20)]
    side_plate = [(-3.38, 4.97), (-2.63, 7.13), (.23, 9.71), (2.63, 11.27), (3.20, 11.29),
                  (3.37, 11.03), (3.25, 10.78), (.56, 9.15), (-1.91, 6.68), (-2.67, 5.05)]
    m.profile(f.yellow, main, arm_z-.455, arm_z+.455)
    m.profile(f.amber, jib, arm_z-.301, arm_z+.301)
    for v in (arm_z-.483, arm_z+.445):
        m.profile(f.golden, side_plate, v, v+.038)
    for v in (arm_z-.327, arm_z+.300):
        m.profile(f.yellow, [(3.29, 11.09), (4.35, 10.51), (6.51, 9.21), (7.79, 8.83),
                             (7.99, 8.62), (7.78, 8.46), (6.25, 8.82), (4.18, 9.93), (3.20, 10.52)], v, v+.027)
    for px, py, radius, halfspan in ((-3.16, 5.03, .392, .64), (3.03, 10.94, .391, .57),
                                       (7.83, 8.64, .239, .43), (-.95, 7.46, .241, .65),
                                       (4.97, 9.72, .219, .45)):
        _rod(m, f.amber, (px, py, arm_z-halfspan), (px, py, arm_z+halfspan), radius, 18)
        _rod(m, f.steel, (px, py, arm_z-halfspan-.072), (px, py, arm_z+halfspan+.072), radius*.61, 12)
        for v in (arm_z-halfspan-.104, arm_z+halfspan+.069):
            _rod(m, f.zinc, (px, py, v), (px, py, v+.036), radius*.38, 12)
    for v in (arm_z-.66, arm_z+.66):
        _cylinder(m, f, (-2.61, 4.60, v), (-.95, 7.46, v), .163)
    for v in (arm_z-.422, arm_z+.422):
        _cylinder(m, f, (.84, 9.14, v), (4.97, 9.72, v), .153)
    route = [(-3.71, 4.93), (-3.96, 5.49), (-3.47, 6.72), (-2.72, 7.41), (.32, 10.11),
             (2.60, 11.51), (3.14, 11.62), (3.58, 11.48), (4.40, 10.75), (6.47, 9.43),
             (7.72, 9.13), (8.17, 8.92), (8.08, 8.34), (8.11, 7.94)]
    for offset in (-.062, .062):
        _line(m, f.rubber, [(u, h, arm_z-.43+offset) for u, h in route], .036)
    for u, h in (route[3], route[4], route[5], route[8], route[9], route[10]):
        m.box(f.zinc, (u, h-.025, arm_z-.421), (.081, .101, .212))
    _grapple(m, f, 7.83, arm_z)


def _wreck(m, f, x, y, z, yaw, style, enamel, crush, wear):
    place = _frame(x, z, yaw, y)
    buckled = .14 + .07*(wear % 3)

    def at(u, h, v):
        crease = max(0, h-.75) * buckled * (u+1.98)/4 * (1+.81*v)
        return place(u, h*crush-crease, v * (1-max(0, abs(u)-1.48)*.15))

    def box(mat, center, size):
        m.box(mat, at(*center), (size[0], size[1]*crush, size[2]), yaw)

    def skin(mat, points):
        m.quad(mat, *(at(*p) for p in points))

    arch = []
    for axle in (-1.30, 1.31):
        arc = [(axle + .370*cos(tau*(6-i)/12), .343 + .371*sin(tau*(6-i)/12)) for i in range(7)]
        arch.append(arc)
    rocker = [(-2.09, .351), (-1.91, .320), *arch[0], (-.75, .313), (.83, .311), *arch[1],
              (1.87, .325), (2.11, .38), (2.16, .63), (1.94, .706), (1.08, .786),
              (-1.20, .803), (-1.94, .750), (-2.14, .668)]
    for side in (-1, 1):
        depths = sorted((side*.868, side*.805))
        _profile(m, enamel, at, rocker, *depths)
        for i, (axle, arc) in enumerate(zip((-1.30, 1.31), arch)):
            for a, b in zip(arc, arc[1:]):
                m.beam(f.pale_rust, at(a[0], a[1]+.025, side*.875), at(b[0], b[1]+.025, side*.875), .034)
            tire = (wear + i + int(side)) % 4 != 0
            outer = .867 if tire else .781
            _rod(m, f.rubber if tire else f.dark_rust, at(axle, .336, side*.527),
                 at(axle, .336, side*outer), (.291 if tire else .141)*crush, 14)
            _rod(m, f.zinc if tire else f.steel, at(axle, .336, side*outer),
                 at(axle, .336, side*(outer+.028)), (.170 if tire else .090)*crush, 12)
            _rod(m, f.dark_rust, at(axle, .336, side*(outer+.028)), at(axle, .336, side*(outer+.048)), .059, 8)
        for u in (-.77, .05, .83):
            m.beam(f.dark_rust, at(u, .380, side*.876), at(u+.075, .749, side*.876), .025)
        for u in (-.55, .50):
            m.beam(f.zinc, at(u, .667, side*.888), at(u+.165, .673, side*.888), .034)
        m.beam(f.dark_rust, at(-.99, .352, side*.884), at(.95, .354, side*.884), .055)
        for j, (u, h) in enumerate(((-1.99, .579), (-.94, .448), (-.44, .594), (.28, .409), (.93, .564), (1.82, .56))):
            a = .12 + .06*((wear+j) % 3)
            d = side*.872
            points = ((u, h, d), (u+a*.27, h+.078, d), (u+a, h+.061, d), (u+a*.79, h-.026, d))
            skin(f.rust if (j+wear) % 2 else f.pale_rust, points if side == -1 else points[::-1])

    box(f.dark_rust, (0, .342, 0), (3.99, .224, 1.30))
    box(f.steel, (-.14, .599, 0), (2.98, .287, 1.52))
    box(f.rubber, (.20, .771, 0), (.504, .219, 1.17))
    box(f.rubber, (-.645, .850, 0), (.152, .373, 1.26))
    box(f.steel, (2.057, .505, 0), (.149, .296, 1.397))
    box(f.dark_rust, (-2.034, .538, 0), (.137, .314, 1.477))
    for v in (-.55, .55):
        box(f.zinc, (2.145, .631, v), (.074, .161, .331))
        box(f.cream if (wear + (v > 0)) % 3 else f.steel, (2.186, .637, v), (.025, .097, .243))
        box(f.red_lens, (-2.110, .641, v), (.062, .117, .299))
    for i in range(4):
        box(f.zinc, (2.139, .450+i*.043, 0), (.027, .013, .647))
    for end in (-1, 1):
        m.beam(f.zinc, at(end*2.114, .346, -.743), at(end*2.171, .427, -.341), .098)
        m.beam(f.rust, at(end*2.171, .427, -.341), at(end*2.143, .372, .735), .103)
        box(f.steel, (end*2.172, .506, 0), (.031, .128, .394))

    is_pickup = style == "pickup"
    rear_roof, rear_sill = {"wagon": (-1.53, -1.90), "sedan": (-.88, -1.53), "pickup": (-.61, -.69)}[style]
    if wear % 4:
        skin(enamel, ((.86, .797, -.832), (.86, .797, .832), (2.10, .685, .776), (2.10, .685, -.776)))
        m.tri(f.pale_rust, at(1.63, .730, -.79), at(1.81, .719, -.50), at(2.08, .694, -.746))
    else:
        box(f.steel, (1.51, .681, 0), (.82, .322, .62))
        for v in (-.66, .66):
            m.beam(f.rust, at(.83, .786, v), at(2.10, .694, v), .197, .088)
        skin(enamel, ((.85, 1.11, -.67), (.81, 1.16, -.09), (1.63, .92, .08), (1.67, .86, -.72)))
    if is_pickup:
        box(enamel, (-1.431, .555, 0), (1.286, .13, 1.58))
        for i in range(8):
            m.beam(f.rust, at(-2.015, .623, -.690+i*.195), at(-.812, .623, -.690+i*.195), .041)
    else:
        skin(enamel, ((-2.084, .705, -.776), (-2.084, .705, .776),
                      (rear_sill, .824, .841), (rear_sill, .824, -.841)))
    for v in (-.81, .81):
        m.beam(enamel, at(rear_sill, .808, v), at(.93, .789, v), .100)
    front_sill, front_roof = .91, .43
    roof_h = 1.44 if style == "wagon" else 1.36
    left_roof = (rear_roof, roof_h-.087, -.663)
    right_roof = (rear_roof, roof_h-.087, .663)
    left_front = (front_roof, roof_h, -.654)
    right_front = (front_roof, roof_h, .654)
    m.tri(enamel, at(*left_roof), at(*right_roof), at(*right_front))
    m.tri(enamel, at(*left_roof), at(*right_front), at(*left_front))
    m.tri(f.rust, at(rear_roof+.076, roof_h-.078, -.639), at(rear_roof+.211, roof_h-.069, -.411),
          at(rear_roof+.485, roof_h-.057, -.623))
    for v in (-1, 1):
        a = at(rear_roof, roof_h-.087, v*.663)
        b = at(front_roof, roof_h, v*.654)
        m.beam(enamel, a, b, .115, .085)
        m.beam(enamel, a, at(rear_sill, .810, v*.803), .123)
        m.beam(enamel, b, at(front_sill, .798, v*.803), .102)
        if not is_pickup:
            m.beam(enamel, at(-.509, roof_h-.043, v*.659), at(-.593, .807, v*.808), .089)
    m.beam(enamel, at(*left_front), at(*right_front), .094, .091)
    m.beam(enamel, at(*left_roof), at(*right_roof), .092)
    if wear % 3 == 0:
        skin(f.car_glass, (left_front, (front_sill, .82, -.772), (front_sill, .82, .772), right_front))
    else:
        m.tri(f.car_glass, at(*left_front), at(front_sill, .82, -.771), at(.789, .95, -.301))
    if wear % 2 == 0:
        skin(f.car_glass, (right_roof, (rear_sill, .825, .779), (rear_sill, .825, -.779), left_roof))


def _tyre_stack(m, f, x, z, count, radius):
    for n in range(count):
        y = GRADE + n*.204
        rings = []
        for r, h in ((radius-.125, .023), (radius-.043, .011), (radius, .059), (radius, .151),
                     (radius-.067, .198), (radius-.134, .187)):
            rings.append([(x+r*cos(tau*i/16), y+h, z+r*sin(tau*i/16)) for i in range(16)])
        for j, (a, b) in enumerate(zip(rings, rings[1:] + rings[:1])):
            for i in range(16):
                m.quad(f.rubber if 1 <= j <= 3 else f.steel, a[i-1], b[i-1], b[i], a[i])


def _piles(m, f):
    stacks = [
        (5.54, -5.70, ((-4, "wagon", f.teal, .78), (8, "sedan", f.ivory, .66), (-9, "pickup", f.red_car, .86))),
        (11.08, -5.24, ((5, "sedan", f.blue, .72), (-9, "pickup", f.ivory, .77),
                        (10, "sedan", f.red_car, .81), (3, "wagon", f.mustard, .68))),
        (7.99, -.62, ((-13, "wagon", f.ivory, .79), (15, "sedan", f.rust, .65))),
        (10.91, 4.55, ((2, "pickup", f.ivory, .75), (13, "wagon", f.blue, .71), (-17, "sedan", f.mustard, .88))),
    ]
    for j, (x, z, stack) in enumerate(stacks):
        base = .145
        at = _frame(x, z, stack[0][0])
        for u in (-.87, .87):
            m.box(f.timber, at(u, .252, 0), (.208, .253, 2.16), stack[0][0])
        for i, (yaw, style, enamel, crush) in enumerate(stack):
            _wreck(m, f, x+(.13 if i % 2 else 0), base, z+(i % 3)*.10, yaw, style, enamel, crush, 5*j+i)
            base += crush*1.043
    _wreck(m, f, 2.53, .135, 7.40, -26, "wagon", f.mustard, .66, 22)
    _wreck(m, f, -2.05, .126, 4.45, 37, "sedan", f.teal, .70, 24)

    # Roll-off sorting bin and a looser mound of stripped frames behind the handler.
    bx, bz = -10.16, 5.94
    m.box(f.steel, (bx, .417, bz), (6.29, .233, 4.17))
    for side in (-1, 1):
        m.box(f.marine, (bx, .997, bz+side*2.03), (6.25, 1.25, .143))
        m.box(f.rust, (bx, 1.628, bz+side*2.03), (6.29, .159, .218))
        for i in range(7):
            m.box(f.marine, (bx-2.80+i*.932, 1.00, bz+side*2.151), (.112, 1.143, .121))
        m.box(f.marine, (bx+side*3.13, 1.014, bz), (.152, 1.214, 4.10))
        m.box(f.rust, (bx+side*3.15, 1.626, bz), (.204, .161, 4.11))
        m.box(f.steel, (bx, .228, bz+side*1.54), (6.04, .218, .290))
    m.box(f.faded_paint, (bx, 1.195, bz-2.113), (1.02, .309, .032))
    m.sign("FERROUS", (bx, 1.193, bz-2.133), .91, .154, color="#453c30")

    rng = Random(8638)
    for x, z, width, depth, floor, crest in ((bx, bz, 2.99, 1.99, .56, 2.03),
                                             (-5.58, 8.19, 2.23, 1.78, GRADE, 1.64)):
        lower, upper = [], []
        for i in range(12):
            a = tau*i/12
            lower.append((x+width*cos(a), floor, z+depth*sin(a)))
            upper.append((x+.48*width*cos(a), crest-.53+rng.uniform(-.27, .23), z+.49*depth*sin(a)))
        for i in range(12):
            base_mat = (f.dark_rust, f.steel, f.rust)[i % 3]
            m.quad(base_mat, lower[i-1], upper[i-1], upper[i], lower[i])
            m.tri(base_mat, upper[i-1], (x-.17, crest, z+.12), upper[i])
        for i in range(44):
            ang = rng.uniform(0, tau)
            t = rng.uniform(.14, .89)
            u, v = x+t*width*cos(ang), z+t*depth*sin(ang)
            h = crest + (floor-crest)*t*.69 - .12
            yaw = rng.uniform(-180, 180)
            at = _frame(u, v, yaw, h)
            length = rng.uniform(.37, 1.13)
            mat = (f.zinc, f.rust, f.dark_rust, f.steel, f.fence[2], f.teal, f.ivory)[i % 7]
            if i % 3 == 0:
                outline = [(-length, -.24), (-length*.48, .23), (.15, .12),
                           (length*.72, .36), (length*.63, .18), (.13, -.04), (-length*.41, .05)]
                _profile(m, mat, at, outline, -.19, .23)
            else:
                m.beam(mat, at(-length*.71, -.37, -.16), at(length*.5, rng.uniform(.16, .53), .26),
                       rng.uniform(.065, .165), .104)
                if i % 5 == 0:
                    m.beam(f.rust, at(.04, -.12, .02), at(.55, -.09, -.61), .097)

    _tyre_stack(m, f, 12.90, 8.23, 4, .399)
    _tyre_stack(m, f, 13.41, 7.37, 3, .370)
    _tyre_stack(m, f, -12.40, 1.23, 3, .416)
    for x, z, mat in ((-12.14, -.18, f.marine), (-12.74, -.47, f.rust), (1.16, -.32, f.marine),
                      (12.50, 8.98, f.fence[2])):
        m.cyl(mat, (x, .561, z), .286, .881, 18)
        for h in (.172, .388, .744, .981):
            m.cyl(f.steel, (x, h, z), .294, .035, 18)
        m.cyl(f.zinc, (x, 1.009, z), .266, .023, 18)
        m.cyl(f.rust, (x+.11, 1.026, z), .04, .024, 10)


def _yard_lamps(m, f):
    for x, y, z in YARD_LIGHTS:
        mast_z = z+.48
        m.box(f.foundation, (x, .238, mast_z), (.52, .237, .53))
        m.cyl(f.steel, (x, 1.14, mast_z), .104, 1.61, 12, top_radius=.082)
        m.cyl(f.zinc, (x, (1.93+y+.20)/2, mast_z), .084, y+.20-1.93, 12, top_radius=.059)
        _rod(m, f.zinc, (x, y+.124, mast_z), (x, y+.184, z+.045), .051)
        m.box(f.steel, (x, y+.101, z+.014), (.383, .161, .334))
        m.box(f.lamp, (x, y+.014, z), (.304, .030, .253))


def build(m):
    finishes = _finishes(m)
    _site(m, finishes)
    _perimeter(m, finishes)
    _office(m, finishes)
    _handler(m, finishes)
    _piles(m, finishes)
    _yard_lamps(m, finishes)
