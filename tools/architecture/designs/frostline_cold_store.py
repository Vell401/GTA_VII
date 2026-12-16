"""Frostline, a panel-clad cold store on the Luma Bay waterfront."""

from itertools import pairwise
from math import ceil, cos, dist, hypot, radians, sin, tau
from random import Random

from architecture.geometry import cross, normalized, polygon, subtract


TITLE = "Холодильный склад Frostline"
CATEGORY = "Промзона"

LEFT, RIGHT = -14.65, 12.35
FRONT, BACK = -5.65, 11.67
GROUND, SILL, ROOF, PARAPET = .032, 1.176, 7.65, 7.98
QUAY, REAR = (0, FRONT, 1, 0), (0, BACK, -1, 0)
SERVICE, WEST = (RIGHT, 0, 0, 1), (LEFT, 0, 0, -1)
DOCKS = (5.80, -1.75, -9.30)
DOCK_LIGHT_Y = 5.76
DOOR_U = -3.32
LANDING_FRONT, LANDING_BACK = -4.30, -2.16
STAIR_LEFT, STAIR_RIGHT = 12.47, 14.27
STEP_COUNT, GOING, BEVEL = 8, .33, .075
STAIR_TOE = LANDING_FRONT - STEP_COUNT * GOING


def _spot(name, at, yaw, intensity, reach):
    half_yaw, half_pitch = radians(yaw) / 2, radians(-64) / 2
    rotation = (cos(half_yaw) * sin(half_pitch), sin(half_yaw) * cos(half_pitch),
                -sin(half_yaw) * sin(half_pitch), cos(half_yaw) * cos(half_pitch))
    return ({"name": name, "translation": at, "rotation": rotation},
            {"type": "spot", "color": (1, .81, .59), "intensity": intensity, "range": reach,
             "spot": {"innerConeAngle": .37, "outerConeAngle": .81}})


LIGHTS = [_spot(f"Frostline dock {i + 1}", (x, DOCK_LIGHT_Y - .09, FRONT - .62), 0, 4.1, 11)
          for i, x in enumerate(DOCKS)]
LIGHTS.extend((
    _spot("Frostline staff landing", (RIGHT + .62, 3.78, DOOR_U), -90, 2.4, 6),
    _spot("Frostline rear door", (5.72, 2.95, BACK + .62), 180, 2.2, 6),
))


def _materials(m):
    finishes = {
        "ice": ("Ivory polyester sandwich panel", "#e2dfd4", .67, .08, "plaster"),
        "salt": ("Salt faded sandwich panel", "#d8d8cf", .72, .07, "plaster"),
        "warm": ("Replacement cream panel", "#e5e0d1", .65, .09, "plaster"),
        "old": ("Old grey white panel", "#d1d0c6", .72, .08, "plaster"),
        "joint": ("Panel joint sealant", "#a4a69e", .89, .04, None),
        "blue": ("Frostline glacier blue enamel", "#779eb4", .58, .12, None),
        "blue_old": ("Faded blue fascia panel", "#6e93a8", .64, .11, None),
        "blue_new": ("Replacement blue flashing", "#7ca4ba", .51, .16, None),
        "cement": ("Salt stained concrete plinth", "#a39d92", .91, 0, "concrete"),
        "slab": ("Broomed truck apron", "#aaa69e", .91, 0, "concrete"),
        "walk": ("Pale concrete service walk", "#b3b0a7", .89, 0, "concrete"),
        "asphalt": ("Apron cold joints", "#6c685e", .94, 0, None),
        "membrane": ("Grey mineral roof membrane", "#787e7a", .93, 0, None),
        "lap": ("Lapped membrane seams", "#88908a", .85, 0, None),
        "zinc": ("Spangled marine galvanising", "#abb2ad", .50, .40, None),
        "duct": ("Mottled zinc casing", "#858e8b", .63, .34, None),
        "steel": ("Blue grey structural channels", "#5c6970", .57, .43, None),
        "dark": ("Dark enamel hardware", "#3a4447", .67, .23, None),
        "seal": ("Black neoprene dock cushions", "#333638", .94, .03, None),
        "welt": ("Worn fabric welt", "#4e5050", .88, .04, None),
        "tire": ("Laminated rubber bumpers", "#242829", .95, 0, None),
        "shutter": ("Ivory shutter enamel", "#cbc8bc", .50, .18, None),
        "shutter_high": ("Shutter rolled edges", "#d9d4c6", .45, .21, None),
        "shutter_low": ("Shutter interlock shadows", "#989b91", .67, .11, None),
        "glass": ("Smoke tinted dock windows", "#39525c", .19, .23, None),
        "glass_edge": ("Pale reflection on dock glazing", "#647c83", .24, .20, None),
        "door": ("Staff door grey enamel", "#849496", .51, .19, None),
        "yellow": ("Safety yellow enamel", "#efb62e", .52, .11, None),
        "line": ("Worn yellow apron paint", "#d4a84e", .84, 0, None),
        "line_faded": ("Old faded apron paint", "#be9c59", .89, 0, None),
        "oxide": ("Oxide on steel fasteners", "#98684c", .89, .08, None),
        "fan": ("Fan impeller cast alloy", "#7c8984", .47, .47, None),
        "face": ("Condenser cabinet chalk grey", "#c5c6b8", .68, .18, None),
        "coil": ("Oxidised condenser fins", "#536469", .71, .31, None),
    }
    p = {key: m.mat(name, color, roughness, metallic, finish=tile)
         for key, (name, color, roughness, metallic, tile) in finishes.items()}
    p["runoff"] = m.mat("Faded salt and dust trails", "#796f59", .94, alpha=.19)
    p["iron_stain"] = m.mat("Oxide leaching from fasteners", "#986343", .92, alpha=.33)
    p["lamp"] = m.mat("Warm dock luminaire", "#ffe2ac", .28, emission=.74)
    p["signal_red"] = m.mat("Dock stop lens", "#b94b38", .37, emission=.28)
    p["signal_green"] = m.mat("Dock ready lens", "#71ae74", .36, emission=.31)
    return p


def _block(m, mat, x0, x1, y0, y1, z0, z1):
    m.box(mat, ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0))


def _point(face, u, y, d=0):
    x, z, tx, tz = face
    return x + tx * u + tz * d, y, z + tz * u - tx * d


def _panel(m, mat, f, a, b, low, high, inner, outer):
    m.box(mat, _point(f, (a + b) / 2, (low + high) / 2, (inner + outer) / 2),
          (b - a, high - low, outer - inner), 90 if f[3] else 0)


def _sheet(m, mat, f, a, b, low, high, d):
    m.quad(mat, _point(f, a, low, d), _point(f, a, high, d),
           _point(f, b, high, d), _point(f, b, low, d))


def _section(m, mat, outline, x0, x1):
    """Close a section in Z,Y between two X stations."""
    ring, cap = polygon(outline)
    left, right = ([(x, y, z) for z, y in ring] for x in (x0, x1))
    for a, b, c in cap:
        m.tri(mat, left[a], left[b], left[c])
        m.tri(mat, right[c], right[b], right[a])
    for i in range(len(ring)):
        m.quad(mat, right[i - 1], right[i], left[i], left[i - 1])


def _tube(m, mat, route, radius, reference, sides=14):
    rings, normals = [], []
    for i, at in enumerate(route):
        axis = normalized(subtract(route[min(i + 1, len(route) - 1)], route[max(i - 1, 0)]))
        u = normalized(cross(reference, axis))
        v = cross(axis, u)
        directions = [tuple(a * cos(j * tau / sides) + b * sin(j * tau / sides)
                            for a, b in zip(u, v)) for j in range(sides)]
        rings.append([tuple(a + b * radius for a, b in zip(at, normal)) for normal in directions])
        normals.append(directions)
    for i, (low, high) in enumerate(pairwise(rings)):
        for j in range(sides):
            k = j - 1
            m._face(mat, (low[k], low[j], high[j], high[k]),
                    normals=(normals[i][k], normals[i][j], normals[i + 1][j], normals[i + 1][k]))
    for j in range(sides):
        m.tri(mat, route[0], rings[0][j], rings[0][j - 1])
        m.tri(mat, route[-1], rings[-1][j - 1], rings[-1][j])


def _stripe(m, mat, start, end, width, y):
    """Flush markings stay under the static importer's face area cutoff."""
    ax, az = start
    bx, bz = end
    length = hypot(bx - ax, bz - az)
    n = ceil(length / .50)
    x_step, z_step = (bx - ax) / n, (bz - az) / n
    ox, oz = (bz - az) * width / (2 * length), (ax - bx) * width / (2 * length)
    for i in range(n):
        x, z = ax + x_step * i, az + z_step * i
        m.quad(mat, (x - ox, y, z - oz), (x + x_step - ox, y, z + z_step - oz),
               (x + x_step + ox, y, z + z_step + oz), (x + ox, y, z + oz))


def _drip(m, p, f, u, y, length, width, rng, rust=False):
    drift = rng.uniform(-.13, .13)
    for mat, w, d in ((p["runoff"], width, .041),
                      (p["iron_stain" if rust else "runoff"], width * .38, .043)):
        row = [(u + drift * t + rng.uniform(-.012, .012), y - t * length, w * taper)
               for t, taper in ((0, .56), (.16, 1), (.43, .73), (.71, .42), (1, .035))]
        for (a, ya, wa), (b, yb, wb) in pairwise(row):
            m.quad(mat, _point(f, b - wb, yb, d), _point(f, a - wa, ya, d),
                   _point(f, a + wa, ya, d), _point(f, b + wb, yb, d))


def _wall_bands(start, end, low, high, openings):
    cursor = start
    for a, b, sill, head in sorted(openings):
        if sill >= high or head <= low:
            continue
        if a > cursor:
            yield cursor, a, low, high
        if low < sill:
            yield a, b, low, sill
        if head < high:
            yield a, b, head, high
        cursor = b
    if cursor < end:
        yield cursor, end, low, high


def _wall(m, p, f, start, end, openings, rng):
    n = round((end - start) / 1.35)
    seams = [start + (end - start) * i / n for i in range(1, n)]
    pale = (p["ice"], p["ice"], p["ice"], p["salt"], p["warm"], p["old"])
    blue = (p["blue"], p["blue"], p["blue"], p["blue_old"], p["blue_new"])
    for a, b, low, high in _wall_bands(start, end, GROUND, .89, openings):
        _panel(m, p["cement"], f, a, b, low, high, -.31, .038)
    for bottom, top, finishes in ((.89, 3.70, pale), (3.70, 6.28, pale),
                                  (6.28, 7.17, blue), (7.17, PARAPET, pale)):
        for a, b, low, high in _wall_bands(start, end, bottom, top, openings):
            _panel(m, p["joint"], f, a, b, low, high, -.29, .001)
            cuts = [a, *(u for u in seams if a + .055 < u < b - .055), b]
            for u, v in pairwise(cuts):
                _panel(m, rng.choice(finishes), f, u + .011, v - .011, low + .008, high - .009, -.012, .036)
                pin = u + min(.058, (v - u) / 3)
                _sheet(m, p["duct"], f, pin - .014, pin + .014, high - .065, high - .037, .039)
                if rng.random() < .61:
                    length = min(high - low - .048, rng.uniform(.26, 1.72))
                    _drip(m, p, f, pin + .023, high - .055, length, rng.uniform(.022, .078), rng,
                          rust=rng.random() < .54)
    for _ in range(round((end - start) / .56)):
        u = rng.uniform(start + .13, end - .13)
        _drip(m, p, f, u, rng.uniform(.30, .84), rng.uniform(.16, .29), rng.uniform(.034, .13), rng)


def _luminaire(m, p, f, u, y):
    _panel(m, p["steel"], f, u - .155, u + .155, y - .18, y + .14, .025, .095)
    m.beam(p["dark"], _point(f, u, y + .02, .089), _point(f, u, y + .14, .465), .078)
    _panel(m, p["dark"], f, u - .238, u + .238, y - .035, y + .113, .38, .744)
    _panel(m, p["duct"], f, u - .216, u + .216, y + .099, y + .148, .398, .711)
    _panel(m, p["lamp"], f, u - .191, u + .191, y - .067, y - .028, .424, .711)
    _panel(m, p["zinc"], f, u + .141, u + .169, y + .10, y + .332, .04, .074)


def _louvre(m, p, f, a, b, low, high, d=0):
    _panel(m, p["dark"], f, a, b, low, high, d - .126, d + .025)
    for u in (a, b):
        _panel(m, p["duct"], f, u - .041, u + .041, low - .034, high + .034, d - .035, d + .151)
    _panel(m, p["zinc"], f, a - .075, b + .075, high - .021, high + .052, d - .034, d + .195)
    _panel(m, p["zinc"], f, a - .052, b + .052, low - .055, low + .007, d - .026, d + .166)
    count = round((high - low) / .128)
    for i in range(count):
        y = low + .042 + (high - low - .112) * i / (count - 1)
        m.quad(p["zinc"], _point(f, a + .048, y, d + .122), _point(f, a + .048, y + .072, d + .033),
               _point(f, b - .048, y + .072, d + .033), _point(f, b - .048, y, d + .122))
        _sheet(m, p["duct"], f, a + .048, b - .048, y - .018, y, d + .122)


def _downspout(m, p, f, u):
    points = ((_point(f, u, y, d)) for y, d in ((7.89, .095), (7.80, .16), (7.63, .22), (7.50, .229),
              (.42, .229), (.33, .241), (.24, .285), (.17, .36), (.15, .462)))
    across = (f[2], 0, f[3])
    _tube(m, p["duct"], tuple(points), .067, across, 12)
    _panel(m, p["steel"], f, u - .119, u + .119, 7.78, 7.90, .019, .125)
    for y in (.70, 2.32, 4.53, 6.21, 7.36):
        _panel(m, p["dark"], f, u - .095, u + .095, y - .023, y + .026, .035, .215)
        _tube(m, p["zinc"], (_point(f, u, y - .021, .229), _point(f, u, y + .021, .229)),
              .079, across, 12)


def _bollard(m, p, x, z):
    m.cyl(p["cement"], (x, GROUND + .033, z), .169, .066, 16, top_radius=.146)
    m.cyl(p["steel"], (x, .103, z), .133, .036, 16)
    m.cyl(p["yellow"], (x, .666, z), .097, 1.112, 16)
    m.cyl(p["yellow"], (x, 1.245, z), .097, .046, 16, top_radius=.069)
    m.cyl(p["oxide"], (x, .146, z), .099, .052, 16, top_radius=.100)
    for angle in (.25, 2.73, 4.88):
        my, other = angle + .51, angle + .26
        a = (x + .099 * cos(angle), .34, z + .099 * sin(angle))
        b = (x + .100 * cos(other), .42, z + .100 * sin(other))
        c = (x + .099 * cos(my), .37, z + .099 * sin(my))
        m.tri(p["dark"], a, b, c)


def _window_stadium(m, mat, x, y, width, height, d):
    r = height / 2
    straight = width / 2 - r
    outline = []
    for side, start in ((1, -tau / 4), (-1, tau / 4)):
        for i in range(7):
            angle = start + i * tau / 12
            outline.append((x + side * straight + r * cos(angle), y + r * sin(angle)))
    ring, cap = polygon(outline)
    for a, b, c in cap:
        m.tri(mat, *(_point(QUAY, *ring[i], d) for i in (c, b, a)))


def _shutter(m, p, x):
    a, b = x - 1.86, x + 1.86
    _panel(m, p["shutter_low"], QUAY, a, b, SILL, 4.91, -.40, -.331)
    for low, high in ((SILL + .07, 2.70), (3.083, 4.91)):
        count = round((high - low) / .157)
        for i in range(count):
            y0 = low + (high - low) * i / count
            y1 = low + (high - low) * (i + 1) / count
            _sheet(m, p["shutter"], QUAY, a, b, y0 + .013, y1 - .027, -.304)
            m.quad(p["shutter_high"], _point(QUAY, a, y1 - .027, -.304), _point(QUAY, a, y1 - .005, -.321),
                   _point(QUAY, b, y1 - .005, -.321), _point(QUAY, b, y1 - .027, -.304))
    _panel(m, p["shutter"], QUAY, a, b, 2.702, 3.080, -.347, -.303)
    _panel(m, p["steel"], QUAY, a + .04, b - .04, SILL + .014, SILL + .085, -.352, -.267)
    for u in (x - .60, x + .60):
        _window_stadium(m, p["tire"], u, 2.89, .904, .272, -.290)
        _window_stadium(m, p["glass"], u, 2.89, .817, .192, -.283)
        _sheet(m, p["glass_edge"], QUAY, u - .320, u + .306, 2.936, 2.958, -.281)
    for u in (a, b):
        _panel(m, p["steel"], QUAY, u - .062, u + .062, SILL, 4.96, -.31, .035)
        _panel(m, p["duct"], QUAY, u - .027, u + .027, SILL + .06, 4.81, .033, .079)
        for y in (1.42, 2.18, 3.64, 4.52):
            _sheet(m, p["zinc"], QUAY, u - .014, u + .014, y - .015, y + .015, .081)


def _dock(m, p, x, i):
    _shutter(m, p, x)
    _panel(m, p["cement"], QUAY, x - 2.43, x + 2.43, GROUND, SILL, -.095, .328)
    _panel(m, p["dark"], QUAY, x - 1.34, x + 1.34, .87, 1.136, .323, .36)
    _panel(m, p["steel"], QUAY, x - 1.39, x + 1.39, 1.122, SILL + .006, -.295, .409)
    _panel(m, p["duct"], QUAY, x - 1.29, x + 1.29, 1.134, 1.174, .396, .48)
    for side in (-1, 1):
        u = x + side * 1.84
        _panel(m, p["steel"], QUAY, u - .260, u + .260, .29, 1.08, .295, .376)
        _panel(m, p["tire"], QUAY, u - .208, u + .208, .32, 1.044, .370, .575)
        for offset in (-.127, -.044, .044, .127):
            _panel(m, p["seal"], QUAY, u + offset - .024, u + offset + .024, .334, 1.03, .57, .587)
        for y in (.39, .972):
            for dx in (-.147, .147):
                _sheet(m, p["duct"], QUAY, u + dx - .018, u + dx + .018, y - .018, y + .018, .593)

        jamb = ((1.81, .029), (2.43, .031), (2.52, .48), (2.44, .734),
                (2.30, .807), (1.94, .778), (1.78, .638))
        m.prism(p["seal"], [(x + side * u, FRONT - depth) for u, depth in jamb], 1.224, 5.06)
        u = x + side * 2.295
        _panel(m, p["welt"], QUAY, u - .015, u + .015, 1.28, 4.95, .795, .814)
        u = x + side * 1.98
        _sheet(m, p["welt"], QUAY, u - .013, u + .013, 1.30, 4.77, .789)
        for y in (1.45, 2.22, 3.94, 4.70):
            _sheet(m, p["dark"], QUAY, u - .057, u + .064, y, y + .016, .791)
        _bollard(m, p, x + side * 2.70, FRONT - .89)

    _section(m, p["seal"], [(FRONT - d, y) for d, y in
                            ((.018, 4.835), (.696, 4.835), (.842, 4.962), (.842, 5.214),
                             (.702, 5.35), (.018, 5.35))], x - 2.53, x + 2.53)
    _panel(m, p["welt"], QUAY, x - 2.37, x + 2.37, 5.189, 5.212, .837, .848)
    for u in (x - 1.58, x - .78, x + .81, x + 1.62):
        _sheet(m, p["welt"], QUAY, u - .018, u + .018, 4.983, 5.187, .849)
    _panel(m, p["steel"], QUAY, x - .264, x + .264, 4.963, 5.249, .835, .865)
    m.sign(f"{i + 1:02d}", _point(QUAY, x, 5.104, .872), .37, .249, color="#f0dec1")
    _luminaire(m, p, QUAY, x, DOCK_LIGHT_Y)

    u = x + 2.78
    _panel(m, p["dark"], QUAY, u - .103, u + .103, 2.26, 2.73, .026, .193)
    for y, color in ((2.39, "signal_green"), (2.595, "signal_red")):
        _panel(m, p[color], QUAY, u - .061, u + .061, y - .057, y + .057, .190, .213)
        m.beam(p["steel"], _point(QUAY, u - .081, y + .075, .217),
               _point(QUAY, u + .081, y + .075, .217), .037)
    _panel(m, p["duct"], QUAY, u - .018, u + .018, 1.60, 2.27, .036, .10)


def _apron(m, p):
    _block(m, p["slab"], -15.84, 15.84, 0, GROUND, -12.44, -5.60)
    _block(m, p["walk"], -15.84, 15.84, 0, GROUND, -5.60, 12.44)
    for z in (-11.99, -8.97, -5.601):
        _stripe(m, p["asphalt"], (-15.82, z), (15.82, z), .018, GROUND + .0013)
    for x in (-14.61, -12.09, -6.31, -.32, 5.73, 11.68, 14.19):
        _stripe(m, p["asphalt"], (x, -12.41), (x, -5.63), .018, GROUND + .0014)
    for x in (-15.30, 15.29):
        for z in (-1.88, 2.11, 6.26, 10.36):
            _stripe(m, p["asphalt"], (x - .47, z), (x + .47, z), .021, GROUND + .0013)
    for x in DOCKS:
        for side in (-1, 1):
            u = x + side * 2.50
            _stripe(m, p["line"], (u, -12.24), (u, -7.15), .111, GROUND + .0021)
            _stripe(m, p["line"], (u, -7.15), (u - side * .53, -7.15), .109, GROUND + .0022)
            for shift, z in ((.034, -11.28), (-.027, -8.35)):
                _stripe(m, p["line_faded"], (u + shift, z), (u + shift, z + .31), .037, GROUND + .0024)
        for z in (-11.55, -10.36, -9.17):
            _stripe(m, p["line_faded"], (x, z), (x, z + .58), .084, GROUND + .0021)
    for x in (12.50, 14.22):
        for z in (-11.54, -10.29, -9.04, -7.79):
            _stripe(m, p["line_faded"], (x, z), (x, z + .70), .081, GROUND + .0021)
    for x in (12.56, 12.91, 13.26, 13.61, 13.96):
        _stripe(m, p["line_faded"], (x, -7.40), (x + .24, -6.99), .095, GROUND + .0022)


def _rail(m, p, a, b, divisions, start=True):
    for h, thickness in ((.53, .043), (1.04, .057)):
        m.beam(p["yellow"], (a[0], a[1] + h, a[2]), (b[0], b[1] + h, b[2]), thickness)
    for i in range(0 if start else 1, divisions + 1):
        x, y, z = (u + (v - u) * i / divisions for u, v in zip(a, b))
        m.box(p["yellow"], (x, y + .52, z), (.056, 1.076, .056))
        m.box(p["steel"], (x, y + .016, z), (.115, .034, .115))


def _staff_stair(m, p):
    rise = (SILL - GROUND) / STEP_COUNT
    outline = [(STAIR_TOE, GROUND)]
    for i in range(STEP_COUNT):
        z, y = STAIR_TOE + i * GOING, GROUND + (i + 1) * rise
        outline.extend(((z, y - BEVEL), (z + BEVEL, y), (z + GOING, y)))
        _stripe(m, p["line"], (STAIR_LEFT + .10, z + BEVEL + .028),
                (STAIR_RIGHT - .10, z + BEVEL + .028), .047, y + .0016)
    outline.extend(((LANDING_FRONT, SILL - .175), (STAIR_TOE + .17, GROUND)))
    _section(m, p["cement"], outline, STAIR_LEFT, STAIR_RIGHT)
    for x in (STAIR_LEFT + .071, STAIR_RIGHT - .072):
        m.beam(p["steel"], (x, .107, STAIR_TOE + .16), (x, SILL - .117, LANDING_FRONT + .01), .104, .139)
        _rail(m, p, (x, GROUND, STAIR_TOE + .045), (x, SILL, LANDING_FRONT), 2)
    _block(m, p["cement"], RIGHT - .025, STAIR_RIGHT, SILL - .16, SILL, LANDING_FRONT, LANDING_BACK)
    _block(m, p["steel"], RIGHT, STAIR_RIGHT + .014, SILL - .184, SILL - .093, LANDING_BACK - .12, LANDING_BACK)
    _block(m, p["steel"], STAIR_RIGHT - .15, STAIR_RIGHT - .006, SILL - .184, SILL - .094,
           LANDING_FRONT, LANDING_BACK)
    for z in (LANDING_FRONT + .21, LANDING_BACK - .17):
        m.box(p["steel"], (STAIR_RIGHT - .14, (GROUND + SILL - .16) / 2, z),
              (.117, SILL - .16 - GROUND, .117))
        m.box(p["cement"], (STAIR_RIGHT - .14, GROUND + .046, z), (.258, .092, .244))
    outer = STAIR_RIGHT - .072
    _rail(m, p, (outer, SILL, LANDING_FRONT), (outer, SILL, LANDING_BACK - .07), 1, start=False)
    _rail(m, p, (outer, SILL, LANDING_BACK - .07), (RIGHT + .075, SILL, LANDING_BACK - .07), 1, start=False)


def _door(m, p, f, u, sill, head, yaw, label):
    a, b = u - .61, u + .61
    _panel(m, p["steel"], f, a - .055, b + .055, sill, head + .065, -.245, .065)
    _panel(m, p["door"], f, a + .048, b - .047, sill + .025, head - .058, .047, .093)
    _panel(m, p["zinc"], f, a + .085, b - .085, sill + .068, sill + .283, .091, .105)
    _panel(m, p["dark"], f, u - .215, u + .218, head - .73, head - .361, .089, .132)
    _panel(m, p["glass"], f, u - .169, u + .168, head - .689, head - .416, .124, .143)
    _sheet(m, p["glass_edge"], f, u - .148, u + .151, head - .459, head - .438, .145)
    _panel(m, p["zinc"], f, a + .105, a + .301, sill + .992, sill + 1.064, .088, .157)
    for y in (sill + .27, head - .30):
        _panel(m, p["steel"], f, b - .086, b + .021, y - .067, y + .067, .055, .146)
    _panel(m, p["steel"], f, a - .106, b + .106, sill - .025, sill + .009, -.27, .201)
    _panel(m, p["duct"], f, a - .16, b + .16, head + .039, head + .112, -.028, .356)
    _panel(m, p["blue_old"], f, u - .385, u + .385, head + .126, head + .290, .029, .056)
    m.sign(label, _point(f, u, head + .207, .059), .68, .148, yaw)
    _panel(m, p["dark"], f, a - .281, a - .157, sill + 1.024, sill + 1.262, .028, .131)
    _sheet(m, p["signal_green"], f, a - .247, a - .191, sill + 1.209, sill + 1.237, .134)


def _perimeter(m, p):
    for f, u, y, d in ((QUAY, 11.59, 2.13, .179), (REAR, -9.32, 2.26, .197), (SERVICE, 5.86, 2.10, .213)):
        _panel(m, p["steel"], f, u - .396, u + .396, y - .497, y + .497, .023, d)
        _panel(m, p["duct"], f, u - .355, u + .354, y - .448, y + .453, d - .045, d + .030)
        _panel(m, p["zinc"], f, u - .414, u + .414, y + .430, y + .516, .019, d + .060)
        _sheet(m, p["yellow"], f, u - .138, u + .080, y + .06, y + .251, d + .033)
        _panel(m, p["dark"], f, u + .244, u + .317, y - .083, y + .071, d + .025, d + .068)
        for i in range(3):
            a = u - .20 + i * .193
            m.beam(p["duct"], _point(f, a, .79, d - .03), _point(f, a, y - .493, d - .03), .044)
        _panel(m, p["steel"], f, u - .292, u + .300, .536, .801, .019, d + .011)

    # The rear electrical cabinet sits between the expansion seam and the maintenance entry.
    _panel(m, p["cement"], REAR, 6.46, 11.28, GROUND, .184, -.01, .748)
    _panel(m, p["steel"], REAR, 6.56, 11.17, .183, 2.79, -.016, .512)
    _panel(m, p["duct"], REAR, 6.45, 11.26, 2.75, 2.864, -.019, .620)
    for u in (7.36, 8.87, 10.37):
        _panel(m, p["door"], REAR, u - .723, u + .723, .267, 2.73, .489, .539)
        _louvre(m, p, REAR, u - .568, u + .568, .419, 1.05, .505)
        _panel(m, p["dark"], REAR, u - .568, u - .476, 1.47, 1.65, .532, .581)
    m.sign("REEFER PANEL", _point(REAR, 8.87, 2.42, .545), 1.27, .181, 180, color="#f0e2c6")

    # Insulated suction lines have visible return elbows and saddles on the west wall.
    for i, u in enumerate((-2.81, -3.49)):
        r = (.122, .172)[i]
        d = (.477, .561)[i]
        points = [_point(WEST, u, y, depth) for y, depth in
                  ((.64, -.074), (.64, d - .280), (.662, d - .173), (.722, d - .082), (.813, d - .021), (.92, d),
                   (8.02, d), (8.18, d - .041), (8.30, d - .149), (8.34, d - .30), (8.34, -1.02),
                   (8.28, -1.19), (8.14, -1.30), (ROOF + .137, -1.32))]
        _tube(m, p["zinc"], points, r, (0, 0, 1), 18)
        m.box(p["duct"], _point(WEST, u, ROOF + .095, -1.32), (.49, .190, .491))
        for y in (1.13, 2.77, 4.12, 5.51, 7.31):
            _tube(m, p["duct"], (_point(WEST, u, y - .045, d), _point(WEST, u, y + .045, d)),
                  r + .018, (0, 0, 1), 14)
            _panel(m, p["steel"], WEST, u - .231, u + .232, y - .057, y + .057, .018, d - r / 2)
    _panel(m, p["cement"], WEST, -4.19, -2.05, GROUND, .175, .025, .831)
    for u in (-4.04, -2.22):
        x, _, z = _point(WEST, u, 0, 1.006)
        _bollard(m, p, x, z)


def _ladder(m, p):
    u = -1.08
    for offset in (-.286, .286):
        z = u + offset
        route = [(RIGHT + d, y, z) for d, y in
                 ((.31, .48), (.31, 8.79), (.27, 8.96), (.16, 9.02), (-.36, 9.02), (-.49, 8.91), (-.51, 8.78))]
        _tube(m, p["zinc"], route, .043, (0, 0, 1), 12)
        for y in (1.22, 3.03, 4.73, 6.51, 7.76):
            _panel(m, p["steel"], SERVICE, z - .096, z + .096, y - .078, y + .078, .019, .081)
            m.beam(p["steel"], (RIGHT + .063, y, z), (RIGHT + .302, y, z), .064)
    for i in range(27):
        y = .653 + i * .282
        _tube(m, p["duct"], ((RIGHT + .31, y, u - .282), (RIGHT + .31, y, u + .282)), .023, (1, 0, 0), 9)
    for y in (2.47, 3.65, 4.85, 6.03, 7.25, 8.16):
        route = [(RIGHT + .32 + .394 * sin(i * tau / 24), y, u + .394 * cos(i * tau / 24))
                 for i in range(13)]
        _tube(m, p["duct"], route, .025, (0, 1, 0), 8)
        for side in (-1, 1):
            m.beam(p["duct"], (RIGHT + .311, y, u + side * .283), (RIGHT + .321, y, u + side * .394), .040)
    for i in (0, 3, 6, 9, 12):
        angle = i * tau / 24
        x, z = RIGHT + .32 + .394 * sin(angle), u + .394 * cos(angle)
        m.box(p["zinc"], (x, 5.315, z), (.030, 5.69, .034))
    _panel(m, p["yellow"], SERVICE, u - .515, u + .515, 1.95, 2.23, .037, .054)
    m.sign("ROOF ACCESS", _point(SERVICE, u, 2.09, .058), .94, .174, -90, color="#2d3536")


def _ring(x, y, z, radius):
    return [(x + radius * cos(i * tau / 40), y + radius * sin(i * tau / 40), z) for i in range(40)]


def _bridge(m, mat, a, b):
    for i in range(len(a)):
        m.quad(mat, a[i - 1], a[i], b[i], b[i - 1])


def _vane(m, p, x, y, z, angle):
    # The swept vanes have a pitch across their chord and a visible trailing edge.
    outline = ((.176, -.101), (.46, -.215), (.732, -.192), (.849, -.127),
               (.824, .162), (.673, .196), (.442, .139), (.195, .095))
    roll, lift = cos(angle), sin(angle)
    ring, cap = polygon([(r * roll - t * lift, r * lift + t * roll) for r, t in outline])
    near = [(x + dx, y + dy, z + (-dx * lift + dy * roll) * .32) for dx, dy in ring]
    far = [(a, b, d + .031) for a, b, d in near]
    for a, b, c in cap:
        m.tri(p["fan"], near[c], near[b], near[a])
        m.tri(p["fan"], far[a], far[b], far[c])
    _bridge(m, p["duct"], near, far)


def _condenser(m, p, x, y, z, index):
    half, back = 1.124, z + 1.85
    outer = []
    for i in range(40):
        u, v = cos(i * tau / 40), sin(i * tau / 40)
        radius = min(half / max(abs(u), abs(v)), (2 * half - .098) / (abs(u) + abs(v)))
        outer.append((x + radius * u, y + radius * v, z))
    _bridge(m, p["face"], _ring(x, y, z, .980), outer)
    _bridge(m, p["duct"], outer, [(a, b, back) for a, b, _ in outer])
    _block(m, p["steel"], x - half + .037, x + half - .037, y - half + .036, y + half - .036, back - .098, back)
    _louvre(m, p, (0, back, -1, 0), -x - .924, -x + .924, y - .76, y + .78)
    for side in (-1, 1):
        face = (x + side * half, 0, 0, side)
        a, b = sorted(((z + .235) * side, (back - .196) * side))
        _louvre(m, p, face, a, b, y - .78, y + .665, -.03)

    throat = [_ring(x, y, z + dz, r) for dz, r in
              ((.455, .897), (.06, .898), (-.056, .879), (-.080, .911), (-.075, .996), (0, 1.006))]
    for j, (a, b) in enumerate(pairwise(throat)):
        _bridge(m, p["coil" if j == 0 else "zinc"], a, b)
    m.box(p["dark"], (x, y, z + .492), (1.878, 1.893, .069))
    for i in range(17):
        u = x - .84 + i * .105
        m.box(p["coil"], (u, y, z + .450), (.056, 1.768, .051))

    for i in range(6):
        _vane(m, p, x, y, z + .137, i * tau / 6 + index * .139)
    _tube(m, p["steel"], ((x, y, z + .040), (x, y, z + .347)), .199, (0, 1, 0), 24)
    _tube(m, p["zinc"], ((x, y, z + .019), (x, y, z + .063)), .132, (0, 1, 0), 20)
    for r in (.318, .500, .677, .837):
        _bridge(m, p["steel"], _ring(x, y, z - .066, r - .009), _ring(x, y, z - .066, r + .009))
    for i in range(6):
        angle = i * tau / 6 + .17
        a = (x + .128 * cos(angle), y + .128 * sin(angle), z - .059)
        b = (x + .902 * cos(angle), y + .902 * sin(angle), z - .059)
        m.beam(p["steel"], a, b, .022, .027)
    for dx in (-.974, .974):
        for dy in (-.973, .973):
            m.box(p["zinc"], (x + dx, y + dy, z - .017), (.069, .066, .035))
    for dx in (-.86, .86):
        _block(m, p["steel"], x + dx - .122, x + dx + .122, 8.53, y - half + .013, z + .029, back - .029)


def _roof(m, p):
    _block(m, p["membrane"], LEFT + .268, RIGHT - .268, ROOF - .211, ROOF, FRONT + .267, BACK - .267)
    for f, a, b in ((QUAY, LEFT - .068, RIGHT + .068), (REAR, -RIGHT - .068, -LEFT + .068),
                     (SERVICE, FRONT + .084, BACK - .084), (WEST, -BACK + .084, -FRONT - .084)):
        _panel(m, p["zinc"], f, a, b, PARAPET - .086, PARAPET + .095, -.361, .156)
        _panel(m, p["duct"], f, a, b, PARAPET - .118, PARAPET - .069, -.009, .147)
    for i in range(18):
        x = LEFT + .565 + i * 1.464
        m.quad(p["lap"], (x, ROOF + .005, FRONT + .33), (x, ROOF + .005, BACK - .34),
               (x + .030, ROOF + .005, BACK - .34), (x + .030, ROOF + .005, FRONT + .33))

    # A welded condenser rack raises the fan openings into the street sightline.
    platform = 8.53
    _block(m, p["steel"], -5.39, 5.22, 8.28, 8.45, -4.57, -1.41)
    _block(m, p["duct"], -5.43, 5.27, 8.438, platform, -4.63, -1.36)
    for x in (-5.05, -1.81, 1.59, 4.91):
        for z in (-4.42, -1.68):
            m.box(p["cement"], (x, ROOF + .079, z), (.515, .158, .570))
            m.box(p["steel"], (x, (8.44 + ROOF + .142) / 2, z), (.169, 8.44 - ROOF - .142, .153))
            m.beam(p["duct"], (x, ROOF + .279, z), (x + .76, 8.38, z), .089, .097)
    for i in range(57):
        x = -5.34 + i * .186
        _block(m, p["zinc"], x, x + .050, platform - .004, platform + .009, -4.52, -3.75)
    _rail(m, p, (-5.34, platform, -4.56), (5.18, platform, -4.56), 6)
    _rail(m, p, (-5.34, platform, -4.56), (-5.34, platform, -1.43), 2, start=False)
    _rail(m, p, (-5.34, platform, -1.43), (5.18, platform, -1.43), 6, start=False)
    _rail(m, p, (5.18, platform, -1.43), (5.18, platform, -3.27), 1, start=False)
    for i, x in enumerate((-3.83, -1.33, 1.17, 3.67)):
        _condenser(m, p, x, 9.921, -3.75, i)

    for z in (-4.54, -3.34):
        m.beam(p["steel"], (5.22, 8.375, z), (7.245, ROOF + .105, z), .100, .154)
        _rail(m, p, (5.18, platform, z), (7.203, ROOF, z), 2, start=False)
    for i in range(6):
        x, y = 7.25 - .327 * i, ROOF + (platform - ROOF) * (i + 1) / 6
        _block(m, p["duct"], x - .333, x, y - .088, y, -4.578, -3.302)
        _stripe(m, p["line_faded"], (x - .038, -4.49), (x - .038, -3.39), .037, y + .0013)

    for z, low, color in ((-.915, 8.50, "zinc"), (-.595, 8.25, "duct")):
        route = [(-5.38, low, z), (4.38, low, z), (4.64, low - .06, z),
                 (4.87, low - .27, z), (4.94, low - .49, z), (4.94, ROOF + .052, z)]
        _tube(m, p[color], route, .103, (0, 0, 1), 18)
        for x in (-3.82, -1.32, 1.17, 3.67):
            _tube(m, p["zinc"], ((x, low, z), (x, low, -1.024), (x, low + .118, -1.223),
                                  (x, low + .402, -1.335), (x, low + .56, -1.484), (x, low + .56, -1.89)),
                  .064, (1, 0, 0), 12)
            m.box(p["steel"], (x, 7.95, z), (.130, .596, .135))
        for x in (-4.68, -.42, 2.39):
            _tube(m, p["steel"], ((x - .040, low, z), (x + .040, low, z)), .131, (0, 0, 1), 14)

    for x, z, height in ((8.70, .83, 1.36), (9.63, .85, 1.10), (-9.72, -2.19, .79)):
        m.box(p["membrane"], (x, ROOF + .069, z), (.762, .138, .767))
        m.box(p["duct"], (x, ROOF + height / 2, z), (.56, height, .52))
        m.box(p["dark"], (x, ROOF + height - .097, z), (.59, .185, .54))
        m.box(p["zinc"], (x, ROOF + height + .007, z), (.702, .088, .646))
    _block(m, p["steel"], 8.95, 10.63, ROOF, ROOF + .237, 4.22, 5.79)
    _block(m, p["duct"], 8.88, 10.70, ROOF + .224, ROOF + .306, 4.17, 5.84)
    m.beam(p["dark"], (9.64, ROOF + .365, 4.38), (9.93, ROOF + .365, 4.38), .054)


def build(m):
    p = _materials(m)
    rng = Random(13435)
    staff_head, rear_head = 3.38, 2.49
    dock_openings = [(x - 1.91, x + 1.91, SILL, 4.95) for x in DOCKS]
    quay_vent = (9.60, 11.19, 5.24, 6.12)
    side_vents = ((2.18, 4.20, 4.78, 5.78), (7.96, 9.63, 5.04, 5.98))
    west_vents = ((-10.22, -7.90, 5.11, 6.09), (.36, 2.30, 5.05, 5.99))
    rear_vents = ((-10.22, -7.84, 5.02, 6.04), (-.95, 1.43, 5.02, 6.04), (8.22, 10.60, 5.02, 6.04))
    _apron(m, p)
    _wall(m, p, QUAY, LEFT, RIGHT, [*dock_openings, quay_vent], rng)
    _wall(m, p, SERVICE, FRONT + .29, BACK - .29, [(DOOR_U - .63, DOOR_U + .63, SILL, staff_head), *side_vents], rng)
    _wall(m, p, WEST, -BACK + .29, -FRONT - .29, west_vents, rng)
    _wall(m, p, REAR, -RIGHT, -LEFT, [(-6.34, -5.10, GROUND, rear_head), *rear_vents], rng)
    for f, vents in ((QUAY, (quay_vent,)), (REAR, rear_vents), (SERVICE, side_vents), (WEST, west_vents)):
        for a, b, low, high in vents:
            _louvre(m, p, f, a - .015, b + .015, low - .014, high + .018)
    for x in (LEFT + .012, RIGHT - .012):
        for z in (FRONT + .126, BACK - .126):
            m.box(p["duct"], (x, (PARAPET + .88) / 2, z), (.106, PARAPET - .88, .296))
        for z in (FRONT + .141, BACK - .141):
            m.box(p["cement"], (x, (.89 + GROUND) / 2, z), (.105, .89 - GROUND, .316))
    for f, u in ((QUAY, -13.91), (QUAY, 11.87), (REAR, -11.81), (REAR, 13.94)):
        _downspout(m, p, f, u)
    for i, x in enumerate(DOCKS):
        _dock(m, p, x, i)
    _staff_stair(m, p)
    _door(m, p, SERVICE, DOOR_U, SILL, staff_head, -90, "STAFF ENTRY")
    _door(m, p, REAR, -5.72, GROUND, rear_head, 180, "PLANT ROOM")
    _luminaire(m, p, SERVICE, DOOR_U, 3.87)
    _luminaire(m, p, REAR, -5.72, 3.04)
    m.sign("FROSTLINE", _point(QUAY, 7.05, 6.77, .045), 3.18, .371, color="#eee9d9")
    m.sign("COLD STORAGE", _point(QUAY, 7.05, 6.463, .045), 2.69, .148, color="#eee9d9")
    _perimeter(m, p)
    _ladder(m, p)
    _roof(m, p)
