"""Cabrillo Aero. Four commercial levels around a two-storey engine gallery."""
from math import cos, sin, pi, tau
from types import SimpleNamespace

from PIL import Image, ImageDraw, ImageFont
from architecture.geometry import polygon


TITLE = "Инженерный центр Cabrillo Aero"
CATEGORY = "Общественное здание"

# At grade the north curtain wall steps back at the two locked glass leaves.
WEST, FRONT, EAST, BACK = -13.40, -6.75, 13.45, 6.90
CX, CZ, RADIUS = 10.05, -3.35, 3.40
GROUND, GALLERY, LAB, STUDIO, ROOF = .115, 4.12, 8.035, 11.575, 15.115
DOOR = -5.93
SIDES = (-1, 1)
LIGHTS = [
    ({"name": name, "translation": at, "rotation": (sin(a/2), 0, 0, cos(a/2))},
     {"type": "spot", "color": tint, "intensity": power, "range": span,
      "spot": {"innerConeAngle": .36, "outerConeAngle": cone}})
    for name, at, a, tint, power, span, cone in (
        ("Cabrillo entry", (0, 3.093, -7.50), -pi/2, (1., .82, .58), 2.64, 7.0, 1.12),
        ("Display engine", (5.66, 6.34, -6.12), -1.97, (1., .87, .72), 5.85, 9.2, .86),
        ("Intake rim", (4.11, 4.94, -5.98), -2.06, (.59, .82, 1.), 3.06, 6.4, .94),
        ("Reception desk", (-5.63, 3.94, -4.42), -pi/2, (1., .77, .51), 2.82, 6.9, 1.08),
    )
]


def _palette(m):
    return SimpleNamespace(
        shell=m.mat("Cabrillo pearl plaster", "#e7e2d4", .78, finish="plaster"),
        stone=m.mat("Quay limestone", "#bcb7a9", .84, finish="concrete"),
        cedar=m.mat("Honey oak joinery", "#c08b5c", .64, finish="wood"),
        ivory=m.mat("Aluminium shade blades", "#f0ebda", .35, .29),
        zinc=m.mat("Pale zinc shell", "#9daba9", .51, .42),
        ink=m.mat("Midnight steel", "#243d4a", .49, .43),
        teal=m.mat("Cabrillo tide enamel", "#176260", .39, .29),
        mint=m.mat("Foam green enamel", "#63b0a7", .44, .21),
        edge=m.mat("Satin nickel", "#b0c1c1", .35, .58),
        brass=m.mat("Apron brass", "#d9a24e", .38, .56),
        dark=m.mat("Deep joinery shadow", "#1a3039", .69, .14),
        felt=m.mat("Warm dark roof membrane", "#545f61", .88),
        clear=m.mat("Aero gallery glazing", "#98cccc", .15, .12, .018, .215),
        blue=m.mat("Marine office glazing", "#53909a", .18, .24, .043, .51),
        sash=m.mat("Smoke blue sash glass", "#497683", .21, .29, .083),
        lens=m.mat("Amber opal lens", "#ffe4ae", .32, emission=.98),
        chart=m.mat("Instrument display screen", "#79d7dd", .31, emission=.61),
        paper=m.mat("Chart stock", "#f5e8cb", .61, emission=.04),
        rust=m.mat("Seat oxblood leather", "#b2543c", .71),
        blade=m.mat("Turbine titanium", "#a9bcc1", .31, .56),
        vane=m.mat("Impeller blued steel", "#566e81", .36, .51),
        amber=m.mat("Turbine safety orange", "#ed8b2a", .40, .16),
    )


def _print_sheet(m):
    labels = ("CABRILLO AERO", "ENGINEERING", "CA  07", "FLIGHT LAB", "TEST  04",
              "RECEPTION", "TURBOFAN", "SERVICE", "A", "B", "VISITORS")
    font = ImageFont.load_default(size=66)
    pen = ImageDraw.Draw(Image.new("L", (1, 1)))

    def bounds(text):
        return pen.textbbox((0, 0), text, font=font, stroke_width=1)

    pad = 10
    stride = bounds("A\n\nA")[3] - bounds("A")[3]
    text = "\n\n".join(labels)
    left, top, right, bottom = bounds(text)
    w, h = right-left+2*pad, bottom-top+2*pad
    ink = m.mat("Sign Cabrillo Aero", "#fff4d9", .52, emission=.29)
    m.lettering[ink] = (text, font, (left, top, right, bottom), pad)
    sheet = {}
    for i, key in enumerate(labels):
        a,b,c,d = bounds(key)
        a,c = a-left+pad-4, c-left+pad+4
        b,d = b-top+pad+stride*i-4, d-top+pad+stride*i+4
        sheet[key] = ((c-a)/(d-b), ((a/w,d/h),(c/w,d/h),(c/w,b/h),(a/w,b/h)))

    def sign(key, at, width, height, side=-1):
        ratio, uv = sheet[key]
        height = min(height, width/ratio)
        width = ratio*height
        x,y,z = at
        m._face(ink, [(x+side*u*width/2, y+v*height/2, z)
                      for u,v in ((-1,-1),(1,-1),(1,1),(-1,1))], uv)

    return sign


def _emblem(m, p, x, y, z, size, side=-1):
    """The leading edge curls back around two strips of blue sky."""
    def part(mat, outline):
        ring, cap = polygon(outline)
        for tri in cap:
            m.tri(mat, *((x+side*size*ring[i][0], y+size*ring[i][1], z) for i in tri))

    part(p.ivory, [(-1., .69), (-.47, .83), (.66, .83), (.42, .53),
                   (-.36, .53), (-.63, .28), (-.68, -.12), (-.47, -.43),
                   (-.83, -.46), (-1.07, -.15), (-1.12, .27)])
    part(p.brass, [(-.72, -.55), (-.11, -.55), (.66, .39), (1.25, .48),
                   (.11, -.85), (-.48, -.85)])
    part(p.mint, [(-.49, -.21), (-.25, .19), (.46, .33), (-.08,-.21)])


def _nose(t, out=0):
    return CX+(RADIUS+out)*sin(t), CZ-(RADIUS+out)*cos(t)


def _corner(out=0):
    return [_nose(pi*i/18, out) for i in range(10)]


def _foot(out=0):
    return [(WEST-out, FRONT-out), *_corner(out), (EAST+out, BACK+out), (WEST-out, BACK+out)]


def _clip(x0, z0, x1, z1, bevel):
    a = min(bevel, (x1-x0)*.47, (z1-z0)*.47)
    return [(x0+a,z0), (x1-a,z0), (x1,z0+a), (x1,z1-a),
            (x1-a,z1), (x0+a,z1), (x0,z1-a), (x0,z0+a)]


def _point(q, h):
    return q[0], h, q[1]


def _strip(m, mat, inside, outside, low, high, closed=True):
    """A continuous folded edge with top, soffit, fascia and a back return."""
    for i in range(0 if closed else 1, len(inside)):
        a,b,c,d = inside[i-1], inside[i], outside[i], outside[i-1]
        m.quad(mat, _point(a,high), _point(b,high), _point(c,high), _point(d,high))
        m.quad(mat, _point(d,low), _point(c,low), _point(b,low), _point(a,low))
        m.quad(mat, _point(d,low), _point(d,high), _point(c,high), _point(c,low))
        m.quad(mat, _point(b,low), _point(b,high), _point(a,high), _point(a,low))
    if not closed:
        for i in (0,-1):
            a,b = inside[i], outside[i]
            face = [_point(a,low), _point(a,high), _point(b,high), _point(b,low)]
            m._face(mat, face if i == 0 else face[::-1])


def _foundation(m, p):
    # Split the slab edge at the two ramp shoulders. There is no buried
    # riser across the walk and the landing shares its edge with the slope.
    foot = _foot(.145)
    front = foot[0][1]
    west, east = (-2.63, front), (2.63, front)
    ring = [foot[0], west, east, *foot[1:]]
    for i, b in enumerate(ring):
        a = ring[i-1]
        m.tri(p.stone, (0,GROUND,0), _point(b,GROUND), _point(a,GROUND))
        m.tri(p.stone, (0,0,0), _point(a,0), _point(b,0))
        if i != 2:
            m.quad(p.stone, _point(a,0), _point(a,GROUND), _point(b,GROUND), _point(b,0))
    left, right = (-2.926,0,-8.311), (2.926,0,-8.311)
    m.quad(p.stone, left, _point(west,GROUND), _point(east,GROUND), right)
    m.tri(p.stone, left, _point(west,0), _point(west,GROUND))
    m.tri(p.stone, right, _point(east,GROUND), _point(east,0))


def _structure(m, p, sign):
    # The gallery is L-shaped in plan. The main slab stops at the back
    # edge of the atrium and a curved reading room cantilevers into the corner.
    _foundation(m, p)
    m.prism(p.stone, [(WEST,.65), (9.61,.65), (9.61,FRONT), *_corner(),
                      (EAST,BACK), (WEST,BACK)], GALLERY-.246, GALLERY)
    m.box(p.stone, (-1.59, GALLERY-.123, -.223), (1.67,.246,1.746))
    for height in (LAB, STUDIO, ROOF):
        m.prism(p.stone, _foot(.30), height-.295, height)
        _strip(m, p.ivory, _foot(.29), _foot(.517), height-.31, height+.052)
        _strip(m, p.teal, _foot(.48), _foot(.555), height-.303, height-.219)

    for x,z in ((-9.83,.267), (-9.83,4.813), (-1.95,4.813), (8.85,4.813),
                (9.387,-5.932), (9.387,.53), (12.505,3.8)):
        m.box(p.shell, (x, (LAB+GROUND)/2, z), (.393,LAB-GROUND,.393))
        m.box(p.teal, (x,.349,z), (.427,.469,.427))
        m.box(p.ivory, (x,7.597,z), (.508,.322,.508))
    # A tall solid service spine anchors the opposite end of the ribbon.
    m.box(p.shell, (-12.01,7.875,-3.979), (3.27,15.75,6.12))
    m.box(p.teal, (-11.91,7.941,-7.277), (2.856,15.882,.522))
    m.box(p.ink, (-11.95,15.878,-3.98), (3.408,.202,7.366))
    m.box(p.ivory, (-11.95,16.004,-3.98), (3.472,.098,7.422))
    m.box(p.zinc, (-11.95,16.094,-3.98), (3.075,.088,7.161))
    for x in (-13.244,-10.575):
        m.box(p.mint, (x,7.946,-7.582), (.093,15.802,.126))
    for y in (1.11, 4.27, 8.243, 11.794):
        m.box(p.ink, (-11.91,y+.731,-7.552), (1.91,1.55,.087))
        for i in range(6):
            m.box(p.mint, (-11.91,y+.121+.239*i,-7.69), (1.925,.084,.236))
    _emblem(m, p, -11.91, 14.63, -7.561, .879)
    m.box(p.ink, (-11.91,3.223,-7.59), (2.182,.51,.124))
    sign("ENGINEERING", (-11.91,3.226,-7.661), 1.988,.25)
    for i in range(5):
        m.box(p.ivory, (-13.758,7.826,-6.435+i*1.17), (.324,15.597,.267))
    for y in (3.78,7.59,11.169,14.74):
        m.box(p.zinc, (-13.664,y,-3.92), (.194,.087,6.16))
        m.box(p.brass, (-11.91,y,-7.613), (2.538,.065,.185))


def _upper_shading(m, p):
    # Deep outer blades have a separate rounded drip rail; the shallower
    # batten below leaves a slot of sky between the two extrusions.
    for height in (LAB, STUDIO):
        y = height+2.297
        _strip(m, p.ivory, _foot(.084), _foot(.789), y, y+.091)
        _strip(m, p.edge, _foot(.775), _foot(.809), y-.019, y+.064)
        _strip(m, p.mint, _foot(.06), _foot(.533), y-.371, y-.302)
        for x in (-9.58, -5.55, -1.55, 2.45, 6.43, 9.77):
            m.beam(p.ink, (x,y+.381,FRONT-.09), (x,y+.025,FRONT-.706), .039,.068)
            m.beam(p.ink, (x,y+.381,BACK+.09), (x,y+.025,BACK+.706), .039,.068)
        for s in SIDES:
            x = WEST if s<0 else EAST
            for z in (-2.96,1.04,5.04):
                m.beam(p.ink, (x+s*.093,y+.381,z), (x+s*.705,y+.022,z), .043,.061)
    # A single shade over the second-floor corner room stops at the atrium.
    def short(d):
        return [(9.36,FRONT-d), *_corner(d), (EAST+d,6.87)]
    _strip(m, p.ivory, short(.013), short(.725), GALLERY-.257, GALLERY+.031, False)
    _strip(m, p.teal, short(.668), short(.756), GALLERY-.277, GALLERY-.172, False)
    _strip(m, p.mint, short(.043), short(.54), 6.185, 6.288, False)


def _windows(m, p, a, b, low, high, bays, glass, bar=None, sill=.29):
    # Plan segments run counter-clockwise. A single pane per bay avoids
    # overlapping transparent layers at the heads of the windows.
    x,z = a
    X,Z = b
    length = ((X-x)**2+(Z-z)**2)**.5
    u,v = (X-x)/length, (Z-z)/length
    axes = ((u,0,v), (0,1,0), (-v,0,u))

    def point(dx, y, depth=0):
        return x+dx*u+depth*v, y, z+dx*v-depth*u

    def bar_box(mat, h, size, span, projection):
        m._block(mat, point(length/2,h,projection), (length,size,span), axes)

    if sill:
        bar_box(p.shell, low+sill/2, sill, .286, -.064)
        bar_box(p.ivory, low+sill, .067, .41, -.010)
    start = low+sill
    for i in range(bays):
        left = i*length/bays
        right = (i+1)*length/bays
        m.quad(glass, point(left,start), point(left,high), point(right,high), point(right,start))
        m._block(p.ink, point(left,(start+high)/2,.023), (.081,high-start,.167), axes)
    if bays>1:
        m._block(p.ink, point(length,(start+high)/2,.023), (.081,high-start,.167), axes)
    bar_box(p.ink, start+.050, .105, .159, .03)
    bar_box(p.ink, high-.055, .112, .172, .043)
    if bar:
        bar_box(p.ink, bar, .082, .158, .031)
        bar_box(p.edge, bar+.006, .043, .026, .118)


def _ribbons(m, p):
    for base in (LAB, STUDIO):
        h = base+3.254
        y = base+2.635
        for a,b,n in (((-10.375,FRONT),(CX,FRONT),10), ((EAST,CZ),(EAST,BACK),5),
                      ((EAST,BACK),(WEST,BACK),13), ((WEST,BACK),(WEST,-.917),4)):
            _windows(m,p,a,b,base,h,n,p.blue,y,.468)
        # Keep the radiused bays individually glazed and avoid a repeated
        # horizontal jamb inside the curve.
        arc = _corner()
        for a,b in zip(arc,arc[1:]):
            _windows(m,p,a,b,base,h,1,p.blue,None,0)
        _strip(m, p.teal, _corner(-.118), _corner(.16), base, base+.47, False)
        _strip(m, p.ink, _corner(-.064), _corner(.129), y, y+.080, False)
    for base,top,level in ((GROUND,3.93,3.221), (GALLERY,7.755,6.87)):
        arc = _corner()
        for a,b in zip(arc,arc[1:]):
            _windows(m,p,a,b,base,top,1,p.clear,None,0)
        _strip(m, p.ink, _corner(-.071), _corner(.136), level, level+.081, False)
        _windows(m,p,(EAST,CZ),(EAST,BACK),base,top,5,p.clear,level,.291)
    _strip(m,p.stone,_corner(-.13),_corner(.112),GROUND,.372,False)
    _windows(m,p,(9.522,FRONT),(CX,FRONT),GROUND,3.937,1,p.clear,3.26,.237)
    _windows(m,p,(9.522,FRONT),(CX,FRONT),GALLERY,7.751,1,p.clear,6.91,.198)


def _service(m, p, sign):
    # The rear strip divides into inspection offices, a goods lift with a
    # sectional overhead door, and two landing shafts. Both rear exits are shut.
    for a,b,n in ((13.446,10.02,2), (8.096,-2.14,5), (-5.852,-13.40,4)):
        _windows(m,p,(a,BACK),(b,BACK),GALLERY,7.764,n,p.blue,6.884,.476)
        if b > -3.0:
            _windows(m,p,(a,BACK),(b,BACK),GROUND,3.913,n,p.clear,3.126,.683)
    for a,b in ((10.02,8.096),(-2.14,-5.852)):
        cx = (a+b)/2
        span = a-b
        m.box(p.shell, (cx,4.136,6.709), (span,8.224,1.085))
        m.box(p.teal, (cx,11.798,6.592), (span-.207,7.805,1.143))
        for y in (5.232, 9.109, 12.654):
            m.box(p.ink, (cx,y+.526,7.217), (span-.544,1.178,.137))
            for j in range(5):
                m.box(p.zinc, (cx,y+.069+.227*j,7.371), (span-.499,.071,.276))
        m.box(p.stone, (cx,1.563,7.33), (min(span,2.489),3.051,.174))
        for s in SIDES:
            w = min(.954,(span-.18)/2)
            x = cx+s*(w/2+.011)
            m.box(p.teal, (x,1.377,7.459), (w,2.587,.105))
            m.box(p.sash, (x,1.96,7.52), (.551,.877,.025))
            m.box(p.ink, (cx+s*.16,1.198,7.56), (.047,.562,.132))
        m.box(p.ink, (cx,2.904,7.431), (min(2.382,span),.38,.096))
        sign("A" if cx<0 else "B", (cx,2.917,7.488), .26,.302, 1)
        m.box(p.teal, (cx,3.206,7.521), (min(span+.27,3.27),.175,1.087))
        m.box(p.lens, (cx,3.105,7.78), (1.344,.042,.137))
    m.box(p.teal, (9.057,4.675,7.257), (1.619,.501,.136))
    sign("TEST  04", (9.057,4.675,7.334), 1.348,.231, 1)
    m.box(p.ink, (.025,4.012,BACK), (26.85,.222,.414))
    m.box(p.ivory, (0,4.115,7.168), (26.93,.12,.348))
    m.box(p.shell, (-9.623,1.989,6.632), (7.549,3.956,.547))
    m.box(p.ink, (-9.537,1.746,6.957), (5.699,3.367,.193))
    for j in range(10):
        y = .289+.315*j
        m.box(p.zinc, (-9.537,y,7.076), (5.322,.297,.073))
        if j==6:
            for i in range(-2,3):
                m.box(p.sash, (-9.54+.955*i,y,7.124), (.81,.219,.041))
    for s in SIDES:
        x = -9.537+2.768*s
        m.box(p.teal, (x,1.773,7.154), (.186,3.373,.271))
        m.box(p.brass, (x,.61,7.324), (.224,1.096,.163))
    m.box(p.ink, (-9.537,3.599,7.032), (5.714,.374,.298))
    sign("SERVICE", (-9.537,3.603,7.189), 1.711,.255, 1)
    m.box(p.ivory, (-9.537,3.848,7.322), (6.12,.148,1.28))

    # North light on the west workshop elevation; a row of fixed privacy fins
    # interrupts the light from the street on the test-room windows.
    _windows(m,p,(WEST,BACK),(WEST,-.919),GROUND,3.941,4,p.blue,3.136,.838)
    _windows(m,p,(WEST,BACK),(WEST,-.919),GALLERY,7.745,4,p.blue,6.877,.491)
    m.box(p.ivory, (WEST,4.012,2.977), (.764,.237,7.907))
    for j in range(10):
        z = -.51+.754*j
        m.box(p.teal, (-13.647,5.896,z), (.477,3.489,.083), 18)
        m.box(p.edge, (-13.86,5.883,z+.069), (.067,3.447,.101), 18)
    for y in (.378,3.712):
        m.box(p.zinc, (-13.62,y,2.981), (.39,.173,7.841))
    # A shallow maintenance canopy and deck band below the eastern windows.
    m.box(p.ivory, (13.48,4.045,1.791), (.463,.233,10.395))
    m.box(p.teal, (13.539, .245,1.782), (.342,.276,10.193))
    for z in (-2.81,.427,3.72,6.531):
        m.box(p.ink, (13.575,1.997,z), (.151,3.862,.117))
        m.beam(p.ivory, (13.59,3.126,z), (14.044,3.872,z), .078)


def _entry(m, p, sign):
    # The centre of the inclined apron and landing remain free of fittings.
    for s in SIDES:
        m.box(p.ink, (s*2.114,1.838,-6.295), (.224,3.518,1.055))
        m.box(p.brass, (s*2.111,1.863,-6.862), (.129,3.458,.102))
        m.box(p.cedar, (s*1.987,1.673,-6.328), (.044,3.116,.871))
        m.box(p.ink, (s*1.087,1.397,DOOR), (.086,2.54,.169))
        m.box(p.teal, (s*1.969,1.381,DOOR), (.096,2.562,.191))
        m.box(p.ink, (s*.034,1.396,DOOR-.039), (.052,2.534,.109))
        for x0,x1 in ((.05,1.074),(1.087,1.987)):
            a,b = sorted((s*x0,s*x1))
            m.quad(p.clear,(a,GROUND,DOOR),(a,2.694,DOOR),(b,2.694,DOOR),(b,GROUND,DOOR))
        for y in (.246,1.089,2.642):
            m.box(p.ink, (s*1.002,y,DOOR-.02), (1.989,.157 if y<.3 else .074,.087))
        m.box(p.brass, (s*.179,1.289,DOOR-.151), (.044,.736,.045))
        for y in (.961,1.607):
            m.box(p.edge,(s*.179,y,DOOR-.078),(.046,.044,.154))
        m.box(p.mint,(s*1.002,1.465,DOOR-.022),(1.961,.031,.023))
        m.box(p.stone,(s*2.154,.327,-6.833),(.302,.464,.206))
        for u in (-.43,.43):
            m.box(p.brass, (s*2.148+u*.44,3.365,-7.147), (.077,.169,1.065))
        m.beam(p.teal, (s*2.423,4.262,-6.796), (s*2.423,3.504,-8.004), .067)
    m.box(p.dark, (0,1.395,DOOR-.011), (.035,2.571,.099))
    m.box(p.ink, (0,2.945,DOOR), (4.009,.533,.237))
    sign("VISITORS", (0,2.926,DOOR-.126), 1.225,.198)
    m.box(p.dark, (-2.141,1.431,-6.96), (.239,.416,.093))
    m.box(p.chart, (-2.141,1.522,-7.012), (.188,.116,.017))
    for i in range(3):
        m.box(p.edge, (-2.141,1.317+.041*i,-7.015), (.119,.018,.009))
    # A thin swept canopy with a rolled leading edge and timber underneath.
    m.prism(p.ink, _clip(-3.091,-8.214,3.091,-5.768,.393), 3.222,3.372)
    m.prism(p.cedar, _clip(-2.952,-8.102,2.952,-5.779,.351), 3.176,3.224)
    m.prism(p.teal, _clip(-3.183,-8.289,3.183,-5.702,.421), 3.368,3.881)
    m.prism(p.brass, _clip(-3.204,-8.307,3.204,-5.694,.435), 3.867,3.929)
    m.prism(p.ivory, _clip(-3.242,-8.342,3.242,-5.66,.443), 3.928,4.021)
    for x in (-1.677,0,1.677):
        m.box(p.lens, (x,3.157,-7.51), (1.242,.039,.158))
    sign("CABRILLO AERO", (-.239,3.616,-8.304), 4.231,.392)
    _emblem(m,p,1.96,3.625,-8.308,.22)

    # Floor-to-ceiling vision panels. No intermediate rail cuts across the fan.
    for a,b in ((-10.375,-2.216), (2.216,3.273), (3.273,7.613), (7.613,9.522)):
        m.quad(p.clear,(a,.308,FRONT),(a,7.769,FRONT),(b,7.769,FRONT),(b,.308,FRONT))
    for a,b in ((-10.375,-2.216), (2.216,9.522)):
        m.box(p.stone, ((a+b)/2,.211,FRONT), (b-a,.257,.354))
        m.box(p.teal, ((a+b)/2,.374,FRONT-.021), (b-a,.115,.318))
    m.quad(p.clear,(-2.221,3.497,FRONT),(-2.221,7.77,FRONT),
           (2.221,7.77,FRONT),(2.221,3.497,FRONT))
    for x in (-10.37,-8.23,-5.95,-3.56,-2.214,2.214,3.273,7.613,9.522):
        m.box(p.ink, (x,4.029,FRONT-.024), (.099,7.521,.207))
        m.box(p.edge, (x,4.018,FRONT-.135), (.039,7.497,.033))
    for y in (4.529,6.819,7.679):
        m.box(p.ink, (-.423,y,FRONT-.022), (19.896,.109,.212))
        m.box(p.teal, (-.423,y+.019,FRONT-.151), (19.896,.067,.066))
    for x in (-9.858,-2.717,8.978):
        m.box(p.ivory, (x,3.952,-7.006), (.148,7.679,.418))
        m.beam(p.edge, (x,6.41,-7.136), (x,7.697,-7.526), .076)
    m.box(p.teal, (-.394,7.462,-7.16), (20.196,.127,.883))
    m.box(p.brass, (-.394,7.501,-7.62), (20.247,.067,.064))


def _engine(m, p, sign):
    # The inlet axis is ten degrees off the window normal. In this frame u
    # runs to the observer's right, v is up and t is the distance towards them.
    c, s = cos(pi/18), sin(pi/18)

    def vector(u, v, t):
        return -c*u+s*t, v, -s*u-c*t

    def at(u, v, t):
        x,y,z = vector(u,v,t)
        return 5.25+x, 2.36+y, -3.30+z

    def polar(a, r, t):
        return at(r*cos(a), r*sin(a), t)

    def turn(rows, n, cap=False):
        # The profile runs up the outer wall, around the intake bead and
        # back through the duct. Smooth tangents preserve the metallic lip.
        angles = [i*tau/n for i in range(n)]
        last = None
        for mat, r, t in rows:
            ring = [polar(a,r,t) for a in angles]
            if last is None:
                if cap:
                    m._face(mat, ring[::-1])
            else:
                dr, dt = r-r0, t-t0
                length = (dr*dr+dt*dt)**.5
                normals = [vector(cos(a)*dt/length,sin(a)*dt/length,-dr/length) for a in angles]
                for i in range(n):
                    u,v = normals[i-1],normals[i]
                    m._face(mat, (last[i-1],last[i],ring[i],ring[i-1]), normals=(u,v,v,u))
            last, r0, t0 = ring, r, t
        if cap:
            m._face(mat, last)

    turn(((p.vane,.686,-1.709), (p.blade,.813,-1.553), (p.vane,.974,-.943),
          (p.amber,1.021,-.825), (p.teal,1.388,-.453), (p.ivory,1.512,-.185),
          (p.teal,1.591,.201), (p.teal,1.606,.762), (p.amber,1.606,.822),
          (p.blade,1.594,1.055), (p.blade,1.523,1.264), (p.ivory,1.443,1.299),
          (p.blade,1.354,1.238), (p.vane,1.315,1.07),
          (p.dark,1.316,.28), (p.dark,.686,-1.709)), 32)
    turn(((p.ink,1.324,.296), (p.dark,1.328,.381)), 32, True)

    # Swept, pitched titanium blades. Each vane has a closed trailing edge
    # and a bright leading edge, not a radial stripe painted onto the hub.
    for i in range(16):
        sides = []
        for r, sweep, half, depth in ((.285,0,.172,.962), (.584,.044,.16,.937),
                                      (.985,.151,.146,.913), (1.322,.316,.125,.871)):
            a = i*tau/16+sweep
            ring = [polar(a-half,r,depth+.051), polar(a+half,r,depth-.141),
                    polar(a+half,r,depth-.174), polar(a-half,r,depth+.006)]
            if sides:
                old = sides[-1]
                for j,mat in enumerate((p.blade,p.ink,p.vane,p.ivory)):
                    k = (j+1)%4
                    m.tri(mat,old[j],ring[j],ring[k])
                    m.tri(mat,old[j],ring[k],old[k])
            sides.append(ring)
    turn(((p.ink,.351,.567), (p.teal,.366,.971), (p.amber,.356,1.017),
          (p.ink,.291,1.214), (p.vane,.176,1.337), (p.ink,.087,1.372)), 24, True)
    for i in range(17):
        a,b = i*.351, (i+1)*.351
        r = .012+i*.004
        m.quad(p.ivory, polar(a,r,1.374),polar(a,r+.012,1.374),
               polar(b,r+.016,1.374),polar(b,r+.004,1.374))

    # Transport cradle on an illuminated island. Two transverse saddles
    # actually meet the underside of the cowling at their forked ends.
    island = (2.861,-5.472,7.823,-1.189)
    m.prism(p.dark, _clip(*island,.462), GROUND,.255)
    m.prism(p.brass, _clip(*island,.527), .255,.303)
    m.prism(p.stone, _clip(2.917,-5.416,7.767,-1.245,.49), .303,.379)
    for t in (-.475,.685):
        m.beam(p.ink, at(-1.32,-1.818,t),at(1.32,-1.818,t),.177,.198)
        for side in SIDES:
            foot = at(1.189*side,-1.894,t)
            m.box(p.zinc, foot, (.434,.174,.379), -10)
            m.beam(p.amber, at(1.218*side,-1.798,t),at(1.012*side,-.875,t),.156,.149)
            m.beam(p.ink, at(.568*side,-1.801,t),at(1.091*side,-1.008,t),.073)
    for side in SIDES:
        m.beam(p.ink,at(1.2*side,-1.819,-.696),at(1.2*side,-1.819,.901),.149)
        m.box(p.lens, (5.343+side*1.323,.382,-5.092), (.976,.025,.069))
    m.box(p.ink, (5.44,.565,-5.248), (1.884,.373,.161))
    sign("TURBOFAN",(5.44,.585,-5.335),1.415,.201)
    # Display lighting is hung from the structural floor above.
    for x,y,z in ((5.66,6.34,-6.12),(4.11,4.94,-5.98)):
        m.beam(p.ink,(x,7.748,z),(x,y+.156,z),.032)
        m.cyl(p.teal,(x,y+.193,z),.097,.244,12,.069)
        m.cyl(p.lens,(x,y+.059,z),.083,.028,12)


def _lobby(m, p, sign):
    # The stair rises to the projecting landing. Its handrails turn into
    # the open gallery rail at the head; the entrance aisle remains clear.
    left, right = -9.32, -2.425
    rise, run = (GALLERY-GROUND)/23, (right-left)/23
    for i in range(23):
        x,y = left+(i+.5)*run, GROUND+(i+1)*rise
        m.box(p.cedar, (x,y-.061,-.269), (run-.002,.122,1.422))
        m.box(p.brass, (x-run*.466,y-.021,-.26), (.029,.044,1.445))
    for z in (-.936,.387):
        m.beam(p.teal, (left,GROUND+.004,z),(right,GALLERY-.122,z),.098,.214)
        for i in (0,4,8,12,16,20,22):
            x = left+(i+.5)*run
            y = GROUND+(i+1)*rise
            m.box(p.ink, (x,y+.508,z), (.046,1.077,.046))
        for dh in (.408,.721,1.031):
            m.beam(p.brass if dh>1 else p.edge, (left,GROUND+dh+rise*.5,z),
                   (right,GALLERY+dh+rise*.5,z), .057 if dh>1 else .024)
    for x0,x1,z in ((-9.83,-2.418,.672),(-.755,9.68,.67),(-2.436,-.731,-1.035)):
        count = round((x1-x0)/1.21)
        for i in range(count+1):
            m.box(p.ink, (x0+i*(x1-x0)/count,GALLERY+.562,z), (.053,1.141,.053))
        for y in (.238,.524,.805,1.11):
            m.box(p.brass if y>1 else p.edge, ((x0+x1)/2,GALLERY+y,z),
                  (x1-x0,.078 if y>1 else .03,.079 if y>1 else .03))
    for x in (-.764,9.658):
        end = -1.03 if x<0 else -6.575
        for y in (.242,.529,.811,1.11):
            m.beam(p.brass if y>1 else p.ink, (x,GALLERY+y,.68),
                   (x,GALLERY+y,end), .065 if y>1 else .03)
        for j in range(1,6 if x>0 else 2):
            m.box(p.ink,(x,GALLERY+.55,.68+j*(end-.68)/5),(.047,1.124,.047))

    # Ribbed oak gallery wall. The two doors lead to the flight planning suite.
    m.box(p.shell, (-.274,5.993,2.553), (19.956,3.737,.332))
    m.box(p.cedar, (4.883,5.97,2.318), (8.814,3.691,.158))
    for j in range(23):
        m.box(p.brass, (.635+j*.386,5.974,2.219), (.035,3.631,.065))
    m.box(p.teal, (4.779,6.086,2.111), (5.583,1.264,.232))
    _emblem(m,p,6.737,6.071,1.988,.581)
    sign("FLIGHT LAB",(4.061,6.119,1.981),3.397,.549)
    for x in (-7.89,-1.687):
        m.box(p.ink, (x,5.466,2.357), (1.944,2.719,.176))
        for s in SIDES:
            m.box(p.teal, (x+s*.441,5.459,2.256), (.864,2.531,.079))
            m.box(p.blue, (x+s*.441,5.968,2.207), (.659,.938,.026))
        m.box(p.lens, (x,7.064,2.151), (1.329,.082,.384))
    m.box(p.stone, (-4.65,2.035,.836), (11.676,3.826,.305))
    m.box(p.teal, (5.945,2.021,1.188), (9.529,3.886,.216))
    for j in range(13):
        m.box(p.mint, (1.582+j*.704,2.069,1.051), (.048,3.619,.059))
    m.box(p.ink, (.187,1.56,.601), (2.483,2.87,.22))
    for s in SIDES:
        m.box(p.zinc, (.189+s*.544,1.509,.454), (1.073,2.67,.074))
    m.box(p.lens, (.172,3.143,.372), (1.879,.075,.272))
    # Reception island and visitors' seats on the opposite side of the lobby.
    for mat,x0,x1,z0,z1,low,high in (
            (p.dark,-7.792,-3.462,-4.58,-3.329,GROUND,.292),
            (p.cedar,-7.854,-3.402,-4.68,-3.222,.288,1.046),
            (p.brass,-7.923,-3.334,-4.79,-3.148,1.041,1.093),
            (p.stone,-7.937,-3.315,-4.8,-3.124,1.093,1.179)):
        m.prism(mat, _clip(x0,z0,x1,z1,.265), low, high)
    for i in range(19):
        m.box(p.brass, (-7.54+.211*i,.641,-4.701), (.037,.769,.05))
    m.box(p.teal, (-5.645,.748,-4.758), (2.419,.458,.102))
    sign("RECEPTION",(-5.644,.746,-4.818),1.955,.263)
    for x in (-6.77,-4.551):
        m.box(p.ink, (x,1.354,-3.744), (.108,.331,.074))
        m.box(p.dark, (x,1.54,-3.766), (.688,.39,.069))
        m.box(p.edge, (x,1.537,-3.81), (.173,.047,.021))
        m.box(p.paper, (x-.482,1.194,-4.287), (.274,.028,.362), -11)
        m.box(p.rust, (x,.662,-2.783), (.576,.252,.551))
        m.box(p.rust, (x,1.043,-2.528), (.535,.734,.111))
        m.cyl(p.ink,(x,.341,-2.783),.078,.449,8)
    for x in (-7.439,-3.738):
        m.beam(p.ink,(x,7.756,-4.421),(x,4.089,-4.421),.023)
    m.box(p.teal, (-5.59,4.154,-4.421), (4.113,.201,.313))
    m.box(p.lens, (-5.59,4.027,-4.421), (4.015,.065,.252))
    for z in (-5.389,-4.51,-3.632):
        m.box(p.dark, (-9.496,.259,z), (.732,.282,.791))
        m.box(p.rust, (-9.416,.511,z), (.836,.221,.837))
        m.box(p.rust, (-9.774,.779,z), (.148,.603,.822))
    for x in (-8.822,-3.202,1.032,8.585):
        m.box(p.lens,(x,7.711,-3.067),(.149,.079,4.299))
    # A discussion table faces the curved glazing above the turbine.
    for h in (GROUND,GALLERY):
        m.cyl(p.teal,(11.461,h+.391,-2.061),.229,.779,12)
        m.cyl(p.cedar,(11.461,h+.787,-2.061),.799,.087,18)
        for dz in (-1.132,1.132):
            m.box(p.ink, (11.464,h+.217,-2.061+dz), (.376,.432,.391))
            m.box(p.rust, (11.464,h+.514,-2.061+dz), (.567,.167,.602))
            m.box(p.rust, (11.464,h+.742,-2.061+dz*1.241), (.555,.612,.112))
        m.box(p.paper, (11.466,h+.841,-2.029), (.442,.021,.301), 20)
        m.box(p.ink, (11.465,h+3.63,-1.927), (.989,.291,.26))
        m.box(p.lens, (11.465,h+3.46,-1.927), (.971,.061,.223))


def _offices(m, p):
    # Window view sequence: projecting blades, desk and screen, then the
    # timber core several metres behind. The upper studio has drawing islands.
    for floor in (LAB, STUDIO):
        m.box(p.shell, (-.62,floor+1.663,.371), (16.471,3.324,4.427))
        m.box(p.cedar, (-.34,floor+1.601,-1.914), (12.444,3.186,.166))
        for x in (-7.451,-1.244,5.102):
            m.box(p.teal, (x,floor+1.304,-2.071), (1.728,2.61,.197))
            m.box(p.sash, (x,floor+1.614,-2.177), (1.401,.721,.026))
        for x in (-9.597,-3.35,2.631,8.326):
            m.box(p.shell, (x,floor+1.663,-4.179), (.198,3.32,4.505))
        for x in (-10.88,-4.46,.411,7.388,10.597):
            m.box(p.shell, (x,floor+1.663,4.405), (.265,3.322,4.646))
        for row, positions in ((-1,(-7.325,-.37,5.22,10.97)),(1,(-8.051,2.779,8.735))):
            for i,x in enumerate(positions):
                z = row*(4.762 if floor==LAB else 4.448)
                width = 2.179 if i%2 else 2.705
                m.box(p.cedar,(x,floor+.841,z),(width,.096,.862))
                for s in SIDES:
                    m.box(p.ink,(x+s*(width/2-.229),floor+.408,z),(.096,.817,.684))
                m.box(p.ink,(x,floor+1.095,z+row*.12),(.068,.417,.093))
                m.box(p.teal,(x,floor+1.337,z+row*.12),(.878,.526,.102))
                if (i+row)%3==0:
                    m.box(p.chart,(x,floor+1.338,z+row*.18),(.783,.444,.027))
                m.box(p.rust if i%2 else p.mint,
                      (x+.183,floor+.933,z-row*.891),(.623,.827,.134))
                m.box(p.dark,(x+.183,floor+.309,z-row*.742),(.542,.621,.471))
                m.box(p.lens, (x,floor+3.205,z), (width+.667,.089,.195))
        for s in SIDES:
            x = 11.07*s
            m.box(p.teal, (x,floor+.543,.175), (.916,1.078,3.499))
            m.box(p.cedar, (x,floor+1.135,.175), (1.115,.13,3.731))
            m.box(p.lens, (x,floor+3.212,.302), (.185,.087,3.241))
            for j in range(4):
                m.box(p.paper if j%2 else p.brass, (x,floor+1.345,-1.12+j*.639), (.409,.294,.512))
    # Equipment benches seen through the lower workshop and service elevations.
    for x,z,depth in ((11.68,2.204,3.508),(-11.621,3.251,4.208)):
        for y in (GROUND,GALLERY):
            m.box(p.teal,(x,y+.484,z),(1.142,.968,depth))
            m.box(p.cedar,(x,y+1.023,z),(1.305,.112,depth+.194))
            for i in range(4):
                m.box(p.ink,(x,y+1.389,z-1.234+i*.808),(.652,.626,.556))
                m.box(p.chart,(x+(.334 if x>0 else -.334),y+1.454,z-1.234+i*.808),
                      (.017,.224,.398))
            m.box(p.ink,(x,y+3.641,z),(.198,.282,depth+.019))
            m.box(p.lens,(x,y+3.478,z),(.173,.057,depth))
    for x in (1.175,5.422,11.774):
        for y in (GROUND,GALLERY):
            m.box(p.shell, (x-1.529,y+1.886,4.521),(.184,3.78,4.544))
            m.box(p.ink, (x,y+.455,5.484),(2.263,.909,.79))
            m.box(p.cedar, (x,y+.962,5.484),(2.481,.115,.925))
            m.box(p.teal, (x,y+1.294,5.514),(.689,.588,.123))
            m.box(p.ink, (x,y+3.649,4.917),(2.435,.261,.195))
            m.box(p.lens, (x,y+3.481,4.917),(2.422,.093,.173))


def _roof(m, p, sign):
    # A continuous coping, a recessed walkable membrane and the head of the
    # service lift. Short ducts terminate on raised curbs above the roof.
    m.prism(p.felt, _foot(.033), ROOF, ROOF+.059)
    _strip(m,p.shell,_foot(-.153),_foot(.17),ROOF+.041,15.557)
    _strip(m,p.zinc,_foot(-.209),_foot(.231),15.557,15.641)
    m.box(p.stone, (-3.945,15.317,2.053), (5.124,.303,6.382))
    m.box(p.teal, (-3.945,16.384,2.053), (4.791,1.866,6.097))
    m.box(p.ivory, (-3.945,17.392,2.053), (5.095,.154,6.445))
    m.box(p.zinc, (-3.945,17.512,2.053), (4.972,.101,6.321))
    m.box(p.ink, (-3.982,16.39,-1.041), (3.635,1.43,.123))
    for j in range(7):
        m.box(p.edge, (-3.982,15.809+.189*j,-1.154), (3.639,.076,.143))
    m.box(p.zinc, (-1.533,16.223,3.664), (.109,2.034,1.253))
    m.box(p.ink, (-1.435,16.159,4.102), (.113,.419,.042))
    m.box(p.teal, (-4.105,16.265,5.156), (3.116,1.373,.149))
    sign("CA  07", (-4.106,16.278,5.241), 2.155,.548, 1)
    for x in (-9.612, 1.544, 4.658):
        m.box(p.ink, (x,15.329,2.867), (2.326,.322,3.951))
        m.box(p.zinc, (x,15.879,2.867), (2.123,.849,3.812))
        m.box(p.ivory, (x,16.314,2.867), (2.213,.087,3.908))
        for i in range(4):
            m.box(p.ink, (x,15.621+.149*i,.935), (1.846,.071,.074))
        for z in (2.041,3.762):
            m.cyl(p.vane,(x,16.376,z),.718,.108,14)
            m.cyl(p.dark,(x,16.436,z),.588,.043,14)
            for i in range(3):
                m.box(p.edge, (x,16.481,z), (1.367,.051,.041), 60*i)
            m.cyl(p.zinc,(x,16.536,z),.141,.089,10)
    for z in (1.848,3.859):
        m.box(p.zinc, (-7.399,15.736,z), (2.364,.426,.613))
        m.box(p.zinc, (-.479,15.733,z), (2.219,.36,.597))
        m.box(p.edge, (3.053,15.782,z), (1.129,.443,.565))
    # Sawtooth roof monitors and their individual standing seams.
    for z in (-3.854,-1.172):
        m.box(p.stone, (6.049,15.321,z), (8.732,.313,2.095))
        m.prism(p.ink, _clip(1.763,z-.96,10.331,z+.96,.142),15.46,15.558)
        for i in range(8):
            x = 2.376+i*1.043
            m.beam(p.sash,(x,15.611,z-.842),(x,16.252,z+.481),1.019,.098)
            m.beam(p.zinc,(x-.509,15.634,z-.882),(x-.509,16.292,z+.493),.064,.122)
        m.box(p.zinc, (6.019,15.897,z+.609), (8.392,.746,.271))
        m.box(p.edge, (6.019,16.297,z+.545), (8.519,.094,.344))
        for x in (1.858,10.178):
            end = [(x,15.528,z-.856), (x,15.528,z+.532), (x,16.259,z+.532)]
            m._face(p.ink, end if x<5 else end[::-1])


def build(m):
    p = _palette(m)
    sign = _print_sheet(m)
    _structure(m, p, sign)
    _upper_shading(m, p)
    _ribbons(m, p)
    _service(m, p, sign)
    _entry(m, p, sign)
    _engine(m, p, sign)
    _lobby(m, p, sign)
    _offices(m, p)
    _roof(m, p, sign)
