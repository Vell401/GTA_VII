"""Coastlight. Three folded roofs rise from the promenade to the stage house."""
from math import ceil, hypot, pi, sin


TITLE = "Концертный зал Coastlight"
CATEGORY = "Общественное здание"


def build(m):
    silver = m.mat("Coastlight bead-blasted aluminium", "#c5cfce", .40, .42)
    pewter = m.mat("Weathered pewter roofing", "#9dadae", .46, .40)
    hem = m.mat("Folded titanium edges", "#e0e0d1", .36, .51)
    cedar = m.mat("Coastlight laminated cedar", "#bc8353", .65, finish="wood")
    spruce = m.mat("Pacific spruce end grain", "#deb17a", .66, finish="wood")
    elm = m.mat("Fumed elm stave", "#986745", .68, finish="wood")
    bronze = m.mat("Patinated gunmetal", "#374741", .41, .40)
    brass = m.mat("Satin silicon bronze", "#c39a61", .34, .51)
    sand = m.mat("Coastlight board-formed sandstone", "#c9b9a2", .83, finish="concrete")
    paving = m.mat("Shell-white honed terrazzo", "#e1d3bb", .73, finish="concrete")
    basalt = m.mat("Basalt plinth and thresholds", "#646963", .80, finish="concrete")
    clear = m.mat("Clear foyer curtain wall", "#aec9bc", .15, .06, alpha=.19)
    transom = m.mat("Blue-green upper foyer glass", "#9ebbb7", .20, .14, alpha=.38)
    back_glass = m.mat("Deep acoustic clerestory", "#4d7376", .26, .23)
    opal = m.mat("Etched clerestory glass", "#97b2ae", .33, .18, emission=.08)
    rust = m.mat("Vermilion wayfinding enamel", "#a94e37", .48, .17)
    light = m.mat("Ivory opal fitting", "#ffdfaa", .32, emission=.49)
    velvet = m.mat("Concert oxblood velvet", "#813f46", .88, emission=.06)
    ebony = m.mat("Concert grand black lacquer", "#282a2d", .24, .12)
    ivory = m.mat("Piano key tops", "#ebdfc4", .36)

    def block(mat, x0, x1, y0, y1, z0, z1):
        m.box(mat, ((x0+x1)/2, (y0+y1)/2, (z0+z1)/2), (x1-x0, y1-y0, z1-z0))

    def wall(mat, a, b, low, high, depth):
        y = (low+high)/2
        m.beam(mat, (a[0], y, a[1]), (b[0], y, b[1]), depth, high-low)

    def section(x, xs, heights):
        for i in range(len(xs)-1):
            if x <= xs[i+1]:
                t = (x-xs[i]) / (xs[i+1]-xs[i])
                return heights[i] + t*(heights[i+1]-heights[i])
        return heights[-1]

    street_x = (-18.8, -6.4, 6.6, 18.8)

    def street(x):
        return section(x, street_x, (-9.75, -11.65, -10.75, -8.90))

    # Each roof is a broad folded plate. The pitch changes independently of
    # the diagonal drip edge. Successive plates expose high, light-catching cuts.
    roofs = (
        (0.0, 9.40, .094, (-18.75, -8.1, 4.9, 18.75), (6.28, 8.67, 6.71, 8.20)),
        (8.05, 17.65, -.073, (-17.95, -3.7, 7.6, 18.04), (8.86, 13.45, 10.08, 10.97)),
        (16.15, 24.36, -.204, (-17.18, -8.3, 5.45, 17.15), (10.02, 13.16, 16.65, 12.44)),
    )

    def roof(i, x, s, lift=0):
        start, _, pitch, xs, h = roofs[i]
        return x, section(x, xs, h)+(s-start)*pitch+lift, street(x)+s

    def shift_y(p, dy):
        return p[0], p[1]+dy, p[2]

    def trim(a, b):
        for mat, lo, hi in ((bronze, -.50, -.44), (spruce, -.44, -.14),
                            (cedar, -.14, -.075), (hem, -.075, 0.0)):
            m.quad(mat, shift_y(a, lo), shift_y(a, hi), shift_y(b, hi), shift_y(b, lo))

    for i, (start, end, _, xs, _) in enumerate(roofs):
        cuts = sorted({*xs, *(x for x in street_x if xs[0] < x < xs[-1])})
        for xl, xr in zip(cuts, cuts[1:]):
            a, b = roof(i, xl, start), roof(i, xr, start)
            c, d = roof(i, xr, end), roof(i, xl, end)
            m.quad(pewter if xs[1] < (xl+xr)/2 < xs[2] and i < 2 else silver, a, d, c, b)
            m.quad(cedar, *(shift_y(p, -.50) for p in (a, b, c, d)))
            trim(a, b)
            trim(c, d)
        trim(roof(i, xs[-1], start), roof(i, xs[-1], end))
        trim(roof(i, xs[0], end), roof(i, xs[0], start))
        for xl, xr in zip(xs, xs[1:]):
            bays = ceil((xr-xl)/1.50)
            for j in range(bays):
                x = xl+(xr-xl)*j/bays
                m.beam(hem if not j else pewter, roof(i, x, start+.065, .035),
                       roof(i, x, end-.065, .035), .12 if not j else .045, .066)

    def pane(mat, a, b, lo_a, lo_b, hi_a, hi_b):
        m.quad(mat, (a[0], lo_a, a[1]), (a[0], hi_a, a[1]),
               (b[0], hi_b, b[1]), (b[0], lo_b, b[1]))

    # The upper cuts recede well behind the metal lip. A timber grille over
    # the sunny half of each clerestory makes its thickness visible end-on.
    for i, s in ((1, 9.08), (2, 17.28)):
        cuts = sorted({-16.05, 16.05, *(x for r in roofs[i-1:i+1] for x in r[3] if -16.05 < x < 16.05),
                       -6.4, 6.6})
        for left, right in zip(cuts, cuts[1:]):
            n = ceil((right-left)/1.55)
            for j in range(n):
                a, b = left+(right-left)*j/n, left+(right-left)*(j+1)/n
                low_a, low_b = roof(i-1, a, s), roof(i-1, b, s)
                hi_a, hi_b = roof(i, a, s, -.47), roof(i, b, s, -.47)
                pane(opal if (a+b)/2 < (-3.7 if i == 1 else 5.45) else back_glass,
                     low_a[::2], low_b[::2], low_a[1], low_b[1], hi_a[1], hi_b[1])
                m.beam(bronze, low_a, hi_a, .085, .15)
                m.beam(bronze, hi_a, hi_b, .14, .10)
                if (i == 1 and -15.7 < (a+b)/2 < -5.2) or (i == 2 and -4.0 < (a+b)/2 < 12.1):
                    for t in (.20, .73):
                        x = a+(b-a)*t
                        lo, hi = roof(i-1, x, s)[1], roof(i, x, s, -.49)[1]
                        m.box(spruce, (x, (lo+hi)/2, street(x)+s-.17), (.115, hi-lo, .39), yaw=-23)

    floor = .90
    plinth = [(-16.65, -11.87), (15.70, -11.87), (17.20, -9.68), (17.20, 10.5),
              (16.23, 13.35), (9.94, 13.35), (9.94, 14.76), (1.25, 14.76),
              (1.25, 13.35), (-16.45, 13.35), (-16.86, 11.76), (-16.86, -9.68)]
    m.prism(basalt, plinth, 0, .68)
    m.prism(paving, plinth, .68, floor)

    # Six 150 mm risers and a 1:15 ramp share a level landing at the door.
    stair_l, stair_r, landing_r = -13.69, .66, 2.98
    tread, front = .46, -14.63
    for j in range(6):
        z, h = front+tread*j, .15*(j+1)
        block(paving, stair_l, stair_r, 0, h, z, z+tread)
        block(basalt, stair_l+.05, stair_r-.05, h-.026, h-.012, z-.009, z+.012)
    block(paving, stair_r, landing_r, 0, floor, front, -11.87)
    run_end = landing_r+13.50
    m.profile(paving, [(landing_r, 0), (run_end, 0), (landing_r, floor)], front, -12.40)
    for z in (front+.085, -12.49):
        m.profile(sand, [(landing_r, floor), (run_end, 0), (run_end, .115),
                         (landing_r, floor+.115)], z-.075, z+.075)
        a = (landing_r, floor+.98, z)
        b = (run_end, .98, z)
        m.beam(brass, a, b, .067)
        for j in range(8):
            t = j/7
            x, y = landing_r+13.50*t, floor*(1-t)
            m.box(bronze, (x, y+.55, z), (.056, .86, .062))
    for x in (stair_l+.28, -6.58):
        m.beam(brass, (x, 1.00, front-.13), (x, 1.92, -11.71), .067)
        for j in (0, 2, 5):
            z = front+tread*j+.11
            top = 1.00+.92*(z-front+.13)/2.92
            m.beam(bronze, (x, .15*(j+1), z), (x, top, z), .062)

    def lobby_bay(a, b, top_a, top_b):
        pane(clear, a, b, floor+.08, floor+.08, 4.23, 4.23)
        pane(transom, a, b, 4.23, 4.23, top_a, top_b)
        for y, d, h in ((floor+.07, .19, .14), (4.23, .135, .075)):
            wall(bronze, a, b, y-h/2, y+h/2, d)
        m.beam(bronze, (a[0], top_a, a[1]), (b[0], top_b, b[1]), .17, .12)
        m.box(bronze, (a[0], (floor+top_a)/2, a[1]), (.079, top_a-floor, .16))

    def front_head(p):
        return roof(0, p[0], p[1]-street(p[0]), -.47)[1]

    left = [(-16.05, -10.45), (-10.45, -4.30)]
    right = [(3.54, 9.50), (9.50, 16.05)]
    for x0, x1 in left+right:
        pts = []
        for k in range(6):
            t = k/5
            x = x0+(x1-x0)*t
            pts.append((x, street(x)+3.48-1.42*sin(pi*t)))
        for a, b in zip(pts, pts[1:]):
            lobby_bay(a, b, front_head(a), front_head(b))
    door_z = -6.82
    for x in (-4.30, 3.54):
        a, b = (x, street(x)+3.48), (x, door_z)
        if x > 0:
            a, b = b, a
        lobby_bay(a, b, front_head(a), front_head(b))
    central = [(-4.30, door_z), (-1.59, door_z), (1.0, door_z), (3.54, door_z)]
    for a, b in zip(central, central[1:]):
        pane(transom, a, b, 3.52, 3.52, front_head(a), front_head(b))
        m.beam(bronze, (a[0], 3.50, door_z), (a[0], front_head(a), door_z), .13)
        wall(bronze, a, b, 3.42, 3.54, .23)
    for left_x, right_x in ((-1.59, .93), (.93, 3.54)):
        for j in range(2):
            x = left_x+(right_x-left_x)*j/2
            edge = x+(right_x-left_x)/2
            pane(clear, (x, door_z), (edge, door_z), floor+.09, floor+.09, 3.40, 3.40)
            block(bronze, x-.044, x+.044, floor, 3.43, door_z-.095, door_z+.085)
            block(bronze, x, edge, floor+.015, floor+.15, door_z-.06, door_z+.06)
            handle = edge-.14 if j == 0 else x+.14
            block(brass, handle-.026, handle+.026, 1.78, 2.43, door_z-.15, door_z-.095)
    block(bronze, 3.49, 3.59, floor, front_head((3.54, door_z)), door_z-.09, door_z+.09)
    for x0, x1 in ((-4.30, -4.03), (-1.89, -1.59)):
        block(cedar, x0, x1, floor, 3.43, door_z-.12, door_z+.23)
    block(rust, -4.04, -1.85, floor, 1.78, door_z-.11, door_z+.38)
    block(brass, -4.16, -1.75, 1.76, 1.85, door_z-.48, door_z+.43)
    pane(clear, (-4.025, door_z), (-1.895, door_z), 1.98, 1.98, 3.04, 3.04)
    block(bronze, -4.03, -1.87, 3.04, 3.45, door_z-.09, door_z+.31)
    m.sign("TICKETS", (-2.96, 3.25, door_z-.106), 1.74, .29, color="#ffdfaa")
    block(cedar, -4.27, -4.06, floor, 3.50, door_z+.20, -4.93)
    block(cedar, -4.27, -1.62, floor, 3.48, -5.08, -4.88)
    block(bronze, -3.68, -3.20, 1.86, 2.13, door_z+.24, door_z+.45)
    marquee = [(-4.80, -9.58), (3.71, -9.58), (4.15, -8.83), (3.74, -6.47), (-4.80, -6.47)]
    m.prism(spruce, marquee, 3.65, 3.81)
    m.prism(bronze, marquee, 3.81, 4.69)
    m.prism(hem, marquee, 4.69, 4.77)
    m.sign("COASTLIGHT", (-.53, 4.25, -9.595), 6.18, .72, color="#f4dca6")
    for x in (-4.42, 3.39):
        m.beam(bronze, (x, 4.70, -9.13), (x, front_head((x, door_z))-.18, door_z+.12), .065)
    block(light, -3.85, 2.98, 3.642, 3.655, -9.20, -9.10)

    # Solid laminated blades flare from compact bronze foot shoes. The tall
    # section throws a shadow across the glass at every other scallop.
    def blade(x, z, tx, tz, upper_x, upper_z, top, depth):
        nx, nz = tz, -tx
        def ring(cx, cz, y, w, d):
            return [(cx+u*tx+v*nx, y, cz+u*tz+v*nz)
                    for u, v in ((-w/2, d/2), (w/2, d/2), (w/2, -d/2), (-w/2, -d/2))]
        low = ring(x, z, floor+.19, .19, .39)
        hi = ring(upper_x, upper_z, top, .26, depth)
        m.quad(elm, *low)
        m.quad(cedar, *reversed(hi))
        for k, mat in enumerate((spruce, cedar, elm, cedar)):
            j = (k+1)%4
            m.quad(mat, low[k], hi[k], hi[j], low[j])
        shoe = [(p[0]+(p[0]-x)*.20, p[2]+(p[2]-z)*.20) for p in low]
        m.prism(bronze, shoe, floor, floor+.23)

    for x, lean in ((-15.58, -.35), (-10.45, -.63), (-5.25, -.36),
                    (4.45, .35), (9.50, .72), (15.20, .52)):
        px, pz = x+lean, street(x+lean)+.86
        blade(x, street(x)+2.16, 1, 0, px, pz, front_head((px, pz))+.02, .94)
    for x in (-12.23, -8.71, 6.20, 11.85):
        z = street(x)+4.78
        top = front_head((x, z))
        m.beam(bronze, (x, top, z), (x, 4.63, z), .026)
        m.cyl(brass, (x, 4.63, z), .28, .105, 20)
        m.cyl(light, (x, 4.56, z), .25, .048, 20)
    for x in (-12.33, 12.58):
        z = -10.80
        for sx in (x-1.07, x+1.07):
            block(bronze, sx-.095, sx+.095, floor, floor+.40, z-.22, z+.22)
        for j in range(3):
            block(spruce, x-1.40, x+1.40, floor+.37, floor+.49, z-.29+.20*j, z-.12+.20*j)

    # A faceted elm concert chamber stands clear inside the outer curtain wall.
    # Its east window looks directly onto a small recital platform and piano.
    chamber = [(-14.64, -.75), (-10.7, -2.54), (-5.25, -3.05),
               (-1.4, -3.42), (3.18, -2.04), (11.64, -2.04), (14.53, -.54)]
    for i, (a, b) in enumerate(zip(chamber, chamber[1:])):
        bottom = 5.02 if i == 4 else (3.45 if i == 2 else floor)
        wall(cedar, a, b, bottom, 6.81, .22)
        wall(spruce, a, b, 6.77, 6.93, .34)
        length = hypot(b[0]-a[0], b[1]-a[1])
        nx, nz = (b[1]-a[1])/length, -(b[0]-a[0])/length
        count = ceil(length/.53)
        for j in range(count):
            t = (j+.5)/count
            x, z = a[0]+t*(b[0]-a[0])+.125*nx, a[1]+t*(b[1]-a[1])+.125*nz
            m.beam(elm, (x, bottom+.035, z), (x, 6.78, z), .085, .15)
        if i == 2:
            wall(velvet, (a[0], a[1]+.28), (b[0], b[1]+.28), floor, 3.46, .11)
            for t in (0, .50, 1):
                x, z = a[0]+t*(b[0]-a[0]), a[1]+t*(b[1]-a[1])
                m.box(brass, (x, (floor+3.45)/2, z), (.08, 3.45-floor, .28))
        if i == 4:
            wall(cedar, a, b, floor, 1.23, .30)
            pane(clear, a, b, 1.23, 1.23, 5.02, 5.02)
            wall(brass, a, b, 1.22, 1.31, .34)
            for x in (a[0], b[0]):
                block(elm, x-.13, x+.13, floor, 5.05, a[1]-.17, a[1]+.23)
    stage_y = 1.27
    block(spruce, 3.15, 11.68, floor, stage_y, -1.94, 4.62)
    for j in range(9):
        a = (3.17+.94*j, 4.28 if j%2 == 0 else 4.01)
        b = (3.17+.94*(j+1), 4.01 if j%2 == 0 else 4.28)
        wall(spruce if j%3 != 1 else cedar, a, b, stage_y, 5.37, .16)
    for side in (3.22, 11.56):
        block(velvet, side-.12, side+.12, stage_y, 5.18, -1.84, 4.28)
    for j in range(6):
        x = 9.94+j*.24
        block(velvet, x, x+.18, stage_y, 5.28, 3.70+.08*(j%2), 4.22)
    for x in (5.10, 7.58, 9.91):
        m.beam(cedar, (x-.88, 4.73, 1.28), (x+.88, 4.97, 1.58), .86, .12)

    # A full-size grand, including its open lid, plate, front keyboard and lyre.
    px, pz = 7.43, .22
    case = [(-.80, -.60), (.79, -.60), (.79, -.11), (.70, .29), (.51, .51),
            (.33, .86), (.28, 1.27), (.10, 1.61), (-.18, 1.82),
            (-.52, 1.82), (-.73, 1.69), (-.80, 1.46)]
    footprint = [(px+x, pz+z) for x, z in case]
    m.prism(ebony, footprint, stage_y+.67, stage_y+1.00)
    inner = [(px-.08+(x+.08)*.93, pz+.51+(z-.51)*.94) for x, z in case]
    m.prism(brass, inner, stage_y+1.002, stage_y+1.020)
    for j in range(7):
        x = px-.59+.155*j
        m.beam(spruce, (x, stage_y+1.036, pz-.23), (x-.14, stage_y+1.036, pz+.45+.11*(6-j)), .022)

    def lid(x, z, lift=0):
        return px+x, stage_y+1.045+.64*(x+.80)+lift, pz+z

    for j, a in enumerate(case):
        b = case[(j+1)%len(case)]
        m.tri(spruce, lid(-.20, .29), lid(*a), lid(*b))
        m.tri(ebony, lid(-.20, .29, .048), lid(*b, .048), lid(*a, .048))
        m.quad(ebony, lid(*a), lid(*a, .048), lid(*b, .048), lid(*b))
    m.beam(ebony, (px+.28, stage_y+1.02, pz+.18), lid(.60, .04), .034)
    block(ebony, px-.80, px+.79, stage_y+.64, stage_y+.82, pz-.96, pz-.57)
    block(ivory, px-.72, px+.71, stage_y+.82, stage_y+.853, pz-.945, pz-.59)
    for j in range(7):
        for key in (0, 1, 3, 4, 5):
            x = px-.685+.199*j+.0276*key
            block(ebony, x-.0095, x+.0095, stage_y+.852, stage_y+.884, pz-.798, pz-.59)
    for x, z in ((-.64, -.43), (.63, -.43), (-.47, 1.52)):
        m.cyl(brass, (px+x, stage_y+.082, pz+z), .082, .16, 12)
        m.cyl(ebony, (px+x, stage_y+.40, pz+z), .057, .56, 12, top_radius=.085)
    for x in (px-.11, px+.11):
        block(brass, x-.021, x+.021, stage_y+.16, stage_y+.67, pz-.50, pz-.45)
    block(ebony, px-.18, px+.18, stage_y+.103, stage_y+.18, pz-.61, pz-.41)
    block(ebony, px-.46, px+.46, stage_y+.41, stage_y+.50, pz-1.55, pz-1.13)
    for x in (px-.36, px+.36):
        for z in (pz-1.46, pz-1.21):
            m.box(ebony, (x, stage_y+.21, z), (.046, .42, .046))

    # The public glass returns around the east corner. Backstage walls and
    # the higher strip windows take over behind the first roof break.
    rear_z = 12.32
    for side in (-1, 1):
        x = side*16.05
        for i, (s0, s1) in enumerate(((3.48, 9.08), (9.08, 17.28), (17.28, rear_z-street(x)))):
            count = ceil((s1-s0)/1.90)
            for k in range(count):
                a, b = s0+(s1-s0)*k/count, s0+(s1-s0)*(k+1)/count
                p, q = (x, street(x)+a), (x, street(x)+b)
                hp, hq = roof(i, x, a, -.48)[1], roof(i, x, b, -.48)[1]
                if side < 0:
                    p, q, hp, hq = q, p, hq, hp
                if i == 0:
                    lobby_bay(p, q, hp, hq)
                else:
                    wall(sand, p, q, floor, 4.48, .26)
                    pane(back_glass, p, q, 4.48, 4.48, hp, hq)
                    wall(bronze, p, q, 4.40, 4.54, .36)
                    m.beam(cedar, (x, 4.47, p[1]), (x, hp, p[1]), .18, .31)
            if i:
                for k in range(3):
                    s = s0+(s1-s0)*(k+.5)/3
                    z = street(x)+s
                    h = roof(i, x+side*.52, s-.53, -.48)[1]
                    blade(x+side*.18, z, 0, side, x+side*.53, z-.53, h, .83)
        # A pair of narrow dressing-room lights in the masonry flank.
        for s in (15.00, 19.42):
            z = street(x)+s
            m.box(bronze, (x+side*.16, 3.25, z), (.12, 1.09, 2.02))
            m.box(opal, (x+side*.23, 3.25, z), (.04, .86, 1.80))
            m.box(brass, (x+side*.259, 3.25, z), (.036, .92, .064))

    # The loading dock is cut into the rear wall, 0.46 m ahead of the roll-up
    # leaf. Its level dock, rubber buffers and separate stage door face inland.
    rear_cuts = sorted({-16.05, -8.3, -6.4, 1.92, 6.52, 6.60, 7.72, 9.08, 16.05, 5.45})
    for a, b in zip(rear_cuts, rear_cuts[1:]):
        in_truck = 1.92 <= a and b <= 6.52
        in_door = 7.72 <= a and b <= 9.08
        bottom = 5.37 if in_truck else (3.49 if in_door else floor)
        block(sand, a, b, bottom, 5.65, rear_z-.28, rear_z)
        hi_a = roof(2, a, rear_z-street(a), -.48)[1]
        hi_b = roof(2, b, rear_z-street(b), -.48)[1]
        pane(pewter, (b, rear_z-.12), (a, rear_z-.12), 5.65, 5.65, hi_b, hi_a)
        count = ceil((b-a)/1.18)
        for j in range(count):
            x = a+(b-a)*j/count
            hi = roof(2, x, rear_z-street(x), -.50)[1]
            m.beam(silver, (x, 5.65, rear_z-.09), (x, hi, rear_z-.09), .051)
    for x in (1.92, 6.52, 7.72, 9.08):
        h = 5.37 if x < 7 else 3.49
        block(bronze, x-.069, x+.069, floor, h, rear_z-.47, rear_z+.028)
    block(bronze, 1.92, 6.52, floor, 5.37, rear_z-.52, rear_z-.43)
    for j in range(20):
        y = floor+.10+j*.213
        block(pewter, 2.02, 6.42, y, y+.173, rear_z-.43, rear_z-.395)
    for x in (2.80, 4.22, 5.64):
        block(bronze, x-.43, x+.43, 2.82, 3.18, rear_z-.392, rear_z-.35)
        block(back_glass, x-.37, x+.37, 2.88, 3.12, rear_z-.347, rear_z-.33)
    block(rust, 7.74, 9.06, floor, 3.49, rear_z-.37, rear_z-.24)
    block(back_glass, 8.22, 8.58, 2.31, 2.98, rear_z-.235, rear_z-.20)
    block(brass, 8.66, 8.91, 1.90, 1.95, rear_z-.198, rear_z-.10)
    block(bronze, 1.45, 9.49, 5.53, 5.78, rear_z-.26, rear_z+1.03)
    block(bronze, 7.48, 9.29, 3.65, 4.10, rear_z-.06, rear_z+.08)
    m.sign("STAGE DOOR", (8.385, 3.875, rear_z+.092), 1.50, .27, yaw=180, color="#ffdda5")
    for x in (2.33, 6.15):
        block(ebony, x-.28, x+.28, .34, .80, 14.70, 14.89)
    for x in (-12.42, -7.68):
        block(bronze, x-1.35, x+1.35, 3.15, 4.48, rear_z-.03, rear_z+.09)
        for j in range(5):
            y = 3.24+.226*j
            block(pewter, x-1.24, x+1.24, y, y+.11, rear_z+.08, rear_z+.205)
