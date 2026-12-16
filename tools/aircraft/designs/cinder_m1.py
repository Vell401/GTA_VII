"""Cinder M1, a single-seat civil sport jet with twin booms and one dorsal intake."""

from math import acos, cos, pi, radians, sin, sqrt, tau

from architecture.geometry import polygon
from vehicles.geometry import Profile, add, cross, divisions, dot, lerp, mul, samples, smooth, sub, unit
from vessels.fittings import ellipsoid, rounded_box, tube


TITLE = "Cinder M1"
CATEGORY = "Самолёты"
ROLE = "Одноместный микро-джет"
SEATS = 1
DETAIL_VIEW = ((-1.42, 2.27, .32), (.0, 1.025, -.63))

NOSE_WHEEL = (0, .173, -1.87)
MAIN_WHEELS = ((-1.068, .224, .66), (1.068, .224, .66))
GROUND_CONTACTS = [(x, 0, z) for x, _, z in (NOSE_WHEEL, *MAIN_WHEELS)]
SIDES = ((-1, "Port"), (1, "Starboard"))

NOSE_TRUNNION = (0, .559, -1.775)
NOSE_BAY_Z = (-2.365, -1.598)
NOSE_BAY_HALF = .130
MAIN_TRUNNION = (1.098, .666, .428)
MAIN_RETRACT_TILT = .035
MAIN_BAY_SPAN = (.397, 1.284)
MAIN_BAY_CHORD = (.558, .976)
MAIN_HATCH_SPAN = (.422, 1.263)
MAIN_HATCH_CHORD = (.578, .951)
MAIN_HATCH_SEAM = .946
NOSE_HINGES = {name: (hand*NOSE_BAY_HALF, .557, -1.978) for hand, name in SIDES}
MAIN_HINGES = {(name, edge): (hand*span, height, .61) for hand, name in SIDES
               for edge, span, height in (("Inboard", MAIN_HATCH_SPAN[0], .647),
                                          ("Outboard", MAIN_HATCH_SPAN[1], .636))}

COLLIDERS = [
    ((0, .80, -2.40), (.36, .44, .54), 0),
    ((0, .82, -1.70), (.70, .58, .86), 0),
    ((0, .93, -.34), (.88, .80, 1.87), 0),
    ((0, 1.45, -.40), (.63, .51, 1.06), 0),
    ((0, .93, 1.27), (.56, .60, 1.73), 0),
    (NOSE_WHEEL, (.145, .346, .278), 0),
    ((0, 1.45, 2.43), (2.09, .11, .42), 0),
]
MAIN_GEAR_COLLIDERS = {}
for _hand, _side in SIDES:
    COLLIDERS.extend((
        ((_hand*.98, .763, .17), (1.28, .164, 1.21), -_hand*7),
        ((_hand*2.00, .837, .35), (1.15, .108, .90), -_hand*12),
        ((_hand*2.87, .921, .64), (.74, .077, .57), -_hand*15),
        ((_hand*1.065, .861, 1.56), (.255, .225, 1.22), 0),
        ((_hand*1.092, 1.34, 2.327), (.126, .83, .57), 0),
        ((_hand*1.068, .224, .66), (.174, .448, .378), 0),
    ))
    MAIN_GEAR_COLLIDERS[_side] = len(COLLIDERS)-1
NOSE_FORK_COLLIDER = len(COLLIDERS)
COLLIDERS.append(((0, .420, -1.813), (.166, .259, .154), 0))
MAIN_LEG_COLLIDERS = {}
for _hand, _side in SIDES:
    MAIN_LEG_COLLIDERS[_side] = len(COLLIDERS)
    COLLIDERS.append(((_hand*1.025, .453, .522), (.137, .433, .233), 0))


# Stations run along +Z from the radome to the jet pipe, with half breadth,
# cockpit sill, keel, and crown. The middle of the upper shell is left open.
BODY = Profile([
    (-2.72, .006, .790, .782, .798), (-2.69, .067, .795, .730, .861),
    (-2.60, .139, .830, .681, .933), (-2.44, .223, .871, .600, .997),
    (-2.18, .302, .906, .545, 1.041), (-1.88, .367, .929, .515, 1.080),
    (-1.52, .421, .956, .507, 1.112), (-1.25, .446, .982, .508, 1.124),
    (-.83, .468, 1.004, .521, 1.137), (-.40, .477, 1.014, .535, 1.144),
    (.01, .467, 1.018, .553, 1.145), (.39, .440, 1.019, .576, 1.132),
    (.64, .412, 1.020, .596, 1.116), (.88, .385, 1.024, .615, 1.157),
    (1.17, .357, 1.018, .641, 1.184), (1.43, .321, 1.001, .673, 1.169),
    (1.68, .280, .974, .708, 1.147), (1.91, .230, .950, .733, 1.149),
    (2.012, .204, .944, .740, 1.148),
])
CANOPY = Profile([
    (-1.52, 1.112), (-1.41, 1.235), (-1.23, 1.423), (-.99, 1.586),
    (-.74, 1.691), (-.47, 1.746), (-.22, 1.739), (.02, 1.674),
    (.25, 1.558), (.44, 1.414), (.57, 1.256), (.64, 1.116),
])
CANOPY_HINGE = (.471, 1.018, -.30)
DOOR_OPENS = True


def _turn_step(axis, pivot, angle, start=0, end=1):
    return dict(axis=axis, pivot=pivot, angle=angle, start=start, end=end)


def _main_trunnion(hand):
    return hand*MAIN_TRUNNION[0], MAIN_TRUNNION[1], MAIN_TRUNNION[2]


def _door_motion(name, pivot, parked, open_angle):
    axis = (0, 0, 1)
    return dict(parts=[name], steps=[
        _turn_step(axis, pivot, open_angle-parked, 0, .17),
        _turn_step(axis, pivot, -open_angle, .80, 1),
    ])


NOSE_DOORS = [(hand, f"GearDoor_Nose{name}", NOSE_HINGES[name], hand*86, hand*108) for hand, name in SIDES]
MAIN_DOORS = [(hand, edge, f"GearDoor_{name}{edge}", MAIN_HINGES[name, edge], hand*parked, hand*opened)
              for hand, name in SIDES for edge, parked, opened in (("Inboard", -96, -111), ("Outboard", 94, 109))]
MOTION_SECONDS = {"door": .9, "gear": 2.2}
MOTION = {
    "door": [dict(parts=["Canopy"], boxes=[3], steps=[_turn_step((0, 0, 1), CANOPY_HINGE, -76)])],
    "gear": [
        dict(parts=["GearLeg_Nose", "Wheel_Nose"], boxes=[5, NOSE_FORK_COLLIDER],
             steps=[_turn_step((1, 0, 0), NOSE_TRUNNION, 112, .17, .78)]),
        *(dict(parts=[f"GearLeg_{name}", f"Wheel_{name}"], boxes=[MAIN_GEAR_COLLIDERS[name], MAIN_LEG_COLLIDERS[name]],
               steps=[_turn_step((-hand*MAIN_RETRACT_TILT, 0, 1), _main_trunnion(hand), -hand*90, .17, .78)])
          for hand, name in SIDES),
        *(_door_motion(name, pivot, parked, opened) for _, name, pivot, parked, opened in NOSE_DOORS),
        *(_door_motion(name, pivot, parked, opened) for _, _, name, pivot, parked, opened in MAIN_DOORS),
    ],
}

BODY_STRIPE = Profile([
    (-2.72, -.36), (-2.12, -.51), (-1.46, -.44), (-.68, -.43),
    (.30, -.28), (.76, -.19), (1.24, -.25), (2.012, -.64),
])

# Wing and boom sections share the same span and height at their join.
WING = Profile([
    (.33, .714, -.986, 1.105, .207), (.52, .725, -.881, 1.062, .199),
    (.77, .742, -.744, .988, .183), (1.04, .757, -.588, .936, .163),
    (1.40, .785, -.429, .886, .132), (1.82, .816, -.247, .880, .104),
    (2.36, .853, -.062, .926, .084), (2.82, .891, .110, 1.001, .067),
    (3.08, .923, .236, 1.038, .054), (3.21, .955, .345, 1.029, .040),
    (3.28, .978, .482, .951, .026),
])
BOOM = Profile([
    (-.71, .999, .759, .008, .010), (-.64, .999, .759, .070, .060),
    (-.45, 1.002, .761, .142, .109), (-.16, 1.015, .767, .166, .125),
    (.23, 1.036, .779, .188, .143), (.62, 1.054, .796, .196, .151),
    (.96, 1.063, .810, .171, .136), (1.27, 1.064, .840, .138, .115),
    (1.67, 1.065, .874, .104, .095), (2.06, 1.066, .899, .081, .079),
    (2.40, 1.069, .902, .062, .069), (2.62, 1.071, .901, .036, .047),
    (2.76, 1.073, .900, .006, .008),
])
FIN = Profile([
    (.855, 1.062, 1.601, 2.754, .124), (.970, 1.066, 1.696, 2.772, .123),
    (1.150, 1.081, 1.882, 2.754, .107), (1.358, 1.101, 2.004, 2.727, .087),
    (1.572, 1.131, 2.124, 2.690, .075), (1.755, 1.168, 2.217, 2.631, .053),
    (1.823, 1.181, 2.283, 2.567, .027),
])
STABILIZER = Profile([
    (0, 1.450, 2.088, 2.670, .073), (.42, 1.456, 2.110, 2.667, .068),
    (.84, 1.469, 2.148, 2.656, .062), (1.129, 1.485, 2.184, 2.643, .052),
])


def _materials(m):
    rows = {
        "blue": ("Pacific cobalt lacquer", "#185f9e", .242, .31),
        "navy": ("Deep water belly lacquer", "#12324f", .307, .22),
        "teal": ("Lagoon stripe enamel", "#36bdb6", .288, .18),
        "amber": ("Mango recognition enamel", "#ff9434", .305, .12),
        "ivory": ("Warm white identification paint", "#edf1e9", .405, .06),
        "letter_dark": ("Dark blue tail lettering", "#172a43", .445, .10),
        "seal": ("Charcoal rubber weather seal", "#18242d", .86, 0),
        "liner": ("Cockpit mineral grey liner", "#586773", .64, .08),
        "deck": ("Graphite cockpit floor and glare shield", "#293840", .78, .04),
        "carbon": ("Carbon seat shell and fittings", "#303942", .46, .21),
        "steps": ("Wing walk nonslip mineral pad", "#2d4250", .88, .04),
        "seam": ("Airframe panel recesses", "#143956", .68, .10),
        "steel": ("Brushed silver alloy", "#a6b8c2", .30, .71),
        "chrome": ("Polished oleo and rim edges", "#bbcdd5", .235, .76),
        "hot": ("Blue grey jet pipe steel", "#5c6872", .47, .68),
        "cavity": ("Deep engine shadows", "#101b25", .86, .08),
        "tread": ("Aviation tyre tread", "#242b32", .92, 0),
        "wall": ("Moulded rubber tyre cheeks", "#303940", .82, 0),
        "groove": ("Tyre grooves and tread cuts", "#151e25", .97, 0),
        "rim_dark": ("Shot peened rim recess", "#596775", .48, .55),
        "bolster": ("Cognac cockpit upholstery", "#ae633c", .67, 0),
        "cushion": ("Warm flax seat center", "#d79b6a", .81, 0),
        "stitch": ("Saddle stitching", "#f2c495", .86, 0),
        "web": ("Pale grey harness webbing", "#b3c2b9", .86, .03),
        "web_edge": ("Harness selvage", "#839590", .89, .02),
        "screen": ("Unlit display glass", "#142c36", .29, .10),
        "pfd_sky": ("PFD sky", "#457fab", .53, 0, .30),
        "pfd_earth": ("PFD ground", "#95684b", .55, 0, .26),
        "pixel": ("Avionics illuminated markings", "#b6ece0", .51, 0, .37),
        "map": ("Avionics water and chart", "#305e6a", .58, 0, .24),
        "map_land": ("Avionics land mask", "#547972", .60, 0, .24),
        "route": ("Magenta course indication", "#e285c1", .52, 0, .39),
        "red": ("Port ruby position light", "#e14342", .21, .06, .48),
        "green": ("Starboard green position light", "#48e3a1", .22, .06, .42),
        "white": ("Clear white aircraft lamp", "#ecf5f0", .19, .12, .48),
    }
    palette = {key: m.mat(*data) for key, data in rows.items()}
    palette["glass"] = m.mat("Clear blue acrylic bubble canopy", "#a4cadc", .155, .11, alpha=.147)
    return palette


def _face(m, mat, points, outward, normals=None):
    if dot(cross(sub(points[1], points[0]), sub(points[2], points[0])), outward) < 0:
        points = tuple(reversed(points))
        if normals is not None:
            normals = tuple(reversed(normals))
    m._face(mat, points, normals=normals)


def _normal(point, outward, a, b):
    delta = .00008
    along = sub(point(a+delta, b), point(a-delta, b))
    across = sub(point(a, b+delta), point(a, b-delta))
    normal = unit(cross(along, across))
    return normal if outward is None or dot(normal, outward(a, b)) >= 0 else mul(normal, -1)


def _skin(m, mat, aa, bb, point, outward, normal=None):
    if normal is None:
        def normal(a, b):
            return _normal(point, outward, a, b)

    grid = [[(point(a, b), normal(a, b)) for b in bb] for a in aa]
    for front, back in zip(grid, grid[1:]):
        for j in range(len(bb)-1):
            points, normals = zip(front[j], back[j], back[j+1], front[j+1])
            _face(m, mat, points, normals[0], normals)


def _flat(m, mat, outline, point, outward):
    ring, tris = polygon(outline)
    vertices = [point(x, y) for x, y in ring]
    for a, b, c in tris:
        _face(m, mat, (vertices[a], vertices[b], vertices[c]), outward)


def _lathe(m, mat, center, axis, outline, segments=36):
    """Outline follows the outer surface towards +axis and any bore back into the part."""
    reference = (0, 1, 0) if abs(axis[1]) < .90 else (0, 0, 1)
    u = unit(sub(reference, mul(axis, dot(axis, reference))))
    v = cross(axis, u)
    radial = [add(mul(u, cos(tau*j/segments)), mul(v, sin(tau*j/segments))) for j in range(segments)]
    rings = []
    normals = []
    for i, (height, radius) in enumerate(outline):
        before, after = outline[max(0, i-1)], outline[min(len(outline)-1, i+1)]
        dz, dr = after[0]-before[0], after[1]-before[1]
        core = add(center, mul(axis, height))
        rings.append([add(core, mul(rad, radius)) for rad in radial])
        normals.append([unit(add(mul(rad, dz), mul(axis, -dr))) for rad in radial])
    for i, ((_, radius0), (_, radius1)) in enumerate(zip(outline, outline[1:])):
        for j in range(segments):
            k = (j+1) % segments
            indexes = ((i, j), (i, k), (i+1, k), (i+1, j))
            if not radius0:
                indexes = indexes[1:]
            if not radius1:
                indexes = indexes[:-1]
            points = tuple(rings[a][b] for a, b in indexes)
            face_normals = tuple(normals[a][b] for a, b in indexes)
            _face(m, mat, points, face_normals[1], face_normals)


def _body_point(z, angle, hand, crown=None):
    width, rail, keel, top = BODY(z)
    upper = top if crown is None else crown(z)[0]
    radius = upper-rail if angle >= 0 else rail-keel
    return hand*width*cos(angle), rail+radius*sin(angle), z


def _body_rows():
    return divisions((*BODY.z, *NOSE_BAY_Z), .051)


def _nose_belly(x, z):
    width, rail, keel, _ = BODY(z)
    return x, rail-(rail-keel)*sqrt(max(0, 1-(x/width)**2)), z


def _fuselage(m, p):
    front, back = CANOPY.z[0], CANOPY.z[-1]
    zs = _body_rows()
    for hand in (-1, 1):
        def body(z, a):
            return _body_point(z, a, hand)

        def radial(z, a):
            return hand*cos(a), sin(a), 0

        for low, high, color, count in ((-pi/2, -.026, "navy", 17), (-.026, .003, "ivory", 1),
                                        (.003, .160, "teal", 3), (.160, 0, "blue", 7)):
            def bound(z, a):
                if a == -pi/2 or a == 0:
                    return a
                return BODY_STRIPE(z)[0]+a

            runs = ((zs[0], zs[-1], False),)
            if color == "navy":
                fore, aft = NOSE_BAY_Z
                runs = ((zs[0], fore, False), (fore, aft, True), (aft, zs[-1], False))
            for first, last, cutout in runs:
                def skin_angle(z, t):
                    inner = -acos(NOSE_BAY_HALF/BODY(z)[0]) if cutout else bound(z, low)
                    return lerp(inner, bound(z, high), t)

                _skin(m, p[color], [z for z in zs if first <= z <= last], [i/count for i in range(count+1)],
                      lambda z, t: body(z, skin_angle(z, t)), lambda z, t: radial(z, skin_angle(z, t)),
                      lambda z, t: _normal(body, radial, z, skin_angle(z, t)))
        for lo, hi in ((BODY.z[0], front), (back, BODY.z[-1])):
            rows = [z for z in zs if lo <= z <= hi]
            _skin(m, p["blue"], rows, samples(0, pi/2, .073), body, radial)

        nose = (0, BODY(BODY.z[0])[1], BODY.z[0])
        ring = [body(BODY.z[0], a) for a in samples(-pi/2, pi/2, .1)]
        for a, b in zip(ring, ring[1:]):
            _face(m, p["blue"], (nose, a, b), (0, 0, -1))


def _canopy(m, p):
    # Both hinge pins sit on this parallel-to-Z line. Ports and glazing travel together.
    lid = m.part("Canopy", CANOPY_HINGE)
    front, back = CANOPY.z[0], CANOPY.z[-1]
    zs = divisions([*CANOPY.z, front+.065, back-.056], .043)
    for hand in (-1, 1):
        def skin(z, a):
            return _body_point(z, a, hand, CANOPY)

        def outward(z, a):
            return hand*cos(a), sin(a), 0

        _skin(lid, p["blue"], zs, samples(0, .062, .024), skin, outward)
        _skin(lid, p["seal"], zs, (.062, .091), skin, outward)
        for z0, z1, material in ((front, front+.065, "blue"), (front+.065, back-.056, "glass"),
                                  (back-.056, back, "blue")):
            _skin(lid, p[material], [z for z in zs if z0-1e-8 <= z <= z1+1e-8],
                  samples(.091, pi/2, .069), skin, outward)
        rail = [skin(z, .026) for z in zs]
        tube(lid, p["blue"], rail, .016, 10)
        tube(m, p["seal"], [add(skin(z, 0), (-hand*.010, -.017, 0)) for z in zs], .013, 8)
        for z in (-1.09, -.96, .31):
            x, y, _ = skin(z, .036)
            ellipsoid(lid, p["steel"], (x+hand*.011, y, z), (.004, .006, .006), 10, 5)
        for z in (front+.044, back-.041):
            tube(lid, p["seal"], [add(skin(z, a), (-hand*.008*cos(a), -.010*sin(a), 0))
                                  for a in samples(.08, pi/2, .087)], .009, 7)

    for z in (-.88, .18):
        x, y, _ = CANOPY_HINGE
        tube(m, p["carbon"], [(x, y, z-.037), (x, y, z+.037)], .018, 12)
        tube(lid, p["steel"], [(x, y, z-.020), (x, y, z+.020)], .019, 12)
        rounded_box(m, p["blue"], (x-.012, y-.024, z), (.052, .045, .087), .012)
    rounded_box(lid, p["carbon"], (-.432, 1.022, -.67), (.045, .037, .120), .009)
    tube(lid, p["steel"], [(-.418, 1.013, -.708), (-.405, 1.054, -.708),
                           (-.403, 1.061, -.642), (-.418, 1.014, -.642)], .008, 9)
    rounded_box(lid, p["amber"], (-.410, 1.058, -.676), (.024, .025, .049), .007)


def _section_height(q, thick):
    # Rounded nose and closed, bevelled trailing edge of the modelling profile.
    q = max(0, min(q, 1))
    return 5*thick*(.2969*sqrt(q)-.1260*q-.3516*q*q+.2843*q**3-.1036*q**4)+.0017*q


def _wing_point(s, q, hand, upper):
    y, lead, trail, thick = WING(s)
    root = .089*(1-smooth(.34, .84, s))
    camber = (.023+root)*max(0, sin(pi*q))**.81
    return hand*s, y+camber+upper*_section_height(q, thick), lerp(lead, trail, q)


def _wing_root(q, upper):
    span = WING.z[0]
    for _ in range(3):
        _, y, z = _wing_point(span, q, 1, upper)
        width, sill, keel, _ = BODY(z)
        fraction = (y-sill)/(sill-keel)
        span = width*sqrt(max(0, 1-fraction*fraction))-.013
    return span


def _trailing_edge(m, mat, p0, p1, rows, outward):
    for a, b in zip(rows, rows[1:]):
        front0, front1, back1, back0 = p0(a), p0(b), p1(b), p1(a)
        if front0 == back0:
            _face(m, mat, (front0, front1, back1), outward)
        else:
            _face(m, mat, (front0, front1, back1, back0), outward)


def _wings(m, p):
    chords = [(1-cos(pi*i/32))*.5 for i in range(33)]
    bay_chords = sorted((*chords, *MAIN_BAY_CHORD))
    for hand in (-1, 1):
        for upper in (-1, 1):
            def point(s, q):
                return _wing_point(s, q, hand, upper)

            def outward(s, q):
                # The leading edge is rounded all the way around into the other shell.
                return 0, upper*smooth(0, .06, q), -1+smooth(0, .06, q)

            def panel(start, end, color, count, chord_stations):
                def span(t, q):
                    return lerp(start(q), end(q), t)

                _skin(m, p[color], [i/count for i in range(count+1)], chord_stations,
                      lambda t, q: point(span(t, q), q), lambda t, q: outward(span(t, q), q),
                      lambda t, q: _normal(point, outward, span(t, q), q))

            def root_span(q):
                return _wing_root(q, upper)

            def stripe_start(q):
                return 2.46+.27*q

            if upper > 0:
                panel(root_span, stripe_start, "blue", 24, chords)
            else:
                def bay_inner(q):
                    return MAIN_BAY_SPAN[0]

                def bay_outer(q):
                    return MAIN_BAY_SPAN[1]

                panel(root_span, bay_inner, "navy", 4, bay_chords)
                panel(bay_inner, bay_outer, "navy", 12, [q for q in bay_chords if q <= MAIN_BAY_CHORD[0]])
                panel(bay_inner, bay_outer, "navy", 12, [q for q in bay_chords if q >= MAIN_BAY_CHORD[1]])
                panel(bay_outer, stripe_start, "navy", 16, bay_chords)
            panel(stripe_start, lambda q: 2.60+.27*q, "teal", 3, chords)
            panel(lambda q: 2.60+.27*q, lambda q: 2.65+.27*q, "ivory", 1, chords)
            panel(lambda q: 2.65+.27*q, lambda q: WING.z[-1], "amber", 9, chords)
        end_rows = divisions((max(_wing_root(1, 1), _wing_root(1, -1)), *WING.z[1:]), .095)
        _trailing_edge(m, p["seam"], lambda s: _wing_point(s, 1, hand, 1),
                       lambda s: _wing_point(s, 1, hand, -1), end_rows, (0, 0, 1))
        _trailing_edge(m, p["amber"], lambda q: _wing_point(WING.z[-1], q, hand, 1),
                       lambda q: _wing_point(WING.z[-1], q, hand, -1), chords, (hand, 0, 0))

        for s0, s1, q0, q1 in ((.57, .868, .748, .773), (1.275, 1.965, .747, .797),
                               (2.01, 3.06, .777, .805)):
            def stripe(s, t):
                q = lerp(q0, q1, (s-s0)/(s1-s0))+(t-.5)*.014
                return add(_wing_point(s, q, hand, 1), (0, .003, 0))

            _skin(m, p["seam"], samples(s0, s1, .052), (0, 1), stripe, lambda s, t: (0, 1, 0))
            for s, q in ((s0, q0), (s1, q1)):
                _skin(m, p["seam"], (s-.005, s+.005), samples(q, .993, .043),
                      lambda x, t: add(_wing_point(x, t, hand, 1), (0, .003, 0)), lambda x, t: (0, 1, 0))

        lens = "green" if hand > 0 else "red"
        ellipsoid(m, p["navy"], (hand*3.235, .986, .590), (.052, .033, .115), 24, 10)
        ellipsoid(m, p[lens], (hand*3.263, .994, .548), (.035, .023, .079), 20, 10)
        ellipsoid(m, p["white"], (hand*3.258, .994, .646), (.023, .016, .030), 16, 8)


def _tail(m, p):
    for hand in (-1, 1):
        def boom(z, angle):
            x, y, radii_x, radii_y = BOOM(z)
            return hand*(x+radii_x*cos(angle)), y+radii_y*sin(angle), z

        def outward(z, angle):
            return hand*cos(angle), sin(angle), 0

        def opening_z(angle, chord):
            z = .56
            for _ in range(7):
                span = hand*boom(z, angle)[0]
                _, lead, trail, _ = WING(span)
                z = lerp(lead, trail, chord)
            return z

        for a0, a1, color in ((0, pi, "blue"), (pi, 1.13*pi, "teal"),
                              (1.13*pi, 1.87*pi, "navy"), (1.87*pi, tau, "teal")):
            angles = samples(a0, a1, .115)
            if a0 == 0:
                _skin(m, p[color], divisions(BOOM.z, .062), angles, boom, outward)
            else:
                for before in (True, False):
                    def station(t, angle):
                        if before:
                            return lerp(BOOM.z[0], opening_z(angle, MAIN_BAY_CHORD[0]), t)
                        return lerp(opening_z(angle, MAIN_BAY_CHORD[1]), BOOM.z[-1], t)

                    _skin(m, p[color], samples(0, 1, .046 if before else .029), angles,
                          lambda t, a: boom(station(t, a), a), lambda t, a: outward(station(t, a), a),
                          lambda t, a: _normal(boom, outward, station(t, a), a))
        for z, direction in ((BOOM.z[0], -1), (BOOM.z[-1], 1)):
            x, y, _, _ = BOOM(z)
            end = (hand*x, y, z)
            ring = [boom(z, a) for a in samples(0, tau, .12)]
            for a, b in zip(ring, ring[1:]):
                _face(m, p["blue"], (end, a, b), (0, 0, direction))

        for face in (-1, 1):
            def fin(y, q):
                x, lead, trail, thick = FIN(y)
                return hand*(x+face*_section_height(q, thick)), y, lerp(lead, trail, q)

            def over(y, q):
                return hand*face*smooth(0, .05, q), 0, -1+smooth(0, .05, q)

            def elev(t, q):
                return lerp(1.476-.102*q, 1.615-.102*q, t)

            for start, end, color, count in ((lambda q: FIN.z[0], lambda q: elev(0, q), "blue", 12),
                                              (lambda q: elev(0, q), lambda q: elev(.57, q), "teal", 3),
                                              (lambda q: elev(.57, q), lambda q: elev(.73, q), "ivory", 1),
                                              (lambda q: elev(.73, q), lambda q: FIN.z[-1], "amber", 8)):
                def height(t, q):
                    return lerp(start(q), end(q), t)

                _skin(m, p[color], [i/count for i in range(count+1)], [(1-cos(pi*i/25))*.5 for i in range(26)],
                      lambda t, q: fin(height(t, q), q), lambda t, q: over(height(t, q), q),
                      lambda t, q: _normal(fin, over, height(t, q), q))

            for y0, y1 in ((.998, 1.405), (1.514, 1.748)):
                _skin(m, p["seam"], samples(y0, y1, .027), (.729, .742),
                      lambda y, q: add(fin(y, q), (hand*face*.0017, 0, 0)), over)

            if face > 0:
                def tail_number(x, y):
                    z = 2.437-hand*x
                    _, lead, trail, _ = FIN(y)
                    return add(fin(y, (z-lead)/(trail-lead)), (hand*.004, 0, 0))

                _text(m, p["letter_dark"], "31", (0, 1.671), .095, .013, tail_number, (hand, 0, 0))

        def edge(y, q, face):
            x, lead, trail, thick = FIN(y)
            return hand*(x+face*_section_height(q, thick)), y, lerp(lead, trail, q)

        _trailing_edge(m, p["seam"], lambda y: edge(y, 1, 1), lambda y: edge(y, 1, -1),
                       divisions(FIN.z, .051), (0, 0, 1))
        _trailing_edge(m, p["amber"], lambda q: edge(FIN.z[-1], q, 1), lambda q: edge(FIN.z[-1], q, -1),
                       samples(.0, 1, .04), (0, 1, 0))

    def horizontal(x, q, upper):
        y, lead, trail, thick = STABILIZER(abs(x))
        return x, y+upper*_section_height(q, thick), lerp(lead, trail, q)

    tail_span = samples(-STABILIZER.z[-1], STABILIZER.z[-1], .068)
    chords = [(1-cos(pi*i/26))*.5 for i in range(27)]
    for upper in (-1, 1):
        _skin(m, p["blue" if upper > 0 else "navy"], tail_span, chords, lambda x, q: horizontal(x, q, upper),
              lambda x, q: (0, upper*smooth(0, .055, q), -1+smooth(0, .055, q)))
        for x0, x1 in ((-.96, -.105), (.105, .96)):
            _skin(m, p["seam"], samples(x0, x1, .07), (.722, .744),
                  lambda x, q: add(horizontal(x, q, upper), (0, upper*.002, 0)), lambda x, q: (0, upper, 0))
    _trailing_edge(m, p["seam"], lambda x: horizontal(x, 1, 1), lambda x: horizontal(x, 1, -1), tail_span, (0, 0, 1))


SCOOP = Profile([
    (.687, .236, 1.281, .163), (.763, .251, 1.296, .165), (.941, .259, 1.304, .167),
    (1.18, .246, 1.270, .169), (1.43, .207, 1.204, .147),
    (1.67, .149, 1.129, .108), (1.86, .074, 1.114, .048), (1.92, .012, 1.118, .014),
])


def _jet(m, p):
    fore, aft = SCOOP.z[0], SCOOP.z[-1]
    angles = samples(0, tau, .098)

    def scoop(z, a):
        width, cy, height = SCOOP(z)
        sweep = (1-smooth(fore, 1.10, z))*.054*(1-sin(a))
        return width*cos(a), cy+height*sin(a), z+sweep

    _skin(m, p["blue"], divisions(SCOOP.z, .039), angles, scoop, lambda z, a: (cos(a), sin(a), 0))
    mouth = Profile([(0, .236, 1.281, .163, 0), (.17, .227, 1.281, .154, -.015),
                     (.38, .212, 1.281, .139, -.017), (.61, .202, 1.280, .129, -.008),
                     (1, .195, 1.279, .123, .021)])
    throat = Profile([(0, .195, 1.279, .123, .021), (.24, .182, 1.251, .112, .104),
                      (.56, .172, 1.190, .100, .205), (1, .151, 1.081, .081, .398)])

    def duct(profile, t, a):
        width, y, height, depth = profile(t)
        sweep = .054*(1-sin(a))*(1-smooth(.020, .36, depth))
        return width*cos(a), y+height*sin(a), fore+depth+sweep

    # This profile turns continuously from the outer rim towards the bore.
    # The tangent cross product follows the turn without reversing at the lip.
    _skin(m, p["steel"], divisions(mouth.z, .083), angles, lambda t, a: duct(mouth, t, a), None)
    _skin(m, p["cavity"], divisions(throat.z, .11), angles, lambda t, a: duct(throat, t, a), None)
    for z, point, mat, orient in ((aft, lambda a: scoop(aft, a), "blue", 1),
                                  (fore+.398, lambda a: duct(throat, 1, a), "cavity", -1)):
        center = (0, 1.118 if orient > 0 else 1.081, z)
        for a, b in zip(angles, angles[1:]):
            _face(m, p[mat], (center, point(a), point(b)), (0, 0, orient))

    axis = (0, 0, 1)
    center = (0, .944, 0)
    _lathe(m, p["hot"], center, axis, [(1.995, .206), (2.030, .208), (2.051, .204),
           (2.111, .200), (2.150, .195)], 48)
    _lathe(m, p["steel"], center, axis, [(2.150, .195), (2.180, .184), (2.186, .177),
           (2.187, .167), (2.178, .158)], 48)
    _lathe(m, p["cavity"], center, axis, [(2.178, .158), (2.125, .153), (2.015, .148),
           (1.965, .138), (1.957, 0)], 48)
    _lathe(m, p["hot"], center, axis, [(1.958, .051), (1.991, .050), (2.011, .036), (2.031, .010),
           (2.034, 0)], 24)
    for j in range(10):
        a = tau*j/10
        vane = [(r*cos(a+b), .944+r*sin(a+b), z) for r, b, z in
                ((.047, -.032, 1.982), (.130, .081, 1.971), (.132, .142, 1.970), (.047, .004, 1.977))]
        _face(m, p["hot"], vane, axis)
    for j in range(12):
        a = tau*j/12
        ellipsoid(m, p["steel"], (.206*cos(a), .944+.206*sin(a), 2.038), (.005, .005, .008), 10, 5)


# The geometric lettering stays legible at the same mip level as the pinstripes.
GLYPHS = {
    "A": (((0, 0), (.23, 1), (.43, 1), (.64, 0)), ((.12, .43), (.53, .43))),
    "B": (((0, 0), (0, 1), (.45, 1), (.59, .87), (.59, .65), (.44, .54), (0, .54)),
          ((.44, .54), (.63, .41), (.63, .14), (.49, 0), (0, 0))),
    "C": (((.63, .92), (.48, 1), (.16, 1), (0, .82), (0, .18), (.16, 0), (.51, 0), (.63, .08)),),
    "D": (((0, 0), (0, 1), (.38, 1), (.63, .81), (.63, .20), (.38, 0), (0, 0)),),
    "E": (((.63, 1), (0, 1), (0, 0), (.64, 0)), ((0, .53), (.49, .53))),
    "G": (((.62, .88), (.52, 1), (.16, 1), (0, .82), (0, .16), (.16, 0), (.62, 0),
           (.62, .46), (.37, .46)),),
    "H": (((0, 0), (0, 1)), ((0, .53), (.63, .53)), ((.63, 1), (.63, 0))),
    "I": (((.10, 0), (.53, 0)), ((.32, 0), (.32, 1)), ((.10, 1), (.53, 1))),
    "J": (((.09, 1), (.59, 1), (.59, .17), (.42, 0), (.16, 0), (.03, .14)),),
    "L": (((0, 1), (0, 0), (.64, 0)),),
    "M": (((0, 0), (0, 1), (.32, .56), (.64, 1), (.64, 0)),),
    "N": (((0, 0), (0, 1), (.64, 0), (.64, 1)),),
    "P": (((0, 0), (0, 1), (.48, 1), (.64, .86), (.64, .63), (.48, .50), (0, .50)),),
    "R": (((0, 0), (0, 1), (.48, 1), (.64, .86), (.64, .67), (.48, .52), (0, .52)), ((.31, .52), (.64, 0))),
    "S": (((.63, .91), (.48, 1), (.17, 1), (0, .85), (0, .67), (.17, .52), (.48, .47),
           (.64, .30), (.64, .15), (.48, 0), (.14, 0), (0, .10)),),
    "T": (((0, 1), (.64, 1)), ((.32, 0), (.32, 1))),
    "0": (((.15, 0), (0, .16), (0, .84), (.15, 1), (.47, 1), (.62, .84), (.62, .16), (.47, 0), (.15, 0)),),
    "1": (((.15, .81), (.36, 1), (.36, 0)), ((.10, 0), (.61, 0))),
    "3": (((.04, .94), (.18, 1), (.48, 1), (.63, .86), (.63, .68), (.45, .54), (.26, .54)),
          ((.45, .54), (.63, .37), (.63, .15), (.48, 0), (.16, 0), (.02, .08))),
    "-": (((.09, .49), (.56, .49)),),
}


def _stroke(m, mat, path, width, point, outward):
    side_vectors = [unit((y0-y1, x1-x0, 0)) for (x0, y0), (x1, y1) in zip(path, path[1:])]
    closed = path[0] == path[-1]
    offsets = []
    for i in range(len(path)):
        before = side_vectors[i-1] if i > 0 or closed else side_vectors[0]
        after = side_vectors[i % len(side_vectors)] if i < len(side_vectors) or closed else side_vectors[-1]
        miter = unit(add(before, after))
        offsets.append(mul(miter, width*.5/max(.45, dot(miter, after))))

    def toward(x, y):
        return outward

    for i, ((x0, y0), (x1, y1)) in enumerate(zip(path, path[1:])):
        ticks = samples(0, 1, .032/max(.032, abs(x1-x0), abs(y1-y0)))
        left, right = offsets[i:i+2]
        for t0, t1 in zip(ticks, ticks[1:]):
            a, b = lerp(x0, x1, t0), lerp(y0, y1, t0)
            c, d = lerp(x0, x1, t1), lerp(y0, y1, t1)
            u, v = lerp(left[0], right[0], t0), lerp(left[1], right[1], t0)
            w, x = lerp(left[0], right[0], t1), lerp(left[1], right[1], t1)
            corners = ((a-u, b-v), (c-w, d-x), (c+w, d+x), (a+u, b+v))
            _face(m, mat, tuple(point(*xy) for xy in corners), outward,
                  tuple(_normal(point, toward, *xy) for xy in corners))


def _text(m, mat, value, center, height, weight, point, outward, italic=0):
    x0 = center[0]-(len(value)*.844-.204)*height*.5
    y0 = center[1]-height*.5
    for i, char in enumerate(value):
        if char == " ":
            continue
        for stroke in GLYPHS[char]:
            _stroke(m, mat, [(x0+(i*.844+x+italic*y)*height, y0+y*height) for x, y in stroke],
                    weight, point, outward)


def _circle(x, y, size_x, size_y, count=24):
    return [(x+size_x*cos(tau*j/count), y+size_y*sin(tau*j/count)) for j in range(count)]


def _rect(x, y, w, h):
    return ((x-w*.5, y-h*.5), (x+w*.5, y-h*.5), (x+w*.5, y+h*.5), (x-w*.5, y+h*.5))


def _round_rect(x, y, w, h, r):
    corners = ((x+w*.5-r, y+h*.5-r), (x-w*.5+r, y+h*.5-r),
               (x-w*.5+r, y-h*.5+r), (x+w*.5-r, y-h*.5+r))
    return [(cx+r*cos(tau*(i+j/4)/4), cy+r*sin(tau*(i+j/4)/4))
            for i, (cx, cy) in enumerate(corners) for j in range(5)]


def _livery(m, p):
    for hand in (-1, 1):
        def flank(x, y):
            z = -hand*x
            width, rail, keel, deck = BODY(z)
            radius = rail-keel if y <= rail else deck-rail
            return hand*(width*sqrt(max(.0, 1-((y-rail)/radius)**2))+.0042), y, z

        _text(m, p["ivory"], "CINDER", (hand*1.638, .902), .095, .014, flank, (hand, 0, 0), .13)
        _text(m, p["amber"], "M1", (hand*1.191, .905), .091, .014, flank, (hand, 0, 0), .14)
        _text(m, p["ivory"], "LB-031", (-hand*.899, .981), .073, .011, flank, (hand, 0, 0), .08)
        for shift in (-.063, -.030, .003):
            x = hand*2.091+shift
            _flat(m, p["amber"], ((x, .851), (x+.014, .851), (x+.063, .917), (x+.046, .917)), flank, (hand, 0, 0))
        for z, y in ((-1.02, .937), (-1.074, .936), (.363, .979), (.438, .976)):
            _flat(m, p["steel"], _circle(-hand*z, y, .0045, .0045, 12),
                  lambda x, y: add(flank(x, y), (hand*.0008, 0, 0)), (hand, 0, 0))

        def wing_mark(u, z):
            span = 2.172-hand*u
            _, lead, trail, _ = WING(span)
            return add(_wing_point(span, (z-lead)/(trail-lead), hand, 1), (0, .006, 0))

        _text(m, p["ivory"], "31", (0, .406), .348, .043, wing_mark, (0, 1, 0), .12)

    def hatch(z, x):
        width, rail, _, deck = BODY(z)
        return x, rail+(deck-rail)*sqrt(max(0, 1-(x/width)**2))+.002, z

    hatch_line = _round_rect(-2.024, 0, .558, .317, .056)
    _stroke(m, p["seam"], [*hatch_line, hatch_line[0]], .0065, hatch, (0, 1, 0))
    for z in (-2.218, -1.839):
        for x in (-.120, .120):
            _flat(m, p["steel"], _circle(z, x, .006, .006, 10), hatch, (0, 1, 0))

    def walk(s, t):
        start, end = lerp(.532, .574, t), lerp(.831, .884, t)
        return add(_wing_point(lerp(start, end, s), lerp(.249, .684, t), -1, 1), (0, .004, 0))

    _skin(m, p["steps"], samples(0, 1, .14), samples(0, 1, .08), walk, lambda x, y: (0, 1, 0))
    _text(m, p["ivory"], "STEP", (.51, .20), .077, .012,
          lambda x, y: add(walk(x, y), (0, .0028, 0)), (0, 1, 0))
    for i in range(12):
        q = .29+i*.030
        _skin(m, p["liner"], (.06, .94), (q, q+.0032), lambda s, t: add(walk(s, t), (0, .001, 0)),
              lambda s, t: (0, 1, 0))

    def cap(s, z, offset):
        _, lead, trail, _ = WING(s)
        return add(_wing_point(s, (z-lead)/(trail-lead), 1, 1), (0, offset, 0))

    for radius, color, lift in ((.063, "seam", .003), (.051, "steel", .004), (.041, "navy", .0055)):
        _flat(m, p[color], _circle(1.405, .325, radius, radius), lambda x, y: cap(x, y, lift), (0, 1, 0))
    _flat(m, p["hot"], _round_rect(1.405, .325, .051, .012, .005), lambda x, y: cap(x, y, .007), (0, 1, 0))
    _text(m, p["ivory"], "JET A", (1.405, .424), .035, .004,
          lambda x, y: cap(x, y, .003), (0, 1, 0))

    # Pitot under the port leading edge, white position lamp at the tailplane's trailing cap.
    tube(m, p["hot"], [(-2.147, .824, -.097), (-2.147, .801, -.192), (-2.147, .800, -.319)], .011, 12)
    tube(m, p["chrome"], [(-2.147, .800, -.307), (-2.147, .800, -.408)], .006, 12)
    ellipsoid(m, p["white"], (0, 1.453, 2.668), (.041, .023, .034), 18, 8)


def _cockpit_tub(m, p):
    def floor(z):
        return .623+.040*smooth(-.48, .47, z)

    def width(z, y):
        w, rail, keel, _ = BODY(z)
        return w*sqrt(max(0, 1-((rail-y)/(rail-keel))**2))-.041

    start, end = CANOPY.z[0], .60
    stations = divisions((start, -1.21, -.57, -.22, .21, end), .073)
    _skin(m, p["deck"], stations, (-1, 0, 1),
          lambda z, t: (t*width(z, floor(z)), floor(z), z), lambda z, t: (0, 1, 0))
    def bulkhead(u, v):
        z = -1.446
        y = lerp(floor(z), BODY(z)[1]-.018, v)
        return width(z, y)*u, y, z

    _skin(m, p["deck"], (-1, 0, 1), samples(0, 1, .10), bulkhead, lambda u, v: (0, 0, 1))
    for hand in (-1, 1):
        def wall(z, t):
            y = lerp(floor(z), BODY(z)[1]-.027, t)
            return hand*width(z, y), y, z

        _skin(m, p["liner"], stations, samples(0, .746, .115), wall, lambda z, t: (-hand, 0, 0))
        _skin(m, p["carbon"], stations, samples(.746, 1, .081), wall, lambda z, t: (-hand, 0, 0))
        tube(m, p["deck"], [add(wall(z, .955), (-hand*.005, 0, 0)) for z in stations], .019, 8)
        tube(m, p["steel"], [(hand*.151, floor(z)+.017, z) for z in (-.849, -.45, -.135, .12)], .010, 10)
        rounded_box(m, p["carbon"], (hand*.336, .828, -.478), (.081, .070, .456), .018, hand*4)
        rounded_box(m, p["liner"], (hand*.334, .863, -.462), (.060, .025, .391), .011, hand*4)
        tube(m, p["hot"], [(hand*.155, .654, -1.122), (hand*.154, .722, -1.283)], .015, 10)
        rounded_box(m, p["steel"], (hand*.155, .738, -1.275), (.101, .112, .038), .012)
        for j in range(3):
            rounded_box(m, p["deck"], (hand*.155, .712+j*.022, -1.254), (.078, .008, .015), .004)

    for z in (-1.10, -1.051, -1.002, -.953, -.904):
        rounded_box(m, p["liner"], (0, floor(z)+.005, z), (.299, .012, .013), .005)

    # The rear equipment deck ends in a bulkhead that closes the aft cockpit.
    rounded_box(m, p["liner"], (0, .850, .483), (.686, .441, .228), .095)
    rounded_box(m, p["deck"], (0, 1.056, .416), (.662, .061, .343), .030)
    rounded_box(m, p["carbon"], (0, 1.082, .437), (.338, .024, .189), .024)
    for x in (-.116, -.077, .077, .116):
        rounded_box(m, p["hot"], (x, 1.096, .466), (.018, .009, .094), .004)
    rounded_box(m, p["amber"], (0, 1.096, .394), (.095, .012, .024), .005)


SEAT_BACK = Profile([
    (0, .199, .755, -.178), (.17, .226, .854, -.150), (.39, .219, .989, -.092),
    (.59, .228, 1.111, -.025), (.71, .212, 1.184, .018),
    (.82, .151, 1.259, .061), (.91, .126, 1.323, .087), (1, .096, 1.373, .101),
])


def _seat_back(u, v):
    width, h, z = SEAT_BACK(v)
    edge = abs(u)
    bolster = smooth(.50, .83, edge)*(1-smooth(.85, 1, edge))
    return width*u, h-.022*edge*edge*smooth(.90, 1, v), z-.043*(1-edge**3)-.033*bolster


def _seat_pan(u, v):
    edge = abs(u)
    width = .209+.018*sin(pi*v)
    z = lerp(-.669, -.153, v)+.042*(1-smooth(0, .32, v))*edge**2
    crown = .038*smooth(.55, .81, edge)*(1-smooth(.87, 1, edge))
    y = .753+.025*sin(pi*v)+crown-.013*edge*edge
    return width*u, y, z


def _belt(m, mat, path, width, outward, across=(1, 0, 0)):
    left = mul(across, -width*.5)
    right = mul(across, width*.5)
    for a, b in zip(path, path[1:]):
        _face(m, mat, (add(a, left), add(b, left), add(b, right), add(a, right)), outward)


def _seat(m, p):
    rounded_box(m, p["carbon"], (0, .697, -.405), (.436, .116, .532), .047)
    back_rows, pan_rows = divisions(SEAT_BACK.z, .047), samples(0, 1, .047)
    for point, rows, out, shell_depth in ((_seat_back, back_rows, (0, 0, -1), (0, 0, .048)),
                                         (_seat_pan, pan_rows, (0, 1, 0), (0, -.048, 0))):
        for start, end, color in ((-1, -.87, "carbon"), (-.87, -.57, "bolster"), (-.57, .57, "cushion"),
                                  (.57, .87, "bolster"), (.87, 1, "carbon")):
            _skin(m, p[color], samples(start, end, .125), rows, point, lambda u, v: out)
        _skin(m, p["carbon"], samples(-1, 1, .125), rows,
              lambda u, v: add(point(u, v), shell_depth), lambda u, v: mul(out, -1))
        for side in (-1, 1):
            _trailing_edge(m, p["bolster"], lambda v: point(side, v),
                           lambda v: add(point(side, v), shell_depth), rows, (side, 0, 0))
            for i in range(19):
                t = .042+i*.049
                tube(m, p["stitch"], [add(point(side*.596, v), mul(out, .0018)) for v in (t, t+.030)], .0017, 5)
        for v in (0, 1):
            end_normal = (0, 2*v-1, 0) if out[2] else (0, 0, 2*v-1)
            _trailing_edge(m, p["bolster"], lambda u: point(u, v), lambda u: add(point(u, v), shell_depth),
                           samples(-1, 1, .125), end_normal)

    for t in (.226, .418, .609, .800):
        _skin(m, p["bolster"], samples(-.515, .515, .12), (t-.0029, t+.0029),
              lambda u, v: add(_seat_pan(u, v), (0, .0019, 0)), lambda u, v: (0, 1, 0))
    for t in (.245, .457, .670):
        _skin(m, p["bolster"], samples(-.528, .528, .12), (t-.0034, t+.0034),
              lambda u, v: add(_seat_back(u, v), (0, 0, -.0019)), lambda u, v: (0, 0, -1))

    for hand in (-1, 1):
        shoulder = [add(_seat_back(hand*u, v), (0, 0, -.012)) for u, v in
                    ((.62, .901), (.62, .801), (.51, .691), (.49, .52), (.44, .32), (.40, .15))]
        shoulder.extend(((hand*.071, .846, -.324), (hand*.039, .816, -.424)))
        _belt(m, p["web_edge"], shoulder, .047, (0, .45, -.8))
        _belt(m, p["web"], [add(q, (0, .0012, -.0015)) for q in shoulder], .036, (0, .45, -.8))
        x, y, z = shoulder[3]
        rounded_box(m, p["steel"], (x, y, z-.004), (.052, .043, .014), .007)
        rounded_box(m, p["seal"], (x, y, z-.014), (.035, .018, .005), .002)
        lap = [(hand*.212, .768, -.352), (hand*.161, .814, -.367), (hand*.101, .811, -.399),
               (hand*.035, .815, -.428)]
        _belt(m, p["web_edge"], lap, .051, (0, 1, 0), (0, 0, 1))
        _belt(m, p["web"], [add(q, (0, .0018, 0)) for q in lap], .041, (0, 1, 0), (0, 0, 1))
    rounded_box(m, p["chrome"], (0, .819, -.428), (.095, .025, .078), .012)
    rounded_box(m, p["red"], (0, .835, -.428), (.044, .014, .037), .006)


def _instrument_panel(m, p):
    forward = (0, .30, 1)

    def at(x, y, height=0):
        return x, y, -1.228-.285*(y-.871)+height

    outline = ((-.346, .858), (-.351, .964), (-.330, 1.085), (-.283, 1.141),
               (-.202, 1.160), (.202, 1.160), (.283, 1.141), (.330, 1.085), (.351, .964), (.346, .858))
    _flat(m, p["carbon"], outline, at, forward)
    _flat(m, p["deck"], outline, lambda x, y: at(x, y, -.083), mul(forward, -1))
    for a, b in zip(outline, (*outline[1:], outline[0])):
        m.quad(p["deck"], at(*a), at(*b), at(*b, -.083), at(*a, -.083))
    tube(m, p["deck"], [at(x, y+.005, .004) for x, y in outline[1:-1]], .017, 10)

    # Close the space under the windshield with the molded glare shield.
    def coaming(t, a):
        start = CANOPY.z[0]
        w, sill, _, crown = BODY(start)
        x0, y0 = (w-.008)*sin(a), sill+(crown-sill)*cos(a)-.009
        end = at(.349*sin(a), .966+.195*cos(a), -.039)
        return lerp(x0, end[0], t), lerp(y0, end[1], t), lerp(start-.012, end[2], t)

    _skin(m, p["deck"], samples(0, 1, .106), samples(-pi/2, pi/2, .090), coaming, lambda t, a: (0, 1, 0))
    for side in (-1, 1):
        def closing_panel(t, v):
            x, y, z = coaming(t, side*pi/2)
            width, sill, keel, _ = BODY(z)
            target = side*(width*sqrt(1-(.032/(sill-keel))**2)-.041)
            return lerp(x, target, v), lerp(y, sill-.032, v), z

        _skin(m, p["carbon"], samples(0, 1, .12), (0, 1), closing_panel, lambda t, v: (-side, .1, 0))

    def surface(color, shape, height):
        _flat(m, p[color], shape, lambda x, y: at(x, y, height), forward)

    def lines(color, shape, width, height):
        _stroke(m, p[color], shape, width, lambda x, y: at(x, y, height), forward)

    def letters(color, value, xy, size, height):
        _text(m, p[color], value, xy, size, size*.125, lambda x, y: at(x, y, height), forward)

    for x, y, w, h in ((-.086, 1.023, .314, .176), (.182, 1.029, .204, .159)):
        surface("steel", _round_rect(x, y, w+.011, h+.010, .013), .003)
        surface("deck", _round_rect(x, y, w+.004, h+.005, .012), .005)
        surface("screen", _round_rect(x, y, w-.024, h-.022, .007), .007)
    surface("pfd_sky", _rect(-.086, 1.052, .240, .091), .008)
    surface("pfd_earth", _rect(-.086, .989, .240, .054), .008)
    lines("pixel", [(-.205, 1.016), (.033, 1.016)], .0022, .0095)
    for j in (-2, -1, 1, 2):
        y = 1.016+j*.018
        dx = .020 if abs(j) == 1 else .030
        lines("pixel", [(-.086-dx, y), (-.086+dx, y)], .0015, .0095)
    lines("amber", [(-.155, 1.020), (-.113, 1.020), (-.113, 1.010), (-.101, 1.010)], .0032, .0105)
    lines("amber", [(-.070, 1.010), (-.058, 1.010), (-.058, 1.020), (-.016, 1.020)], .0032, .0105)
    for x, data in ((-.217, "0"), (.048, "31")):
        surface("deck", _rect(x, 1.020, .025, .105), .010)
        letters("pixel", data, (x, 1.025), .009, .012)
        for j in range(5):
            y = .975+j*.018
            lines("pixel", [(x-.008, y), (x-.002, y)], .0014, .011)
    letters("pixel", "HDG 310", (-.086, .951), .009, .0105)

    surface("map", _round_rect(.182, 1.030, .174, .128, .006), .008)
    surface("map_land", ((.095, .966), (.181, .966), (.167, .996), (.181, 1.019), (.162, 1.045),
                        (.196, 1.060), (.186, 1.094), (.095, 1.094)), .009)
    lines("pixel", [(.181, .967), (.167, .996), (.181, 1.019), (.162, 1.045), (.196, 1.060), (.186, 1.093)], .0016, .010)
    lines("route", [(.135, .986), (.173, 1.021), (.231, 1.044), (.245, 1.073)], .0035, .011)
    surface("ivory", ((.178, 1.026), (.167, 1.025), (.173, 1.015)), .012)
    for x, y in ((.136, .986), (.245, 1.074), (.231, 1.044)):
        surface("pixel", _circle(x, y, .0031, .0031, 12), .012)
    letters("pixel", "LB", (.232, 1.081), .009, .012)

    # Two independent standby dials, telltale lamps, switches and dimmer knobs.
    for y, tip in ((1.046, 1.4), (.969, 2.5)):
        x = -.286
        surface("steel", _circle(x, y, .033, .033), .004)
        surface("deck", _circle(x, y, .028, .028), .006)
        for i in range(9):
            a = -.23+4.92*i/8
            lines("ivory", [(x+.020*cos(a), y+.020*sin(a)), (x+.024*cos(a), y+.024*sin(a))], .0018, .009)
        lines("amber", [(x, y), (x+.020*cos(tip), y+.020*sin(tip))], .0024, .009)
        surface("steel", _circle(x, y, .0045, .0045, 12), .0105)
    for i, x in enumerate((-.287, -.223, -.166, -.109, -.052, .005, .063, .120, .178, .236, .288)):
        y = .895
        surface("steel", _circle(x, y, .013, .013, 16), .004)
        top = at(x-.002, y+.007, .023)
        tube(m, p["ivory" if i % 4 == 2 else "hot"], [at(x, y, .006), top], .0049, 8)
        surface("green" if i in (0, 1, 2) else "amber" if i == 6 else "screen",
                _round_rect(x, y+.027, .019, .008, .003), .004)
    letters("ivory", "JET", (.181, .870), .011, .005)


def _controls(m, p):
    up = (0, 1, 0)
    boot = (0, 0, -.731)
    _lathe(m, p["carbon"], boot, up, [(.630, 0), (.633, .064), (.644, .065), (.652, .047),
           (.658, .051), (.668, .036), (.675, .041), (.686, .025), (.697, .021), (.707, .017)], 24)
    tube(m, p["steel"], [(0, .696, -.731), (0, .781, -.742), (0, .845, -.775), (0, .898, -.776)], .015, 14)
    rounded_box(m, p["carbon"], (0, .906, -.775), (.061, .137, .061), .024, -9)
    for y in (.866, .887, .908, .929):
        rounded_box(m, p["deck"], (0, y, -.748), (.055, .011, .015), .005, -9)
    ellipsoid(m, p["red"], (-.012, .967, -.778), (.010, .009, .010), 12, 6)
    rounded_box(m, p["steel"], (.015, .949, -.746), (.017, .015, .008), .004)

    rounded_box(m, p["carbon"], (-.331, .879, -.480), (.083, .032, .180), .012)
    rounded_box(m, p["hot"], (-.331, .896, -.478), (.029, .008, .129), .004)
    rounded_box(m, p["cavity"], (-.331, .901, -.476), (.012, .008, .101), .004)
    tube(m, p["steel"], [(-.331, .899, -.442), (-.332, .960, -.461), (-.319, .979, -.464)], .009, 10)
    rounded_box(m, p["carbon"], (-.313, .981, -.461), (.080, .033, .045), .012)
    rounded_box(m, p["amber"], (-.276, .980, -.462), (.018, .026, .035), .006)

    rounded_box(m, p["deck"], (.334, .884, -.488), (.071, .027, .238), .010)
    for v in range(4):
        z = -.542+v*.039
        tube(m, p["steel"], [(.341, .893, z), (.340, .918, z-.008)], .005, 8)
        rounded_box(m, p["liner"], (.318, .899, z), (.012, .009, .017), .003)
    tube(m, p["seal"], [(-.395, .873, -.358), (-.382, .840, -.335), (-.368, .800, -.363),
                         (-.357, .765, -.417), (-.344, .781, -.467)], .0048, 7)


def _wheel(m, p, node, axle, width):
    wheel = m.part(node, axle)
    axis = (1, 0, 0)
    radius = axle[1]

    def profile(mat, rows):
        _lathe(wheel, p[mat], axle, axis, [(x*width, r*radius) for x, r in rows], 48)

    profile("wall", [(-.46, .562), (-.49, .655), (-.50, .741), (-.47, .850),
                     (-.415, .938), (-.325, .979), (-.258, .994)])
    profile("wall", [(.258, .994), (.325, .979), (.415, .938), (.47, .850),
                     (.50, .741), (.49, .655), (.46, .562)])
    for color, rows in (("tread", ((-.258, .994), (-.193, 1), (-.118, 1))),
                        ("groove", ((-.118, 1), (-.100, .973), (-.075, .973), (-.052, 1))),
                        ("tread", ((-.052, 1), (0, 1), (.052, 1))),
                        ("groove", ((.052, 1), (.075, .973), (.100, .973), (.118, 1))),
                        ("tread", ((.118, 1), (.193, 1), (.258, .994)))):
        profile(color, rows)

    # Cast rim, recessed brake disc and raised bolt flange.
    profile("rim_dark", [(-.425, 0), (-.425, .284), (-.418, .495), (-.358, .526),
                         (.358, .526), (.418, .495), (.425, .284), (.425, 0)])
    profile("chrome", [(-.416, .476), (-.464, .541), (-.466, .587), (-.434, .638), (-.402, .643)])
    profile("chrome", [(.402, .643), (.434, .638), (.466, .587), (.464, .541), (.416, .476)])
    profile("steel", [(-.622, 0), (-.622, .117), (-.574, .214), (-.47, .258),
                      (.47, .258), (.574, .214), (.622, .117), (.622, 0)])

    for hand in (-1, 1):
        for i in range(5):
            a = tau*i/5
            coords = ((.183, -.37, .490), (.426, -.105, .433), (.551, .004, .448),
                      (.549, .165, .450), (.406, .146, .434), (.189, .381, .493))
            ring = [(r*cos(a+b), r*sin(a+b), level) for r, b, level in coords]
            vertices, indices = polygon([(y, z) for y, z, _ in ring])
            depths = {(y, z): level for y, z, level in ring}
            local = [add(axle, (hand*depths[(y, z)]*width, radius*y, radius*z)) for y, z in vertices]
            for j, k, l in indices:
                _face(wheel, p["steel"], (local[j], local[k], local[l]), (hand, 0, 0))
            at = add(axle, (hand*.552*width, radius*.182*cos(a+.19), radius*.182*sin(a+.19)))
            ellipsoid(wheel, p["chrome"], at, (.007, .007, .007), 10, 5)
        profile("wall", [(hand*.464, .671), (hand*.485, .698), (hand*.476, .718)]
                if hand < 0 else [(hand*.476, .718), (hand*.485, .698), (hand*.464, .671)])
        mark = add(axle, (hand*.49*width, radius*.765, -.014))
        ellipsoid(wheel, p["amber"], mark, (.0026, .0054, .0054), 10, 5)


def _swing_z(point, angle, pivot=(0, 0, 0)):
    x, y, z = sub(point, pivot)
    c, s = cos(radians(angle)), sin(radians(angle))
    return add(pivot, (x*c-y*s, x*s+y*c, z))


def _well_cover(m, p, name, pivot, parked, spans, chords, point, hand):
    cover = m.part(name, pivot)

    def posed(s, q, depth=0):
        return _swing_z(add(point(s, q), (0, depth, 0)), parked, pivot)

    def inside(s, q):
        return posed(s, q, .014)

    _skin(cover, p["navy"], spans, chords, posed, lambda s, q: _swing_z((0, -1, 0), parked))
    _skin(cover, p["liner"], spans, chords, inside, lambda s, q: _swing_z((0, 1, 0), parked))
    for at, side in ((spans[0], -hand), (spans[-1], hand)):
        _trailing_edge(cover, p["navy"], lambda q: posed(at, q), lambda q: inside(at, q),
                       chords, _swing_z((side, 0, 0), parked))
    for at, side in ((chords[0], -1), (chords[-1], 1)):
        _trailing_edge(cover, p["navy"], lambda s: posed(s, at), lambda s: inside(s, at),
                       spans, _swing_z((0, 0, side), parked))
    for t in (.18, .74):
        q = lerp(chords[0], chords[-1], t)
        rib = [posed(lerp(spans[0], spans[-1], i/6), q, .018) for i in range(1, 6)]
        tube(cover, p["hot"], rib, .0055, 7)


def _nose_well(m, p):
    fore, aft = NOSE_BAY_Z
    stations = [z for z in _body_rows() if fore <= z <= aft]

    def roof(z):
        return BODY(z)[3]-.037

    _skin(m, p["liner"], stations, (-NOSE_BAY_HALF, 0, NOSE_BAY_HALF),
          lambda z, x: (x, roof(z), z), lambda z, x: (0, -1, 0))
    for hand, name, pivot, parked, _ in NOSE_DOORS:
        offset = hand*NOSE_BAY_HALF
        _skin(m, p["cavity"], stations, (0, 1),
              lambda z, t: (offset, lerp(_nose_belly(offset, z)[1], roof(z), t), z),
              lambda z, t: (-hand, 0, 0))
        tube(m, p["seal"], [_nose_belly(offset, z) for z in stations], .0065, 8)
        _well_cover(m, p, name, pivot, parked, samples(.003, NOSE_BAY_HALF-.003, .028),
                    samples(fore+.003, aft-.003, .032),
                    lambda s, z: add(_nose_belly(hand*s, z), (0, -.001, 0)), hand)
        for z in (-2.264, -1.748):
            x, y, _ = pivot
            tube(m, p["steel"], [(x, y, z-.022), (x, y, z+.022)], .012, 12)
            tube(m, p["navy"], [(x, y, z), _nose_belly(x+.014*hand, z)], .012, 10)
    for z, orientation in ((fore, 1), (aft, -1)):
        _skin(m, p["cavity"], samples(-NOSE_BAY_HALF, NOSE_BAY_HALF, .027), (0, 1),
              lambda x, t: (x, lerp(_nose_belly(x, z)[1], roof(z), t), z), lambda x, t: (0, 0, orientation))


def _wing_and_boom(s, q, hand, upper):
    x, y, z = _wing_point(s, q, hand, upper)
    boom_x, cy, half, height = BOOM(z)
    section_x = (s-boom_x)/half
    if abs(section_x) < 1:
        boom_y = cy+upper*height*sqrt(1-section_x*section_x)
        y = max(y, boom_y) if upper > 0 else min(y, boom_y)
    return x, y, z


def _main_hatch(s, q, hand):
    x, _, z = _wing_point(s, q, hand, -1)
    span = smooth(*MAIN_HATCH_SPAN, s)
    fore, aft = MAIN_HATCH_CHORD
    along = (q-fore)/(aft-fore)
    return x, .547+.024*(1-sin(pi*span))+.021*(2*along-1)**2, z


def _main_well(m, p, hand):
    s0, s1 = MAIN_BAY_SPAN
    q0, q1 = MAIN_BAY_CHORD
    u0, u1 = MAIN_HATCH_SPAN
    v0, v1 = MAIN_HATCH_CHORD

    def ceiling(s, q):
        return add(_wing_and_boom(s, q, hand, 1), (0, -.008, 0))

    _skin(m, p["cavity"], samples(s0, s1, .038), samples(q0, q1, .025), ceiling, lambda s, q: (0, -1, 0))
    for airframe, hatch, outward in (
            (lambda t: (s0, lerp(q0, q1, t)), lambda t: (u0, lerp(v0, v1, t)), (-hand, -.35, 0)),
            (lambda t: (s1, lerp(q0, q1, t)), lambda t: (u1, lerp(v0, v1, t)), (hand, -.35, 0)),
            (lambda t: (lerp(s0, s1, t), q0), lambda t: (lerp(u0, u1, t), v0), (0, -.3, -1)),
            (lambda t: (lerp(s0, s1, t), q1), lambda t: (lerp(u0, u1, t), v1), (0, -.3, 1))):
        def surround(t, v):
            a = _wing_and_boom(*airframe(t), hand, -1)
            b = _main_hatch(*hatch(t), hand)
            return add(mul(a, 1-v), mul(b, v))

        def liner(t, v):
            floor = _main_hatch(*hatch(t), hand)
            top = ceiling(*airframe(t))
            return add(mul(floor, 1-v), mul(top, v))

        rows = samples(0, 1, .042)
        _skin(m, p["navy"], rows, (0, .4, 1), surround, lambda t, v: outward)
        _skin(m, p["liner"], rows, (0, 1), liner, lambda t, v: mul(outward, -1))
        tube(m, p["seal"], [_main_hatch(*hatch(t), hand) for t in rows], .006, 8)

    for side, edge, name, pivot, parked, _ in MAIN_DOORS:
        if side != hand:
            continue
        start, stop = (u0, MAIN_HATCH_SEAM) if edge == "Inboard" else (MAIN_HATCH_SEAM, u1)
        _well_cover(m, p, name, pivot, parked, samples(start+.004, stop-.004, .042),
                    samples(v0+.0025, v1-.0025, .026), lambda s, q: _main_hatch(s, q, hand), hand)
        x, y, _ = pivot
        for z in (.447, .748):
            tube(m, p["steel"], [(x, y, z-.018), (x, y, z+.018)], .011, 10)
            _, lead, trail, _ = WING(abs(x))
            at = _main_hatch(abs(x), (z-lead)/(trail-lead), hand)
            tube(m, p["navy"], [(x, y, z), at], .012, 10)


def _gear(m, p):
    def rod(target, mat, a, b, size):
        tube(target, p[mat], [a, b], size, 14)

    def pin(target, center, size, width, material="steel"):
        x, y, z = center
        rod(target, material, (x-width*.5, y, z), (x+width*.5, y, z), size)

    _nose_well(m, p)
    nose = m.part("GearLeg_Nose", NOSE_TRUNNION)
    _wheel(m, p, "Wheel_Nose", NOSE_WHEEL, .123)
    pin(m, NOSE_TRUNNION, .026, .208, "hot")
    rod(nose, "carbon", NOSE_TRUNNION, (0, .411, -1.865), .045)
    rod(nose, "chrome", (0, .448, -1.846), (0, .325, -1.885), .025)
    rounded_box(nose, p["steel"], (0, .345, -1.872), (.176, .043, .086), .018)
    for hand, _ in SIDES:
        rounded_box(m, p["hot"], (hand*.092, .576, -1.777), (.034, .083, .088), .016)
        tube(nose, p["steel"], [(hand*.082, .344, -1.894), (hand*.082, .274, -1.883),
                                (hand*.081, .173, -1.870)], .019, 12)
    pin(nose, NOSE_WHEEL, .021, .185, "hot")
    tube(nose, p["hot"], [(0, .496, -1.940), (0, .454, -1.948), (0, .374, -1.888)], .018, 11)
    lamp = (0, .417, 0)
    _lathe(nose, p["carbon"], lamp, (0, 0, 1), [(-1.966, 0), (-1.966, .048), (-1.953, .052),
           (-1.925, .046), (-1.909, .030), (-1.902, 0)], 28)
    _lathe(nose, p["white"], lamp, (0, 0, 1), [(-1.975, 0), (-1.975, .037), (-1.968, .043),
           (-1.965, .040)], 28)

    for (hand, name), axle in zip(SIDES, MAIN_WHEELS):
        _main_well(m, p, hand)
        pivot = _main_trunnion(hand)
        leg = m.part(f"GearLeg_{name}", pivot)
        _wheel(m, p, f"Wheel_{name}", axle, .168)
        x, y, z = axle
        upper = (x-hand*.075, .679, .428)
        slide = (x-hand*.061, .495, .489)
        elbow = (x-hand*.032, .337, .512)
        link = (x-hand*.071, y, z)
        axis = unit((-hand*MAIN_RETRACT_TILT, 0, 1))
        rod(m, "hot", add(pivot, mul(axis, -.076)), add(pivot, mul(axis, .070)), .026)
        for offset in (-.061, .055):
            rounded_box(m, p["hot"], add(add(pivot, mul(axis, offset)), (0, .043, 0)), (.084, .108, .031), .014)
        rod(leg, "steel", pivot, upper, .039)
        rod(leg, "hot", upper, slide, .044)
        rod(leg, "chrome", add(slide, (0, .032, -.012)), elbow, .026)
        rod(leg, "steel", elbow, link, .031)
        rod(leg, "carbon", add(pivot, (0, .027, -.035)), add(slide, (0, 0, -.004)), .018)
        for center, size, width in ((upper, .030, .092), (slide, .032, .074), (elbow, .034, .080),
                                    (link, .032, .056), (axle, .018, .208)):
            pin(leg, center, size, width, "hot" if center == slide else "steel")
        tube(leg, p["seal"], [(x-hand*.036, .676, .532), (x-hand*.025, .555, .528),
                               (x-hand*.041, .431, .546), (x-hand*.074, .337, .611),
                               (x-hand*.070, .251, .647)], .006, 8)


def build(m):
    p = _materials(m)
    _fuselage(m, p)
    _wings(m, p)
    _tail(m, p)
    _jet(m, p)
    _livery(m, p)
    _gear(m, p)
    _cockpit_tub(m, p)
    _seat(m, p)
    _instrument_panel(m, p)
    _controls(m, p)
    _canopy(m, p)
