"""Suspended office floors in four weathering-steel frames above a public plaza."""

from math import atan2, cos, degrees, hypot, pi, sin, tau


TITLE = "Башня Pacific Plaza"
CATEGORY = "Высотка"


def build(m):
    corten = m.mat("Pacific weathering steel", "#a3563d", .72, .24)
    flange = m.mat("Sun-washed steel flange", "#b56948", .68, .25)
    oxide = m.mat("Deep oxide on steel webs", "#713f32", .75, .22)
    pin = m.mat("Bead-blasted bearing pins", "#9d9990", .44, .54)
    umber = m.mat("Dark bronze joinery", "#534a40", .44, .49)
    frame = m.mat("Oil-rubbed curtain wall framing", "#364448", .43, .46)
    enamel = m.mat("Blue-grey vitreous spandrels", "#54686b", .36, .34)
    glass = [m.mat("Pacific grey-green office glass", "#66868a", .23, .42),
             m.mat("Pacific silver office glass", "#769298", .24, .38),
             m.mat("Pacific smoke office glass", "#577781", .23, .41)]
    blind = m.mat("Office shades behind solar glass", "#91a4a1", .38, .25)
    clear = m.mat("Clear plate glass at the plaza", "#bdd1ce", .16, .08, alpha=.26)
    stone = m.mat("Shell aggregate architectural concrete", "#c5b9a2", .81, finish="concrete")
    paving = m.mat("Honed plaza terrazzo", "#a5a29a", .75, finish="concrete")
    timber = m.mat("Waxed western cedar", "#ac8059", .63, finish="wood")
    light = m.mat("Opal recessed lighting", "#ffe4b2", .40, emission=.54)
    water = m.mat("Blue-green fountain pool", "#496e70", .15, .41)

    def oblong(x, z, w, d, cut):
        return [(x - w + cut, z - d), (x + w - cut, z - d),
                (x + w, z - d + cut), (x + w, z + d - cut),
                (x + w - cut, z + d), (x - w + cut, z + d),
                (x - w, z + d - cut), (x - w, z - d + cut)]

    def elevations(ring):
        for (x, z), (xx, zz) in zip(ring, ring[1:] + ring[:1]):
            length = hypot(xx - x, zz - z)
            yield ((x + xx) * .5, (z + zz) * .5,
                   (xx - x) / length, (zz - z) / length, length * .5)

    def point(side, u, y, out):
        x, z, tx, tz, _ = side
        return x + tx * u + tz * out, y, z + tz * u - tx * out

    def block(mat, side, u, y, out, width, height, depth):
        m.box(mat, point(side, u, y, out), (width, height, depth),
              yaw=degrees(atan2(-side[3], side[2])))

    def pane(mat, side, a, b, low, high, out):
        m.quad(mat, point(side, a, low, out), point(side, a, high, out),
               point(side, b, high, out), point(side, b, low, out))

    def plate(side, outline, inner, outer, mat, edge):
        # A convex profile in the vertical face plane, with its exposed cut edge.
        area = sum(a * d - b * c for (a, b), (c, d) in zip(outline, outline[1:] + outline[:1]))
        if area > 0:
            outline = outline[::-1]
        back, front = ([point(side, u, y, v) for u, y in outline] for v in (inner, outer))
        for j in range(1, len(front) - 1):
            m.tri(mat, front[0], front[j], front[j + 1])
            m.tri(edge, back[0], back[j + 1], back[j])
        for i in range(len(front)):
            m.quad(edge, back[i - 1], back[i], front[i], front[i - 1])

    def bearing(side, u, y, out, scale):
        cuts = [(-.42, -1), (.42, -1), (1, -.43), (1, .43),
                (.42, 1), (-.42, 1), (-1, .43), (-1, -.43)]
        plate(side, [(u + a * scale, y + b * scale) for a, b in cuts],
              out - .31, out, corten, oxide)
        fasteners = [(0, 0, .28)]
        if y < 30:
            fasteners += [(-.58, -.37, .096), (.58, .37, .096),
                          (-.37, .58, .096), (.37, -.58, .096)]
        for du, dy, radius in fasteners:
            head = [(u + scale * (du + radius * cos(pi * k / 3)),
                     y + scale * (dy + radius * sin(pi * k / 3))) for k in range(6)]
            plate(side, head, out - .012, out + .072, pin, umber)

    # The public floor wraps the whole structure. Two brass divider lines lead to the lobby.
    deck = .19
    m.prism(paving, oblong(0, 0, 18.2, 15.35, 1.15), 0, deck)
    for x in (-2.85, 2.85):
        m.box(umber, (x, deck + .006, -10.24), (.075, .016, 10.1))
    for x, z in ((-9.15, -5.35), (-9.15, 2.75), (8.95, 4.65)):
        for dz in (-1.50, 1.50):
            m.box(stone, (x, deck + .20, z + dz), (.91, .40, .46))
        for dx in (-.32, 0, .32):
            m.box(timber, (x + dx, deck + .46, z), (.295, .145, 4.12))
    # Folded bronze vanes rise from an inset reflecting basin beside the public passage.
    pool_x, pool_z = 9.7, -4.7
    outer = oblong(pool_x, pool_z, 1.35, 3.75, .38)
    inner = oblong(pool_x, pool_z, 1.09, 3.49, .30)
    rim, surface = deck + .56, deck + .43
    m.prism(stone, outer, deck, deck + .33)
    m.prism(water, inner, deck + .33, surface)
    for i, (x, z) in enumerate(outer):
        j = (i + 1) % len(outer)
        xx, zz = outer[j]
        ix, iz = inner[i]
        jx, jz = inner[j]
        m.quad(stone, (x, deck + .33, z), (x, rim, z), (xx, rim, zz), (xx, deck + .33, zz))
        m.quad(stone, (x, rim, z), (ix, rim, iz), (jx, rim, jz), (xx, rim, zz))
        m.quad(umber, (jx, surface, jz), (jx, rim, jz), (ix, rim, iz), (ix, surface, iz))
    for hand, z in ((-1, pool_z - .66), (1, pool_z + .66)):
        a = (pool_x - .61, surface - .06, z)
        b = (pool_x + .77, surface - .06, z + hand * .48)
        ridge = (pool_x - .14, 2.95, z + hand * .35)
        m.beam(umber, a, ridge, .24, .44)
        m.beam(flange, b, ridge, .22, .58)

    hw, hd = 16.15, 12.6
    glass_w, glass_d = 14.13, 10.58
    base, storey = 13.10, 3.66
    roof = base + 24 * storey
    levels = [base + n * 8 * storey for n in range(4)]
    faces = [(0, -hd, 1, 0, hw), (hw, 0, 0, 1, hd),
             (0, hd, -1, 0, hw), (-hw, 0, 0, -1, hd)]

    # Behind the clear, double-height lobby are a cedar desk and a cast elevator core.
    lobby = oblong(0, .57, 6.45, 5.84, 1.26)
    m.prism(stone, lobby, deck, .25)
    m.box(stone, (0, 6.31, 4.72), (8.55, 12.12, 3.24))
    for x in (-4.65, 4.65):
        m.box(stone, (x, 6.3, 2.82), (.58, 12.10, 4.93))
    for x in (-1.92, 1.92):
        m.box(umber, (x, 1.64, 3.05), (2.12, 2.78, .18))
        for dx in (-.43, .43):
            m.box(pin, (x + dx, 1.58, 2.93), (.83, 2.54, .08))
        m.box(light, (x, 3.23, 3.014), (.37, .12, .09))
    for x in (-3.55, 3.55):
        m.box(timber, (x, 5.95, 3.033), (1.10, 4.54, .16))
    m.prism(timber, oblong(2.98, .36, 1.61, .55, .28), .26, 1.24)
    m.prism(stone, oblong(2.98, .36, 1.68, .61, .30), 1.24, 1.35)
    m.box(timber, (0, 6.60, 2.30), (8.95, .38, 2.05))
    m.box(light, (0, 6.39, 1.71), (7.7, .07, .14))
    lobby_top = base - .87
    for i, side in enumerate(elevations(lobby)):
        half = side[-1]
        if i in (3, 4, 5):
            block(stone, side, 0, (.25 + lobby_top) / 2, -.09,
                  2 * half, lobby_top - .25, .22)
            continue
        spans = [(-half, -2.52), (2.88, half)] if i == 0 else [(-half, half)]
        for a, b in spans:
            pane(clear, side, a, b, .26, lobby_top, 0)
            count = max(1, round((b - a) / 2.25))
            for j in range(count):
                block(umber, side, a + (b - a) * j / count, (.25 + lobby_top) / 2, .025,
                      .115, lobby_top - .25, .17)
        if i == 0:
            pane(clear, side, -2.52, 2.88, 3.05, lobby_top, 0)
            for u in (-2.52, .18, 2.88):
                block(umber, side, u, (3.05 + lobby_top) / 2, .025,
                      .13, lobby_top - 3.05, .17)
        for y in (3.02, 7.24, lobby_top - .15):
            block(umber, side, 0, y, .036, 2 * half, .12 if y < 5 else .18, .19)

    # An open-sided revolving door sits behind the facade, beside an accessible swing leaf.
    drum_x, drum_z, radius = -.83, -3.49, 1.37
    m.cyl(umber, (drum_x, .263, drum_z), radius + .08, .036, 32)
    m.cyl(umber, (drum_x, 2.88, drum_z), radius + .08, .22, 32)
    m.cyl(pin, (drum_x, 1.53, drum_z), .073, 2.51, 10)
    for rotation in (0, pi):
        angles = [rotation + (k / 6 - .5) * 1.68 for k in range(7)]
        for a, b in zip(angles, angles[1:]):
            x0, z0 = drum_x + radius * cos(a), drum_z + radius * sin(a)
            x1, z1 = drum_x + radius * cos(b), drum_z + radius * sin(b)
            m.quad(clear, (x0, .28, z0), (x0, 2.78, z0), (x1, 2.78, z1), (x1, .28, z1))
        for a in (angles[0], angles[-1]):
            m.cyl(umber, (drum_x + radius * cos(a), 1.53, drum_z + radius * sin(a)),
                  .057, 2.50, 8)
    for k in range(3):
        a = k * tau / 3 + .28
        tip_x, tip_z = drum_x + (radius - .08) * cos(a), drum_z + (radius - .08) * sin(a)
        m.quad(clear, (drum_x, .31, drum_z), (drum_x, 2.75, drum_z),
               (tip_x, 2.75, tip_z), (tip_x, .31, tip_z))
        m.beam(pin, (drum_x, 1.20, drum_z), (tip_x, 1.20, tip_z), .055)
    for x in (-2.52, 2.88):
        m.box(clear, (x, 1.65, -4.42), (.055, 2.79, 1.70))
        m.box(umber, (x, 1.64, -3.60), (.12, 2.77, .13))
    m.box(clear, (2.11, 1.51, -3.64), (1.37, 2.49, .064))
    for x in (1.40, 2.82):
        m.box(umber, (x, 1.53, -3.64), (.085, 2.55, .11))
    m.box(umber, (2.11, 2.81, -3.64), (1.5, .15, .14))
    m.box(pin, (1.62, 1.37, -3.71), (.062, .79, .085))
    m.box(clear, (.93, 1.61, -3.64), (.85, 2.71, .06))
    canopy = oblong(0, -6.47, 4.25, 2.08, .42)
    m.prism(timber, canopy, 3.26, 3.38)
    m.prism(oxide, canopy, 3.38, 3.82)
    m.sign("PACIFIC PLAZA", (0, 3.60, -8.57), 4.38, .34, color="#f4e3bf")
    for x in (-3.46, 3.46):
        m.beam(pin, (x, 6.12, -5.16), (x, 3.82, -8.04), .092)
        m.box(light, (x, 3.245, -6.83), (.15, .037, 2.04))

    def summit(x, z):
        if x > 0 and z < 0:
            return roof + 13.15
        if x < 0 and z > 0:
            return roof + 10.70
        return roof + 2.45

    # The inclined shoes split the ground-level reactions around the public hall.
    for sx in (-1, 1):
        for sz in (-1, 1):
            x, z = sx * hw, sz * hd
            fx, fz = x - sx * 1.96, z - sz * 1.96
            m.prism(stone, oblong(fx, fz, 1.68, 1.55, .38), deck, .88)
            m.prism(oxide, oblong(fx, fz, 1.28, 1.19, .23), .88, 1.12)
            m.beam(corten, (fx, .98, fz), (x, base, z), 1.63, 1.58)
            m.prism(corten, oblong(x, z, .84, .83, .17), base - .40, summit(x, z))
            for y in levels:
                m.prism(oxide, oblong(x, z, .94, .94, .18), y - .59, y + .59)
            for dx in (-1.05, 1.05):
                for dz in (-.97, .97):
                    m.cyl(pin, (fx + dx, 1.16, fz + dz), .091, .105, 6)

    # Each eight-storey packet hangs from its own transfer girder. The floor seats
    # bridge the shadow gap between the glazed envelope and the paired hangers.
    for side in faces:
        half = side[-1]
        for hand in (-1, 1):
            foot = point(side, hand * (half - 1.69), 2.72, -1.69)
            head = point(side, hand * half * .49, base - .32, -.18)
            m.beam(oxide, foot, head, 1.08, .82)
            m.beam(corten, (foot[0], 2.92, foot[2]), (head[0], base - .12, head[2]), 1.17, .36)
            bearing(side, hand * (half - 1.68), 2.77, -.80, .80)
            u = hand * half * .49
            block(oxide, side, u, (base + roof) / 2, -.83, .50, roof - base, .39)
            for j in range(24):
                floor = base + j * storey
                block(flange, side, u, floor + .04, -1.52, .64, .29, 1.73)
        for y in levels:
            block(oxide, side, 0, y, -.12, 2 * half, 1.14, .35)
            for dy in (-.56, .56):
                block(corten, side, 0, y + dy, -.20, 2 * half, .18, 1.49)
            for u in (-half * .49, half * .49):
                block(corten, side, u, y, -.79, .72, 1.02, 1.30)
        for low, high in zip(levels, levels[1:]):
            for hand in (-1, 1):
                a, b = -hand * half, hand * half
                # The web and both flange plates have independently visible depth.
                for v, width, depth, mat in ((0, .86, .32, oxide), (-.40, .15, .96, corten),
                                              (.40, .15, .96, flange)):
                    v += hand * .028
                    m.beam(mat, point(side, a, low, v), point(side, b, high, v), width, depth)
            bearing(side, 0, (low + high) / 2, .69, 1.18)
            for u in (-half + .69, half - .69):
                bearing(side, u, low, .97, .81)

        # The roof screens unfold toward opposite high corner pins. Their open
        # slots expose a compact plant lantern and preserve the saddle silhouette.
        x, _, z = point(side, half, roof, 0)
        hand = 1 if summit(x, z) > roof + 3 else -1
        x, _, z = point(side, hand * half, roof, 0)
        high, low = summit(x, z), roof + 2.45
        toe, tip, heel = -hand * half * .34, hand * half, -hand * half
        m.beam(corten, point(side, heel, low - .21, 0), point(side, toe, roof + 1.68, 0), .90, .43)
        for f in (.25, .50, .75, 1):
            y0, y1 = roof + .61 + f * 1.07, roof + .61 + f * (high - roof - .61)
            outline = [(toe, y0 - .10), (tip, y1 - .63), (tip, y1), (toe, y0 + .11)]
            plate(side, outline, -.42, .44, flange if f == 1 else corten, oxide)
        for t in (.38, .76):
            u = toe + (tip - toe) * t
            top = roof + 1.68 + (high - roof - 1.68) * t
            block(oxide, side, u, (roof + top) / 2, -.32, .25, top - roof, .37)

    office = oblong(0, 0, glass_w, glass_d, 1.24)
    slab = oblong(0, 0, glass_w + .22, glass_d + .22, 1.36)
    m.prism(timber, oblong(0, 0, glass_w - .10, glass_d - .10, 1.16), base - .86, base - .62)
    m.prism(frame, slab, base - .62, base - .14)
    for x in (-10.75, -7.18, 0, 7.18, 10.75):
        m.box(oxide, (x, base - .92, 0), (.28, .34, 20.25))
        for z in (-7.82, 7.82):
            m.box(light, (x + .72, base - .879, z), (.17, .06, 1.64))
    m.prism(frame, office, base, roof)
    for j in range(25):
        y = base + j * storey
        m.prism(enamel, slab, y - .14, y + .20)
    for i, side in enumerate(elevations(office)):
        half = side[-1]
        bays = 1 if i % 2 else round(2 * half / 2.55)
        pitch = 2 * half / bays
        for j in range(24):
            y = base + j * storey
            mechanical = j % 8 == 7
            sill = 1.83 if mechanical else .64
            pane(enamel, side, -half, half, y + .20, y + sill, .025)
            if mechanical:
                for h in (.59, 1.01, 1.43):
                    block(frame, side, 0, y + h, .065, 2 * half, .13, .22)
            for k in range(bays):
                a = -half + pitch * k
                b = a + pitch
                phase = (i // 2 + k // 3 + j // 4) % 8
                shade = 2 if phase in (2, 3) else 1 if phase in (5, 6) else 0
                pane(glass[shade], side, a + .036, b - .036, y + sill + .028, y + storey - .18, .040)
                if not mechanical and not i % 2 and (j * 5 + k // 2 + 3 * i) % 17 == 2:
                    pane(blind, side, a + .053, b - .053, y + 2.63, y + storey - .19, .055)
        for k in range(bays):
            heavy = k % 3 == 0 and bays > 1
            block(umber if heavy else frame, side, -half + pitch * k, (base + roof) / 2, .085,
                  .14 if heavy else .08, roof - base, .30 if heavy else .19)

    m.prism(paving, oblong(0, 0, glass_w + .10, glass_d + .10, 1.29), roof + .20, roof + .41)
    plant = oblong(-.55, .40, 7.95, 4.56, .86)
    m.prism(frame, plant, roof + .41, roof + 6.03)
    for side in elevations(plant):
        for y in (1.16, 2.13, 3.10, 4.07, 5.04):
            block(pin, side, 0, roof + y, .12, 2 * side[-1], .23, .43)
    m.prism(umber, oblong(-.55, .40, 8.19, 4.80, 1.01), roof + 6.03, roof + 6.37)
