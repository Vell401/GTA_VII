"""Alianza Exchange. A dockworkers' reading room in a former freight exchange.

Front is -Z. A seven-bay public loggia runs across the closed reading room.
Brick piers follow the old trading floor grid up to the sawtooth roof.
"""
from math import cos, pi, sin, sqrt, tau
from types import SimpleNamespace

from PIL import Image, ImageDraw, ImageFont

from architecture.designs.embarcadero_clock import Face


TITLE = "Портовая биржа Alianza"
CATEGORY = "Общественное здание"

BAY = 3.84
AXES = tuple(BAY*i for i in range(-3, 4))
PIERS = tuple((i-3.5)*BAY for i in range(8))
FLOOR = .026
DOOR = -5.20
LANTERNS = ((0, 3.29, -6.21, 2.15), (-6.22, 3.43, -2.40, 4.2), (6.22, 3.43, -2.40, 4.2))
LIGHTS = [
    ({"name": f"Alianza pendant {i+1}", "translation": (x, y-.058, z),
      "rotation": (-sqrt(.5), 0, 0, sqrt(.5))},
     {"type": "spot", "color": (1.0, .778, .512), "intensity": energy, "range": 7.25,
      "spot": {"innerConeAngle": .47, "outerConeAngle": 1.14}})
    for i, (x, y, z, energy) in enumerate(LANTERNS)
]


def _palette(m):
    return SimpleNamespace(
        brick=m.mat("Alianza rust brick", "#bd6244", .86, finish="brick"),
        pier=m.mat("Alianza dark pressed brick", "#914935", .83, finish="brick"),
        stone=m.mat("Alianza cast limestone", "#e7cda5", .79, finish="concrete"),
        sand=m.mat("Alianza ochre lintel", "#c39970", .80, finish="concrete"),
        base=m.mat("Alianza rubbed granite", "#807568", .81, finish="concrete"),
        floor=m.mat("Alianza terrazzo", "#cdbb9f", .69, finish="concrete"),
        plaster=m.mat("Alianza warm plaster", "#ecdab8", .78, finish="plaster"),
        timber=m.mat("Alianza oiled oak", "#995735", .66, finish="wood"),
        oak=m.mat("Alianza chestnut", "#c08951", .63, finish="wood"),
        iron=m.mat("Alianza bottle green ironwork", "#213e41", .44, .36),
        blue=m.mat("Alianza exchange enamel", "#10545e", .38, .20),
        brass=m.mat("Alianza polished brass", "#e1a95a", .28, .62),
        patina=m.mat("Alianza copper", "#488577", .50, .40),
        roof=m.mat("Alianza membrane", "#716e65", .90),
        clear=m.mat("Alianza reading room glass", "#aad4d7", .14, .11, alpha=.19),
        pane=m.mat("Alianza wire glass", "#789eac", .19, .22, alpha=.48),
        light=m.mat("Alianza opaline globes", "#ffdfa2", .27, emission=.95),
        face=m.mat("Alianza dial ivory", "#fff0cb", .48, emission=.25),
        red=m.mat("Alianza vermilion", "#bf4735", .69),
        bluebook=m.mat("Alianza navy cloth", "#386883", .85),
        paper=m.mat("Alianza paper", "#f7e1b5", .75),
        inlay=m.mat("Alianza bedded brass strips", "#af793e", .41, .47),
    )


def _print(m):
    # One atlas for the parapet name, shift board, reading-room labels and delivery sign.
    labels = ("A L I A N Z A   E X C H A N G E", "DOCKWORKERS' READING ROOM", "1928",
              "PIER     SHIFT     GATE", "03      06:30      N", "07      08:15      S",
              "12      10:45      E", "HARBOR CHARTS", "BOOK RETURNS", "RECEIVING", "ALIANZA")
    font = ImageFont.load_default(size=60)
    draw = ImageDraw.Draw(Image.new("L", (1, 1)))

    def bounds(text):
        return draw.textbbox((0, 0), text, font=font, stroke_width=1)

    pad, text = 9, "\n".join(labels)
    left, top, right, bottom = bounds(text)
    stride = bounds("A\nA")[3]-bounds("A")[3]
    w, h = right-left+2*pad, bottom-top+2*pad
    ink = m.mat("Sign Alianza gold leaf", "#ffedbb", .43, emission=.35)
    m.lettering[ink] = text, font, (left, top, right, bottom), pad

    def write(index, f, u, y, d, width, height):
        x0, y0, x1, y1 = bounds(labels[index])
        aspect = (x1-x0+8)/(y1-y0+8)
        dy = min(height, width/aspect)/2
        dx = dy*aspect
        x, v = pad-left, pad-top+index*stride
        a, b = (x+x0-4)/w, (x+x1+4)/w
        c, e = (v+y0-4)/h, (v+y1+4)/h
        m._face(ink, (f.p(u+dx, y-dy, d), f.p(u-dx, y-dy, d),
                      f.p(u-dx, y+dy, d), f.p(u+dx, y+dy, d)),
                ((a, e), (b, e), (b, c), (a, c)))
    return write


def _block(m, mat, x0, x1, y0, y1, z0, z1):
    m.box(mat, ((x0+x1)/2, (y0+y1)/2, (z0+z1)/2), (x1-x0, y1-y0, z1-z0))


def _plinth(m, p):
    # One unbroken walking plane. The four edges flare down to street level.
    top = [(x, FLOOR, z) for x, z in ((-13.961, -8.19), (-13.961, 7.81),
                                     (13.961, 7.81), (13.961, -8.19))]
    toe = [(x, 0, z) for x, z in ((-14.193, -8.439), (-14.193, 8.04),
                                  (14.193, 8.04), (14.193, -8.439))]
    m.quad(p.floor, *top)
    m.quad(p.base, *toe[::-1])
    for i in range(4):
        m.quad(p.floor, toe[i-1], toe[i], top[i], top[i-1])
    # Small inset strips share no material with the slab or the brass architectural trim.
    def inlay(x, z, width, length):
        y = FLOOR+.004
        a, b = x-width/2, x+width/2
        u, v = z-length/2, z+length/2
        m.quad(p.inlay, (a, y, u), (a, y, v), (b, y, v), (b, y, u))

    for z in (-7.035, -5.682):
        for x in AXES:
            inlay(x, z, BAY-.012, .028)
    for x in PIERS:
        for dx in (-.122, .122):
            inlay(x+dx, -6.358, .024, 1.318)


def _crown(f, p, u, radius, spring, rise, top, back, outside, arcade):
    """Flat brick spandrel, proper intrados and projecting stones around an elliptical opening."""
    m = f.m
    count = 13 if arcade else 9
    skin = p.pier if arcade else p.brick
    border = .254 if arcade else .166

    def point(j, width, d):
        a = pi*(1-j/count)
        return f.p(u+(radius+width)*cos(a), spring+(rise+width)*sin(a), d)

    for i in range(count):
        a, b = point(i, 0, outside), point(i+1, 0, outside)
        c, e = point(i, 0, back), point(i+1, 0, back)
        m.quad(skin, a, (a[0], top, a[2]), (b[0], top, b[2]), b)
        m.quad(skin, e, (e[0], top, e[2]), (c[0], top, c[2]), c)
        m.quad(p.stone if arcade else p.sand, a, b, e, c)
        key = i == count//2
        end = outside+(.152 if key else .086 if arcade else .058)
        width = border+(.122 if key else 0)
        mat = p.stone if key or (arcade and i % 4 != 2) else p.sand if arcade else p.pier
        # The joints reveal the masonry behind. Returns give every block a visible thickness.
        def rim(j, d):
            return [point(j+.014, 0, d), point(j+.014, width, d),
                    point(j+.986, width, d), point(j+.986, 0, d)]
        face, rear = rim(i, end), rim(i, outside-.006)
        m.quad(mat, *face)
        for k in range(4):
            m.quad(mat, face[k-1], rear[k-1], rear[k], face[k])
    if not arcade:
        # Radial bronze muntins meet the glass at the spring line, well behind the voussoirs.
        d = -.298
        center = f.p(u, spring, d)
        for i in range(count):
            m.tri(p.pane, center, point(i, 0, d), point(i+1, 0, d))
            m.quad(p.iron, point(i, 0, d+.040), point(i+1, 0, d+.040),
                   point(i+1, -.068, d+.040), point(i, -.068, d+.040))
        for j in (2, 4, 5, 7):
            m.beam(p.iron, f.p(u, spring, d+.054), point(j, -.022, d+.054), .054, .069)


def _sash(f, p, u, bottom, top, width, ground, fan=False):
    """Deep sash frame with a stepped bevel and true glass on a single plane."""
    m = f.m
    half = width/2
    d = -.24 if ground else -.298

    def ring(inset, depth):
        return [f.p(u+x, y, depth) for x, y in ((-half+inset, bottom+inset),
                (-half+inset, top-inset), (half-inset, top-inset), (half-inset, bottom+inset))]

    outer, inner = ring(0, d+.088), ring(.083, d+.016)
    for i in range(4):
        m.quad(p.iron, outer[i-1], outer[i], inner[i], inner[i-1])
    m.quad(p.clear if ground else p.pane, *inner)
    for offset in (-1, 1):
        f.box(p.iron, u+offset*width/6, (bottom+top)/2, d+.069, .058, top-bottom-.095, .102)
    mid = bottom+(top-bottom)*(.724 if ground else .604)
    f.box(p.iron, u, mid, d+.082, width-.112, .066, .098)
    if ground:
        f.box(p.brass, u, mid-.049, d+.124, width-.142, .021, .034)
    if fan:
        f.box(p.iron, u, top, d+.065, width, .118, .145)
    f.box(p.stone, u, bottom-.047, -.035, width+.292, .139, .655)


def _facade(f, p, axes, pitch, low, high, level, front=False):
    """Loadbearing brick piers and lintels enclose each floor, with no slab behind a pane."""
    ground, fan = level == 0, front and level == 1
    w = 3.0 if ground and front else 2.616 if level < 2 else 2.38
    sill = (.589 if front else .86) if ground else 5.966 if level == 1 else 10.079
    head = 3.767 if ground else 7.589 if fan else 8.606 if level == 1 else 11.796

    def masonry(mat, a, b, y0, y1, returns):
        # Exposed faces only. Neighbouring jambs share one pier and the floor plates close it.
        xy = ((a, y0), (a, y1), (b, y1), (b, y0))
        face = [f.p(x, y, 0) for x, y in xy]
        rear = [f.p(x, y, -.408) for x, y in xy]
        f.m.quad(mat, *face)
        f.m.quad(mat, *rear[::-1])
        for i in returns:
            j = (i+1) % 4
            f.m.quad(mat, face[i], rear[i], rear[j], face[j])

    left = min(axes)-pitch/2
    for u in sorted(axes):
        masonry(p.brick, left, u-w/2, low, high, (0, 2))
        left = u+w/2
    masonry(p.brick, left, max(axes)+pitch/2, low, high, (0, 2))
    for i, u in enumerate(axes):
        door = ground and abs(u) < .001 and f.yaw in (0, 180)
        if not door:
            masonry(p.stone if ground else p.brick, u-w/2, u+w/2, low, sill, (1,))
            _sash(f, p, u, sill, head, w, ground, fan)
        if fan:
            _crown(f, p, u, w/2, head, 1.046, high, -.408, 0, False)
        else:
            masonry(p.brick, u-w/2, u+w/2, head, high, (3,))
            f.box(p.sand if level == 1 else p.stone, u, head+.102, .030, w+.383, .219, .173)
        if ground and not door:
            f.box(p.base, u, .163, .006, pitch, .274, .176)
        if level == 2 and (front or i % 2 == 0):
            # The valances belong to the interior roller blinds above the transoms.
            f.box(p.paper if i % 3 else p.patina, u, head-.183, -.384, w-.060, .405, .027)


def _arcade(m, p, street, write):
    spring = 2.615
    for u in AXES:
        _crown(street, p, u, 1.56, spring, 1.446, 4.65, -.458, .254, True)
    for i, x in enumerate(PIERS):
        for mat, w, d, low, high in (
                (p.base, .958, .951, FLOOR, .432), (p.sand, .865, .876, .432, .573),
                (p.brick, .701, .724, .573, 2.364), (p.stone, .816, .830, 2.364, 2.520),
                (p.sand, .974, .959, 2.520, spring),
                (p.pier, .720, .712, spring, 4.65)):
            street.box(mat, x, (low+high)/2, -.102, w, high-low, d)
        street.box(p.stone, x, 1.468, .234, .272, 1.794, .131)
        for y in (.644, 2.304):
            street.box(p.sand, x, y, .292, .370, .118, .089)
        if i not in (0, 7):
            street.solid(p.stone, [(x-.306, 3.838), (x, 4.197), (x+.306, 3.838),
                                   (x, 3.479)], .229, .334)
            street.solid(p.patina, [(x-.185, 3.838), (x, 4.066), (x+.185, 3.838),
                                    (x, 3.61)], .321, .358)
        street.box(p.stone, x, 4.401, -1.244, .30, .483, 1.958)
        street.box(p.iron, x, 4.151, -1.244, .37, .054, 2.011)

    # Paired corbels leave the end passages open to both pavements.
    for sign in (-1, 1):
        for z, dz in ((-7.38, .52), (-5.06, -.52)):
            m.beam(p.sand, (sign*13.486, 3.36, z), (sign*13.486, 4.184, z+dz), .421, .277)
    for x in (-11.52, -7.68, -3.84, 3.84, 7.68, 11.52):
        m.box(p.timber, (x, 4.611, -6.224), (3.557, .089, 2.25))
        m.box(p.iron, (x, 4.531, -6.222), (.384, .094, .384))
        m.cyl(p.light, (x, 4.439, -6.222), .127, .116, 8, .169)

    # Glazed station sign fretted around two gilded cleats.
    street.box(p.blue, 0, 4.966, .627, 9.91, .790, .196)
    for y in (4.630, 5.302):
        street.box(p.brass, 0, y, .724, 9.827, .033, .033)
    for s in (-1, 1):
        street.box(p.brass, s*4.881, 4.966, .731, .036, .699, .024)
        street.solid(p.brass, [(s*4.597, 5.172), (s*4.721, 4.966),
                                (s*4.597, 4.76), (s*4.473, 4.966)], .71, .752)
    write(0, street, 0, 4.966, .734, 8.575, .468)


def _entry(m, p, f, write):
    # Both closed leaves have full-height jambs, raised oak panels and clear upper lights.
    for s in (-1, 1):
        x = s*.534
        f.box(p.timber, x, .330, .101, 1.067, .608, .172)
        f.box(p.iron, x, .339, .196, .818, .393, .044)
        f.box(p.oak, x, .339, .221, .715, .298, .038)
        f.box(p.brass, x, .094, .200, .999, .096, .039)
        m.quad(p.clear, f.p(x-.487, .615, .106), f.p(x-.487, 2.512, .106),
               f.p(x+.487, 2.512, .106), f.p(x+.487, .615, .106))
        for dx in (-.475, .475):
            f.box(p.timber, x+dx, 1.551, .109, .118, 1.938, .176)
        for y in (.660, 2.483):
            f.box(p.timber, x, y, .108, .987, .129, .175)
        f.box(p.iron, x, 2.103, .142, .896, .057, .093)
        for y in (.936, 1.366):
            f.box(p.brass, s*.168, y, .196, .063, .059, .233)
        f.box(p.brass, s*.168, 1.151, .316, .053, .484, .064)
        f.box(p.stone, s*1.283, 1.596, -.032, .431, 3.14, .469)
        f.box(p.sand, s*1.276, 1.650, .201, .203, 2.673, .068)
        f.box(p.base, s*1.283, .204, .018, .475, .356, .533)
        # Flush wall boxes make the two approach bays distinct from the arch piers.
        xx = s*1.921
        f.box(p.blue, xx, 1.526, .059, .711, .976, .154)
        for y in (1.084, 1.967):
            f.box(p.brass, xx, y, .141, .686, .024, .023)
        if s > 0:
            for j in range(4):
                write(j+3, f, xx, 1.82-.195*j, .142, .614, .083)
        else:
            write(8, f, xx, 1.789, .142, .574, .087)
            f.box(p.iron, xx, 1.447, .155, .573, .166, .058)
            f.box(p.brass, xx, 1.532, .188, .595, .027, .036)
    f.box(p.timber, 0, 1.293, .189, .078, 2.534, .074)
    f.box(p.brass, 0, 1.293, .227, .018, 2.534, .009)
    f.box(p.iron, 0, 2.607, .063, 2.236, .145, .338)
    m.quad(p.clear, f.p(-1.075, 2.662, .036), f.p(-1.075, 3.102, .036),
           f.p(1.075, 3.102, .036), f.p(1.075, 2.662, .036))
    for j in range(-2, 3):
        f.box(p.brass, j*.360, 2.875, .072, .029, .432, .064)
    f.box(p.stone, 0, 3.438, -.045, 3.00, .678, .55)
    f.box(p.blue, 0, 3.362, .229, 3.224, .542, .142)
    write(1, f, 0, 3.362, .305, 3.008, .182)
    f.box(p.sand, 0, 3.704, .144, 3.413, .148, .472)
    f.box(p.blue, 0, 3.913, .048, .872, .256, .146)
    write(2, f, 0, 3.913, .128, .49, .141)


def _receiving(m, p, f, write):
    # The former loading aperture at the rear now takes book deliveries.
    for sign in (-1, 1):
        u = sign*.654
        f.box(p.blue, u, 1.383, -.181, 1.304, 2.714, .115)
        for k in range(5):
            f.box(p.patina, u+(k-2)*.247, 1.420, -.104, .036, 2.475, .082)
        for y in (.23, 1.315, 2.572):
            f.box(p.iron, u, y, -.062, 1.288, .133, .127)
        f.box(p.brass, sign*.183, 1.211, .056, .054, .446, .173)
        m.beam(p.iron, f.p(sign*1.234, 2.836, .018), f.p(sign*1.234, 3.272, .632), .073)
    m.quad(p.pane, f.p(-1.308, 2.699, -.182), f.p(-1.308, 3.767, -.182),
           f.p(1.308, 3.767, -.182), f.p(1.308, 2.699, -.182))
    for i in range(-2, 3):
        f.box(p.iron, i*.477, 3.246, -.133, .051, 1.045, .117)
    f.box(p.iron, 0, 3.278, .266, 3.534, .122, .954)
    f.box(p.patina, 0, 3.366, .299, 3.656, .077, 1.009)
    f.box(p.blue, 0, 3.287, .745, 2.305, .39, .094)
    write(9, f, 0, 3.287, .799, 1.829, .226)
    for u in (-1.62, 1.62):
        f.box(p.base, u, .345, .218, .338, .638, .498)
        f.box(p.stone, u, .694, .218, .36, .088, .52)


def _envelope(m, p, write):
    front, back = Face(m, 0, -7.68), Face(m, 0, 7.68, 2)
    inner = Face(m, 0, DOOR)
    ends = (Face(m, 13.848, 0, 1), Face(m, -13.848, 0, 3))
    _plinth(m, p)
    _arcade(m, p, front, write)
    _entry(m, p, inner, write)
    _receiving(m, p, back, write)
    _facade(inner, p, AXES, BAY, FLOOR, 4.65, 0, True)
    _facade(back, p, AXES, BAY, FLOOR, 4.65, 0)
    for f in ends:
        pitch = (7.68-DOOR)/3
        mids = [f.uz*(DOOR+pitch*(i+.5)) for i in range(3)]
        _facade(f, p, mids, pitch, FLOOR, 4.65, 0)
    for level, low, high in ((1, 5.246, 9.257), (2, 9.579, 12.35)):
        _facade(front, p, AXES, BAY, low, high, level, True)
        _facade(back, p, AXES, BAY, low, high, level)
        for f in ends:
            _facade(f, p, (-5.76, -1.92, 1.92, 5.76), BAY, low, high, level)
    # Continuous stone stringcourses contain the floor plates, with a returned copper drip.
    for mat, w, d, low, high in (
            (p.plaster, 13.913, 7.977, 4.65, 4.798),
            (p.sand, 14.049, 8.066, 4.798, 5.133),
            (p.stone, 14.148, 8.171, 5.133, 5.246),
            (p.pier, 13.876, 7.737, 9.257, 9.413),
            (p.stone, 13.927, 7.827, 9.413, 9.579)):
        _block(m, mat, -w, w, low, high, -d, d)
    for i, x in enumerate(PIERS):
        outer = i in (0, 7)
        w = .774 if outer else .553
        front.box(p.pier, x, 8.797, .037, w, 7.119, .391)
        front.box(p.stone, x, 5.542, .106, w+.156, .596, .466)
        front.box(p.sand, x, 11.974, .178, w+.092, .426, .216)
        front.box(p.stone, x, 12.244, .133, w+.214, .135, .405)
        front.box(p.stone, x, 9.383, .219, w+.054, .141, .098)
        if outer or i in (3, 4):
            front.box(p.stone, x, 8.774, .248, .238, 5.846, .137)
        if not outer:
            back.box(p.pier, x, 8.845, .031, .448, 7.172, .307)
            back.box(p.sand, x, 9.401, .072, .608, .296, .312)
    for f in ends:
        for j in range(5):
            u = -7.68+j*BAY
            f.box(p.pier, u, 8.751, .072, .459, 7.008, .177)
            f.box(p.stone, u, 5.473, .115, .499, .453, .192)
            f.box(p.stone, u, 12.150, .089, .551, .361, .281)
        # Rainwater runs down the harbour end, clamped to the last pier.
        u = f.uz*7.335
        m.cyl(p.patina, f.p(u, 6.28, .294), .089, 12.406, 10)
        for y in (.39, 3.922, 6.428, 9.056, 11.786):
            f.box(p.iron, u, y, .177, .215, .065, .404)
        for y in (4.132, 4.381):
            f.box(p.pier, f.uz*1.24, y, .027, 12.61, .088, .103)


def _attic(m, p, write):
    f = Face(m, 0, -7.68)
    # The rises follow the clock, narrowing to a short ribbed copper crest.
    steps = ((5.893, 13.546), (4.997, 14.096), (3.898, 14.691),
             (2.841, 15.375), (2.109, 16.127), (1.262, 16.607))
    base = 12.052
    for i, (w, y) in enumerate(steps):
        f.box(p.brick, 0, (base+y)/2, -.663, 2*w, y-base, 2.084)
        last = i == len(steps)-1
        span = w if last else (w-steps[i+1][0])/2
        for sign in (-1, 1):
            u = 0 if last else sign*(w-span)
            f.box(p.stone, u, y-.067, -.627, 2*span+.092, .153, 2.228)
            f.box(p.patina, u, y+.044, -.622, 2*span+.186, .087, 2.287)
            if last:
                break
        base = y
    for sign in (-1, 1):
        for u, y in ((1.915, 15.924), (2.526, 15.163), (3.549, 14.472),
                     (4.635, 13.892), (5.572, 13.328)):
            f.box(p.sand, sign*u, (12.252+y)/2, .388, .332, y-12.252, .174)
            f.box(p.stone, sign*u, (12.309+y)/2, .463, .152, y-12.309, .075)
        # Three gilded lines mark the old signal office on the skyline.
        for j, length in enumerate((2.911, 2.476, 1.723)):
            y = 12.755+j*.231
            f.box(p.blue, sign*(1.612+length/2), y, .496, length, .165, .101)
            f.box(p.brass, sign*(1.669+length/2), y+.014, .55, length-.096, .048, .042)
    f.box(p.blue, 0, 15.986, .403, 1.713, .694, .222)
    write(2, f, 0, 15.992, .525, 1.222, .382)

    # A backlit milk-glass dial, stepped copper bezel and riveted railway hands, 10:08.
    y = 13.844

    def polar(a, r, d, shift=0):
        return f.p(-r*sin(a)-shift*cos(a), y+r*cos(a)-shift*sin(a), d)

    for mat, r0, d0, r1, d1 in ((p.stone, 1.739, .365, 1.739, .517),
                                 (p.sand, 1.739, .517, 1.624, .564),
                                 (p.patina, 1.624, .564, 1.58, .67),
                                 (p.brass, 1.58, .67, 1.504, .714),
                                 (p.iron, 1.504, .714, 1.376, .704),
                                 (p.brass, 1.376, .704, 1.352, .701)):
        for j in range(40):
            a, b = tau*j/40, tau*(j+1)/40
            m.quad(mat, polar(a, r0, d0), polar(a, r1, d1), polar(b, r1, d1), polar(b, r0, d0))
    c = f.p(0, y, .701)
    for j in range(40):
        m.tri(p.face, c, polar(tau*(j+1)/40, 1.352, .701), polar(tau*j/40, 1.352, .701))
    for j in range(60):
        a = tau*j/60
        if j % 5 == 0:
            length, width = (.314, .052) if j % 15 == 0 else (.211, .035)
            mark = [(-r*sin(a)-s*cos(a), y+r*cos(a)-s*sin(a)) for r, s in
                    ((1.279-length, width), (1.279, width), (1.279, -width), (1.279-length, -width))]
            f.solid(p.iron, mark, .699, .731)
        else:
            m.quad(p.iron, polar(a, 1.217, .707, .015), polar(a, 1.28, .707, .015),
                   polar(a, 1.28, .707, -.015), polar(a, 1.217, .707, -.015))
    for a, reach, w, d in ((tau*(10+8/60)/12, .871, .103, .733), (tau*8/60, 1.21, .080, .761)):
        arrow = [(-r*sin(a)-s*cos(a), y+r*cos(a)-s*sin(a)) for r, s in
                 ((-.223, 0), (.207, w), (reach*.765, w*.79), (reach, 0),
                  (reach*.765, -w*.79), (.207, -w))]
        f.solid(p.iron, arrow, d, d+.027)
        m.beam(p.brass, polar(a, .177, d+.029), polar(a, .673*reach, d+.029), .011, .034)
    f.disk(p.brass, 0, y, .133, .696, .826, 16)


def _roof(m, p, write):
    # Three actual northlights span a gap in the top floor plate.
    lo, hi, half = -3.82, 4.01, 8.31
    for sign in (-1, 1):
        x = sign*(13.957+half)/2
        m.box(p.roof, (x, 12.491, 0), (13.957-half, .282, 15.745))
        m.box(p.iron, (sign*half, 12.582, (hi+lo)/2), (.164, .245, hi-lo+.154))
    for a, b in ((-7.8725, lo), (hi, 7.8725)):
        _block(m, p.roof, -half, half, 12.35, 12.632, a, b)
    for j in range(3):
        a = lo+(hi-lo)*j/3
        b = a+(hi-lo)/3
        y, peak = 12.671, 14.054
        for s in (-1, 1):
            x = s*half
            panel = [(x, y, a), (x, peak, b), (x, y, b)]
            m.tri(p.patina, *(panel if s > 0 else panel[::-1]))
        m.quad(p.patina, (-half, y, a), (-half, peak, b), (half, peak, b), (half, y, a))
        m.quad(p.plaster, (-half, y-.064, a), (half, y-.064, a),
               (half, peak-.064, b), (-half, peak-.064, b))
        m.quad(p.pane, (-half, y, b), (half, y, b), (half, peak, b), (-half, peak, b))
        m.box(p.iron, (0, y-.043, a), (2*half+.175, .155, .146))
        m.box(p.patina, (0, peak, b), (2*half+.180, .131, .13))
        for k in range(11):
            x = half*(k/5-1)
            m.beam(p.iron, (x, y-.013, a), (x, peak-.013, b), .096, .124)
            m.box(p.iron, (x, (peak+y)/2, b), (.076, peak-y+.060, .110))
    m.box(p.iron, (0, 12.628, hi), (2*half+.174, .145, .158))

    for f, half_width, front in ((Face(m, 0, -7.68), 13.88, True),
                                (Face(m, 0, 7.68, 2), 13.88, False),
                                (Face(m, 13.848, 0, 1), 7.68, False),
                                (Face(m, -13.848, 0, 3), 7.68, False)):
        runs = [(-half_width, -5.892), (5.892, half_width)] if front else [(-half_width, half_width)]
        for a, b in runs:
            for mat, y, d, h, depth, extra in (
                    (p.sand, 12.381, .093, .14, .522, .211),
                    (p.stone, 12.553, .151, .204, .575, .462),
                    (p.patina, 12.701, .137, .104, .617, .544),
                    (p.pier, 12.936, -.054, .403, .318, .044),
                    (p.stone, 13.183, -.034, .110, .407, .148)):
                f.box(mat, (a+b)/2, y, d, b-a+extra, h, depth)
            n = round((b-a)/1.52)
            for i in range(n):
                f.box(p.sand, a+(b-a)*(i+.5)/n, 12.267, .104, .239, .226, .310)

    # Lift housing, book-stack exhaust and the two old chimney pots break the flat returns.
    m.box(p.brick, (-10.814, 13.476, 3.018), (3.091, 1.703, 4.53))
    m.box(p.sand, (-10.814, 14.362, 3.018), (3.298, .148, 4.735))
    m.box(p.patina, (-10.814, 14.486, 3.018), (3.365, .118, 4.761))
    for x in (-11.55, -10.09):
        m.box(p.iron, (x, 13.529, .748), (1.108, .813, .136))
        for i in range(5):
            m.box(p.patina, (x, 13.239+i*.144, .651), (1.043, .048, .119))
    for z in (-2.72, .513):
        m.box(p.iron, (10.893, 12.731, z), (2.733, .216, 1.957))
        m.box(p.patina, (10.893, 13.099, z), (2.452, .598, 1.702))
        for i in range(4):
            m.box(p.iron, (12.132, 12.93+.105*i, z), (.107, .052, 1.414))
        for x in (10.352, 11.434):
            m.cyl(p.iron, (x, 13.408, z), .417, .061, 12)
            for a in range(3):
                m.box(p.base, (x, 13.446+.004*a, z), (.719, .017, .042), 60*a)
    for x in (9.94, 11.55):
        m.box(p.brick, (x, 13.638, 5.712), (.841, 2.124, .929))
        m.box(p.stone, (x, 14.675, 5.712), (.974, .18, 1.056))
        m.cyl(p.patina, (x, 14.968, 5.712), .318, .422, 10, .220)
        m.cyl(p.iron, (x, 15.245, 5.712), .292, .191, 10, .104)
    _attic(m, p, write)


def _pendant(m, p, x, y, z, ceiling):
    m.box(p.iron, (x, (y+ceiling)/2, z), (.043, ceiling-y, .043))
    m.cyl(p.brass, (x, y+.291, z), .114, .144, 8, .066)
    m.cyl(p.blue, (x, y+.173, z), .341, .156, 12, .133)
    m.cyl(p.light, (x, y+.052, z), .161, .127, 12, .277)


def _shelf(m, p, x, z, variant):
    # Bound shipping registers grouped by year. The lower tiers stand proud of the shelves.
    width = 2.814
    m.box(p.timber, (x, 1.257, z+.148), (width, 2.461, .092))
    m.box(p.oak, (x, .206, z-.026), (width, .360, .438))
    for offset in (-1.382, 0, 1.382):
        m.box(p.timber, (x+offset, 1.411, z-.026), (.062, 2.129, .43))
    bindings = (p.red, p.bluebook, p.patina, p.paper, p.sand, p.iron)
    for row in range(6):
        y = .382+row*.416
        m.box(p.oak, (x, y, z-.020), (width+.095, .052, .509))
        if row == 5:
            continue
        for j in range(10):
            seed = 113*variant+31*j+7*row
            if (seed % 11 == 0) or (j in (2, 8) and seed % 4 == 2):
                continue
            h = .232+.038*(seed % 4)
            cx = x+(j-4.5)*.268+(-.026 if j < 5 else .026)
            mat = bindings[(seed+j//3) % len(bindings)]
            # Only the exposed back, top and outside edges of each group are visible.
            a, b = cx-.125, cx+.125
            v, w = y+.025, y+.025+h
            d = z-.22+.014*(seed % 3)
            m.quad(mat, (a, v, d), (a, w, d), (b, w, d), (b, v, d))
            m.quad(p.paper, (a, w, d), (a, w, z+.112), (b, w, z+.112), (b, w, d))
            for u, t in ((a, 1), (b, -1)):
                side = [(u, v, d), (u, v, z+.112), (u, w, z+.112), (u, w, d)]
                m._face(mat, side if t > 0 else side[::-1])
            if j % 3 != 1:
                m.quad(p.brass, (a+.014, w-.083, d-.004), (a+.014, w-.061, d-.004),
                       (b-.014, w-.061, d-.004), (b-.014, w-.083, d-.004))
            for dx in ((.126,) if seed % 3 else (.084, .172)):
                m.quad(p.iron, (a+dx, v, d-.008), (a+dx, w, d-.008),
                       (a+dx+.009, w, d-.008), (a+dx+.009, v, d-.008))


def _table(m, p, x, z, variation):
    m.box(p.oak, (x, .821, z), (2.718, .092, 1.070))
    for s in (-1, 1):
        m.box(p.timber, (x+s*1.011, .403, z), (.177, .754, .822))
    m.box(p.timber, (x, .265, z), (2.042, .124, .112))
    for s in (-1, 1):
        u, v = x+.663*s, z+.883*s
        # A low reading chair on two iron sleds and a shaded green banker's lamp.
        m.box(p.patina, (u, .449, v), (.527, .115, .491))
        m.box(p.timber, (u, .694, v+s*.211), (.519, .402, .063))
        for dx in (-.193, .193):
            m.box(p.iron, (u+dx, .229, v), (.045, .403, .399))
        m.box(p.brass, (u, .892, z), (.251, .055, .158))
        m.box(p.brass, (u, 1.078, z), (.039, .381, .044))
        m.box(p.blue, (u, 1.280, z), (.387, .117, .173))
        m.box(p.light, (u, 1.224, z+s*.029), (.348, .035, .189))
        if s == variation:
            for j in (-1, 1):
                m.beam(p.paper, (u, .885, z+.303*s), (u+j*.217, .913, z+.303*s), .294, .035)
        else:
            for j in range(2):
                m.box(p.red if j else p.bluebook, (u+.024*j, .898+.060*j, z+.318*s),
                      (.324, .060, .231), 10*j-3)


def _ship(m, p, x, z, write):
    # A model of a local two-hold coaster occupies the former sample scale.
    m.box(p.timber, (x, .444, z), (2.71, .836, 1.001))
    m.box(p.blue, (x, .876, z), (2.845, .100, 1.126))
    for i in (-1, 1):
        m.box(p.brass, (x+i*.626, 1.013, z), (.172, .20, .498))
    for mat, shape, half in (
            (p.red, ((-1.304, 1.228), (1.202, 1.228), (1.034, 1.09), (-1.074, 1.09)), .26),
            (p.iron, ((-1.355, 1.413), (-1.291, 1.213), (1.188, 1.213), (1.343, 1.458),
                      (.889, 1.391), (-1.033, 1.391)), .288)):
        m.profile(mat, [(x+u, y) for u, y in shape], z-half, z+half)
    for i in range(4):
        m.box(p.red if i % 2 else p.bluebook, (x+.036+i*.239, 1.463, z), (.224, .155, .412))
    for dx, y, w, h, mat in ((-.698, 1.521, .693, .263, p.paper), (-.699, 1.697, .721, .106, p.blue),
                              (-.706, 1.776, .803, .053, p.paper), (-.81, 1.94, .176, .281, p.red),
                              (-.81, 2.079, .182, .049, p.iron)):
        m.box(mat, (x+dx, y, z), (w, h, .432 if y < 1.9 else .169))
    for dx in (-.177, .937):
        m.box(p.brass, (x+dx, 1.786, z), (.035, .797, .035))
        m.beam(p.iron, (x+dx, 2.006, z), (x+.347, 1.667, z), .025)
    f = Face(m, x, z-.505)
    f.box(p.blue, 0, .665, .014, 1.39, .341, .057)
    write(10, f, 0, .665, .051, 1.002, .173)


def _interior(m, p, write):
    # Two distinct reading bays flank the central information counter.
    for x, y, z, _ in LANTERNS:
        _pendant(m, p, x, y, z, 4.65)
    for s in (-1, 1):
        x = s*1.907
        for z in (-3.893, 1.202, 5.612):
            m.box(p.stone, (x, 2.353, z), (.273, 4.659, .321))
            m.box(p.base, (x, .252, z), (.41, .451, .451))
        for i in range(1, 4):
            x = s*i*BAY
            _shelf(m, p, x, 1.022, i+3*s)
            if i < 3:
                _table(m, p, x, -2.656, 1 if i == 1 else -1)
        m.box(p.plaster, (s*7.7, 2.354, 1.306), (11.64, 4.643, .164))
        m.box(p.timber, (s*7.7, 2.675, 1.191), (11.64, .18, .148))
        for z in (-3.101, -.241, 3.916):
            m.box(p.timber, (s*7.73, 4.466, z), (11.62, .373, .213))
        # Rear archive cabinets, document piles and the workbench seen from the service lane.
        for j in range(3):
            u = s*BAY*(1+j)
            m.box(p.blue, (u, 1.191, 1.932), (3.034, 2.334, .691))
            for y in (.661, 1.235, 1.809):
                m.box(p.oak, (u, y, 2.279), (2.916, .481, .081))
                m.box(p.brass, (u, y+.087, 2.319), (.337, .056, .063))
            m.box(p.timber, (u, .535, 5.166), (2.619, 1.018, 1.092))
            m.box(p.oak, (u, 1.092, 5.166), (2.821, .104, 1.269))
            for k, mat in enumerate((p.bluebook, p.red, p.paper)):
                m.box(mat, (u-.632+.555*k, 1.246-.021*k, 5.28),
                      (.447, .204-.042*k, .648), j*7-4*k)
    _ship(m, p, 11.52, -2.864, write)
    # A sloped newspaper rack opposite the ship. The lift and chart desk close the long view.
    x, z = -11.52, -2.667
    for s in (-1, 1):
        m.box(p.timber, (x+s*1.134, .938, z), (.089, 1.824, .896))
    for j in range(3):
        y, v = .605+.449*j, z-.335+.252*j
        m.box(p.oak, (x, y, v), (2.266, .101, .341))
        for k, mat in enumerate((p.paper, p.bluebook, p.red, p.paper)):
            u = x-.806+k*.543
            m.beam(mat, (u, y+.042, v), (u, y+.483, v+.082), .413, .042)
            m.box(p.timber, (u, y+.098, v-.055), (.457, .091, .043))
    m.box(p.blue, (0, .590, -.112), (3.085, 1.127, 1.044))
    m.box(p.oak, (0, 1.195, -.112), (3.221, .103, 1.156))
    m.box(p.timber, (0, 2.33, 2.399), (3.626, 4.611, .569))
    f = Face(m, 0, 2.109)
    f.box(p.blue, 0, 2.510, .011, 3.414, .613, .108)
    write(7, f, 0, 2.51, .072, 2.937, .245)
    # A relief chart pins berth markers to the two breakwaters behind the enquiry desk.
    f.box(p.bluebook, 0, 1.529, .023, 3.177, 1.247, .086)
    for sign in (-1, 1):
        f.solid(p.patina, [(sign*1.584, .929), (sign*1.584, 2.129),
                            (sign*1.075, 2.129), (sign*.799, 1.496),
                            (sign*1.164, .929)], .064, .082)
        for j in range(3):
            f.box(p.paper, sign*(.844+.062*j), 1.505+.188*j, .088, .453, .052, .018)
    line = ((-.711, 1.973), (-.318, 1.651), (.147, 1.790), (.264, 1.478), (.658, 1.257))
    for a, b in zip(line, line[1:]):
        m.beam(p.brass, f.p(*a, .078), f.p(*b, .078), .021)
    for u, y in line:
        f.disk(p.face, u, y, .052, .064, .093, 8)
    for x in (-1.04, -.515, .037, .823):
        m.box(p.paper, (x, 1.336, -.138), (.332, .181, .596), x*10)

    # Real floors and crosswalls return the upper gallery windows in depth.
    for y, top in ((5.246, 9.257), (9.579, 12.35)):
        m.box(p.plaster, (0, (y+top)/2, .849), (26.889, top-y, .229))
        for x in (-9.60, -1.92, 1.92, 9.60):
            m.box(p.sand, (x, (y+top)/2, 0), (.216, top-y, 14.593))
        for i, x in enumerate(AXES):
            z = -3.32 if i % 2 else -4.52
            m.box(p.oak, (x, y+.577, z), (2.783, 1.154, .852))
            m.box(p.timber, (x, y+1.201, z), (2.9, .103, .936))
            if not (y > 9 and abs(x) < 9):
                m.box(p.light, (x, top-.231, z), (1.574, .107, .367))
                m.box(p.iron, (x, top-.113, z), (.085, .227, .093))
            m.box(p.timber, (x, y+.927, 3.417), (2.632, 1.854, .691))


def build(m):
    p, write = _palette(m), _print(m)
    _envelope(m, p, write)
    _roof(m, p, write)
    _interior(m, p, write)
