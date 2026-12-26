"""Huerta. Folding farm stand facing -Z, with an open vendor entrance at +Z."""

from math import cos, pi, sin, tau
from random import Random
from types import SimpleNamespace

from PIL import Image, ImageDraw, ImageFont

from architecture.geometry import normalized


TITLE = "Фруктовый прилавок Huerta"
CATEGORY = "Уличная торговля"

POST_X, POST_Z = 1.57, 1.02
WING_X, WING_Z = 1.82, 1.28
EAVE, RIDGE = 2.367, 2.906
FRONT, BACK = -1.102, .116
COUNTER = .638
SCALE_X = 1.205
TRAY_X = (-1.040, -.268, .504)
TRAY_Z = (-.803, -.251)
DECK = (.638, .866)

# Solid cabinet, two tiers of fruit, weighing bench and returnable boxes.
# The selling side has no floor or crossbar at the entrance.
COLLIDERS = [
    ((0, .356, -.493), (2.910, .563, 1.159), 0),
    ((0, .603, (FRONT+BACK)/2), (2.976, .070, BACK-FRONT), 0),
    ((-.268, .793, TRAY_Z[0]), (2.294, .308, .527), 0),
    ((-.268, .918, TRAY_Z[1]), (2.294, .560, .524), 0),
    ((SCALE_X, .778, -.495), (.558, .28, 1.132), 0),
    ((SCALE_X, 1.157, -.612), (.445, .475, .359), 0),
    ((-1.198, .278, .576), (.619, .556, .704), 0),
    ((0, EAVE-.018, 0), (3.628, .068, 2.526), 0),
    ((0, 2.638, 0), (2.675, .506, 1.131), 0),
    ((0, 2.227, -1.279), (3.608, .241, .045), 0),
]
for _side in (-1, 1):
    for _end in (-1, 1):
        COLLIDERS.append(((_side*POST_X, 1.176, _end*POST_Z), (.081, 2.352, .081), 0))


def _palette(m):
    return SimpleNamespace(
        cherry=m.mat("Huerta sour cherry canvas", "#b52d41", .85, double_sided=True),
        cream=m.mat("Huerta unbleached canvas", "#fff1c8", .84, double_sided=True),
        jade=m.mat("Huerta turquoise enamel", "#14847b", .36, .20),
        deep=m.mat("Huerta bottle green ironwork", "#154344", .46, .22),
        brass=m.mat("Huerta brass hardware", "#e7ae54", .34, .57),
        tin=m.mat("Huerta brushed stainless", "#b5c5bd", .34, .61),
        ash=m.mat("Huerta honey ash", "#e1a25b", .66, finish="wood"),
        pine=m.mat("Huerta toasted cedar", "#ac643d", .73, finish="wood"),
        orange=m.mat("Valencia orange", "#ff8c17", .46, emission=.10),
        apple=m.mat("Huerta tart green apple", "#a9cf46", .36, emission=.06),
        lemon=m.mat("Lisbon lemon", "#ffde32", .50, emission=.09),
        berry=m.mat("Huerta ripe strawberry", "#e73936", .44, emission=.09),
        leaf=m.mat("Huerta fresh stems", "#378031", .66, double_sided=True),
    )


def _print(m):
    """Fit the display lettering and all six tickets on a single alpha sheet."""
    words = ("H U E R T A", "F R U T A S", "NARANJA  $2", "FRESA  $4", "MANZANA  $3",
             "LIMÓN  $2", "PIÑA  $5", "MANGO  $3", "kg")
    font = ImageFont.load_default(size=60)
    pen = ImageDraw.Draw(Image.new("L", (1, 1)))

    def bounds(text):
        return pen.textbbox((0, 0), text, font=font, stroke_width=1)

    text = "\n\n".join(words)
    stride = bounds("A\n\nA")[3]-bounds("A")[3]
    left, top, right, bottom = bounds(text)
    pad = 10
    width, height = right-left+2*pad, bottom-top+2*pad
    mat = m.mat("Huerta chalk and sign paint", "#fff5d8", .56, emission=.12)
    m.lettering[mat] = text, font, (left, top, right, bottom), pad

    def label(word, x, y, z, w, h):
        a, b, c, d = bounds(word)
        line = words.index(word)*stride
        u0, u1 = (a-left+pad-5)/width, (c-left+pad+5)/width
        v0, v1 = (b-top+line+pad-5)/height, (d-top+line+pad+5)/height
        aspect = (c-a+10)/(d-b+10)
        dy = min(h, w/aspect)/2
        dx = dy*aspect
        m._face(mat, ((x+dx, y-dy, z), (x-dx, y-dy, z), (x-dx, y+dy, z), (x+dx, y+dy, z)),
                ((u0, v1), (u1, v1), (u1, v0), (u0, v0)))
    return label


def _top(m, p, label):
    # Square telescoping legs with sliding scissor collars and removable feet.
    for s in (-1, 1):
        x = POST_X*s
        for e in (-1, 1):
            z = POST_Z*e
            m.box(p.deep, (x, .038, z), (.146, .076, .136))
            m.box(p.tin, (x, .542, z), (.056, 1.035, .056))
            m.box(p.jade, (x, 1.663, z), (.078, 1.363, .078))
            for y, h, mat in ((.991, .084, p.deep), (1.892, .103, p.brass), (2.285, .121, p.deep)):
                m.box(mat, (x, y, z), (.102, h, .104))
            m.box(p.tin, (x, 1.9, z+e*.058), (.033, .033, .019))
            m.beam(p.jade, (x, 1.89, z), (x, 2.274, e*.476), .052, .044)
            m.beam(p.jade, (x, 1.94, z), (s*1.204, 2.287, z), .035)
        m.box(p.deep, (x, 2.298, 0), (.073, .080, WING_Z*2-.034))
        for rise in (-1, 1):
            a = (x+.024*rise, 2.146-.132*rise, -POST_Z)
            b = (x+.024*rise, 2.146+.132*rise, POST_Z)
            m.beam(p.jade, a, b, .037, .044)
        m.box(p.brass, (x, 2.146, 0), (.117, .067, .068))
        m.box(p.jade, (0, 2.295, s*POST_Z), (3.548, .076, .078))
        m.box(p.deep, (0, EAVE-.030, s*1.248), (3.593, .078, .045))
        m.box(p.jade, (s*1.79, EAVE-.030, 0), (.053, .078, 2.524))
        for e in (-1, 1):
            m.beam(p.deep, (s*1.798, EAVE-.021, e*1.255),
                   (s*.612, RIDGE-.025, 0), .048)
            m.beam(p.jade, (s*POST_X, 2.28, e*POST_Z),
                   (s*1.795, EAVE-.035, e*1.23), .059)
    m.box(p.jade, (0, RIDGE-.025, 0), (1.292, .063, .056))

    # A shallow hip tent recedes towards a ridge. Alternating panel widths,
    # recessed seam valleys and the scalloped lower hem make the canvas read in sun.
    for side in (-1, 1):
        for end in (-1, 1):
            direction = end if side == 1 else -end

            def point(u, t):
                x = u*(WING_X*(1-t)+.624*t) if side == 1 else end*(WING_X*(1-t)+.624*t)
                z = end*WING_Z*(1-t) if side == 1 else u*WING_Z*(1-t)
                y = EAVE+(RIDGE-EAVE)*t-.051*sin(t*pi)*(1-u*u)
                return x, y, z

            def face(mat, pts):
                m._face(mat, pts if direction < 0 else pts[::-1])

            count = 11 if side == 1 else 7
            for i in range(count):
                lo, hi = 2*i/count-1, 2*(i+1)/count-1
                stripe = p.cream if i in (1, count-2) else p.cherry
                for a, b in ((0, .079), (.079, .49), (.49, 1)):
                    A, B, C, D = point(lo, a), point(lo, b), point(hi, b), point(hi, a)
                    fabric = p.cream if a == 0 else stripe
                    if side == -1 and b == 1:
                        face(fabric, [A, B, D])
                    else:
                        face(fabric, [A, B, C])
                        face(fabric, [A, C, D])
                # The valance folds under at the hem. A contrasting tape follows
                # every cut, with the same width around a corner.
                for j in range(5):
                    def hem(k):
                        u = lo+(hi-lo)*k/5
                        x, y, z = point(u, 0)
                        drop = (.138 if end == -1 and side == 1 else .095)+.067*sin(k*pi/5)
                        return (x, y, z), (x, y-drop, z), (x, y-drop-.024, z)
                    a, b, c = hem(j)
                    d, e, f = hem(j+1)
                    face(stripe, [d, e, b, a])
                    face(p.cream if stripe == p.cherry else p.cherry, [e, f, c, b])

    # The enamel board hangs from the eave rail, clear of the selling surface.
    for x in (-.611, .611):
        m.box(p.brass, (x, 2.285, -1.283), (.056, .103, .125))
    for mat, w, h, z in ((p.brass, .737, .151, -1.344), (p.deep, .709, .131, -1.356)):
        y = 2.208
        outline = [(-w+.085, y-h), (w-.085, y-h), (w, y-.058), (w, y+.058),
                   (w-.085, y+h), (-w+.085, y+h), (-w, y+.058), (-w, y-.058)]
        m.profile(mat, outline, z, -1.314 if mat == p.brass else -1.341)
    label("H U E R T A", -.097, 2.209, -1.360, .941, .177)
    m.profile(p.orange, [(.493+.083*cos(i*tau/10), 2.195+.074*sin(i*tau/10)) for i in range(10)],
              -1.364, -1.353)
    m.profile(p.apple, [(.482, 2.263), (.560, 2.277), (.579, 2.315), (.514, 2.305)],
              -1.368, -1.355)

def _base(m, p, label):
    # The X-trestles are pinned to the counter and sit just inside the canopy.
    for sign in (-1, 1):
        cx = sign*1.356
        for direction in (-1, 1):
            x = cx+direction*.036
            a = (x, .044, -.488+direction*.481)
            b = (x, .586, -.488-direction*.481)
            m.beam(p.jade, a, b, .067, .072)
            m.box(p.deep, (a[0], .035, a[2]), (.092, .070, .118))
        m.box(p.brass, (cx, .320, -.490), (.182, .076, .071))
    m.box(p.deep, (0, .151, -.480), (2.714, .081, .085))
    m.box(p.pine, (0, .351, -.49), (2.535, .445, .924))
    for j in range(3):
        m.box(p.ash, ((j-1)*.826, .338, -.025), (.792, .367, .038))
        m.box(p.deep, ((j-1)*.826, .426, .002), (.264, .046, .034))
    m.box(p.jade, (0, .581, -.493), (2.945, .068, 1.191))
    for i in range(5):
        d = (BACK-FRONT)/5
        m.box(p.ash, (0, .619, FRONT+d*(i+.5)), (2.974, .038, d-.004))
    m.box(p.brass, (0, .609, -1.098), (2.96, .023, .017))
    # A stitched cherry apron screens the spare cartons and the jointed frame.
    for i in range(21):
        a, b = 2.797*(i/21-.5), 2.797*((i+1)/21-.5)
        def fold(x, y):
            return x, y, -1.069-.022*sin(x*18)-.019*(y-.15)
        for mat, y, h in ((p.cherry, .178, .385), (p.cream, .143, .035), (p.cherry, .106, .037)):
            m.quad(mat, fold(a, y), fold(a, y+h), fold(b, y+h), fold(b, y))
    for x in (-1.273, -.798, .798, 1.273):
        m.box(p.jade, (x, .530, -1.082), (.073, .12, .042))
    label("F R U T A S", 0, .350, -1.115, 1.361, .217)
    for x in (-1.055, 1.055):
        for s in (-1, 1):
            a = (x, .355, -1.106)
            b = (x+s*.201, .355, -1.106)
            m.tri(p.cream, a, (x+s*.112, .408, -1.106), b)
            m.tri(p.cream, a, b, (x+s*.112, .302, -1.106))

    # Removable rear risers and the butcher-block extension under the scales.
    for x in (-1.326, -.642, .109, .780):
        m.box(p.pine, (x, .738, TRAY_Z[1]), (.064, .20, .472))
    m.box(p.ash, (-.268, .847, TRAY_Z[1]), (2.294, .038, .532))
    m.box(p.jade, (SCALE_X, .755, -.495), (.515, .234, 1.048))
    m.box(p.ash, (SCALE_X, .893, -.495), (.553, .042, 1.10))
    for i in range(3):
        m.box(p.deep, (SCALE_X, .688+.061*i, -1.025), (.45, .012, .023))

    # Empty picking boxes are stacked open to the vendor's left, away from the aisle.
    for i in range(2):
        x, y, z = -1.198, i*.276, .576
        m.box(p.pine, (x, y+.024, z), (.614, .048, .702))
        for s in (-1, 1):
            for t in (-1, 1):
                m.box(p.jade, (x+s*.262, y+.158, z+t*.301), (.052, .225, .052))
            for h in (.101, .207):
                m.box(p.ash, (x+s*.290, y+h, z), (.031, .092, .694))
                m.box(p.ash, (x, y+h, z+s*.334), (.545, .092, .032))
            m.box(p.deep, (x+s*.289, y+.268, z), (.041, .016, .689))

    # Paper bags, folded flat and retained by a divider at the back of the till.
    m.box(p.deep, (SCALE_X, .974, -.088), (.45, .12, .231))
    for j in range(4):
        m.box(p.ash, (SCALE_X+.011*sin(2*j), 1.136-.016*j, -.152+j*.042),
              (.326, .352-.032*j, .021), j*.74-1.6)
    m.box(p.brass, (SCALE_X, 1.072, .008), (.449, .026, .035))
    for x in (SCALE_X-.212, SCALE_X+.212):
        m.box(p.deep, (x, 1.042, .006), (.026, .086, .026))


def _scale(m, p, label):
    x, z = SCALE_X, -.642
    m.box(p.deep, (x, .948, z), (.405, .067, .369))
    m.box(p.jade, (x, 1.079, z+.019), (.256, .237, .216))
    for mat, r, face in ((p.jade, .178, -.186), (p.brass, .161, -.201), (p.cream, .149, -.208)):
        back = -.082 if mat == p.jade else face+.019
        m.profile(mat, [(x+r*cos(tau*j/24), 1.153+r*sin(tau*j/24)) for j in range(24)],
                  z+face, z+back)
    for i in range(17):
        angle = pi*(-.144+i*1.288/16)
        n = .098 if i%4 == 0 else .114
        m.beam(p.deep, (x+n*cos(angle), 1.153+n*sin(angle), z-.211),
               (x+.136*cos(angle), 1.153+.136*sin(angle), z-.211), .006)
    m.beam(p.berry, (x-.028, 1.128, z-.217), (x+.080, 1.236, z-.217), .012)
    m.box(p.brass, (x, 1.153, z-.222), (.029, .028, .009))
    # A small offset brass plate identifies the kilograms on the dial.
    m.box(p.deep, (x, 1.083, z-.212), (.088, .048, .007))
    label("kg", x, 1.084, z-.218, .057, .036)
    m.cyl(p.tin, (x, 1.279, z), .062, .176, 10)
    # The steel pan is dished, with a bright turned lip and an inner floor.
    for i in range(16):
        a, b = tau*i/16, tau*(i+1)/16
        def radial(angle, r, y):
            return x+r*cos(angle), y, z+r*.827*sin(angle)
        for mat, r0, y0, r1, y1 in ((p.tin, .083, 1.342, .232, 1.411),
                                   (p.brass, .232, 1.411, .232, 1.427),
                                   (p.tin, .232, 1.427, .075, 1.365)):
            m.quad(mat, radial(a, r0, y0), radial(a, r1, y1),
                   radial(b, r1, y1), radial(b, r0, y0))
        m.tri(p.tin, (x, 1.365, z), radial(b, .075, 1.365), radial(a, .075, 1.365))


def _crate(m, p, label, x, y, z, ticket):
    # Raised back edge, slatted front, contrasting corner cleats, clipped-on ticket.
    m.box(p.pine, (x, y+.024, z), (.739, .048, .516))
    for s in (-1, 1):
        m.box(p.ash, (x+s*.354, y+.104, z), (.032, .156, .510))
        for q in (-1, 1):
            m.box(p.pine, (x+s*.318, y+.105, z+q*.219), (.038, .146, .045))
        m.box(p.ash, (x, y+.080, z+s*.248), (.679, .069, .026))
        m.box(p.ash, (x, y+.148, z+s*.248), (.679, .049, .026))
    m.box(p.brass, (x, y+.156, z-.265), (.121, .049, .043))
    m.box(p.deep, (x, y+.109, z-.279), (.437, .113, .024))
    label(ticket, x, y+.108, z-.294, .405, .071)

def _produce(m, p):
    rng = Random(538)

    def blade(start, angle, reach, rise, width, colour):
        x, y, z = start
        dx, dz = cos(angle), sin(angle)
        mx, mz = x+.54*reach*dx, z+.54*reach*dz
        tip = (x+dx*reach, y+rise, z+dz*reach)
        high = y+.68*rise+.008
        a, b = (mx+width*dz, high, mz-width*dx), (mx-width*dz, high, mz+width*dx)
        m.tri(colour, start, a, tip)
        m.tri(colour, start, tip, b)

    def round_fruit(x, y, z, kind, r, angle, garnish):
        # Smooth shared ring normals keep the silhouette round with just six meridians.
        is_apple = kind == p.apple
        is_mango = kind == "mango"
        is_lemon = kind == p.lemon
        width = 1.37 if is_lemon else 1.15 if is_mango else 1
        height = 1.25 if is_mango else 1.01 if is_apple else .957
        ca, sa = cos(angle), sin(angle)

        def at(u, h, v):
            return x+r*(u*ca-v*sa), y+r*h, z+r*(u*sa+v*ca)

        def ring(rad, level, up):
            points, normals = [], []
            for j in range(6):
                a = tau*j/6
                shift = .19*level if is_mango else 0
                points.append(at(width*rad*cos(a)+shift, height*level, rad*sin(a)))
                normals.append(normalized((cos(angle+a), up, sin(angle+a))))
            return points, normals

        low, nl = ring(.80, -.62, -.67)
        mid, nm = ring(1.0, .13 if is_apple else .01, 0)
        high, nh = ring(.666 if is_apple else .56, .832, 1.26)
        cap = at(.09 if is_mango else 0, (.730 if is_apple else .964)*height, 0)
        mat = p.orange if is_mango else kind
        for j in range(6):
            i = j-1
            skin = p.berry if is_mango and j in (0, 1) else mat
            m._face(skin, (low[i], mid[i], mid[j], low[j]), normals=(nl[i], nm[i], nm[j], nl[j]))
            m._face(skin, (mid[i], high[i], high[j], mid[j]), normals=(nm[i], nh[i], nh[j], nm[j]))
            m._face(skin, (high[i], cap, high[j]), normals=(nh[i], (0, 1, 0), nh[j]))
        if is_apple or garnish:
            m.tri(p.leaf, at(-.055, .71, 0), at(.107, 1.306, .071), at(.067, .717, 0))
            if garnish:
                blade(cap, angle, .053, .024, .015, p.leaf)

    def punnet(x, y, z):
        m.box(p.jade, (x, y+.028, z), (.31, .056, .403))
        for s in (-1, 1):
            m.box(p.jade, (x+s*.149, y+.091, z), (.016, .106, .411))
            m.box(p.jade, (x, y+.092, z+s*.195), (.292, .095, .015))
        m.box(p.berry, (x, y+.106, z), (.283, .086, .378))
        for row in range(4):
            for col in range(3):
                u, v = x+.089*(col-1), z+.093*(row-1.5)
                h = y+.157+rng.uniform(-.007, .011)
                a = rng.uniform(-pi, pi)
                ring = [(u+.044*cos(a+i*tau/6), h+.022, v+.045*sin(a+i*tau/6)) for i in range(6)]
                top = (u, h+.045, v)
                for i in range(6):
                    m.tri(p.berry, (u+.017*cos(a), h-.039, v+.025*sin(a)), ring[i-1], ring[i])
                    m.tri(p.berry, ring[i-1], top, ring[i])
                for i in range(3):
                    blade(top, a+i*tau/3, .033, -.009, .011, p.leaf)
                m.tri(p.lemon, (u-.007, h+.016, v-.041), (u, h+.025, v-.049),
                      (u+.005, h+.016, v-.041))

    def pineapple(x, y, z, h, phase):
        # Staggered diamond scales, tapered shoulders and two whorls of folded leaves.
        rings = []
        for i, size in enumerate((.080, .098, .103, .096, .067)):
            pts = []
            for j in range(9):
                a = phase+tau*(j+(i%2)*.5)/9
                pts.append((x+size*cos(a), y+i*h/4, z+size*sin(a)))
            rings.append(pts)
        for i, (a, b) in enumerate(zip(rings, rings[1:])):
            for j in range(9):
                k = j-1
                if i%2 == 0:
                    m.tri(p.orange, a[k], b[k], a[j])
                    m.tri(p.brass if j%3 else p.lemon, a[j], b[k], b[j])
                else:
                    m.tri(p.orange if j%3 else p.brass, a[k], b[j], a[j])
                    m.tri(p.lemon, a[k], b[k], b[j])
        for j in range(9):
            m.tri(p.apple, rings[-1][j-1], (x, y+h, z), rings[-1][j])
        for i in range(15):
            a = phase+2.40*i
            reach = .118-i*.005
            rise = .076+.011*i+.023*sin(a)
            blade((x, y+h-.026, z), a, reach, rise, .024, p.leaf)

    for i, kind in enumerate((p.orange, None, p.apple, p.lemon, None, "mango")):
        row, col = divmod(i, 3)
        x, y, z = TRAY_X[col], DECK[row], TRAY_Z[row]
        if i == 1:
            for s in (-1, 1):
                punnet(x+s*.161, y+.049, z)
            continue
        if i == 4:
            for j, (u, v) in enumerate(((-.196, -.107), (.023, -.091), (.21, -.009),
                                       (-.151, .099), (.068, .117))):
                pineapple(x+u, y+.053, z+v, .245+rng.uniform(-.032, .052), j*.80)
            continue
        count = 4 if row else 5
        pitch = .620/count
        base = .118 if not row else .126
        m.box(p.orange if kind == "mango" else kind, (x, y+.083, z), (.61, .069, .395))
        for level in range(2):
            for j in range(count-level):
                for k in range(3-level):
                    u = x+pitch*(j-(count-level-1)/2)+rng.uniform(-.006, .006)
                    v = z+.132*(k-(2-level)/2)+rng.uniform(-.006, .006)
                    h = y+base+level*.088+rng.uniform(-.008, .008)
                    r = rng.uniform(.057, .065)
                    round_fruit(u, h, v, kind, r, rng.uniform(-.41, .41), level and j%2 == k)
    round_fruit(SCALE_X+.023, 1.423, -.642, p.apple, .079, .51, True)


def build(m):
    p = _palette(m)
    label = _print(m)
    _top(m, p, label)
    _base(m, p, label)
    _scale(m, p, label)
    for i, ticket in enumerate(("NARANJA  $2", "FRESA  $4", "MANZANA  $3",
                                "LIMÓN  $2", "PIÑA  $5", "MANGO  $3")):
        row, col = divmod(i, 3)
        _crate(m, p, label, TRAY_X[col], DECK[row], TRAY_Z[row], ticket)
    _produce(m, p)
