"""Double-sided vitreous-enamel walking map for the Aster Avenue stop."""

from math import cos, hypot, pi, sin, tau


TITLE = "Пешеходный указатель Aster"
CATEGORY = "Транспорт и навигация"

COLLIDERS = [
    ((0, .051, 0), (.862, .102, .392), 0),
    ((-.29, .273, 0), (.125, .342, .120), 0),
    ((.29, .273, 0), (.125, .342, .120), 0),
    ((0, .500, 0), (.766, .112, .147), 0),
    ((0, 1.475, 0), (.912, 1.838, .176), 0),
    ((0, 2.410, 0), (.858, .034, .189), 0),
]

SHORE = [(-360, -1159), (-290, -1172), (-210, -1188), (-135, -1205),
         (-60, -1222), (20, -1239), (110, -1258), (190, -1272),
         (280, -1284), (370, -1290), (480, -1291)]
ESPLANADE = [(-360, -1071), (-300, -1068), (-60, -1057),
             (180, -1061), (410, -1078), (480, -1079)]
HERE = (116.5, -566.2)
GARDEN_ROUTE = [HERE, (113, -582), (113, -750), (85, -750),
                (85, -744), (77, -744), (74, -737)]
RAIL_ROUTE = [HERE, (119, -585), (111, -587), (-68, -587),
              (-68, -903), (-112, -903)]


def _rounded_plan(half_width, half_depth, radius):
    outline = []
    for i, (sx, sz) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        x, z = sx * (half_width - radius), sz * (half_depth - radius)
        for j in range(5):
            angle = (i + j / 4) * pi / 2
            outline.append((x + radius * cos(angle), z + radius * sin(angle)))
    return outline


def _plinth(m, stone, metal, ink):
    rings = []
    for y, w, d, radius in ((0, .418, .184, .041), (.012, .431, .196, .044),
                            (.073, .431, .196, .044), (.098, .408, .173, .037)):
        rings.append([(x, y, z) for x, z in _rounded_plan(w, d, radius)])
    for lower, upper in zip(rings, rings[1:]):
        for i in range(len(lower)):
            m.quad(stone, lower[i - 1], upper[i - 1], upper[i], lower[i])
    for i in range(len(rings[0])):
        m.tri(stone, (0, 0, 0), rings[0][i - 1], rings[0][i])
        m.tri(stone, (0, .098, 0), rings[-1][i], rings[-1][i - 1])
    for x in (-.29, .29):
        plate = [(x + u, v) for u, v in _rounded_plan(.091, .124, .016)]
        m.prism(metal, plate, .098, .109)
        for dx in (-.060, .060):
            for z in (-.088, .088):
                m.cyl(ink, (x + dx, .1105, z), .012, .003, 10)
                m.cyl(metal, (x + dx, .117, z), .009, .010, 6)


def _cabinet(m, ink, sea, metal, paper):
    for side in (-1, 1):
        # Cast legs flare toward the cabinet and keep the centre clear at ankle height.
        leg = [(.235, .109), (.345, .109), (.352, .175), (.371, .385),
               (.409, .482), (.414, .546), (.194, .546), (.205, .471),
               (.244, .421), (.250, .358)]
        m.profile(sea, [(side * x, y) for x, y in leg], -.063, .063)

    shell = [(-.351, .444), (.351, .444), (.403, .477), (.442, .532),
             (.456, .598), (.456, 2.323), (.444, 2.363), (.412, 2.394),
             (.358, 2.408), (-.358, 2.408), (-.412, 2.394), (-.444, 2.363),
             (-.456, 2.323), (-.456, .598), (-.442, .532), (-.403, .477)]
    m.profile(ink, shell, -.069, .069)
    for side in (-1, 1):
        # Rolled edge channels shield the panel corners on both faces.
        cheek = [(.425, .562), (.449, .579), (.458, .629), (.458, 2.306),
                 (.450, 2.339), (.428, 2.359), (.421, 2.326), (.421, .620)]
        edge = [(side * x, y) for x, y in cheek]
        for near, far in ((-.089, -.005), (.005, .089)):
            m.profile(sea, edge, near, far)
        for y in (.607, 2.315):
            m.box(metal, (side * .448, y, 0), (.020, .013, .174))

    return_plate = [(-.394, .703), (.394, .703), (.421, .735), (.421, 2.301),
                    (.404, 2.335), (.367, 2.353), (-.367, 2.353),
                    (-.404, 2.335), (-.421, 2.301), (-.421, .735)]
    face_plate = [(x * .978, 1.531 + (y - 1.531) * .989) for x, y in return_plate]
    chart = [(-.390, 1.096), (.390, 1.096), (.399, 1.105), (.399, 2.074),
             (.390, 2.083), (-.390, 2.083), (-.399, 2.074), (-.399, 1.105)]
    for side in (-1, 1):
        def skin(mat, outline, start, end):
            low, high = sorted((side * start, side * end))
            m.profile(mat, outline, low, high)

        skin(metal, return_plate, .068, .075)
        skin(ink, face_plate, .074, .078)
        skin(paper, chart, .0775, .081)

    # Folded rain cap and projecting drip edge. The reveal stays visible at the ends.
    brow = [(-.452, 2.320), (-.466, 2.340), (-.456, 2.370), (-.424, 2.400),
            (-.377, 2.417), (.377, 2.417), (.424, 2.400), (.456, 2.370),
            (.466, 2.340), (.452, 2.320), (.432, 2.351), (.407, 2.373),
            (.365, 2.387), (-.365, 2.387), (-.407, 2.373), (-.432, 2.351)]
    m.profile(metal, brow, -.097, .097)
    lid = [(-.453, 2.363), (-.426, 2.393), (-.381, 2.419), (-.341, 2.431),
           (.341, 2.431), (.381, 2.419), (.426, 2.393), (.453, 2.363),
           (.419, 2.385), (.370, 2.402), (-.370, 2.402), (-.419, 2.385)]
    m.profile(sea, lid, -.090, .090)


def _lettering_plate(m, name, color, labels, size):
    """Pack a single-colour group of inscriptions into one native sign texture."""
    from PIL import Image, ImageDraw, ImageFont

    font = ImageFont.load_default(size=size)
    draw = ImageDraw.Draw(Image.new("L", (1, 1)))

    def bounds(text):
        return draw.textbbox((0, 0), text, font=font, stroke_width=1)

    rows = "\n\n".join(labels)
    left, top, right, bottom = bounds(rows)
    pad = 7
    width, height = right - left + 2 * pad, bottom - top + 2 * pad
    row_step = bounds("H\n\nH")[3] - bounds("H")[3]
    material = m.mat(name, color, .57, emission=.10)
    m.lettering[material] = (rows, font, (left, top, right, bottom), pad)
    sections = {}
    for i, label in enumerate(labels):
        a, b, c, d = bounds(label)
        x0, x1 = a - left + pad - 3, c - left + pad + 3
        y0, y1 = b - top + pad + i * row_step - 3, d - top + pad + i * row_step + 3
        sections[label] = (material, (x1 - x0) / (y1 - y0),
                           x0 / width, y0 / height, x1 / width, y1 / height)
    return sections


class EnamelFace:
    """Local U runs to the reader's right on either side of the cabinet."""

    def __init__(self, model, side, lettering):
        self.m = model
        self.side = side
        self.lettering = lettering

    def fill(self, ink, shape, depth):
        # Convex print patches. The north-up artwork keeps its handedness on the rear.
        area = sum(shape[i - 1][0] * p[1] - p[0] * shape[i - 1][1]
                   for i, p in enumerate(shape))
        if area < 0:
            shape = list(reversed(shape))
        points = [(self.side * u, y, self.side * depth) for u, y in shape]
        if len(points) == 4:
            self.m.quad(ink, *points)
        else:
            for i in range(1, len(points) - 1):
                self.m.tri(ink, points[0], points[i], points[i + 1])

    def rect(self, ink, u0, y0, u1, y1, depth):
        self.fill(ink, [(u0, y0), (u1, y0), (u1, y1), (u0, y1)], depth)

    def disc(self, ink, u, y, radius, depth, sides=18):
        self.fill(ink, [(u + radius * cos(i * tau / sides), y + radius * sin(i * tau / sides))
                        for i in range(sides)], depth)

    def line(self, ink, points, width, depth):
        normals = []
        for (u, y), (v, h) in zip(points, points[1:]):
            length = hypot(v - u, h - y)
            normals.append(((y - h) / length, (v - u) / length))
        edges = []
        for i, (u, y) in enumerate(points):
            a, b = normals[max(0, i - 1)], normals[min(i, len(normals) - 1)]
            factor = width * .5 / (1 + a[0] * b[0] + a[1] * b[1])
            du, dy = (a[0] + b[0]) * factor, (a[1] + b[1]) * factor
            edges.append(((u + du, y + dy), (u - du, y - dy)))
        for (a, b), (c, d) in zip(edges, edges[1:]):
            self.fill(ink, [a, b, d, c], depth)

    def text(self, value, u, y, width, height, depth, angle=0, align=0):
        mat, aspect, u0, v0, u1, v1 = self.lettering[value]
        height = min(height, width / aspect)
        width = height * aspect
        corners = []
        for dx, dy in ((-.5, -.5), (.5, -.5), (.5, .5), (-.5, .5)):
            x, h = (dx - align * .5) * width, dy * height
            corners.append((self.side * (u + x * cos(angle) - h * sin(angle)),
                            y + x * sin(angle) + h * cos(angle), self.side * depth))
        self.m._face(mat, corners, [(u0, v1), (u1, v1), (u1, v0), (u0, v0)])


def _map(x, z):
    """Metres from the city plan, with true north upward at 1:1111."""
    return .00090 * (x - 60.0), 1.124 + .00090 * (-z - 438.0)


def _street_blocks(face, mineral):
    # Ocean, Paloma, Pacific and Cypress cross Bay Laurel, Market, Aster, Coral and Bixby.
    xs = [-360, -220, -60, 100, 260, 420, 480]
    zs = [-920, -760, -600, -440]
    for column, (west, east) in enumerate(zip(xs, xs[1:])):
        for row, (north, south) in enumerate(zip(zs, zs[1:])):
            a = west + (0 if column == 0 else 12 if west == 100 else 7)
            b = east - (0 if column == len(xs) - 2 else 12 if east == 100 else 7)
            c, d = north + (12 if north in (-920, -600) else 7), south - (12 if south == -600 else 7)
            u0, y0 = _map(a, d)
            u1, y1 = _map(b, c)
            face.fill(mineral, [(u0, y0 + .006), (u0 + .006, y0), (u1, y0),
                                (u1, y1 - .007), (u1 - .007, y1), (u0, y1)], .0818)


def _leaf(face, ground, ink, u, y, scale, depth):
    def shift(points):
        return [(u + x * scale, y + h * scale) for x, h in points]

    face.fill(ground, shift([(-.64, -.52), (-.70, .05), (-.46, .52), (.08, .73),
                             (.75, .76), (.66, .16), (.39, -.36), (-.12, -.62)]), depth)
    face.line(ink, shift([(-.80, -.78), (-.26, -.28), (.22, .17), (.49, .47)]),
              .10 * scale, depth + .0006)


def _train(face, field, body, u, y, size, depth):
    def rect(ink, x, a, w, h, layer):
        face.rect(ink, u + x * size, y + a * size, u + (x + w) * size,
                  y + (a + h) * size, layer)

    hull = [(-.70, -.32), (-.70, .43), (-.49, .68), (.49, .68),
            (.70, .43), (.70, -.32), (.49, -.55), (-.49, -.55)]
    face.fill(body, [(u + x * size, y + a * size) for x, a in hull], depth)
    rect(field, -.46, .02, .92, .36, depth + .0006)
    for x in (-.40, .40):
        face.disc(field, u + x * size, y - .25 * size, .095 * size, depth + .0006, 8)
    for direction in (-1, 1):
        face.line(body, [(u + direction * .39 * size, y - .49 * size),
                         (u + direction * .69 * size, y - .80 * size)],
                  .13 * size, depth)


def _coast(face, ink, paper, sea, mineral):
    for (x0, z0), (x1, z1) in zip(SHORE, SHORE[1:]):
        face.fill(sea, [_map(x0, z0), _map(x1, z1), _map(x1, -1478), _map(x0, -1478)], .0818)
    # The Paloma pier's deck, hammerhead and two viewing bays meet the real waterfront.
    face.line(ink, [_map(-60, -1057), _map(-60, -1433)], .012, .0827)
    face.line(ink, [_map(-85, -1433), _map(-35, -1433)], .021, .0827)
    for side, z in ((1, -1129), (-1, -1225), (1, -1321), (-1, -1393)):
        u, y = _map(-60 + side * 8, z)
        face.rect(ink, u - .004, y - .006, u + .004, y + .006, .0827)
    face.line(mineral, [_map(*p) for p in ESPLANADE], .010, .0827)
    face.line(mineral, [_map(-60, -920), _map(-60, -1057)], .011, .0827)
    # Ocean Terrace hotels stop at the entrance to the pier-side market.
    for i in range(12, 27):
        x = -1046 + 58 * i
        if abs(x + 60) < 70:
            continue
        variant = (i * 5 + 2) % 6
        z = -954 if i % 4 < 3 else -971
        hw, hd = 13.5 + .8 * variant, 12 + 1.3 * (variant % 3)
        face.fill(mineral, [_map(max(-360, x - hw), z - hd), _map(x + hw, z - hd),
                            _map(x + hw, z + hd), _map(max(-360, x - hw), z + hd)], .0818)
    for outline, mat in ((((-119, -1049), (-5, -1049), (-5, -981), (-119, -981)), mineral),
                         (((275, -1126), (396, -1126), (405, -1117), (405, -1092),
                           (281, -1092), (275, -1098)), sea)):
        face.fill(mat, [_map(*p) for p in outline], .0818)
    face.line(paper, [_map(*p) for p in ((-60, -985), (-60, -1035), (-60, -1051))], .006, .0831)
    face.line(mineral, [_map(*p) for p in ((78, -1021), (65, -1035), (31, -1046),
                                          (-39, -1046), (-60, -1053))], .0045, .0827)
    face.text("PALOMA PIER", -.073, 2.019, .145, .017, .084, align=-1)
    face.text("ESPLANADE", -.254, 1.711, .120, .015, .084)
    for x, z in ((-284, -1297), (38, -1393), (290, -1340)):
        u, y = _map(x, z)
        face.line(paper, [(u - .029, y), (u - .018, y - .003), (u - .006, y - .003),
                          (u + .006, y + .002), (u + .017, y + .002), (u + .030, y)],
                  .0024, .0827)


def _compass(face, ink, paper):
    u, y = .329, 1.998
    face.disc(paper, u, y, .032, .0834, 24)
    face.fill(ink, [(u, y + .022), (u - .011, y - .014), (u, y - .007)], .0842)
    face.line(ink, [(u, y + .022), (u + .011, y - .014), (u, y - .007)], .002, .0842)
    face.line(ink, [(u - .006, y + .040), (u - .006, y + .051),
                    (u + .006, y + .040), (u + .006, y + .051)], .0026, .0842)


def _walking_map(face, ink, paper, mineral, sea, orange):
    _street_blocks(face, mineral)
    _coast(face, ink, paper, sea, mineral)
    _compass(face, ink, paper)
    garden = [(-6, -687), (37, -678), (70, -692), (83, -716), (83, -743),
              (59, -749), (24, -736), (-6, -712)]
    face.fill(sea, [_map(*p) for p in garden], .0827)
    face.line(sea, [_map(-360, -920), _map(480, -920)], .012, .0831)
    face.line(ink, [_map(*p) for p in RAIL_ROUTE], .0073, .0839)
    face.line(orange, [_map(*p) for p in GARDEN_ROUTE], .008, .0846)
    for p, direction, color in (((113, -657), (0, 1), orange),
                                ((-68, -800), (0, 1), ink), ((27, -587), (-1, 0), ink)):
        u, y = _map(*p)
        a, b = direction
        face.fill(color, [(u + .011 * a, y + .011 * b),
                          (u - .006 * a - .009 * b, y - .006 * b + .009 * a),
                          (u - .006 * a + .009 * b, y - .006 * b - .009 * a)], .0854)
    u, y = _map(-94, -917)
    face.disc(ink, u, y, .025, .0854)
    _train(face, ink, paper, u, y, .024, .0859)
    u, y = _map(63, -728)
    face.disc(orange, u, y, .020, .0854)
    _leaf(face, ink, paper, u, y, .019, .0859)

    for z, street in ((-920, "OCEAN AVE"), (-760, "PALOMA ST"), (-600, "PACIFIC AVE")):
        u, y = _map(304, z)
        face.rect(paper, u - .068, y - .012, u + .068, y + .012, .084)
        face.text(street, u, y, .123, .0155, .085)
    face.text("MARKET ST", -.133, 1.486, .111, .014, .085, angle=pi / 2)
    for i, color in enumerate((ink, mineral)):
        face.rect(color, -.369 + i * .045, 1.109, -.324 + i * .045, 1.114, .0834)
    face.text("100 m", -.271, 1.112, .049, .013, .084, align=-1)

    u, y = _map(*HERE)
    face.disc(ink, u, y, .018, .086, 24)
    face.disc(paper, u, y, .013, .0866, 20)
    face.disc(orange, u, y, .008, .0872, 16)
    face.line(ink, [(u + .012, y - .012), (u + .033, y - .032), (u + .051, y - .032)],
              .0036, .0854)
    start = u + .047
    face.fill(ink, [(start, y - .032), (start + .012, y - .051), (start + .173, y - .051),
                    (start + .180, y - .044), (start + .180, y - .020),
                    (start + .173, y - .013), (start + .012, y - .013)], .0859)
    face.text("YOU ARE HERE", start + .095, y - .032, .147, .0215, .087)


def _face_details(face, ink, paper, sea, orange, metal):
    u, y = -.304, 2.214
    face.disc(orange, u, y, .074, .0793, 32)
    face.rect(ink, u - .008, y - .040, u + .009, y + .010, .0803)
    face.rect(ink, u - .015, y - .041, u + .016, y - .034, .0803)
    face.disc(ink, u, y + .030, .011, .0803, 14)
    face.text("ASTER AVE", .078, y, .545, .109, .0806)
    face.rect(sea, -.391, 2.104, .391, 2.111, .0794)

    for y, color, label, distance in ((1.009, orange, "Aster Garden", "230 m"),
                                      (.850, sea, "Ocean Line", "570 m")):
        face.disc(color, -.311, y, .052, .0794, 24)
        if color == orange:
            _leaf(face, ink, paper, -.311, y, .044, .0801)
        else:
            _train(face, sea, ink, -.311, y, .045, .0801)
        face.text(label, -.216, y, .369, .056, .0812, align=-1)
        face.text(distance, .358, y, .154, .041, .0812, align=1)
    face.rect(metal, -.367, .929, .368, .932, .0794)

    # Bottom service cover is reachable below the walking map. A real lock has a slotted face.
    m, side = face.m, face.side
    service = [(-.350, .485), (.350, .485), (.387, .523), (.387, .652),
               (.369, .681), (-.369, .681), (-.387, .652), (-.387, .523)]
    low, high = sorted((side * .068, side * .073))
    m.profile(sea, service, low, high)
    for i in range(5):
        x = -.278 + i * .039
        face.fill(ink, [(x, .545), (x + .011, .545), (x + .027, .603), (x + .016, .603)], .074)
    face.disc(metal, .304, .578, .013, .074, 14)
    face.line(ink, [(.299, .574), (.308, .582)], .0026, .0748)
    for x in (-.401, .401):
        for y in (.746, 2.307):
            face.disc(metal, x, y, .0056, .0789, 8)


def build(m):
    ink = m.mat("Deep tide enamel", "#214651", .48, .23)
    sea = m.mat("Sea glass enamel", "#74aa9e", .50, .14)
    paper = m.mat("Ivory porcelain", "#f0e9ce", .60, .06)
    mineral = m.mat("Warm mineral grey", "#c1c4b1", .73, .04)
    metal = m.mat("Bead blasted bronze", "#ad9675", .44, .68)
    orange = m.mat("Persimmon enamel", "#e79a54", .50, .12)
    lettering = _lettering_plate(m, "Map lettering", "#22454a",
                                 ["PALOMA PIER", "ESPLANADE", "OCEAN AVE", "PALOMA ST",
                                  "PACIFIC AVE", "MARKET ST", "100 m"], 64)
    lettering.update(_lettering_plate(m, "Directory lettering", "#fff3d8",
                                      ["ASTER AVE", "YOU ARE HERE", "Aster Garden", "230 m",
                                       "Ocean Line", "570 m"], 96))
    _plinth(m, mineral, metal, ink)
    _cabinet(m, ink, sea, metal, paper)
    for side in (-1, 1):
        face = EnamelFace(m, side, lettering)
        _walking_map(face, ink, paper, mineral, sea, orange)
        _face_details(face, ink, paper, sea, orange, metal)
