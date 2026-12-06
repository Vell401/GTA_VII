"""Valley Sound, a working backlot built around a bowstring soundstage."""

from math import ceil, cos, hypot, pi, radians, sin, tau


TITLE = "Киностудия Valley Sound"
CATEGORY = "Общественное здание"


def build(m):
    clay = m.mat("Fired sienna architectural clay", "#c57b58", .77, finish="plaster")
    burnt = m.mat("Burnt umber tile", "#964f3f", .54)
    buff = m.mat("Buff glazed terracotta", "#ecd3a0", .42)
    teal = m.mat("Bottle green architectural enamel", "#315c58", .37, metal=.24)
    glass = m.mat("Sea smoke office glazing", "#567e81", .20, metal=.38)
    transom = m.mat("Reeded celadon glass", "#91a99d", .36, metal=.16)
    door_glass = m.mat("Clear bronze lobby door", "#a7c2b9", .15, alpha=.25)
    brass = m.mat("Dull bronze trim", "#bd945c", .40, metal=.62)
    base = m.mat("Board formed foundation", "#94958c", .88, finish="concrete")
    slab = m.mat("Worn backlot concrete", "#b4ac97", .89, finish="concrete")
    stage = m.mat("Eucalyptus stage cladding", "#75918a", .71, metal=.19)
    rib = m.mat("Folded sage joint cover", "#8fa398", .59, metal=.29)
    zinc = m.mat("Weathered roof zinc", "#647a78", .68, metal=.36)
    iron = m.mat("Graphite ironwork", "#354948", .55, metal=.55)
    steel = m.mat("Galvanized crew walk", "#87928b", .55, metal=.53)
    shutter = m.mat("Petrol acoustic door skin", "#456669", .55, metal=.32)
    dark = m.mat("Sound blanket charcoal", "#292f34", .95)
    boards = m.mat("Graphite stage floor", "#45443f", .83, finish="wood")
    wood = m.mat("Scenic shop pine", "#b59268", .79, finish="wood")
    cream = m.mat("Old tank ivory", "#e4c69c", .64, metal=.25)
    rust = m.mat("Red lead tank steel", "#8f5a46", .64, metal=.37)
    sky = m.mat("Dusk drop apricot", "#df9f80", .91)
    mauve = m.mat("Dusk drop distant ridge", "#aa7980", .91)
    hill = m.mat("Dusk drop blue hills", "#557678", .93)
    lamp = m.mat("Warm opal lens", "#ffe2a7", .32, emission=.48)
    red = m.mat("Stage warning lens", "#e96344", .30, emission=.49)

    def box(mat, x0, x1, y0, y1, z0, z1):
        m.box(mat, ((x0+x1)/2, (y0+y1)/2, (z0+z1)/2), (x1-x0, y1-y0, z1-z0))

    # Each facade uses horizontal distance and depth measured out from its face.
    def point(face, u, y, depth):
        x, z, yaw = face
        a = radians(yaw)
        return x + u*cos(a) - depth*sin(a), y, z - u*sin(a) - depth*cos(a)

    def panel(mat, face, u0, u1, y0, y1, d0, d1):
        m.box(mat, point(face, (u0+u1)/2, (y0+y1)/2, (d0+d1)/2),
              (u1-u0, y1-y0, d1-d0), face[2])

    def wall(mat, face, u0, u1, y0, y1, d0, d1, holes):
        levels = sorted({y0, y1, *(y for _, _, a, b in holes for y in (a, b) if y0 < y < y1)})
        for bottom, top in zip(levels, levels[1:]):
            mid = (bottom+top)/2
            cuts = sorted((a, b) for a, b, low, high in holes if low < mid < high)
            left = u0
            for a, b in cuts:
                if left < a:
                    panel(mat, face, left, a, bottom, top, d0, d1)
                left = b
            if left < u1:
                panel(mat, face, left, u1, bottom, top, d0, d1)

    def personnel(face, u, bottom):
        panel(iron, face, u-.66, u+.66, bottom, bottom+2.36, -.31, -.23)
        panel(shutter, face, u-.60, u+.60, bottom+.025, bottom+2.29, -.23, -.15)
        panel(dark, face, u-.19, u+.19, bottom+1.39, bottom+1.87, -.15, -.11)
        panel(transom, face, u-.143, u+.143, bottom+1.44, bottom+1.82, -.11, -.09)
        panel(steel, face, u+.33, u+.49, bottom+.97, bottom+1.04, -.15, -.042)
        panel(steel, face, u-.70, u+.70, bottom-.025, bottom+.035, -.35, .15)

    def window(face, opening, divisions=3):
        a, b, low, head = opening
        panel(iron, face, a, b, low, head, -.31, -.245)
        panel(glass, face, a+.06, b-.06, low+.08, head-.40, -.245, -.22)
        panel(transom, face, a+.06, b-.06, head-.37, head-.07, -.242, -.208)
        for i in range(divisions+1):
            u = a+.045+(b-a-.09)*i/divisions
            panel(teal, face, u-.036, u+.036, low+.035, head-.02, -.24, -.135)
        panel(teal, face, a+.02, b-.02, head-.435, head-.367, -.235, -.105)
        panel(buff, face, a-.12, b+.12, low-.12, low+.016, -.33, .115)
        panel(burnt, face, a-.07, b+.07, head, head+.105, -.07, .065)

    def rail(a, b, height=1.0, spacing=1.45):
        n = max(1, ceil(hypot(a[0]-b[0], a[2]-b[2])/spacing))
        for i in range(n+1):
            x, y, z = (p+(q-p)*i/n for p, q in zip(a, b))
            m.box(iron, (x, y+height*.49, z), (.065, height, .065))
        for h in (.48*height, height):
            m.beam(steel, (a[0], a[1]+h, a[2]), (b[0], b[1]+h, b[2]), .068)

    # The stage has a genuine hollow volume. Its deep loading portal is the sole source of daylight.
    west, east, front, back = -6.30, 17.60, -8.30, 15.20
    deck, eave = .18, 12.24
    front_face, east_face = (0, front, 0), (east, 0, -90)
    west_face, rear_face = (west, 0, 90), (0, back, 180)
    portal = (-.40, 10.60, deck, 7.72)
    walk_y = 4.16
    side_door = (.16, 1.48, walk_y, walk_y+2.36)
    west_door, rear_door = (1.66, 2.98, deck, deck+2.36), (-10.75, -9.43, deck, deck+2.36)
    faces = ((front_face, west, east, [portal]), (east_face, front, back, [side_door]),
             (west_face, -back, -front, [west_door]), (rear_face, -east, -west, [rear_door]))
    box(base, west, east, 0, deck-.03, front, back)
    box(boards, west+.03, east-.03, deck-.035, deck, front+.015, back-.02)
    for face, start, end, holes in faces:
        wall(stage, face, start, end, deck, eave, -.42, 0, holes)
        wall(dark, face, start+.012, end-.012, deck, eave-.02, -.47, -.42, holes)
        wall(base, face, start, end, deck, 1.83, -.025, .060, holes)
        wall(rib, face, start, end, 1.83, 1.92, -.015, .096, holes)
        panel(zinc, face, start-.035, end+.035, eave-.21, eave+.045, -.25, .115)
    for face, door in ((east_face, side_door), (west_face, west_door), (rear_face, rear_door)):
        personnel(face, (door[0]+door[1])/2, door[2])
    for face, start, end in ((east_face, front, back), (west_face, -back, -front),
                             (rear_face, -east, -west)):
        for i in range(8):
            u = start+.23+(end-start-.46)*i/7
            if face == west_face and west_door[0]-.10 < u < west_door[1]+.10:
                continue
            if face == rear_face and rear_door[0]-.10 < u < rear_door[1]+.10:
                continue
            if face == east_face and side_door[0]-.10 < u < side_door[1]+.10:
                continue
            panel(rib, face, u-.08, u+.08, 1.91, eave-.20, -.01, .095)
        panel(zinc, face, start+.12, end-.12, 8.53, 8.60, .012, .073)
    for side in (-5.85, -.71, 10.93, 17.21):
        panel(rib, front_face, side-.12, side+.12, deck, eave-.20, .009, .15)

    # The roofing follows the camber of the timber bowstrings, with a folded rim at both ends.
    center, span = (west+east)/2, (east-west)/2+.20
    def crown(x):
        return eave+.09+2.60*(1-((x-center)/span)**2)

    xs = [center-span+2*span*i/14 for i in range(15)]
    def arch_strip(mat, za, zb, low, high):
        m.profile(mat, [(x, crown(x)+high) for x in xs] +
                  [(x, crown(x)+low) for x in reversed(xs)], za, zb)

    for z in (front, back-.30):
        m.profile(stage, [(xs[0], eave-.02), (xs[-1], eave-.02)] +
                  [(x, crown(x)+.10) for x in reversed(xs)], z, z+.30)
    arch_strip(zinc, front-.28, back+.28, .04, .23)
    for i in range(8):
        z = front-.29+(back-front+.48)*i/7
        arch_strip(rib, z, z+.10, .215, .307)
    for z in (front-.35, back+.29):
        arch_strip(steel, z, z+.065, -.03, .34)

    for truss_z in (-5.63, .22, 6.12, 12.0):
        box(iron, west+.44, east-.44, 10.77, 11.02, truss_z-.11, truss_z+.11)
        nodes = [west+.48+(east-west-.96)*i/8 for i in range(9)]
        for i, (a, b) in enumerate(zip(nodes, nodes[1:])):
            m.beam(wood, (a, crown(a)-.27, truss_z), (b, crown(b)-.27, truss_z), .18, .25)
            low, high = (a, b) if i < 4 else (b, a)
            m.beam(iron, (low, 10.91, truss_z), (high, crown(high)-.34, truss_z), .095)
        for x in nodes[1:-1:2]:
            m.beam(iron, (x, 10.98, truss_z), (x, crown(x)-.29, truss_z), .085)

    for z in (2.12, 9.10):
        box(iron, 4.03, 7.50, 14.77, 15.18, z-1.73, z+1.73)
        box(zinc, 4.12, 7.41, 15.16, 15.91, z-1.52, z+1.52)
        for x in (4.11, 7.42):
            m.box(dark, (x, 15.55, z), (.07, .45, 2.60))
            for y in (15.39, 15.55, 15.71):
                m.box(steel, (x+(.043 if x > center else -.043), y, z), (.095, .052, 2.66))
        box(rib, 3.98, 7.55, 15.88, 16.08, z-1.65, z+1.65)

    # Both insulated leaves hang on a continuous rail. They can park fully clear of the set door.
    for x in (-.41, 10.61):
        m.box(iron, (x, 4.00, front+.21), (.25, 7.64, .79))
    panel(iron, front_face, -.54, 10.74, 7.63, 7.90, -.61, .35)
    panel(steel, front_face, -6.21, 16.57, 8.09, 8.22, .37, .68)
    panel(iron, front_face, -6.18, 16.55, 8.20, 8.37, .48, .57)
    panel(zinc, front_face, -6.28, 16.68, 8.37, 8.49, -.02, .87)
    for x in (-5.92, -2.53, .84, 4.21, 7.59, 10.96, 14.34, 16.22):
        m.beam(iron, (x, 8.05, front-.015), (x, 8.36, front-.69), .10)
    for a, b in ((-3.72, 1.99), (8.64, 14.35)):
        panel(iron, front_face, a, b, deck+.026, 7.81, .21, .53)
        panel(shutter, front_face, a+.09, b-.09, deck+.14, 7.71, .52, .586)
        for u in (a+.16, (a+b)/2, b-.16):
            panel(zinc, front_face, u-.063, u+.063, deck+.14, 7.68, .58, .678)
        for y in (1.02, 4.22, 7.55):
            panel(rib, front_face, a+.09, b-.09, y, y+.075, .58, .636)
        for u in (a+.76, b-.76):
            panel(iron, front_face, u-.12, u+.12, 7.75, 8.23, .42, .61)
            panel(steel, front_face, u-.25, u+.25, 8.02, 8.14, .44, .68)
    for x in (1.66, 8.96):
        for y in (1.23, 1.76):
            panel(brass, front_face, x-.036, x+.036, y-.035, y+.035, .56, .81)
        panel(brass, front_face, x-.032, x+.032, 1.22, 1.78, .78, .845)
    panel(iron, front_face, 11.80, 13.05, deck+.15, 2.70, .585, .68)
    panel(shutter, front_face, 11.86, 12.99, deck+.20, 2.64, .68, .705)
    panel(brass, front_face, 12.70, 12.89, 1.21, 1.27, .705, .78)
    panel(buff, front_face, 12.13, 12.72, 1.78, 2.05, .70, .726)
    m.sign("CREW", point(front_face, 12.425, 1.915, .736), .50, .175, color="#355754")
    # A shallow apron brings trucks and wheeled flats up to the timber floor.
    xa, xb, za, zb = -.91, 11.11, front-2.70, front-1.13
    apron_top = deck-.015
    box(slab, xa, xb, .005, apron_top, zb, front+.10)
    m.quad(slab, (xa, .013, za), (xa, apron_top, zb), (xb, apron_top, zb), (xb, .013, za))
    m.quad(slab, (xa, .005, za), (xb, .005, za), (xb, .005, zb), (xa, .005, zb))
    m.quad(slab, (xa, .005, za), (xa, .013, za), (xb, .013, za), (xb, .005, za))
    for x, left in ((xa, True), (xb, False)):
        edge = [(x, .005, za), (x, .005, zb), (x, apron_top, zb), (x, .013, za)]
        m.quad(slab, *(edge if left else edge[::-1]))
    for x in (-2.23, 12.26):
        m.cyl(iron, (x, .11, front-1.53), .23, .22, 14)
        m.cyl(brass, (x, .61, front-1.53), .13, 1.02, 14)
        m.cyl(buff, (x, .99, front-1.53), .135, .12, 14)
    for x in (-5.55, 15.49):
        panel(iron, front_face, x-.23, x+.23, 3.62, 4.25, .02, .33)
        panel(red, front_face, x-.14, x+.14, 3.70, 4.15, .326, .467)
        panel(zinc, front_face, x-.30, x+.30, 4.19, 4.28, .14, .52)

    panel(teal, front_face, -.97, 11.16, 9.39, 11.83, .052, .155)
    for y in (9.42, 11.73):
        panel(buff, front_face, -.89, 11.08, y, y+.075, .15, .18)
    panel(buff, front_face, 6.85, 7.01, 9.66, 11.55, .15, .184)
    m.sign("27", point(front_face, 8.96, 10.62, .193), 3.25, 1.85)
    m.sign("SOUND STAGE", point(front_face, 2.96, 10.61, .19), 7.16, 1.20)
    # The painted stage number belongs to the architecture and is visible from the service lane.
    panel(teal, east_face, 1.97, 6.10, 8.68, 11.61, .06, .147)
    m.sign("27", point(east_face, 4.035, 10.15, .163), 3.65, 2.62, -90)

    # Low trim battens carry operational stage lamps. The working set has a painted drop,
    # a free-standing plaster arch, visible timber jacks, and a camera on a low spreader.
    batten_z = -6.26
    m.beam(steel, (-2.34, 6.55, batten_z), (9.87, 6.55, batten_z), .14)
    for x in (-1.71, 4.13, 9.36):
        m.beam(iron, (x, 6.58, batten_z), (x, 10.88, -5.63), .055)
    for x in (-.24, 3.23, 6.45, 8.04):
        m.box(iron, (x, 6.31, batten_z), (.52, .10, .11))
        m.box(steel, (x, 6.43, batten_z), (.065, .29, .08))
        for dx in (-.25, .25):
            m.box(iron, (x+dx, 6.12, batten_z), (.066, .40, .12))
        m.cyl(iron, (x, 5.99, batten_z), .24, .45, 14, .23)
        m.cyl(zinc, (x, 5.79, batten_z), .30, .11, 14, .24)
        m.cyl(lamp, (x, 5.728, batten_z), .205, .037, 14)
        m.beam(dark, (x-.24, 5.79, batten_z+.05), (x-.33, 5.57, batten_z+.05), .32, .035)
    sx0, sx1, sz = -.53, 7.47, -2.42
    box(wood, sx0-.08, sx1+.08, .20, 4.95, sz, sz+.13)
    box(sky, sx0, sx1, .31, 4.86, sz-.023, sz+.005)
    sun_x, sun_y = 4.63, 3.57
    m.profile(buff, [(sun_x+.77*cos(tau*i/28), sun_y+.77*sin(tau*i/28)) for i in range(28)],
              sz-.050, sz-.025)
    for mat, offset, tops in ((mauve, .064, [2.26, 2.80, 3.29, 2.68, 3.08, 2.70, 2.21, 2.47, 2.69]),
                               (hill, .083, [1.40, 1.62, 1.43, 2.02, 2.39, 2.04, 1.48, 1.77, 1.64])):
        line = [(sx0+i, h) for i, h in enumerate(tops)]
        m.profile(mat, [(sx0, .315), (sx1, .315)] + list(reversed(line)), sz-offset, sz-offset+.012)
    for x in (sx0+.18, 3.47, sx1-.18):
        box(wood, x-.07, x+.07, .19, 4.97, sz+.12, sz+.24)
        m.beam(wood, (x, 3.51, sz+.20), (x, .32, sz+1.85), .13)
        m.box(wood, (x, .27, sz+.99), (.20, .15, 1.95))
    arch_x, arch_z, r, spring = .08, -3.87, .83, 1.96
    arch = [(arch_x-1.73, deck+.02), (arch_x-r, deck+.02), (arch_x-r, spring)]
    arch += [(arch_x+r*cos(pi-pi*i/14), spring+r*sin(pi-pi*i/14)) for i in range(1, 15)]
    arch += [(arch_x+r, deck+.02), (arch_x+1.68, deck+.02), (arch_x+1.68, 3.24),
             (arch_x+1.30, 3.24), (arch_x+1.30, 3.55), (arch_x+.76, 3.55), (arch_x+.76, 3.82),
             (arch_x-.76, 3.82), (arch_x-.76, 3.55), (arch_x-1.73, 3.55)]
    m.profile(buff, arch, arch_z, arch_z+.15)
    for x in (arch_x-1.41, arch_x+1.40):
        box(wood, x-.06, x+.06, deck+.01, 3.18, arch_z+.145, arch_z+.27)
        m.beam(wood, (x, 2.84, arch_z+.21), (x, .24, arch_z+1.12), .13)
    camera_x, camera_z = 7.18, -5.00
    for angle in (.25, 2.38, 4.48):
        foot = (camera_x+.55*cos(angle), deck+.07, camera_z+.55*sin(angle))
        m.beam(steel, foot, (camera_x, 1.48, camera_z), .083)
    m.box(iron, (camera_x, 1.68, camera_z), (.36, .44, .59))
    m.box(zinc, (camera_x+.22, 1.75, camera_z-.04), (.13, .22, .31))
    m.box(dark, (camera_x, 1.69, camera_z+.38), (.24, .23, .26))
    m.box(iron, (camera_x, 1.70, camera_z+.56), (.37, .32, .15))
    m.beam(iron, (camera_x+.10, 1.48, camera_z), (camera_x+.26, 1.19, camera_z-.55), .043)

    # Service stairs reach the high stage entry and the baffled air plant on a single level.
    inside, outside, start_z, end_z = east+.10, east+1.82, -2.10, 8.62
    box(iron, east-.025, outside+.04, walk_y-.21, walk_y-.045, start_z, end_z)
    box(steel, east-.025, outside+.04, walk_y-.05, walk_y, start_z, end_z)
    rail((outside, walk_y, start_z), (outside, walk_y, end_z-.04))
    for z in (-1.83, 1.02, 4.17, 7.28):
        m.beam(iron, (east+.055, walk_y-1.32, z), (outside-.03, walk_y-.18, z), .14)
    treads, run, stair_floor = 23, 6.30, .08
    rise = (walk_y-stair_floor)/treads
    foot_z = start_z-run
    box(base, inside-.19, outside+.19, .005, stair_floor, foot_z-.57, foot_z+.53)
    for i in range(treads):
        y = stair_floor+(i+1)*rise
        z = foot_z+i*run/treads
        box(steel, inside+.035, outside-.035, y-.075, y, z-.035, z+run/treads+.012)
    for x in (inside+.025, outside-.025):
        m.beam(iron, (x, stair_floor+.015, foot_z), (x, walk_y-.16, start_z), .095, .18)
        rail((x, stair_floor+rise, foot_z+.07), (x, walk_y, start_z), spacing=1.70)
    plant_end = 21.48
    box(base, east-.02, plant_end, 0, .45, end_z-.06, 14.79)
    box(zinc, east-.02, plant_end-.08, .45, 4.00, end_z-.06, 14.72)
    box(steel, east-.04, plant_end+.07, 3.99, walk_y, end_z-.12, 14.83)
    rail((plant_end-.03, walk_y, end_z+.02), (plant_end-.03, walk_y, 14.71))
    rail((outside+.04, walk_y, end_z+.02), (plant_end-.03, walk_y, end_z+.02))
    rail((east+.14, walk_y, 14.71), (plant_end-.03, walk_y, 14.71))
    plant_face = (plant_end-.08, 0, -90)
    for z in (10.13, 13.12):
        panel(dark, plant_face, z-1.02, z+1.02, 1.09, 3.33, .003, .079)
        for i in range(8):
            y = 1.24+.275*i
            panel(rib, plant_face, z-.97, z+.97, y, y+.105, .078, .198)
    for z in (10.44, 12.94):
        box(iron, east+.71, plant_end-.66, walk_y, walk_y+.18, z-.78, z+.78)
        box(rib, east+.81, plant_end-.76, walk_y+.17, walk_y+.72, z-.68, z+.68)
        box(zinc, east+.68, plant_end-.63, walk_y+.71, walk_y+.85, z-.80, z+.80)

    # Terracotta production offices. The entry doors are a full metre behind the public face.
    ox0, ox1, oz0, oz1 = -20.83, -7.94, -13.46, 1.10
    oc, half = (ox0+ox1)/2, (ox1-ox0)/2
    public = (oc, oz0, 0)
    off_right, off_left, off_back = (ox1, 0, -90), (ox0, 0, 90), (oc, oz1, 180)
    ofloor, roof = .24, 6.42
    box(base, ox0-.08, ox1+.08, 0, ofloor, oz0-.08, oz1+.08)
    box(slab, ox0+.11, ox1-.11, 3.13, 3.30, oz0+.12, oz1-.08)
    box(zinc, ox0+.10, ox1-.10, roof-.25, roof-.12, oz0+.11, oz1-.08)
    portals = [(-1.30, 1.30, ofloor, 3.22)]
    front_win = [(u-1.48, u+1.48, a, b) for u in (-4.15, 4.15)
                 for a, b in ((1.02, 2.80), (4.32, 5.86))]
    front_win.append((-.93, .93, 4.30, 5.89))
    rear_win = [(u-.89, u+.89, 4.14, 5.68) for u in (-4.49, -.24, 4.04)]
    for face, a, b, windows, doors in (
            (public, -half, half, front_win, portals),
            (off_right, oz0, oz1, [(u-.89, u+.89, y0, y1) for u in (-10.99, -6.44, -2.01)
             for y0, y1 in ((1.13, 2.70), (4.11, 5.67))], []),
            (off_left, -oz1, -oz0, [(u-1.04, u+1.04, y0, y1) for u in (1.98, 6.32, 10.76)
             for y0, y1 in ((1.13, 2.70), (4.11, 5.67))], []),
            (off_back, -half, half, rear_win, [(-.66, .66, ofloor, ofloor+2.36)])):
        holes = windows+doors
        wall(clay, face, a, b, ofloor, roof, -.34, 0, holes)
        wall(burnt, face, a, b, ofloor, .69, -.024, .065, holes)
        panel(burnt, face, a-.035, b+.035, 6.02, 6.12, -.10, .075)
        panel(buff, face, a-.075, b+.075, 6.32, roof+.07, -.37, .135)
        for aperture in windows:
            window(face, aperture, 3 if face == public else 2)
    personnel(off_back, 0, ofloor)
    box(slab, oc-1.75, oc+1.75, 0, .12, oz0-1.50, oz0+.12)
    box(base, oc-1.59, oc+1.59, .119, ofloor, oz0-1.02, oz0+1.32)
    for u in (-1.31, 1.31):
        panel(buff, public, u-.075, u+.075, ofloor, 3.20, -1.14, .10)
    panel(buff, public, -1.39, 1.39, 3.13, 3.26, -1.14, .20)
    for u in (-.61, .61):
        panel(door_glass, public, u-.53, u+.53, ofloor+.09, 2.61, -1.080, -1.060)
        panel(teal, public, u-.60, u+.60, ofloor, ofloor+.25, -1.14, -1.008)
        panel(brass, public, u-.04, u+.04, 1.11, 1.49, -1.059, -.941)
    for u in (-1.23, 0, 1.23):
        panel(teal, public, u-.045, u+.045, ofloor, 3.15, -1.14, -.996)
    panel(teal, public, -1.28, 1.28, 2.58, 2.66, -1.14, -.99)
    panel(transom, public, -1.24, 1.24, 2.65, 3.14, -1.094, -1.067)
    panel(teal, public, -1.82, 1.82, ofloor, 3.18, -3.90, -3.75)
    panel(wood, public, -.91, 1.33, ofloor, 1.16, -3.00, -2.28)
    panel(buff, public, -1.02, 1.44, 1.14, 1.23, -3.05, -2.22)
    panel(burnt, public, -1.87, 1.87, 3.15, 3.33, -.02, 1.19)
    panel(buff, public, -1.92, 1.92, 3.28, 3.39, -.02, 1.25)
    for u in (-1.57, 1.57):
        panel(teal, public, u-.104, u+.104, 1.63, 2.44, .01, .16)
        panel(lamp, public, u-.064, u+.064, 1.73, 2.34, .151, .249)
    for u in (-5.98, -2.18, 2.18, 5.98):
        panel(burnt, public, u-.18, u+.18, .69, 6.26, -.015, .082)
        panel(clay, public, u-.076, u+.076, .71, 6.30, .077, .151)
    panel(burnt, public, -5.73, 5.73, 3.45, 4.12, .012, .114)
    panel(teal, public, -4.74, 4.74, 3.46, 4.10, .113, .162)
    m.sign("VALLEY SOUND", point(public, 0, 3.783, .176), 8.52, .53, color="#ffdfa7")
    for side in (-1, 1):
        for i, length in enumerate((.76, .64, .49)):
            u = side*(4.80+length/2)
            panel(buff, public, u-length/2, u+length/2, 3.58+.165*i, 3.626+.165*i, .118, .150)

    crest = [(-3.05, 6.35), (3.05, 6.35), (3.05, 6.84), (2.48, 6.84), (2.48, 7.15),
             (1.77, 7.15), (1.77, 7.49), (.96, 7.49), (.96, 7.83), (-.96, 7.83), (-.96, 7.49),
             (-1.77, 7.49), (-1.77, 7.15), (-2.48, 7.15), (-2.48, 6.84), (-3.05, 6.84)]
    m.profile(clay, [(oc+x, y) for x, y in crest], oz0-.085, oz0+.67)
    for u, h in ((-2.76, 6.84), (-2.12, 7.15), (-1.34, 7.49), (0, 7.83),
                 (1.34, 7.49), (2.12, 7.15), (2.76, 6.84)):
        w = 1.94 if u == 0 else .84 if abs(u) == 1.34 else .75 if abs(u) == 2.12 else .62
        panel(buff, public, u-w/2, u+w/2, h-.04, h+.085, -.70, .149)
    for u in (-1.54, -1.28, 1.28, 1.54):
        panel(burnt, public, u-.060, u+.060, 4.25, 7.32, .085, .165)
    for mat, center_y in ((brass, 6.47), (buff, 6.77)):
        m.beam(mat, (oc-.79, center_y+.42, oz0-.19), (oc, center_y, oz0-.19), .095, .10)
        m.beam(mat, (oc, center_y, oz0-.19), (oc+.79, center_y+.42, oz0-.19), .095, .10)
    for z in (-4.22, -1.15):
        box(burnt, ox0+1.13, ox0+2.32, roof-.19, 6.75, z-.54, z+.54)
        box(steel, ox0+1.04, ox0+2.41, 6.73, 6.86, z-.63, z+.63)

    # Historic elevated tank. The frame tapers to a riveted bowl, with an open ring walk at its seam.
    tx, tz, tr = -14.32, 8.12, 2.92
    def leg(ix, iz, y):
        spread = 2.61-.85*(y-.43)/(15.12-.43)
        return tx+ix*spread, y, tz+iz*spread

    levels = (.43, 5.55, 10.29, 15.12)
    for ix in (-1, 1):
        for iz in (-1, 1):
            x, _, z = leg(ix, iz, levels[0])
            m.box(base, (x, .205, z), (.83, .41, .83))
            m.box(rust, (x, .426, z), (.54, .073, .54))
            m.beam(rust, leg(ix, iz, levels[0]), leg(ix, iz, levels[-1]), .23, .25)
    for a, b in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
        for low, high in zip(levels, levels[1:]):
            m.beam(iron, leg(*a, high), leg(*b, high), .16, .21)
            m.beam(iron, leg(*a, low+.20), leg(*b, high-.16), .093)
            m.beam(iron, leg(*b, low+.20), leg(*a, high-.16), .093)
    m.cyl(zinc, (tx, 7.10, tz), .28, 14.16, 16)
    for y in (.63, 5.53, 10.30, 13.89):
        m.cyl(iron, (tx, y, tz), .35, .105, 16)
    for mat, y0, y1, r0, r1 in ((rust, 13.92, 14.23, .36, 1.16), (cream, 14.23, 14.73, 1.16, 2.12),
                                 (cream, 14.73, 15.33, 2.12, 2.66), (cream, 15.33, 16.02, 2.66, tr),
                                 (cream, 16.02, 20.37, tr, tr), (rust, 20.36, 20.49, tr+.12, tr+.12),
                                 (zinc, 20.49, 21.69, tr+.13, .23), (rust, 21.68, 21.94, .25, .15)):
        m.cyl(mat, (tx, (y0+y1)/2, tz), r0, y1-y0, 40, r1)
    m.cyl(teal, (tx, 18.42, tz), tr+.014, 1.92, 40)
    for y, h, mat in ((16.06, .09, rust), (17.40, .095, rust), (19.44, .095, rust), (20.13, .075, brass)):
        m.cyl(mat, (tx, y, tz), tr+.035, h, 40)
    def ring_point(radius, y, angle):
        return tx+radius*cos(angle), y, tz+radius*sin(angle)

    for i in range(24):
        a, b = tau*i/24, tau*(i+1)/24
        # Underside, tread and rolled outer edge of the maintenance walk.
        for mat, r0, y0, r1, y1 in ((iron, 2.68, 15.71, 3.47, 15.71),
                                     (iron, 3.47, 15.71, 3.47, 15.86), (steel, 3.47, 15.86, 2.70, 15.86)):
            m.quad(mat, ring_point(r0, y0, a), ring_point(r1, y1, a),
                   ring_point(r1, y1, b), ring_point(r0, y0, b))
        if i % 2 == 0:
            m.beam(rust, ring_point(2.40, 15.05, a), ring_point(3.43, 15.74, a), .094)
            if i != 12:
                m.beam(iron, ring_point(3.42, 15.86, a), ring_point(3.42, 16.82, a), .067)
        if i == 11:
            b = pi-.123
        if i == 12:
            a = pi+.123
        for y in (16.34, 16.83):
            m.beam(steel, ring_point(3.42, y, a), ring_point(3.42, y, b), .061)
    for angle in (pi-.123, pi+.123):
        m.beam(iron, ring_point(3.42, 15.86, angle), ring_point(3.42, 16.82, angle), .067)

    # The original gull-wing mark is painted onto the cylinder, including around its curvature.
    def tank_mark(angle, start, end, width):
        u, y = start
        dx, dy = end[0]-u, end[1]-y
        length = hypot(dx, dy)
        ou, oy = -dy*width/(2*length), dx*width/(2*length)
        steps = max(1, ceil(length/.21))
        def corner(t, side):
            return ring_point(tr+.035, y+dy*t+side*oy, angle+(u+dx*t+side*ou)/tr)
        for i in range(steps):
            a, b = i/steps, (i+1)/steps
            m.quad(buff, corner(a, 1), corner(b, 1), corner(b, -1), corner(a, -1))

    for angle in (-pi/2, 0, pi/2, pi):
        for side in (-1, 1):
            tank_mark(angle, (0, 17.75), (side*.98, 18.95), .20)
            tank_mark(angle, (side*.90, 18.91), (side*1.52, 18.91), .17)
            tank_mark(angle, (side*.94, 18.58), (side*1.40, 18.58), .12)
            tank_mark(angle, (side*.83, 18.34), (side*1.18, 18.34), .10)
    for z in (tz-.26, tz+.26):
        m.beam(iron, (tx-2.92, .91, z), (tx-3.51, 16.86, z), .067)
    for i in range(44):
        t = i/43
        x, y = tx-2.922-.588*t, 1.10+15.48*t
        m.beam(steel, (x, y, tz-.265), (x, y, tz+.265), .054)
    for y in (2.2, 6.66, 12.02, 15.56):
        x = tx-2.92-.59*(y-.91)/15.95
        spread = tx-leg(-1, -1, y)[0]
        m.beam(rust, (x, y, tz), (tx-spread, y, tz-spread), .11)
