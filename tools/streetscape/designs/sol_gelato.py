"""SOL. A hand-pushed gelato freezer for the beach walk, counter facing -Z."""

from math import cos, pi, sin, tau
from types import SimpleNamespace

from PIL import Image, ImageDraw, ImageFont

from architecture.geometry import cross, normalized, subtract
from streetscape.designs.paloma_coffee_cart import _label, _plate, _rounded, _slab, _tube, _turned


TITLE = "Тележка мороженого Sol"
CATEGORY = "Уличная торговля"

# The body is offset to balance the push bar. The origin centres the sunshade on the ground.
BODY_X, WORKTOP = -.09, .99
POST_X = (-1.111, .931)
AXLE_X, RADIUS, TRACK = -.709, .320, .485
CASTER_X, CASTER_Z = .712, .308
WELL_X = -.185
RACK_X, RACK_Z = .715, -.219
SPAN, EAVE, RIDGE = 1.35, 2.318, 2.665
SHADE_Z = .755

# Each set of wheels has a separate contact patch. The service edge has no crossbar.
COLLIDERS = [
    ((BODY_X, .593, 0), (2.060, .706, .846), 0),
    ((BODY_X, .959, 0), (2.212, .062, .94), 0),
    ((WELL_X, 1.184, -.258), (1.377, .388, .282), 0),
    ((WELL_X, 1.125, .096), (1.37, .270, .465), 0),
    ((WELL_X, 1.369, -.059), (1.369, .078, .225), 0),
    ((RACK_X, 1.178, RACK_Z), (.418, .376, .208), 0),
    ((-1.017, 1.084, -.201), (.150, .188, .298), 0),
    ((.794, 1.140, .263), (.159, .300, .158), 0),
    ((1.131, .889, 0), (.369, .150, .520), 0),
    ((0, 2.238, -.746), (2.69, .210, .035), 0),
    ((0, 2.253, .746), (2.69, .170, .035), 0),
    ((0, 2.279, -.779), (1.034, .33, .050), 0),
    ((0, 2.455, 0), (2.696, .195, 1.441), 0),
    ((0, 2.588, 0), (2.694, .150, 1.046), 0),
]
for _side in (-1, 1):
    COLLIDERS.extend([
        ((AXLE_X, .329, _side*TRACK), (.629, .658, .116), 0),
        ((CASTER_X, .127, _side*CASTER_Z), (.201, .254, .119), 0),
        ((BODY_X + _side*1.021, 1.777, .045), (.055, 1.574, .055), 0),
    ])


def _palette(m):
    return SimpleNamespace(
        teal=m.mat("Sol seafoam lacquer", "#24b9ac", .32, .13),
        deep=m.mat("Sol petroleum enamel", "#074651", .34, .18),
        gum=m.mat("Sol charcoal rubber", "#222c31", .80),
        steel=m.mat("Sol brushed steel", "#c5d5d4", .31, .67),
        brass=m.mat("Sol satin gold", "#f0ac49", .30, .58),
        mint=m.mat("Sol spearmint twill", "#58e1c0", .88, double_sided=True),
        yellow=m.mat("Sol sunflower canvas", "#ffcb36", .88, double_sided=True),
        ivory=m.mat("Sol vanilla", "#fff2cc", .52, emission=.055, double_sided=True),
        berry=m.mat("Sol strawberry", "#ff6382", .56, emission=.07),
        pistachio=m.mat("Sol pistachio", "#b3de6e", .62, emission=.06),
        orange=m.mat("Sol mango", "#ff9525", .57, emission=.08),
        cocoa=m.mat("Sol dark chocolate", "#803f29", .64),
        cone=m.mat("Sol waffle", "#e7a154", .72),
        glass=m.mat("Sol curved glazing", "#b1e6e9", .115, .12, alpha=.125),
    )


FLAVOURS = ("FRESA", "MANGO", "CACAO", "PISTACHO", "NATA", "FRAMBUESA")


def _tickets(m):
    # All flavours, the cash price and the cabinet lettering use one alpha sheet.
    lines = (*FLAVOURS, "G E L A T O", "1  $3    2  $5", "SOL")
    font = ImageFont.load_default(size=56)
    pad = 10
    bounds = [font.getbbox(t, stroke_width=1) for t in lines]
    text = "\n".join(lines)
    # Pillow's multiline spacing is the font's A baseline plus stroke and leading.
    draw = ImageDraw.Draw(Image.new("L", (1, 1)))
    box = draw.textbbox((0, 0), text, font=font, stroke_width=1)
    step = (draw.textbbox((0, 0), "A\nA", font=font, stroke_width=1)[3]
            - font.getbbox("A", stroke_width=1)[3])
    ink = m.mat("Sol cream transfer", "#fff6dc", .61, emission=.12)
    m.lettering[ink] = text, font, box, pad
    w, h = box[2]-box[0]+2*pad, box[3]-box[1]+2*pad
    atlas = {}
    for i, (line, rect) in enumerate(zip(lines, bounds)):
        x0, y0, x1, y1 = rect
        x, y = pad-box[0], pad-box[1]+i*step
        atlas[line] = (ink, (x1-x0+8)/(y1-y0+8), (x+x0-4)/w, (y+y0-4)/h,
                       (x+x1+4)/w, (y+y1+4)/h)
    return atlas


def _running_gear(m, p):
    # The long axle passes through bearing blocks below the compressor and freezer.
    m.beam(p.steel, (AXLE_X, RADIUS, -.514), (AXLE_X, RADIUS, .514), .045)
    for side in (-1, 1):
        m.box(p.deep, (AXLE_X, .304, side*.413), (.153, .113, .049))
        z = side*TRACK
        hub = AXLE_X, RADIUS, z
        _turned(m, hub, ((p.steel, .248, -.024), (p.steel, .259, -.028),
                         (p.ivory, .292, -.033), (p.gum, .307, -.032),
                         (p.gum, .320, -.017), (p.gum, .320, .017),
                         (p.gum, .307, .032), (p.ivory, .292, .033),
                         (p.ivory, .259, .028), (p.steel, .248, .024),
                         (p.steel, .248, -.024)), 28, axis=2)
        _turned(m, hub, ((p.brass, 0, -.063), (p.brass, .033, -.060),
                         (p.deep, .051, -.036), (p.deep, .051, .036),
                         (p.brass, .033, .060), (p.brass, 0, .063)), 14, axis=2)
        for j in range(16):
            a = tau*j/16
            b = a + (-.56 if j % 2 else .56)
            m.beam(p.steel, (AXLE_X+.043*cos(b), RADIUS+.043*sin(b), z+.014*(-1)**j),
                   (AXLE_X+.252*cos(a), RADIUS+.252*sin(a), z), .008)

        # A shell with a rolled gold bead protects the top of each whitewall tyre.
        for j in range(12):
            def arc(k, r, depth):
                angle = pi*(.108+.784*k/12)
                return AXLE_X+r*cos(angle), RADIUS+r*sin(angle), side*depth
            for mat, a, b in ((p.deep, (.354, .401), (.354, .531)),
                              (p.brass, (.354, .531), (.339, .535)),
                              (p.deep, (.339, .535), (.339, .401))):
                points = (arc(j, *a), arc(j+1, *a), arc(j+1, *b), arc(j, *b))
                m._face(mat, points if side > 0 else points[::-1])
        for k in (0, 12):
            quad = [arc(k, r, d) for r, d in ((.354, .401), (.354, .531), (.339, .535), (.339, .401))]
            m._face(p.deep, quad if (k == 0) == (side > 0) else quad[::-1])

        # Swivel forks trail their mounting cups; coral tabs operate the parking brakes.
        x, z = CASTER_X, side*CASTER_Z
        m.cyl(p.deep, (x+.036, .224, z), .064, .071, 12)
        for dz in (-.039, .039):
            m.beam(p.steel, (x, .087, z+dz), (x+.047, .209, z+dz), .017, .045)
        _turned(m, (x, .087, z), ((p.steel, 0, -.055), (p.steel, .024, -.055),
                                 (p.deep, .024, -.029), (p.gum, .080, -.029),
                                 (p.gum, .087, -.017), (p.gum, .087, .017),
                                 (p.gum, .080, .029), (p.deep, .024, .029),
                                 (p.steel, .024, .055), (p.steel, 0, .055)), 16, axis=2)
        m.box(p.berry, (x+.098, .194, z), (.101, .020, .081))


def _cabinet(m, p, atlas):
    # The rounded shell rolls underneath a stainless counter. A rubber seal separates them.
    _slab(m, p.teal, (BODY_X, .585, 0), (2.044, .692, .808), .128, .039)
    for mat, w, h, d, y in ((p.deep, 2.055, .074, .823, .295),
                            (p.ivory, 2.054, .023, .819, .347),
                            (p.ivory, 2.062, .087, .826, .866),
                            (p.brass, 2.068, .02, .832, .906),
                            (p.gum, 2.050, .022, .821, .923)):
        m.prism(mat, _rounded(BODY_X, 0, w, d, .128), y-h/2, y+h/2)
    _slab(m, p.steel, (BODY_X, .960, 0), (2.22, .060, .944), .103, .013)
    m.prism(p.deep, _rounded(BODY_X, 0, 2.228, .952, .106), .949, .962)

    # A lozenge on the icebox is visible below the customer's order when up close.
    x, y = .234, .593
    _plate(m, p.ivory, x, y, 1.080, .322, .159, -.423, -.401)
    _plate(m, p.deep, x, y, 1.051, .294, .144, -.429, -.421)
    _label(m, atlas, "G E L A T O", (x, y, -.432), .764, .140)
    for s in (-1, 1):
        u = x+s*.434
        m.profile(p.yellow, [(u, y+.073), (u+.015, y+.017), (u+.054, y),
                             (u+.015, y-.014), (u, y-.073), (u-.015, y-.014),
                             (u-.054, y), (u-.015, y+.017)], -.435, -.428)
    for i in range(3):
        y = .712+.032*i
        m.box(p.ivory, (-.676, y, -.407), (.518-.092*i, .013, .011))

    # A louvred compressor grille at -X. The two inset service panels can clear the wheel.
    m.box(p.deep, (-1.116, .555, 0), (.022, .285, .455))
    for j in range(6):
        m.box(p.steel, (-1.138, .457+j*.038, 0), (.028, .017, .394))
    for x in (-.046, .511):
        _plate(m, p.deep, x, .590, .541, .426, .033, .400, .410)
        _plate(m, p.teal, x, .590, .525, .409, .031, .408, .419)
        for u in (-.092, .092):
            m.box(p.brass, (x+u, .744, .434), (.022, .024, .041))
        m.box(p.deep, (x, .744, .458), (.214, .021, .023))
        for y in (.469, .695):
            m.box(p.steel, (x+.260, y, .420), (.022, .069, .019))
    for u in (-.235, .235):
        m.box(p.brass, (.943, .831, u), (.05, .079, .062))
    _tube(m, p.steel, [(.932, .831, -.235), (1.065, .831, -.235), (1.215, .934, -.235),
                        (1.268, .943, -.221), (1.292, .943, -.182), (1.292, .943, .182),
                        (1.268, .943, .221), (1.215, .934, .235), (1.065, .831, .235),
                        (.932, .831, .235)], .016, (0, 1, 0), 8)
    _turned(m, (1.292, .943, 0), ((p.brass, 0, -.179), (p.brass, .024, -.179),
                                   (p.deep, .025, -.162), (p.deep, .025, .162),
                                   (p.brass, .024, .179), (p.brass, 0, .179)), 12, axis=2)


def _awning(m, p):
    def height(z):
        return RIDGE-(RIDGE-EAVE)*(z/SHADE_Z)**2

    cuts = [-SHADE_Z + 2*SHADE_Z*j/10 for j in range(11)]
    # Only two masts, with a pair of articulated stays at the crown of each arch.
    for x in POST_X:
        _turned(m, (x, 0, .045), ((p.deep, .051, .980), (p.deep, .051, 1.035),
                 (p.brass, .032, 1.060), (p.teal, .032, 1.614), (p.brass, .039, 1.614),
                 (p.brass, .039, 1.672), (p.steel, .025, 1.673), (p.steel, .025, 2.227),
                 (p.deep, .038, 2.229), (p.deep, .038, 2.314), (p.teal, .028, 2.315),
                 (p.teal, .028, 2.635)), 10)
        arch = [-.732, *cuts[1:-1], .732]
        _tube(m, p.deep, [(x, height(z)-.034, z) for z in arch], .017, sides=6)
        for side in (-1, 1):
            z = cuts[5+side*3]
            m.beam(p.deep, (x, 2.254, .045), (x, height(z)-.036, z), .025, .030)
        m.beam(p.teal, (x, 2.292, .045), (x*.627, RIDGE-.049, .016), .023)
    for z in (-.731, 0, .731):
        m.box(p.deep, (0, height(z)-.052, z), (2.681, .043, .033))
    # A diffusing strip below the ridge keeps the serving bay visually open at eye height.
    m.box(p.steel, (WELL_X, 2.594, 0), (1.202, .039, .105))
    m.box(p.ivory, (WELL_X, 2.568, 0), (1.175, .016, .082))

    # Ribbed cloth with lemon and mint bands, turned down at the front and back.
    strips = 9
    for j in range(1, strips):
        x = SPAN*(2*j/strips-1)
        m.box(p.brass, (x, RIDGE-.024, 0), (.016, .048, .030))
        for side in (-1, 1):
            m.box(p.brass, (x, EAVE-.039, side*.744), (.022, .021, .034))
    for j in range(strips):
        color = p.mint if j % 2 == 0 else p.yellow

        def point(u, z):
            x = SPAN*(2*(j+u)/strips-1)
            y = height(z)-.012*sin(pi*u)*cos(pi*z/(2*SHADE_Z))
            return x, y, z

        for a, b, mat in ((0, .044, p.ivory), (.044, .51, color), (.51, 1, color)):
            for u, v in zip(cuts, cuts[1:]):
                m.quad(mat, point(a, u), point(a, v), point(b, v), point(b, u))
        for end in (-1, 1):
            def hem(k):
                u = k/6
                x, y, z = point(u, end*SHADE_Z)
                roundness = sin(pi*u)**.74
                base = y-(.099 if end < 0 else .069)-.085*roundness
                lean = .012*roundness+.004
                return (x, y, z), (x, base+.015, z+end*lean), (x, base, z+end*lean)
            for k in range(6):
                a, b = hem(k), hem(k+1)
                if end > 0:
                    a, b = b, a
                m.quad(color, a[0], b[0], b[1], a[1])
                m.quad(p.ivory, a[1], b[1], b[2], a[2])

    for side in (-1, 1):
        x = SPAN*side
        for a, b in zip(cuts, cuts[1:]):
            if side > 0:
                a, b = b, a
            for top, bottom, mat in ((0, .076, p.mint), (.076, .092, p.ivory)):
                m.quad(mat, (x, height(a)-top, a), (x, height(a)-bottom, a),
                       (x, height(b)-bottom, b), (x, height(b)-top, b))


def _crest(m, p):
    # The O is the sun. Its raised enamel outline sits above a rolled rim.
    y = 2.282
    for x in (-.370, .370):
        m.box(p.brass, (x, 2.293, -.746), (.044, .066, .096))
    _plate(m, p.ivory, 0, y, 1.034, .341, .160, -.799, -.776)
    _plate(m, p.deep, 0, y, 1.005, .313, .151, -.807, -.797)
    for side in (-1, 1):
        for i in (-1, 0, 1):
            a, b = side*.333, side*(.453-.039*abs(i))
            v = y+i*.039
            m.profile(p.yellow, [(a, v-.009), (a, v+.009), (b, v+.006), (b, v-.006)],
                      -.813, -.806)
    # Screen coordinates on the front run from +X to -X.
    def glyph(offset, outline):
        points = [(offset-u*.001-.127*h*.001, y+h*.001-.009) for u, h in outline]
        m.profile(p.ivory, points, -.825, -.805)

    glyph(.197, [(78, 55), (47, 86), (-13, 86), (-51, 72), (-69, 46), (-69, 19),
                 (-54, -3), (-24, -15), (16, -24), (26, -32), (21, -44),
                 (6, -49), (-19, -48), (-46, -26), (-79, -52), (-52, -80),
                 (-13, -91), (27, -88), (57, -71), (72, -43), (70, -15),
                 (48, 7), (15, 17), (-18, 24), (-27, 35), (-16, 46), (15, 47),
                 (40, 31)])
    glyph(-.213, [(-58, 86), (-8, 86), (-8, -43), (70, -43), (70, -88), (-58, -88)])
    _turned(m, (0, y-.01, -.809), ((p.yellow, .047, .003), (p.yellow, .047, -.018),
            (p.yellow, .092, -.018), (p.yellow, .092, .003)), 24, axis=2)
    for j in range(7):
        a = .19*pi+.62*pi*j/6
        m.beam(p.yellow, (.105*cos(a), y-.01+.105*sin(a), -.811),
               (.144*cos(a), y-.01+.144*sin(a), -.811), .012, .015)


def _well(m, p, atlas):
    # The bank of pans tilts towards the customer. Each pan has a rolled stainless rim.
    def level(z):
        return 1.106+.157*z

    def edge(x, w, d, r, dy):
        return [(u, level(z)+dy, z) for u, z in _rounded(x, 0, w, d, r)]

    def band(mat, low, high):
        for i in range(len(low)):
            m.quad(mat, low[i-1], high[i-1], high[i], low[i])

    x = WELL_X
    low = [(u, WORKTOP-.004, z) for u, z in _rounded(x, 0, 1.374, .632, .044)]
    mid = edge(x, 1.374, .632, .044, -.024)
    high = edge(x, 1.374, .632, .044, 0)
    band(p.deep, low, mid)
    band(p.steel, mid, high)
    m._face(p.gum, high[::-1])
    for i, mat in enumerate((p.berry, p.orange, p.cocoa, p.pistachio, p.ivory, p.berry)):
        u = x+(.5*5-i)*.221
        base = edge(u, .215, .576, .026, -.001)
        lip = edge(u, .213, .574, .026, .016)
        band(p.steel, base, lip)
        inner = edge(u, .190, .54, .017, .017)
        band(p.steel, lip, inner)
        band(p.steel, inner, edge(u, .190, .54, .017, .005))
        # Broad ridges from the gelatiere's spade alternate with narrow scooped channels.
        def mound(s, t):
            z = .270*t
            fold = .5+.5*cos(11.9*t+2.0*s+.71*i+.48*sin(6*t+i))
            height = .010 + (.071+.042*fold+.012*sin(6*t+i)) * (
                max(0, 1-s**4) * max(0, 1-t**6))**.69
            return u+.0955*s, level(z)+height, z

        def normal(s, t):
            a = subtract(mound(s+.001, t), mound(s-.001, t))
            b = subtract(mound(s, t+.001), mound(s, t-.001))
            return normalized(cross(b, a))

        rows, norms = [], []
        for k in range(17):
            t = k/8-1
            rows.append([mound(j/3-1, t) for j in range(7)])
            norms.append([normal(j/3-1, t) for j in range(7)])
        for k in range(16):
            for j in range(6):
                ij = ((k, j), (k+1, j), (k+1, j+1), (k, j+1))
                fill = p.ivory if i == 5 and (k+j) % 8 == 5 else mat
                m._face(fill, [rows[r][c] for r, c in ij], normals=[norms[r][c] for r, c in ij])
        # Return the four open edges into the pan below the shiny lip.
        rim = rows[0][:-1] + [r[-1] for r in rows[:-1]] + rows[-1][:0:-1] + [r[0] for r in rows[:0:-1]]
        band(mat, [(xx, level(zz)-.001, zz) for xx, _, zz in rim], rim)
        if i in (0, 2, 3, 4):
            garnish = (p.ivory, None, p.cone, p.cocoa, p.cocoa)[i]
            for k, j in ((6, 2), (7, 4), (12, 3), (10, 4)):
                xx, yy, zz = rows[k][j]
                m.box(garnish, (xx, yy+.001, zz), (.013, .013, .030), (k*27+i*56) % 180)
        # Angled flavour paddles with a coloured indicator, clipped below the glazing.
        m.box(p.deep, (u, 1.043, -.352), (.208, .080, .086))
        m.box(mat, (u, 1.073, -.397), (.200, .011, .006))
        _label(m, atlas, FLAVOURS[i], (u, 1.034, -.3985), .186, .041)
    # A single curved low screen. It stops short of the seller so all pans can be reached.
    curve = ((1.071, -.368), (1.188, -.368), (1.276, -.340), (1.348, -.284),
             (1.392, -.209), (1.409, -.121), (1.409, .040))
    left = [(x-.688, y, z) for y, z in curve]
    right = [(x+.688, y, z) for y, z in curve]
    for j in range(len(curve)-1):
        m.quad(p.glass, left[j], left[j+1], right[j+1], right[j])
    for sign, path in ((-1, left), (1, right)):
        u = path[0][0]
        foot = (u, 1.102, path[-1][2])
        side = path+[foot]
        m._face(p.glass, side if sign > 0 else side[::-1])
        _tube(m, p.brass, path+[foot], .010, sides=8)
        m.box(p.deep, (u, 1.036, -.365), (.032, .110, .048))
    for j in (0, -1):
        m.beam(p.steel, left[j], right[j], .012)


def _cone(m, p, x, z, y, flavour):
    # The taper passes through a brass cradle. Rolled rims distinguish a nested stack.
    h = .161
    # Each waffle cell is a recessed diamond between two staggered rings.
    def knot(k, j, recess=0):
        a = tau*j/16
        b = k/8
        r = (.004+.047*b)*(1-recess)
        return x+r*cos(a), y+h*b, z+r*sin(a)

    for k in range(9):
        for j in range(1-k%2, 16, 2):
            left, right = knot(k, j-1), knot(k, j+1)
            if k == 0:
                m.tri(p.cone, left, knot(k+1, j), right)
                m.tri(p.cone, left, right, (x, y, z))
            elif k == 8:
                m.tri(p.cone, right, knot(k-1, j), left)
            else:
                center = knot(k, j, .147)
                edge = (left, knot(k+1, j), right, knot(k-1, j))
                for i in range(4):
                    m.tri(p.cone, edge[i-1], edge[i], center)
    _turned(m, (x, y+h, z), ((p.cone, .046, -.008), (p.cone, .052, -.003),
                              (p.orange, .052, .006), (p.cone, .046, .006),
                              (p.cocoa, 0, -.108)), 12)

    def scoop(u, v, r, mat):
        normals, rings = [], []
        for b, a in ((.8, -.50), (.99, -.16), (.97, .29), (.69, .74), (.38, .93)):
            row, ns = [], []
            for j in range(12):
                theta = j*tau/12
                wiggle = .043*sin(5*theta+3*a)
                rad = r*(b+wiggle)
                row.append((u+rad*cos(theta), v+r*(a+wiggle), z+rad*sin(theta)))
                ns.append(normalized((b*cos(theta), a, b*sin(theta))))
            rings.append(row)
            normals.append(ns)
        m._face(mat, rings[0])
        for k in range(len(rings)-1):
            for j in range(12):
                ij = ((k, j-1), (k+1, j-1), (k+1, j), (k, j))
                m._face(mat, [rings[a][b] for a, b in ij],
                        normals=[normals[a][b] for a, b in ij])
        for j in range(12):
            m._face(mat, [rings[-1][j-1], (u, v+r, z), rings[-1][j]],
                    normals=[normals[-1][j-1], (0, 1, 0), normals[-1][j]])

    if flavour is None:
        for j in range(3):
            y1 = y+h+.023*(j+1)
            _turned(m, (x, y1, z), ((p.cone, .044, -.024), (p.cone, .051, 0),
                                     (p.orange, .052, .006), (p.cone, .046, .006),
                                     (p.cocoa, 0, -.108)), 12)
    else:
        scoop(x, y+h+.026, .064, flavour)
        if flavour == p.berry:
            scoop(x-.007, y+h+.110, .055, p.ivory)
            m.beam(p.cocoa, (x+.032, y+h+.119, z), (x+.066, y+h+.181, z), .017, .024)


def _service(m, p, atlas):
    # A hand-off rack and price plate on the short, open ledge next to the guard.
    x, z = RACK_X, RACK_Z
    m.prism(p.deep, _rounded(x, z, .418, .194, .032), WORKTOP, 1.014)
    for dx in (-.188, .188):
        m.box(p.brass, (x+dx, 1.073, z+.047), (.018, .133, .020))
    m.box(p.brass, (x, 1.136, z+.047), (.392, .018, .018))
    _plate(m, p.deep, x, 1.049, .330, .097, .027, z-.105, z-.092)
    _label(m, atlas, "1  $3    2  $5", (x, 1.049, z-.107), .286, .053)
    for i, mat in enumerate((p.pistachio, p.berry, None)):
        u = x+(1-i)*.138
        _turned(m, (u, 1.136, z), ((p.brass, .035, -.009), (p.brass, .046, -.009),
                                    (p.brass, .046, .009), (p.brass, .035, .009),
                                    (p.brass, .035, -.009)), 12)
        _cone(m, p, u, z, 1.03, mat)

    # Paper tubs and the slotted spoon tin flank a clear working strip at +Z.
    for x, z, count, mat in ((-1.024, -.285, 6, p.teal), (-1.008, -.116, 4, p.berry)):
        _turned(m, (x, WORKTOP, z), ((mat, 0, 0), (mat, .045, 0), (mat, .061, .080),
                                    (p.ivory, .063, .086)), 12)
        for k in range(count):
            _turned(m, (x, WORKTOP+.086+.016*k, z),
                    ((mat, .058, -.005), (mat, .062, .011), (p.ivory, .064, .016),
                     (p.ivory, .057, .016), (p.ivory, 0, -.055)), 10)
        _plate(m, p.deep, x, 1.036, .081, .040, .012, z-.060, z-.041)
        _label(m, atlas, "SOL", (x, 1.036, z-.062), .060, .026)
    x, z = .794, .263
    _turned(m, (x, WORKTOP, z), ((p.steel, 0, 0), (p.steel, .074, 0),
                                (p.steel, .074, .146), (p.brass, .077, .151),
                                (p.brass, .068, .151), (p.deep, .068, .049),
                                (p.deep, 0, .049)), 14)
    for i in range(6):
        a = i*tau/6
        top = (x+.078*cos(a), 1.252+.025*sin(i*9), z+.078*sin(a))
        m.beam(p.steel, (x+.026*cos(a), 1.058, z+.026*sin(a)), top, .010)
        mat = (p.berry, p.teal, p.ivory)[i % 3]
        m.cyl(mat, top, .010, .064, 8, .015)


def build(m):
    p, atlas = _palette(m), _tickets(m)
    _cabinet(m, p, atlas)
    _running_gear(m, p)
    _well(m, p, atlas)
    _service(m, p, atlas)
    _awning(m, p)
    _crest(m, p)
