"""Ocean Line 714, a bidirectional three-car straddle-beam train for Cabrillo.

Local +Y is up. The leading cab faces -Z. The rail's running surface lies
85 mm above the model origin, the conductor guide is 680 mm below it.
"""
from math import cos, sin, tau, pi, hypot
from geometry import Profile, add, sub, mul, unit, cross, lerp, smooth, samples, divisions, parametric
from coachwork import patch, stripe, ellipse

SPEC = dict(id="ocean_line_train", paint="#edf0de", name="Ocean Line 714")
PITCH = 10.05
END = 4.88
TANGENT = -3.20
FLOOR = .965
JAMB = .905
SILL = 1.625
EAVE = 2.96
DOOR_TOP = 3.095
ROOF = 3.36
IVORY = "#e7e5d7"
ALLOY = "#95a8a9"
SEAL = "#19242a"
SHADOW = "#0e1a20"
TURQUOISE = "#3eb5a5"
UP, DOWN, FORWARD = (0, 1, 0), (0, -1, 0), (0, 0, -1)
SIDES = (-1, 1)
# Height, half beam and longitudinal projection from the centre of the cab car.
# The knuckle below the optical clusters and the rake of the panoramic screen
# are separate pieces of the same cubic. The roof rolls into its own crown.
SECTION = Profile([
    (.165, 1.028, 4.526), (.205, 1.133, 4.604), (.29, 1.227, 4.677),
    (.438, 1.296, 4.739), (.615, 1.335, 4.770), (.745, 1.342, 4.796),
    (.795, 1.339, 4.806), (.831, 1.329, 4.819), (.869, 1.350, 4.844),
    (.921, 1.362, 4.879), (1.084, 1.370, 4.928), (1.289, 1.377, 4.939),
    (1.475, 1.381, 4.911), (1.567, 1.384, 4.870), (SILL, 1.379, 4.832),
    (1.776, 1.375, 4.786), (2.064, 1.370, 4.689), (2.40, 1.353, 4.521),
    (2.736, 1.334, 4.296), (EAVE, 1.310, 4.121), (DOOR_TOP, 1.282, 4.006),
    (3.17, 1.263, 3.929), (3.242, 1.227, 3.835), (3.31, 1.169, 3.739),
    (ROOF, 1.089, 3.656)
])
# Physical running edges of the lower side bands, expressed in side station Z.
# A low wave rises towards the wheel fairing, rolls down to the doors and rises
# again at the cab. The two accent lines are part of the skin, never decals.
WAVE = Profile([(-3.2, 1.115), (-2.60, 1.063), (-1.24, .971), (0, .967),
                (1.33, .970), (2.55, .996), (3.87, 1.197), (4.88, 1.211)])


def rounded(a, lo, b, hi, radius, steps=4):
    result = []
    for i, (x, y) in enumerate(((b-radius, lo+radius), (b-radius, hi-radius),
                                (a+radius, hi-radius), (a+radius, lo+radius))):
        for j in range(steps+1):
            t = (i-1 + j/steps)*pi/2
            result.append((x + radius*cos(t), y + radius*sin(t)))
    return result


def tube(g, mat, path, r, segments=7):
    """Sweep a circular extrusion, sharing the rings at bends in a handrail."""
    previous = None
    for i, p in enumerate(path):
        axis = unit(sub(path[min(i+1, len(path)-1)], path[max(i-1, 0)]))
        if previous is None:
            ref = UP if abs(axis[1]) < .8 else FORWARD
            normal = unit(cross(axis, ref))
        normal = unit(sub(normal, mul(axis, sum(a*b for a, b in zip(axis, normal)))))
        binormal = cross(axis, normal)
        ring = [add(mul(normal, cos(tau*k/segments)), mul(binormal, sin(tau*k/segments)))
                for k in range(segments)]
        row = [(add(p, mul(n, r)), n) for n in ring]
        if previous:
            for j in range(segments):
                pts, ns = zip(previous[j-1], previous[j], row[j], row[j-1])
                g.quad(mat, *pts, add(ns[0], ns[2]), ns)
        previous = row


def side(s, z, y, gap=0):
    return s*(SECTION(y)[0] + gap - .189*smooth(4.642, END, abs(z))), y, z


def nose(a, y, gap=0):
    """A continuous wrap from the port tangent around the tip to starboard."""
    w, reach = SECTION(y)
    sa, ca = sin(a), cos(a)
    return (w+gap)*sa, y, TANGENT-(reach+TANGENT+gap)*ca*(1+.32*sa*sa)


def skin(g, surface, toward, cols, cab=False, under_door=False):
    """Make all boundaries coincident, including gold stripe to quarter panel."""
    def accent(u):
        if cab:
            return 1.115 - .189*(1-smooth(.25, 1.57, abs(u)))
        return WAVE(u)[0]
    # End the skirt on the outer face of the threshold.
    levels = [(None, .165), ("rubber", .205), ("petrol", .29), ("petrol", .438),
              ("tide", .615), ("tide", .745), ("tide", .795), ("petrol", .831),
              ("tide", .869)]
    if under_door:
        levels.extend([("tide", .903), ("dark", .956)])
    else:
        levels.extend([("tide", lambda u: accent(u)-.042),
                       ("petrol", lambda u: accent(u)-.018),
                       ("gold", lambda u: accent(u)+.016),
                       ("paint", 1.256), ("paint", 1.475), ("paint", 1.567), ("paint", SILL)])
    for (_, low), (mat, high) in zip(levels, levels[1:]):
        def pos(u, v):
            y = lerp(low(u) if callable(low) else low, high(u) if callable(high) else high, v)
            return surface(u, y)
        parametric(g, mat, cols, (0, 1), pos, toward)


def window(g, surface, outward, a, b, lo=SILL, hi=EAVE, radius=.124, margin=.066,
           depth=.085, frame="lacquer", step=.45):
    """Punched opening with a stepped outside bezel and a returned inner reveal."""
    # Adjacent loops have the same topology. Inside the opening the glass follows
    # the curved skin in horizontal strips, including the corner arcs.
    def contour(inset, r):
        return rounded(a+inset, lo+inset, b-inset, hi-inset, r)
    panel = contour(0, 0)
    moulding = contour(margin, radius)
    pane = contour(margin+.021, radius-.019)
    liner = contour(margin+.035, radius-.026)
    def ring(poly, inner, gap0, gap1, mat, direction):
        for i in range(len(poly)):
            def edge(p, t, gap):
                return surface(lerp(p[i-1][0], p[i][0], t), lerp(p[i-1][1], p[i][1], t), gap)
            dist = max(hypot(p[i][0]-p[i-1][0], p[i][1]-p[i-1][1]) for p in (poly, inner))
            cuts = samples(0, 1, min(1., step/max(dist, .001)))
            for t, u in zip(cuts, cuts[1:]):
                g.quad(mat, edge(poly, t, gap0), edge(poly, u, gap0),
                       edge(inner, u, gap1), edge(inner, t, gap1), direction)
    ring(panel, moulding, 0, .006, frame, outward)
    ring(moulding, pane, .006, -.013, "rubber", outward)
    inv = mul(outward, -1)
    ring(panel, liner, -depth, -depth-.006, IVORY, inv)
    ring(liner, pane, -depth-.006, -.013, ALLOY, inv)
    left = pane[15:20][::-1] + pane[10:15][::-1]
    right = pane[0:10]
    # Lower-left quadrant is ordered left to bottom, upper-left top to left.
    for p, q, r, t in zip(left, left[1:], right, right[1:]):
        def pos(u, v):
            return surface(lerp(lerp(p[0], q[0], v), lerp(r[0], t[0], v), u),
                           lerp(p[1], q[1], v), -.013)
        parametric(g, "glass", samples(0, 1, step/(b-a)),
                   samples(0, 1, min(1., step/max(.001, q[1]-p[1]))), pos, outward)


def roof(g, cab, start):
    # The crown continues across the entire nose, meeting the same curved edge
    # as the last row of the painted shoulders.
    def cap(a, z):
        x, y, zz = nose(a, ROOF) if cab and z == TANGENT else side(1, z, ROOF)
        if cab and z == TANGENT:
            return x, y, zz
        return x*sin(a), y+.117*cos(a)**2, z
    arcs = samples(-pi/2, pi/2, pi/28)
    rows = [start, start+.34, 4.624, *samples(4.642, END, .04)]
    for left, right in zip(rows, rows[1:]):
        def point(a, t):
            p = add(mul(cap(a, left), 1-t), mul(cap(a, right), t))
            if cab and left == TANGENT:
                return add(p, (0, .117*cos(a)**2*t*(1-t), 0))
            return p
        parametric(g, "paint", arcs, (0, .25, .50, .75, 1) if left == start else (0, 1), point, UP)
    for s in SIDES:
        g.box("metal", (s*.804, 3.417, .704), (.052, .044, 7.129), .012)
        for z in (-2.6, -.2, 2.1, 4.13):
            g.box("dark", (s*.804, 3.423, z), (.065, .049, .105), .009)
        for z in (-2.43, -.75, .91, 2.56, 4.17):
            stripe(g, ALLOY, [(a, z) for a in samples(0, pi/2, .14)], .009,
                   lambda a, zz, gap: add(cap(s*a, zz), (0, gap, 0)), .005, UP)
    # A low-profile heat exchanger with two fans, return-air louvres and a
    # removable side plenum. These protrude only 15 cm above the crown.
    g.loft("petrol", [(-1.75, .408, 3.44, 3.499), (-1.51, .694, 3.432, 3.563),
                      (-1.33, .736, 3.424, 3.576), (1.33, .736, 3.424, 3.576),
                      (1.51, .694, 3.432, 3.563), (1.75, .408, 3.44, 3.499)])
    g.loft(IVORY, [(-1.61, .512, 3.49, 3.522), (-1.36, .697, 3.532, 3.609),
                   (-1.12, .710, 3.543, 3.615), (1.12, .710, 3.543, 3.615),
                   (1.36, .697, 3.532, 3.609), (1.61, .512, 3.49, 3.522)])
    for s in SIDES:
        z = s*.681
        def disc(mat, y, r):
            g.cylinder(mat, (0, y-.014, z), (0, y, z), r, 26)
        disc("metal", 3.619, .467)
        disc("rubber", 3.625, .432)
        for i in range(9):
            a = tau*i/9
            def vane(t, r, h):
                return r*sin(a+t), 3.627+h, z+r*cos(a+t)
            g.quad(ALLOY, vane(-.21, .09, 0), vane(.03, .408, 0),
                   vane(.38, .386, .009), vane(.17, .09, .009), UP)
        disc("metal", 3.642, .095)
        for r in (.19, .29, .385):
            tube(g, "dark", [(r*cos(a), 3.641, z+r*sin(a)) for a in samples(0, tau, .24)], .009, 4)
        for i in range(3):
            a = i*pi/3
            g.beam("metal", (-.439*cos(a), 3.645, z-.439*sin(a)),
                   (.439*cos(a), 3.645, z+.439*sin(a)), .009)
        for x in (-.552, .552):
            g.box("dark", (x, 3.61, z), (.108, .018, .964))
            for i in range(11):
                g.box(ALLOY, (x, 3.622, z-.438+.0876*i), (.121, .012, .036))
    g.loft("metal", [(2.19, .222, 3.447, 3.51), (2.28, .425, 3.44, 3.541),
                     (3.566, .425, 3.44, 3.541), (3.66, .222, 3.447, 3.510)])
    for n in range(10):
        g.box("dark", (0, 3.541, 2.43+.106*n), (.569, .012, .046))



def cab_screen(a, h, gap=0):
    # Raise the outer corners above the lamps, then let the upper edge taper
    # towards the destination blind. Frame, gasket and glass use this same warp.
    lift = .182*smooth(.28, 1.42, abs(a))*(1-smooth(SILL, 2.329, h))
    brow = -.092*(1-smooth(.5, 1.26, abs(a)))*smooth(2.56, EAVE, h)
    return nose(a, h + lift + brow, gap)


def front(g):
    for s in SIDES:
        toward = (s, 0, -1)
        cols = samples(0, s*pi/2, .068)
        skin(g, nose, toward, cols, cab=True)
        for h, stop, mat in ((SILL, 2.327, "lacquer"), (2.327, EAVE, "lacquer")):
            # Frit along the corners of the wraparound glass.
            parametric(g, mat, samples(s*1.382, s*pi/2, .057), samples(h, stop, .13),
                       cab_screen, toward)
            parametric(g, "dark", samples(s*1.382, s*pi/2, .057), samples(h, stop, .13),
                       lambda a, y: cab_screen(a, y, -.085), (-s, 0, 1))
        parametric(g, "lacquer", cols, (0, 1),
                   lambda a, t: nose(a, lerp(SILL, cab_screen(a, SILL)[1], t)), toward)
        parametric(g, "lacquer", cols, (0, .56, 1),
                   lambda a, t: nose(a, lerp(cab_screen(a, EAVE)[1], 3.116, t)), toward)
        parametric(g, "paint", cols, [3.116, 3.17, 3.242, 3.31, ROOF], nose, toward)
        parametric(g, "dark", cols, [FLOOR, 1.257, 1.47, 1.61, 1.79],
                   lambda a, y: nose(a, y, -.085), (-s, 0, 1))
        parametric(g, "dark", cols, [2.83, 3.031, 3.202],
                   lambda a, y: nose(a, y, -.085), (-s, 0, 1))
        for a, b in zip(cols, cols[1:]):
            g.tri("dark", (0, .165, TANGENT), nose(a, .165), nose(b, .165), DOWN)
            g.tri("floor", (0, FLOOR, TANGENT), nose(a, FLOOR, -.048), nose(b, FLOOR, -.048), UP)
            g.tri(IVORY, (0, 3.133, TANGENT), nose(a, 3.133), nose(b, 3.133), DOWN)
        bevel = [(.027, 1.469), (.409, 1.517), (.775, 1.607), (1.019, 1.667), (1.33, 1.691)]
        def surf(a, y, gap=0):
            return nose(s*a, y, gap)
        # Haunched cheek and the inked recess for three individual projectors.
        brow = [(.189, 1.376), (.269, 1.410), (.713, 1.574), (1.026, 1.638),
                (1.335, 1.663), (1.232, 1.567), (.963, 1.380), (.776, 1.242),
                (.682, 1.230), (.395, 1.301)]
        patch(g, "lacquer", brow, surf, .014, toward, max_step=.078)
        stripe(g, "metal", brow, .017, surf, .021, toward, max_step=.046, closed=True)
        stripe(g, ALLOY, bevel, .009, surf, .008, toward, max_step=.047)
        for a, y, r in ((.539, 1.378, .047), (.669, 1.403, .068), (.811, 1.463, .057)):
            for gap, factor, mat in ((.022, 1.16, "metal"), (.032, 1., SHADOW), (.036, .74, "#689ba7")):
                patch(g, mat, [(a+dx, y+dy) for dx, dy in ellipse(r*.8*factor, r*factor, 16)],
                      surf, gap, toward, max_step=.1)
        stripe(g, "amber", [(1.029, 1.531), (1.093, 1.566), (1.214, 1.603)],
               .026, surf, .025, toward)
        # Two submerged intakes echo the shape of the lights. The body line
        # flows around their lower tips and across the undertray.
        port = [(.328, .614), (.515, .723), (.917, .796), (1.135, .797),
                (1.07, .619), (.819, .408), (.576, .389), (.365, .468)]
        patch(g, SHADOW, port, surf, .011, toward, max_step=.094)
        stripe(g, "petrol", port, .027, surf, .018, toward, max_step=.06, closed=True)
        for n in range(3):
            y = .477+n*.077
            stripe(g, "#4c6c72", [(.459, y+.018), (.666, y+.016), (.836+n*.044, y+.062)],
                   .021, surf, .027, toward, max_step=.06)
        stripe(g, "metal", [(0, .268), (.406, .264), (.814, .287), (1.123, .349),
                            (1.391, .472)], .028, surf, .012, toward, max_step=.05)
        # Nose door, toe guard, seams, flush rescue latch and running number.
        stripe(g, "dark", [(0, 1.024), (.174, 1.024), (.233, 1.052), (.341, 1.171),
                          (.586, 1.209), (1.051, 1.146), (1.284, .976), (1.412, .722),
                          (1.526, .314)], .011, surf, .008, toward, max_step=.056)
        stripe(g, "dark", [(.21, .398), (.258, .451), (.258, .682), (.216, .727)],
               .012, surf, .008, toward)
        stripe(g, "dark", [(0, .727), (.216, .727)], .011, surf, .008, toward)
        stripe(g, "dark", [(0, .398), (.21, .398)], .011, surf, .008, toward)
        for y in (.469, .667):
            g.ellipsoid("metal", surf(.197, y, .012), (.021, .021, .012), 8, 4)
    window(g, cab_screen, FORWARD, -1.382, 1.382, radius=.185, margin=.055, step=.073)
    # Amber LED matrix recessed into the gloss black cap above the windscreen.
    g.sign("terminal", lambda u, v: nose(.551-1.102*u, 3.086-.184*v, .013), FORWARD, 21, 4)
    g.sign("fleet", lambda u, v: nose(.151-.302*u, .631-.141*v, .013), FORWARD, 8, 2)
    # An enamel medallion and the rising twin tide marks of the Ocean Line.
    for r, mat, depth in ((.134, "metal", .012), (.119, "petrol", .021)):
        patch(g, mat, [(u, 1.308+v) for u, v in ellipse(r*.81, r, 32)], nose, depth, FORWARD)
    for h, mat in ((1.281, "gold"), (1.34, "opal")):
        patch(g, mat, [(.075, h-.018), (-.018, h-.018), (-.075, h+.018), (.018, h+.018)],
              nose, .03, FORWARD)
    for s in SIDES:
        def wp(u, y, d):
            return nose(s*u, y, d)
        pivot = wp(.743, 1.735, .022)
        g.cylinder("dark", pivot, wp(.743, 1.735, .096), .038)
        tube(g, "dark", [wp(u, y, .083) for u, y in ((.743, 1.735), (.64, 1.818), (.527, 1.854),
                                                   (.371, 1.861), (.31, 1.884))], .014)
        tube(g, "rubber", [wp(u, 1.935-.16*u, .029) for u in samples(.048, .618, .057)], .014)
        g.beam("metal", wp(.31, 1.884, .082), wp(.31, 1.884, .025), .016)


def running_lights(g):
    for s in SIDES:
        def surf(a, y, gap):
            return nose(s*a, y, gap)
        toward = (s, 0, -1)
        stripe(g, "lamp", [(.242, 1.383), (.402, 1.434), (.711, 1.546), (1.024, 1.608),
                           (1.253, 1.628)], .032, surf, .035, toward, max_step=.045)
        stripe(g, "lamp", [(.939, 1.398), (.797, 1.294), (.752, 1.274), (.661, 1.275)],
               .021, surf, .032, toward, max_step=.049)
        for a, y, r in ((.539, 1.378, .047), (.669, 1.403, .068), (.811, 1.463, .057)):
            patch(g, "lamp", [(a+dx, y+dy) for dx, dy in ellipse(r*.43, r*.52, 16)],
                  surf, .044, toward)


def flank(g, s, cab):
    start = TANGENT if cab else -END
    def exterior(z, y, depth=0):
        return side(s, z, y, depth)
    toward = (s, 0, 0)
    full = divisions([start, min(-3.2, start) if cab else -4.64, -JAMB, JAMB, 4.64, END], .55)
    for sign in SIDES:
        if sign == -1 and cab:
            continue
        full.extend(sign*z for z in samples(4.642, END, .04))
    full = sorted(set(full))
    # A thin reflected line in the gutter separates the belt from the crown.
    for mat, heights in (("lacquer", [DOOR_TOP, 3.141]), ("metal", [3.141, 3.164]),
                         ("paint", [3.164, 3.195, 3.242, 3.31, ROOF])):
        parametric(g, mat, full, heights, exterior, toward)
    for a, b in ((start, -JAMB), (-JAMB, JAMB), (JAMB, END)):
        boarding = a == -JAMB
        cols = [z for z in full if a <= z <= b]
        cols.extend(z for z in divisions(WAVE.z, .19) if a < z < b)
        cols = sorted(set(cols))
        skin(g, exterior, toward, cols, under_door=boarding)
        if boarding:
            continue
        parametric(g, "lacquer", cols, [EAVE, DOOR_TOP], exterior, toward)
        parametric(g, IVORY, cols, [FLOOR, 1.29, 1.55, SILL],
                   lambda z, h: exterior(z, h, -.085), (-s, 0, 0))
        parametric(g, IVORY, cols, [EAVE, 3.143], lambda z, h: exterior(z, h, -.085), (-s, 0, 0))
        # Two passenger bays per side, one larger observation bay by the cab.
        if a == TANGENT:
            cuts = [TANGENT, -.985]
        elif b < 0:
            cuts = [-4.656, -2.812, -.985]
        else:
            cuts = [.985, 2.812, 4.656]
        for x, y in zip(cuts, cuts[1:]):
            window(g, exterior, toward, x, y, step=.39)
        for x, y in ((a, cuts[0]), (cuts[-1], b)):
            if x == y:
                continue
            for depth, mat, out in ((0, "lacquer", toward), (-.085, IVORY, (-s, 0, 0))):
                parametric(g, mat, samples(x, y, .04), [SILL, 1.96, 2.49, 2.756, EAVE],
                           lambda z, h: exterior(z, h, depth), out)
        # Service doors and flush quarter-turn fasteners live in the skirts,
        # directly opposite the traction/brake assembly.
        for z in (a+.16, (a+b)/2, b-.16):
            stripe(g, "petrol", [(z, .357), (z, .779)], .012, exterior, .009, toward)
        z = (a+b)/2
        if z > 0 or not cab:
            panel = rounded(z-.69, .386, z+.69, .745, .05)
            stripe(g, "petrol", panel, .015, exterior, .008, toward, closed=True)
            for i in range(4):
                h = .46 + .072*i
                stripe(g, "lacquer", [(z-.534, h), (z+.534, h)], .034, exterior, .013, toward)
                stripe(g, TURQUOISE, [(z-.534, h+.016), (z+.534, h+.016)], .008, exterior, .019, toward)
            for dz in (-.619, .619):
                g.cylinder("metal", exterior(z+dz, .645, .001), exterior(z+dz, .645, .017), .023, 8)
            # Directional strokes over the wave on the tail of each car.
            for i in range(3):
                zz = (1 if z > 0 else -1)*(abs(z)+.804+.21*i)
                h = WAVE(zz)[0]+.112
                patch(g, "tide" if i < 2 else "gold", [(zz-.153, h), (zz-.047, h),
                      (zz+.150, h+.18), (zz+.044, h+.18)], exterior, .012, toward, max_step=.15)
        # Divisions align with the passenger pillars and the window seals.
        for z in cuts[1:-1]:
            stripe(g, ALLOY, [(z, .872), (z, SILL)], .009, exterior, .008, toward)
            stripe(g, ALLOY, [(z, 3.165), (z, ROOF)], .01, exterior, .01, toward, max_step=.026)
        if a < 0:
            g.sign("line", lambda u, v: exterior(-2.083-s*1.659*(u-.5), 1.458-.207*v, .013),
                   toward, 7, 2)
        else:
            g.sign("fleet", lambda u, v: exterior(4.112-s*.54*(u-.5), .751-.18*v, .012), toward, 2)
    # Fixed jamb returns with recessed door tracks, step and tactile nosing.
    for k in SIDES:
        z = k*JAMB
        for h, stop in ((.952, SILL), (SILL, 2.45), (2.45, EAVE), (EAVE, DOOR_TOP)):
            g.quad("rubber", exterior(z, h, -.093), exterior(z, h), exterior(z, stop),
                   exterior(z, stop, -.093), (0, 0, -k))
        g.box("petrol", (s*1.352, 2.029, z), (.093, 2.137, .077), .012)
        g.box("gold", (s*1.291, 2.018, z), (.038, 2.094, .036))
    g.box("metal", (s*1.347, .918, 0), (.24, .093, 1.819), .012)
    g.box("gold", (s*1.428, .967, 0), (.062, .007, 1.755))
    for i in range(3):
        g.box("rubber", (s*(1.312+.032*i), .966, 0), (.014, .005, 1.776))
    g.box("lacquer", (s*1.343, 3.133, 0), (.175, .104, 3.656), .022)
    g.box("metal", (s*1.399, 3.196, 0), (.102, .052, 3.754), .014)
    g.box("petrol", (s*1.365, 3.202, 0), (.184, .226, 1.641), .035)
    g.sign("terminal", lambda u, v: (s*1.462, 3.288-.176*v, -s*1.482*(u-.5)), toward)
    for k in SIDES:
        g.box("opal", (s*1.431, 3.135, k*.980), (.02, .032, .207))


def shell(g, cab):
    start = TANGENT if cab else -END
    if cab:
        front(g)
    roof(g, cab, start)
    for s in SIDES:
        flank(g, s, cab)
    for end in ([1] if cab else SIDES):
        z = end*END
        for a, b in zip(SECTION.z, SECTION.z[1:]):
            g.quad("petrol" if a < 1.6 else "lacquer", side(1, z, a), side(-1, z, a),
                   side(-1, z, b), side(1, z, b), (0, 0, end))
        w = side(1, z, ROOF)[0]
        for x, xx in zip(samples(-1, 1, .1), samples(-1, 1, .1)[1:]):
            g.quad("paint", (w*x, ROOF, z), (w*xx, ROOF, z), (w*xx, ROOF+.117*(1-xx*xx), z),
                   (w*x, ROOF+.117*(1-x*x), z), (0, 0, end))
    # Leave an open wheel well around both pairs of running tyres.
    for s in SIDES:
        for lo, hi in ((start, -3.722), (-1.875, 1.875), (3.722, END)):
            if lo < hi:
                g.box("dark", (s*.464, .277, (lo+hi)/2), (.928, .204, hi-lo))
        for z0, z1 in zip([start, 4.641], [4.641, END]):
            g.quad("dark", side(s, z0, .165), side(s, z1, .165), (s*.812, .165, z1),
                   (s*.812, .165, z0), DOWN)
    deck_start = max(start, -4.64)
    g.box("dark", (0, .812, (deck_start+4.64)/2), (2.609, .242, 4.64-deck_start))



def leaf(g, wing):
    """Right-side leaf. A half turn places the same tooling on the left side."""
    w = .452
    def surf(z, y, d=0):
        return .032+d, y, z
    out = (1, 0, 0)
    window(g, surf, out, -w, w, 1.382, 3.037, radius=.139, margin=.088,
           depth=.064, frame="tide", step=.9)
    g.box("tide", (0, 1.182, 0), (.064, .411, .904), .008)
    g.box("tide", (0, 3.054, 0), (.064, .047, .904), .009)
    for k in SIDES:
        z = k*(w-.021)
        g.box("rubber", (0, 2.025, z), (.078, 2.107, .042), .009)
        if k == -wing:
            for s in SIDES:
                g.box("gold", (s*.034, 2.021, z-k*.067), (.009, 2.039, .026))
    for s in SIDES:
        g.box("petrol", (s*.033, 1.063, 0), (.008, .155, .813))
        g.box("metal", (s*.036, 1.003, 0), (.008, .039, .807))
        g.box("gold", (s*.036, 1.141, 0), (.008, .028, .812))
        g.box("lacquer", (s*.034, 1.467, 0), (.008, .142, .647), .003)
        g.sign("clear", lambda u, v: (s*.041, 1.519-.105*v, -s*.567*(u-.5)), (s, 0, 0))
        for dz in (-.039, .039):
            def face(z, y, gap):
                return s*(.032+gap), y, z
            stripe(g, IVORY, [(dz-wing*.031, 1.244), (dz+wing*.033, 1.281), (dz-wing*.031, 1.318)],
                   .024, face, .008, (s, 0, 0))
    # A boxed jamb extends over the glass. Its controls are recessed, with the
    # inside button flush so it slides past the outer face of the carriage.
    z = -.312 * wing
    g.box("petrol", (0, 1.935, z), (.066, .247, .164), .019)
    for mat, depth, r in (("dark", .036, .081), ("metal", .043, .070), ("opal", .049, .053)):
        g.cylinder(mat, (0, 1.935, z), (depth, 1.935, z), r, 16)
    g.box("petrol", (.051, 1.935, z), (.004, .046, .011))
    for k in SIDES:
        stripe(g, "petrol", [(z+k*.017, 1.911), (z+k*.036, 1.935), (z+k*.017, 1.959)],
               .008, surf, .021, out)


def bogie(g):
    """Two pneumatic running axles and paired upper and lower guide rollers."""
    for k in SIDES:
        z = k*.51
        g.cylinder("metal", (-.861, .385, z), (.861, .385, z), .088)
        for s in SIDES:
            g.cylinder("rubber", (s*.033, .385, z), (s*.308, .385, z), .30, 24)
            g.cylinder("carbon", (s*.308, .385, z), (s*.351, .385, z), .203, 16)
            g.cylinder("metal", (s*.351, .385, z), (s*.395, .385, z), .12)
            # Clear Northspan's side plank (-.252 through -.082). The lower
            # contact band runs proud of Cabrillo's concrete at +/-491 mm.
            for y, r, contact, half in ((-.369, .171, .485, .084), (-.680, .19, .491, .091)):
                x = s*(contact+r)
                g.cylinder("rubber", (x, y-half, z), (x, y+half, z), r, 18)
                g.cylinder("metal", (x, y-half-.012, z), (x, y+half+.012, z), r*.64, 12)
                g.cylinder("carbon", (x, y-.151, z), (x, y+.151, z), .062, 10)
            for y in (-.835, -.519, -.214):
                g.box("carbon", (s*.805, y, z), (.373, .081, .179), .021)
                g.cylinder("metal", (s*.68, y-.059, z), (s*.68, y-.032, z), .057, 6)
            g.box("#384952", (s*.902, -.117, z), (.109, 1.477, .227), .034)
            for y in (-.704, -.306, .048):
                g.cylinder("metal", (s*.946, y, z), (s*.981, y, z), .047, 6)
    for s in SIDES:
        g.box("dark", (s*.715, .375, 0), (.341, .548, 1.786), .043)
        g.box("carbon", (s*.918, -.096, 0), (.159, .186, 1.393), .032)
        g.box("dark", (s*.857, -.619, 0), (.152, .136, .938), .018)
        # Diagonal torque links and a serviceable shroud over the brake pack.
        for k in SIDES:
            g.beam("metal", (s*.941, -.70, k*.521), (s*.933, -.149, k*.127), .05)
            g.cylinder("carbon", (s*.918, -.70, k*.521), (s*.985, -.70, k*.521), .084, 10)
            g.cylinder("metal", (s*.981, -.70, k*.521), (s*.997, -.70, k*.521), .035, 6)
        g.box("petrol", (s*.951, -.275, 0), (.093, .349, .608), .042)
        g.box("gold", (s*1., -.214, 0), (.012, .037, .472))
        for i in range(4):
            g.box("dark", (s*1., -.351, -.167+i*.107), (.012, .085, .047))
        tube(g, "rubber", [(s*.757, -.124, -.719), (s*.636, -.154, -.436),
                           (s*.613, -.30, 0), (s*.694, -.545, .161)], .026)


def gangway(g):
    """Closed bellows between the cars. The end bulkheads are integral doors."""
    for i in range(14):
        z = -.148 + i*.296/14
        r = 1.012 if i % 2 else 1.106
        inner = rounded(-r, .584-r+.99, r, 2.178+r, .153, 3)
        layer = [(x, y, z) for x, y in inner]
        if i:
            for k in range(len(layer)):
                x, y, _ = layer[k]
                g.quad("rubber" if i%2 else "dark", previous[k-1], previous[k],
                       layer[k], layer[k-1], (x, y-1.855, 0))
        previous = layer
    for s in SIDES:
        g.box("carbon", (0, 1.85, .139*s), (2.265, 2.818, .055), .026)
        g.box("metal", (s*1.123, 1.854, 0), (.049, .173, .338), .01)
        tube(g, "rubber", [(s*1.14, 1.491, -.166), (s*1.223, 1.378, -.085),
                           (s*1.226, 1.357, 0), (s*1.223, 1.378, .085), (s*1.14, 1.491, .166)], .024)
    g.box("dark", (0, .364, 0), (.724, .341, .48), .04)



def bucket(g, side, z, priority):
    """The pan and back share one bent plywood shell with a woven insert."""
    # X, Y, half width, transverse bolster rise. Normals point into the aisle.
    profile = [(.633, 1.314, .204, .004), (.625, 1.357, .213, .012),
               (.661, 1.403, .228, .015), (.723, 1.421, .238, .021),
               (.944, 1.392, .238, .027), (1.020, 1.409, .227, .027),
               (1.063, 1.452, .226, .029), (1.09, 1.583, .223, .031),
               (1.148, 1.841, .230, .027), (1.16, 1.899, .226, .014),
               (1.178, 1.933, .202, .004), (1.220, 1.947, .177, 0)]
    rows = []
    for i, (x, y, w, rise) in enumerate(profile):
        a, b = profile[max(i-1, 0)], profile[min(i+1, len(profile)-1)]
        normal = unit((side*(a[1]-b[1]), b[0]-a[0], 0))
        row = []
        for t in (-1, -.90, -.67, 0, .67, .90, 1):
            lift = rise*abs(t)**3 - .016*abs(t)**26
            n = unit(add(normal, (0, 0, .58*t**25-.2*t**3)))
            row.append((add((side*x, y, z+w*t), mul(normal, lift)), n))
        rows.append(row)
    for i, (a, b) in enumerate(zip(rows, rows[1:])):
        for j in range(len(a)-1):
            mat = "priority" if priority else "seat"
            if j in (0, 5) or i in (0, 10):
                mat = "petrol"
            pts, ns = zip(a[j], b[j], b[j+1], a[j+1])
            g.quad(mat, *pts, add(ns[0], ns[2]), ns)
        for k, idx in ((-1, 0), (1, -1)):
            def shell(p):
                return add(p, (side*.069, -.061, 0))
            g.quad("oak", a[idx][0], b[idx][0], shell(b[idx][0]), shell(a[idx][0]), (0, 0, k))
        g.quad("oak", shell(a[0][0]), shell(a[-1][0]), shell(b[-1][0]), shell(b[0][0]),
               mul(a[3][1], -1))
    for k, row in ((-1, rows[0]), (1, rows[-1])):
        for a, b in zip(row, row[1:]):
            g.quad("oak", a[0], b[0], shell(b[0]), shell(a[0]), (side*k, k, 0))
    # Contrast piping just beneath the top seam.
    g.quad("gold" if priority else TURQUOISE,
           (side*1.142, 1.857, z-.124), (side*1.142, 1.857, z+.124),
           (side*1.146, 1.877, z+.124), (side*1.146, 1.877, z-.124), (-side, 0, 0))


def bench(g, s, end, short):
    count = 3 if short else 5
    first = 1.659 if short else 1.791
    z0, z1 = first-.279, first+(count-1)*.497+.279
    center = end*(z0+z1)/2
    for i in range(count):
        bucket(g, s, end*(first+i*.497), i == 0 and not short)
    # Cantilevered support carrying separate seats. Toe room below the front lip.
    g.box("petrol", (s*1.135, 1.121, center), (.297, .316, z1-z0), .022)
    g.box("metal", (s*.952, 1.276, center), (.543, .081, z1-z0), .013)
    g.box("dark", (s*.69, 1.305, center), (.072, .077, z1-z0), .013)
    g.box("opal", (s*.911, 1.213, center), (.094, .024, z1-z0-.124))
    for k in (z0, z1):
        z = end*k
        g.box("dark", (s*.906, 1.238, z), (.401, .125, .087))
        g.beam("metal", (s*1.185, 1.54, z), (s*1.054, 1.628, z), .025)
        tube(g, "metal", [(s*1.15, 1.637, z), (s*.711, 1.637, z), (s*.647, 1.616, z),
                          (s*.619, 1.558, z), (s*.619, 1.353, z), (s*.654, 1.306, z),
                          (s*.744, 1.271, z)], .021)
        g.box("oak", (s*.856, 1.645, z), (.391, .052, .063), .016)
        if k == z0:
            # Glass divider at the end of the priority seats, returned at waist
            # height to keep the full entrance clear of the vertical grab pole.
            g.quad("glass", (s*.627, 1.36, z), (s*1.203, 1.36, z),
                   (s*1.19, 2.158, z), (s*.627, 2.019, z), (0, 0, -end))
            tube(g, "metal", [(s*1.189, 1.639, z), (s*1.189, 2.116, z),
                              (s*1.177, 2.162, z), (s*1.131, 2.164, z),
                              (s*.632, 2.024, z), (s*.611, 1.98, z)], .019)
            g.box("petrol", (s*1.188, 1.654, z), (.111, .078, .076), .016)
            tube(g, "gold", [(s*.619, FLOOR, z), (s*.619, 2.481, z),
                             (s*.618, 2.676, z), (s*.605, 2.729, z),
                             (s*.560, 2.773, z), (s*.556, 3.085, z)], .022, 10)
            for y in (.976, 1.317, 2.015, 2.79, 3.07):
                g.cylinder("metal", (s*.619 if y < 2.1 else s*.556, y-.018, z),
                           (s*.619 if y < 2.1 else s*.556, y+.018, z), .036, 8)
    # Overhead strap rail. Triangle mouldings have no sharp corner at the wrist.
    g.cylinder("metal", (s*.556, 2.79, end*(z0-.16)), (s*.556, 2.79, end*(z1+.1)), .021)
    for k in (z0+.628, z1-.149):
        z = end*k
        g.beam("metal", (s*.556, 2.787, z), (s*.795, 3.142, z), .018)
        g.box("metal", (s*.787, 3.117, z), (.101, .049, .091), .008)
        g.box("dark", (s*.556, 2.797, z), (.058, .07, .065), .008)
    for i in range(count-1):
        x, z = s*.556, end*(first+.141+i*.552)
        g.box("dark", (x, 2.734, z), (.027, .147, .039))
        g.cylinder("petrol", (x, 2.79, z-.032), (x, 2.79, z+.032), .036, 8)
        points = [(x, y, z+dz) for dz, y in ((0, 2.664), (.029, 2.648), (.083, 2.553), (.081, 2.523),
                                              (.063, 2.510), (-.063, 2.510), (-.081, 2.523), (-.083, 2.553),
                                              (-.029, 2.648), (0, 2.664))]
        tube(g, "gold", points, .013, 6)


def end_wall(g, end):
    z = end*4.671
    g.box(IVORY, (0, 2.046, z), (2.415, 2.163, .095))
    g.box("petrol", (0, 1.282, z-end*.074), (2.575, .626, .037))
    g.box("metal", (0, 1.586, z-end*.1), (2.515, .053, .023))
    g.box("dark", (0, 1.961, z-end*.097), (1.008, 1.996, .056), .024)
    g.box("tide", (0, 1.968, z-end*.126), (.921, 1.959, .046), .018)
    g.box("metal", (0, 1.082, z-end*.149), (.897, .152, .014))
    g.box("lacquer", (0, 2.211, z-end*.154), (.766, .989, .022), .014)
    art = "market" if end < 0 else "harbor"
    g.sign(art, lambda u, v: (end*.698*(.5-u), 2.629-.796*v, z-end*.169), (0, 0, -end))
    # Contrasting roller pull at the waist of the service hatch.
    handle_z = z-end*.205
    tube(g, "metal", [(-.298, 1.446, z-end*.133), (-.298, 1.446, handle_z),
                      (-.298, 1.688, handle_z), (-.298, 1.688, z-end*.133)], .018)
    for s in SIDES:
        g.box("oak", (s*.889, 2.334, z-end*.068), (.696, 1.406, .043), .018)
        g.box("metal", (s*.886, 2.431, z-end*.102), (.546, .329, .042), .019)
        for i in range(7):
            g.box("dark", (s*.886, 2.326+i*.037, z-end*.128), (.439, .018, .014))
        g.box("petrol", (s*.886, 1.918, z-end*.112), (.346, .315, .049), .012)
        for y in (1.859, 1.974):
            g.cylinder("dark", (s*.928, y, z-end*.133), (s*.928, y, z-end*.159), .043, 10)
            g.cylinder("opal" if y > 1.9 else "amber", (s*.928, y, z-end*.155),
                       (s*.928, y, z-end*.171), .028, 10)
        g.box("lamp", (s*.878, 2.906, z-end*.107), (.532, .041, .024))


def cab_partition(g):
    z = -3.067
    # Open sight line from the saloon to the controls. Both partitions and door
    # are glazed above the waist, with a slim instrument rail across the top.
    g.box("petrol", (0, 1.25, z), (2.56, .575, .093), .016)
    g.box("metal", (0, 1.547, z), (2.57, .042, .09))
    g.box("lacquer", (0, 2.967, z), (2.401, .302, .087))
    g.sign("map", lambda u, v: (1.368*(u-.5), 3.089-.251*v, z+.048), (0, 0, 1))
    for x in (-1.229, -.834, .023, 1.229):
        g.box("metal", (x, 2.18, z), (.047, 1.321, .071), .017)
    g.quad("glass", (-1.242, 1.554, z), (1.242, 1.554, z),
           (1.242, 2.827, z), (-1.242, 2.827, z), (0, 0, 1))
    g.box("tide", (-.41, 1.252, z), (.841, .558, .102), .018)
    g.box("metal", (-.064, 1.709, z+.023), (.032, .224, .104), .013)


def driving_position(g):
    cab_partition(g)
    x, z = -.43, -3.679
    # Pneumatic seat base, slide and rake-adjustable back. The player's eye is
    # 181 mm ahead of the cushion centre in the 714's seated driving position.
    g.cylinder("dark", (x, FLOOR, z), (x, 1.376, z), .105)
    g.box("metal", (x, 1.016, z), (.478, .098, .551), .032)
    for i in range(5):
        h = 1.14+i*.046
        g.cylinder("rubber", (x, h, z), (x, h+.036, z), .145, 10)
    g.box("petrol", (x, 1.396, z), (.531, .104, .587), .037)
    g.box("seat", (x, 1.483, z), (.515, .134, .527), .057)
    g.box("petrol", (x, 1.878, z+.281), (.568, .879, .113), .049)
    g.box("seat", (x, 1.872, z+.206), (.499, .719, .123), .049)
    g.box("leather", (x, 2.312, z+.232), (.383, .222, .166), .08)
    for s in SIDES:
        g.box("leather", (x+s*.248, 1.857, z+.176), (.081, .661, .196), .037)
        g.beam("metal", (x+s*.298, 1.572, z+.17), (x+s*.298, 1.720, z+.17), .029)
        g.box("dark", (x+s*.298, 1.716, z), (.069, .084, .447), .026)
    # Moulded binnacle. Sweep into the lower corners of the curved windscreen.
    def dash(u, v):
        a = u*1.205
        front = nose(a, 1.762, -.119)
        rear = (1.189*u, 1.753, -4.003+.276*u*u)
        return add(mul(front, 1-v), mul(rear, v))
    parametric(g, "carbon", samples(-1, 1, .067), [0, 1], dash, UP)
    for a, b in zip(samples(-1, 1, .08), samples(-1, 1, .08)[1:]):
        p, q = dash(a, 1), dash(b, 1)
        g.quad("petrol", p, q, add(q, (0, -.214, -.063)), add(p, (0, -.214, -.063)), (0, 0, 1))
    for s in SIDES:
        g.box("dark", (s*.861, 1.318, -3.983), (.399, .702, .428), .044)
        g.box("metal", (s*.856, 1.406, -3.758), (.318, .441, .021))
    g.box("dark", (-.414, 1.954, -4.437), (.604, .411, .107), .026)
    for i in range(5):
        g.box("metal", (-.414, 1.81+i*.048, -4.495), (.414, .012, .018))
    def screen(u, v, depth=0):
        return -.414+.533*(u-.5), 2.166-.117*v, -4.377+.064*v+depth
    for pad, mat, d in ((.043, "carbon", 0), (.024, "metal", .004), (.012, SHADOW, .008)):
        # Dimensions are in metres, compensated for the panel's aspect ratio.
        pts = [screen(u, v, d) for u, v in ((-pad, -4*pad), (1+pad, -4*pad),
                                            (1+pad, 1+4*pad), (-pad, 1+4*pad))]
        g.quad(mat, *pts, (0, 1, 1))
    # Turn the bezel back onto the binnacle rather than extending a flat box
    # through the tilted screen near the top edge.
    for sign, u in ((-1, -.043), (1, 1.043)):
        a, b = screen(u, -.172), screen(u, 1.172)
        g.quad("carbon", a, b, (b[0], b[1], -4.418), (a[0], a[1], -4.418), (sign, 0, 0))
    g.sign("cab", lambda u, v: screen(u, v, .012), (0, 1, 1))
    # Hinged sun hood and six soft keys below the display.
    g.box("rubber", (-.414, 2.184, -4.387), (.621, .022, .106), .01)
    g.box("dark", (-.414, 1.908, -4.315), (.571, .249, .075), .025)
    for i in range(4):
        g.box("opal" if i < 3 else "amber", (-.583+i*.112, 2.001, -4.273), (.078, .02, .014))
    g.box("dark", (-.31, 1.796, -4.183), (.941, .084, .183), .017)
    for i in range(6):
        g.box("opal" if i in (1, 4) else ALLOY, (-.674+i*.129, 1.845, -4.171), (.083, .027, .055), .012)
    # Master controller and guarded acknowledge buttons on the adjacent plinth.
    g.box("dark", (.369, 1.795, -4.179), (.314, .081, .289), .034)
    g.box("metal", (.343, 1.832, -4.181), (.113, .026, .25), .012)
    g.box("rubber", (.343, 1.843, -4.181), (.037, .022, .219))
    g.beam("metal", (.343, 1.85, -4.173), (.343, 1.961, -4.117), .017)
    g.cylinder("leather", (.277, 1.96, -4.117), (.411, 1.96, -4.117), .036)
    for i in range(6):
        g.box("gold", (.438, 1.839, -4.279+.039*i), (.054 if i == 2 else .025, .007, .01))
    for i, mat in enumerate(("brake", "opal", "amber")):
        x = .626+.123*i
        g.cylinder("metal", (x, 1.74, -4.14), (x, 1.798, -4.14), .051)
        g.cylinder(mat, (x, 1.79, -4.14), (x, 1.839, -4.14), .038)
    tube(g, "dark", [(.749, 1.731, -4.253), (.749, 1.966, -4.253),
                     (.715, 2.041, -4.237), (.635, 2.099, -4.183)], .012)
    g.ellipsoid("rubber", (.624, 2.103, -4.176), (.049, .026, .026), 12, 6)


def interior(g, cab):
    start = TANGENT if cab else -4.692
    stop = 4.692
    center = (start+stop)/2
    length = stop-start
    g.box("floor", (0, FLOOR-.023, center), (2.585, .046, length))
    g.box(IVORY, (0, 3.164, center), (2.469, .071, length))
    for end in SIDES:
        if cab and end < 0:
            driving_position(g)
        else:
            end_wall(g, end)
        g.box("metal", (0, FLOOR+.002, end*1.011), (2.571, .004, .032))
        for s in SIDES:
            short = cab and end < 0
            bench(g, s, end, short)
            # Window sill, toe board and the paired decorative coves above it.
            span = 2.16 if short else 3.615
            mid = end*(.977+span*.5)
            g.box("oak", (s*1.261, 1.646, mid), (.101, .053, span), .018)
            g.box("petrol", (s*1.246, 1.061, mid), (.116, .191, span), .013)
            g.box("petrol", (s*1.118, 3.049, mid), (.198, .168, span), .028)
            g.box("oak", (s*1.04, 3.003, mid), (.125, .061, span), .019)
            g.box("bulb", (s*1.122, 2.965, mid), (.078, .026, span-.074))
            g.box("gold", (s*.557, FLOOR+.002, mid), (.021, .004, span-.076))
    # Recessed aisle ceiling with two rows of light diffusers, access panels,
    # perforated ventilation covers and the route diagram over each entrance.
    for s in SIDES:
        g.box("metal", (s*.448, 3.104, center), (.239, .046, length))
        g.box("dark", (s*.448, 3.081, center), (.182, .015, length))
        for end in SIDES:
            for i in range(3 if end == 1 or not cab else 2):
                g.box("lamp", (s*.448, 3.067, end*(.766+1.546*i)), (.139, .032, 1.442), .012)
        g.box("lacquer", (s*1.179, 2.995, 0), (.158, .269, 1.795), .021)
        g.sign("map", lambda u, v: (s*1.097, 3.105-.221*v, s*1.449*(u-.5)), (-s, 0, 0))
        for k in SIDES:
            g.box("gold", (s*1.087, 2.995, k*.804), (.021, .154, .032))
        g.box("gold", (s*1.179, .969, 0), (.057, .008, 1.773))
        for i in range(10):
            g.box("dark", (s*1.011, .967, -.778+i*.172), (.172, .004, .042))
    for z in (-2.28, 0, 2.28):
        g.box(ALLOY, (0, 3.119, z), (.508, .031, .457))
        for k in range(7):
            g.box("dark", (0, 3.096, z-.136+k*.045), (.407, .012, .021))
    for z in (-2.971, -1.32, 1.32, 2.971):
        g.box(ALLOY, (0, 3.125, z), (2.127, .011, .013))



def horizon(g):
    """Single opaque set for city panoramas. Each window is a panel, so neither
    a bright bulkhead nor a missing interior can show through at the LOD switch.
    Preserve the real train's door rhythm, hand-painted livery and cab rake.
    """
    for car in (-1, 0, 1):
        turn = -1 if car == 1 else 1
        zc = car*PITCH
        def world(p):
            x, y, z = p
            return turn*x, y, zc+turn*z

        for s in SIDES:
            # One longitudinal walk around half of a car. The two painted accent
            # stripes and the cab lights follow exactly the same profile at all LODs.
            first = [] if car else [-END, -4.58, -2.91, -2.72]
            bays = [*first, -1.02, -.89, -.78, -.05, .05, .78, .89, 1.02, 2.72, 2.91, 4.58, END]
            stations = [(a, TANGENT) for a in samples(0, pi/2, pi/32)] if car else []
            stations.extend((None, z) for z in bays)
            prev = None
            for angle, z in stations:
                in_cab = angle is not None
                if in_cab:
                    accent = 1.115-.189*(1-smooth(.25, 1.57, angle))
                    def position(y):
                        return world(nose(s*angle, y))
                else:
                    accent = WAVE(z)[0]
                    def position(y):
                        return world(side(s, z, y))
                strip = [position(y) for y in (.165, .37, .821, accent-.043, accent+.02, SILL,
                                                SILL+.096, 2.364, 2.872, 3.125, 3.265, ROOF)]
                base = (0, .165, zc+turn*z)
                crown = (0, 3.468, zc+turn*z)
                if prev:
                    mid = abs((z+last_z)*.5)
                    door = not in_cab and mid < .89
                    post = (in_cab and angle > 1.373 or
                            not in_cab and (mid > 4.58 or 2.72 < mid < 2.91 or .78 < mid < 1.02 or mid < .05))
                    pane = "lacquer" if post else "#3d535e"
                    mats = ["petrol", "tide", "tide", "gold", "tide" if door else "paint",
                            "lacquer", pane, pane, "lacquer", "paint", "paint"]
                    normal = (s*turn, 0, -turn if in_cab else 0)
                    for i, mat in enumerate(mats):
                        g.quad(mat, prev[i], strip[i], strip[i+1], prev[i+1], normal)
                    g.quad("dark", previous_base, base, strip[0], prev[0], DOWN)
                    g.quad("paint", prev[-1], strip[-1], crown, previous_crown, UP)
                prev, last_z, previous_base, previous_crown = strip, z, base, crown
            outward = s*turn
            g.box("petrol", world((s*1.35, 3.18, 0)), (.16, .237, 1.686))
            g.sign("terminal", lambda u, v: world((s*1.461, 3.288-.176*v, -s*1.482*(u-.5))), (outward, 0, 0))
            g.sign("line", lambda u, v: world((s*1.396, 1.458-.207*v, -2.083-s*1.659*(u-.5))),
                   (outward, 0, 0))
            for k in SIDES:
                g.box("dark", world((s*.798, -.196, k*2.8)), (.419, .552, 1.257))
                for ax in (-.51, .51):
                    g.box("rubber", world((s*.774, -.332, k*2.8+ax)), (.512, 1.11, .339))
                g.box("gold", world((s*1.012, -.171, k*2.8)), (.043, .048, .585))
                g.box("petrol", world((s*.973, -.201, k*2.8)), (.112, .31, .801))
                g.box("metal", world((s*.99, -.705, k*2.8)), (.069, .103, 1.24))
            if car:
                # The optical elements remain live at this distance.
                def recess(points, d):
                    def p(u, y):
                        return world(nose(s*u, y, d))
                    for (a, y0, y1), (b, h0, h1) in zip(points, points[1:]):
                        g.quad("lacquer", p(a, y0), p(a, y1), p(b, h1), p(b, h0), (outward, 0, -turn))
                recess([(.198, 1.37, 1.398), (.318, 1.335, 1.447), (.474, 1.302, 1.506),
                        (.639, 1.239, 1.564), (.804, 1.276, 1.611), (.97, 1.398, 1.638),
                        (1.112, 1.487, 1.659), (1.301, 1.632, 1.673)], .011)
                recess([(.347, .479, .647), (.509, .413, .724), (.691, .38, .78),
                        (.832, .417, .806), (1.012, .592, .809), (1.121, .771, .802)], .035)
            # The golden door edge, sill and coloured seats are still visible
            # as a few pixels just beyond the distance transition.
            g.box("gold", world((s*1.396, 1.965, 0)), (.012, 1.96, .049))
            g.box("metal", world((s*1.394, .958, 0)), (.054, .061, 1.78))
            for k in SIDES:
                g.box("opal", world((s*1.412, 1.935, k*.136)), (.035, .126, .124))
                g.box("lacquer", world((s*1.36, .558, k*2.82)), (.026, .198, 1.03))
                for j in range(3 if k < 0 and car else 5):
                    z = k*(1.72+j*.496)
                    g.quad("#965e44", *(world(side(s, z+dz, h, .029)) for dz, h in (
                        (-.218, 1.72), (.218, 1.72), (.179, 1.914), (-.179, 1.914))), (outward, 0, 0))
        if car:
            g.cylinder("petrol", world((0, 1.31, -4.903)), world((0, 1.31, -4.956)), .128, 10)
            g.sign("terminal", lambda u, v: world(nose(.551-1.102*u, 3.086-.184*v, .04)), (0, 0, -turn), 6)
        g.box("petrol", (0, 3.476, zc), (1.423, .199, 2.93))
        g.box(IVORY, (0, 3.589, zc), (1.366, .058, 2.807))
        for end in SIDES:
            g.cylinder("dark", (0, 3.60, zc+end*.682), (0, 3.632, zc+end*.682), .427, 10)
            if end > 0 or car == 0:
                g.box("dark", world((0, 1.761, end*4.812)), (2.32, 3.123, .166))
    for k in SIDES:
        g.box("rubber", (0, 1.821, k*PITCH*.5), (2.061, 2.786, .455))



def assemble(glb):
    cab = glb.make("DrivingCar", shell, True)
    middle = glb.make("Trailer", shell, False)
    saloon = glb.make("DrivingSaloon", interior, True)
    trailer = glb.make("TrailerSaloon", interior, False)
    lights = glb.make("LightSignature", running_lights)
    truck = glb.make("RunningGear", bogie)
    bellows = glb.make("Bellows", gangway)
    leaves = {k: glb.make("Leaf" + suffix, leaf, k) for k, suffix in zip(SIDES, ("A", "B"))}
    nodes = []

    def mount(name, mesh, z, x=0, turn=False, **meta):
        kwargs = dict(mesh=mesh, translation=[x, 0, z])
        if turn:
            kwargs["rotation"] = [0, 1, 0, 0]
        if meta:
            kwargs["extras"] = meta
        nodes.append(glb.node(name, **kwargs))

    for car, label in enumerate(("Lead", "Centre", "Rear")):
        z = (car-1)*PITCH
        mount(label+"Shell", cab if car != 1 else middle, z, turn=car == 2)
        mount(label+"Interior", saloon if car != 1 else trailer, z, turn=car == 2)
        if car != 1:
            mount(label+"Lights", lights, z, turn=car == 2)
            mount(label+"Gangway", bellows, z*.5)
        for k, end in zip(SIDES, ("A", "B")):
            mount(label+"Bogie"+end, truck, z+k*2.8)
            for s, side_name in zip(SIDES, ("Left", "Right")):
                mount(label+side_name+end, leaves[s*k], z+k*.454, s*1.418, s < 0, slide=k*.857)

    # As in the road fleet, stow the panoramic copy inside the body in the
    # portable GLB. The Godot importer restores its scale and distance range.
    nodes.append(glb.node("Horizon", mesh=glb.make("Horizon", horizon),
                          scale=[.0001]*3, translation=[0, .79, 0]))
    root = glb.node("OceanLine714", children=nodes, extras=SPEC)
    glb.doc["scenes"] = [{"name": SPEC["name"], "nodes": [root], "extras": SPEC}]
