"""A 1970s single-wide beside the dry channel. Main steps face -Z."""
from math import cos, radians, sin, tau


TITLE = "Мобильный дом Delta"
CATEGORY = "Жильё"


def build(m):
    ivory = m.mat("Chalked almond siding", "#e7d7b6", .69, .14, finish="plaster")
    oxide = m.mat("Sun-faded tangerine", "#cd7045", .67, .13, finish="plaster")
    sienna = m.mat("Burnt sienna enamel", "#934b38", .60, .12)
    bone = m.mat("Bone enamel", "#ebe2cc", .50, .19)
    tin = m.mat("Dull aluminium", "#a9aba2", .52, .48)
    roof = m.mat("Weathered roof coating", "#c5bfac", .77, .12, finish="plaster")
    bronze = m.mat("Bronze anodised trim", "#655040", .47, .43)
    dark = m.mat("Blackened steel", "#373737", .66, .32)
    skirt = m.mat("Faded taupe skirting", "#aea48e", .75, .12)
    cement = m.mat("Masonry blocks", "#958b78", .92, finish="concrete")
    wood = m.mat("Old fir", "#ac8664", .84, finish="wood")
    grey = m.mat("Greyed fir", "#9d8873", .89, finish="wood")
    frame = m.mat("Stained framing", "#675345", .85, finish="wood")
    teal = m.mat("Petrol blue enamel", "#327379", .55, .08)
    glass = m.mat("Shadow inside", "#344e53", .35, .18)
    pane = m.mat("Dusty glazing", "#82a5aa", .20, .15, alpha=.19)
    flax = m.mat("Old venetians", "#cebf9e", .82, double_sided=True)
    ochre = m.mat("Golden ochre webbing", "#db9d47", .79, double_sided=True)
    amber = m.mat("Ribbed amber glass", "#ffcb79", .36, emission=.48)
    sage = m.mat("Aloe", "#6f8a5c", .78, double_sided=True)

    length, depth, deck = 7.50, 2.02, .54
    front, back = (1, 0, depth, 0), (-1, 0, depth, 180)
    east, west = (0, 1, length, -90), (0, -1, length, 90)

    # Along each wall, u follows the rolls of siding and d points outdoors.
    def point(f, u, y, d):
        tx, tz, offset, _ = f
        return tx*u + tz*(offset+d), y, tz*u - tx*(offset+d)

    def trim(mat, f, u, y, d, w, h, thick):
        m.box(mat, point(f, u, y, d), (w, h, thick), f[3])

    def band(mat, f, a, b, y0, y1, d0, d1):
        m.quad(mat, point(f, a, y0, d0), point(f, a, y1, d1),
               point(f, b, y1, d1), point(f, b, y0, d0))

    # Steel chassis on paired block piers. Missing sheets expose the support
    # lines and the wash of shade under the floor, especially at the west end.
    m.box(dark, (0, .494, 0), (15.02, .092, 4.05))
    for z in (-1.38, 1.38):
        m.box(bronze, (0, .413, z), (14.93, .12, .14))
        for x in (-7.05, -4.7, -2.35, 0, 2.35, 4.7, 7.05):
            for h in (.09, .27):
                m.box(cement, (x, h, z), (.408 if h < .2 else .39, .18, .277))

    def skirting(f, extent, count, gaps, repairs):
        pitch = 2*extent/count
        trim(bronze, f, 0, .492, 0, extent*2+.06, .117, .085)
        trim(tin, f, 0, .546, .041, extent*2+.07, .034, .032)
        for i in range(count):
            if i in gaps:
                continue
            u = (i+.5)*pitch-extent
            mat = repairs.get(i, skirt)
            trim(mat, f, u, .242, -.078, pitch-.009, .429, .026)
            trim(bronze, f, u, .047, -.075, pitch, .046, .044)
            if mat in (grey, wood):
                for y in (.122, .391):
                    trim(frame, f, u, y, -.053, pitch-.05, .048, .038)
            else:
                for j in range(5):
                    trim(mat, f, u+(j-2)*pitch/5, .249, -.058, .026, .40, .029)
        for i in gaps:
            u = (i+.5)*pitch-extent
            trim(dark, f, u, .258, -.88, pitch+.38, .384, .034)
            for y in (.068, .405):
                trim(frame, f, u, y, -.119, pitch+.08, .045, .045)

    skirting(front, length, 21, (3,), {1: tin, 4: grey, 5: grey, 15: ivory, 19: tin})
    skirting(back, length, 21, (5, 6), {4: grey, 11: tin, 15: ivory, 19: wood})
    skirting(east, depth, 6, (), {1: tin, 4: grey})
    skirting(west, depth, 6, (2,), {1: wood, 4: ivory})

    def siding(f, extent, openings):
        # A pressed rib with two inclined shoulders every 120 mm. The three
        # colour bands wrap the corners and terminate in the window channels.
        fold = ((0, .009), (.009, .024), (.023, .024), (.033, .009), (.12, .009))
        for i in range(20):
            base = deck + i*.12
            mat = sienna if i == 3 else oxide if 4 <= i <= 6 else ivory
            cuts = [(a, b) for a, b, sill in openings if sill <= i < 18]
            start = -extent
            for end, resume in sorted(cuts) + [(extent, extent)]:
                for (y0, d0), (y1, d1) in zip(fold, fold[1:]):
                    band(mat, f, start, end, base+y0, base+y1, d0, d1)
                if i == 7:
                    band(oxide, f, start, end, base+.073, base+.108, .012, .012)
                start = resume
        trim(sienna, f, 0, 2.867, .027, 2*extent+.054, .055, .029)
        trim(bronze, f, 0, 2.939, .03, 2*extent+.093, .074, .063)

    # Sills use the siding course index, then the sash count and how far the
    # slats have been let down. The east lounge bay gets its own aluminium hood.
    windows = (
        (front, length, ((-6.83, -4.82, 8, 2, .40), (-4.04, -3.09, 13, 1, .95),
                         (-1.68, -.14, 9, 2, .68), (3.15, 6.35, 7, 3, .46))),
        (back, length, ((-6.52, -4.52, 8, 2, .68), (-2.55, -.44, 9, 2, .36),
                        (1.03, 1.89, 13, 1, .81), (4.72, 6.12, 8, 2, .91))),
        (east, depth, ((-1.54, .52, 7, 2, .52),)),
        (west, depth, ((-.93, .88, 8, 2, .77),)),
    )
    entrances = {front: 1.25, back: 3.32}
    for f, extent, lights in windows:
        openings = [(a, b, course) for a, b, course, _, _ in lights]
        if f in entrances:
            u = entrances[f]
            openings.append((u-.505, u+.505, 0))
        siding(f, extent, openings)
        for a, b, course, count, drop in lights:
            low, high = deck+.12*course, 2.70
            h, w, center = high-low, b-a, (a+b)/2
            trim(glass, f, center, (low+high)/2, -.138, w, h, .042)
            for j in range(count):
                p = a+j*w/count+.022
                q = a+(j+1)*w/count-.022
                # Individual tilted slats, two cloth tapes, and a weighted hem.
                rows = int((h-.05)*(drop+.06*(j % 2))/.063)
                for k in range(rows):
                    y = high-.04-k*.063
                    band(flax, f, p, q, y-.048, y, -.039, -.075)
                hem = high-.04-rows*.063
                trim(flax, f, (p+q)/2, hem, -.058, q-p, .038, .046)
                for u in (p+.113, q-.113):
                    trim(skirt, f, u, (hem+high)/2, -.037, .016, high-hem, .009)
            band(pane, f, a+.018, b-.018, low+.014, high-.014, -.013, -.013)
            for j in range(count+1):
                u = a+j*w/count
                edge = j in (0, count)
                trim(bronze, f, u, (low+high)/2, -.038, .073 if edge else .047, h+.062, .198)
                trim(tin, f, u, (low+high)/2, .064, .034 if edge else .021, h, .012)
            for y in (low, high):
                trim(bronze, f, center, y, -.034, w+.087, .069, .208)
                trim(tin, f, center, y+.028, .036, w+.163, .026, .147)
            if course < 13:
                trim(bronze, f, center, low+.355, .011, w, .032, .047)
            trim(bone, f, center, high+.067, .055, w+.153, .035, .15)

    for x in (-length, length):
        for z in (-depth, depth):
            m.box(tin, (x, 1.713, z), (.072, 2.43, .072))

    def door(f, u, paint):
        trim(paint, f, u, 1.62, -.096, 1.01, 2.16, .075)
        for edge in (u-.502, u+.502):
            trim(bronze, f, edge, 1.633, -.02, .08, 2.18, .237)
            trim(bone, f, edge, 1.633, .102, .042, 2.16, .023)
        trim(bone, f, u, 2.712, .003, 1.16, .086, .236)
        trim(tin, f, u, deck+.012, .008, 1.014, .024, .274)
        # A trio of privacy lights with an aluminium bead and a kick plate.
        for j in range(3):
            y = 2.436-j*.204
            trim(bone, f, u, y, -.036, .594, .151, .058)
            trim(glass, f, u, y, -.004, .536, .104, .022)
        trim(tin, f, u, .658, -.053, .87, .165, .023)
        trim(dark, f, u-.33, 1.548, -.028, .069, .211, .068)
        trim(tin, f, u-.33, 1.55, .029, .042, .038, .081)
        trim(tin, f, u-.273, 1.55, .079, .148, .04, .033)
        for y in (.79, 1.64, 2.43):
            trim(tin, f, u+.45, y, -.012, .038, .102, .097)

    door(front, entrances[front], teal)
    door(back, entrances[back], skirt)
    trim(bronze, front, .315, 2.033, .053, .385, .214, .059)
    m.sign("27", point(front, .315, 2.033, .089), .304, .163)
    trim(bronze, front, .315, 2.39, .06, .147, .243, .103)
    m.cyl(amber, point(front, .315, 2.384, .145), .078, .184, 12)
    for y in (2.281, 2.487):
        m.cyl(bronze, point(front, .315, y, .145), .094, .032, 12)
    trim(bronze, front, 6.903, 1.848, .037, .696, .198, .042)
    m.sign("DELTA", point(front, 6.903, 1.848, .065), .596, .134, color="#f0c083")

    # Bowed roof and transverse seams. The edge rolls down into the drip cap.
    arc = [(0, 3.25), (.82, 3.224), (1.51, 3.158), (1.94, 3.079), (2.098, 3.01), (2.13, 2.943)]
    arc = [(-z, y) for z, y in arc[:0:-1]] + arc
    for (z0, y0), (z1, y1) in zip(arc, arc[1:]):
        m.quad(roof, (-7.61, y0, z0), (-7.61, y1, z1), (7.61, y1, z1), (7.61, y0, z0))
        for x in (-7.61, 7.61):
            cap = [(x, 2.918, z0), (x, y0, z0), (x, y1, z1), (x, 2.918, z1)]
            m.quad(ivory, *(cap if x > 0 else cap[::-1]))
            m.beam(bronze, (x, y0-.013, z0), (x, y1-.013, z1), .047, .057)
        for j in range(-5, 6):
            x = j*1.314
            m.beam(tin, (x, y0, z0), (x, y1, z1), .029, .028)
    m.box(bronze, (0, 2.927, 0), (15.22, .022, 4.26))
    for x, z, h in ((-3.52, .45, .35), (1.38, .90, .54)):
        m.cyl(tin, (x, 3.241, z), .225, .15, 16, .134)
        m.cyl(tin, (x, 3.28+h/2, z), .10, h, 16)
        m.cyl(dark, (x, 3.28+h, z), .123, .113, 16)
        m.cyl(tin, (x, 3.363+h, z), .175, .073, 16, .093)
    # Roof hatch and the old aerial at the bedroom end.
    m.box(bronze, (4.72, 3.245, -.25), (.79, .124, .76))
    m.box(bone, (4.72, 3.334, -.25), (.859, .11, .832))
    m.box(tin, (-5.85, 3.213, .69), (.33, .149, .33))
    m.cyl(dark, (-5.85, 3.777, .69), .022, 1.15, 8)
    m.beam(tin, (-6.22, 4.334, .69), (-4.65, 4.334, .69), .033)
    for j in range(6):
        x, span = -6.16+j*.29, .61-.055*j
        m.beam(tin, (x, 4.356, .69-span), (x, 4.356, .69+span), .021)

    # A shallow hood projects over the lounge windows at the service end.
    for i in range(9):
        u = -1.78 + (i+.5)*.28
        m.beam(oxide if i in (0, 2, 6, 8) else bone, point(east, u, 2.865, .051),
               point(east, u, 2.529, .664), .281, .04)
    trim(bronze, east, -.52, 2.504, .66, 2.546, .075, .044)
    for u in (-1.677, .638):
        m.beam(tin, point(east, u, 2.17, .031), point(east, u, 2.498, .669), .036)

    # One continuous walking surface per board, with flush dark seams. The
    # outside 75 mm of every nosing inclines up to meet the level tread.
    def tread(f, u, width, near, outer, top, mat):
        a, b = u-width/2, u+width/2
        bottom, bevel = top-.135, .075
        band(mat, f, a, b, top, top, outer-bevel, near)
        band(mat, f, a, b, top-bevel, top, outer, outer-bevel)
        band(frame, f, a, b, bottom, top-bevel, outer, outer)
        band(frame, f, a, b, bottom, bottom, near, outer)
        band(frame, f, a, b, top, bottom, near, near)
        for edge in (a, b):
            end = [point(f, edge, bottom, near), point(f, edge, top, near),
                   point(f, edge, top, outer-bevel), point(f, edge, top-bevel, outer),
                   point(f, edge, bottom, outer)]
            m._face(mat, end if edge == a else end[::-1])

    for f, u in entrances.items():
        porch = f == front
        span, landing, center = (4.34, 1.64, .16) if porch else (1.40, .62, u)
        planks = 9 if porch else 3
        for j in range(planks-1):
            start, end = j*landing/planks, (j+1)*landing/planks
            finish = grey if j in (0, 3, 4, 7) else wood
            band(finish, f, center-span/2, center+span/2, deck, deck, end-.007, start)
            band(frame, f, center-span/2, center+span/2, deck, deck, end, end-.007)
        trim(frame, f, center, deck-.092, end/2, span, .15, end)
        for side in (-1, 1):
            edge = center+side*span/2
            cap = [point(f, edge, deck-.024, 0), point(f, edge, deck, 0),
                   point(f, edge, deck, end), point(f, edge, deck-.024, end)]
            m.quad(grey, *(cap if side < 0 else cap[::-1]))
        tread(f, center, span, end, landing, deck, grey)
        for i in range(3):
            d = landing+i*.28
            tread(f, u, 1.36, d, d+.28, deck-(i+1)*.135, wood)
        for edge in (-1, 1):
            stair = u+edge*.60
            m.beam(frame, point(f, stair, .353, landing-.036),
                   point(f, stair, .057, landing+.724), .075, .116)
            for d in (.14, landing-.143):
                for x in (center-span/2+.102, center+span/2-.102):
                    trim(frame, f, x, .239, d, .115, .478, .125)
                    trim(cement, f, x, .053, d, .21, .106, .222)
        # A timber rail only on the outboard side, clear of the stair run.
        side = u+.64
        for d, y in ((landing-.173, deck), (landing+.677, .135)):
            trim(frame, f, side, y+.366, d, .068, .978, .078)
        m.beam(grey, point(f, side, 1.406, landing-.205),
               point(f, side, .944, landing+.76), .095, .072)

    # A bolt-on patio cover, pressed sheets carried on short transverse ribs.
    for i in range(14):
        x = -2.22+(i+.5)*.34
        m.beam(roof if i not in (1, 12) else oxide,
               (x, 3.029, -2.08), (x, 2.754, -3.985), .34, .042)
    for j in range(15):
        x = -2.22+j*.34
        m.beam(tin, (x, 3.033, -2.087), (x, 2.758, -3.98), .036, .081)
        if j % 2 == 0:
            m.beam(bone, (x, 2.982, -2.084), (x, 2.723, -3.899), .061, .082)
    m.box(sienna, (.16, 2.718, -3.99), (4.803, .125, .058))
    m.box(bone, (.16, 2.668, -4.016), (4.821, .031, .035))
    m.box(bronze, (.16, 2.714, -3.56), (4.72, .11, .088))
    for x in (-1.79, 2.137):
        # Light double posts with bent strip diamond inserts.
        for dx in (-.092, .092):
            m.box(bone, (x+dx, 1.606, -3.56), (.043, 2.132, .05))
        m.box(bronze, (x, .582, -3.56), (.259, .084, .115))
        for j in range(3):
            mid = .974+j*.665
            for dx in (-.087, .087):
                for dy in (-.327, .327):
                    m.beam(oxide, (x+dx, mid, -3.56), (x, mid+dy, -3.56), .023)
        m.box(bone, (x, 2.346, -3.56), (.196, .05, .047))
        m.beam(bone, (x, 2.346, -3.56), (x, 2.825, -2.968), .05)

    # A folding lawn chair with sagging canvas on a crossed metal frame.
    angle = radians(16)

    def chair(x, y, z):
        return -1.08+x*cos(angle)+z*sin(angle), deck+y, -2.74-x*sin(angle)+z*cos(angle)

    for x in (-.295, .295):
        m.beam(tin, chair(x, .012, -.295), chair(x, .94, .337), .029)
        m.beam(tin, chair(x, .012, .309), chair(x, .564, -.217), .027)
        m.beam(tin, chair(x, .432, -.26), chair(x, .369, .16), .029)
        m.beam(wood, chair(x, .588, -.24), chair(x, .59, .142), .069, .042)
    for y, z in ((.431, -.257), (.369, .16), (.94, .337)):
        m.beam(tin, chair(-.308, y, z), chair(.308, y, z), .034)
    for j in range(7):
        x = -.276+j*.079
        mat = ochre if j in (0, 1, 3, 5, 6) else flax
        for (h0, z0), (h1, z1) in [((.43, -.26), (.355, .064)), ((.355, .064), (.369, .16)),
                                   ((.369, .16), (.938, .333))]:
            m.quad(mat, chair(x, h0, z0), chair(x, h1, z1),
                   chair(x+.073, h1, z1), chair(x+.073, h0, z0))

    # Cooler, cup, woven mat and a potted aloe leave a straight path to the door.
    m.box(teal, (-.259, .717, -2.956), (.572, .354, .389))
    m.box(bone, (-.259, .919, -2.956), (.599, .073, .417))
    m.box(tin, (-.259, .808, -3.161), (.163, .055, .029))
    for x in (-.557, .039):
        m.box(bone, (x, .818, -2.956), (.054, .041, .203))
    m.cyl(sienna, (-.183, 1.029, -2.934), .046, .148, 12, .056)
    m.cyl(bone, (-.183, 1.104, -2.934), .061, .016, 12)
    m.box(bronze, (1.25, .545, -2.385), (.832, .01, .405))
    for x in (.93, 1.57):
        m.box(ochre, (x, .551, -2.385), (.038, .004, .405))
    m.cyl(oxide, (-1.71, .67, -2.46), .118, .26, 13, .179)
    m.cyl(sienna, (-1.71, .807, -2.46), .194, .065, 13)
    m.cyl(frame, (-1.71, .841, -2.46), .166, .014, 13)
    for i in range(17):
        a = i*tau/6.43
        r, h = .327-.012*i, .202+.018*i

        def leaf(s, y, w):
            return -1.71+s*cos(a)-w*sin(a), .847+y, -2.46+s*sin(a)+w*cos(a)

        for sign in (-1, 1):
            m.tri(sage, leaf(.019, -.01, 0), leaf(r*.52, h*.71, .049*sign), leaf(r*.53, h*.55, 0))
            m.tri(sage, leaf(r*.53, h*.55, 0), leaf(r*.52, h*.71, .049*sign), leaf(r, h, 0))

    # A noisy window cooler sits in the lower half of the bedroom sash.
    trim(roof, front, -6.31, 1.731, .237, .842, .409, .565)
    trim(dark, front, -6.31, 1.731, .522, .766, .322, .033)
    for i in range(7):
        trim(tin, front, -6.31, 1.596+i*.045, .543, .743, .016, .034)
    for x in (-6.62, -6.0):
        m.beam(bronze, point(front, x, 1.215, .021), point(front, x, 1.535, .441), .046)
    for j in range(6):
        trim(bronze, front, -5.886, 1.742, .147+j*.051, .012, .231, .027)
    # Dryer vent and a rectangular access cover on the service wall.
    trim(tin, back, 2.254, 1.012, .043, .235, .24, .093)
    trim(dark, back, 2.254, 1.01, .093, .163, .185, .015)
    for j in range(4):
        trim(tin, back, 2.254, .954+j*.044, .107, .184, .024, .053)
    trim(bronze, back, -3.454, 1.104, .039, .715, .808, .049)
    trim(skirt, back, -3.454, 1.104, .069, .662, .761, .027)
    for j in range(5):
        trim(dark, back, -3.454, .821+.039*j, .087, .472, .021, .016)
    trim(tin, back, -3.454, 1.327, .096, .115, .039, .064)

    # Two tall propane bottles share a concrete pad under the lounge hood.
    m.box(cement, (7.868, .049, -.794), (.636, .098, 1.221))
    for z in (-1.074, -.514):
        x = 7.886
        m.cyl(bronze, (x, .143, z), .15, .09, 14)
        m.cyl(bone, (x, .213, z), .137, .103, 14, .195)
        m.cyl(bone, (x, .559, z), .195, .593, 14)
        m.cyl(tin, (x, .536, z), .202, .024, 14)
        m.cyl(bone, (x, .892, z), .195, .076, 14, .169)
        m.cyl(bone, (x, .956, z), .169, .053, 14, .088)
        m.cyl(bronze, (x, 1.02, z), .033, .117, 8)
        m.cyl(sienna, (x, 1.079, z), .057, .025, 9)
        for dz in (-.093, .093):
            m.box(bone, (x, 1.032, z+dz), (.115, .136, .02))
        m.box(bone, (x, 1.112, z), (.108, .026, .199))
        m.beam(dark, (x, 1.046, z), (7.65, 1.177, z), .022)
        m.beam(dark, (7.65, 1.177, z), (7.609, 1.239, -.795), .022)
    trim(tin, east, -.795, 1.233, .068, .119, .108, .122)

    # Meter box, circular bezel and conduit at the opposite corner.
    trim(tin, east, 1.32, 1.565, .114, .461, .735, .201)
    trim(dark, east, 1.32, 1.453, .219, .443, .026, .019)
    trim(bronze, east, 1.32, 1.305, .229, .119, .039, .069)
    trim(roof, east, 1.32, 1.946, .115, .509, .045, .236)
    for y, h in ((.61, 1.22), (2.43, .97)):
        m.cyl(tin, point(east, 1.32, y, .085), .038, h, 9)
        for dy in (-.26, .26):
            trim(bronze, east, 1.32, y+dy, .07, .139, .029, .139)
    for radius, d, mat in ((.15, .231, dark), (.131, .258, tin), (.112, .28, bone)):
        for j in range(16):
            a, b = tau*j/16, tau*(j+1)/16
            p = point(east, 1.32+radius*cos(a), 1.682+radius*sin(a), d)
            q = point(east, 1.32+radius*cos(b), 1.682+radius*sin(b), d)
            m.tri(mat, point(east, 1.32, 1.682, d), q, p)
            m.quad(mat, p, q, (q[0]-.028, *q[1:]), (p[0]-.028, *p[1:]))
    trim(dark, east, 1.32, 1.718, .283, .121, .035, .012)
    m.beam(bronze, (7.79, 1.647, 1.30), (7.79, 1.684, 1.37), .012)
