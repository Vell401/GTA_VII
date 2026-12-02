"""Sundial, a pillarless personal-luxury coupe with a padded landau roof."""

from math import exp
from geometry import Profile, divisions, parametric, samples, smooth

SPEC = {
    "id": "sundial", "name": "Sundial", "category": "classic",
    "length": 4.78, "width": 1.92, "height": 1.45,
    "radius": .351, "tire": .232, "track": 1.728, "axles": (-1.42, 1.42),
    "paint": "#ad937c", "accent": "#57453f", "trim": "#9b6d50",
    "rim": (16, .695, "classic"),
    "body": [
        (-2.390, .834, .662, .705), (-2.315, .888, .717, .754),
        (-2.040, .925, .804, .835), (-1.710, .949, .864, .904),
        (-1.420, .960, .891, .947), (-1.100, .955, .890, .964),
        (-.710, .948, .882, .958), (-.200, .943, .871, .949),
        (.300, .945, .868, .942), (.760, .950, .889, .946),
        (1.150, .959, .918, .943), (1.440, .960, .914, .930),
        (1.740, .952, .886, .909), (2.120, .927, .839, .870),
        (2.325, .897, .812, .849), (2.390, .857, .797, .835),
    ],
    "cabin": [
        (-1.375, .951, .970, .823, .812), (-.640, .946, 1.418, .868, .735),
        (-.440, .942, 1.442, .870, .733), (.275, .933, 1.450, .873, .717),
        (.575, .935, 1.418, .870, .708), (1.255, .926, .944, .813, .788),
    ],
    "seats": [-.27, .61], "doors": [-.96, .64], "plates": False, "wipers": False,
}


def _strip(g, material, points, radius):
    for a, b in zip(points, points[1:]):
        g.beam(material, a, b, radius)


def _hood(g):
    # A shallow raised pressing changes the sunset highlight down the long hood.
    stations = [(-2.328, .59, .022), (-2.17, .61, .032), (-1.93, .64, .037),
                (-1.71, .66, .032), (-1.52, .68, .017), (-1.397, .692, .007)]
    pressing = Profile(stations)

    def skin(z, u):
        half, rise = pressing(z)
        crown = (1 - smooth(.82, 1, abs(u))) * (.54 + .46 * exp(-20 * u * u))
        return g.deck_point(z, half * u, .0045 + rise * crown)

    parametric(g, "paint", divisions(pressing.z, .10), samples(-1, 1, .12), skin, (0, 1, 0))
    for side in (-1, 1):
        gutter = [g.deck_point(z, half * side, .006) for z, half, _ in stations]
        _strip(g, "dark", gutter, .0045)
        land = [g.deck_point(-1.392, side * x, .005) for x in [0, .28, .50, .69]]
        _strip(g, "dark", land, .004)
    x, y, z = g.deck_point(-2.24, 0, .036)
    g.box("chrome", (x, y + .004, z), (.052, .010, .077), .004)
    g.beam("chrome", (x, y + .005, z), (x, y + .039, z), .006)
    jewel = [(x, y + .087, z), (x + .026, y + .059, z),
             (x, y + .031, z), (x - .026, y + .059, z)]
    _strip(g, "chrome", jewel + jewel[:1], .0048)


def _landau(g):
    # The body-coloured margin and the open opera lights wrap the actual glazing.
    roof_stations = [-.14, -.03, .14, .275, .43, .535]
    widths = [-1, -.82, -.56, -.27, 0, .27, .56, .82, 1]
    for z0, z1 in zip(roof_stations, roof_stations[1:]):
        for u, v in zip(widths, widths[1:]):
            g.quad("accent", g.cabin_top(z0, u, .007), g.cabin_top(z0, v, .007),
                   g.cabin_top(z1, v, .007), g.cabin_top(z1, u, .007), (0, 1, 0))
    for z in [roof_stations[0], roof_stations[-1]]:
        _strip(g, "chrome", [g.cabin_top(z, u, .010) for u in widths], .008)
    window = [(.37, .49, .49), (.455, .49, .49), (.493, .365, .69),
              (.555, .302, .795), (.65, .294, .802), (.727, .319, .743),
              (.779, .401, .628), (.813, .507, .507), (.92, .507, .507),
              (1.095, .507, .507)]
    for side in (-1, 1):
        normal = (side, .12, 0)
        for a, b in zip(window, window[1:]):
            za, low_a, high_a = a
            zb, low_b, high_b = b
            for la, ha, lb, hb in [(.047, low_a, .047, low_b),
                                   (high_a, .989, high_b, .989)]:
                g.quad("accent", g.cabin_side(za, la, side, .008),
                       g.cabin_side(zb, lb, side, .008), g.cabin_side(zb, hb, side, .008),
                       g.cabin_side(za, ha, side, .008), normal)
        for border in [1, 2]:
            _strip(g, "chrome", [g.cabin_side(row[0], row[border], side, .014)
                                  for row in window[1:-2]], .0065)
        _strip(g, "chrome", [g.cabin_side(row[0], .044, side, .012)
                              for row in window], .007)
        _strip(g, "metal", [g.cabin_side(.37, t, side, .010)
                             for t in [.047, .35, .68, .99]], .007)
    # Concealed wipers park in the cowl. The garage trim shows the arms
    # extended across the windshield; only the cowl vents are common.
    for side in (-1, 1):
        for i in range(15):
            x = side * (.20 + i * .033)
            g.quad("dark", g.deck_point(-1.479, x - .007, .019),
                   g.deck_point(-1.479, x + .007, .019),
                   g.deck_point(-1.443, x + .009, .015),
                   g.deck_point(-1.443, x - .009, .015), (0, 1, 0))


def _sides(g):
    molding = [(-2.31, .633), (-2.05, .697), (-1.80, .765), (-1.51, .805),
               (-1.31, .809), (-.99, .785), (-.60, .762), (0, .756),
               (.57, .768), (1.05, .795), (1.45, .824), (1.73, .801),
               (2.06, .758), (2.34, .719)]
    for side in (-1, 1):
        _strip(g, "dark", [g.side_point(z, y, side, .004) for z, y in molding], .012)
        _strip(g, "chrome", [g.side_point(z, y + .006, side, .012)
                              for z, y in molding], .0065)
        rocker = [-.94, -.65, -.10, .45, .92]
        for y, material, thickness in [(.316, "metal", .017), (.337, "chrome", .006),
                                       (.357, "chrome", .004)]:
            _strip(g, material, [g.side_point(z, y, side, .009) for z in rocker], thickness)
        for z, y, mat in [(-1.994, .611, "amber"), (2.097, .628, "brake")]:
            point = g.side_point(z, y, side, .008)
            g.box("chrome", point, (.013, .063, .142), .005)
            g.box(mat, (point[0] + side * .009, y, point[2]), (.014, .042, .118), .004)
        for z in [.885, .947, 1.009]:
            _strip(g, "chrome", [g.side_point(z + dz, y, side, .009)
                                  for dz, y in [(0, .824), (.028, .87)]], .007)


def _fascia_returns(g, end, lower, upper, plane, half):
    # Wrap the recessed lighting crossmember back onto the curved wings.
    xs = [-half, -.72, -.42, 0, .42, .72, half]
    for y, outward, material in [(lower, (0, -1, 0), "dark"), (upper, (0, 1, 0), "paint")]:
        for a, b in zip(xs, xs[1:]):
            g.quad(material, g.end_point(end, a, y, -.006), g.end_point(end, b, y, -.006),
                   (b, y, plane), (a, y, plane), outward)
    for side in (-1, 1):
        x = half * side
        g.quad("paint", (x, lower, plane), (x, upper, plane), g.end_point(end, x, upper, -.006),
               g.end_point(end, x, lower, -.006), (side, 0, 0))


def _nose(g):
    # The garage's engraved steel and printed lenses sit at z -2.433..-2.465.
    # The moving vehicle has recessed units and wraps both corners in chrome.
    _fascia_returns(g, -1, .436, .670, -2.399, .824)
    g.box("dark", (0, .554, -2.390), (1.659, .237, .049), .012)
    for side in (-1, 1):
        for x in [.52, .672]:
            cx = side * x
            g.box("chrome", (cx, .569, -2.414), (.148, .140, .012), .005)
            g.box("dark", (cx, .569, -2.420), (.137, .127, .011), .005)
            g.box("lamp", (cx, .569, -2.424), (.125, .110, .010), .004)
            for offset in [-.035, 0, .035]:
                g.beam("metal", (cx + offset, .530, -2.430),
                       (cx + offset, .607, -2.430), .002)
        g.box("chrome", (side * .784, .563, -2.411), (.077, .105, .017), .006)
        g.box("amber", (side * .784, .563, -2.420), (.061, .080, .012), .004)
        g.beam("chrome", (side * .823, .445, -2.410), (side * .823, .656, -2.410), .006)
        g.box("chrome", (side * .826, .420, -2.314), (.069, .086, .215), .020)
        g.box("rubber", (side * .858, .420, -2.300), (.020, .033, .170), .007)
        g.box("chrome", (side * .360, .403, -2.391), (.070, .142, .063), .016)
    for y in [.455, .483, .511, .539, .567, .595, .623, .653]:
        g.box("chrome", (0, y, -2.416), (.865, .009, .018), .003)
    for x in [-.378, -.315, -.252, -.189, -.126, -.063, 0, .063, .126, .189, .252, .315, .378]:
        g.box("metal", (x, .551, -2.412), (.008, .193, .018), .003)
    g.box("chrome", (0, .421, -2.384), (1.661, .083, .079), .022)
    g.box("rubber", (0, .419, -2.421), (1.573, .032, .016), .006)
    g.box("dark", (0, .324, -2.381), (.988, .115, .034), .012)


def _tail(g):
    _fascia_returns(g, 1, .616, .806, 2.396, .834)
    g.box("dark", (0, .710, 2.386), (1.675, .198, .038), .012)
    for side in (-1, 1):
        g.box("chrome", (side * .58, .742, 2.408), (.477, .146, .020), .007)
        g.box("dark", (side * .58, .742, 2.416), (.453, .129, .014), .005)
        for j in [-1, 0, 1]:
            x = side * (.58 + j * .142)
            g.box("brake", (x, .746, 2.423), (.127, .099, .012), .005)
            g.box("metal", (x, .746, 2.431), (.106, .005, .006), .002)
        g.box("reverse_lens", (side * .268, .714, 2.409), (.094, .046, .016), .005)
        g.box("chrome", (side * .816, .473, 2.303), (.075, .096, .238), .020)
        g.cylinder("metal", (side * .580, .248, 2.085), (side * .580, .239, 2.352), .044)
        g.cylinder("dark", (side * .580, .239, 2.351), (side * .580, .239, 2.354), .034)
    g.box("chrome", (0, .474, 2.380), (1.667, .086, .059), .022)
    g.box("rubber", (0, .474, 2.411), (1.544, .034, .013), .005)
    for side in (-1, 1):
        _strip(g, "dark", [g.deck_point(z, x * side, .005) for z, x in
                           [(1.31, .75), (1.53, .737), (1.78, .722), (2.08, .703),
                            (2.28, .672), (2.34, .625)]], .0045)
        _strip(g, "dark", [g.deck_point(2.34, x * side, .005)
                           for x in [0, .29, .48, .625]], .004)


def _registration(g, side, y, z):
    # The road and the engraved garage plates carry the same registration.
    g.box("chrome", (0, y, z), (.380, .142, .018), .006)
    g.box("plate", (0, y, z + side * .012), (.361, .125, .008), .003)
    face = z + side * .0175
    letters = {
        "G": [[(.8, 1), (.2, 1), (0, .8), (0, .15), (.18, 0), (1, 0), (1, .48), (.56, .48)]],
        "Z": [[(0, 1), (1, 1), (0, 0), (1, 0)]],
        "A": [[(0, 0), (.36, 1), (.64, 1), (1, 0)], [(.19, .42), (.81, .42)]],
        "0": [[(.2, 0), (0, .2), (0, .8), (.2, 1), (.8, 1), (1, .8), (1, .2), (.8, 0), (.2, 0)]],
        "6": [[(.86, 1), (.31, .98), (0, .59), (0, .1), (.2, 0), (.78, 0), (1, .2),
               (1, .42), (.8, .57), (.18, .57), (0, .47)]],
        "2": [[(0, .8), (.21, 1), (.8, 1), (1, .82), (.98, .62), (0, .05), (0, 0), (1, 0)]],
    }
    for j, char in enumerate("GZA 062"):
        for stroke in letters.get(char, []):
            _strip(g, "dark", [(side * ((j - 3) * .042 + (u - .5) * .026),
                                y - .030 + v * .055, face) for u, v in stroke], .0024)
    for x in [-.155, .155]:
        g.box("metal", (x, y + .046, face), (.009, .008, .006), .002)
    g.box("amber", (side * .131, y + .041, face), (.026, .014, .005), .002)


def detail(g):
    _hood(g)
    _landau(g)
    _sides(g)
    _nose(g)
    _tail(g)
    _registration(g, -1, .347, -2.406)
    _registration(g, 1, .630, 2.402)
