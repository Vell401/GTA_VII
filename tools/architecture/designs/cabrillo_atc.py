"""Cabrillo ATC. The twelve outward-canted windows face Juniper's apron."""
from math import cos, sin, tan, radians, degrees, tau, pi, sqrt


TITLE = "Диспетчерская башня Cabrillo"
CATEGORY = "Инфраструктура"
DECK = 19.48
SIDES = 12
PITCH = tau / SIDES
HALF = tan(PITCH / 2)
LIGHTS = [
    ({"name": name, "translation": xyz, "rotation": (-sqrt(.5), 0, 0, sqrt(.5))},
     {"type": "spot", "color": tint, "intensity": power, "range": span,
      "spot": {"innerConeAngle": .36, "outerConeAngle": 1.11}})
    for name, xyz, tint, power, span in [
        ("Cabrillo approach", (0, 3.32, -5.33), (1., .81, .54), 2.45, 7.4),
        ("Cabrillo tower watch", (0, 23.03, 1.04), (1., .81, .63), 2.05, 7.8),
        ("Cabrillo flight strips", (0, 23.03, -1.61), (.68, .87, 1.), 1.35, 6.1),
    ]
]


def radial(a, u, y, d):
    """u is along a flat, d measures from the axis to the flat, in metres."""
    return u*cos(a)+d*sin(a), y, u*sin(a)-d*cos(a)


def corner(i, height, d):
    return radial(i*PITCH, -d*HALF, height, d)


def clipped(x0, z0, x1, z1, bevel):
    return [(x0+bevel, z0), (x1-bevel, z0), (x1, z0+bevel), (x1, z1-bevel),
            (x1-bevel, z1), (x0+bevel, z1), (x0, z1-bevel), (x0, z0+bevel)]


def build(m):
    white = m.mat("Cabrillo shell white plaster", "#e7dfc9", .74, finish="plaster")
    concrete = m.mat("Pearl precast concrete", "#cfc8b6", .82, finish="concrete")
    paving = m.mat("Apron paving concrete", "#bbb7a9", .87, finish="concrete")
    teal = m.mat("Cabrillo tide enamel", "#176260", .42, .29)
    mint = m.mat("Mist turquoise enamel", "#65b2aa", .38, .32)
    fascia = m.mat("Ivory aluminium enamel", "#eee9d9", .39, .33)
    rim = m.mat("Dull nickel steel", "#a2b3b0", .33, .71)
    frame = m.mat("Storm green structural steel", "#224148", .49, .43)
    deep = m.mat("Instrument graphite", "#192e36", .59, .12)
    zinc = m.mat("Barley grey zinc", "#94a39e", .62, .4)
    rust = m.mat("Runway vermilion enamel", "#dc5733", .42, .26)
    ochre = m.mat("Ochre safety paint", "#e7ad44", .62, .09)
    wood = m.mat("Cedar shelter soffit", "#b98456", .65, finish="wood")
    green = m.mat("Tower anti-glare glazing", "#63b9bc", .15, .16, .055, .29)
    glass = m.mat("Lobby glazing", "#97cdca", .14, .12, .028, .31)
    panes = m.mat("Stair sash glass", "#3f7179", .21, .29, .11)
    dark = m.mat("Roof membrane", "#424d50", .95)
    opal = m.mat("Warm opal lens", "#ffe4ab", .34, emission=.92)
    rose = m.mat("Aviation red beacon lens", "#ff3218", .21, emission=1.)
    screen = m.mat("Radar glass", "#144357", .34, emission=.46)
    track = m.mat("Radar phosphor lens", "#62e9cc", .26, emission=.94)
    chart = m.mat("Log paper", "#f0e2bd", .68, emission=.075)

    def rb(a, mat, u, y, d, w, h, depth):
        m.box(mat, radial(a, u, y, d), (w, h, depth), -degrees(a))

    def band(mat, y0, y1, d0, d1=None, reverse=False):
        if d1 is None:
            d1 = d0
        for i in range(SIDES):
            quad = [corner(i, y0, d0), corner(i, y1, d1),
                    corner(i+1, y1, d1), corner(i+1, y0, d0)]
            m.quad(mat, *(quad[::-1] if reverse else quad))

    def disk(mat, low, high, d):
        m.prism(mat, [(x, z) for x, _, z in (corner(i, 0, d) for i in range(SIDES))], low, high)

    def sign(a, text, y, d, w, h, colour="#f2e7cb", u=0.):
        m.sign(text, radial(a, u, y, d), w, h, -degrees(a), colour)

    # The grade line runs uninterrupted from the passenger sidewalk to the
    # covered threshold. The two side pods house power and weather equipment.
    m.prism(paving, clipped(-5.84, -6.31, 5.84, 5.09, .66), 0, .106)
    for x in (-4.65, -2.97, -1.53, 1.53, 2.97, 4.65):
        m.box(zinc, (x, .107, -5.063), (.013, .002, 2.43))
    m.prism(concrete, clipped(-5.36, -4.25, 5.36, 4.38, .44), .104, .325)
    m.prism(white, clipped(-5.17, -4.05, 5.17, 4.18, .42), .325, 3.47)
    m.prism(frame, clipped(-5.23, -4.12, 5.23, 4.24, .45), 3.47, 3.61)
    m.prism(fascia, clipped(-5.53, -4.35, 5.53, 4.5, .47), 3.61, 3.89)
    m.prism(dark, clipped(-5.31, -4.17, 5.31, 4.32, .43), 3.89, 3.94)
    # A shallow enclosed entry projects from the mass, visible through the
    # glass. Split fixed sidelights and the two locked access doors.
    m.box(concrete, (0, .151, -4.95), (4.6, .09, 1.4))
    m.box(paving, (0, .227, -4.77), (4.28, .072, 1.04))
    m.box(frame, (0, 1.672, -4.08), (4.15, 2.755, .06))
    m.box(wood, (0, 1.575, -4.13), (3.66, 2.51, .042))
    m.box(deep, (0, 1.62, -4.187), (1.63, 2.55, .082))
    m.box(rim, (0, 2.58, -4.246), (1.36, .12, .046))
    for side in (-1, 1):
        m.box(teal, (side*2.08, 1.803, -4.59), (.215, 3.38, 1.07))
        m.box(fascia, (side*2.08, 1.795, -5.157), (.252, 3.31, .092))
        m.box(glass, (side*1.472, 1.565, -5.042), (.932, 2.48, .016))
        m.box(glass, (side*.488, 1.567, -5.044), (.872, 2.485, .021))
        m.box(frame, (side*.979, 1.563, -5.065), (.074, 2.59, .095))
        m.box(rim, (side*.035, 1.563, -5.061), (.055, 2.59, .087))
        m.box(rim, (side*.177, 1.267, -5.167), (.035, .66, .032))
        for h in (.963, 1.57):
            m.box(frame, (side*.177, h, -5.118), (.036, .034, .109))
        for h in (.38, 1.52, 2.74):
            m.box(mint if h == 1.52 else frame, (side*.977, h, -5.061),
                  (1.95, .042 if h == 1.52 else .112, .073))
        m.box(teal, (side*1.49, .707, -4.464), (.715, .748, .45))
        m.box(wood, (side*1.49, 1.097, -4.472), (.786, .077, .493))
        m.box(frame, (side*1.51, 1.325, -4.457), (.39, .301, .094))
        m.box(screen, (side*1.51, 1.325, -4.511), (.344, .26, .03))
        # Protective bollards, staff intercom and canopy stanchions.
        x = side*2.48
        for y, rad, height, mat in ((.171, .132, .13, zinc), (.64, .076, .87, frame),
                                     (.886, .079, .091, ochre), (1.09, .085, .042, rim)):
            m.cyl(mat, (x, y, -5.993), rad, height, 12)
        m.box(teal, (side*2.853, 1.795, -5.519), (.168, 3.378, .174))
        m.box(rim, (side*2.853, .32, -5.519), (.244, .43, .245))
        m.beam(teal, (side*2.853, 2.62, -5.515), (side*2.853, 3.41, -4.63), .093)
    m.box(deep, (-2.078, 1.52, -5.253), (.214, .42, .099))
    m.box(track, (-2.078, 1.607, -5.309), (.154, .113, .018))
    for y in (1.39, 1.43, 1.47):
        for x in (-2.122, -2.078, -2.034):
            m.box(rim, (x, y, -5.31), (.025, .023, .013))
    m.box(frame, (0, 3.118, -4.632), (3.96, .621, 1.045))
    sign(0, "CABRILLO  /  ATC", 3.08, 5.166, 3.28, .367)
    m.prism(wood, clipped(-3.76, -6.47, 3.76, -3.68, .48), 3.427, 3.539)
    m.prism(teal, clipped(-3.833, -6.54, 3.833, -3.66, .48), 3.538, 3.768)
    m.prism(mint, clipped(-3.864, -6.57, 3.864, -3.63, .49), 3.766, 3.834)
    for x in (-1.84, 0, 1.84):
        m.box(opal, (x, 3.408, -5.835), (1.36, .038, .146))
    for side in (-1, 1):
        m.box(frame, (side*3.976, 1.867, -4.088), (1.297, 1.903, .088))
        m.box(panes, (side*3.976, 1.874, -4.14), (1.151, 1.741, .038))
        for y in (.995, 2.77):
            m.box(concrete, (side*3.976, y, -4.183), (1.47, .095, .294))
        for h in (1.39, 1.78, 2.17, 2.56):
            m.box(teal, (side*3.976, h, -4.222), (1.305, .042, .22))
    # Cabinet doors, vents, cable troughs, a small bench under the side
    # windows and gutters let each face describe a different service.
    for a in (pi/2, -pi/2):
        for j in range(3):
            u = -2.16+2.17*j
            if a > 0 and j != 2:
                rb(a, frame, u, 1.835, 5.215, 1.812, 2.364, .102)
                for k in range(14):
                    rb(a, zinc, u, .819+k*.15, 5.311, 1.655, .072, .165)
            else:
                rb(a, frame, u, 2.046, 5.205, 1.946, 1.749, .103)
                rb(a, panes, u, 2.046, 5.271, 1.79, 1.588, .043)
                rb(a, mint, u, 2.05, 5.329, .057, 1.73, .092)
                rb(a, concrete, u, 1.141, 5.35, 2.015, .096, .384)
                rb(a, teal, u, 2.992, 5.419, 2.066, .118, .583)
            rb(a, concrete, u-.994, 1.87, 5.19, .072, 3.11, .047)
        for u in (-3.46, 3.46):
            rb(a, zinc, u, 1.87, 5.284, .108, 3.47, .13)
            for y in (.64, 2.74):
                rb(a, rim, u, y, 5.298, .154, .068, .154)
    for x in (-3.58, 3.58):
        m.box(frame, (x, 1.64, 4.221), (2.16, 2.64, .095))
        for k in range(2):
            u = x + (k-.5)*.995
            m.box(teal, (u, 1.64, 4.307), (.976, 2.50, .097))
            m.box(rim, (x+(k-.5)*.15, 1.52, 4.39), (.049, .51, .068))
            for j in range(6):
                m.box(zinc, (u, 2.38-j*.084, 4.38), (.712, .037, .067))
    m.box(frame, (0, 1.94, 4.247), (3.506, 1.114, .171))
    sign(pi, "AIR SIDE   09 | 27", 1.94, 4.349, 3., .35)

    # A faceted shaft has a deep stair slot on each third face. Rib widths
    # decrease toward the top, then the ribs splay beneath the instrument floor.
    disk(concrete, 3.92, 4.192, 3.24)
    disk(teal, 4.192, 4.334, 3.125)
    band(white, 4.324, 15.478, 2.777, 2.358)
    for j in range(4):
        h = 4.51 + 2.626*j
        ap = 2.777 - (h-4.324)*.03755
        band(concrete, h, h+.062, ap+.027, ap+.022)
        for i in (0, 3, 6, 9):
            a = PITCH*i
            rb(a, frame, 0, h+1.251, ap+.009, .925, 2.176, .152)
            rb(a, panes, 0, h+1.254, ap+.095, .769, 2.000, .041)
            for v in (.54, 1.01, 1.476, 1.944):
                rb(a, mint, 0, h+v, ap+.172, .98, .058, .213)
            rb(a, opal, 0, h+2.19, ap+.126, .74, .051, .067)
    for i in range(SIDES):
        a = (i-.5)*PITCH
        m.beam(concrete, radial(a, 0, 4.27, 2.96), radial(a, 0, 15.66, 2.566), .235, .29)
        m.beam(fascia, radial(a, 0, 4.39, 3.099), radial(a, 0, 15.57, 2.717), .156, .062)
        if i % 3 == 2:
            a = i*PITCH
            m.beam(teal, radial(a, 0, 4.315, 2.93), radial(a, 0, 15.458, 2.53), .765, .31)
            m.beam(mint, radial(a, 0, 4.39, 3.09), radial(a, 0, 15.46, 2.696), .37, .042)
    disk(frame, 15.423, 15.712, 2.813)
    band(teal, 15.644, 17.256, 2.77, 4.13)
    for i in range(SIDES):
        a = (i-.5)*PITCH
        m.beam(fascia, radial(a, 0, 14.28, 2.644), radial(a, 0, 18.825, 5.202), .195, .34)
        m.beam(rim, radial(a, 0, 16.83, 4.029), radial(a, 0, 19.152, 6.361), .064, .093)
    # The mechanical mezzanine carries a louvred intake and a lap-jointed
    # vent belt. Painted staggered blocks identify the airport from the air.
    disk(frame, 17.237, 18.672, 4.218)
    for i in range(SIDES):
        a = i*PITCH
        for j in range(6):
            rb(a, zinc if j % 3 else rim, 0, 17.367+j*.137, 4.255, 2.043, .063, .121)
        rb(a, rust if i % 2 == 0 else fascia, 0, 18.395, 4.238, 2.231, .396, .101)
    band(white, 18.63, 19.009, 4.241, 5.448)
    disk(teal, 18.995, 19.284, 6.325)
    disk(fascia, 19.279, 19.435, 6.464)
    disk(zinc, 19.433, DECK, 6.397)
    # Separate posts and rails enclose the 360-degree access gallery.
    for i in range(SIDES):
        a = i*PITCH
        for u in (-6.22*HALF, 0):
            rb(a, teal, u, DECK+.539, 6.22, .074, 1.082, .074)
            rb(a, frame, u, DECK+.048, 6.22, .136, .096, .155)
        for height, width in ((.267, .036), (.535, .032), (.79, .033), (1.072, .075)):
            m.beam(rim if height < 1. else mint, corner(i, DECK+height, 6.22),
                   corner(i+1, DECK+height, 6.22), width)
        rb(a, rim, 0, DECK+.074, 6.248, 3.337, .123, .04)
        if i % 2 == 0:
            rb(a, opal, 0, 19.018, 6.333, 1.486, .087, .055)
    # Flight deck glazing is a shell, not a closed top. The toe laminate,
    # canted screen, rubber gasket and mullion share the same arris.
    disk(teal, DECK, 19.983, 4.44)
    disk(wood, 19.98, 20.109, 4.517)
    band(green, 20.109, 23.213, 4.395, 5.132)
    for i in range(SIDES):
        a = i*PITCH
        p = corner(i, 20.057, 4.413)
        q = corner(i, 23.24, 5.166)
        m.beam(frame, p, q, .142, .189)
        m.beam(fascia, corner(i, 20.102, 4.489), corner(i, 23.2, 5.232), .072, .061)
        rb(a, rim, 0, 20.192, 4.418, 2.397, .07, .084)
        rb(a, frame, 0, 23.097, 5.101, 2.757, .133, .124)
        # One framed panel doubles as the gallery door, with actual hardware.
        if i == 1:
            for u in (-.574, .574):
                m.beam(frame, radial(a, u, 20.107, 4.444), radial(a, u, 22.401, 4.987), .064)
            rb(a, frame, 0, 22.368, 4.983, 1.19, .091, .113)
            rb(a, ochre, -.37, 21.126, 4.725, .247, .045, .081)
    # A radar repeater with individual targets and the current flight list
    # sit above each workstation. The centre has a smaller briefing island.
    for i in (0, 2, 4, 5, 6, 7, 8, 10):
        a = i*PITCH
        rb(a, frame, 0, 20.491, 3.437, 1.472, .759, .701)
        rb(a, wood, 0, 20.905, 3.423, 1.69, .093, .873)
        rb(a, rim, -.224, 20.999, 3.671, .119, .151, .077)
        rb(a, deep, -.224, 21.259, 3.669, .928, .60, .12)
        rb(a, screen, -.224, 21.257, 3.598, .868, .541, .025)
        for r in (.105, .208):
            for j in range(16):
                p = tau*j/16
                q = tau*(j+1)/16
                m.beam(track, radial(a, -.317+r*cos(p), 21.26+r*sin(p), 3.582),
                       radial(a, -.317+r*cos(q), 21.26+r*sin(q), 3.582), .011)
        m.beam(track, radial(a, -.317, 21.26, 3.582), radial(a, -.14, 21.413, 3.582), .013)
        for j in range(5):
            rb(a, track if j != 2 else ochre, .043, 21.41-j*.072, 3.58, .168, .023, .012)
        rb(a, deep, .485, 21.148, 3.667, .414, .39, .208)
        rb(a, screen, .485, 21.148, 3.556, .369, .34, .028)
        for j in range(4):
            rb(a, track if j % 2 else opal, .495, 21.258-.076*j, 3.534, .254, .022, .016)
        rb(a, deep, -.215, 20.985, 3.246, .667, .063, .265)
        rb(a, chart, .44, 20.96, 3.269, .35, .016, .396)
        rb(a, opal, -.224, 21.385, 3.736, .48, .047, .023)
        for side in (-1, 1):
            rb(a, zinc, side*.529, 20.578, 3.817, .265, .252, .094)
        # Small articulated chairs leave the aisle open at every desk.
        u = .09 if i % 2 else -.121
        rb(a, rim, u, 20.373, 2.619, .088, .462, .088)
        rb(a, deep, u, 20.631, 2.625, .55, .126, .519)
        rb(a, teal, u, 20.969, 2.376, .509, .597, .095)
        for side in (-1, 1):
            rb(a, frame, u+side*.272, 20.809, 2.58, .045, .068, .361)
            rb(a, frame, u+side*.272, 20.741, 2.52, .03, .154, .04)
        rb(a, frame, u, 20.176, 2.63, .63, .064, .12)
    m.cyl(frame, (0, 20.535, 0), .685, .85, 16)
    m.cyl(wood, (0, 20.994, 0), 1.07, .076, 20)
    m.box(chart, (0, 21.052, 0), (1.486, .027, .978), 17)
    m.cyl(ochre, (0, 21.126, 0), .086, .126, 12)
    # Deep eaves shield the flight deck. Timber strips alternate with the
    # warm ceiling strips and tapered fin brackets below the rain lip.
    disk(wood, 23.191, 23.328, 5.664)
    disk(frame, 23.317, 23.511, 5.83)
    disk(mint, 23.506, 23.65, 5.918)
    disk(fascia, 23.644, 23.903, 5.991)
    disk(teal, 23.895, 24.337, 5.48)
    band(zinc, 24.332, 24.622, 5.45, 4.738)
    disk(dark, 24.61, 24.715, 4.743)
    for i in range(SIDES):
        a = i*PITCH
        rb(a, opal, 0, 23.151, 3.54, 1.548, .076, .183)
        rb(a, opal, 0, 23.168, 5.423, 1.821, .047, .096)
        for u in (-1.05, 1.05):
            m.beam(fascia, radial(a, u, 22.674, 5.074), radial(a, u, 23.281, 5.678), .091, .146)
        if i % 3 == 0:
            rb(a, teal, 0, 24.109, 5.49, 2.998, .443, .081)
            sign(a, "JUNIPER", 24.111, 5.544, 2.41, .32)
        elif i % 3 == 1:
            sign(a, "09 / 27", 24.111, 5.507, 1.72, .303, "#ffcb62")

    # Asymmetric radar tree. The collimator dish sits above the radio shelter,
    # with a four-pole cage, striped mast, service ladder and a separate VHF rack.
    m.prism(white, clipped(-1.92, -1.423, 1.92, 1.429, .21), 24.712, 25.687)
    m.prism(teal, clipped(-2.01, -1.487, 2.01, 1.496, .25), 25.684, 25.833)
    for s in (-1, 1):
        for j in range(5):
            m.box(frame, (0, 24.89+.137*j, 1.449*s), (2.1, .07, .072))
        m.box(zinc, (2.87*s, 24.98, .55), (.84, .544, 1.24))
        m.cyl(frame, (2.87*s, 25.266, .55), .334, .078, 16)
        m.cyl(rim, (2.87*s, 25.309, .55), .168, .029, 12)
    tx, tz = -.52, .06
    for i in range(4):
        a, b = pi*.5*i+.785, pi*.5*i+2.356
        p = (tx+.614*cos(a), 25.838, tz+.614*sin(a))
        q = (tx+.614*cos(b), 25.838, tz+.614*sin(b))
        u = (tx+.394*cos(a), 27.927, tz+.394*sin(a))
        v = (tx+.394*cos(b), 27.927, tz+.394*sin(b))
        m.beam(rust, p, u, .117)
        m.beam(fascia, p, v, .051)
        m.beam(fascia, q, u, .051)
    for s in (-1, 1):
        m.beam(zinc, (tx+.265*s, 25.822, tz+.534), (tx+.265*s, 27.957, tz+.534), .048)
    for step in range(8):
        m.box(fascia, (tx, 25.986+.257*step, tz+.534), (.526, .043, .048))
    m.cyl(frame, (tx, 27.945, tz), .65, .148, 16)
    m.cyl(zinc, (tx, 28.152, tz), .358, .265, 16)
    m.cyl(rust, (tx, 28.496, tz), .236, .465, 12)
    # A shallow parabolic grid and solid azimuth head, tilted away from the sky.
    def dish(u, v, depth=0):
        d = depth+.087*u*u+.183*v*v-.22*v
        return tx+u*.92718+d*.37461, 28.93+v, tz+u*.37461-d*.92718
    for layer in range(8):
        v = -.47+layer*.132
        for j in range(14):
            m.beam(fascia if layer in (0,7) else rim, dish((j-7)*.278, v),
                   dish((j-6)*.278, v), .047 if layer in (0,7) else .027)
    for j in range(-7, 8):
        u = j*.278
        m.beam(rust if j%7 == 0 else fascia, dish(u, -.522), dish(u, .513), .046)
        if j%3 == 0:
            m.beam(frame, (tx, 28.432, tz), dish(u, -.216), .072)
    for s in (-1, 1):
        m.beam(rim, dish(1.81*s, -.44), dish(0, .01, 1.06), .036)
    m.beam(deep, dish(-.192, .02, 1.068), dish(.192, .02, 1.068), .116)
    for x, z, height in ((2.626, -1.688, 30.413), (-2.91, -1.969, 28.61), (1.27, 2.714, 27.564)):
        m.cyl(zinc, (x, 24.864, z), .231, .32, 12)
        for i in range(5):
            span = (height-25.021)/5
            m.cyl(fascia if i % 2 else rust, (x, 25.021+span*(i+.5), z),
                  .088-.011*i, span, 10)
        m.cyl(frame, (x, height+.027, z), .105, .064, 12)
        m.cyl(rose, (x, height+.131, z), .079, .164, 12, .055)
    for a in (pi/4, 3*pi/4, 5*pi/4, 7*pi/4):
        p = radial(a, 0, 24.182, 5.33)
        m.cyl(frame, p, .14, .62, 12)
        m.cyl(rose, (p[0], 24.617, p[2]), .104, .253, 12, .082)
