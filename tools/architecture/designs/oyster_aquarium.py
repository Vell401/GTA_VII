"""Pelagia municipal aquarium. A fluted shell shelters the street-side kelp tank."""
from math import ceil, cos, hypot, pi, sin, tau
from random import Random


TITLE = "Океанариум Pelagia"
CATEGORY = "Общественное здание"


def build(m):
    shell = m.mat("Sea mist shell enamel", "#a9c7bc", .43, .22)
    chine = m.mat("Shell rolled champagne ribs", "#e7d8b8", .39, .32)
    zinc = m.mat("Standing seam and ridge caps", "#648d86", .44, .40)
    cast = m.mat("Pelagia shell aggregate concrete", "#c5b99e", .85, finish="concrete")
    chalk = m.mat("Honed oyster limestone", "#e8d9ba", .75, finish="concrete")
    paving = m.mat("Sand washed terrace", "#d4c6a9", .81, finish="concrete")
    cedar = m.mat("Western red cedar lining", "#b57f50", .68, finish="wood")
    slat = m.mat("Cedar heartwood", "#99633d", .69, finish="wood")
    bronze = m.mat("Oxidized bronze frames", "#354c49", .43, .46)
    brass = m.mat("Hand rubbed silicon bronze", "#c39a61", .36, .51)
    navy = m.mat("Pelagia deep marine enamel", "#234b53", .48, .16)
    light = m.mat("Milk glass", "#ffe4ab", .38, emission=.46)
    high_glass = m.mat("Clerestory Pacific glass", "#678f96", .22, .29)
    sky_glass = m.mat("Upper sea glass", "#8baeb0", .23, .22)
    door_glass = m.mat("Lobby glazing", "#9ac0b9", .20, .09, alpha=.34)
    acrylic = m.mat("Clear cast aquarium acrylic", "#b4e8e4", .14, .04, alpha=.115)
    water = m.mat("Water under the skylights", "#77d1c8", .22, .08, emission=.19, alpha=.37)
    depths = [m.mat(name, color, .86, emission=.30) for name, color in (
        ("Deep Pacific", "#234958"), ("Reef blue", "#326674"), ("Shallow Pacific", "#4b8c91"))]
    sand = m.mat("Kelp forest shell sand", "#afad83", .89, emission=.14)
    rocks = [m.mat(name, color, .88, emission=.13) for name, color in (
        ("Wet basalt", "#415c59"), ("Serpentine reef", "#657667"), ("Lichen limestone", "#939477"))]
    frond = [m.mat(name, color, .68, emission=.27) for name, color in (
        ("Kelp forest olive", "#869447"), ("New kelp blades", "#abb054"), ("Deep kelp", "#556f43"))]
    ray_back = m.mat("Bat ray olive back", "#807d63", .65, emission=.20)
    pearl = m.mat("Silvery marine belly", "#d5d4b8", .49, .08, emission=.22)
    orange = m.mat("Garibaldi orange", "#ed8544", .60, emission=.30)
    silver = m.mat("Surfperch blue silver", "#9eb7af", .49, .10, emission=.23)
    eye = m.mat("Marine eye", "#243232", .23, .16)

    def wall(mat, a, b, low, high, thickness):
        y = (low + high) / 2
        m.beam(mat, (a[0], y, a[1]), (b[0], y, b[1]), thickness, high - low)

    def face(mat, a, b, lo_a, lo_b, hi_a, hi_b):
        m.quad(mat, (a[0], lo_a, a[1]), (a[0], hi_a, a[1]),
               (b[0], hi_b, b[1]), (b[0], lo_b, b[1]))

    # Eight flutes fan out from a narrow inland abutment. The ends of their
    # ridges actually project past the valleys at the seaward eave.
    def plan(u, t):
        return -1.25 + 1.75 * t + (6.8 + 6.8 * t) * u, 8.65 - (14.95 + 2.10 * (1 - u*u)) * t

    def roof(u, t, lift=0):
        x, z = plan(u, t)
        flute = .5 + .5 * cos(8 * pi * u)
        y = 4.85 + 1.30*t + (2.10 + 4.60*t + .75*sin(pi*t)) * (1 - u*u)
        y += (.13 + .69*t + .09*sin(pi*t)) * flute
        return x, y + lift, z - .56 * max(0., 8*t - 7)**2 * flute

    us = [n / 32 for n in range(-32, 33)]
    ts = [n / 8 for n in range(9)]
    for ta, tb in zip(ts, ts[1:]):
        for ua, ub in zip(us, us[1:]):
            uv = ((ua, ta), (ub, ta), (ub, tb), (ua, tb))
            top = [roof(u, t) for u, t in uv]
            soffit = [roof(u, t, -.32) for u, t in uv]
            for idx in ((0, 1, 2), (0, 2, 3)):
                m.tri(shell, *(top[i] for i in idx))
                m.tri(cedar, *(soffit[i] for i in reversed(idx)))
            for side, perimeter in enumerate((ta == 0, ub == 1, tb == 1, ua == -1)):
                if perimeter:
                    j = (side + 1) % 4
                    m.quad(chalk, top[side], soffit[side], soffit[j], top[j])
    for rib in range(-4, 5):
        u = rib / 4
        rows = []
        for t in ts:
            w = .0105 + .003*t
            rows.append((roof(max(-1., u-w), t, .012), roof(u, t, .12 + .12*t),
                         roof(min(1., u+w), t, .012)))
        for a, b in zip(rows, rows[1:]):
            for i in range(2):
                m.quad(chine, a[i], a[i+1], b[i+1], b[i])
        m.tri(chine, *reversed(rows[0]))
        m.tri(chine, *rows[-1])
    for valley in range(-4, 4):
        u = (valley + .5) / 4
        for ta, tb in zip(ts, ts[1:]):
            m.beam(zinc, roof(u, ta, .017), roof(u, tb, .017), .06, .044)

    # A narrow, lenticular ridge lantern has real glass cheeks, bronze jambs
    # and hemmed metal hips. Its lit ridge rises above the central flute.
    lantern = []
    for t, w, rise in ((.04, .23, .21), (.20, .60, .77), (.40, .80, 1.38),
                       (.61, .91, 1.78), (.74, .81, 1.61), (.87, .56, .87), (.98, .21, .19)):
        du = w / (6.8 + 6.8*t)
        left, right = roof(-du, t, .028), roof(du, t, .028)
        x, y, z = roof(0, t)
        lantern.append((left, (x-w*.82, y+.60*rise, left[2]), (x, y+rise, z),
                        (x+w*.82, y+.60*rise, right[2]), right))
    for a, b in zip(lantern, lantern[1:]):
        for i, mat in enumerate((sky_glass, zinc, zinc, sky_glass)):
            m.quad(mat, a[i], a[i+1], b[i+1], b[i])
        m.beam(chine, a[2], b[2], .095, .08)
    for row in lantern:
        for i in range(4):
            m.beam(bronze, row[i], row[i+1], .068)
    for row in (list(reversed(lantern[0])), lantern[-1]):
        for i in range(1, 4):
            m.tri(zinc, row[0], row[i], row[i+1])

    outer, front, rear = .9375, .875, .125
    front_u = [u for u in us if -outer <= u <= outer]
    outline = [plan(u, front) for u in front_u] + [plan(outer, rear), plan(-outer, rear)]
    m.prism(cast, outline, 0, .25)

    def east_sill(t):
        return min(5.86, 3.95 + 3.82*t)

    def clerestory(path, sill):
        stations = []
        for u, t in path:
            zroof = roof(u, t)[1] - .27
            bottom = min(sill, east_sill(t)) if u == outer else sill
            # The intermediate rail follows the unfluted arch of the hall.
            flute = .5 + .5*cos(8*pi*u)
            mid = bottom + .49*(zroof - (.13+.69*t+.09*sin(pi*t))*flute - bottom)
            stations.append((plan(u, t), bottom, max(mid, bottom+.19), zroof))
        for a, b in zip(stations, stations[1:]):
            face(high_glass, a[0], b[0], a[1], b[1], a[2], b[2])
            face(sky_glass, a[0], b[0], a[2], b[2], a[3], b[3])
        bays = stations[::4]
        for a, b in zip(bays, bays[1:]):
            for i in (1, 2):
                p, q = a[0], b[0]
                m.beam(bronze, (p[0], a[i], p[1]), (q[0], b[i], q[1]), .13, .073)
        for p, lo, _, hi in bays:
            m.box(bronze, (p[0], (hi+lo)/2, p[1]), (.096, hi-lo+.07, .13))

    clerestory([(u, front) for u in front_u], 5.86)
    clerestory([(u, rear) for u in reversed(front_u)], 3.58)
    side_t = [n / 32 for n in range(4, 29)]
    for u, path, sill in ((outer, reversed(side_t), 5.86), (-outer, side_t, 3.64)):
        clerestory([(u, t) for t in path], sill)
    back = [plan(u, rear) for u in reversed(front_u[::6])]
    for i, (a, b) in enumerate(zip(back, back[1:])):
        if i != 6:
            wall(cast, a, b, .24, 3.59, .31)
            continue
        wall(cast, a, b, 2.64, 3.59, .31)
        wall(navy, a, b, .24, 2.64, .11)
        x, z = (a[0]+b[0])/2, (a[1]+b[1])/2
        for jamb in (a, b):
            m.box(bronze,(jamb[0],1.45,jamb[1]),(.095,2.44,.32))
        m.box(high_glass,(x,2.05,z+.065),(.68,.57,.046))
        m.box(brass,(x,1.26,z+.115),(.97,.058,.081))
        m.box(paving,(x,.085,z+.46),(1.60,.17,.89))
    for u in (-.88, -.50, .5, .88):
        x, z = plan(u, rear)
        m.beam(chalk, (x, .20, z+.26), roof(u, rear, -.25), .32, .36)
    wall(cast, plan(-outer, rear), plan(-outer, front), .23, 3.65, .34)
    # The east lower wall stops where the return pane of the tank begins.
    for ta, tb in zip(side_t, side_t[1:]):
        if tb <= .50:
            a, b = plan(outer, ta), plan(outer, tb)
            face(cast, b, a, .22, .22, east_sill(tb)+.01, east_sill(ta)+.01)

    # Freestanding pressure walls, a curved acrylic front and an east return.
    # One can look through the corner into more than six metres of water.
    window = [plan(u, front) for u in (-.34375, -.03125, .28125, .59375, outer)]
    window += [plan(outer, t) for t in (.6875, .50)]
    west_back = (window[0][0]-.12, 1.31)
    footprint = window + [west_back]
    m.prism(cast, footprint, .24, 1.22)
    m.prism(sand, footprint, 1.221, 1.305)
    m.prism(cast, footprint, 5.61, 5.87)
    for a, b in zip(window, window[1:]):
        wall(chalk, a, b, 1.15, 1.38, .41)
        wall(bronze, a, b, 1.35, 1.43, .23)
        face(acrylic, a, b, 1.39, 1.39, 5.59, 5.59)
        wall(bronze, a, b, 5.52, 5.64, .25)
        wall(chalk, a, b, 5.63, 5.87, .43)
    for i, (x, z) in enumerate(window):
        w = .37 if i in (0, len(window)-1) else .087
        m.box(chalk if w > .3 else bronze, (x, 3.47, z), (w, 4.27, w))
    for a, b in ((window[-1], west_back), (west_back, window[0])):
        wall(cast, a, b, 1.23, 5.65, .38)
        length = hypot(b[0]-a[0], b[1]-a[1])
        nx, nz = -(b[1]-a[1])/length, (b[0]-a[0])/length
        # Undulations and shallow ledges continue the reef into the lining.
        n = ceil(length/.91)
        bays = []
        for j in range(n+1):
            t = j/n
            x, z = a[0]+t*(b[0]-a[0]), a[1]+t*(b[1]-a[1])
            phase = .79*x+.59*z
            bays.append([(x+nx*d, y, z+nz*d) for d,y in (
                (.42+.067*sin(phase),1.29), (.31+.055*cos(phase),2.65+.25*sin(phase)),
                (.25+.018*sin(phase),4.09+.13*cos(phase)), (.212,5.62))])
        for left, right in zip(bays, bays[1:]):
            for k, mat in enumerate(depths):
                m.tri(mat,right[k],right[k+1],left[k+1])
                m.tri(mat,right[k],left[k+1],left[k])
    center = (3.00, 5.45, -1.92)
    for a, b in zip(footprint, footprint[1:]+footprint[:1]):
        m.tri(water, center, (b[0], 5.45, b[1]), (a[0], 5.45, a[1]))

    rng = Random(80416)

    def boulder(x, z, width, depth, height):
        rings = [[], [], []]
        for i in range(7):
            angle = tau*(i + rng.uniform(-.14, .14))/7
            dx, dz = width*cos(angle), depth*sin(angle)
            for k, (radius, y) in enumerate(((.86, 1.275), (1., 1.30+height*.43),
                                             (.62, 1.30+height*.83))):
                r = radius*rng.uniform(.85, 1.09)
                rings[k].append((x+dx*r, y + (.055*rng.random() if k else 0), z+dz*r))
        for i in range(7):
            j = (i+1) % 7
            for k in range(2):
                a, b = rings[k], rings[k+1]
                m.tri(rocks[k], a[i], b[i], b[j])
                m.tri(rocks[k], a[i], b[j], a[j])
            m.tri(rocks[2], (x+.09*width, 1.30+height, z), rings[2][j], rings[2][i])

    for x, z, w, d, h in (
            (-2.62,-.09,1.10,.85,1.26), (-1.20,.04,1.17,.77,1.46), (.26,.05,1.15,.74,.92),
            (2.0,.06,1.32,.82,.67), (3.78,.10,.95,.73,.60), (5.30,-.20,1.28,.82,1.36),
            (6.70,-.06,1.20,.69,1.63), (8.25,-.60,1.04,.78,1.02), (9.05,-1.62,.65,.71,.67),
            (-2.88,-4.38,.68,.59,.56), (-2.11,-4.00,.76,.51,.38), (.05,-2.61,.91,.64,.76),
            (1.11,-2.15,.74,.52,.56), (5.15,-3.15,.89,.54,.42), (7.17,-3.91,.73,.59,.84),
            (8.05,-3.63,.67,.47,.54), (9.76,-3.14,.42,.49,.39)):
        boulder(x, z, w, d, h)

    def kelp(x, z, h, phase, count):
        for stem in range(count):
            a = phase + stem*2.15
            height = h*(1-.12*stem)
            dx, dz = .27+.34*cos(a), .21*sin(a)

            def stalk(t):
                bow = sin(pi*t)
                return (x + .12*stem*cos(a) + dx*t + .28*bow*cos(a+2*t),
                        1.30+height*t, z + .11*stem*sin(a) + dz*t + .23*bow*sin(a+2*t))

            for k in range(5):
                m.beam(frond[2], stalk(k/5), stalk((k+1)/5), .054-.004*k)
            for j in range(7):
                t = .25+.105*j
                bx, by, bz = stalk(t)
                angle = a + 2.49*j
                c, s = cos(angle), sin(angle)
                length = (.39+.28*sin(pi*t))*(.77+.20*height)*rng.uniform(.73,1.14)
                lift = .11+.16*(1-t)
                w = rng.uniform(.066,.113)
                tip = (bx+length*c, by+lift+(.10 if j % 3 else -.06), bz+length*s)
                # Folded blade with raised midrib, pitched face and a fine tip.
                mx, my, mz = bx+length*.47*c, by+lift+.13, bz+length*.47*s
                rim = ((bx, by, bz), (mx-.25*w*s, my+w, mz+.25*w*c),
                       tip, (mx+.36*w*s, my-w, mz-.36*w*c))
                top, bottom = (mx-.035*s,my,mz+.035*c), (mx+.018*s,my,mz-.018*c)
                mat = frond[(j+stem) % 3]
                for k, p in enumerate(rim):
                    q = rim[(k+1) % 4]
                    m.tri(mat, p, top, q)
                    m.tri(mat, q, bottom, p)
    for x, z, h, ph, n in (
            (-2.96,-1.26,3.74,.44,3), (-1.40,-.66,3.98,2.1,2), (.15,-1.00,3.56,1.4,2),
            (2.11,-.72,2.76,2.9,2), (5.36,-.91,3.87,.34,3), (6.95,-.89,3.96,2.0,2),
            (8.36,-1.37,3.30,1.6,3), (-2.48,-4.28,2.35,.61,2), (.21,-2.64,2.18,2.87,2),
            (5.01,-3.17,1.62,2.4,2), (7.56,-3.76,2.94,.52,3), (9.63,-2.98,2.03,1.74,2)):
        kelp(x, z, h, ph, n)

    # A banked bat ray is legible through either face of the acrylic corner.
    # The white underside and arched back share the perimeter of both wings.
    def ray(u, v, h):
        return (3.08+.78*u+.626*.79*v, 3.66+.614*v+h, -3.87-.626*u+.78*.79*v)

    fins = [(1.02,0),(.87,-.25),(.44,-.41),(.10,-.91),(-.17,-1.32),
            (-.45,-1.44),(-.38,-.88),(-.53,-.42),(-.66,-.20),(-.92,-.13),
            (-.84,0),(-.92,.13),(-.66,.20),(-.53,.42),(-.38,.88),
            (-.45,1.44),(-.17,1.32),(.10,.91),(.44,.41),(.87,.25)]
    perimeter = [ray(u, v, .12*abs(v)**2-.055*abs(v)) for u, v in fins]
    for i, p in enumerate(perimeter):
        q = perimeter[(i+1) % len(perimeter)]
        m.tri(ray_back, ray(.12, 0, .20), p, q)
        m.tri(pearl, ray(.12, 0, -.12), q, p)
    tail = [ray(-.73,0,.01), ray(-1.20,-.03,.04), ray(-1.64,-.15,.10), ray(-2.01,-.30,.16)]
    for i, (a, b) in enumerate(zip(tail, tail[1:])):
        m.beam(ray_back, a, b, .087-.027*i)
    for side in (-1, 1):
        m.cyl(eye, ray(.66, side*.14, .12), .037, .038, 8)

    def fish(x, y, z, length, angle, mat):
        c, s = cos(angle), sin(angle)

        def p(u, h, v):
            return x+length*(u*c-v*s), y+length*h, z+length*(u*s+v*c)

        rings = []
        for u, h, w in ((-.36,.062,.041),(-.17,.211,.105),(.12,.234,.126),(.34,.152,.093)):
            rings.append([p(u, h*cos(tau*i/8), w*sin(tau*i/8)) for i in range(8)])
        for i in range(8):
            j = (i+1) % 8
            skin = pearl if mat == silver and i in (3, 4) else mat
            for a, b in zip(rings, rings[1:]):
                m.quad(skin, a[i], a[j], b[j], b[i])
            m.tri(skin, p(.48,-.012,0), rings[-1][i], rings[-1][j])
            m.tri(mat, p(-.41,0,0), rings[0][j], rings[0][i])
        for uv in (((-.34,.038),(-.61,.22),(-.53,.014),(-.61,-.19),(-.34,-.03)),
                   ((-.25,.12),(-.18,.285),(.15,.239),(.21,.16))):
            u_mid = sum(k[0] for k in uv)/len(uv)
            h_mid = sum(k[1] for k in uv)/len(uv)
            for i, a in enumerate(uv):
                b = uv[(i+1) % len(uv)]
                m.tri(mat, p(*a,0), p(*b,0), p(u_mid,h_mid,.023))
                m.tri(mat, p(*b,0), p(*a,0), p(u_mid,h_mid,-.023))
        for side in (-1, 1):
            a, b = p(.278,.05,.106*side), p(.276,.05,.119*side)
            m.beam(eye, a, b, .065*length, .059*length)
    for x, y, z, length, angle in ((-.87,2.90,-4.15,.53,-.17), (-1.33,2.59,-3.93,.44,.28),
                                   (7.97,2.58,-3.80,.49,2.86), (6.84,3.05,-3.41,.46,3.37)):
        fish(x,y,z,length,angle,orange)
    for i in range(8):
        fish(7.86+(i%4)*.59+.14*(i//4), 4.25+sin(i*1.77)*.21+(i//4)*.34,
             -2.35+(i//4)*.53+.17*cos(i*2.1), .35+.051*(i%3), 2.91+.14*sin(i), silver)

    # The porch deck meets the upper landing edge to edge. Two gently rising
    # runs share a level viewing bay immediately in front of the exhibit.
    deck_y = 1.04
    deck = [(-16.46,-9.65),(-4.55,-9.65),(-4.55,-4.32),(-16.46,-4.32)]
    m.prism(cast, deck, 0, .90)
    m.prism(paving, deck, .90, deck_y)
    ramp = [(-4.55,-9.65,-6.00,1.04),(-3.20,-9.65,-6.17,1.04),
            (2.40,-9.35,-6.40,.64),(4.65,-9.20,-6.28,.64),
            (12.15,-7.53,-4.79,.105),(13.65,-7.18,-4.43,.018),(15.08,-7.04,-4.29,.018)]
    for a, b in zip(ramp, ramp[1:]):
        ax, af, ab, ay = a
        bx, bf, bb, by = b
        m.quad(paving, (ax,ay,af),(ax,ay,ab),(bx,by,bb),(bx,by,bf))
        face(cast, (ax,af),(bx,bf),0,0,ay,by)
        face(cast, (bx,bb),(ax,ab),0,0,by,ay)
        m.quad(cast, (ax,0,af),(bx,0,bf),(bx,0,bb),(ax,0,ab))
        for inset, edge_a, edge_b in ((.14,af,bf),(-.14,ab,bb)):
            if ax >= 13.65:
                continue
            n = ceil((bx-ax)/1.8)
            for j in range(n):
                t = j/n
                px, py, pz = ax+(bx-ax)*t, ay+(by-ay)*t, edge_a+(edge_b-edge_a)*t+inset
                m.box(bronze, (px,py+.49,pz),(.057,.98,.061))
            for h in (.60,.98):
                m.beam(brass if h > .9 else bronze, (ax,ay+h,edge_a+inset),(bx,by+h,edge_b+inset),.063)
    for z in (-7.18+.14,-4.43-.14):
        m.box(bronze, (13.65,.508,z),(.057,.98,.061))
    face(cast, (15.08,-7.04),(15.08,-4.29),0,0,.018,.018)
    for j in range(6):
        h = deck_y*(j+1)/6
        m.box(paving, (-10.82,h/2,-9.65-(5.5-j)*.34), (4.18,h,.34))
    for x in (-12.81,-8.83):
        m.beam(brass,(x,1.08,-11.63),(x,2.00,-9.82),.068)
        for y, z in ((.17,-11.54),(.87,-10.02)):
            m.box(bronze,(x,y+.475,z),(.064,.95,.064))

    # Ticket wickets and their cedar-lined, recessed vestibule.
    m.box(cast,(-10.505,.52,-2.845),(11.91,1.04,2.95))
    m.box(cedar,(-12.93,2.58,-1.62),(6.75,3.10,.23))
    m.box(cedar,(-16.23,2.57,-3.94),(.25,3.12,4.68))
    m.box(cedar,(-9.57,2.58,-3.90),(.21,3.10,4.62))
    for x, w in ((-15.93,.67),(-13.15,.52),(-10.47,1.82)):
        m.box(cedar,(x,2.55,-6.09),(w,3.07,.26))
    m.box(cedar,(-12.93,1.52,-6.09),(6.80,.96,.29))
    m.box(cedar,(-12.93,3.82,-6.09),(6.80,.48,.29))
    for x in (-14.51,-12.24):
        m.box(bronze,(x,2.02,-6.29),(2.28,.11,.45))
        face(door_glass,(x-1.04,-5.96),(x+1.04,-5.96),2.06,2.06,3.61,3.61)
        m.box(slat,(x,2.01,-5.61),(2.07,.10,.59))
        m.box(bronze,(x+.33,2.22,-5.55),(.39,.28,.14))
    for i in range(24):
        m.box(slat,(-16.10+i*.274,1.52,-6.259),(.065,.87,.070))
    for i in range(14):
        m.box(slat,(-16.38,2.56,-5.91+i*.305),(.073,2.96,.083))
    for x in (-9.52,-4.58):
        m.box(slat,(x,2.54,-5.48),(.22,3.02,1.36))
    for x0,x1 in ((-9.45,-8.28),(-8.28,-7.07),(-7.07,-5.86),(-5.86,-4.63)):
        face(door_glass,(x0,-4.81),(x1,-4.81),1.06,1.06,3.99,3.99)
        m.box(bronze,(x0,2.53,-4.82),(.083,2.96,.13))
    for y in (1.08,3.51,3.99):
        m.box(bronze,(-7.04,y,-4.82),(4.88,.085,.14))
    for x in (-7.25,-6.89):
        m.box(brass,(x,2.12,-4.93),(.048,.48,.083))
    end = plan(-.34375,front)
    wall(chalk,(-4.59,-5.99),end,1.04,5.86,.34)
    for ua, ub in zip(front_u, front_u[1:]):
        if ub <= -.34375:
            wall(cast,plan(ua,front),plan(ub,front),4.09,5.86,.34)
    canopy = [(-16.82,-8.72),(-5.03,-8.72),(-3.97,-7.68),(-3.97,-1.19),(-16.82,-1.19)]
    m.prism(cedar, canopy, 3.985,4.25)
    m.prism(zinc, canopy, 4.25,4.36)
    for i in range(10):
        m.box(slat,(-16.29+i*1.22,3.93,-6.88),(.103,.15,3.35))
    for x in (-16.06,-10.05,-4.90):
        m.box(slat,(x,2.52,-8.09),(.22,2.96,.28))
        m.box(bronze,(x,1.17,-8.09),(.26,.26,.33))
        m.beam(cedar,(x,3.44,-8.08),(x,3.99,-7.41),.15,.20)
    for x in (-14.45,-11.88,-7.10):
        m.cyl(light,(x,3.957,-7.20),.16,.045,12)
    m.box(navy,(-10.59,4.25,-8.74),(10.86,.86,.19))
    m.sign("PELAGIA",(-12.38,4.25,-8.849),4.09,.61)
    m.sign("AQUARIUM",(-7.95,4.24,-8.850),3.49,.37,color="#e1cf9f")
    # Cast shell mark beside the public name, formed by five fanned rays.
    for j in range(-2,3):
        m.beam(brass,(-15.27,4.02,-8.864),(-15.27+.172*j,4.51-.056*abs(j),-8.864),.044)
    m.box(navy,(-13.37,3.79,-6.251),(4.81,.32,.058))
    m.sign("TICKETS",(-13.36,3.79,-6.292),1.45,.22)
    m.box(navy,(-7.04,3.75,-4.873),(2.14,.35,.052))
    m.sign("ENTRANCE",(-7.04,3.75,-4.909),1.42,.20)

    # The interpretive panel sits on the level intermediate landing.
    m.box(bronze,(3.49,1.04,-6.91),(.13,.80,.14))
    m.box(navy,(3.49,1.46,-6.92),(1.72,.47,.09))
    m.sign("KELP FOREST",(3.49,1.50,-6.979),1.47,.15)
    m.box(brass,(3.49,1.33,-6.976),(1.32,.024,.036))

    # A lower filtration wing meets the shell behind the east return glass.
    plant = [(5.58,1.08),(12.37,1.08),(13.43,2.14),(13.43,7.54),
             (12.65,8.32),(5.58,8.32)]
    m.prism(cast,plant,0,.19)
    m.prism(zinc,plant,3.64,3.88)
    for i in (0,1,3,4,5):
        wall(cast,plant[i],plant[(i+1)%6],.18,3.65,.29)
    for za,zb in ((2.13,2.48),(4.91,5.22),(7.22,7.55)):
        wall(cast,(13.43,za),(13.43,zb),.18,3.64,.29)
    for za,zb,lo,hi in ((2.44,4.95,3.01,3.65),(5.18,7.26,.18,1.03),(5.18,7.26,2.95,3.65)):
        wall(cast,(13.43,za),(13.43,zb),lo,hi,.29)
    m.box(bronze,(13.19,1.59,3.70),(.13,2.83,2.49))
    for i in range(12):
        m.box(zinc,(13.28,.33+i*.226,3.70),(.10,.118,2.39))
    m.box(navy,(13.24,2.00,6.21),(.13,1.95,2.15))
    for i in range(8):
        m.box(bronze,(13.34,1.12+i*.24,6.21),(.16,.095,2.02))
    m.box(navy,(13.59,3.32,3.70),(.057,.41,2.24))
    m.sign("WET LAB",(13.631,3.32,3.70),1.71,.23,-90)
    for x, z in ((8.60,6.46),(10.10,6.46)):
        m.cyl(bronze,(x,4.05,z),.46,.36,20)
        m.cyl(zinc,(x,4.32,z),.41,.29,20,.50)
        m.cyl(chine,(x,4.51,z),.54,.09,20)
    for z in (2.24,5.15):
        m.cyl(bronze,(13.93,.43,z),.091,.86,12)
        m.cyl(brass,(13.93,.74,z),.095,.075,12)
