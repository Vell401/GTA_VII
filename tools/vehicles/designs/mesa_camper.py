"""Mesa Cabover, a sand-coloured cutaway with a moulded sleeping alcove."""
from math import cos, pi, sin

from coachwork import deck_surface, end_inset, end_surface, patch, side_surface, stripe
from geometry import Profile, divisions, parametric, smooth


SPEC = dict(
    id="mesa_camper", name="Mesa Cabover", category="utility",
    length=6.31, width=2.23, height=3.04, radius=.365, tire=.232, track=1.770,
    axles=(-2.115, 1.550), rim=(8, .603, "steel"), rim_color="#b7ad94",
    paint="#e5d6b7", accent="#c36b3f", trim="#927b60",
    clearance=.278, arch_radius=.417, arch_material="metal",
    seats=(-1.504,), doors=(-2.132, -1.104), pillars=(),
    windshield_end=-1.876, rear_glass_start=-.953, side_glass_end=-1.184,
    front_plate_y=.560, rear_plate_y=.673, plate_text="MESA38",
    body=[
        (-3.095, .914, .984, 1.040), (-2.966, .960, 1.031, 1.083),
        (-2.601, .983, 1.085, 1.146), (-2.115, .992, 1.136, 1.199),
        (-1.872, .978, 1.157, 1.208), (-1.176, .973, 1.158, 1.191),
        (-1.035, .981, 1.151, 1.168), (-.952, 1.058, 1.052, 1.091),
        (-.828, 1.092, .962, 1.002), (.680, 1.097, .959, .997),
        (1.550, 1.109, .973, 1.012), (2.714, 1.092, .960, .993),
        (3.012, 1.068, .938, .976),
    ],
    cabin=[
        (-2.421, 1.139, 1.169, .910, .900), (-2.268, 1.147, 1.424, .924, .882),
        (-2.038, 1.155, 1.807, .932, .864), (-1.876, 1.162, 1.948, .931, .856),
        (-1.685, 1.163, 1.984, .929, .866), (-1.193, 1.162, 1.984, .929, .864),
        (-1.045, 1.153, 1.962, .917, .864), (-.953, 1.133, 1.927, .905, .865),
        (-.876, 1.117, 1.142, .901, .892),
    ],
)

CREAM = "#eadfc5"
CLAY = "#884735"
GOLD = "#e7a951"
FRAME = "#b8b2a1"
BERTH = (-2.333, -1.363, 2.285, 2.650)
LOUNGE = {
    -1: [(-.737, .732, 1.659, 2.373), (1.254, 2.550, 1.872, 2.367)],
    1: [(.252, 1.745, 1.690, 2.379), (2.022, 2.622, 1.958, 2.392)],
}
DOOR = (-.818, -.109, .598, 2.524)
DOOR_GLASS = (-.696, -.237, 1.741, 2.332)
FRONT_GLASS = (-.728, .728, 2.347, 2.619)
BACK_GLASS = (-.710, .513, 1.798, 2.373)
HEADBOARD = -.986

# Independent stations for the camper sheath. The bed floor settles onto the
# truck's roof and the forward wall of the living compartment drops behind it.
HOUSE = Profile([
    (-2.755, 1.035, 2.138, 2.777), (-2.660, 1.067, 2.086, 2.830),
    (-2.433, 1.087, 2.060, 2.882), (-2.010, 1.097, 2.018, 2.914),
    (-1.602, 1.104, 1.966, 2.924), (HEADBOARD, 1.109, 1.943, 2.924),
    (-.710, 1.109, 1.943, 2.924), (2.674, 1.109, 1.943, 2.924),
    (2.907, 1.101, 1.943, 2.911), (3.014, 1.069, 1.943, 2.874),
])


def _plan(z, x, y):
    u = min(1, abs(x) / HOUSE(z)[0])
    fore = 1 - smooth(-2.755, -2.265, z)
    rear = smooth(2.715, 3.014, z)
    return z + fore * (.161 * (y - 2.150) + .077 * u ** 4) - rear * .083 * u ** 4


def _wall(side, depth=0):
    def point(z, y, gap=0):
        x = side * HOUSE(z)[0]
        return x + side * (depth + gap), y, _plan(z, x, y)
    return point


def _face(end):
    z = HOUSE.z[0] if end < 0 else HOUSE.z[-1]

    def point(x, y, gap=0):
        return x, y, _plan(z, x, y) + end * gap
    return point


def _roof(z, x):
    half, _, high = HOUSE(z)
    t = abs(x) / half
    return high - .020 * t * t - .069 * t ** 12


def _floor(z, x, bunk):
    half, bed, _ = HOUSE(z)
    return (bed if bunk else .904) + .033 * (abs(x) / half) ** 9


def _sheet(g, material, surface, normal, stations, bounds, holes):
    """Run continuous strips up to each real rectangular window aperture."""
    knots = list(stations) + [u for hole in holes for u in hole[:2]]
    us = divisions(knots, .22)
    for a, b in zip(us, us[1:]):
        lo_a, hi_a = bounds(a)
        lo_b, hi_b = bounds(b)
        cuts = sorted((low, high) for left, right, low, high in holes if left < (a + b) / 2 < right)
        for low, high in cuts:
            g.quad(material, surface(a, lo_a), surface(b, lo_b), surface(b, low), surface(a, low), normal)
            lo_a = lo_b = high
        g.quad(material, surface(a, lo_a), surface(b, lo_b), surface(b, hi_b), surface(a, hi_a), normal)


def _shell(g):
    fore, aft = HOUSE.z[0], HOUSE.z[-1]
    cross = divisions([-1, -.973, -.919, -.807, 0, .807, .919, .973, 1,
                       *(x / HOUSE(fore)[0] for x in FRONT_GLASS[:2]),
                       *(x / HOUSE(aft)[0] for x in BACK_GLASS[:2])], .18)
    for start, finish, bunk in ((fore, HEADBOARD, True), (HEADBOARD, aft, False)):
        holes = [BERTH] if bunk else LOUNGE[-1] + LOUNGE[1] + [DOOR_GLASS]
        zs = divisions([z for z in HOUSE.z if start <= z <= finish] +
                       [z for hole in holes for z in hole[:2]], .22)
        for side in (-1, 1):
            apertures = [BERTH] if bunk else LOUNGE[side] + ([DOOR_GLASS] if side == 1 else [])
            _sheet(g, CREAM, _wall(side), (side, 0, 0), zs, lambda z: (
                _floor(z, HOUSE(z)[0], bunk), _roof(z, HOUSE(z)[0])), apertures)
        for top in (True, False):
            def surface(z, u):
                x = u * HOUSE(z)[0]
                y = _roof(z, x) if top else _floor(z, x, bunk)
                return x, y, _plan(z, x, y)

            parametric(g, CREAM, zs, cross, surface, (0, 1 if top else -1, 0))
    for end, z, bunk, hole in ((-1, fore, True, FRONT_GLASS), (1, aft, False, BACK_GLASS)):
        half = HOUSE(z)[0]
        _sheet(g, CREAM, _face(end), (0, 0, end), [u * half for u in cross],
               lambda x: (_floor(z, x, bunk), _roof(z, x)), [hole])
    z = HEADBOARD
    half = HOUSE(z)[0]
    for u, v in zip(cross, cross[1:]):
        a, b = u * half, v * half
        g.quad(CREAM, (a, _floor(z, a, False), z), (b, _floor(z, b, False), z),
               (b, _floor(z, b, True), z), (a, _floor(z, a, True), z), (0, 0, -1))


def _rect(bounds, inset, radius):
    a, b, low, high = bounds
    a, b, low, high = a + inset, b - inset, low + inset, high - inset
    r = min(radius, (b - a) * .49, (high - low) * .49)
    corners = ((a + r, low + r, pi), (b - r, low + r, 1.5 * pi),
               (b - r, high - r, 0), (a + r, high - r, .5 * pi))
    return [(u + r * cos(start + n * pi / 6), v + r * sin(start + n * pi / 6))
            for u, v, start in corners for n in range(4)]


def _rings(g, surface, normal, bounds, base, layers):
    old = [surface(*p, base[2]) for p in _rect(bounds, *base[:2])]
    for inset, radius, depth, material in layers:
        ring = [surface(*p, depth) for p in _rect(bounds, inset, radius)]
        for i in range(len(ring)):
            j = (i + 1) % len(ring)
            g.quad(material, old[i], old[j], ring[j], ring[i], normal)
        old = ring


def _window(g, surface, normal, bounds, dressing="curtains"):
    a, b, low, high = bounds
    _rings(g, surface, normal, bounds, (0, 0, 0), [
        (0, .067, 0, CREAM), (.011, .061, .016, "rubber"),
        (.029, .050, .025, FRAME), (.039, .042, .010, "metal"),
        (.045, .037, .002, "rubber"), (.047, .035, -.112, "#424c4b"),
    ])
    outline = _rect(bounds, .046, .036)
    backing = "#80938c" if dressing == "frosted" else "#3f5456"
    patch(g, backing, outline, surface, -.110, normal, max_step=.43)
    if dressing == "curtains":
        for edge, sign in ((a, 1), (b, -1)):
            prior = None
            for y, spread in ((low + .056, .135), (low * .39 + high * .61, .060), (high - .052, .178)):
                row = [surface(edge + sign * (.066 + (b - a) * spread * i / 6), y,
                               -.067 + .014 * (i % 2)) for i in range(7)]
                if prior:
                    for i in range(6):
                        g.quad("#d6bd93" if i % 2 else "#b69e7e",
                               prior[i], prior[i + 1], row[i + 1], row[i], normal)
                prior = row
    patch(g, "glass", outline, surface, -.004, normal, max_step=.35)
    if dressing != "frosted":
        u = a + (b - a) * .546
        stripe(g, "dark", [(u, low + .037), (u, high - .037)], .026, surface, .008, normal)
        stripe(g, FRAME, [(u + .006, low + .038), (u + .006, high - .038)],
               .009, surface, .012, normal)


def _sunset(g, side):
    regions = [(HEADBOARD + .014, 3.002, 0)]
    if side == 1:
        a, b = DOOR[:2]
        regions = [(HEADBOARD + .014, a - .009, 0), (a + .029, b - .029, .038), (b + .009, 3.002, 0)]
    bands = [(0, .103, CLAY), (.115, .077, "accent"), (.203, .045, GOLD)]
    for a, b, depth in regions:
        wall = _wall(side, depth)
        for lift, width, material in bands:
            last = None
            for z in divisions([a, b], .125):
                base = 1.240 + .272 * smooth(.711, 2.053, z)
                taper = .42 + .58 * smooth(HEADBOARD, -.325, z)
                low = base + lift * taper
                row = (wall(z, low, .006), wall(z, low + width * taper, .006))
                if last:
                    g.quad(material, *last, row[1], row[0], (side, 0, 0))
                last = row


def _entry(g):
    normal = (1, 0, 0)
    wall, door = _wall(1), _wall(1, .034)
    a, b, low, high = DOOR
    g.box(CREAM, (1.066, .756, (a + b) / 2), (.082, .385, b - a + .039), .016)
    _rings(g, wall, normal, DOOR, (0, .064, .005), [
        (.009, .060, .025, "rubber"), (.024, .044, .044, FRAME),
        (.032, .036, .030, "dark"), (.041, 0, .034, CREAM),
    ])
    _sheet(g, CREAM, door, normal, [a + .041, b - .041],
           lambda u: (low + .041, high - .041), [DOOR_GLASS])
    _window(g, door, normal, DOOR_GLASS, "frosted")
    for y in (.844, 1.483, 2.240):
        g.cylinder("metal", door(a + .020, y - .036, .014), door(a + .020, y + .036, .014), .012, 8)
    g.box("dark", door(b - .094, 1.580, .013), (.026, .112, .073), .009)
    g.box("metal", door(b - .094, 1.595, .033), (.026, .021, .055), .006)
    z = b + .084
    grip = [wall(z, y, d) for y, d in ((1.098, .007), (1.128, .071), (1.393, .071), (1.423, .007))]
    for p, q in zip(grip, grip[1:]):
        g.beam("metal", p, q, .012)
    mid = (a + b) / 2
    for dz in (-.242, .242):
        g.beam("dark", (1.012, .559, mid + dz), (1.116, .368, mid + dz), .020)
    for x, y, width, depth in ((1.105, .365, .194, .542), (1.076, .535, .180, .587)):
        g.box("metal", (x, y, mid), (width, .045, depth), .008)
        for dx in (-.057, -.017, .024, .064):
            g.box("rubber", (x + dx, y + .024, mid), (.012, .005, depth - .031))


def _camp_fittings(g):
    for side in (-1, 1):
        wall, normal = _wall(side), (side, 0, 0)
        _window(g, wall, normal, BERTH)
        for i, hole in enumerate(LOUNGE[side]):
            _window(g, wall, normal, hole, "frosted" if side == 1 and i == 1 else "curtains")
        eaves = [(z, _roof(z, HOUSE(z)[0]) - .026) for z in HOUSE.z]
        stripe(g, FRAME, eaves, .023, wall, .008, normal, max_step=.16)
        stripe(g, CLAY, [(-2.648, 2.185), (-2.416, 2.149), (-2.008, 2.110), (-1.612, 2.061),
                         (-1.076, 2.032)], .025, wall, .006, normal)
        intervals = [(HEADBOARD + .018, 2.962)] if side < 0 else [(HEADBOARD + .018, DOOR[0] - .015), (DOOR[1] + .015, 2.962)]
        for a, b in intervals:
            for y in (.967, 1.045):
                stripe(g, FRAME if y < 1 else "#d7c9ae", [(a, y), (b, y)], .019,
                       wall, .007, normal, max_step=.18)
        _sunset(g, side)
    _entry(g)
    # The roller travels in a closed weather cover. Its nested arms lie flat against the kerbside.
    wall = _wall(1)
    for z in (-.872, 2.778):
        for y in (1.527, 2.712):
            g.box(FRAME, wall(z, y, .016), (.052, .094, .069), .008)
        g.beam(FRAME, wall(z, 1.492, .034), wall(z, 2.712, .057), .019)
    g.box(FRAME, (1.132, 2.716, .954), (.114, .128, 3.733), .041)
    g.cylinder("#a68865", (1.147, 2.687, -.887), (1.147, 2.687, 2.797), .044, 14)
    for z in (-.921, 2.829):
        g.box("dark", (1.133, 2.715, z), (.108, .117, .045), .016)
    # Furnace exhaust and electrical service door are on the road side of the coach.
    wall = _wall(-1)
    g.box(FRAME, wall(.571, 1.173, .010), (.030, .253, .474), .010)
    for n in range(4):
        y = 1.091 + .047 * n
        g.box("dark", wall(.571, y, .029), (.012, .022, .370), .005)
        g.box(FRAME, wall(.570, y + .013, .041), (.022, .012, .382), .004)
    flap = _rect((1.998, 2.560, 1.026, 1.304), 0, .040)
    stripe(g, FRAME, flap, .016, wall, .012, (-1, 0, 0), closed=True)
    g.box("dark", wall(2.279, 1.263, .014), (.015, .019, .064), .004)
    for z in (-.673, 2.812):
        g.box("dark", _wall(-1)(z, 1.013, .013), (.022, .056, .095), .008)
        g.box("amber" if z < 0 else "brake", _wall(-1)(z, 1.013, .026), (.014, .039, .078), .006)
    # Low-profile roof vent with a pressed cover and protected hinge.
    z = .594
    roof_y = _roof(z, -.127)
    g.box("dark", (-.127, roof_y + .022, z), (.479, .058, .483), .018)
    g.box(FRAME, (-.127, roof_y + .049, z), (.463, .039, .470), .014)
    g.box("#e2ddcb", (-.127, roof_y + .086, z), (.448, .063, .444), .027)
    g.cylinder("metal", (-.292, roof_y + .068, z - .219), (.038, roof_y + .068, z - .219), .015, 10)


def _truck(g):
    face = end_surface(g, -1)
    grille = [(-.499, -.101), (-.503, .113), (-.462, .142), (.462, .142),
              (.503, .113), (.499, -.101), (.458, -.128), (-.458, -.128)]
    end_inset(g, -1, 1, 0, .828, grille,
              [(.99, .98, .031, FRAME), (.943, .84, .047, "chrome"),
               (.909, .75, .018, "metal")], "dark", max_step=.16)
    for y in (.765, .835, .905):
        stripe(g, "metal", [(-.442, y), (0, y + .006), (.442, y)],
               .016, face, .032, (0, 0, -1))
    for side in (-1, 1):
        light = [(-.193, -.109), (-.194, .090), (-.172, .114), (.161, .114),
                 (.186, .087), (.178, -.090), (.160, -.111)]
        end_inset(g, -1, side, .696, .832, light,
                  [(.987, .97, .035, "chrome"), (.93, .86, .021, "dark")], "dark")
        for x in (.608, .779):
            lens = [(-.071, -.062), (-.071, .052), (-.056, .067), (.056, .067),
                    (.069, .051), (.069, -.052), (.054, -.062)]
            end_inset(g, -1, side, x, .838, lens,
                      [(.99, .99, .041, "metal"), (.86, .82, .046, "chrome")], "lamp", base_gap=.022)
            lens_face = end_surface(g, -1, side)
            for offset in (-.033, 0, .033):
                stripe(g, "#c2cfca", [(x + offset, .797), (x + offset, .879)],
                       .005, lens_face, .048, (0, 0, -1))
        end_inset(g, -1, side, .721, .661, [(-.134, -.031), (-.132, .031), (.127, .031), (.132, -.031)],
                  [(.99, .99, .025, "metal"), (.91, .78, .032, "dark")], "amber")
        deck = deck_surface(g, side)
        stripe(g, "dark", [(-3.056, .578), (-2.878, .625), (-2.600, .661), (-2.421, .694)],
               .009, deck, .004, (0, 1, 0))
        flank = side_surface(g, side)
        stripe(g, FRAME, [(-2.923, .649), (-2.623, .653)], .026, flank, .013, (side, 0, 0))
        stripe(g, CLAY, [(-1.699, .668), (-1.410, .672), (-1.079, .672)],
               .032, flank, .008, (side, 0, 0))
    for end, y, width in ((-1, .425, 1.877), (1, .461, 2.063)):
        face = end_surface(g, end)
        section = ((-.060, .003), (-.069, .057), (-.051, .082), (.047, .082), (.070, .061), (.070, -.004))
        last = None
        for x in divisions([-width / 2, -width * .443, 0, width * .443, width / 2], .16):
            turn = smooth(.40, .50, abs(x) / width)
            row = [face(x, y + .022 * turn + dy, depth - .079 * turn) for dy, depth in section]
            if last:
                for i, tilt in enumerate((-1, -.6, 0, .6, 1)):
                    g.quad("metal", last[i], row[i], row[i + 1], last[i + 1], (0, tilt, end * (1 - abs(tilt))))
            if abs(x) > width / 2 - .00001:
                for i in range(1, len(row) - 1):
                    g.tri("metal", row[0], row[i], row[i + 1], (x, 0, 0))
            last = row
        stripe(g, "rubber", [(-width * .412, y), (0, y), (width * .412, y)],
               .045, face, .087, (0, 0, end))
        for side in (-1, 1):
            x = side * width * .39
            anchor = face(x, y)
            g.box("dark", (x, y, anchor[2] + end * .027), (.077, .103, .106), .009)


def _back(g):
    back, fore = _face(1), _face(-1)
    _window(g, fore, (0, 0, -1), FRONT_GLASS, "slider")
    _window(g, back, (0, 0, 1), BACK_GLASS)
    for end, surface, y, material in ((-1, fore, 2.702, "amber"), (1, back, 2.727, "brake")):
        for x in (-.877, -.176, 0, .176, .877):
            g.box("dark", surface(x, y, .011), (.084, .050, .028), .009)
            g.box(material, surface(x, y, .028), (.069, .037, .026), .011)
    for offset, width, mat in ((0, .103, CLAY), (.115, .077, "accent"), (.203, .045, GOLD)):
        y = 1.512 + offset + width / 2
        stripe(g, mat, [(-1.060, y), (1.060, y)], width, back, .006, (0, 0, 1))
    for side in (-1, 1):
        x = side * .808
        g.box("rubber", back(x, 1.044, .020), (.242, .147, .048), .017)
        g.box(FRAME, back(x, 1.044, .048), (.229, .131, .033), .012)
        g.box("brake", back(x + side * .031, 1.044, .068), (.151, .099, .038), .012)
        g.box("reverse_lens", back(x - side * .075, 1.044, .067), (.045, .097, .035), .009)
    # Bent roof-access ladder on stand-offs leaves the tail window unobstructed.
    for x in (.657, .952):
        for y in (.846, 1.793, 2.582):
            g.beam("metal", back(x, y, -.006), (x, y, 3.108), .012)
        rail = [(x, .761, 3.093), (x, .806, 3.112), (x, 2.759, 3.112),
                (x, 2.858, 3.090), (x, 2.927, 3.024), (x, 2.948, 2.936),
                (x, 2.943, 2.851), (x, _roof(2.805, x), 2.805)]
        for a, b in zip(rail, rail[1:]):
            g.beam(FRAME, a, b, .017)
    for n in range(7):
        y = .903 + n * .286
        g.cylinder(FRAME, (.657, y, 3.112), (.952, y, 3.112), .014, 8)


def detail(g):
    _shell(g)
    _truck(g)
    _camp_fittings(g)
    _back(g)
