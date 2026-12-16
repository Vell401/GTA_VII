"""Costa Bottling, a midcentury beverage works with a glazed process hall."""

from math import atan2, ceil, cos, degrees, dist, pi, sin, sqrt, tau

from architecture.geometry import cross, normalized, subtract


TITLE = "Завод напитков Costa"
CATEGORY = "Промзона"

WEST, EAST = -14.28, 14.28
FRONT, BACK, WING = -7.52, 8.94, -5.77
HALL, CORNER, GLASS_END = -4.13, 3.32, .03
FLOOR, SILL, HEAD, ROOF = .154, .87, 6.53, 8.12
EAST_FACE = (EAST, 0, 0, 1)
WEST_FACE = (WEST, 0, 0, -1)
BACK_FACE = (0, BACK, -1, 0)
KETTLES = ((-.91, -4.62, .99), (4.04, -4.74, 1.04), (8.98, -4.39, .96))
LAMP_BARS = [(x, 6.12, z - .63) for x, z, _ in KETTLES]

LIGHTS = [({"name": f"Costa kettle light {i + 1}", "translation": (x, y - .088, z),
            "rotation": (-sqrt(.5), 0, 0, sqrt(.5))},
           {"type": "spot", "color": (1, .83, .67), "intensity": 5.4, "range": 10.5,
            "spot": {"innerConeAngle": .48, "outerConeAngle": .98}})
          for i, (x, y, z) in enumerate(LAMP_BARS)]


def _materials(m):
    settings = {
        "cream": ("Ivory Portland plaster", "#e8d5b3", .78, 0, "plaster"),
        "cap": ("Smooth limestone trim", "#f2dfbd", .72, 0, "concrete"),
        "pave": ("Broomed delivery apron", "#b0a698", .88, 0, "concrete"),
        "walk": ("Light sanded sidewalk", "#c6b8a2", .86, 0, "concrete"),
        "floor": ("Sealed tannin concrete", "#aaa994", .74, 0, "concrete"),
        "inside": ("Ivory glazed process wall", "#d2ceb5", .62, 0, None),
        "joint": ("Recess and expansion joint", "#62625a", .89, 0, None),
        "mint": ("Baked mint vitreous panels", "#83ae98", .44, .09, None),
        "mint_high": ("Glazed edges", "#a9c5a5", .39, .11, None),
        "enamel": ("Deep juniper enamel", "#3e6659", .49, .19, None),
        "frame": ("Dark satin window sections", "#53665d", .42, .35, None),
        "aluminum": ("Satin glazing clips", "#b5bca7", .38, .44, None),
        "roof": ("Mineral cap sheet", "#656c65", .89, .04, None),
        "steel": ("Brushed 304 stainless", "#bfcbc8", .34, .70, None),
        "weld": ("Dull stainless weld and flange", "#8f9d99", .42, .63, None),
        "iron": ("Cast iron and pipe shoes", "#4e5855", .62, .39, None),
        "copper": ("Hammered copper process vessel", "#bf7547", .35, .59, None),
        "copper_band": ("Turned copper seam rings", "#d79862", .29, .66, None),
        "bronze": ("Bronze valve castings", "#986946", .46, .53, None),
        "yellow": ("Safety ochre enamel", "#e1ae48", .55, .08, None),
        "ochre": ("Tank access marking", "#bf944d", .83, 0, None),
        "red": ("Oxblood controls", "#8b4940", .55, .18, None),
        "wood": ("Packing crate wood", "#987455", .72, 0, "wood"),
        "bottle": ("Green bottle glass", "#476e53", .24, .12, None),
    }
    materials = {key: m.mat(label, color, roughness, metal, finish=finish)
                 for key, (label, color, roughness, metal, finish) in settings.items()}
    materials["glass"] = m.mat("Clear plate glass", "#c6ddd4", .17, .08, alpha=.145)
    materials["office"] = m.mat("Office plate glass", "#9baea0", .27, .11, alpha=.28)
    materials["lamp"] = m.mat("Warm work-light diffusers", "#ffe6b7", .31, emission=1.0)
    return materials


def _arc(inset, segments):
    return [(EAST - CORNER + (CORNER - inset) * cos(t),
             FRONT + CORNER + (CORNER - inset) * sin(t))
            for t in (pi * (i / segments - 1) / 2 for i in range(segments + 1))]


def _plan(inset=0):
    return [(WEST + inset, WING + inset), (HALL + inset, WING + inset),
            (HALL + inset, FRONT + inset), *_arc(inset, 24),
            (EAST - inset, BACK - inset), (WEST + inset, BACK - inset)]


def _storefront(inset, segments):
    front = [(x, FRONT + inset) for x in (-3.88, -2.35, -.81, .70, 2.23, 3.77, 5.30, 6.85, 8.40, 9.69)]
    side = [(EAST - inset, z) for z in (-2.80, -1.38, GLASS_END)]
    return front + _arc(inset, segments) + side


def _point_xz(point, y):
    return point[0], y, point[1]


def _plane(m, mat, a, b, low, high):
    m.quad(mat, _point_xz(a, low), _point_xz(a, high), _point_xz(b, high), _point_xz(b, low))


def _band(m, mat, outer, inner, low, high, closed=False):
    ends = range(len(outer)) if closed else range(1, len(outer))
    for i in ends:
        a, b = outer[i - 1], outer[i]
        c, d = inner[i - 1], inner[i]
        _plane(m, mat, a, b, low, high)
        _plane(m, mat, d, c, low, high)
        m.quad(mat, *(_point_xz(p, high) for p in (a, c, d, b)))
        m.quad(mat, *(_point_xz(p, low) for p in (c, a, b, d)))
    if not closed:
        _plane(m, mat, inner[0], outer[0], low, high)
        _plane(m, mat, outer[-1], inner[-1], low, high)


def _at(face, u, y, offset=0):
    x, z, tx, tz = face
    return x + tx*u + tz*offset, y, z + tz*u - tx*offset


def _panel(m, mat, face, a, b, low, high, inner=-.36, outer=0):
    m.box(mat, _at(face, (a + b) / 2, (low + high) / 2, (inner + outer) / 2),
          (b - a, high - low, outer - inner), 90 if face[3] else 0)


def _wall_course(m, mat, face, span, heights, openings):
    edge, finish = span
    low, high = heights
    for a, b, bottom, top in openings:
        _panel(m, mat, face, edge, a, low, high)
        if bottom > low:
            _panel(m, mat, face, a, b, low, bottom)
        if top < high:
            _panel(m, mat, face, a, b, top, high)
        edge = b
    _panel(m, mat, face, edge, finish, low, high)


def _window(m, p, face, opening, columns, transoms=(), door=False):
    a, b, low, high = opening
    trim, glass = p["frame"], p["glass" if door else "office"]
    for u in (a + .042, b - .042):
        _panel(m, trim, face, u - .042, u + .042, low, high, -.28, .016)
    for y in (low, high - .073, *transoms):
        _panel(m, trim, face, a, b, y, y + .073, -.244, .013)
    for i in range(1, columns):
        u = a + (b - a) * i / columns
        _panel(m, trim, face, u - .036, u + .036, low, high, -.228, -.006)
    _plane(m, glass, _at(face, a + .04, 0, -.129)[::2], _at(face, b - .04, 0, -.129)[::2], low, high)
    if door:
        _panel(m, p["enamel"], face, a + .084, b - .084, low + .073, low + .45, -.213, -.071)
        for u in ((a + b)/2 - .18, (a + b)/2 + .18):
            _panel(m, p["aluminum"], face, u - .036, u + .036, 1.04, 1.30, -.078, .049)
        _panel(m, p["cap"], face, a, b, low - .035, low + .013, -.33, .09)
    else:
        _panel(m, p["mint_high"], face, a - .075, b + .075, low - .081, low + .012, -.17, .13)


def _rounded_rect(x0, x1, z0, z1, radius):
    corners = ((x1 - radius, z1 - radius), (x0 + radius, z1 - radius),
               (x0 + radius, z0 + radius), (x1 - radius, z0 + radius))
    return [(x + radius * cos(a), z + radius * sin(a))
            for i, (x, z) in enumerate(corners)
            for a in ((i + j / 6) * pi / 2 for j in range(7))]


def _floor_quad(m, mat, x0, x1, z0, z1, y):
    m.quad(mat, (x0, y, z0), (x0, y, z1), (x1, y, z1), (x1, y, z0))


def _site(m, p):
    m.prism(p["pave"], _rounded_rect(-16.30, 16.30, -10.70, 10.90, .32), 0, .079)
    m.prism(p["walk"], _rounded_rect(-15.94, 16.22, -10.46, 10.63, .28), .079, .092)
    m.prism(p["floor"], _plan(.014), .092, FLOOR)
    for x in (-14.6, -11.92, -9.25, -6.59, -3.91, -1.15, 1.59, 4.33, 7.08, 9.81, 12.52, 15.26):
        _floor_quad(m, p["joint"], x - .012, x + .012, -10.43, -9.04, .093)
    _floor_quad(m, p["joint"], -15.79, 15.77, -9.04, -9.016, .093)
    for z in (-4.28, -1.45, 1.39, 4.24, 7.03):
        _floor_quad(m, p["joint"], 14.29, 16.19, z - .012, z + .012, .094)
    for x in (-14.22, -12.98, -11.74, -10.50, -9.26, -8.02, -6.78, -5.54):
        m.beam(p["ochre"], (x, .097, -9.19), (x + .42, .097, -9.67), .072, .006)
    _floor_quad(m, p["ochre"], -14.53, -4.94, -9.72, -9.67, .097)
    for x, z in ((-15.15, -8.79), (-4.75, -8.82), (15.39, .68), (15.39, 4.85)):
        m.cyl(p["iron"], (x, .119, z), .137, .053, 12)
        m.cyl(p["yellow"], (x, .576, z), .092, .906, 16)
        m.cyl(p["yellow"], (x, 1.047, z), .092, .037, 16, .066)
    m.box(p["iron"], (10.13, .096, -8.86), (1.47, .014, .34))
    for i in range(20):
        m.box(p["weld"], (9.45 + .072*i, .106, -8.86), (.023, .013, .30))


def _shell(m, p):
    m.prism(p["roof"], _plan(.15), 7.80, ROOF)
    for mat, outer, inner, low, high in (
            ("cream", 0, .35, HEAD, 7.67), ("mint", -.012, .34, 7.67, 8.32),
            ("enamel", -.048, .052, 7.681, 7.776), ("mint_high", -.044, .058, 8.13, 8.22),
            ("cap", -.096, .387, 8.31, 8.44), ("aluminum", -.10, .392, 8.425, 8.457)):
        _band(m, p[mat], _plan(outer), _plan(inner), low, high, closed=True)

    for mat, outer, inner, low, high in (
            ("mint", .006, .30, .092, SILL), ("enamel", -.027, .073, .109, .245),
            ("mint_high", -.045, .34, .795, SILL), ("enamel", .022, .29, HEAD - .055, HEAD + .014)):
        _band(m, p[mat], _storefront(outer, 24), _storefront(inner, 24), low, high)
    m.box(p["cream"], (HALL + .167, (FLOOR + HEAD) / 2, (FRONT + WING) / 2),
          (.334, HEAD - FLOOR, WING - FRONT + .15))
    _panel(m, p["cream"], (0, WING, 1, 0), WEST, HALL + .30, FLOOR, HEAD)
    _panel(m, p["mint"], (0, WING, 1, 0), WEST, HALL, .092, .71, -.34, .023)
    _panel(m, p["mint_high"], (0, WING, 1, 0), WEST, HALL, .695, .759, -.022, .061)

    path = _storefront(.112, 8)
    levels = (SILL, 2.26, 3.86, 5.36, HEAD)
    for a, b in zip(path, path[1:]):
        _plane(m, p["glass"], a, b, SILL, HEAD)
        for y in levels:
            m.beam(p["frame"], _point_xz(a, y), _point_xz(b, y), .109, .055)
    for i, a in enumerate(path):
        before, after = path[max(i - 1, 0)], path[min(i + 1, len(path) - 1)]
        yaw = -degrees(atan2(after[1] - before[1], after[0] - before[0]))
        m.box(p["frame"], _point_xz(a, (SILL + HEAD) / 2), (.061, HEAD - SILL + .066, .125), yaw)
    aluminum_path = _storefront(.049, 8)
    for a, b in zip(aluminum_path, aluminum_path[1:]):
        for y in levels[1:-1]:
            m.beam(p["aluminum"], _point_xz(a, y + .007), _point_xz(b, y + .007), .021, .021)
    for a in aluminum_path:
        m.beam(p["aluminum"], _point_xz(a, SILL), _point_xz(a, HEAD), .034)
    for x in (-2.35, 2.23, 6.85):
        m.box(p["enamel"], (x, 3.69, FRONT + .48), (.15, 5.81, .18))

    m.sign("C O S T A", (3.62, 7.286, FRONT - .013), 4.72, .62, color="#34584f")
    m.sign("BOTTLING COMPANY", (3.62, 6.824, FRONT - .014), 4.45, .197, color="#476658")
    for direction in (-1, 1):
        for i, width in enumerate((.52, .72, .92)):
            m.box(p["mint"], (3.62 + direction * (2.35 + width / 2), 7.194 + .106*i, FRONT - .025),
                  (width, .046, .044))


def _louver(m, p, face, a, b, low, high):
    _panel(m, p["frame"], face, a, b, low, high, -.24, .02)
    for i in range(6):
        y = low + (high - low) * (i + .5) / 6
        _panel(m, p["weld"], face, a + .072, b - .072, y - .035, y + .035, .02, .087)


def _side_walls(m, p):
    lobby = ((.44, 1.55, .88, 2.46), (1.72, 3.86, FLOOR, 2.47), (4.05, 5.72, .88, 2.46))
    west = ((-7.52, -4.52, 1.08, 2.51), (-3.89, -.67, 1.08, 2.51),
            (.16, 1.68, FLOOR, 2.51), (2.52, 4.79, 1.08, 2.51))
    rear = ((-6.15, -.64, .31, 3.81), (7.40, 8.96, FLOOR, 2.50))
    elevations = (
        (EAST_FACE, (GLASS_END, BACK), lobby, ((.66, 3.53, 4.15, 5.67), (3.81, 6.66, 4.15, 5.67))),
        (WEST_FACE, (-BACK, -WING), west, ((-7.34, -3.49, 4.16, 5.68), (-3.15, .55, 4.16, 5.68),
                                          (.91, 4.77, 4.16, 5.68))),
        (BACK_FACE, (-EAST, -WEST), rear, ((-12.14, -8.03, 4.23, 5.67), (-3.12, 1.78, 4.23, 5.67),
                                          (9.62, 12.76, 4.23, 5.67))),
    )
    for face, span, ground_openings, clerestory in elevations:
        _wall_course(m, p["cream"], face, span, (FLOOR, 4.03), ground_openings)
        _wall_course(m, p["cream"], face, span, (4.03, HEAD), clerestory)
        _panel(m, p["mint"], face, *span, 3.95, 4.045, -.012, .096)
        _panel(m, p["mint_high"], face, *span, 4.045, 4.101, -.024, .100)
        for opening in clerestory:
            _window(m, p, face, opening, ceil((opening[1] - opening[0]) / 1.06), (5.08,))
    for face, openings in ((EAST_FACE, lobby), (WEST_FACE, west), (BACK_FACE, rear[1:])):
        for opening in openings:
            door = opening[2] == FLOOR
            _window(m, p, face, opening, 2 if door else ceil((opening[1] - opening[0]) / 1.05),
                    (1.85,) if not door else (), door)

    for mat, inset, y0, y1 in (("cap", 0, 2.66, 2.75), ("mint", .024, 2.75, 2.97),
                                ("cap", -.028, 2.97, 3.065)):
        canopy = _rounded_rect(14.03 + inset, 15.85 - inset, .27 + inset, 5.23 - inset, .39)
        m.prism(p[mat], canopy, y0, y1)
    for z in (1.01, 4.47):
        m.box(p["lamp"], (14.98, 2.647, z), (.48, .035, .16))
    m.sign("VISITORS", (15.841, 2.861, 2.76), 1.82, .166, -90, "#294f46")
    for z in (1.65, 3.94):
        m.box(p["aluminum"], (14.342, 1.77, z), (.085, .42, .105))
    landing = [(14.26, 1.43), (15.56, 1.43), (15.74, 1.65), (15.74, 3.93),
               (15.56, 4.15), (14.26, 4.15)]
    m.prism(p["cap"], landing, .092, .149)

    for face, a, b, low, high in ((EAST_FACE, 6.49, 8.19, 1.30, 2.55),
                                   (WEST_FACE, 3.16, 4.76, 5.94, 6.29),
                                   (BACK_FACE, 3.84, 6.38, 4.42, 5.52)):
        _louver(m, p, face, a, b, low, high)
    _panel(m, p["enamel"], BACK_FACE, -5.97, -.82, .31, 3.73, -.31, -.195)
    for j in range(22):
        y = .37 + .15*j
        _panel(m, p["frame"], BACK_FACE, -5.96, -.83, y, y + .037, -.198, -.167)
    for u in (-6.10, -.69):
        _panel(m, p["iron"], BACK_FACE, u - .08, u + .08, .31, 3.84, -.32, .076)
        _panel(m, p["iron"], BACK_FACE, u - .21, u + .21, .29, .62, .09, .25)
    _panel(m, p["cap"], BACK_FACE, -6.15, -.64, .092, .301, -.07, .79)
    _panel(m, p["enamel"], BACK_FACE, -6.48, -.31, 3.80, 4.04, -.03, .89)
    m.sign("SHIPPING", (3.40, 3.935, BACK + .902), 2.30, .145, 180)
    _panel(m, p["mint"], WEST_FACE, -.07, 1.95, 2.59, 2.76, -.04, .50)
    for x, z in ((-13.84, BACK + .10), (EAST + .09, 8.63)):
        m.cyl(p["weld"], (x, 4.05, z), .071, 7.90, 12)
        for y in (1.04, 3.19, 5.98, 7.65):
            m.cyl(p["frame"], (x, y, z), .091, .065, 12)


def _lathe(m, mat, x, z, profile, sides=32):
    circle = [(cos(tau*i/sides), sin(tau*i/sides)) for i in range(sides)]
    rings, normals = [], []
    for j, (y, r) in enumerate(profile):
        below, above = profile[max(j - 1, 0)], profile[min(j + 1, len(profile) - 1)]
        dy, dr = above[0] - below[0], below[1] - above[1]
        rings.append([(x + r*c, y, z + r*s) for c, s in circle])
        normals.append([normalized((dy*c, dr, dy*s)) for c, s in circle])
    for i in range(sides):
        j = i - 1
        m.tri(mat, (x, profile[0][0], z), rings[0][j], rings[0][i])
        m.tri(mat, (x, profile[-1][0], z), rings[-1][i], rings[-1][j])
        for n in range(len(rings) - 1):
            m._face(mat, (rings[n][j], rings[n + 1][j], rings[n + 1][i], rings[n][i]),
                    normals=(normals[n][j], normals[n + 1][j], normals[n + 1][i], normals[n][i]))


def _pipe(m, mat, path, radius, sides=14, reference=(0, 1, 0)):
    rings, normals = [], []
    for j, center in enumerate(path):
        along = normalized(subtract(path[min(j + 1, len(path) - 1)], path[max(j - 1, 0)]))
        right = normalized(cross(reference, along))
        up = cross(along, right)
        spokes = [tuple(u*cos(a) + v*sin(a) for u, v in zip(right, up))
                  for a in (tau*i/sides for i in range(sides))]
        rings.append([tuple(x + radius*u for x, u in zip(center, spoke)) for spoke in spokes])
        normals.append(spokes)
    for i in range(sides):
        j = (i + 1) % sides
        m.tri(mat, path[0], rings[0][j], rings[0][i])
        m.tri(mat, path[-1], rings[-1][i], rings[-1][j])
        for n in range(len(rings) - 1):
            m._face(mat, (rings[n][i], rings[n][j], rings[n + 1][j], rings[n + 1][i]),
                    normals=(normals[n][i], normals[n][j], normals[n + 1][j], normals[n + 1][i]))


def _rail(m, mat, a, b, height=1.01):
    def lift(point, h):
        return point[0], point[1] + h, point[2]

    count = ceil(dist(a, b) / 1.37)
    for j in range(count + 1):
        foot = tuple(u + (v - u)*j/count for u, v in zip(a, b))
        m.beam(mat, foot, lift(foot, height), .052)
    for h in (.48, height):
        m.beam(mat, lift(a, h), lift(b, h), .051 if h < height else .064)


def _kettles(m, p):
    profile = ((.59, .40), (.68, .69), (.83, 1.08), (1.04, 1.38), (1.31, 1.53),
               (1.58, 1.59), (2.07, 1.59), (2.39, 1.51), (2.65, 1.35), (2.88, 1.11),
               (3.09, .80), (3.27, .56), (3.48, .416), (3.70, .353), (5.38, .353))
    for x, z, scale in KETTLES:
        _lathe(m, p["copper"], x, z, [(y, r*scale) for y, r in profile], 40)
        for y, r, h in ((1.58, 1.597, .095), (2.064, 1.599, .073), (3.72, .367, .105), (5.25, .389, .096)):
            m.cyl(p["copper_band"], (x, y, z), r*scale, h, 40)
        for dx in (-.87, .87):
            for dz in (-.70, .70):
                m.box(p["iron"], (x + dx, FLOOR + .027, z + dz), (.48, .054, .45))
                m.beam(p["enamel"], (x + dx, FLOOR + .055, z + dz),
                       (x + dx*.82, 1.13, z + dz*.82), .185, .231)
        bend = [(x, 5.36, z)] + [(x, 5.39 + .49*sin(t), z + .49*(1 - cos(t)))
                                for t in (pi*i/16 for i in range(9))] + [(x, 5.88, -1.96)]
        _pipe(m, p["copper"], bend, .353*scale, 24, (1, 0, 0))
        _pipe(m, p["weld"], [(x, 5.88, -2.04), (x, 5.88, -1.91)], .397, 22)
        _pipe(m, p["bronze"], [(x + .70, 1.43, z - 1.16), (x + .70, 1.43, z - 1.61)], .174, 18)
        _pipe(m, p["copper_band"], [(x + .70, 1.43, z - 1.61), (x + .70, 1.43, z - 1.67)], .204, 20)
        _pipe(m, p["steel"], [(x - .93, 1.83, z - 1.22), (x - .93, 1.83, z - 1.56)], .139, 20)
        _pipe(m, p["cap"], [(x - .93, 1.83, z - 1.56), (x - .93, 1.83, z - 1.58)], .106, 20)
        m.beam(p["red"], (x - .93, 1.83, z - 1.588), (x - .97, 1.895, z - 1.588), .013)
        m.box(p["enamel"], (x + .98, .42, z - 1.50), (.48, .52, .36))
        m.box(p["aluminum"], (x + .98, .69, z - 1.50), (.52, .088, .40))
    _pipe(m, p["steel"], [(-3.05, 5.88, -1.96), (11.41, 5.88, -1.96)], .26, 24)
    for x in (-2.72, 1.68, 6.71, 10.92):
        _pipe(m, p["weld"], [(x - .058, 5.88, -1.96), (x + .058, 5.88, -1.96)], .289, 22)
        m.beam(p["iron"], (x, 6.14, -1.96), (x, 7.82, -1.96), .064)


def _process_hall(m, p):
    m.box(p["inside"], (4.24, 3.98, 1.88), (16.15, 7.652, .22))
    m.box(p["mint"], (4.24, .615, 1.752), (16.14, .92, .05))
    m.box(p["enamel"], (4.24, 1.103, 1.721), (16.14, .068, .06))
    m.box(p["inside"], (-4.105, 3.98, -2.13), (.27, 7.652, 7.86))
    m.box(p["inside"], (12.27, 3.98, 4.75), (.19, 7.652, 5.74))
    for x in (-2.80, .83, 4.46, 8.08, 11.66):
        m.box(p["mint_high"], (x, 3.85, 1.681), (.21, 7.38, .18))
    for x in (-1.47, 7.53):
        m.box(p["enamel"], (x, 1.31, 1.716), (1.30, 2.31, .092))
        m.box(p["frame"], (x, 1.94, 1.653), (.46, .43, .047))
        m.box(p["aluminum"], (x + .46, 1.13, 1.64), (.134, .068, .062))
    for y, radius, mat in ((3.83, .079, "steel"), (4.11, .047, "bronze")):
        _pipe(m, p[mat], [(-3.76, y, 1.41), (12.10, y, 1.41)], radius)
        for x in (-2.85, .81, 4.44, 8.06, 11.63):
            m.box(p["iron"], (x, y, 1.51), (.14, .14, .257))
    for x in (2.03, 5.92, 10.11):
        _pipe(m, p["steel"], [(x, 3.84, 1.41), (x, 1.13, 1.41)], .053, reference=(0, 0, 1))
        m.box(p["frame"], (x, 1.57, 1.62), (.35, .63, .30))
        m.box(p["aluminum"], (x, 1.57, 1.457), (.26, .53, .032))
        m.cyl(p["red"], (x + .059, 1.39, 1.433), .024, .053, 10)
    m.box(p["inside"], (13.19, 3.09, 5.70), (2.01, .22, 6.30))
    m.box(p["enamel"], (12.87, .63, 3.74), (.60, .95, 1.69))
    m.box(p["cap"], (12.87, 1.148, 3.74), (.77, .086, 1.82))
    m.box(p["wood"], (13.86, .60, 5.73), (.53, .10, 1.49))
    for z in (5.17, 6.29):
        m.box(p["enamel"], (13.86, .351, z), (.42, .40, .09))

    deck = 2.24
    m.box(p["iron"], (5.69, deck - .075, -.24), (11.69, .15, 1.25))
    for x in (.12, 3.05, 6.35, 9.22, 11.33):
        m.box(p["enamel"], (x, (FLOOR + deck) / 2, .30), (.17, deck - FLOOR, .17))
    _rail(m, p["yellow"], (-.15, deck, -.84), (11.50, deck, -.84))
    _rail(m, p["yellow"], (11.50, deck, -.84), (11.50, deck, .36))
    for i in range(12):
        step_y = FLOOR + (deck - FLOOR)*(i + 1)/12
        m.box(p["weld"], (-3.40 + .275*i, step_y - .038, -.24), (.29, .076, 1.10))
    for z in (-.77, .29):
        m.beam(p["iron"], (-3.60, .16, z), (-.12, 2.11, z), .108, .17)
        _rail(m, p["yellow"], (-3.46, .34, z), (-.16, deck, z), .94)

    for x, z in ((2.20, .87), (5.69, .85), (10.08, .92)):
        m.box(p["enamel"], (x, .565, z), (1.54, .82, .67))
        m.box(p["steel"], (x, 1.027, z), (1.68, .106, .74))
        for dx in (-.59, .59):
            m.cyl(p["bronze"], (x + dx, 1.202, z), .08, .247, 12)
    m.box(p["steel"], (5.93, 1.147, .383), (9.19, .095, .33))
    for i in range(19):
        x = 1.93 + i*.256
        for z in (.32, .48):
            m.cyl(p["bottle"], (x, 1.276, z), .049, .163, 9, .044)
            m.cyl(p["bottle"], (x, 1.38, z), .044, .045, 9, .021)
            m.cyl(p["cap"], (x, 1.416, z), .026, .028, 9)
    for x, z, stack in ((-.10, .61, 2), (10.79, -.83, 1), (10.55, -1.91, 2)):
        for j in range(stack):
            y = FLOOR + .17 + .33*j
            m.box(p["wood"], (x, y - .130, z), (.71, .070, .54))
            for dz in (-.250, .250):
                for dy in (-.083, .032, .141):
                    m.box(p["wood"], (x, y + dy, z + dz), (.72, .083, .045))
            for dx in (-.333, .333):
                m.box(p["wood"], (x + dx, y, z), (.043, .313, .48))

    for x in (-2.02, 2.92, 7.84, 12.02):
        m.box(p["mint_high"], (x, 7.55, -2.54), (.25, .47, 8.79))
    for x, y, z in LAMP_BARS:
        for dx in (-.60, .60):
            m.beam(p["iron"], (x + dx, y, z), (x + dx, 7.64, z), .043)
        m.box(p["frame"], (x, y + .06, z), (1.75, .16, .40))
        m.box(p["lamp"], (x, y - .037, z), (1.57, .055, .27))
        m.box(p["lamp"], (x, 6.605, .74), (1.76, .047, .22))


def _tanks(m, p):
    tank_z = -7.83
    profile = ((1.13, .27), (1.20, .62), (1.33, .935), (1.49, 1.17), (1.66, 1.276),
               (1.83, 1.294), (4.96, 1.294), (5.12, 1.263), (5.27, 1.126),
               (5.408, .866), (5.51, .536), (5.54, .28))
    for i, x in enumerate((-12.76, -9.54, -6.32), 1):
        m.box(p["cap"], (x, .183, tank_z), (2.64, .182, 2.68))
        _lathe(m, p["steel"], x, tank_z, profile, 36)
        for y in (1.86, 3.45, 4.89):
            m.cyl(p["weld"], (x, y, tank_z), 1.301, .042, 36)
        for dx in (-.79, .79):
            for dz in (-.74, .74):
                m.box(p["iron"], (x + dx, .293, tank_z + dz), (.353, .038, .327))
                m.box(p["steel"], (x + dx, .94, tank_z + dz), (.136, 1.287, .153))
            m.beam(p["weld"], (x + dx, .41, tank_z - .74), (x + dx, 1.44, tank_z + .74), .073)
        m.cyl(p["weld"], (x, 5.555, tank_z), .354, .102, 24)
        m.cyl(p["steel"], (x, 5.642, tank_z), .328, .075, 24, .287)
        m.cyl(p["iron"], (x, 5.74, tank_z), .074, .131, 12)
        m.cyl(p["red"], (x, 5.814, tank_z), .172, .031, 18)
        _pipe(m, p["weld"], [(x, 2.12, tank_z - 1.24), (x, 2.12, tank_z - 1.34)], .267, 24)
        _pipe(m, p["steel"], [(x, 2.12, tank_z - 1.34), (x, 2.12, tank_z - 1.38)], .213, 24)
        drain = [(x, 1.23, tank_z)] + [(x, 1.103 - .253*sin(t), tank_z - .253*(1 - cos(t)))
                                     for t in (pi*j/14 for j in range(8))] + [(x, .85, -9.11)]
        _pipe(m, p["steel"], drain, .114, 14, (1, 0, 0))
        _pipe(m, p["bronze"], [(x, .85, -8.90), (x, .85, -8.80)], .146, 16)
        m.cyl(p["bronze"], (x, 1.017, -8.85), .051, .19, 12)
        m.cyl(p["red"], (x, 1.123, -8.85), .125, .036, 16)
        m.box(p["enamel"], (x, 3.12, tank_z - 1.295), (.37, .255, .025))
        m.sign(f"0{i}", (x, 3.122, tank_z - 1.311), .27, .154)
    _pipe(m, p["weld"], [(-14.18, .85, -9.11), (-5.08, .85, -9.11)], .117, 18)
    for x in (-14.09, -11.20, -7.92, -5.13):
        m.box(p["iron"], (x, .471, -9.11), (.104, .759, .112))

    x0, x1, z0, z1, y = -14.52, -4.80, -6.92, -5.79, 5.47
    for z in (z0, z1):
        m.box(p["iron"], ((x0 + x1) / 2, y - .109, z), (x1 - x0, .19, .110))
    for i in range(66):
        x = x0 + .075 + .146*i
        m.box(p["weld"], (x, y - .025, (z0 + z1) / 2), (.092, .050, z1 - z0))
    for x in (-14.34, -11.11, -7.89, -4.93):
        m.beam(p["frame"], (x, y - .17, z0), (x, y - 1.02, z1), .111)
        m.box(p["enamel"], (x, y - .68, WING - .021), (.187, 1.14, .095))
    _rail(m, p["yellow"], (x0 + .73, y, z0), (x1, y, z0))
    _rail(m, p["yellow"], (x0, y, z1), (x0, y, z0))
    _rail(m, p["yellow"], (x1, y, z0), (x1, y, z1))
    for x in (x0 + .075, x0 + .665):
        m.beam(p["yellow"], (x, .29, z0 - .123), (x, y + 1.01, z0 - .123), .054)
        for h in (.37, 2.18, 3.89, 5.38):
            m.beam(p["iron"], (x, h, z0 - .127), (x, h, z0 + .18), .049)
    for j in range(18):
        h = .46 + .279*j
        m.beam(p["steel"], (x0 + .081, h, z0 - .126), (x0 + .661, h, z0 - .126), .041)


def _roof(m, p):
    for x, z, spring in ((4.86, -.96, 9.77), (7.27, -.83, 9.88)):
        radius = .80
        path = [(x, 8.25, z)] + [(x, spring + radius*sin(t), z + radius*(1 - cos(t)))
                                 for t in (pi*i/20 for i in range(21))] + [(x, 8.25, z + 2*radius)]
        _pipe(m, p["steel"], path, .371, 28, (1, 0, 0))
        for zz in (z, z + 2*radius):
            m.box(p["roof"], (x, 8.207, zz), (1.12, .174, 1.13))
            m.cyl(p["weld"], (x, 8.305, zz), .49, .115, 28)
            for y in (8.66, spring - .22):
                m.cyl(p["weld"], (x, y, zz), .394, .103, 24)
        m.beam(p["iron"], (x, 9.13, z + .31), (x, 9.13, z + 2*radius - .31), .101)
    for x, z, h in ((-9.17, 1.84, .89), (-4.84, 4.66, .72), (10.86, 5.08, .91)):
        m.box(p["weld"], (x, 8.25, z), (.78, .22, .71))
        m.cyl(p["steel"], (x, ROOF + h/2, z), .253, h, 20)
        m.cyl(p["weld"], (x, ROOF + h - .10, z), .369, .091, 24)
        m.cyl(p["steel"], (x, ROOF + h + .040, z), .376, .09, 24, .252)
    for x in (-10.58, -5.27, .05, 10.65):
        m.box(p["iron"], (x, ROOF + .016, 4.46), (.041, .031, 7.38))


def build(m):
    palette = _materials(m)
    _site(m, palette)
    _shell(m, palette)
    _side_walls(m, palette)
    _kettles(m, palette)
    _process_hall(m, palette)
    _tanks(m, palette)
    _roof(m, palette)
