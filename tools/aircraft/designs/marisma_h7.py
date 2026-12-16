"""Marisma H7, the Luma Bay coastal service's twin-engine rescue helicopter."""
from functools import lru_cache
from math import acos, cos, dist, pi, radians, sin, sqrt, tau

from architecture.geometry import polygon
from vehicles.geometry import Profile, add, clamp, cross, divisions, dot, lerp, mul, samples, smooth, sub, unit
from vessels.fittings import ellipsoid, rounded_box, tube


TITLE = "Marisma H7"
CATEGORY = "Вертолёты"
ROLE = "Вертолёт береговой службы"
SEATS = 5
FLOOR = 1.035
MAIN_HUB = (0, 3.882, -.59)
TAIL_HUB = (0, 3.005, 8.018)
MAIN_WHEEL = (1.568, .356, 1.423)
NOSE_WHEEL = (.131, .263, -3.622)
MAIN_LEG = (1.533, 1.091, 1.423)
NOSE_LEG = (0, .941, -3.560)
MAIN_FOLD, NOSE_FOLD = 93., -109.
DOOR_START, DOOR_END = -1.397, .795
DOOR_TOP, DOOR_BOTTOM = .151, .800
DOOR_MARGIN, DOOR_CORNER = .027, .130
DOOR_TRAVEL, DOOR_OPEN_YAW = (.077, .014, 2.118), -4.05
DOOR_SEATED = (1.287, 2.508, DOOR_START)
DOOR_PARKED = add(DOOR_SEATED, DOOR_TRAVEL)
DOOR_CLEARANCE = .101
STEP_UPPER = (1.419, 1.014, -.304)
STEP_LOWER = (1.605, .648, -.304)
UPPER_TREAD = (1.542, .650, -.304)
LOWER_TREAD = (1.815, .326, -.304)
STEP_BAY = (.242, 1.139, -1.107, .499)
STEP_HATCH = (STEP_BAY[1], .706, -.304)
STEP_HATCH_PARK = -104.
AXIS_X, AXIS_Y, AXIS_Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)
NOSE_BAY = (-3.909, -2.557, .272)
MAIN_BAY = (.967, 1.955, .412)
MAIN_BAY_SPLIT = 1.461
MAIN_OUTER_PARK = 107.
BAY_BELLY_Q = .744
NOSE_WELL_CEILING, MAIN_WELL_CEILING = 1.422, 1.337
TAIL_ROOT, TAIL_END = 3.41, 8.14
NOSE = -5.15
DETAIL_VIEW = ((3.62, 1.845, -1.36), (-.34, 1.78, -.23))
SEARCH_PIVOT = (.782, .869, -3.567)
SEARCH_DIR = unit((.102, -.607, -.788))
SEARCHLIGHT = (add(SEARCH_PIVOT, mul(SEARCH_DIR, .233)), SEARCH_DIR)
GROUND_CONTACTS = [(side * x, 0, z) for x, _, z in (MAIN_WHEEL, NOSE_WHEEL) for side in (-1, 1)]


def _rotate(vector, axis, angle):
    """Right-handed rigid rotation with the same model axes used by Godot."""
    c, s = cos(radians(angle)), sin(radians(angle))
    return add(add(mul(vector, c), mul(cross(axis, vector), s)), mul(axis, dot(axis, vector)*(1-c)))


def _turned_about(point, pivot, axis, angle):
    return add(pivot, _rotate(sub(point, pivot), axis, angle))


def _park_position(point):
    return add(DOOR_PARKED, _rotate(sub(point, DOOR_SEATED), AXIS_Y, DOOR_OPEN_YAW))


def _park_mesh(part, pivot, axis, angle, parked=None):
    """Bake the static parked transform into a finished part's vertices and normals."""
    target = pivot if parked is None else parked
    for surface in part.surfaces.values():
        surface.vertices = [(add(target, _rotate(sub(position, pivot), axis, angle)), _rotate(normal, axis, angle), uv)
                            for position, normal, uv in surface.vertices]
        surface.lookup = {vertex: i for i, vertex in enumerate(surface.vertices)}


def _main_pivot(hand):
    x, y, z = MAIN_LEG
    return hand*x, y, z


def _main_inner_hinge(hand):
    z = (MAIN_BAY[0]+MAIN_BAY[1])*.5
    return hand*MAIN_BAY[2],.864,z


def _main_outer_hinge(hand, aft):
    return hand*1.346,.795,MAIN_BAY[1 if aft else 0]


def _nose_bay_hinge(hand):
    return hand*NOSE_BAY[2], .799, (NOSE_BAY[0]+NOSE_BAY[1])*.5

# The sill and roof boxes leave the starboard opening and cabin aisle clear.
COLLIDERS = [
    ((0, 1.40, -4.46), (1.68, 1.110, 1.12), 0),
    ((0, 1.031, -2.96), (2.12, .168, 1.96), 0),
    ((0, .927, -.445), (2.51, .216, 3.04), 0),
    ((0, .985, 1.735), (2.36, .100, 1.39), 0),
    ((0, 2.954, -.079), (1.61, .184, 4.77), 0),
    ((-1.240, 1.925, -.273), (.180, 1.770, 3.14), 0),
    ((-1.053, 1.958, -2.715), (.125, 1.550, 1.76), -9),
    ((1.053, 1.958, -2.715), (.125, 1.550, 1.76), 9),
    ((1.266, 1.936, -1.543), (.230, 1.725, .252), 0),
    ((1.252, 1.927, 1.577), (.226, 1.780, 1.51), -6.9),
    ((0, 1.926, 2.383), (2.04, 1.662, .187), 0),
    ((0, 1.970, 2.988), (1.58, 1.32, .994), 0),
    ((0, 2.142, 5.634), (.647, .600, 4.43), 0),
    ((0, 2.262, 8.000), (.376, .356, 1.77), 0),
    ((0, 3.015, 7.151), (.421, 1.026, .285), 0),
    ((0, 3.139, 8.865), (.369, 1.036, .258), 0),
    ((0, 3.899, 8.169), (.370, .264, 1.082), 0),
    ((1.256, 1.001, -.304), (.239, .067, 1.808), 0),
    ((0,1.226,-3.233),(.508,.390,1.339),0),
    ((-.833,1.186,1.464),(.720,.302,.970),0),
    ((.833,1.186,1.464),(.720,.302,.970),0),
]


def _box(center, size, yaw=0, roll=None):
    index = len(COLLIDERS)
    entry = (center, size, yaw)
    COLLIDERS.append(entry if roll is None else (*entry, roll))
    return index


def _wheel_box(wheel, hand, width):
    x, y, z = wheel
    return _box((hand*x,y,z),(width,2*y,1.81*y))


def _motion():
    def hinge(axis, pivot, angle, start=0., end=1., shift=None):
        change = dict(axis=axis,pivot=pivot,angle=angle,start=start,end=end)
        if shift is not None:
            change["shift"] = shift
        return change

    door_box = _box(_park_position((1.360,1.918,(DOOR_START+DOOR_END)*.5)),(.117,1.723,2.042),DOOR_OPEN_YAW)
    step_1_box = _box((1.542,.649,-.304),(.325,.067,1.440))
    step_2_box = _box((1.815,.322,-.304),(.400,.065,1.440))
    fold_lower = hinge(AXIS_Z,STEP_LOWER,165.,.26,.53)
    fold_upper = hinge(AXIS_Z,STEP_UPPER,-117.,.53,.83)
    park_treads = [dict(shift=(0,-.166,0),start=.52,end=.67),
                   dict(shift=(-.56,0,0),start=.80,end=.949)]
    door_motion = [
        dict(parts=["SlidingRescueDoor"],boxes=[door_box],steps=[
            hinge(AXIS_Y,DOOR_PARKED,-DOOR_OPEN_YAW,0.,.18,(DOOR_CLEARANCE,0,0)),
            dict(shift=(0,0,-DOOR_TRAVEL[2]),start=.18,end=.59),
            dict(shift=(-DOOR_TRAVEL[0]-DOOR_CLEARANCE,-DOOR_TRAVEL[1],0),start=.59,end=.74),
        ]),
        dict(parts=["RescueStepCarriage"],steps=park_treads),
        dict(parts=["RescueStepUpperLinks"],steps=[fold_upper,*park_treads]),
        dict(parts=["RescueStepLowerLinks"],steps=[fold_lower,fold_upper,*park_treads]),
        dict(parts=["RescueStepsUpper"],boxes=[step_1_box],steps=[
            hinge(AXIS_Z,UPPER_TREAD,117.,.53,.83),fold_upper,*park_treads]),
        dict(parts=["RescueStepsLower"],boxes=[step_2_box],steps=[
            hinge(AXIS_Z,LOWER_TREAD,-165.,.26,.53),hinge(AXIS_Z,LOWER_TREAD,117.,.53,.83),
            fold_lower,fold_upper,*park_treads]),
        dict(parts=["RescueStepHatch"],steps=[hinge(AXIS_Z,STEP_HATCH,-STEP_HATCH_PARK,.915,1.)]),
    ]
    nose_box = _box((0,.623,-3.586),(.185,.636,.19))
    nose_wheels = [_wheel_box(NOSE_WHEEL,hand,.154) for hand in (-1,1)]
    gear_motion = [dict(parts=["WheelNosePort","WheelNoseStarboard","NoseLeg"],
                        boxes=[nose_box,*nose_wheels],steps=[hinge(AXIS_X,NOSE_LEG,NOSE_FOLD,.02,.76)])]
    for hand, side in ((-1,"Port"),(1,"Starboard")):
        gear_box = _box((hand*1.473,.650,MAIN_WHEEL[2]),(.233,.663,.236),roll=-hand*8)
        wheel_box = _wheel_box(MAIN_WHEEL,hand,.217)
        gear_motion.extend((
            dict(parts=["WheelMain"+side,"MainLeg"+side],boxes=[gear_box,wheel_box],
                 steps=[hinge(AXIS_Z,_main_pivot(hand),-hand*MAIN_FOLD,.01,.77)]),
            dict(parts=["NoseBayDoor"+side],steps=[hinge(AXIS_Z,_nose_bay_hinge(hand),-hand*101.,.77,1.)]),
            dict(parts=["MainBayInner"+side],steps=[hinge(AXIS_Z,_main_inner_hinge(hand),hand*97.,.75,1.)]),
            dict(parts=["MainBayOuter"+side],steps=[hinge(AXIS_X,_main_outer_hinge(hand,False),-MAIN_OUTER_PARK,.77,1.)]),
            dict(parts=["MainBayOuterAft"+side],steps=[hinge(AXIS_X,_main_outer_hinge(hand,True),MAIN_OUTER_PARK,.77,1.)]),
        ))
    return {"door":door_motion,"gear":gear_motion}


MOTION = _motion()
MOTION_SECONDS = {"door":1.7,"gear":2.0}

# Longitudinal stations: Z, half-breadth, lowest point, widest belt, crown.
# This mould continues through the side glazing, through the door skin and
# into the upswept tail, so the adjacent parts catch the same highlights.
AIRFRAME = Profile((
    (NOSE, .022, 1.465, 1.505, 1.548),
    (-5.128, .215, 1.336, 1.517, 1.705),
    (-5.052, .436, 1.175, 1.561, 1.893),
    (-4.906, .628, .988, 1.607, 2.102),
    (-4.701, .817, .869, 1.653, 2.283),
    (-4.372, 1.002, .807, 1.730, 2.500),
    (-3.951, 1.138, .773, 1.801, 2.703),
    (-3.540, 1.243, .767, 1.854, 2.876),
    (-3.162, 1.317, .770, 1.872, 2.981),
    (-2.695, 1.370, .780, 1.881, 3.038),
    (-1.555, 1.419, .788, 1.893, 3.082),
    (-.175, 1.451, .798, 1.896, 3.094),
    (1.152, 1.431, .831, 1.894, 3.086),
    (1.975, 1.371, .913, 1.895, 3.024),
    (2.622, 1.238, 1.044, 1.910, 2.902),
    (3.071, 1.021, 1.207, 1.932, 2.730),
    (3.527, .764, 1.418, 1.964, 2.542),
    (4.039, .514, 1.652, 2.007, 2.413),
    (4.704, .406, 1.793, 2.071, 2.395),
    (5.459, .344, 1.881, 2.132, 2.415),
    (6.426, .288, 1.960, 2.188, 2.459),
    (7.164, .259, 2.054, 2.211, 2.433),
    (7.604, .225, 2.116, 2.181, 2.303),
    (TAIL_END, .143, 2.132, 2.172, 2.233),
))


def _materials(model):
    colors = {
        "ivory": ("Warm pearl composite", "#e5e3d6", .326, .125),
        "coral": ("Marisma coral orange enamel", "#df653a", .342, .103),
        "coral_deep": ("Burnt coral trim", "#a8402c", .41, .128),
        "silver_paint": ("Light fuselage fairing enamel", "#b3bfc0", .35, .29),
        "navy": ("Deep marine slate", "#263b42", .462, .107),
        "belly": ("Graphite skid coating", "#363e3f", .712, .057),
        "line": ("Dry graphite joint", "#494c49", .688),
        "graphite": ("Basalt avionics moulding", "#242b2c", .468, .107),
        "black": ("Compressed black seals and boot covers", "#191d1f", .753),
        "intake": ("Matte ceramic turbine inlet liner", "#31393a", .632, .18),
        "steel": ("Hard chrome links and polished steel", "#bbc5c7", .289, .726),
        "alloy": ("Bead-blasted aluminium", "#899597", .397, .588),
        "fastener": ("Dark titanium fasteners", "#5c686b", .429, .522),
        "warm_metal": ("Heat-tinted turbine outlet", "#8e7964", .42, .62),
        "tire": ("Aircraft tire rubber", "#262a29", .803),
        "rib": ("Tire shoulder rubber", "#343836", .777),
        "rotor": ("Graphite rotor composite", "#353d3e", .411, .132),
        "edge": ("Titanium blade leading edge", "#8b9593", .398, .598),
        "reflect": ("Warm reflective foil", "#f6dfae", .473, .12, .12),
        "gold": ("Golden rescue and blade markings", "#e7ab50", .434, .066),
        "wind": ("Blue grey laminated flight glazing", "#7797a2", .156, .035, 0, .245, None, True),
        "glass": ("Neutral curved cabin glazing", "#93b7b9", .186, .027, 0, .253, None, True),
        "liner": ("Warm sand cabin shell", "#c2bbab", .627, .036),
        "headliner": ("Cream woven acoustic headliner", "#d2cab6", .735),
        "trim": ("Gray sage cabin trim", "#6e7973", .653, .028),
        "floor": ("Graphite resilient cabin flooring", "#4a5554", .843),
        "track": ("Satin cargo tracks", "#9ba7a2", .503, .433),
        "seat_base": ("Grey teal seat shells", "#42565a", .662),
        "fabric": ("Storm blue woven flight upholstery", "#49696e", .814),
        "fabric_light": ("Salt-resistant grey-blue cloth", "#6b898a", .784),
        "thread": ("Cool piping on seats", "#9aada2", .63),
        "harness": ("Saffron harness webbing", "#ac784d", .806),
        "safety": ("Handheld rescue orange", "#ca5737", .492),
        "stretcher": ("Ochre medical mattress vinyl", "#d59b52", .648),
        "case": ("Petrol medical enclosures", "#467775", .612),
        "lcd": ("Flight instruments idle glass", "#102b33", .205, .02, .115),
        "horizon_blue": ("Attitude display sky", "#467fa0", .404, 0, .39),
        "horizon_earth": ("Attitude display ground", "#835c43", .446, 0, .35),
        "chart_water": ("Shallow water on avionics", "#32646a", .438, 0, .25),
        "chart_land": ("Coastal relief on avionics", "#9ba378", .509, 0, .31),
        "cyan": ("Turquoise instrument phosphor", "#7ee3cc", .431, 0, .78),
        "white_lamp": ("Warm white landing and work lamps", "#fff0c8", .224, .035, .98),
        "red_lamp": ("Port and beacon red lens", "#df3534", .225, .063, .97),
        "green_lamp": ("Starboard green lens", "#47b76b", .225, .063, .97),
        "cab_lamp": ("Neutral warm interior diffuser", "#ffe9c7", .407, .01, .52),
    }
    return {key: model.mat(*value) for key, value in colors.items()}


def _winding(m, material, points, outward, normals=None, uvs=None):
    a, b, c = points[:3]
    normal = cross(sub(b, a), sub(c, a))
    if dot(normal, outward) < 0:
        points = points[::-1]
        normals = normals[::-1] if normals is not None else None
        uvs = uvs[::-1] if uvs is not None else None
    m._face(material, points, normals=normals, uvs=uvs)


def _curve_face(m, material, values, reverse=False, uvs=None):
    points, normals = zip(*values)
    if reverse:
        normals = tuple(mul(n, -1) for n in normals)
    outward = tuple(sum(axis) for axis in zip(*normals))
    for i in range(1, len(points)-1):
        pick = (0, i, i+1)
        _winding(m, material, tuple(points[j] for j in pick), outward,
                 tuple(normals[j] for j in pick), tuple(uvs[j] for j in pick) if uvs else None)


def _split_face(face, plane):
    """Clip one convex skin face against a well wall, preserving its normals."""
    inside, outside = [], []
    old, old_d = face[-1], plane(face[-1][0])
    for new in face:
        d = plane(new[0])
        if (old_d < 0) != (d < 0):
            t = old_d / (old_d - d)
            p = add(old[0], mul(sub(new[0], old[0]), t))
            n = unit(add(old[1], mul(sub(new[1], old[1]), t)))
            inside.append((p, n))
            outside.append((p, n))
        (inside if d >= 0 else outside).append(new)
        old, old_d = new, d
    return inside, outside


def _clear_openings(face, cuts):
    """Return the pieces of a skin face outside the recessed bay apertures."""
    pieces = [face]
    for cut in cuts:
        remaining = []
        for piece in pieces:
            for plane in cut:
                piece, exposed = _split_face(piece, plane)
                if len(exposed) >= 3:
                    remaining.append(exposed)
                if len(piece) < 3:
                    break
        pieces = remaining
    return pieces


def _grid(m, material, point, us, vs, reverse=False, with_uv=False, cuts=()):
    rows = [[point(u, v) for u in us] for v in vs]
    for i, (low, high) in enumerate(zip(rows, rows[1:])):
        for j in range(len(us)-1):
            uv = ((us[j], 1-vs[i]), (us[j+1], 1-vs[i]),
                  (us[j+1], 1-vs[i+1]), (us[j], 1-vs[i+1])) if with_uv else None
            face = (low[j], low[j+1], high[j+1], high[j])
            for piece in _clear_openings(face, cuts) if cuts else (face,):
                _curve_face(m, material, piece, reverse, uv)


def _basis(axis):
    ref = (0, 1, 0) if abs(axis[1]) < .90 else (0, 0, 1)
    u = unit(cross(ref, axis))
    return u, cross(axis, u)


def _revolve(m, material, origin, axis, profile, segments=32):
    """Turn an axial section, keeping reversed shoulders and flanges crisp."""
    axis = unit(axis)
    u, v = _basis(axis)
    radial = [add(mul(u, cos(tau*i/segments)), mul(v, sin(tau*i/segments))) for i in range(segments)]
    rings = [[add(add(origin, mul(axis, z)), mul(r, radius)) for r in radial] for z, radius in profile]
    slopes = [unit((z1-z0, r0-r1, 0)) for (z0, r0), (z1, r1) in zip(profile, profile[1:])]
    for i, (low, high) in enumerate(zip(rings, rings[1:])):
        before, after = slopes[max(0, i-1)], slopes[min(len(slopes)-1, i+1)]
        slope = slopes[i]
        n0 = unit(add(before, slope)) if dot(before, slope) > .72 else slope
        n1 = unit(add(after, slope)) if dot(after, slope) > .72 else slope
        for j, r in enumerate(radial):
            k = (j+1) % segments
            q = radial[k]
            face = (low[j], low[k], high[k], high[j])
            normals = (add(mul(r, n0[0]), mul(axis, n0[1])), add(mul(q, n0[0]), mul(axis, n0[1])),
                       add(mul(q, n1[0]), mul(axis, n1[1])), add(mul(r, n1[0]), mul(axis, n1[1])))
            _curve_face(m, material, tuple(zip(face, normals)))


def _hull_xyz(z, q, hand):
    half, bottom, waist, top = AIRFRAME(z)
    angle = pi * q
    x = half * max(0, sin(angle))**.683 if 0 < q < 1 else 0
    height = top-waist if q < .5 else waist-bottom
    return hand*x, waist + height*cos(angle), z


@lru_cache(maxsize=60000)
def _hull(z, q, hand):
    p = _hull_xyz(z, q, hand)
    along = sub(_hull_xyz(min(z+.002, TAIL_END), q, hand), _hull_xyz(max(z-.002, NOSE), q, hand))
    across = sub(_hull_xyz(z, min(q+.0007, 1), hand), _hull_xyz(z, max(q-.0007, 0), hand))
    normal = unit(mul(cross(along, across), hand))
    return p, normal


def _q_at(z, y):
    _, bottom, mid, top = AIRFRAME(z)
    extent = (top-mid) if y >= mid else (mid-bottom)
    return acos(clamp((y-mid)/extent, -1, 1)) / pi


def _nose_opening():
    front, rear, half = NOSE_BAY
    return (lambda p: p[2]-front, lambda p: rear-p[2], lambda p: half-abs(p[0]))


def _main_outer(z):
    x, _, w, _ = POD(z)
    return min(1.654,x+w-.018)


def _main_opening(hand, paint=False):
    front, rear, inner = MAIN_BAY
    planes = (lambda p: p[2]-front, lambda p: rear-p[2],
              lambda p: hand*p[0]-inner, lambda p: _main_outer(p[2])-hand*p[0])
    if paint:
        planes += (lambda p: _hull_xyz(p[2],BAY_BELLY_Q,hand)[1]+.003-p[1],)
    return planes


def _step_opening():
    inner,outer,front,rear = STEP_BAY
    return (lambda p: p[2]-front,lambda p: rear-p[2],lambda p: p[0]-inner,lambda p: outer-p[0])


def _at(z, q, hand, depth=0):
    p, normal = _hull(z, q, hand)
    return add(p, mul(normal, depth)), normal


def _at_height(z, y, hand, depth=0):
    return _at(z, _q_at(z, y), hand, depth)


def _wind_base(q):
    return -4.946 + .212*smooth(0, .45, q)


def _wind_brow(q):
    return -3.256 + .393*smooth(.06, .46, q)


def _cockpit_aft(q):
    return -1.770 - .183*smooth(.21, .71, q)


def _section(start, end, q0, q1, hand, transform=None):
    def point(u, v, depth=0):
        q = lerp(q0, q1, v)
        z = lerp(start(q) if callable(start) else start, end(q) if callable(end) else end, u)
        position, normal = _at(z, q, hand, depth)
        if transform is not None:
            position, normal = transform(position, normal)
        return position, normal
    return point


def _perimeter(us, vs):
    return ([(u, 0.) for u in us] + [(1., v) for v in vs[1:]] +
            [(u, 1.) for u in us[-2::-1]] + [(0., v) for v in vs[-2:0:-1]])


def _rounded_uv(u, v, edge, radius, width, height):
    u0, v0 = min(.43, edge / width), min(.43, edge / height)
    ru, rv = min(.49-u0, radius / width), min(.49-v0, radius / height)
    x, y = lerp(u0, 1-u0, u), lerp(v0, 1-v0, v)
    if min(ru, rv) <= 0:
        return x, y
    a, b = clamp(x, u0+ru, 1-u0-ru), clamp(y, v0+rv, 1-v0-rv)
    d = max(1, sqrt(((x-a)/ru)**2 + ((y-b)/rv)**2))
    return a+(x-a)/d, b+(y-b)/d


def _ring_strip(m, material, outer, inner, reverse=False):
    for i in range(len(outer)):
        _curve_face(m, material, (outer[i-1], outer[i], inner[i], inner[i-1]), reverse)


def _rim_wall(m, material, outer, inner, toward):
    for i in range(len(outer)):
        face = (outer[i-1][0], outer[i][0], inner[i][0], inner[i-1][0])
        _winding(m, material, face, sub(toward, face[0]))


def _aperture(m, p, point, us, vs, outer, pane=None, margin=.035, radius=.128):
    """A true round-corner opening with thick rebate and recessed glazing."""
    uv = _perimeter(us, vs)
    width = dist(point(0, .5)[0], point(1, .5)[0])
    height = dist(point(.5, 0)[0], point(.5, 1)[0])

    def outline(inset, corner, lift):
        return [point(*_rounded_uv(u, v, inset, corner, width, height), lift) for u, v in uv]

    skin = outline(0, 0, 0)
    shoulder = outline(margin, radius, 0)
    seal = outline(margin+.015, radius-.015, .009)
    outer_lip = outline(margin+.027, radius-.027, -.015)
    back_lip = outline(margin+.031, radius-.030, -.062)
    inner = outline(0, 0, -.063)
    inner_lip = outline(margin+.015, radius-.015, -.069)
    _ring_strip(m, p[outer], skin, shoulder)
    _ring_strip(m, p["fastener" if pane else "silver_paint"], shoulder, seal)
    _ring_strip(m, p["black"], seal, outer_lip)
    _rim_wall(m, p["graphite" if pane else "track"], outer_lip, back_lip, point(.5, .5)[0])
    _ring_strip(m, p["trim"], back_lip, inner_lip, True)
    _ring_strip(m, p["liner"], inner_lip, inner, True)
    if pane is None:
        return

    last = outer_lip
    offsets = [_rounded_uv(u, v, margin+.027, radius-.027, width, height) for u, v in uv]
    for t in ((.83, .62, .41, .18) if pane == "wind" else (.69, .37, .13)):
        ring = [point(lerp(.5, u, t), lerp(.5, v, t), -.015) for u, v in offsets]
        _ring_strip(m, p[pane], last, ring)
        last = ring
    center = point(.5, .5, -.015)
    for i in range(len(last)):
        _curve_face(m, p[pane], (last[i-1], last[i], center))


Q_LEVELS = divisions((0, .019, .042, .072, .111, DOOR_TOP, .218, .237, .418, .460, .476,
                      .552, .581, .677, .714, .744, DOOR_BOTTOM, .852, .898, .944, .979, 1), .035)


def _body_panel(m, p, start, end, hand, openings=(), paint="ivory", interior=True):
    midpoint = lambda bound: bound(.50) if callable(bound) else bound
    z0, z1 = midpoint(start), midpoint(end)
    spacing = .049 if start == NOSE else .137 if z0 >= TAIL_ROOT else .098
    count = max(5, int(round((z1-z0)/spacing)))
    us = tuple(i / count for i in range(count+1))
    bands = {0., .852, 1.} | {q for a,b,*_ in openings for q in (a,b)}
    if not any(a < BAY_BELLY_Q < b for a,b,*_ in openings):
        bands.add(BAY_BELLY_Q)
    bands = sorted(bands)
    for q0, q1 in zip(bands, bands[1:]):
        point = _section(start, end, q0, q1, hand)
        vs = [0.] + [(q-q0)/(q1-q0) for q in Q_LEVELS if q0+.000001 < q < q1-.000001] + [1.]
        profile = next((panel for panel in openings if panel[0] == q0 and panel[1] == q1), None)
        if profile:
            _, _, pane, trim, margin, radius = profile
            _aperture(m, p, point, us, vs, trim, pane, margin, radius)
        else:
            cuts = (_nose_opening(), _main_opening(hand)) if q0 >= BAY_BELLY_Q else ()
            if cuts and hand == 1:
                cuts += (_step_opening(),)
            _grid(m, p["belly" if q0 >= .852 else paint], point, us, vs, cuts=cuts)
            if interior and q0 < .852:
                _grid(m, p["liner"], lambda u, v: point(u, v, -.063), us, vs, True, cuts=cuts)


def _airframe(m, p):
    def front_wind(q0, q1):
        return (q0, q1, "wind", "graphite", .035, .113)

    for hand in (-1, 1):
        _body_panel(m, p, NOSE, _wind_base, hand, paint="coral", interior=False)
        _body_panel(m, p, _wind_base, _wind_brow, hand,
                    (front_wind(0, .418), (.552, .714, "glass", "coral", .081, .150)))
        _body_panel(m, p, _wind_brow, _cockpit_aft, hand,
                    ((.218, .460, "wind", "graphite", .032, .139),))
        _body_panel(m, p, _cockpit_aft, DOOR_START, hand)
        if hand == 1:
            _body_panel(m, p, DOOR_START, DOOR_END, hand,
                        ((DOOR_TOP, DOOR_BOTTOM, None, "ivory", DOOR_MARGIN, DOOR_CORNER),))
        else:
            _body_panel(m, p, DOOR_START, -.418, hand, ((.237, .476, "glass", "ivory", .031, .142),))
            _body_panel(m, p, -.418, DOOR_END, hand, ((.237, .476, "glass", "ivory", .036, .153),))
        rear_edge = 2.290 if hand == -1 else 2.535
        _body_panel(m, p, DOOR_END, rear_edge, hand,
                    ((.231, .486, "glass", "ivory", .083, .178),))
        _body_panel(m, p, rear_edge, TAIL_ROOT, hand, interior=False)
        _body_panel(m, p, TAIL_ROOT, 5.01, hand, interior=False)
        _body_panel(m, p, 5.01, TAIL_END, hand, interior=False)
        for z, facing, material in ((NOSE, -1, p["coral"]), (TAIL_END, 1, p["ivory"])):
            center = (0, AIRFRAME(z)[2], z)
            for a, b in zip(Q_LEVELS, Q_LEVELS[1:]):
                _winding(m, material, (center, _hull_xyz(z, a, hand), _hull_xyz(z, b, hand)), (0, 0, facing))


BELT = Profile(((-5.134, .572, .836), (-4.945, .737, .836), (-4.04, .741, .835),
                (-2.866, .738, .832), (-2.545, .597, .832), (-1.397, .611, .831), (.795, .606, .833),
                (2.02, .572, .838), (2.92, .459, .844), (3.65, .355, .828),
                (4.39, .419, .804), (5.31, .440, .769), (7.02, .485, .825), (8.14, .489, .830)))


def _belt(m, p, hand, start, end, sill_only=False):
    z_knots = divisions([start, end] + [z for z in BELT.z if start < z < end], .062)
    vs = tuple(j / 8 for j in range(9))

    def patch(z, v):
        a, b = BELT(z)
        if sill_only:
            a = DOOR_BOTTOM+.007
        return _at(z, lerp(a, b, v), hand, .010)

    cuts = (_main_opening(hand,paint=True),)
    if hand == 1:
        cuts += (_step_opening(),)
    _grid(m, p["coral"], patch, z_knots, vs, cuts=cuts)
    _grid(m, p["reflect"], lambda z, v: _at(z, BELT(z)[1] + lerp(.003, .017, v), hand, .011),
          z_knots, (0, 1), cuts=cuts)
    if not sill_only:
        _grid(m, p["navy"], lambda z, v: _at(z, BELT(z)[0] + lerp(-.025, -.016, v), hand, .010),
              z_knots, (0, 1), cuts=cuts)


@lru_cache(maxsize=2)
def _font():
    from PIL import ImageFont
    return ImageFont.load_default(size=96)


def _text(m, text, color, width, height, point, steps=1):
    font = _font()
    box = font.getbbox(text)
    ratio = (box[2]-box[0]+8) / (box[3]-box[1]+8)
    height = min(height, width / ratio)
    width = height * ratio
    mat = m.mat(f"Marisma lettering {text} {color}", color, .536, emission=.12)
    m.lettering[mat] = (text, font, box, 4)
    us = tuple(i/steps for i in range(steps+1))
    vs = (0, .5, 1) if steps > 1 else (0, 1)
    _grid(m, mat, lambda u, v: point((u-.5)*width, (v-.5)*height), us, vs, with_uv=True)


def _side_text(m, text, color, hand, z, y, width, height):
    _text(m, text, color, width, height,
          lambda u, v: _at_height(z-hand*u, y+v, hand, .018), max(1, round(width/.115)))


def _badge(m, p, zc, yc, hand, radius=.119):
    def point(u, v, depth=.019):
        return _at_height(zc-hand*u*radius, yc+v*radius, hand, depth)[0]

    for a0, a1, material in ((.70, 5.95, "navy"), (.14, .52, "gold")):
        arc = [point(cos(a), sin(a)) for a in samples(a0, a1, .117)]
        tube(m, p[material], arc, .0076, 8)
    # An original shearwater over two broken bands of coastal water.
    wings = ((-.76,.18), (-.46,.40), (-.19,.39), (.15,.19), (.35,.31),
             (.73,.33), (.43,.15), (.17,-.060), (-.17,.155), (-.43,.225))
    outline, triangle = polygon(wings)
    for a, b, c in triangle:
        _winding(m, p["navy"], tuple(point(*outline[i]) for i in (a, b, c)), (hand, 0, 0))
    for ribbon in (((-.56,-.27), (-.18,-.21), (.08,-.29), (.47,-.25)),
                   ((-.42,-.50), (-.09,-.45), (.20,-.52), (.43,-.45))):
        tube(m, p["case"], [point(u, v) for u, v in ribbon], .008, 8)


def _door_mould():
    """A plug leaf with four millimetres of clearance around the rounded seal."""
    opening = _section(DOOR_START,DOOR_END,DOOR_TOP,DOOR_BOTTOM,1)
    width = dist(opening(0,.5)[0],opening(1,.5)[0])
    height = dist(opening(.5,0)[0],opening(.5,1)[0])

    def point(u,v,depth=0.):
        uv = _rounded_uv(u,v,DOOR_MARGIN+.031,DOOR_CORNER-.026,width,height)
        return opening(*uv,depth-.014)

    return point


def _door(m, p):
    leaf = m.part("SlidingRescueDoor",DOOR_PARKED)
    full = _door_mould()
    us = samples(0, 1, .049)
    side_knots = []
    for a,b,material in ((0,.146,"ivory"),(.146,.514,"glass"),(.514,.726,"ivory"),
                         (.726,.933,"coral"),(.933,1,"coral_deep")):
        def patch(u,v,depth=0.):
            return full(u,lerp(a,b,v),depth)

        vs = samples(0,1,min(.48,.025/(b-a)))
        side_knots.extend(lerp(a,b,v) for v in vs[:-1])
        if material == "glass":
            _aperture(leaf, p, patch, us, vs, "ivory", "glass", .041, .174)
        else:
            _grid(leaf, p[material], patch, us, vs)
            _grid(leaf, p["liner"], lambda u, v: patch(u, v, -.063), us, vs, True)
    uv = _perimeter(us,[*side_knots,1.])
    outer = [full(u, v) for u, v in uv]
    inner = [full(u, v, -.063) for u, v in uv]
    center = full(.5, .5)[0]
    for i in range(len(uv)):
        poly = (outer[i-1][0], outer[i][0], inner[i][0], inner[i-1][0])
        _winding(leaf, p["graphite"], poly, sub(poly[0], center))
    tube(leaf, p["coral_deep"], [q[0] for q in outer], .003, 6, closed=True)
    _text(leaf, "RESCUE", "#f6ebd7", 1.404, .256,
          lambda u, v: _at_height(.080-u, 1.354+v, 1, .002), 13)
    _text(leaf, "SLIDE AFT", "#243b43", .326, .074,
          lambda u, v: _at_height(-.981-u, 1.582+v, 1, .002), 3)

    # Handles and bearing shoes are built in the seated pose with the leaf.
    position, _ = _at_height(DOOR_START+.241,1.722,1,-.007)
    rounded_box(leaf, p["graphite"], position, (.025, .097, .226), .010)
    tube(leaf, p["steel"], [add(position, (.021, y, z)) for y, z in
                            ((-.023, -.080), (.014, -.052), (.014, .062), (-.014, .087))], .012, 10)
    tube(leaf,p["trim"],[add(position,(x,y,z)) for x,y,z in
                         ((-.059,-.085,-.067),(-.108,-.064,-.067),(-.109,.077,-.067),(-.061,.095,-.067))],.015,10)
    for u,v in ((.088,.012),(.090,.981),(.736,.017)):
        x,y,z = full(u,v,-.053)[0]
        rounded_box(leaf,p["fastener"],(x-.027,y,z),(.095,.057,.127),.015)
        _revolve(leaf,p["steel"],(x-.058,y,z),AXIS_Y,((-.027,.029),(.028,.029),(.034,.023),(.034,0)),14)

    _park_mesh(leaf,DOOR_SEATED,AXIS_Y,DOOR_OPEN_YAW,DOOR_PARKED)

    for q, z0, z1 in ((.153, -1.316, 2.462), (.830, -.975, 2.324)):
        track = [_at(z, q, 1, .062)[0] for z in samples(z0, z1, .133)]
        tube(m, p["graphite"], track, .026, 10)
        tube(m, p["steel"], [add(pos, (.016, .009, 0)) for pos in track], .012, 8)
        for z in samples(z0+.107, z1-.106, .435):
            pos, _ = _at(z, q, 1, .045)
            rounded_box(m, p["alloy"], pos, (.072, .077, .103), .013)


def _exterior_marks(m, p):
    _belt(m, p, -1, -5.120, TAIL_END)
    _belt(m, p, 1, -5.120, DOOR_START-.012)
    _belt(m, p, 1, DOOR_START, DOOR_END, sill_only=True)
    _belt(m, p, 1, DOOR_END+.012, TAIL_END)
    for hand in (-1, 1):
        _side_text(m, "07", "#f5edda", hand, -4.847, 1.491, .308, .194)
        _badge(m, p, -2.914, 1.793, hand)
        _side_text(m, "LUMA BAY", "#293e44", hand, -2.338, 1.827, .821, .153)
        _side_text(m, "COASTAL AIR SERVICE", "#293e44", hand, -2.338, 1.688, .845, .073)
        _side_text(m, "LB-H07", "#263b42", hand, 4.862, 2.303, .988, .160)
        _side_text(m, "MARISMA H7", "#eee5d3", hand, 4.938, 1.987, .750, .089)
        _side_text(m, "FLOAT", "#f0e2c6", hand, 2.486, 1.266, .300, .074)
        if hand == -1:
            _side_text(m, "RESCUE", "#fff0d6", hand, -.262, 1.368, 1.628, .302)
            _side_text(m, "CREW AIRCRAFT 07", "#30414a", hand, -.275, 1.712, 1.169, .102)

        # Pilot door seams and flush latch, with fasteners on the heavy aft post.
        run = [(z, .481) for z in samples(-3.065, -1.846, .075)]
        run += [(-1.846-.12*smooth(.481, .766, q), q) for q in samples(.481, .774, .037)[1:]]
        run += [(z, .774) for z in samples(-1.966, -3.067, .079)[1:]]
        run += [(-3.067-.062*smooth(.77, .481, q), q) for q in samples(.774, .481, .035)[1:]]
        tube(m, p["line"], [_at(z, q, hand, .010)[0] for z, q in run], .0052, 6, closed=True)
        lock, _ = _at_height(-2.141, 1.459, hand, .021)
        rounded_box(m, p["graphite"], lock, (.032, .077, .197), .014, -hand*5)
        tube(m, p["steel"], [add(lock, (hand*.022, .004, t)) for t in (-.063, .056)], .010, 8)
        for z, q in ((-3.013, .521), (-3.010, .685), (-.102, .866), (-1.29, .843)):
            pos, aim = _at(z, q, hand, .018)
            _revolve(m, p["alloy"], pos, aim, ((-.011, .023), (.010, .021), (.017, 0)), 10)

        _wiper(m, p, hand)


def _wiper(m, p, hand):
    def at(u, q, d):
        return _at(lerp(_wind_base(q), _wind_brow(q), u), q, hand, d)[0]

    base = at(.146, .278, .024)
    _, N = _at(lerp(_wind_base(.278), _wind_brow(.278), .146), .278, hand)
    _revolve(m, p["graphite"], base, N, ((-.009, .029), (.019, .027), (.026, .016), (.026, 0)), 15)
    tube(m, p["graphite"], [base, at(.223, .264, .046), at(.594, .214, .034)], .013, 8)
    tube(m, p["fastener"], [at(.174, .280, .043), at(.548, .231, .034)], .006, 7)
    blade = [at(u, q, .033) for u, q in ((.353, .100), (.435, .142), (.533, .185), (.653, .244), (.715, .282))]
    tube(m, p["black"], blade, .011, 8)


NACELLE = Profile(((-1.990, .683, 3.147, .367, .232), (-1.895, .672, 3.206, .414, .286),
                   (-1.632, .661, 3.230, .459, .316), (-1.153, .665, 3.249, .480, .340),
                   (-.478, .678, 3.283, .479, .355), (.226, .688, 3.263, .472, .349),
                   (.876, .729, 3.214, .424, .316), (1.432, .787, 3.167, .373, .286),
                   (1.865, .839, 3.138, .317, .248), (2.028, .868, 3.147, .250, .196)))
POD = Profile(((.635, 1.265, .925, .039, .048), (.776, 1.281, .950, .195, .156),
               (1.026, 1.326, .979, .301, .238), (1.413, 1.367, .956, .356, .272),
               (1.873, 1.362, .958, .334, .264), (2.167, 1.315, .988, .273, .230),
               (2.465, 1.258, 1.018, .133, .127), (2.581, 1.201, 1.063, .035, .041)))
TAIL_FILLET = Profile(((6.401,.0,2.156,.027,.039),(6.691,.0,2.238,.146,.114),
                       (6.923,.0,2.333,.198,.213),(7.086,.0,2.386,.217,.254),
                       (7.331,.0,2.229,.203,.107),(7.530,.0,2.173,.161,.044)))


def _mould(profile, z, angle, hand, pinching=.79):
    x, y, w, h = profile(z)
    u, v = cos(angle), sin(angle)
    return x*hand+w*(abs(u)**pinching)*(1 if u >= 0 else -1), y+h*(abs(v)**pinching)*(1 if v >= 0 else -1), z


def _mould_skin(m, material, profile, hand, z_values, angles, pinching=.79, depth=0, cuts=()):
    def at(z, a):
        dz = sub(_mould(profile, min(profile.z[-1], z+.002), a, hand, pinching),
                 _mould(profile, max(profile.z[0], z-.002), a, hand, pinching))
        du = sub(_mould(profile, z, a+.003, hand, pinching), _mould(profile, z, a-.003, hand, pinching))
        normal = unit(cross(du, dz))
        return add(_mould(profile, z, a, hand, pinching), mul(normal, depth)), normal

    _grid(m, material, at, z_values, angles, cuts=cuts)


def _engine(m, p, side):
    angles = samples(0, tau, tau/36)
    zs = divisions(NACELLE.z, .119)
    _mould_skin(m, p["ivory"], NACELLE, side, zs, angles)
    outside = 0 if side == 1 else pi
    _mould_skin(m, p["coral"], NACELLE, side, samples(-1.643, 1.746, .096),
                samples(outside-.67, outside+.071, .126), depth=.006)

    # The two intakes have independent recessed bellmouths and stators.
    cx, cy, w, h = NACELLE(NACELLE.z[0])
    sections = ((-1.990, 1., 0.), (-2.026, .946, 0.), (-2.047, .859, .002),
                (-2.015, .780, .004), (-1.925, .743, .016), (-1.722, .675, .036), (-1.397, .615, .051))

    def inlet(z, scale, dy, a):
        u, v = cos(a), sin(a)
        return (side*cx+w*scale*(abs(u)**.79)*(1 if u>=0 else -1),
                cy+dy+h*scale*(abs(v)**.79)*(1 if v>=0 else -1), z)

    rows = [[inlet(*section, a) for a in angles] for section in sections]
    for i, (low, high) in enumerate(zip(rows, rows[1:])):
        material = p[("ivory", "steel", "graphite", "intake", "intake", "black")[i]]
        for j, a in enumerate(angles[:-1]):
            outward = (cos(a), sin(a), -.46) if i < 2 else (-cos(a), -sin(a), -.26)
            _winding(m, material, (low[j], low[j+1], high[j+1], high[j]), outward)
    c = (cx*side, cy+.051, -1.397)
    for a, b in zip(rows[-1], rows[-1][1:]):
        _winding(m, p["black"], (c, a, b), (0, 0, -1))
    for x in (-.148, -.080, -.013, .055, .123, .178):
        tube(m, p["fastener"], [(cx*side+x, cy-.055, -1.494), (cx*side+x+.029, cy+.170, -1.579)], .012, 7)
    tube(m, p["graphite"], [(cx*side-.215, cy+.055, -1.470), (cx*side+.214, cy+.052, -1.470)], .016, 8)

    exit_center = (.862*side, 3.155, 1.915)
    exit_axis = unit((side*.223, .115, 1))
    _revolve(m, p["warm_metal"], exit_center, exit_axis,
             ((0, .227), (.099, .225), (.192, .197), (.452, .172), (.474, .169), (.474, .144)), 38)
    _revolve(m, p["intake"], exit_center, exit_axis,
             ((.474, .144), (.444, .145), (.350, .148), (.246, .128), (.210, .112), (.210, 0)), 38)
    _revolve(m, p["fastener"], exit_center, exit_axis, ((.124, .213), (.145, .212), (.155, .207)), 38)
    for z in (-1.51, .904, 1.486):
        ends = [_mould(NACELLE, z, a, side) for a in samples(.211, pi-.211, .095)]
        tube(m, p["line"], [add(a, (0, .002, 0)) for a in ends], .004, 6)
    for z in (-1.09, -.76, -.43, .14, .47, .77):
        pc = _mould(NACELLE, z, .610 if side == 1 else pi-.610, side)
        rounded_box(m, p["fastener"], add(pc, (side*.003, .009, 0)), (.130, .037, .025), .010, side*13)
    for z in (-1.565, -.965, .358, 1.219):
        pc = _mould(NACELLE, z, .368 if side == 1 else pi-.368, side)
        _revolve(m, p["alloy"], pc, (side*.77, .63, 0), ((-.010, .016), (.011, .014), (.011, 0)), 10)


def _pod(m, p, side):
    zs = divisions(POD.z, .086)
    _mould_skin(m, p["navy"], POD, side, zs, samples(0,pi,tau/30))
    _mould_skin(m, p["navy"], POD, side, zs, samples(pi,tau,tau/30),cuts=(_main_opening(side),))
    _mould_skin(m, p["silver_paint"], POD, side, zs, samples(.135, pi-.135, .139), depth=.006)
    out = 0 if side == 1 else pi
    _mould_skin(m, p["reflect"], POD, side, samples(.953, 2.241, .081),
                samples(out-.078, out+.051, .059), depth=.008,cuts=(_main_opening(side),))
    for z in (1.145, 1.917, 2.212):
        pos = _mould(POD, z, 0 if side == 1 else pi, side)
        _revolve(m, p["fastener"], pos, (side, 0, 0), ((-.012,.028), (.009,.026), (.015,.021), (.015,0)), 12)
    k = (side*1.584, .985, .933)
    rounded_box(m, p["graphite"], k, (.177, .105, .202), .039, side*13)
    ellipsoid(m, p["green_lamp" if side == 1 else "red_lamp"], add(k,(side*.053,.009,-.032)),
              (.047,.034,.086), 20, 10)


def _hoist(m, p):
    z = -.958
    foot = _at_height(z, 2.688, 1, .026)[0]
    rounded_box(m, p["silver_paint"], add(foot, (.025,.031,0)), (.125,.261,.489), .049, -6)
    for dz in (-.140,.140):
        tube(m, p["alloy"], [add(foot,(.022,.031,dz)), (1.241,2.822,z+dz), (1.483,2.869,z+dz)], .032, 12)
    shell = (1.597, 2.859, z)
    rounded_box(m, p["coral"], shell, (.321,.235,.452), .092)
    rounded_box(m, p["silver_paint"], (1.667,2.860,z), (.226,.196,.059), .024)
    for z_end in (z-.156, z+.155):
        _revolve(m, p["alloy"], (1.643,2.865,z_end), (0,0,1), ((-.038,.090),(.041,.090),(.048,.074)), 24)
    cable_z = z+.132
    fairlead = (1.732, 2.779, cable_z)
    rounded_box(m, p["graphite"], fairlead, (.182,.094,.122), .036)
    tube(m, p["steel"], [(1.760,2.803,cable_z),(1.786,2.690,cable_z),(1.782,2.460,cable_z)], .0076, 9)
    _revolve(m, p["safety"], (1.782,2.509,cable_z), (0,1,0), ((-.069,.026),(-.051,.045),(.032,.043),(.073,.021)), 20)
    tube(m, p["steel"], [(1.782,2.454,cable_z),(1.779,2.405,cable_z+.012),
                         (1.772,2.357,cable_z+.049),(1.771,2.363,cable_z+.103),
                         (1.774,2.401,cable_z+.126),(1.778,2.422,cable_z+.111)], .014, 11)
    tube(m, p["gold"], [(1.777,2.393,cable_z+.020),(1.777,2.422,cable_z+.111)], .008, 8)
    _text(m, "HOIST", "#ebe4d4", .132, .047,
          lambda u,v: ((1.758,2.887+v,z-.088-u),(1,0,0)))


def _search_light(m, p):
    x, y, z = SEARCH_PIVOT
    base = (x-.028, y+.104, z+.026)
    rounded_box(m, p["graphite"], base, (.418,.165,.438), .058)
    for hand in (-1, 1):
        tube(m, p["fastener"], [add(base,(hand*.178,.020,.073)), (x+hand*.199,y-.011,z), (x+hand*.163,y-.050,z)], .032, 12)
        _revolve(m, p["steel"], (x+hand*.175,y-.026,z), (hand,0,0), ((-.021,.050),(.018,.049),(.026,.037),(.026,0)), 20)
    light = m.part("SearchLight", SEARCH_PIVOT)
    _revolve(light, p["graphite"], SEARCH_PIVOT, SEARCH_DIR,
             ((-.051,0),(-.049,.060),(-.034,.112),(.036,.137),(.121,.160),(.200,.172),(.222,.167),(.227,.143)), 40)
    _revolve(light, p["steel"], SEARCH_PIVOT, SEARCH_DIR, ((.220,.154),(.231,.151),(.234,.142)), 40)
    _revolve(light, p["white_lamp"], SEARCH_PIVOT, SEARCH_DIR, ((.233,.140),(.237,.105),(.242,.032),(.242,0)), 40)
    u, v = _basis(SEARCH_DIR)
    for i in range(8):
        axis = add(mul(u, cos(tau*i/8)), mul(v, sin(tau*i/8)))
        start = add(add(SEARCH_PIVOT, mul(SEARCH_DIR,.124)), mul(axis,.159))
        stop = add(add(SEARCH_PIVOT, mul(SEARCH_DIR,.186)), mul(axis,.172))
        tube(light, p["fastener"], [start,stop], .009, 8)


def _wheel_tire(m, p, hub, radius, width):
    w, r = width*.5, radius
    axle = (1, 0, 0)
    _revolve(m, p["tire"], hub, axle,
             ((-w,.599*r),(-w,.782*r),(-.926*w,.862*r),(-.801*w,.928*r),(-.610*w,.979*r),
              (-.486*w,r),(-.162*w,r),(-.128*w,.990*r),(-.099*w,r),(.092*w,r),(.126*w,.991*r),
              (.158*w,r),(.489*w,r),(.625*w,.977*r),(.810*w,.929*r),(.947*w,.855*r),(w,.770*r),(w,.596*r)), 40)
    for sign in (-1, 1):
        face = add(hub, (sign*.932*w,0,0))
        aim = (sign,0,0)
        _revolve(m, p["rib"], face, aim, ((-.011,.674*r),(.007,.705*r),(.008,.769*r),(-.009,.832*r)), 42)
        _revolve(m, p["alloy"], face, aim, ((-.025,.638*r),(.012,.645*r),(.023,.602*r),
                  (.022,.559*r),(-.020,.521*r),(-.024,.441*r)), 36)
        _revolve(m, p["navy"], add(face,mul(aim,-.022)), aim, ((-.041,.546*r),(.008,.514*r),(.008,0)), 32)
        cx = face[0]+sign*.020
        for i in range(6):
            angle = tau*i/6
            a = (cx, hub[1] + .373*r*cos(angle), hub[2] + .373*r*sin(angle))
            b = (cx-.019*sign, hub[1] + .553*r*cos(angle+.096), hub[2] + .553*r*sin(angle+.096))
            m.beam(p["alloy"], a, b, .087*r, .024)
            rivet = (cx, hub[1]+.253*r*cos(angle), hub[2]+.253*r*sin(angle))
            _revolve(m, p["steel"], rivet, aim, ((-.009,.039*r),(.003,.040*r),(.009,.032*r),(.009,0)), 8)
        _revolve(m, p["fastener"], face, aim, ((-.014,.353*r),(.016,.350*r),(.034,.256*r),(.035,.181*r)), 25)
        _revolve(m, p["steel"], face, aim, ((.031,.207*r),(.043,.203*r),(.049,.151*r),(.049,0)), 20)


def _bay_skin_y(x,z,main):
    half, bottom, waist, _ = AIRFRAME(z)
    u = clamp(abs(x)/half)**(1/.683)
    hull = waist - (waist-bottom)*sqrt(max(0,1-u*u))
    if not main:
        return hull
    cx,cy,w,h = POD(z)
    t = abs(abs(x)-cx)/w
    if t > 1:
        return hull
    pod = cy-h*max(0,1-t**(2/.79))**(.79/2)
    return min(hull,pod)


def _cover_y(x,z,main):
    skin = _bay_skin_y(x,z,main)
    if not main:
        return skin-.007
    # The belly of each pod has a short blister over the folded tire.
    front,rear,inner = MAIN_BAY
    envelope = smooth(front+.005,front+.075,z)*smooth(rear-.005,rear-.083,z)
    envelope *= smooth(inner+.006,.542,abs(x))*smooth(1.414,1.278,abs(x))
    return lerp(skin,min(skin,.881),envelope)


def _main_ceiling_y(x):
    return MAIN_WELL_CEILING-.205*smooth(1.11,1.38,abs(x))


def _bay_footprint(main,hand,u,v):
    front,rear,edge = MAIN_BAY if main else NOSE_BAY
    z = lerp(front,rear,v)
    x = lerp(edge,_main_outer(z),u) if main else lerp(-edge,edge,u)
    return x*hand,z


def _bay_liner(m,p,main,hand):
    """Close the mouth with a recessed wheelhouse instead of a painted recess."""
    us,vs = samples(0,1,.0625),samples(0,1,.072)

    def ring_at(u,v,top=False):
        x,z = _bay_footprint(main,hand,u,v)
        if not top:
            return x,_bay_skin_y(x,z,main)+.003,z
        if main:
            x = hand*lerp(abs(x),1.481,smooth(1.20,1.66,abs(x)))
            cap = _main_ceiling_y(x)
        else:
            cap = NOSE_WELL_CEILING
        return x,cap,z

    uv = _perimeter(us,vs)
    rim = [ring_at(u,v) for u,v in uv]
    high = [ring_at(u,v,True) for u,v in uv]
    center = ring_at(.5,.5,True)
    for i,b in enumerate(rim):
        a,c,d = rim[i-1],high[i],high[i-1]
        points = (a,b,c,d)
        _winding(m,p["intake"],points,sub(center,b))
        _winding(m,p["liner"],points,sub(b,center))
    tube(m,p["fastener"],rim,.009,8,closed=True)

    def ceiling(u,v):
        return ring_at(u,v,True),(0,-1,0)

    _grid(m,p["graphite"],ceiling,us,vs)
    _grid(m,p["floor" if main else "seat_base"],ceiling,us,vs,True)
    if main:
        for z in (MAIN_BAY[0]+.055,MAIN_BAY[1]-.062):
            tube(m,p["alloy"],[(hand*x,MAIN_WELL_CEILING+.008,z) for x in (.44,.76,1.019)],.009,8)
    else:
        rounded_box(m,p["graphite"],(0,NOSE_WELL_CEILING+.009,-2.731),(.386,.025,.258),.012)


def _bay_cover(m,p,name,hand,main,hinge,angle,left,right,span=None):
    leaf = m.part(name,hinge)
    front,rear = span if span else (MAIN_BAY[:2] if main else NOSE_BAY[:2])
    axis = AXIS_X if span else AXIS_Z

    def at(u,v,depth=0):
        z = lerp(front+.006,rear-.006,v)
        x = hand*lerp(left(z),right(z),u)
        y = _cover_y(x,z,main)
        slope_x = (_cover_y(x+.002,z,main)-_cover_y(x-.002,z,main))/.004
        slope_z = (_cover_y(x,z+.002,main)-_cover_y(x,z-.002,main))/.004
        return (x,y-.006+depth,z),unit((slope_x,-1,slope_z))

    us,vs = samples(0,1,.083),samples(0,1,.083)
    _grid(leaf,p["navy" if main else "belly"],at,us,vs)
    _grid(leaf,p["trim"],lambda u,v: at(u,v,.036),us,vs,True)
    uv = _perimeter(us,vs)
    outer = [at(u,v)[0] for u,v in uv]
    inner = [at(u,v,.036)[0] for u,v in uv]
    center = at(.5,.5)[0]
    for i,b in enumerate(outer):
        _winding(leaf,p["fastener"],(outer[i-1],b,inner[i],inner[i-1]),sub(b,center))
    for v in (.15,.83):
        tube(leaf,p["alloy"],[at(u,v,.043)[0] for u in samples(.078,.922,.142)],.012 if main else .009,8)
    for f in (.231,.775):
        if span:
            x,y,z = at(f,0 if hinge[2] == front else 1,.029)[0]
            joint = (x,hinge[1],hinge[2])
        else:
            side_u = min((0,1),key=lambda u: abs(at(u,f)[0][0]-hinge[0]))
            x,y,z = at(side_u,f,.029)[0]
            joint = (hinge[0],hinge[1],z)
        tube(leaf,p["fastener"],[(x,y,z),joint],.018,8)
        _revolve(m,p["alloy"],joint,axis,((-.040,.034),(.040,.034),(.043,.028),(.043,0)),14)
    _park_mesh(leaf,hinge,axis,angle)


def _landing_bays(m,p):
    _bay_liner(m,p,False,1)
    for side,hand in (("Port",-1),("Starboard",1)):
        _bay_liner(m,p,True,hand)
        _bay_cover(m,p,"NoseBayDoor"+side,hand,False,_nose_bay_hinge(hand),hand*101.,
                   lambda z: .006,lambda z: NOSE_BAY[2]-.005)
        _bay_cover(m,p,"MainBayInner"+side,hand,True,_main_inner_hinge(hand),-hand*97.,
                   lambda z: MAIN_BAY[2]+.004,lambda z: 1.050)
        for aft,span in ((False,(MAIN_BAY[0],MAIN_BAY_SPLIT)),(True,(MAIN_BAY_SPLIT,MAIN_BAY[1]))):
            name = "MainBayOuter"+("Aft" if aft else "")+side
            _bay_cover(m,p,name,hand,True,_main_outer_hinge(hand,aft),-MAIN_OUTER_PARK if aft else MAIN_OUTER_PARK,
                       lambda z: 1.058,lambda z: _main_outer(z)-.004,span)


def _gear(m, p):
    for name, mirror, hub, width in (("WheelMainStarboard", "WheelMainPort", MAIN_WHEEL, .214),
                                      ("WheelNoseStarboard", "WheelNosePort", NOSE_WHEEL, .151)):
        tire = m.part(name, hub)
        _wheel_tire(tire, p, hub, hub[1], width)
        m.instance(mirror, name, (-hub[0], hub[1], hub[2]))
    for hand,side in ((-1,"Port"),(1,"Starboard")):
        x,y,z = MAIN_WHEEL
        pivot = _main_pivot(hand)
        leg = m.part("MainLeg"+side,pivot)
        foot = (hand*(x-.130), y+.014,z)
        axis = unit(sub(pivot,foot))
        length = dist(pivot,foot)
        _revolve(leg,p["steel"],foot,axis,((-.036,.072),(.015,.083),(.150,.063),(.401,.062),(.418,.082)),24)
        _revolve(leg,p["alloy"],foot,axis,
                 ((.278,.079),(.324,.098),(.420,.101),(.579,.088),(length-.064,.105),(length-.015,.097)),24)
        _revolve(leg,p["graphite"],foot,axis,((.316,.102),(.338,.110),(.359,.111),(.377,.105)),24)
        knee, stay = add(foot,mul(axis,.306)), (hand*1.521,.929,z+.185)
        leg.beam(p["alloy"],knee,stay,.086,.039)
        leg.beam(p["fastener"],add(foot,mul(axis,.073)),add(knee,(hand*.041,.015,-.071)),.062,.034)
        tube(leg,p["alloy"],[foot,(hand*(x+.060),y+.012,z)],.065,16)
        for joint in (foot,knee,stay):
            _revolve(leg,p["steel"],joint,(hand,0,0),((-.035,.043),(.029,.043),(.036,.032),(.036,0)),14)
        tube(leg,p["black"],[(hand*1.511,1.039,z-.047),(hand*1.448,.866,z-.114),
                             (hand*1.439,.553,z-.118),(hand*1.456,.335,z+.021)],.010,8)
        _revolve(m,p["fastener"],pivot,AXIS_Z,((-.161,.076),(-.118,.090),(.119,.090),(.157,.071),(.157,0)),22)
        _pod(m,p,hand)

    x,y,z = NOSE_WHEEL
    leg = m.part("NoseLeg",NOSE_LEG)
    tube(leg,p["steel"],[(-.174,y,z),(.174,y,z)],.052,20)
    for hand in (-1,1):
        tube(leg,p["alloy"],[(hand*.106,y,z),(hand*.115,.361,z-.018),(hand*.064,.480,z-.038)],.049,14)
    pylon = (0,.426,z-.036)
    pylon_up = unit(sub(NOSE_LEG,pylon))
    _revolve(leg,p["steel"],pylon,pylon_up,((0,.074),(.073,.073),(.219,.060),(.326,.060),(.332,.079)),22)
    _revolve(leg,p["silver_paint"],pylon,pylon_up,((.200,.078),(.254,.097),(.318,.096),(.474,.106),(.513,.092)),22)
    tube(leg,p["graphite"],[(0,.421,z-.105),(0,.550,z-.158),(0,.735,z-.110),(0,.917,z-.055)],.026,10)
    _revolve(m,p["fastener"],NOSE_LEG,AXIS_X,((-.214,.072),(-.145,.091),(.147,.091),(.214,.072),(.214,0)),22)
    _revolve(m,p["white_lamp"], (-.360,.904,-4.057), unit((0,-.412,-.912)),
             ((-.017,.095),(.012,.096),(.020,.087),(.020,0)), 28)
    _landing_bays(m,p)


def _step_cassette(m,p):
    """A shallow underfloor sleeve with a hinged shutter at the outboard end."""
    inner,outer,front,rear = STEP_BAY

    def floor(x,z):
        taper = smooth(front,front+.095,z)*smooth(rear,rear-.095,z)
        level = lerp(.804,.706,smooth(inner,.525,x))
        return lerp(_bay_skin_y(x,z,False),level,taper)

    def skin(x,z):
        dx = (floor(x+.002,z)-floor(x-.002,z))/.004
        dz = (floor(x,z+.002)-floor(x,z-.002))/.004
        return (x,floor(x,z),z),unit((dx,-1,dz))

    xs,zs = samples(inner,outer,.064),samples(front,rear,.075)
    _grid(m,p["belly"],skin,xs,zs)
    _grid(m,p["intake"],lambda x,z: ((x,floor(x,z)+.019,z),(0,1,0)),xs,zs)
    for z,normal in ((front,(0,0,1)),(rear,(0,0,-1))):
        for a,b in zip(xs,xs[1:]):
            _winding(m,p["belly"],((a,floor(a,z),z),(b,floor(b,z),z),(b,1.018,z),(a,1.018,z)),normal)
    for z in (front+.073,rear-.073):
        tube(m,p["track"],[(inner+.023,.870,z),(1.025,.870,z),(outer-.014,.870,z)],.013,9)
        tube(m,p["graphite"],[(inner+.044,.924,z),(1.042,.924,z),(outer-.020,.924,z)],.017,10)
        _revolve(m,p["alloy"],(outer,.712,z),AXIS_Z,((-.042,.025),(.042,.025),(.047,.019),(.047,0)),12)

    hatch = m.part("RescueStepHatch",STEP_HATCH)
    uvs = samples(0,1,.071)
    vs = (0,.11,.31,.65,.89,1.)

    def plate(u,v,depth=0.):
        z = lerp(front+.068,rear-.068,u)
        lip = .016*smooth(.118,0,u)+.016*smooth(.882,1,u)
        x = outer+.018*sin(pi*v)-depth
        return (x,lerp(.713+lip,.991-lip,v),z),(1,0,0)

    _grid(hatch,p["navy"],plate,uvs,vs)
    _grid(hatch,p["trim"],lambda u,v: plate(u,v,.021),uvs,vs,True)
    uv = _perimeter(uvs,vs)
    out = [plate(u,v)[0] for u,v in uv]
    inside = [plate(u,v,.021)[0] for u,v in uv]
    center = plate(.5,.5)[0]
    for i,b in enumerate(out):
        _winding(hatch,p["fastener"],(out[i-1],b,inside[i],inside[i-1]),sub(b,center))
    _park_mesh(hatch,STEP_HATCH,AXIS_Z,STEP_HATCH_PARK)


def _access_steps(m, p):
    upper = m.part("RescueStepUpperLinks",STEP_UPPER)
    lower = m.part("RescueStepLowerLinks",STEP_LOWER)
    carriage = m.part("RescueStepCarriage",STEP_UPPER)
    for z in (-.962,.349):
        mount = (STEP_UPPER[0],STEP_UPPER[1],z)
        joint = (STEP_LOWER[0],STEP_LOWER[1],z)
        tube(carriage,p["fastener"],[(1.206,.980,z),(1.339,.974,z),mount],.031,10)
        tube(upper,p["steel"],[mount,(1.479,.846,z),joint],.028,12)
        tube(upper,p["fastener"],[(1.449,.931,z+.045),(1.499,.756,z+.045),(1.562,.654,z+.045)],.021,10)
        tube(lower,p["steel"],[joint,(1.693,.477,z),(1.864,.334,z)],.026,12)
        tube(lower,p["fastener"],[(1.632,.579,z+.044),(1.708,.433,z+.044),(1.820,.340,z+.044)],.020,10)
        for part,hinge in ((carriage,mount),(upper,joint)):
            _revolve(part,p["graphite"],hinge,AXIS_Z,((-.052,.052),(.048,.052),(.056,.041),(.056,0)),16)
    lower_tread = m.part("RescueStepsLower",LOWER_TREAD)
    upper_tread = m.part("RescueStepsUpper",UPPER_TREAD)
    for part,(x,y,z),width,span in ((lower_tread,LOWER_TREAD,.400,1.440),
                                   (upper_tread,UPPER_TREAD,.325,1.440),(m,(1.251,1.001,-.304),.239,1.808)):
        rounded_box(part,p["alloy"],(x,y,z),(width,.065,span),.025)
        rounded_box(part,p["graphite"],(x,y+.033,z),(width-.048,.014,span-.095),.007)
        rounded_box(part,p["reflect"],(x+width*.416,y+.015,z),(.022,.041,span-.125),.009)
        for cut in samples(z-.5*span+.11,z+.5*span-.11,.113):
            part.box(p["fastener"],(x,y+.041,cut),(width-.090,.007,.013))
    for y,z in ((1.94,-1.412),(2.09,.755)):
        point = _at_height(z, y, 1, .018)[0]
        tube(m,p["steel"], [add(point,(0,-.137,0)), add(point,(.057,-.115,0)),
                             add(point,(.058,.114,0)), add(point,(0,.140,0))], .014, 11)
    _step_cassette(m,p)


MAIN_BLADE = Profile(((.312,.226,-.025,.036,10),(.52,.246,-.023,.053,10),(.89,.362,-.041,.079,9),
                      (1.387,.457,-.033,.085,8),(2.660,.450,-.014,.078,6.6),
                      (4.698,.428,.003,.042,4.8),(5.930,.399,.025,-.016,3.8),
                      (6.208,.366,.057,-.030,3.7),(6.330,.348,.084,-.037,3.6),
                      (6.548,.313,.144,-.056,4.1),(6.687,.227,.211,-.074,5),
                      (6.755,.106,.257,-.081,5.4),(6.777,.036,.276,-.086,5.6)))
TAIL_BLADE = Profile(((.092,.087,0,.002,24),(.183,.170,-.015,.004,23),(.344,.161,.004,.006,19),
                      (.555,.133,.035,.012,16),(.670,.107,.059,.016,13),(.701,.065,.067,.017,13)))
TAILPLANE = Profile(((.006,.995,-.020,0,0),(.324,.917,.020,.008,0),(.678,.757,.111,.030,0),
                     (1.241,.562,.268,.078,0),(1.650,.424,.412,.124,0),
                     (1.786,.301,.474,.143,0),(1.827,.110,.535,.146,0)))


def _foil(m, profile, origin, span, chord, up, material, step, thickness=.15, segments=24):
    """A closed rounded foil section, with a swept planform and tapered tip."""
    def pos(t, phi):
        c, sweep, lift, twist = profile(t)
        t_chord = (.5+.5*cos(phi))
        u = (t_chord-.397)*c
        v = sin(phi)*c*thickness*(.75-.36*t_chord) + c*.028*sin(pi*t_chord)
        tilt = radians(twist)
        return add(origin, add(mul(span,t), add(mul(chord,sweep + u*cos(tilt) - v*sin(tilt)),
                                                mul(up,lift + u*sin(tilt) + v*cos(tilt)))))

    def sample(t, phi):
        span_tangent = sub(pos(min(t+.001,profile.z[-1]),phi),pos(max(t-.001,profile.z[0]),phi))
        foil_tangent = sub(pos(t,phi+.003),pos(t,phi-.003))
        ideal = add(mul(chord,cos(phi)),mul(up,sin(phi)))
        normal = unit(cross(span_tangent,foil_tangent))
        return pos(t,phi), normal if dot(normal,ideal) >= 0 else mul(normal,-1)

    ts = divisions(profile.z, step)
    angles = sorted({tau*j/segments for j in range(segments+1)} | {pi-.214,pi+.214})
    rows = [[sample(t,a) for a in angles] for t in ts]
    for i, (low, high) in enumerate(zip(rows,rows[1:])):
        mid = (ts[i]+ts[i+1])*.5
        for j in range(len(angles)-1):
            a = (angles[j]+angles[j+1])*.5
            _curve_face(m, material(mid,a), (low[j],low[j+1],high[j+1],high[j]))
    for axis,t,ring in ((mul(span,-1),ts[0],rows[0]),(span,ts[-1],rows[-1])):
        center = mul(add(pos(t,0),pos(t,pi)),.5)
        for a,b in zip(ring,ring[1:]):
            _winding(m, material(t,pi*.50),(center,a[0],b[0]),axis)


def _main_rotor(m, p):
    pivot = MAIN_HUB
    x,y,z = pivot
    mast_axis = (0,1,0)
    _revolve(m,p["navy"],(x,3.386,z),mast_axis,
             ((-.300,.485),(-.080,.448),(.091,.361),(.133,.287),(.190,.257),(.222,.206),(.227,.172)), 48)
    _revolve(m,p["alloy"],(x,3.539,z),mast_axis,
             ((-.020,.263),(.012,.288),(.048,.286),(.061,.245),(.067,.183)), 48)
    _revolve(m,p["steel"],pivot,mast_axis,
             ((-.390,.140),(-.282,.140),(-.258,.112),(-.143,.107),(-.087,.151),(.036,.124)), 32)
    _revolve(m,p["graphite"],pivot,mast_axis,
             ((-.254,.214),(-.216,.250),(-.187,.251),(-.173,.206),(-.165,.116)), 36)
    rotor = m.part("MainRotor", pivot)
    _revolve(rotor,p["steel"],pivot,mast_axis,
             ((-.103,.099),(-.087,.173),(-.061,.220),(.017,.241),(.095,.220),(.130,.158),(.154,.128)), 40)
    _revolve(rotor,p["silver_paint"],pivot,mast_axis,
             ((.130,.163),(.169,.146),(.202,.112),(.220,.057),(.228,0)), 40)

    def material(t,a):
        if t < .52:
            return p["fastener"]
        if 6.208 <= t < 6.329 or t > 6.548:
            return p["reflect" if t < 6.329 else "gold"]
        return p["edge" if abs(a-pi) < .215 else "rotor"]

    for j in range(5):
        angle = radians(6) + j*tau/5
        span = (cos(angle),0,sin(angle))
        chord = cross(mast_axis,span)
        _foil(rotor, MAIN_BLADE, pivot, span, chord, mast_axis, material, .424, .171)

        def at(r,h,u=0):
            return add(pivot,add(mul(span,r),add(mul(mast_axis,h),mul(chord,u))))

        _revolve(rotor,p["alloy"],at(.148,.042),span,((0,.098),(.083,.108),(.192,.089),(.235,.076),(.273,.091)),24)
        _revolve(rotor,p["black"],at(.226,.04),span,((0,.101),(.046,.102),(.052,.090),(.086,.090),(.096,.093)),24)
        _revolve(rotor,p["steel"],at(.455,.080),mast_axis,((-.042,.045),(.032,.045),(.037,.032),(.037,0)),12)
        tube(rotor,p["steel"],[at(.197,-.178,.061),at(.363,-.105,.096),at(.507,.023,.106)],.013,10)
        for ball in (at(.197,-.178,.061),at(.507,.023,.106)):
            ellipsoid(rotor,p["alloy"],ball,(.022,.022,.022),12,8)
        rounded_box(rotor,p["fastener"],at(.319,-.061,-.028),(.161,.059,.090),.018,90-angle*180/pi)


TAIL_DUCT = ((-.202,.0),(-.104,-.021),(.103,-.021),(.210,.002),(.260,.125),(.272,.421),
             (.238,.740),(.131,.957),(.024,1.0),(-.073,.984),(-.180,.868),(-.240,.580),
             (-.258,.265),(-.242,.105),(-.202,.0))


def _duct_at(x, t, a):
    _,cy,cz = TAIL_HUB
    u,v = cos(a),sin(a)
    front_sweep = .26*max(0,-v)**2 + .10*max(0,-u)
    outer_y = .974*u - .023*v
    outer_z = .972*v + .198*max(0,u)**2 - front_sweep
    return x*(1-.15*max(0,u)), cy+lerp(.722*u,outer_y,t), cz+lerp(.722*v,outer_z,t)


def _tail(m,p):
    _mould_skin(m,p["coral"],TAIL_FILLET,1,divisions(TAIL_FILLET.z,.057),samples(0,tau,tau/26))
    angles = samples(0,tau,tau/88)
    rows = [[_duct_at(x,t,a) for a in angles] for x,t in TAIL_DUCT]
    normals = []
    for i, circle in enumerate(rows):
        before, after = rows[(i-1) % (len(rows)-1)], rows[(i+1) % (len(rows)-1)]
        normals.append([unit(cross(sub(after[j],before[j]), sub(circle[(j+1) % (len(circle)-1)],circle[j-1 if j else -2])))
                        for j in range(len(angles))])
    for row in normals:
        row[-1] = row[0]
    for i,(low,high) in enumerate(zip(rows,rows[1:])):
        for j,(a,b) in enumerate(zip(angles,angles[1:])):
            norms = (normals[i][j],normals[i][j+1],normals[i+1][j+1],normals[i+1][j])
            material = p["intake" if i < 3 else "steel" if i in (3,13) else "ivory"]
            if 4 <= i <= 12 and (1.425 < (a+b)*.5 < 5.568 or i in (6,7,8,9)):
                material = p["coral"]
            _curve_face(m, material, tuple(zip((low[j],low[j+1],high[j+1],high[j]),norms)))
    for h in (-1,1):
        tube(m,p["navy"],[_duct_at(h*.266,.347,a) for a in angles[:-1]],.008,8,closed=True)
        for a in (0,.478,1.262,2.053,2.765,3.861,4.556,5.248,5.881):
            pos = _duct_at(.264*h,.247,a)
            _revolve(m,p["alloy"],pos,(h,0,0),((-.010,.015),(.005,.015),(.009,.011),(.009,0)),10)

    _,cy,cz = TAIL_HUB
    for a in (.37,2.23,4.43):
        ends = [(-.151,cy+r*cos(a+off),cz+r*sin(a+off)) for r,off in ((.086,.0),(.285,.071),(.644,.012),(.731,-.034))]
        tube(m,p["graphite"],ends,.036,13)
    _revolve(m,p["alloy"],TAIL_HUB,(1,0,0),((-.248,.099),(-.236,.145),(-.177,.149),(-.136,.122),(.033,.092)),30)
    rotor = m.part("TailRotor",TAIL_HUB)
    _revolve(rotor,p["steel"],TAIL_HUB,(1,0,0),((-.072,.116),(-.050,.136),(.050,.132),(.090,.088),(.095,.056),(.095,0)),32)
    for j in range(11):
        a = tau*j/11 + radians(11) + radians(2.6)*sin(j*3.2)
        span = (0,cos(a),sin(a))
        _foil(rotor,TAIL_BLADE,TAIL_HUB,span,cross((1,0,0),span),(1,0,0),
              lambda t, phi: p["edge" if t > .670 or abs(phi-pi) < .215 else "rotor"],.143,.179,16)

    for hand in (-1,1):
        origin = (0,2.241,5.909)
        _foil(m,TAILPLANE,origin,(hand,0,0),(0,0,1),(0,1,0),
              lambda t,phi: p["coral" if t > 1.24 else "navy" if phi > pi else "ivory"],.135,.184)
        ellipsoid(m,p["graphite"],(1.806*hand,2.398,6.489),(.107,.057,.171),24,10)
        ellipsoid(m,p["green_lamp" if hand == 1 else "red_lamp"],(1.877*hand,2.414,6.465),(.044,.045,.089),20,10)
        _side_text(m,"07","#f4e3c9",hand,7.355,2.256,.351,.137)
    ellipsoid(m,p["graphite"],(0,3.940,8.243),(.135,.070,.189),22,10)
    ellipsoid(m,p["red_lamp"],(0,4.000,8.241),(.097,.058,.127),24,12)
    ellipsoid(m,p["white_lamp"],(0,3.054,9.002),(.123,.057,.039),20,10)


def _seat(m, p, x, z, yaw=0, flight=False, rise=0):
    """Upholstered seat with a tubular frame, visible restraint and floor anchors."""
    angle = radians(yaw)
    w, lift = (.566, .393) if flight else (.520, .325)
    base = (x,FLOOR+rise,z)

    def at(u,y,v):
        return add(base,(u*cos(angle)+v*sin(angle),y,v*cos(angle)-u*sin(angle)))

    def soft(key,u,y,v,wid,thick,depth,r):
        rounded_box(m,p[key],at(u,y,v),(wid,thick,depth),r,yaw)

    for side in (-1,1):
        u = side*w*.308
        tube(m,p["alloy"],[at(u,.025,-.294),at(u,.044,-.234),at(u,.074,.242)],.022,10)
        tube(m,p["fastener"],[at(u,.044,-.174),at(u,lift-.133,-.070),at(u,lift-.063,.173),at(u,.057,.191)],.028,12)
        if flight:
            tube(m,p["steel"],[at(side*w*.375,lift+.071,.252),at(side*w*.515,lift+.298,.193),
                              at(side*w*.503,lift+.305,.028),at(side*w*.460,lift+.282,-.159)],.024,12)
            soft("graphite",side*w*.503,lift+.311,-.061,.079,.062,.243,.027)
    soft("seat_base",0,lift-.044,-.020,w,.150,.542,.048)
    soft("fabric",0,lift+.033,-.049,w*.907,.123,.462,.056)
    soft("fabric_light",0,lift+.072,-.058,w*.660,.057,.356,.025)
    for side in (-1,1):
        soft("fabric",side*w*.411,lift+.092,-.069,w*.138,.117,.375,.047)
        tube(m,p["thread"],[at(side*w*.313,lift+.096,v) for v in (-.211,-.157,.121)],.0030,6)
    soft("seat_base",0,lift+.378,.237,w*.936,.708,.128,.057)
    soft("fabric",0,lift+.361,.155,w*.880,.581,.146,.069)
    soft("fabric_light",0,lift+.377,.083,w*.681,.483,.064,.029)
    soft("fabric",0,lift+.733,.218,w*.584,.169,.185,.066)
    soft("fabric_light",0,lift+.741,.142,w*.463,.125,.090,.045)
    for hand in (-1,1):
        strap = [at(hand*.123,lift+.667,.082),at(hand*.133,lift+.555,.055),
                 at(hand*.105,lift+.305,.049),at(hand*.036,lift+.139,.007)]
        # A few millimetres of width and thickness distinguish webbing from the frame tubes.
        for a,b in zip(strap,strap[1:]):
            m.beam(p["harness"],a,b,.033,.012)
        m.beam(p["harness"],at(hand*.239,lift+.088,-.123),at(hand*.012,lift+.136,-.019),.035,.010)
        soft("steel",hand*.133,lift+.557,.040,.050,.037,.018,.006)
    soft("graphite",0,lift+.138,-.037,.089,.057,.059,.013)
    soft("safety",0,lift+.157,-.063,.044,.026,.008,.004)


def _plane(center, right, up):
    normal = unit(cross(right,up))

    def at(x,y,d=0):
        return add(center,add(mul(right,x),add(mul(up,y),mul(normal,d))))

    return at, normal


def _panel(m, material, at, n, width, height, radius, depth, thickness):
    corners = ((width*.5-radius,height*.5-radius,0),(-width*.5+radius,height*.5-radius,pi*.5),
               (-width*.5+radius,-height*.5+radius,pi),(width*.5-radius,-height*.5+radius,1.5*pi))
    outline = [(x+radius*cos(a),y+radius*sin(a)) for x,y,start in corners
               for a in samples(start,start+pi*.5,pi*.125)]
    face = [at(x,y,depth) for x,y in outline]
    back = [at(x,y,depth-thickness) for x,y in outline]
    for i,b in enumerate(face):
        a = face[i-1]
        m.tri(material,at(0,0,depth),a,b)
        _winding(m,material,(a,back[i-1],back[i],b),cross(sub(b,a),n))


def _display(m,p,center,width,height,n,style):
    right, up = (1,0,0), cross(n,(1,0,0))
    at,n = _plane(center,right,up)
    _panel(m,p["alloy"],at,n,width,height,.025,.023,.032)
    _panel(m,p["graphite"],at,n,width-.018,height-.017,.018,.033,.012)
    _panel(m,p["lcd"],at,n,width-.078,height-.046,.007,.039,.007)

    def screen(u,v,d=.041):
        return at((u-.5)*(width-.095),(v-.5)*(height-.056),d)

    def fill(material,coords,depth=.041):
        rim,faces = polygon(coords)
        for inds in faces:
            m.tri(p[material],*(screen(*rim[i],depth) for i in inds))

    def line(color, coords, radius=.0027):
        tube(m,p[color],[screen(u,v,.047) for u,v in coords],radius,6)

    if style == "horizon":
        fill("horizon_blue",((.18,.59),(.86,.43),(.86,.96),(.18,.96)))
        fill("horizon_earth",((.18,.07),(.86,.07),(.86,.43),(.18,.59)))
        line("reflect",((.19,.589),(.85,.435)))
        for y in (.28,.39,.61,.72,.83):
            line("cyan",((.39,y+.019),(.61,y-.033)),.0016)
        line("gold",((.26,.510),(.411,.515),(.457,.456),(.542,.456),(.579,.510),(.75,.510)),.0033)
        for u in (.08,.94):
            for v in (.18,.31,.44,.57,.70,.83):
                line("cyan",((u-.029,v),(u+.034,v)),.0016)
        label = "HOLD"
    elif style == "chart":
        fill("chart_water",((.025,.07),(.97,.07),(.97,.94),(.025,.94)))
        fill("chart_land",((.025,.94),(.454,.94),(.419,.729),(.307,.669),(.359,.493),
                           (.278,.391),(.288,.299),(.175,.244),(.136,.071),(.024,.071)),.044)
        fill("chart_land",((.733,.279),(.796,.209),(.866,.285),(.847,.359),(.794,.399)),.044)
        for u in (.30,.54,.79):
            line("case",((u,.095),(u,.93)),.0020)
        line("reflect",((.131,.329),(.392,.441),(.556,.753),(.789,.606),(.891,.825)))
        for x,y in ((.395,.443),(.557,.746),(.788,.607)):
            line("gold",((x-.027,y),(x,y+.042),(x+.027,y),(x,y-.042),(x-.027,y)))
        label = "LUMA BAY"
    else:
        for u in (.25,.49,.73):
            line("chart_water",((u,.128),(u,.86)),.0014)
        for v in (.32,.48,.64):
            line("chart_water",((.034,v),(.970,v)),.0014)
        line("cyan",((.042,.351),(.231,.362),(.261,.472),(.302,.393),(.348,.449),(.418,.439),
                     (.514,.300),(.565,.524),(.606,.601),(.660,.477),(.757,.482),(.813,.334),(.952,.379)))
        label = "SAR RADIO"

    _text(m,label,"#d2f3dd",width*.6,.034,lambda u,v:(at(u,height*.367+v,.049),n))
    for x in (-width*.5+.026,width*.5-.026):
        for y in (-height*.31,-height*.06,height*.19):
            _revolve(m,p["fastener"],at(x,y,.032),n,((0,.010),(.009,.010),(.011,.008),(.011,0)),10)


def _gauge(m,p,at,n,x,y,radius,phase):
    root = at(x,y,.047)
    _revolve(m,p["steel"],root,n,((-.008,radius*.98),(.010,radius),(.018,radius*.88)),24)
    _revolve(m,p["lcd"],root,n,((.012,radius*.85),(.017,radius*.85),(.017,0)),24)
    for i in range(9):
        a = -.2*pi+i*pi*1.38/8
        tube(m,p["reflect"],[at(x+d*cos(a),y+d*sin(a),.067) for d in (.65*radius,.80*radius)],.00175,5)
    m.tri(p["gold"],at(x-.005,y-.005,.069),at(x+.005,y-.005,.069),at(x+.62*radius*cos(phase),y+.62*radius*sin(phase),.069))


def _cockpit(m,p):
    dashboard = ((-1.024,-3.608),(-.773,-3.801),(-.306,-3.935),(.306,-3.935),(.773,-3.801),(1.024,-3.608),
                 (1.045,-3.339),(.983,-3.249),(.305,-3.201),(-.305,-3.201),(-.983,-3.249),(-1.045,-3.339))
    m.prism(p["graphite"],dashboard,1.681,1.961)
    rounded_box(m,p["seat_base"],(0,1.663,-3.537),(1.818,.146,.424),.064)
    rounded_box(m,p["graphite"],(0,1.318,-3.280),(.335,.558,.462),.066)
    n = unit((0,.328,.945))
    at,n = _plane((0,1.802,-3.249),(1,0,0),cross(n,(1,0,0)))
    _panel(m,p["fastener"],at,n,1.992,.442,.060,.042,.101)
    tube(m,p["black"],[(-1.011,1.984,-3.280),(-.754,2.026,-3.266),(-.243,2.038,-3.235),
                        (.243,2.038,-3.235),(.754,2.026,-3.266),(1.011,1.984,-3.280)],.026,12)
    for side in (-1,1):
        x = side*.630
        _display(m,p,at(x,.011,.051),.542,.316,n,"horizon")
        rounded_box(m,p["liner"],(side*.982,1.231,-3.439),(.216,.171,.666),.035,-side*7)
        for u in (-.121,.122):
            pedal = (x+u,1.195,-3.458)
            m.beam(p["alloy"],(x+u*.88,1.066,-3.425),pedal,.031,.023)
            rounded_box(m,p["black"],pedal,(.153,.086,.084),.024)
            for h in (-.021,0,.020):
                m.box(p["fastener"],add(pedal,(0,h,.046)),(.108,.007,.010))
        root = (x,1.221,-2.682)
        _revolve(m,p["black"],root,(0,1,0),((-.065,.066),(-.024,.071),(.022,.055),(.082,.039),(.107,.023)),22)
        top = (x+.014,1.705,-2.843)
        tube(m,p["fastener"],[root,(x,1.402,-2.747),(x-.008,1.523,-2.827),top],.020,12)
        tube(m,p["graphite"],[(x+.012,1.602,-2.839),top,(x+.035,1.741,-2.810)],.037,14)
        ellipsoid(m,p["safety"],(x+.032,1.740,-2.837),(.016,.017,.013),14,8)
        cc = (x-.324,1.307,-2.374)
        tube(m,p["fastener"],[cc,(cc[0],1.351,-2.542),(cc[0]-.028,1.510,-2.667)],.023,12)
        tube(m,p["graphite"],[(cc[0]-.028,1.510,-2.667),(cc[0]-.034,1.538,-2.774)],.031,14)
        _seat(m,p,side*.585,-2.310,flight=True)
    _display(m,p,at(0,.026,.053),.505,.309,n,"chart")
    _display(m,p,(0,1.445,-3.027),.280,.142,unit((0,.711,.703)),"radio")
    for x,r,phase in ((-.295,.039,1.42),(.296,.038,2.51),(.934,.051,1.12),(-.935,.051,.77)):
        _gauge(m,p,at,n,x,-.093,r,phase)
    for x in (-.208,-.139,-.070,0,.070,.139,.208):
        center = at(x,-.168,.064)
        _revolve(m,p["alloy"],center,n,((0,.012),(.011,.013),(.018,.010),(.018,0)),12)
        tube(m,p["black"],[center,at(x+.007,-.152,.090)],.0046,7)

    overhead,roof_n = _plane((0,2.786,-2.777),(1,0,0),(0,0,1))
    _panel(m,p["graphite"],overhead,roof_n,.452,.537,.052,.034,.083)
    for x in (-.133,-.066,0,.066,.132):
        for z in (-.101,-.029,.041,.108):
            _revolve(m,p["alloy"],overhead(x,z,.035),roof_n,((0,.013),(.010,.012),(.018,.011),(.018,0)),10)
    _text(m,"CAB / AUX","#d7e5cd",.289,.046,lambda u,v:(overhead(u,-.185+v,.039),roof_n))


def _floor(m,p):
    zs = samples(-4.091,2.414,.102)
    cuts = (_nose_opening(),_main_opening(-1),_main_opening(1))

    def deck(z,v,depth):
        side = _at_height(z,FLOOR,1)[0][0]-.050
        return ((2*v-1)*side,FLOOR+depth,z),(0,1,0)

    vs = samples(0,1,.10)
    _grid(m,p["floor"],lambda z,v: deck(z,v,0),zs,vs,cuts=cuts)
    _grid(m,p["floor"],lambda z,v: deck(z,v,-.035),zs,vs,True,cuts=cuts)
    for v in (0,1):
        for a,b in zip(zs,zs[1:]):
            outline = (deck(a,v,-.035)[0],deck(a,v,0)[0],deck(b,v,0)[0],deck(b,v,-.035)[0])
            if b <= MAIN_BAY[0] or a >= MAIN_BAY[1]:
                _winding(m,p["floor"],outline,(v*2-1,0,0))
    for x in (-.892,-.528,.296,.892):
        rear = MAIN_BAY[0]-.014 if abs(x) > MAIN_BAY[2] else 2.057
        rounded_box(m,p["track"],(x,FLOOR+.008,(-1.490+rear)*.5),(.042,.015,rear+1.490),.007)
        for z in samples(-1.490,rear,.096):
            m.box(p["graphite"],(x,FLOOR+.016,z),(.024,.004,.033))
    for x in (-.590,.590):
        rounded_box(m,p["graphite"],(x,FLOOR+.014,-3.177),(.645,.020,.823),.010)
        for z in samples(-3.515,-2.840,.044):
            m.box(p["fastener"],(x,FLOOR+.027,z),(.526,.006,.009))


def _stretcher(m,p):
    x,y,z = -.799,1.277,.170
    bed = m.part("Stretcher",(x,y,z))
    for side in (-1,1):
        u = x+side*.263
        frame = [(u,y-.063,z-.947),(u,y+.027,z-.867),(u,y+.059,z-.719),(u,y+.074,z+.807),(u,y+.092,z+.913)]
        tube(bed,p["steel"],frame,.024,12)
        tube(bed,p["alloy"],[(u,y+.116,z-.739),(u,y+.197,z-.641),(u,y+.203,z+.381),(u,y+.092,z+.548)],.018,11)
        for back in (-1,1):
            ground = (u+side*.020,FLOOR+.030,z+back*.565)
            contact = (u,y-.081,z+back*.308)
            tube(bed,p["alloy"],[contact,ground],.023,12)
            rounded_box(bed,p["graphite"],ground,(.079,.054,.107),.019)
    for rear in (-.825,.868):
        tube(bed,p["seat_base"],[(x-.269,y+.022,z+rear),(x+.269,y+.022,z+rear)],.023,11)
    rounded_box(bed,p["graphite"],(x,y,z),(.504,.079,1.661),.038)
    rounded_box(bed,p["stretcher"],(x,y+.070,z),(.482,.104,1.666),.050)
    rounded_box(bed,p["headliner"],(x,y+.127,z+.596),(.388,.078,.304),.036)
    for dz in (-.576,-.202,.277):
        tape = [(x-.272,y+.044,z+dz),(x-.208,y+.121,z+dz),(x+.202,y+.122,z+dz),(x+.272,y+.038,z+dz)]
        for a,b in zip(tape,tape[1:]):
            m.beam(p["graphite"],a,b,.043,.012)
        rounded_box(bed,p["safety"],(x+.073,y+.136,z+dz),(.068,.023,.060),.009)


def _back_wall(m,p):
    z = 2.371
    top = AIRFRAME(z)[3]
    levels = (1.038,1.20,1.50,1.82,2.18,2.43,2.63,2.81,top-.053,top-.019,top-.009)
    side = [(_hull_xyz(z,_q_at(z,y),1)[0]-.028,y) for y in levels]
    outline = side + [(-x,y) for x,y in reversed(side)]
    m.profile(p["headliner"],outline,z,z+.045)
    rounded_box(m,p["liner"],(0,1.552,z-.059),(2.15,.858,.139),.067)
    rounded_box(m,p["trim"],(0,2.547,z-.064),(1.521,.216,.119),.035)
    for x in (-.145,.145):
        rounded_box(m,p["case"],(x,2.525,z-.142),(.246,.149,.124),.028)
        tube(m,p["alloy"],[(x-.079,2.518,z-.214),(x+.078,2.518,z-.214)],.009,8)


def _rescue_kit(m,p):
    for z in (.212,.359):
        y = 1.583
        origin = (-1.220,y,z)
        wall = _at_height(z,y+.140,-1,-.114)[0]
        rounded_box(m,p["alloy"],(wall[0]+.020,y+.149,z),(.068,.285,.100),.018)
        tube(m,p["fastener"],[(wall[0]+.033,y+.080,z),(-1.265,y+.088,z),
                               (-1.251,y+.174,z),(wall[0]+.033,y+.186,z)],.014,8)
        _revolve(m,p["case"],origin,(0,1,0),((-.014,0),(-.014,.052),(.008,.061),(.260,.061),(.286,.052),(.313,.030)),24)
        _revolve(m,p["steel"],origin,(0,1,0),((.302,.031),(.337,.031),(.349,.022),(.349,0)),20)
        _revolve(m,p["harness"],origin,(0,1,0),((.090,.061),(.092,.065),(.129,.065),(.132,.061)),22)
        tube(m,p["black"],[(origin[0],y+.332,z),(origin[0]+.064,y+.391,z+.019),(wall[0],y+.393,z+.048)],.008,8)
    cabinet = (-1.252,1.768,1.031)
    rounded_box(m,p["headliner"],cabinet,(.270,.349,.668),.039)
    rounded_box(m,p["case"],add(cabinet,(.138,.018,0)),(.047,.256,.632),.019)
    for z in (.792,1.253):
        tube(m,p["steel"],[(cabinet[0]+.152,1.699,z-.023),(cabinet[0]+.175,1.701,z-.015),
                             (cabinet[0]+.175,1.777,z+.011),(cabinet[0]+.152,1.780,z+.020)],.010,8)
    _text(m,"FIRST AID","#eff1df",.311,.071,
          lambda u,v:((cabinet[0]+.166,1.822+v,cabinet[2]-u),(1,0,0)))

    rounded_box(m,p["safety"],(-.856,1.142,1.923),(.452,.209,.536),.046)
    for z in (1.749,2.096):
        rounded_box(m,p["graphite"],(-.858,1.244,z),(.395,.013,.043),.006)
        rounded_box(m,p["steel"],(-.678,1.179,z),(.077,.058,.035),.010)
    lay = (.864,1.295,2.015)
    rounded_box(m,p["case"],lay,(.409,.502,.394),.055)
    for z in (1.885,2.143):
        tube(m,p["harness"],[(.684,1.144,z),(.668,1.418,z),(.737,1.535,z),(.950,1.529,z)],.013,8)
    _text(m,"SAR 07","#e8e7d4",.221,.067,lambda u,v:((.878-u,1.389+v,1.807),(0,0,-1)))


def _cabin_trims(m,p):
    for a,b in ((-1.719,-.451),(-.402,.766),(.820,2.315)):
        us = samples(0,1,.090/(b-a))
        panel = _section(a,b,.505,.745,-1)
        _grid(m,p["trim"],lambda u,v: panel(u,v,-.081),us,(0,.24,.50,.75,1),True)
        trim = _section(a+.015,b-.015,.528,.699,-1)
        _grid(m,p["liner"],lambda u,v: trim(u,v,-.089),us,(0,.25,.5,.75,1),True)
    for q, key, width in ((.505,"track",.013),(.734,"graphite",.019)):
        tube(m,p[key],[_at(z,q,-1,-.090)[0] for z in samples(-1.704,2.303,.086)],width,10)
    for z in (-1.495,-.411,.804,2.242):
        tube(m,p["liner"],[_at(z,q,-1,-.085)[0] for q in samples(.311,.687,.042)],.014,8)
    # Stowage straps follow the rear lining, with their anchors drilled into it.
    for x in (-.681,.697):
        for y in (1.277,1.876):
            rounded_box(m,p["fastener"],(x,y,2.289),(.086,.053,.041),.011)
        tube(m,p["harness"],[(x,1.279,2.264),(x-.039,1.567,2.220),(x-.003,1.870,2.264)],.013,8)


def _rescue_cabin(m,p):
    _floor(m,p)
    _back_wall(m,p)
    _cabin_trims(m,p)
    for hand in (-1,1):
        _seat(m,p,hand*.624,1.653,rise=MAIN_WELL_CEILING-FLOOR)
    _seat(m,p,-.961,-1.280,-90)
    _stretcher(m,p)
    _rescue_kit(m,p)
    for side in (-1,1):
        rounded_box(m,p["liner"],(side*.910,2.071,-1.795),(.617,1.429,.084),.038)
        tube(m,p["trim"],[(side*.590,1.054,-1.802),(side*.603,2.537,-1.802),(side*.663,2.705,-1.802)],.022,10)
        for z in (-1.068,.060,1.267):
            spot = _at(z,.126,side,-.068)[0]
            rounded_box(m,p["headliner"],add(spot,(0,-.013,0)),(.281,.059,.374),.026)
            for i in range(4):
                m.box(p["trim"],add(spot,(0,-.045,(i-1.5)*.045)),(.156,.005,.009))
        rounded_box(m,p["cab_lamp"],(side*.395,2.928,.070),(.062,.025,2.861),.011)
    for z in (-1.702,-.656,.443,1.439):
        m.cyl(p["fastener"],(.842,2.769,z),.045,.111,14)
    tube(m,p["steel"],[(.842,2.711,z) for z in (-1.716,-1.407,.730,1.458)],.021,11)
    tube(m,p["safety"],[(-1.192,2.621,z) for z in (-.895,-.740,.021,.292)],.019,9)


def build(m):
    p = _materials(m)
    _airframe(m,p)
    _exterior_marks(m,p)
    _door(m,p)
    for hand in (-1,1):
        _engine(m,p,hand)
    _main_rotor(m,p)
    _tail(m,p)
    _gear(m,p)
    _access_steps(m,p)
    _hoist(m,p)
    _search_light(m,p)
    _rescue_cabin(m,p)
    _cockpit(m,p)
