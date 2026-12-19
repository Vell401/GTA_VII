"""Baylink route 07. Narrow, two-door low-floor midibus for the harbor service."""

from math import ceil, cos, hypot, pi, sin, sqrt, tau

from coachwork import ellipse, end_inset, end_surface, patch, stripe
from fittings import _driver, _GLYPHS, _steering
from geometry import clamp, divisions, lerp, samples, smooth


FRONT_DOOR = (-3.50, -2.41)
CENTER_DOOR = (.36, 1.51)
HEADER = -3.598
COWL = -3.858
TAIL = 3.925
WAIST = 1.065
WINDOW_TOP = 2.436
NAVY = "#174755"
TEAL = "#16898c"
GOLD = "#edba50"
PINSTRIPE = "#e9b64a"
IVORY = "#e7ece2"
FRAME = "#252e32"
SEAT = "#457e87"

SPEC = dict(
    external_fenders=True,
    id="baylink_shuttle", name="Baylink Shuttle", category="transit",
    length=7.94, width=2.108, height=3.045, radius=.418, tire=.218, track=1.790,
    axles=(-1.864, 2.300), clearance=.219, arch_radius=.475,
    rim=(10, .634, "steel"), rim_color="metal", arch_material="rubber",
    paint=IVORY, accent=TEAL, trim=SEAT, plate_text="BLK407",
    front_plate_y=.523, rear_plate_y=.527,
    # The shared canopy makes the windscreen. The saloon's window frames,
    # door apertures and roof are independent of the dropped boarding sills.
    roof="open", windshield_end=HEADER, wipers=False, seats=(), doors=(),
    deck_open=[(COWL, 3.870, 1.20)],
    body=[
        (-3.932, .962, 1.004, 1.031), (-3.848, .991, 1.024, 1.045),
        (-3.593, 1.011, 1.039, 1.056), (-3.535, 1.023, 1.022, 1.040),
        (-3.474, 1.029, .333, .340), (-3.450, 1.031, .307, .313),
        (-2.457, 1.040, .307, .313), (-2.422, 1.041, .327, .337),
        (-2.348, 1.044, 1.019, 1.037), (-1.864, 1.051, 1.027, 1.045),
        (-1.325, 1.042, 1.012, 1.030), (.289, 1.041, 1.012, 1.030),
        (.372, 1.041, .329, .337), (.397, 1.041, .307, .313),
        (1.477, 1.043, .307, .313), (1.503, 1.043, .330, .338),
        (1.584, 1.044, 1.014, 1.033), (2.300, 1.052, 1.029, 1.049),
        (2.971, 1.044, 1.016, 1.035), (3.641, 1.033, 1.011, 1.031),
        (3.830, 1.008, 1.004, 1.024), (TAIL, .974, .996, 1.020),
    ],
    cabin=[
        (COWL, 1.036, 1.052, .918, .918), (-3.841, 1.037, 1.138, .918, .923),
        (-3.801, 1.039, 1.405, .925, .928), (-3.705, 1.044, 1.968, .932, .933),
        (-3.624, 1.052, 2.383, .936, .934), (HEADER, 1.058, 2.431, .937, .933),
        (-3.318, 1.234, 2.665, .946, .952), (-2.98, 1.247, 2.728, .949, .962),
        (-1.861, 1.062, 2.776, .964, .970), (.31, 1.055, 2.779, .964, .970),
        (2.30, 1.068, 2.778, .966, .971), (3.623, 1.048, 2.729, .959, .962),
        (3.802, 1.032, 2.386, .939, .936), (3.870, 1.018, 1.034, .911, .911),
    ],
)


def _rect(left, bottom, right, top, radius):
    r = min(radius, (right - left) * .45, (top - bottom) * .45)
    return [(left + r, bottom), (right - r, bottom), (right, bottom + r),
            (right, top - r), (right - r, top), (left + r, top),
            (left, top - r), (left, bottom + r)]


def _ring(g, material, surface, outer, inner, depth_a, depth_b, outward):
    for i, a in enumerate(outer):
        j = (i + 1) % len(outer)
        b, c, d = outer[j], inner[i], inner[j]
        count = max(1, ceil(max(hypot(b[0]-a[0], b[1]-a[1]),
                                hypot(d[0]-c[0], d[1]-c[1])) / .28))
        p, q = surface(*a, depth_a), surface(*c, depth_b)
        for n in range(1, count + 1):
            t = n / count
            pp = surface(lerp(a[0], b[0], t), lerp(a[1], b[1], t), depth_a)
            qq = surface(lerp(c[0], d[0], t), lerp(c[1], d[1], t), depth_b)
            g.quad(material, p, pp, qq, q, outward)
            p, q = pp, qq


def _window(g, surface, outward, bounds, surround=FRAME, border=.039):
    a, lo, b, hi = bounds
    panel = _rect(a, lo, b, hi, 0)
    bead = _rect(a+border, lo+border, b-border, hi-border, .062)
    glass = _rect(a+border+.012, lo+border+.013, b-border-.012, hi-border-.013, .053)
    _ring(g, surround, surface, panel, bead, .003, .010, outward)
    _ring(g, "rubber", surface, bead, glass, .010, -.005, outward)
    patch(g, "glass", glass, surface, -.005, outward, max_step=.46)


def _side(g, side, z, y, gap=0):
    w, shoulder, _ = g.body(z)
    if y <= shoulder:
        return g.side_point(z, y, side, gap)
    rise = y - shoulder
    x = .94*w + .023*smooth(0, .28, rise) - .014*smooth(2.23, 2.72, y)
    front_blend = 1-smooth(HEADER, -3.507, z)
    if front_blend:
        base, top, _, _ = g.cabin(HEADER)
        t = clamp((y-base) / (top-.063-base))
        x = lerp(x, abs(g.cabin_side(HEADER, t)[0]), front_blend)
    zz = g.side_point(z, shoulder, side)[2]
    return side * (x+gap), y, zz


def _roof(g, z, u):
    end_roll = .027*(1-smooth(HEADER, -3.15, z)) + .030*smooth(3.43, TAIL, z)
    edge_y = 2.689 - end_roll
    x_edge, _, z_edge = _side(g, 1, z, edge_y)
    front_bow = (g.cabin_top(HEADER, 0)[2] - HEADER + .035) * (1-smooth(HEADER, -3.14, z))
    center_z = z + front_bow - .015*smooth(3.54, TAIL, z)
    return x_edge*u, edge_y+.089*(1-abs(u)**4.4), lerp(center_z, z_edge, u*u)


def _rows(g, z0, z1, step=.26):
    return divisions([z0, z1, *(z for z in g.body.z if z0 < z < z1)], step)


def _floor_clearance(z):
    offset = min(abs(z-a) for a in SPEC["axles"])
    radius = SPEC["arch_radius"]
    return SPEC["radius"] + sqrt(max(0, radius*radius-offset*offset)) + .032 if offset <= radius else .269


def _belt_top(z):
    return 1.026 + .012 * smooth(1.47, 3.33, z)


def _skirt_point(g, side, z, y, gap=0):
    # A coach skirt spans the low chassis rails opposite the boarding doors.
    # Its wheel-opening flange clears the stamped arch, then the upper edge
    # rolls in to meet the window sill.
    width, shoulder, _ = g.body(z)
    radial = min(hypot(z - axle, max(0, y - g.spec["radius"])) for axle in g.spec["axles"])
    flare = .010 * (1 - smooth(g.arch, g.arch + .16, radial))
    outer = width + .015 + flare - .004 * (1 - smooth(.269, .46, y))
    edge = _side(g, side, z, WAIST)
    half_width = lerp(outer, abs(edge[0]), smooth(_belt_top(z), WAIST, y))
    depth = g.side_point(z, min(y, shoulder), side)[2]
    return side * (half_width + gap), y, depth


def _livery(g, side, z0, z1):
    # The colors share edges on one structural panel. Fold its exposed ends
    # into the boarding jambs and turn its bottom flange onto the body.
    cuts = _rows(g, z0, z1, .14)
    for axle in SPEC["axles"]:
        r = SPEC["arch_radius"]
        cuts.extend(z for z in [axle-r-.008, axle+r+.008,
                                *(axle-r*cos(i*pi/24) for i in range(25))] if z0 < z < z1)
    materials = (TEAL, NAVY, "paint")
    previous = None
    previous_fold = None
    previous_trim = None
    for z in sorted(set(cuts)):
        lo = _floor_clearance(z)
        crest = .606 + .230*smooth(.20, 2.92, z) + .083*(1-smooth(-3.55, -1.60, z))
        high = _belt_top(z)
        heights = (lo, max(lo, crest), high, WAIST)
        current = [_skirt_point(g, side, z, y) for y in heights]
        fold = _side(g, side, z, lo)
        # A separate enamel molding leaves the dark panel full height above
        # the wheel arches on the clustered distance mesh.
        trim = [_skirt_point(g, side, z, y, .006) for y in (high - .042, high)]
        if previous:
            for n, material in enumerate(materials):
                g.quad(material, previous[n], current[n], current[n+1], previous[n+1], (side, 0, 0))
            g.quad("rubber", previous[0], previous_fold, fold, current[0], (0, -1, 0))
            g.quad(PINSTRIPE, previous_trim[0], trim[0], trim[1], previous_trim[1], (side, 0, 0))
        if z == z0 or z == z1:
            inner = [_side(g, side, z, y) for y in heights]
            for n, material in enumerate(materials):
                g.quad(material, current[n], inner[n], inner[n+1], current[n+1],
                       (0, 0, -1 if z == z0 else 1))
        previous, previous_fold, previous_trim = current, fold, trim


def _letters(g, word, cell_x, cell_y, surface, outward, material, gap=0):
    """Horizontal runs in a five-row transit blind, centered at local (0, 0)."""
    origin = -(4*len(word)-1)*cell_x/2
    for i, char in enumerate(word):
        for row, digit in enumerate(_GLYPHS.get(char, "")):
            bits = format(int(digit), "03b")
            for x in range(3):
                if bits[x] != "1" or (x and bits[x-1] == "1"):
                    continue
                end = x+1
                while end < 3 and bits[end] == "1":
                    end += 1
                a, b = origin+(4*i+x)*cell_x, origin+(4*i+end)*cell_x
                top = (2.5-row)*cell_y
                low = top-cell_y*.89
                g.quad(material, surface(a, low, gap), surface(b, low, gap),
                       surface(b, top, gap), surface(a, top, gap), outward)


def _fleet_mark(g, side):
    # Physical lettering reads left-to-right from each sidewalk.
    def at(x, y, gap):
        return _skirt_point(g, side, -.623-side*x, .805+y, gap)
    outward = (side, 0, 0)
    _letters(g, "BAYLINK", .036, .040, at, outward, IVORY, .005)
    # Two offset ferry wakes form the operator's mark.
    for dx, dy, mat in ((0, 0, GOLD), (.048, -.105, IVORY)):
        shape = [(-.831+dx, .104+dy), (-.628+dx, .104+dy), (-.528+dx, .015+dy),
                 (-.594+dx, .015+dy), (-.656+dx, .054+dy), (-.789+dx, .054+dy)]
        patch(g, mat, shape, at, .006, outward, max_step=.12)


def _door(g, a, b):
    center = (a+b)/2
    surface = lambda z, y, gap=0: _side(g, 1, z, y, gap)
    exterior = _rect(a, .309, b, WINDOW_TOP, 0)
    reveal = _rect(a+.030, .323, b-.030, WINDOW_TOP-.035, .024)
    _ring(g, FRAME, surface, exterior, reveal, .014, -.044, (1, 0, 0))
    for left, right in ((a+.030, center), (center, b-.030)):
        def leaf(z, y, gap=0):
            return surface(z, y, -.043-.034*clamp(1-abs(z-center)/((b-a)*.5))+gap)
        _window(g, leaf, (1, 0, 0), (left, 1.059, right, WINDOW_TOP-.034), border=.031)
        _window(g, leaf, (1, 0, 0), (left, .452, right, 1.059), border=.040)
        patch(g, "carbon", _rect(left, .322, right, .452, 0), leaf, .004, (1, 0, 0))
        z = (left+right)*.5
        # Inside each leaf the return of the yellow handrail is visible through the glazing.
        g.beam(GOLD, leaf(z, .834, -.074), leaf(z, 1.209, -.074), .012)
        for y in (.834, 1.209):
            g.beam("metal", leaf(z, y, -.074), leaf(z, y, -.009), .012)
    stripe(g, GOLD, [(a+.025,.335), (b-.025,.335)], .028, surface, .014, (1, 0, 0))
    stripe(g, "rubber", [(a+.036,WINDOW_TOP-.013), (b-.036,WINDOW_TOP-.013)],
           .039, surface, .017, (1, 0, 0))
    for z in (a+.114, b-.114):
        g.beam("metal", surface(z-.041, .436, -.035), surface(z+.041, .436, -.035), .012)
    button = b+.047
    g.cylinder("dark", surface(button,1.117,.009), surface(button,1.117,.026), .031, 12)
    g.cylinder(GOLD, surface(button,1.117,.027), surface(button,1.117,.030), .021, 12)


def _sidewalls(g, side):
    face = lambda z, y, gap=0: _side(g, side, z, y, gap)
    outward = (side, 0, 0)
    end_glass = 3.602
    if side == 1:
        sections = [(FRONT_DOOR[1], -1.284), (-1.284, -.425), (-.425, CENTER_DOOR[0]),
                    (CENTER_DOOR[1], 2.554), (2.554, end_glass)]
        for a, b in (FRONT_DOOR, CENTER_DOOR):
            _door(g, a, b)
        lower = [(HEADER, FRONT_DOOR[0]), (FRONT_DOOR[1], CENTER_DOOR[0]), (CENTER_DOOR[1], TAIL)]
    else:
        cuts = [HEADER, -2.407, -1.254, -.033, 1.182, 2.426, end_glass]
        sections = list(zip(cuts, cuts[1:]))
        lower = [(HEADER, TAIL)]
    for a, b in lower:
        _livery(g, side, a, b)
    for a, b in sections:
        _window(g, face, outward, (a, WAIST, b, WINDOW_TOP))
        if a > -2.50 and b-a > 1.02:
            stripe(g, FRAME, [(a+.04,2.178),(b-.04,2.178)], .026, face, .004, outward)
            stripe(g, "metal", [((a+b)*.5,2.184),((a+b)*.5,WINDOW_TOP-.042)],
                   .013, face, .007, outward)
    columns = [(end_glass, TAIL)]
    if side == 1:
        columns.append((HEADER, FRONT_DOOR[0]))
    for a, b in columns:
        patch(g, "paint", _rect(a, WAIST, b, WINDOW_TOP, 0), face, .002, outward, max_step=.22)
    zs = _rows(g, HEADER, TAIL)
    for a, b in zip(zs, zs[1:]):
        g.quad("paint", face(a,WINDOW_TOP), face(b,WINDOW_TOP),
               _roof(g,b,side), _roof(g,a,side), outward)
    stripe(g, NAVY, [(z,2.475) for z in zs], .045, face, .006, outward)
    _fleet_mark(g, side)
    for z in (-2.74, -.72, 1.76, 3.40):
        if side == 1 and FRONT_DOOR[0] < z < FRONT_DOOR[1]:
            continue
        g.box("dark", _skirt_point(g,side,z,.399,.006), (.018,.056,.104), .008)
        g.box("amber", _skirt_point(g,side,z,.399,.018), (.011,.032,.076), .005)


def _accessible_mark(g):
    def sign(x,y,gap=0):
        return _side(g, 1, 1.683-x, 1.231+y, .018+gap)
    outward = (1,0,0)
    # This decal is on the fixed pane next to the boarding ramp.
    patch(g, "#176289", _rect(-.095,-.103,.095,.103,.015), sign, 0, outward)
    circle = [(.046*cos(t), -.036+.047*sin(t)) for t in samples(.09*pi,1.90*pi,.24)]
    stripe(g, IVORY, circle, .012, sign, .003, outward)
    stripe(g, IVORY, [(-.006,.043),(-.004,-.012),(.030,-.014),(.055,-.052),(.071,-.046)],
           .013, sign, .003, outward)
    patch(g, IVORY, [(-.010+x,.070+y) for x,y in ellipse(.015,.015,10)], sign, .003, outward)


def _front(g):
    forward = (0,0,-1)
    face = end_surface(g, -1)
    patch(g, NAVY, _rect(-.898,.634,.898,.987,.095), face, .010, forward, max_step=.13)
    stripe(g, TEAL, [(-.876,.650),(-.62,.625),(0,.609),(.62,.625),(.876,.650)],
           .055, face, .020, forward)
    for side in (-1,1):
        f = end_surface(g,-1,side)
        head = [(-.174,-.086),(.105,-.095),(.166,-.063),(.179,.048),
                (.143,.108),(.007,.100),(-.175,.055),(-.195,.017)]
        end_inset(g,-1,side,.695,.794,head,[(.99,.98,.036,"carbon"),(.911,.831,.027,"metal")],
                  "dark", base_gap=.012)
        for cx,r in ((.621,.050),(.745,.064)):
            end_inset(g,-1,side,cx,.790,ellipse(r,r*.87,14),
                      [(.97,.97,.039,"chrome"),(.80,.80,.034,"metal")],"lamp", base_gap=.028)
        stripe(g,"lamp",[(.551,.829),(.693,.852),(.785,.850),(.818,.829)],
               .019,f,.043,forward)
        stripe(g,"amber",[(.825,.814),(.843,.794),(.843,.755)],.025,f,.043,forward)
    for end in (-1,1):
        f = end_surface(g,end)
        for a,b in ((-.899,-.213),(.213,.899)):
            outline = _rect(a,.344,b,.479,.051)
            patch(g,"rubber",outline,f,.033,(0,0,end),max_step=.12)
            stripe(g,"carbon",[(a+.046,.437),(b-.046,.437)],.027,f,.045,(0,0,end))
    # Two articulated bus wipers parked at the base of the windscreen.
    def pane(u,t):
        x,y,z = g.cabin_top(lerp(COWL,HEADER,t),u)
        return x,y,z-.016
    for pivot,left,right in ((.12,-.88,-.08),(.81,-.008,.806)):
        center = (left+right)/2
        for off in (-.018,.018):
            g.beam("dark",pane(pivot+off,.126),pane(center+.062+off,.278),.009)
        g.beam("rubber",pane(left,.298),pane(center,.264),.012)
        g.beam("rubber",pane(center,.264),pane(right,.236),.012)


def _destination(g):
    forward = (0,0,-1)
    def brow(u, v):
        lower = g.cabin_top(HEADER,u)
        upper = _roof(g,HEADER,u)
        return tuple(lerp(a,b,v) for a,b in zip(lower,upper))
    us = samples(-1,1,.12)
    for a,b in zip(us,us[1:]):
        g.quad("paint",brow(a,0),brow(b,0),brow(b,1),brow(a,1),forward)
    def f(x,y,gap):
        u = x / g.cabin(HEADER)[3]
        bottom, top = brow(u,0), brow(u,1)
        v = clamp((y-bottom[1])/(top[1]-bottom[1]))
        return x, y, lerp(bottom[2],top[2],v)-gap
    surround = _rect(-.835,2.445,.835,2.705,.055)
    blind = _rect(-.809,2.459,.809,2.686,.045)
    _ring(g,"rubber",f,surround,blind,.010,.025,forward)
    patch(g,"#202a2c",blind,f,.025,forward,max_step=.17)
    _letters(g,"07 HARBOR",.0395,.033,lambda x,y,d:f(-x,2.570+y,d),forward,"amber",.033)
    for side in (-1,1):
        for z0,z1 in zip(g.cabin.z[:5],g.cabin.z[1:6]):
            g.quad("paint",g.side_point(z0,g.body(z0)[1],side),
                   g.side_point(z1,g.body(z1)[1],side),g.cabin_side(z1,0,side),
                   g.cabin_side(z0,0,side),(side,1,0))
            for lo,hi in ((0,.45),(.45,.90),(.90,1)):
                g.quad(FRAME,g.cabin_side(z0,lo,side,.004),g.cabin_side(z1,lo,side,.004),
                       g.cabin_side(z1,hi,side,.004),g.cabin_side(z0,hi,side,.004),(side,0,0))


def _tail(g):
    end = (0,0,1)
    def face(x,y,gap=0):
        half = _roof(g, TAIL, 1)[0]
        u = clamp(x/half,-1,1)
        roof_z = _roof(g, TAIL, u)[2]
        z = g.end_point(1,x,y)[2]
        return x,y,lerp(z,roof_z,smooth(1.0,2.62,y))+gap
    half,_,_ = _roof(g,TAIL,1)
    opening = _rect(-.712,1.548,.712,2.381,.101)
    frame = _rect(-.743,1.519,.743,2.414,.119)
    _ring(g,"paint",face,_rect(-half,1.000,half,2.578,0),frame,.001,.010,end)
    _ring(g,"rubber",face,frame,opening,.010,-.005,end)
    patch(g,"glass",opening,face,-.005,end,max_step=.34)
    us = samples(-1,1,.14)
    for a,b in zip(us,us[1:]):
        g.quad("paint",face(a*half,2.578,.001),face(b*half,2.578,.001),
               _roof(g,TAIL,b),_roof(g,TAIL,a),end)
    patch(g,NAVY,_rect(-.661,.711,.661,1.388,.074),face,.014,end,max_step=.15)
    for i in range(6):
        y = .820+i*.083
        stripe(g,"dark",[(-.547,y),(-.454,y+.013),(.454,y+.013),(.547,y)],.049,face,.021,end)
        stripe(g,TEAL,[(-.527,y+.011),(-.449,y+.025),(.449,y+.025),(.527,y+.011)],
               .013,face,.032,end)
    for side in (-1,1):
        f = lambda x,y,d=0:face(side*x,y,d)
        lamp = _rect(.736,.713,.868,1.417,.050)
        patch(g,FRAME,lamp,f,.026,end)
        for y,material in ((.788,"reverse_lens"),(.915,"amber"),(1.066,"brake"),(1.231,"brake")):
            patch(g,material,_rect(.759,y,.845,y+.078,.024),f,.034,end)
    stripe(g,"brake",[(-.171,2.469),(.171,2.469)],.031,face,.016,end)
    rear_blind = _rect(-.552,2.089,-.308,2.290,.020)
    patch(g,FRAME,rear_blind,face,.003,end)
    _letters(g,"07",.022,.025,lambda x,y,d:face(-.430+x,2.189+y,d),end,"amber",.012)


def _roof_equipment(g):
    zs = _rows(g,HEADER,TAIL,.40)
    us = (-1,-.95,-.82,-.55,0,.55,.82,.95,1)
    for a,b in zip(zs,zs[1:]):
        for u,v in zip(us,us[1:]):
            p,q,r,s = _roof(g,a,u),_roof(g,b,u),_roof(g,b,v),_roof(g,a,v)
            g.quad("paint",p,q,r,s,(0,1,0))
            g.quad("#d6d9cd",*( (x,y-.032,z) for x,y,z in (p,q,r,s) ),(0,-1,0))
    g.loft("rubber",[(-.643,.422,2.738,2.802),(-.426,.628,2.738,2.806),
                     (1.665,.628,2.738,2.806),(1.904,.497,2.738,2.796)])
    g.loft(IVORY,[(-.652,.420,2.772,2.826),(-.519,.565,2.780,2.944),
                  (-.325,.647,2.785,3.020),(1.593,.647,2.785,3.020),
                  (1.789,.615,2.785,2.983),(1.925,.510,2.772,2.867)])
    for side in (-1,1):
        for i in range(9):
            g.box(FRAME,(side*.647,2.900,-.216+i*.197),(.009,.066,.136),.004)
    for z in (.156,.982):
        g.cylinder(FRAME,(0,3.017,z),(0,3.029,z),.284,24)
        for r in (.105,.182,.258):
            for i in range(20):
                a,b = tau*i/20,tau*(i+1)/20
                g.cylinder("metal",(r*cos(a),3.035,z+r*sin(a)),(r*cos(b),3.035,z+r*sin(b)),.0045,5)
        for i in range(3):
            a = i*pi/3
            g.beam("carbon",(-.275*cos(a),3.041,z-.275*sin(a)),(.275*cos(a),3.041,z+.275*sin(a)),.004)


def _chair(g, x, z, cushion_y, driver=False):
    # Continuous molded pan and back. The open slot is the passenger handhold.
    width = .188 if not driver else .220
    sections = [(-.222,-.023,.88),(-.202,.024,1.0),(-.115,.037,1.0),(.049,.003,.98),
                (.122,.031,.92),(.154,.187,.88),(.197,.391,.99),
                (.209,.457,.99),(.215,.506,.95),(.219,.543,.83)]
    us = (-1,-.79,-.39,.39,.79,1)
    def v(i,u,back):
        dz,dy,w = sections[i]
        bend = (abs(u)**2)*.027
        return (x+u*w*width,cushion_y+dy+bend*(1-smooth(.06,.25,dy))-.027*back,
                z+dz-bend*smooth(.03,.25,dy)+.036*back)
    for i in range(len(sections)-1):
        for j,(u,w) in enumerate(zip(us,us[1:])):
            if i==7 and j==2:
                continue
            for back in (False,True):
                mat = "leather" if driver else NAVY if back or j in (0,4) or i>=7 else SEAT
                n = (0,-1,1) if back else (0,1,-1)
                g.quad(mat,v(i,u,back),v(i,w,back),v(i+1,w,back),v(i+1,u,back),n)
        for s in (-1,1):
            g.quad(NAVY,v(i,s,False),v(i,s,True),v(i+1,s,True),v(i+1,s,False),(s,0,0))
    for edge,n in ((0,(0,0,-1)),(len(sections)-1,(0,1,0))):
        for u,w in zip(us,us[1:]):
            g.quad(NAVY,v(edge,u,False),v(edge,w,False),v(edge,w,True),v(edge,u,True),n)
    for i,n in ((7,(0,1,0)),(8,(0,-1,0))):
        g.quad("metal",v(i,-.39,False),v(i,.39,False),v(i,.39,True),v(i,-.39,True),n)
    for u in (-.39,.39):
        g.quad("metal",v(7,u,False),v(8,u,False),v(8,u,True),v(7,u,True),(-u,0,0))


def _saloon_grade(z):
    return .323 + .136 * clamp((z - 1.53) / .34) + .080 * clamp((z - 1.87) / .25)


def _wheelbox_height(g, z):
    dz = min(abs(z - axle) for axle in g.spec["axles"])
    span = g.arch + .024
    floor = _saloon_grade(z)
    if dz > span + 1e-7:
        return floor
    radius = g.spec["radius"]
    # Allow for tread rotation, sidewall width at steering lock and full bump.
    crown = hypot(radius, g.spec["tire"] * .52) + .022
    return max(floor, radius * 1.27 + crown * sqrt(max(0, 1 - (dz / span) ** 2)))


def _saloon_floor(g):
    front, rear = g.spec["axles"]
    span = g.arch + .024
    bounds = (-3.778, front - span, front + span, rear - span, rear + span, 3.824)
    for start, end, axle in zip(bounds, bounds[1:], (None, front, None, rear, None)):
        cuts = [start, end, *(z for z in (*g.body.z, 1.53, 1.87, 2.12) if start < z < end)]
        if axle is not None:
            cuts.extend(axle - span * cos(i * pi / 20) for i in range(1, 20))
        stations = divisions(cuts, .40)
        previous = None
        for z in stations:
            floor = _saloon_grade(z)
            # The front tubs follow the steering sweep. A wider aisle opens
            # behind them, through the wheelchair bay and between the rear tubs.
            aisle = lerp(.485, .713, smooth(front + span, rear - span, z))
            top = _wheelbox_height(g, z) if axle is not None else floor
            bevel = min(.020, top - floor)
            width = abs(g.side_point(z, top)[0]) - .022
            cross_section = ((aisle, floor), (aisle, top - bevel), (aisle + bevel, top), (width, top))
            rows = {side: [(side * x, y, z) for x, y in cross_section] for side in (-1, 1)}
            if previous:
                g.quad("#6b7270", previous[-1][0], previous[1][0], rows[1][0], rows[-1][0], (0, 1, 0))
                for side, row in rows.items():
                    old = previous[side]
                    if axle is not None:
                        g.quad("carbon", old[0], row[0], row[1], old[1], (-side, 0, 0))
                        g.quad("carbon", old[1], row[1], row[2], old[2], (-side, 1, 0))
                    g.quad("carbon" if axle is not None else "#6b7270",
                           old[2], row[2], row[3], old[3], (0, 1, 0))
            if axle is not None and z in (stations[0], stations[-1]) and top > floor:
                facing = (0, 0, -1 if z == stations[0] else 1)
                edge = abs(g.side_point(z, floor)[0]) - .022
                for side, row in rows.items():
                    heel = (side * edge, floor, z)
                    for a, b in zip(row, row[1:]):
                        g.tri("carbon", heel, a, b, facing)
            previous = rows


def _saloon(g):
    _saloon_floor(g)
    for a,b in (FRONT_DOOR,CENTER_DOOR):
        g.box("metal",(.553,.3225,(a+b)/2),(.774,.013,b-a-.096))
        for z in (a+.077,b-.077):
            g.box(GOLD,(.557,.332,z),(.734,.006,.022))
    for side,zrows in ((-1,(-1.956,-1.171,-.385,1.780,2.553,3.330)),
                       (1,(-1.862,-1.063,-.261,1.918,2.690,3.419))):
        for z in zrows:
            axle = min(g.spec["axles"], key=lambda a: abs(z - a))
            high = z > 1.49 or abs(z - axle) < .64
            # Mount the frame to the wheelbox where it lies under the seat.
            top = _wheelbox_height(g, clamp(axle, z - .23, z + .26))
            y = max(.980 if high else .799, top + .105)
            xs = (-.739,-.334) if side<0 else (.737,)
            for x in xs:
                _chair(g,x,z,y)
            g.box("carbon",(side*.645,y-.069,z+.038),(.631 if side<0 else .459,.055,.173))
            g.beam("metal",(side*.776,_wheelbox_height(g,z+.11),z+.11),(side*.521,y-.081,z+.046),.022)
    # Folded tip-up seats leave the opposing wheelchair bay and aisle clear.
    for z in (.37,.86):
        g.box(NAVY,(-.918,.974,z),(.078,.452,.422),.031)
        g.box(SEAT,(-.868,.978,z),(.032,.346,.348),.013)
    for side in (-1,1):
        x=side*.525
        g.beam(GOLD,(x,2.102,-2.490),(x,2.102,3.290),.018)
        for z in (-2.466,-.686,1.561,3.218):
            g.beam("metal",(x,2.102,z),(x,2.722,z),.015)
    for x,z in ((.504,-2.493),(-.890,1.262),(.529,1.567)):
        g.beam(GOLD,(x,.333,z),(x,2.106,z),.023)
    # Front boarding platform, dashboard and real driver at the left of the aisle.
    driver_z=-3.061
    _chair(g,-.524,driver_z,.933,True)
    g.box("carbon",(-.524,.677,driver_z),(.351,.488,.313),.031)
    g.box("leather",(-.457,1.121,-3.576),(.931,.206,.417),.073)
    g.box(FRAME,(-.515,1.233,-3.545),(.488,.101,.212),.036)
    _steering(g,-.524,1.246,-3.382,.201)
    _driver(g,SPEC,-.524,driver_z,1.246,-3.382)
    g.beam(GOLD,(.207,.332,-3.012),(.207,2.389,-3.012),.023)
    g.box(NAVY,(.207,1.119,-3.026),(.183,.270,.130),.024)
    g.box("#83b7b2",(.207,1.158,-3.099),(.123,.091,.012),.005)


def detail(g):
    _front(g)
    _destination(g)
    _tail(g)
    _roof_equipment(g)
    for side in (-1,1):
        _sidewalls(g,side)
    _accessible_mark(g)
    _saloon(g)


_FAR_EAVES = (-1., -.81, -.765, -.5, 0., .5, .765, .81, 1.)
_FAR_SILL_LEVELS = (WAIST, 1.116, 2.162, 2.192, 2.385, WINDOW_TOP, 2.452, 2.498)


def _far_windows(g, side):
    """Glazing, its posts and the door leaves tile the same continuous side."""
    if side == 1:
        ends = (HEADER, *FRONT_DOOR, -1.284, -.425, *CENTER_DOOR, 2.554, 3.602, TAIL)
    else:
        ends = (HEADER, -2.407, -1.254, -.033, 1.182, 2.426, 3.602, TAIL)
    stations = []
    normal = (side, 0, 0)
    for a, b in zip(ends, ends[1:]):
        door = side == 1 and (a, b) in (FRONT_DOOR, CENTER_DOOR)
        post = a == 3.602 or (side == 1 and a == HEADER)
        mid = (a + b) / 2
        columns = [a, b] if post else [a, a + .048, b - .048, b]
        if door:
            columns[2:2] = [mid - .035, mid + .035]
        levels = ((.290, .350, .453, .496, 1.018) if door else ()) + _FAR_SILL_LEVELS
        stations.extend(columns[:-1])
        previous = None
        for i, z in enumerate(columns):
            inset = 0.
            if door and a < z < b:
                inset = -.043 - .034 * (1 - abs(z - mid) / ((b - a) * .5))
            row = []
            for y in levels:
                seal = clamp((WINDOW_TOP - y) / .051) * clamp((y - .29) / .060)
                row.append(_side(g, side, z, y, inset * seal))
            row.append(_roof(g, z, side))
            if previous:
                jamb = post or i in (1, len(columns) - 1) or (door and i == 3)
                for j, y in enumerate(levels):
                    if y >= WINDOW_TOP:
                        material = NAVY if y == 2.452 else "paint"
                    elif post:
                        material = "paint"
                    elif y == .290:
                        material = GOLD
                    elif y == .350:
                        material = "carbon"
                    elif jamb or y in (.453, 1.018, WAIST, 2.385):
                        material = FRAME
                    elif y == 2.162 and not door and a > -2.50 and b - a > 1.02:
                        material = FRAME
                    else:
                        material = "glass"
                    g.quad(material, previous[j], row[j], row[j + 1], previous[j + 1], normal)
            previous = row
    return stations + [TAIL]


def _far_skirt(g, side, a, b, windows):
    from geometry import stitch_rows

    cuts = {a, b, *(z for z in g.body.z if a < z < b)}
    for axle in g.spec["axles"]:
        r = g.arch
        arc = [axle - r * cos(i * pi / 12) for i in range(13)]
        cuts.update(z for z in [axle - r - .008, *arc, axle + r + .008] if a < z < b)
    normal = (side, 0, 0)
    rolled = (side * .52, .854, 0)
    top_edge = []
    previous = None
    for z in sorted(cuts):
        foot = _floor_clearance(z)
        crest = .606 + .230 * smooth(.20, 2.92, z) + .083 * (1 - smooth(-3.55, -1.60, z))
        top = _belt_top(z)
        ys = (foot, max(foot, crest), top - .042, top)
        row = [_side(g, side, z, foot)] + [_skirt_point(g, side, z, y) for y in ys]
        top_edge.append((z, row[-1], rolled))
        if previous:
            for j, mat in enumerate(("rubber", TEAL, NAVY, PINSTRIPE)):
                outward = normal if j else (0, -1, 0)
                g.quad(mat, previous[j], row[j], row[j + 1], previous[j + 1], outward)
        if z in (a, b):
            # Turn into the door jamb or the end fascia at the very same seam.
            inward = [_side(g, side, z, y) for y in ys]
            for j, mat in enumerate((TEAL, NAVY, PINSTRIPE)):
                g.quad(mat, row[j + 1], inward[j], inward[j + 1], row[j + 2],
                       (0, 0, -1 if z == a else 1))
            g.tri("paint", row[-1], inward[-1], _side(g, side, z, WAIST), (0, 0, -1 if z == a else 1))
        previous = row
    sill = [(z, _side(g, side, z, WAIST), rolled) for z in windows if a <= z <= b]
    stitch_rows(g, "paint", rolled, top_edge, sill)


def _far_roof(g, windows):
    from geometry import stitch_rows, unit

    spine = (HEADER, -3.50, -3.14, -1.864, .36, 2.30, 3.43, 3.81, TAIL)
    previous = None
    for u in _FAR_EAVES:
        stations = windows[int(u)] if abs(u) == 1 else spine
        normal = unit((.40 * u * abs(u) ** 2.4, 1, 0))
        row = [(z, _roof(g, z, u), normal) for z in stations]
        if previous:
            stitch_rows(g, "paint", (0, 1, 0), previous, row)
        previous = row

    pod = ((-.652, .420, 2.772, 2.826), (-.519, .565, 2.780, 2.944),
           (-.325, .647, 2.785, 3.020), (1.593, .647, 2.785, 3.020),
           (1.789, .615, 2.785, 2.983), (1.925, .510, 2.772, 2.867))
    section = ((-.87, 0.), (.87, 0.), (1., .20), (1., .74),
               (.83, 1.), (-.83, 1.), (-1., .74), (-1., .20))
    previous = None
    for z, half, low, high in pod:
        row = [(x * half, lerp(low, high, y), z) for x, y in section]
        if previous:
            for i, (x, y) in enumerate(section):
                j = (i + 1) % len(section)
                q, t = section[j]
                g.quad(IVORY, previous[i], row[i], row[j], previous[j], (t - y, x - q, 0))
        if z == pod[0][0] or z == pod[-1][0]:
            for i in range(1, len(row) - 1):
                g.tri(IVORY, row[0], row[i], row[i + 1], (0, 0, -1 if z < 0 else 1))
        previous = row
    for side in (-1, 1):
        for i in range(5):
            z = -.22 + .35 * i
            x = side * .648
            g.quad(FRAME, (x, 2.864, z), (x, 2.864, z + .24),
                   (x, 2.932, z + .24), (x, 2.932, z), (side, 0, 0))
    for z in (.156, .982):
        g.cylinder(FRAME, (0, 3.020, z), (0, 3.045, z), .277, 10)


def _far_nose(g):
    from fittings import _mirror_layout
    from geometry import _roof_stations

    forward = (0, 0, -1)
    face = end_surface(g, -1)
    patch(g, NAVY, _rect(-.898, .634, .898, .987, .090), face, .016, forward, max_step=.36)
    stripe(g, TEAL, [(-.876,.650),(-.62,.625),(0,.609),(.62,.625),(.876,.650)],
           .055, face, .024, forward, max_step=.35)
    for side in (-1, 1):
        f = end_surface(g, -1, side)
        patch(g, FRAME, _rect(.509, .702, .863, .891, .048), f, .037, forward, max_step=.24)
        for x, r in ((.621, .05), (.745, .064)):
            patch(g, "lamp", [(x+dx, .790+dy) for dx,dy in ellipse(r, .87*r, 8)],
                  f, .044, forward, max_step=.20)
        stripe(g, "lamp", [(.54,.828),(.70,.854),(.805,.842)], .020, f, .045, forward, max_step=.24)
        stripe(g, "amber", [(.831,.823),(.847,.800),(.846,.749)], .026, f, .046, forward)
    station, (x, y, z), w, h = _mirror_layout(g)
    windshield = _roof_stations(g, True)
    for side in (-1, 1):
        for a, b in zip(windshield, windshield[1:]):
            g.quad(FRAME, g.side_point(a, g.body(a)[1], side), g.side_point(b, g.body(b)[1], side),
                   g.cabin_top(b, side), g.cabin_top(a, side), (side, 0, 0))
        g.cylinder("dark", g.side_point(station, g.body(station)[1]-.04, side),
                   (side*x, y-h*.45, z), .023, 5)
        g.ellipsoid("paint", (side*x,y,z), (w,h,.067), 8, 4)

    def screen_edge(u):
        # Match the four transverse spans of the shared distant windscreen.
        n = min(3, max(0, int((u + 1) * 2)))
        a = -1.0 + n * .5
        p, q = g.cabin_top(HEADER, a), g.cabin_top(HEADER, a + .5)
        return tuple(lerp(x, y, clamp((u - a) * 2)) for x, y in zip(p, q))
    # Turn the foot of the screen down behind the scuttle. Its swept edge
    # can sit forward of the short deck when viewed head-on.
    foot = [g.cabin_top(COWL, u) for u in (-1., -.5, 0., .5, 1.)]
    for a, b in zip(foot, foot[1:]):
        g.quad("rubber", (a[0], a[1]-.080, a[2]+.080), (b[0], b[1]-.080, b[2]+.080),
               b, a, forward)
    for a, b in zip(_FAR_EAVES, _FAR_EAVES[1:]):
        g.quad("paint", screen_edge(a), screen_edge(b), _roof(g,HEADER,b), _roof(g,HEADER,a), forward)
    def blind(x, y, gap):
        u = x / g.cabin(HEADER)[3]
        lo, hi = screen_edge(u), _roof(g, HEADER, u)
        return x, y, lerp(lo[2], hi[2], clamp((y-lo[1])/(hi[1]-lo[1]))) - gap
    patch(g, FRAME, _rect(-.825,2.447,.825,2.699,.044), blind, .025, forward, max_step=.32)
    _letters(g, "07 HARBOR", .0395, .033, lambda x,y,d: blind(-x,2.570+y,d), forward, "amber", .035)


def _far_tail(g):
    facing = (0, 0, 1)
    def face(x, y, gap=0):
        if y <= g.body(TAIL)[1]:
            return g.end_point(1, x, y, gap)
        edge = _side(g, 1, TAIL, y)
        u = clamp(x / edge[0], -1, 1)
        center = lerp(g.end_point(1, 0, y)[2], _roof(g,TAIL,0)[2], smooth(1.,2.62,y))
        return x, y, lerp(center, edge[2], u*u) + gap
    levels = sorted({*_FAR_SILL_LEVELS, 1.518, 1.548, 2.380, 2.412})
    for a, b in zip(_FAR_EAVES, _FAR_EAVES[1:]):
        previous = [g.deck_point(TAIL, u*g.body(TAIL)[0]*.94) for u in (a, b)]
        for y in levels:
            half = _side(g, 1, TAIL, y)[0]
            row = [face(u*half, y) for u in (a, b)]
            m = abs((a+b)*.5)
            if 1.548 < y <= 2.380 and m < .765:
                mat = "glass"
            elif 1.518 < y <= 2.412 and m < .81:
                mat = FRAME
            else:
                mat = "paint"
            g.quad(mat, previous[0], previous[1], row[1], row[0], facing)
            previous = row
        g.quad("paint", previous[0], previous[1], _roof(g,TAIL,b), _roof(g,TAIL,a), facing)
    patch(g, NAVY, _rect(-.661,.711,.661,1.388,.074), face, .018, facing, max_step=.31)
    for y in (.84, .98, 1.12, 1.26):
        stripe(g, FRAME, [(-.535,y), (0,y+.013), (.535,y)], .045, face, .029, facing, max_step=.32)
    for side in (-1, 1):
        f = lambda x, y, gap: face(side*x, y, gap)
        patch(g, FRAME, _rect(.736,.713,.868,1.417,.035), f, .030, facing, max_step=.27)
        for y, mat in ((.788,"reverse_lens"),(.915,"amber"),(1.066,"brake"),(1.231,"brake")):
            patch(g, mat, _rect(.756,y,.848,y+.082,.020), f, .042, facing, max_step=.20)
    stripe(g, "brake", [(-.171,2.469),(.171,2.469)], .034, face, .021, facing, max_step=.35)
    patch(g, FRAME, _rect(-.552,2.089,-.308,2.290,.020), face, .012, facing, max_step=.27)
    _letters(g, "07", .022, .025, lambda x,y,d: face(-.430+x,2.189+y,d), facing, "amber", .022)


def distant(g):
    windows = {}
    for side in (-1, 1):
        windows[side] = _far_windows(g, side)
        skirts = ((HEADER, TAIL),) if side < 0 else (
            (HEADER, FRONT_DOOR[0]), (FRONT_DOOR[1], CENTER_DOOR[0]), (CENTER_DOOR[1], TAIL))
        for a, b in skirts:
            _far_skirt(g, side, a, b, windows[side])
        _fleet_mark(g, side)
    _far_roof(g, windows)
    _far_nose(g)
    _far_tail(g)
    for end, y in ((-1, g.spec["front_plate_y"]), (1, g.spec["rear_plate_y"])):
        face = end_surface(g, end)
        patch(g, "plate", _rect(-.153,y-.073,.153,y+.073,.008), face, .028, (0,0,end), max_step=.30)
        for a, b in ((-.899,-.213),(.213,.899)):
            patch(g, "rubber", _rect(a,.344,b,.479,.048), face, .036, (0,0,end), max_step=.32)
