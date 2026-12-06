"""Coastal apartment crescent with two open, double-height garden rooms."""

from math import cos, hypot, pi, radians, sin, tau


TITLE = "Башня Caldera Commons"
CATEGORY = "Высотка"


def build(m):
    cast = m.mat("Caldera shell limestone concrete", "#e7dcc6", .74, finish="concrete")
    stone = m.mat("Sandblasted pier concrete", "#c5b49a", .80, finish="concrete")
    paving = m.mat("Honed warm gray aggregate", "#b8ab96", .81, finish="concrete")
    cedar = m.mat("Oiled red cedar soffits", "#ae7550", .59, finish="wood")
    ochre = m.mat("Burnished clay tile", "#b16e4b", .55)
    dark = m.mat("Deep umber reveals", "#423e38", .43, .32)
    bronze = m.mat("Brushed bronze", "#9d8160", .34, .58)
    glass = (m.mat("Blue gray residential glass", "#4b6871", .24, .33),
             m.mat("Bay green residential glass", "#63817e", .26, .30),
             m.mat("Smoked residential glass", "#415c65", .25, .31))
    linen = m.mat("Linen behind glass", "#a9a69a", .45, .15)
    guard = m.mat("Low iron balcony glass", "#afc8be", .20, .17, alpha=.36)
    clear = m.mat("Clear vestibule glass", "#b4cecb", .18, .11, alpha=.22)
    soil = m.mat("Planter mulch", "#504637", .98)
    bark = m.mat("Strawberry tree bark", "#83634b", .84)
    leaves = (m.mat("Coastal foliage in shade", "#526746", .90),
              m.mat("Coastal foliage", "#6c8150", .90),
              m.mat("Coastal foliage in sun", "#849560", .88))
    light = m.mat("Amber opal glass", "#ffe4b4", .36, emission=.63)

    # The courtyard opens slightly east of south. Each pair is a bent radial
    # section through the outer facade and the tapering court, in metres.
    turn = radians(16)
    ct, st = cos(turn), sin(turn)

    def at(p, y):
        x, z = p
        return (ct*x - st*z, y, st*x + ct*z)

    def mix(a, b, t):
        return (a[0] + (b[0]-a[0])*t, a[1] + (b[1]-a[1])*t)

    def block(mat, x, y, z, w, h, d, yaw=0):
        m.box(mat, at((x, z), y), (w, h, d), yaw - 16)

    def beam(mat, a, lo, b, hi, width, depth=None):
        m.beam(mat, at(a, lo), at(b, hi), width, depth)

    def prism(mat, points, lo, hi):
        m.prism(mat, [(ct*x - st*z, st*x + ct*z) for x, z in points], lo, hi)

    def face(mat, a, b, lo, hi, off=0):
        dx, dz = b[0]-a[0], b[1]-a[1]
        k = off / hypot(dx, dz)
        a = (a[0] + k*dz, a[1] - k*dx)
        b = (b[0] + k*dz, b[1] - k*dx)
        m.quad(mat, at(a, lo), at(a, hi), at(b, hi), at(b, lo))

    def miters(points):
        normals = []
        for i, a in enumerate(points):
            b = points[(i+1) % len(points)]
            dx, dz = b[0]-a[0], b[1]-a[1]
            length = hypot(dx, dz)
            normals.append((-dz/length, dx/length))
        axes = []
        for i, (x, z) in enumerate(normals):
            u, v = normals[i-1]
            den = 1 + x*u + z*v
            axes.append(((x+u)/den, (z+v)/den))
        return axes

    outer = [(25.6,-6.9), (26.2,.5), (25.2,6.6), (22.3,11.3), (17.8,14.4),
             (12.3,16.3), (5.8,17.4), (-.8,17.8), (-8.1,17.2), (-14.6,15.2),
             (-19.8,12.2), (-23.6,7.4), (-25.8,1.5), (-26.1,-4.8), (-25.2,-11.8)]
    inner = [(13.6,-7.8), (9.3,-1.7), (7.2,1.3), (5.1,4.2), (3.2,6.8),
             (1.7,8.0), (-.2,8.4), (-1.9,8.3), (-3.3,7.65), (-5.4,5.1),
             (-7.3,2.0), (-9.65,-1.8), (-11.8,-5.3), (-13.8,-9.6), (-16.0,-13.7)]
    last = len(outer) - 1
    bends = 8

    def round_end(a, b, reach):
        x, z = mix(a, b, .5)
        u, v = a[0]-x, a[1]-z
        return [(x + u*cos(pi*k/bends) - v*reach*sin(pi*k/bends),
                 z + v*cos(pi*k/bends) + u*reach*sin(pi*k/bends)) for k in range(1, bends)]

    ring = outer + round_end(outer[-1], inner[-1], 1.12) + inner[::-1] + round_end(inner[0], outer[0], .84)
    size = len(ring)
    inward = miters(ring)

    def court(j):
        return 2*last + bends - j

    def indices(first, final):
        west = list(range(last+1, court(last))) if final == last else []
        east = list(range(court(0)+1, size)) if first == 0 else []
        return list(range(first, final+1)) + west + list(range(court(final), court(first)+1)) + east

    def inset(i, distance):
        x, z = ring[i]
        u, v = inward[i]
        return (x + u*distance, z + v*distance)

    def cap_faces(first, final):
        for j in range(first, final):
            yield (j, j+1, court(j+1), court(j))
        if final == last:
            for i in range(last+1, court(last)):
                yield (last, i, i+1)
        if first == 0:
            for i in range(court(0)+1, size):
                yield (court(0), i, (i+1) % size)

    def slab(first, final, edge, underside, bottom, top, finish=paving):
        ids = indices(first, final)
        low = {i: at(underside[i], bottom(underside[i])) for i in ids}
        high = {i: at(edge[i], top(edge[i])) for i in ids}
        for i, j in zip(ids, ids[1:] + ids[:1]):
            m.quad(cast, low[i], high[i], high[j], low[j])
        for cell in cap_faces(first, final):
            draw = m.quad if len(cell) == 4 else m.tri
            draw(cedar, *(low[i] for i in cell))
            draw(finish, *(high[i] for i in reversed(cell)))

    def rim_dist(i, level):
        # Two adjacent homes share a slightly fuller cantilever at a rounded end.
        lobe = max(0.0, -ring[i][1] / 16.0)
        return -.30*lobe if (level // 2 + (ring[i][0] < 0)) % 2 else .16*lobe

    outer_setback = (2.18,2.22,1.66,1.42,.51,.51,.48,.48,.48,.52,1.43,1.68,1.76,1.94,1.98)
    inner_setback = (2.18,2.08,1.68,1.54,1.32,.76,.53,.53,.76,1.30,1.64,1.76,1.83,1.94,1.98)
    setbacks = list(outer_setback) + [1.98]*(bends-1) + list(reversed(inner_setback)) + [2.18]*(bends-1)
    wall = [inset(i, k) for i, k in enumerate(setbacks)]
    first_slab, pitch, floors = 6.60, 3.46, 22
    roof = first_slab + pitch*floors

    def balustrade(a, b, aa, bb, y, solid=False):
        # Sheet edges tuck into the floor shoe. The folded rail has a real top
        # face that remains visible when looking down from a higher apartment.
        if solid:
            face(stone, a, b, y, y+1.04)
            face(stone, bb, aa, y, y+1.04)
        else:
            face(guard, mix(a, b, .012), mix(a, b, .988), y+.04, y+1.04)
        face(bronze, a, b, y+.995, y+1.07, .008)
        m.quad(bronze, at(b, y+1.07), at(a, y+1.07), at(aa, y+1.07), at(bb, y+1.07))

    for level in range(floors+1):
        y = first_slab + pitch*level
        first = 3 if level == 7 else 0
        final = 11 if level == 15 else last
        edge = [inset(i, rim_dist(i, level)) for i in range(size)]
        underside = [inset(i, rim_dist(i, level) + .105) for i in range(size)]
        depth = .79 if level == 0 else .54 if level in (6, 8, 14, 16, floors) else .37
        slab(first, final, edge, underside, lambda p: y-depth, lambda p: y)
        ids = indices(first, final)
        active = []
        for i, j in zip(ids, ids[1:] + ids[:1]):
            continuous = j == (i+1) % size
            active.append(continuous and (level == floors or min(setbacks[i], setbacks[j]) > 1.24))
        for k, i in enumerate(ids):
            j = ids[(k+1) % len(ids)]
            if not active[k]:
                continue
            curb = rim_dist(i, level)+.20
            next_curb = rim_dist(j, level)+.20
            a, b = inset(i, curb), inset(j, next_curb)
            aa, bb = inset(i, curb+.105), inset(j, next_curb+.105)
            solid = (level == floors and i in range(4, 11)) or i in (2, 11, court(10), court(2))
            balustrade(a, b, aa, bb, y, solid)
            if not active[k-1]:
                face(guard, wall[i], a, y+.035, y+1.04)
            if not active[(k+1) % len(ids)]:
                face(guard, b, wall[j], y+.035, y+1.04)
        if level == floors:
            break
        # A complete nose is left open across two storeys. Only the inhabited
        # part receives the intervening slab, giving each tree full headroom.
        first = 3 if level in (6, 7) else 0
        final = 11 if level in (14, 15) else last
        ids = indices(first, final)
        head = y + pitch - (.54 if level+1 in (6, 8, 14, 16, floors) else .37)
        for i, j in zip(ids, ids[1:] + ids[:1]):
            a, b = wall[i], wall[j]
            width = hypot(b[0]-a[0], b[1]-a[1])
            cut = j != (i+1) % size
            core = i in (6, 7, court(8), court(7), court(6))
            face(ochre if core else dark, a, b, y, head)
            count = max(1, round(width / (2.35 if cut else 2.85)))
            for n in range(count):
                margin = .21 if core else .085
                left = n/count + margin/width
                right = (n+1)/count - margin/width
                if core:
                    right = left + (right-left)*.46
                side = n + i*2
                panel = cedar if not cut and not core and i in (3, 10, 25, 34) and n == 0 else glass[(side//3 + level//5) % 3]
                sill = .80 if core else .16 if cut or setbacks[i] > 1.48 else .51
                face(panel, mix(a,b,left), mix(a,b,right), y+sill, head-.12, .042)
                if not cut and not core and panel != cedar and (side+level*3) % 17 == 4:
                    face(linen, mix(a,b,left), mix(a,b,right), head-.73, head-.13, .065)
            if cut and level in (6, 14):
                face(bronze, a, b, y+2.42, y+2.52, .100)

    # The west roof sweeps up over a residents' common room. Both edges share
    # one inclined roof plane, so the high end still reads as a single visor.
    edge = [inset(i, .70) for i in range(size)]
    under = [inset(i, .79) for i in range(size)]

    def crown(p):
        return roof + 4.65 - .125*p[1] - .025*p[0]

    slab(8, last, edge, under, lambda p: crown(p)-.38, crown, stone)
    for j in (8, 10, 12, 14):
        for i in (j, court(j)):
            p = inset(i, 1.61)
            beam(bronze, p, roof, p, crown(p)-.32, .21, .29)
    for j in (9,10,11):
        a, b = inset(j, 2.48), inset(j+1, 2.48)
        m.quad(glass[2], at(a, roof+.02), at(a, crown(a)-.36),
               at(b, crown(b)-.36), at(b, roof+.02))
    # The east end carries a lighter trellis, with the wider shadows following
    # the fan of the structural bays.
    for j in range(4):
        a, b = inset(j, 1.45), inset(court(j), 1.45)
        for p in (a, b):
            if j in (0, 3):
                beam(bronze, p, roof, p, roof+3.26, .20, .23)
        beam(dark, a, roof+3.20, b, roof+3.20, .24, .35)
        if j == 3:
            break
        c, d = inset(j+1, 1.45), inset(court(j+1), 1.45)
        for p, q in ((a,c), (b,d)):
            beam(bronze, p, roof+3.25, q, roof+3.25, .17, .32)
        for k in (0, .25, .50, .75):
            beam(cedar, mix(a,c,k), roof+3.50, mix(b,d,k), roof+3.50, .29, .24)
    block(ochre, -.9, roof+1.92, 12.52, 7.30, 3.84, 3.65)
    block(cast, -.9, roof+3.94, 12.52, 7.56, .20, 3.91)
    for h in (.84, 1.37, 1.90, 2.43, 2.96):
        block(dark, -.9, roof+h, 10.655, 5.85, .24, .20)

    # Low polygonal clumps interlock around distinct branch tips. The planted
    # tubs sit behind the curved glass guards and leave a path to the common room.
    def tree(p, y, scale, phase):
        x, z = p
        fork = (x+.14*scale, z-.20*scale)
        beam(bark, p, y, fork, y+2.12*scale, .23*scale, .25*scale)
        for k in range(4):
            angle = phase + 1.63*k
            r = (.52 if k == 3 else 1.02)*scale
            cx, cz = fork[0]+r*cos(angle), fork[1]+r*sin(angle)
            cy = y + (3.22 + (.58 if k == 3 else .18*(k % 2)))*scale
            beam(bark, fork, y+1.92*scale, (cx,cz), cy-.39*scale, .12*scale, .13*scale)
            belts = []
            for layer, (radius, delta) in enumerate(((.70,-.61), (1.16,.0), (.76,.52))):
                row = []
                for n in range(7):
                    theta = tau*n/7 + phase + layer*.21
                    breadth = radius*scale*(1+.15*sin(n*2.7 + k*1.6))
                    row.append(at((cx+breadth*cos(theta), cz+.88*breadth*sin(theta)),
                                  cy + (delta+.11*sin(n*2+k))*scale))
                belts.append(row)
            bottom, top = at((cx,cz), cy-.77*scale), at((cx,cz), cy+.80*scale)
            for n in range(7):
                q = (n+1) % 7
                m.tri(leaves[0], bottom, belts[0][n], belts[0][q])
                m.tri(leaves[1+(k+n)%2], top, belts[2][q], belts[2][n])
                for layer in (0,1):
                    lo, hi = belts[layer], belts[layer+1]
                    m.quad(leaves[(layer + (n+k)%2)], lo[n], hi[n], hi[q], lo[q])

    def tree_tub(p, y, scale, phase):
        x, z = p
        outline = [(x+1.86*scale*cos(tau*i/10), z+1.44*scale*sin(tau*i/10)) for i in range(10)]
        prism(stone, outline, y, y+.60)
        inset_soil = [mix(p,q,.89) for q in outline]
        prism(soil, inset_soil, y+.60, y+.63)
        tree(p, y+.63, scale, phase)

    for level, locations, posts in (
        (6, ((19.0,-7.1,1.16,.32), (14.2,2.0,.95,1.71)), ((22.3,-5.1), (12.7,-2.7), (22.5,5.0))),
        (14, ((-21.0,-12.4,1.21,.84), (-19.4,-3.3,.96,2.61)), ((-22.8,-11.2),(-17.5,-8.4),(-23.3,-1.4))),
    ):
        base = first_slab + level*pitch
        for x,z,s,phase in locations:
            tree_tub((x,z), base, s, phase)
        for p in posts:
            beam(stone, p, base, p, base + 2*pitch-.54, .39, .50)
        for k in (-1, 1):
            x = 17.45 if level == 6 else -20.0
            z = -2.72 if level == 6 else -7.52
            block(dark, x+k, base+.22, z, .29,.44,.60)
            if k == 1:
                block(cedar, x, base+.49, z, 2.65,.14,.72)

    plaza = [(-24.6,-20.3), (-14.8,-20.7), (6.2,-16.3), (22.4,-14.5),
             (27.2,-9.4), (28.0,.2), (26.5,7.9), (21.5,13.7), (12.1,18.1),
             (-1.1,19.5), (-14.7,17.1), (-22.8,12.2), (-27.4,3.8),
             (-28.0,-7.7), (-27.3,-16.5)]
    floor = .16
    plaza_axes = miters(plaza)
    landing = [(p[0]+n[0]*.91, p[1]+n[1]*.91) for p,n in zip(plaza,plaza_axes)]
    prism(stone, plaza, 0, .023)
    for i, a in enumerate(plaza):
        prev = i-1
        m.quad(paving, at(a,.023), at(plaza[prev],.023), at(landing[prev],floor), at(landing[i],floor))
        m.tri(paving, at((0,0),floor), at(landing[i],floor), at(landing[prev],floor))
    for a,b in (((-5.0,-16.9), (-4.2,7.9)), ((4.1,-15.0), (1.9,7.7))):
        beam(bronze, a, floor+.005, b, floor+.005, .075, .016)

    # Flared capitals pick up the transfer deck. A small foot
    # and a continuous changing radius keep the colonnade open at eye height.
    def mushroom(p):
        rings = []
        for y, radius in ((floor,.73), (.47,.64), (3.76,.54), (4.38,.68), (5.04,1.19), (5.81,2.15)):
            rings.append([at((p[0]+radius*cos(tau*k/16), p[1]+radius*sin(tau*k/16)), y) for k in range(16)])
        for lo, hi in zip(rings, rings[1:]):
            for k in range(16):
                q = (k+1) % 16
                m.quad(stone, lo[k], hi[k], hi[q], lo[q])

    for p in ((19.6,-8.9), (23.0,1.9), (12.4,.4), (16.9,10.6),
              (-20.65,-14.2), (-23.45,-4.5), (-14.5,-5.3), (-17.9,9.0)):
        mushroom(p)

    # The lift vestibule opens at the deep end of the V. Its two bronze door
    # pairs are set back from the portico, with a call station between them.
    block(stone, -1.05, 2.985, 14.15, 11.05, 5.65, 3.45)
    for x in (-5.86, 3.76):
        block(cast, x, 2.985, 10.35, 1.24, 5.65, 5.12)
        for z in (8.39, 9.02, 9.65):
            block(cedar, x+(.64 if x<0 else -.64), 1.75, z, .062, 3.17, .31)
    block(cedar,-1.05, 4.62, 9.77, 9.50,2.40,3.96)
    block(dark,-1.05,3.32,7.80,11.02,.37,2.35)
    block(cedar,-1.05,3.095,7.79,10.71,.085,2.19)
    m.sign("CALDERA COMMONS", at((-1.05,6.607),3.327), 7.30,.30,-16, "#fff0cd")
    for x in (-3.11, 1.01):
        block(dark,x,1.45,12.345,2.15,2.58,.20)
        for d in (-.43,.43):
            block(bronze,x+d,1.36,12.221,.828,2.39,.09)
        block(light,x,2.94,12.331,.44,.13,.19)
    block(dark,-1.05,1.24,12.324,.25,.60,.21)
    block(light,-1.05,1.31,12.208,.09,.09,.045)

    def home_entry(x, z, yaw, name):
        angle = radians(yaw)
        c, s = cos(angle), sin(angle)

        def place(u, v):
            return (x+c*u+s*v, z-s*u+c*v)

        def box(mat, u, y, v, w, h, d):
            px, pz = place(u, v)
            block(mat, px, y, pz, w, h, d, yaw)

        box(stone,0,2.985,4.27,6.15,5.65,1.42)
        box(cedar,0,1.48,3.493,5.51,2.64,.15)
        for u in (-2.85, 2.85):
            box(cast,u,1.84,1.65,.51,3.36,4.54)
        box(cast,0,3.47,1.14,6.45,.42,4.24)
        box(cedar,0,3.22,1.15,6.18,.075,4.10)
        box(dark,0,3.47,-1.014,5.78,.37,.11)
        m.sign(name, at(place(0,-1.082),3.474), 3.55,.235, yaw-16, "#fff0cf")
        for u in (-1.89, -.54, .54, 1.89):
            w = 1.31 if abs(u)>1 else 1.015
            box(clear,u,1.41,.63,w,2.46,.045)
        for u in (-2.58,-1.16,0,1.16,2.58):
            box(bronze,u,1.42,.574,.092,2.51,.12)
        box(dark,0,2.708,.60,5.26,.12,.19)
        box(clear,0,2.97,.62,5.15,.42,.048)
        for u in (-.15,.15):
            box(bronze,u,1.24,.484,.045,.68,.090)
        for u in (-1.70, 1.70):
            box(light,u,3.163,-.14,.20,.034,.80)
            box(ochre,u,1.16,3.382,1.40,1.16,.13)
            for h in (.89,1.17,1.45):
                box(dark,u,h,3.304,1.18,.038,.045)

    home_entry(19.25, -.90, 23, "EAST HOMES")
    home_entry(-19.1, -.80, -13, "WEST HOMES")
    tree_tub((-8.40,-8.55), floor, 1.03, .44)
    for x,z,yaw in ((-8.38,-10.65,0), (8.75,-4.5,47)):
        angle = radians(yaw)
        for d in (-1.20,1.20):
            block(stone,x+d*cos(angle),floor+.21,z-d*sin(angle),.40,.42,.68,yaw)
        block(cedar,x,floor+.49,z,3.19,.16,.76,yaw)
