"""Juniper residential stop with a bolted mast, enamel blade and cypress leaning rail."""

from math import cos, pi, sin, tau


TITLE = "Малая остановка Juniper"
CATEGORY = "Транспорт и навигация"

MAST_X, MAST_Z = -.295, .031
CASE_X = -.344
LEG_X, RAIL_Y, BEND = .492, .899, .111

COLLIDERS = [
    ((MAST_X, .009, MAST_Z), (.208, .018, .216), 0),
    ((MAST_X, .146, MAST_Z), (.123, .256, .118), 0),
    ((MAST_X, 1.690, MAST_Z), (.102, 2.834, .099), 0),
    ((CASE_X, 1.445, -.080), (.436, .670, .078), 0),
    ((.179, 2.808, MAST_Z), (.727, .531, .060), 0),
    ((.063, RAIL_Y, MAST_Z), (.645, .047, .047), 0),
    ((.092, .928, .010), (.474, .084, .146), 0),
    ((.419, .882, MAST_Z), (.103, .070, .047), 0),
    ((.480, .837, MAST_Z), (.066, .108, .047), 0),
    ((LEG_X, .402, MAST_Z), (.047, .777, .047), 0),
    ((LEG_X, .007, MAST_Z), (.140, .014, .124), 0),
]


def _rounded(x, y, width, height, radius):
    outline = []
    for i, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        cx = x + sx * (width / 2 - radius)
        cy = y + sy * (height / 2 - radius)
        for j in range(4):
            angle = (i + j / 3) * pi / 2
            outline.append((cx + radius * cos(angle), cy + radius * sin(angle)))
    return outline


def _patch(m, material, outline, z, side=-1):
    # All printed patches have convex, counter-clockwise outlines in world XY.
    points = [(x, y, z) for x, y in outline]
    m._face(material, points if side > 0 else points[::-1])


def _disc(m, material, x, y, z, radius, side, sides=18):
    _patch(m, material, [(x + radius * cos(tau * i / sides),
                          y + radius * sin(tau * i / sides)) for i in range(sides)], z, side)


def _inscriptions(m):
    """Keep the dark enamel inscriptions on both faces and the service card in one atlas."""
    from PIL import Image, ImageDraw, ImageFont

    labels = ("JUNIPER", "OCEAN LINE", "SERVICE WINDOW", "WEEKDAYS", "SATURDAY", "SUNDAY",
              "Dawn to late", "Morning to dusk", "Day to dusk", "LUMA BAY TRANSIT")
    font = ImageFont.load_default(size=72)
    draw = ImageDraw.Draw(Image.new("L", (1, 1)))

    def bounds(text):
        return draw.textbbox((0, 0), text, font=font, stroke_width=1)

    rows = "\n\n".join(labels)
    a, b, c, d = bounds(rows)
    step = bounds("H\n\nH")[3] - bounds("H")[3]
    pad = 7
    w, h = c - a + 2 * pad, d - b + 2 * pad
    mat = m.mat("Juniper fired lettering", "#203e3c", .58)
    m.lettering[mat] = (rows, font, (a, b, c, d), pad)
    atlas = {}
    for i, label in enumerate(labels):
        l, t, r, f = bounds(label)
        x0, x1 = l - a + pad - 3, r - a + pad + 3
        y0, y1 = t - b + pad + i * step - 3, f - b + pad + i * step + 3
        atlas[label] = (mat, (x1 - x0) / (y1 - y0), x0 / w, y0 / h, x1 / w, y1 / h)
    return atlas


def _print(m, atlas, label, center, width, height, side=-1):
    mat, aspect, u0, v0, u1, v1 = atlas[label]
    x, y, z = center
    height = min(height, width / aspect)
    width = height * aspect
    points = [(x + side * dx * width / 2, y + dy * height / 2, z)
              for dx, dy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    m._face(mat, points, [(u0, v1), (u1, v1), (u1, v0), (u0, v0)])


def _mount(m, x, width, depth, height, metal, forest, bolt_x, bolt_z):
    m.prism(metal, _rounded(x, MAST_Z, width, depth, .024), 0, height)
    for dx in (-bolt_x, bolt_x):
        for dz in (-bolt_z, bolt_z):
            m.cyl(forest, (x + dx, height + .0015, MAST_Z + dz), .012, .003, 10)
            m.cyl(metal, (x + dx, height + .007, MAST_Z + dz), .0095, .008, 6)


def _mast(m, forest, mint, metal):
    _mount(m, MAST_X, .208, .216, .018, metal, forest, .074, .077)
    # The cast socket flares into the foot and shoulders down to the replaceable upright.
    rings = [(y, _rounded(MAST_X, MAST_Z, w, d, radius)) for y, w, d, radius in (
        (.018, .150, .147, .029), (.037, .145, .143, .028), (.067, .124, .119, .024),
        (.250, .117, .113, .022), (.273, .108, .107, .020))]
    for (lo, a), (hi, b) in zip(rings, rings[1:]):
        for i in range(len(a)):
            j = (i + 1) % len(a)
            m.quad(metal, (a[i][0], lo, a[i][1]), (b[i][0], hi, b[i][1]),
                   (b[j][0], hi, b[j][1]), (a[j][0], lo, a[j][1]))
    m.prism(metal, rings[-1][1], .2729, .276)
    m.prism(forest, _rounded(MAST_X, MAST_Z, .102, .099, .018), .272, 3.092)
    for y, h, w, d, mat in ((.282, .013, .108, .105, metal), (.889, .071, .115, .112, forest),
                            (1.220, .031, .113, .109, metal), (1.664, .031, .113, .109, metal),
                            (2.615, .050, .114, .111, metal), (2.976, .050, .114, .111, metal),
                            (3.085, .021, .110, .107, mint)):
        m.prism(mat, _rounded(MAST_X, MAST_Z, w, d, .018), y, y + h)
    for y in (2.640, 3.001):
        m.box(metal, (-.217, y, MAST_Z), (.118, .031, .034))
    for y in (1.237, 1.680):
        m.box(metal, (MAST_X, y, -.033), (.076, .027, .048))


def _rail(m, forest, metal, cypress):
    _mount(m, LEG_X, .140, .124, .014, metal, forest, .046, .037)
    m.cyl(metal, (LEG_X, .037, MAST_Z), .035, .046, 16, top_radius=.028)
    # A continuous stainless tube bends into its own ground socket at the free end.
    path = [(MAST_X + .020, RAIL_Y, 1, 0)]
    for i in range(9):
        a = i * pi / 16
        path.append((LEG_X - BEND + BEND * sin(a), RAIL_Y - BEND + BEND * cos(a),
                     cos(a), -sin(a)))
    path.append((LEG_X, .038, 0, -1))
    circle = [(cos(tau * i / 12), sin(tau * i / 12)) for i in range(12)]
    tube = []
    for x, y, dx, dy in path:
        normals = [(-dy * c, dx * c, s) for c, s in circle]
        tube.append(([(x + .0235 * u, y + .0235 * v, MAST_Z + .0235 * w)
                      for u, v, w in normals], normals))
    for (a, na), (b, nb) in zip(tube, tube[1:]):
        for i in range(12):
            j = (i + 1) % 12
            m._face(metal, (a[i], a[j], b[j], b[i]), normals=(na[i], na[j], nb[j], nb[i]))

    # Oval handrest tips toward the waiting passenger. Two ferrules cover the end grain.
    rings = []
    for x, scale, surface in ((-.145, .58, metal), (-.139, .83, metal),
                              (-.127, 1, metal), (-.111, 1, cypress),
                              (.295, 1, metal), (.311, 1, metal), (.323, .83, metal),
                              (.329, .58, metal)):
        ring = []
        for i in range(16):
            a = tau * i / 16
            ring.append((x, .930 + scale * (.034 * sin(a) + .019 * cos(a)),
                         .010 + scale * .073 * cos(a)))
        rings.append((ring, surface))
    for (a, material), (b, _) in zip(rings, rings[1:]):
        for i in range(16):
            j = (i + 1) % 16
            m.quad(material, a[i], b[i], b[j], a[j])
    m._face(metal, rings[0][0])
    m._face(metal, rings[-1][0][::-1])
    for x in (-.096, .282):
        m.box(forest, (x, .897, .005), (.044, .035, .071))


def _flag(m, forest, mint, metal, ivory, ochre, atlas):
    blade = [(-.185, 2.570), (-.156, 2.541), (.380, 2.541), (.437, 2.552),
             (.497, 2.595), (.535, 2.646), (.545, 2.689), (.545, 2.948),
             (.536, 2.996), (.512, 3.036), (.472, 3.063), (.429, 3.074),
             (-.150, 3.074), (-.185, 3.040)]
    cx = .180
    m.profile(metal, blade, MAST_Z - .025, MAST_Z + .025)
    inset = [(cx + (x - cx) * .973, 2.807 + (y - 2.807) * .966) for x, y in blade]
    division = 2.681
    dark = []
    for i, (x, y) in enumerate(inset):
        px, py = inset[i - 1]
        if (py < division) != (y < division):
            dark.append((px + (x - px) * (division - py) / (y - py), division))
        if y >= division:
            dark.append((x, y))
    for side, yaw in ((-1, 0), (1, 180)):
        def layer(depth):
            return MAST_Z + side * depth

        lo, hi = sorted((layer(.024), layer(.029)))
        m.profile(mint, inset, lo, hi)
        _patch(m, forest, dark, layer(.030), side)
        _print(m, atlas, "JUNIPER", (cx, 2.613, layer(.0315)), .42, .072, side)
        m.sign("27", (cx + side * .101, 2.870, layer(.032)), .310, .244, yaw, "#f8edd3")

        x, y = cx - side * .173, 2.865
        _disc(m, ochre, x, y, layer(.032), .107, side, 32)
        _patch(m, forest, _rounded(x, y + .004, .118, .125, .021), layer(.0333), side)
        _patch(m, ivory, _rounded(x, y + .016, .088, .042, .008), layer(.0345), side)
        _patch(m, ochre, _rounded(x, y + .048, .043, .008, .003), layer(.0345), side)
        for dx in (-.037, .037):
            _patch(m, forest, _rounded(x + dx, y - .060, .019, .026, .004),
                   layer(.0335), side)
            _disc(m, ivory, x + dx, y - .033, layer(.0345), .008, side, 10)


def _timetable(m, forest, mint, metal, ivory, ochre, glass, atlas):
    cx = CASE_X
    case = _rounded(cx, 1.445, .436, .670, .034)
    m.profile(forest, case, -.099, -.042)
    # Door surround, chamfered lip, rubber gasket, paper and its outer glazing are separate.
    outer = _rounded(cx, 1.445, .421, .650, .028)
    bevel = _rounded(cx, 1.445, .400, .631, .022)
    opening = _rounded(cx, 1.445, .370, .589, .014)
    paper = _rounded(cx, 1.445, .359, .577, .010)
    for i in range(len(outer)):
        j = (i + 1) % len(outer)
        def point(ring, k, z):
            return (*ring[k], z)

        for a, b, za, zb, material in ((outer, bevel, -.099, -.120, metal),
                                       (bevel, opening, -.120, -.120, metal),
                                       (opening, opening, -.120, -.104, forest)):
            m.quad(material, point(a, i, za), point(b, i, zb),
                   point(b, j, zb), point(a, j, za))
    _patch(m, forest, opening, -.103)
    _patch(m, ivory, paper, -.104)

    # The shallow hood throws rain clear of the seal without covering the type.
    hood = [(cx - .218, 1.748), (cx - .204, 1.767), (cx - .182, 1.781),
            (cx + .182, 1.781), (cx + .204, 1.767), (cx + .218, 1.748),
            (cx + .201, 1.746), (cx + .181, 1.763), (cx - .181, 1.763),
            (cx - .201, 1.746)]
    m.profile(mint, hood, -.139, -.043)
    for y in (1.256, 1.627):
        m.cyl(metal, (cx + .209, y, -.095), .008, .053, 10)
    _disc(m, forest, cx - .193, 1.445, -.121, .008, -1, 12)
    m.box(metal, (cx - .193, 1.445, -.1216), (.0025, .008, .0007))

    _patch(m, forest, _rounded(cx + .126, 1.663, .074, .058, .009), -.106)
    m.sign("27", (cx + .126, 1.663, -.1075), .058, .039, 0, "#f8edd3")
    _print(m, atlas, "OCEAN LINE", (cx - .040, 1.663, -.1075), .231, .044)
    m.box(mint, (cx, 1.614, -.1055), (.318, .009, .001))
    m.box(ochre, (cx + .127, 1.614, -.1065), (.064, .009, .001))
    _print(m, atlas, "SERVICE WINDOW", (cx, 1.559, -.1075), .242, .033)
    for y, day, window in ((1.486, "WEEKDAYS", "Dawn to late"),
                           (1.408, "SATURDAY", "Morning to dusk"),
                           (1.330, "SUNDAY", "Day to dusk")):
        _print(m, atlas, day, (cx + .090, y, -.1075), .132, .024)
        _print(m, atlas, window, (cx - .078, y, -.1075), .159, .023)
        m.box(mint, (cx, y - .033, -.1055), (.312, .003, .001))
    _print(m, atlas, "LUMA BAY TRANSIT", (cx, 1.218, -.1075), .200, .020)
    _patch(m, glass, opening, -.116)


def build(m):
    forest = m.mat("Juniper evergreen powder coat", "#294e49", .43, .29)
    mint = m.mat("Juniper pale celadon enamel", "#a9c7af", .47, .24)
    metal = m.mat("Juniper brushed marine alloy", "#a5b1aa", .38, .68)
    ivory = m.mat("Juniper warm porcelain", "#f5e9cf", .66, .05)
    ochre = m.mat("Juniper amber enamel", "#eda449", .44, .20)
    cypress = m.mat("Juniper oiled cypress handrest", "#ad7852", .59, finish="wood")
    glass = m.mat("Juniper protective glazing", "#b4d2cc", .17, .06, alpha=.12)
    atlas = _inscriptions(m)
    _mast(m, forest, mint, metal)
    _rail(m, forest, metal, cypress)
    _flag(m, forest, mint, metal, ivory, ochre, atlas)
    _timetable(m, forest, mint, metal, ivory, ochre, glass, atlas)
