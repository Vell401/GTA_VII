"""Ground-level Ocean Line ticket machine. The passenger stands on the -Z side."""

from math import cos, pi, sin, tau

from architecture.geometry import polygon


TITLE = "Билетный автомат Ocean Line"
CATEGORY = "Транспорт и навигация"

TRAY_Y, TRAY_Z, TRAY_BACK_Z = .838, -.257, -.067
DESK_Z, NOTES_U, NOTES_Y = -.288, -.139, 1.069
SILL_Y, BROW_Y, SCREEN_SLOPE = 1.162, 1.654, .25
GRIP_X, GRIP_Z = .320, -.357

COLLIDERS = [
    ((0, .027, 0), (.868, .054, .568), 0),
    ((0, .088, .004), (.674, .068, .380), 0),
    ((0, .404, .004), (.728, .564, .424), 0),
    ((0, .725, -.005), (.767, .078, .465), 0),
    # Leave the collection pocket open up to its rear wall.
    ((0, TRAY_Y, .0885), (.786, .148, .311), 0),
    ((-.314, TRAY_Y, -.162), (.158, .148, .190), 0),
    ((.314, TRAY_Y, -.162), (.158, .148, .190), 0),
    ((0, 1.037, -.019), (.786, .250, .526), 0),
    ((0, 1.244, -.012), (.786, .164, .512), 0),
    ((0, 1.408, .0085), (.786, .164, .471), 0),
    ((0, 1.572, .029), (.786, .164, .430), 0),
    ((0, 1.7435, .0395), (.786, .179, .409), 0),
    ((0, 1.862, -.024), (.846, .058, .572), 0),
    ((-GRIP_X, .969, GRIP_Z), (.026, .275, .026), 0),
    ((GRIP_X, .969, GRIP_Z), (.026, .275, .026), 0),
]


def _rounded(x, y, w, h, r):
    outline = []
    for i, (sx, sy) in enumerate(((1, -1), (1, 1), (-1, 1), (-1, -1))):
        cx, cy = x + sx * (w / 2 - r), y + sy * (h / 2 - r)
        for j in range(4):
            angle = (i - 1 + j / 3) * pi / 2
            outline.append((cx + r * cos(angle), cy + r * sin(angle)))
    return outline


def _front(u, y, z):
    # u increases to the passenger's right.
    return -u, y, z


def _screen(u, y, offset):
    return -u, y, DESK_Z + (y - SILL_Y) * SCREEN_SLOPE - offset


def _ring(place, u, y, w, h, r, depth):
    return [place(x, v, depth) for x, v in _rounded(u, y, w, h, r)]


def _band(m, mat, first, second):
    for i in range(len(first)):
        m.quad(mat, first[i-1], first[i], second[i], second[i-1])


def _patch(m, mat, place, outline, depth):
    m._face(mat, [place(u, v, depth) for u, v in outline])


def _disc(m, mat, place, x, y, r, depth, sides=14):
    _patch(m, mat, place, [(x + r * cos(i * tau / sides), y + r * sin(i * tau / sides))
                           for i in range(sides)], depth)


def _lettering(m):
    from PIL import Image, ImageDraw, ImageFont

    labels = ("TICKETS", "Ocean Line", "Sandpiper", "Paloma Pier", "Egrets Walk", "Basin Gate",
              "Single ride", "Day pass", "NOTES", "TAP", "COLLECT")
    font = ImageFont.load_default(size=56)
    draw = ImageDraw.Draw(Image.new("L", (1, 1)))

    def bbox(text):
        return draw.textbbox((0, 0), text, font=font, stroke_width=1)

    rows = "\n\n".join(labels)
    a, b, c, d = bbox(rows)
    stride = bbox("H\n\nH")[3] - bbox("H")[3]
    pad = 7
    width, height = c - a + 2 * pad, d - b + 2 * pad
    mat = m.mat("Ocean Line soft white legends", "#f7f3df", .53, emission=.18)
    m.lettering[mat] = (rows, font, (a, b, c, d), pad)
    atlas = {}
    for i, label in enumerate(labels):
        x0, y0, x1, y1 = bbox(label)
        x0, x1 = x0 - a + pad - 3, x1 - a + pad + 3
        y0, y1 = y0 - b + pad + i * stride - 3, y1 - b + pad + i * stride + 3
        atlas[label] = (mat, (x1 - x0) / (y1 - y0), x0 / width, y0 / height,
                        x1 / width, y1 / height)
    return atlas


def _label(m, atlas, text, place, u, y, w, h, depth):
    mat, aspect, u0, v0, u1, v1 = atlas[text]
    h = min(h, w / aspect)
    w = h * aspect
    points = [place(u + sx * w / 2, y + sy * h / 2, depth)
              for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    m._face(mat, points, ((u0, v1), (u1, v1), (u1, v0), (u0, v0)))


def _body_row(y, half_width, front, rear, cut, pitch=0):
    w = half_width
    outline = ((-w+cut, front), (w-cut, front), (w, front+cut), (w, rear-cut),
               (w-cut, rear), (-w+cut, rear), (-w, rear-cut), (-w, front+cut))
    return [(x, y - pitch * (z - front), z) for x, z in outline]


def _cabinet(m, enamel, ivory, ink, metal, amber):
    plate = _body_row(0, .434, -.284, .284, .033)
    corner = _body_row(.045, .434, -.284, .284, .033)
    sill = _body_row(.054, .424, -.274, .274, .030)
    m._face(ink, plate)
    _band(m, ink, corner, plate)
    _band(m, metal, sill, corner)
    m._face(metal, sill[::-1])
    m.prism(ink, _rounded(0, .004, .674, .380, .029), .054, .122)
    for x in (-.367, .367):
        for z in (-.221, .221):
            m.cyl(ink, (x, .0565, z), .017, .005, 12)
            m.cyl(metal, (x, .065, z), .0117, .012, 6)

    # Split the front sheet at the three rectangular cut-outs. The side folds
    # follow the same cross-sections as the projecting control deck.
    rows = ((.122, .337, -.184, .195, .027),
            (.177, .364, -.208, .216, .035), (.686, .364, -.208, .216, .035),
            (.728, .393, TRAY_Z, .244, .042), (.759, .393, TRAY_Z, .244, .042),
            (.917, .393, TRAY_Z, .244, .042), (.941, .393, TRAY_Z, .244, .042),
            (.966, .393, DESK_Z, .244, .042), (1.055, .393, DESK_Z, .244, .042),
            (1.083, .393, DESK_Z, .244, .042), (SILL_Y, .393, DESK_Z, .244, .042),
            (1.214, .393, _screen(0, 1.214, 0)[2], .244, .042),
            (1.602, .393, _screen(0, 1.602, 0)[2], .244, .042),
            (BROW_Y, .393, _screen(0, BROW_Y, 0)[2], .244, .042),
            (1.833, .393, _screen(0, BROW_Y, 0)[2], .244, .042))
    # In world X, the banknote slot is on the positive side.
    holes = {.759: (-.243, .243), 1.055: (-NOTES_U - .098, -NOTES_U + .098),
             1.214: (-.314, .314)}
    for a, b in zip(rows, rows[1:]):
        lo, hi = _body_row(*a), _body_row(*b)
        for i in range(1, 8):
            j = (i + 1) % 8
            m.quad(enamel, lo[i], hi[i], hi[j], lo[j])
        face = ivory if .728 <= a[0] < BROW_Y else enamel
        if a[0] in holes:
            left, right = holes[a[0]]
            m.quad(face, lo[0], hi[0], (left, b[0], b[2]), (left, a[0], a[2]))
            m.quad(face, (right, a[0], a[2]), (right, b[0], b[2]), hi[1], lo[1])
        else:
            m.quad(face, lo[0], hi[0], hi[1], lo[1])
    m._face(enamel, _body_row(*rows[0]))
    m._face(enamel, _body_row(*rows[-1])[::-1])

    # Rolled rain hood, turned under at the leading edge and pitched to the rear.
    roof = _body_row(1.834, .389, -.161, .240, .042)
    for mat, y, w, front, rear, c in (
            (ink, 1.846, .418, -.309, .260, .057),
            (metal, 1.851, .426, -.322, .267, .063),
            (amber, 1.861, .426, -.322, .267, .063),
            (enamel, 1.881, .426, -.322, .267, .063),
            (ivory, 1.899, .410, -.304, .253, .057)):
        ring = _body_row(y, w, front, rear, c, .042)
        _band(m, mat, ring, roof)
        roof = ring
    m._face(ivory, roof[::-1])


def _ticket_symbol(m, amber, ink):
    # A roll ticket with two half-round punches and a perforated stub.
    u, y, w, h, r = -.223, 1.751, .138, .081, .012
    l, rr, b, t = u-w/2, u+w/2, y-h/2, y+h/2
    ring = [(l+.008, b), (rr-.008, b), (rr, b+.008)]
    ring.extend((rr-r*cos(a*pi/12), y+r*sin(a*pi/12)) for a in range(-6, 7))
    ring.extend(((rr, t-.008), (rr-.008, t), (l+.008, t), (l, t-.008)))
    ring.extend((l+r*cos(a*pi/12), y+r*sin(a*pi/12)) for a in range(6, -7, -1))
    ring.append((l, b+.008))
    points, faces = polygon(ring)
    z = _screen(0, BROW_Y, 0)[2] - .0014
    for a, b, c in faces:
        m.tri(amber, *[_front(*points[i], z) for i in (a, b, c)])
    for dy in (-.024, -.008, .008, .024):
        _patch(m, ink, _front, _rounded(u+.024, y+dy, .004, .009, .0014), z-.0006)
    for dy in (-.010, .009):
        _patch(m, ink, _front, [(u-.040, y+dy-.004), (u-.007, y+dy-.004),
                                 (u+.001, y+dy+.004), (u-.032, y+dy+.004)], z-.0006)


def _display(m, ink, metal, glass, enamel, amber, opal, atlas):
    previous = _ring(_screen, 0, 1.408, .676, .445, .024, .0005)
    for mat, w, h, r, depth in ((metal, .663, .432, .022, .007),
                                (ink, .651, .423, .020, .013),
                                (ink, .616, .385, .014, .013),
                                (metal, .603, .372, .012, .008),
                                (ink, .586, .355, .009, -.009)):
        ring = _ring(_screen, 0, 1.408, w, h, r, depth)
        _band(m, mat, previous, ring)
        previous = ring
    m._face(glass, previous)
    pixels = -.0082
    _label(m, atlas, "Ocean Line", _screen, -.092, 1.532, .270, .051, pixels)
    # The local route has four stops, with terminal rings at the two ends.
    stops = ((-.213, "Sandpiper"), (-.071, "Paloma Pier"),
             (.071, "Egrets Walk"), (.213, "Basin Gate"))
    _patch(m, opal, _screen, _rounded(0, 1.449, .434, .009, .0034), pixels)
    for index, (u, station) in enumerate(stops):
        radius = .013 if index in (0, 3) else .009
        _disc(m, opal, _screen, u, 1.449, radius, pixels+.0003)
        _disc(m, glass, _screen, u, 1.449, radius*.46, pixels+.0006)
        _label(m, atlas, station, _screen, u, 1.411, .128, .020, pixels)
    for u, label in ((-.139, "Single ride"), (.139, "Day pass")):
        _patch(m, opal, _screen, _rounded(u, 1.308, .253, .087, .013), pixels)
        _patch(m, enamel, _screen, _rounded(u, 1.308, .247, .081, .010), pixels+.0003)
        _label(m, atlas, label, _screen, u-.013, 1.308, .173, .033, pixels+.0008)
        _patch(m, amber, _screen, [(u+.086, 1.296), (u+.099, 1.308), (u+.086, 1.320)],
               pixels+.0008)
    # An Ocean Line crest appears in the corner of the illuminated screen.
    for j in range(2):
        y = 1.524 + j*.017
        _patch(m, opal, _screen, [(.192, y), (.224, y), (.241, y+.010),
                                  (.209, y+.010)], pixels)
    _ticket_symbol(m, amber, ink)
    _label(m, atlas, "TICKETS", _front, .075, 1.750, .376, .092,
           _screen(0, BROW_Y, 0)[2]-.0015)


def _reader_and_slot(m, ink, metal, enamel, amber, opal, atlas):
    # A folded stainless inlet guides banknotes between two recessed roller lips.
    slot = _ring(_front, NOTES_U, NOTES_Y, .254, .092, .013, DESK_Z-.0008)
    for mat, w, h, r, z in ((metal, .243, .080, .011, -.302),
                            (metal, .189, .025, .009, -.302),
                            (ink, .179, .017, .005, -.275),
                            (ink, .175, .012, .004, -.257)):
        ring = _ring(_front, NOTES_U, NOTES_Y, w, h, r, z)
        _band(m, mat, slot, ring)
        slot = ring
    m._face(ink, slot)
    _patch(m, ink, _front, _rounded(NOTES_U, 1.003, .099, .032, .007), DESK_Z-.0011)
    _label(m, atlas, "NOTES", _front, NOTES_U, 1.003, .078, .018, DESK_Z-.0016)
    for delta in (-.084, .084):
        _patch(m, amber, _front, [(NOTES_U+delta-.009, 1.002), (NOTES_U+delta+.009, 1.002),
                                  (NOTES_U+delta, 1.017)], DESK_Z-.0011)

    u, y = .173, 1.058
    base = _ring(_front, u, y, .178, .154, .024, DESK_Z)
    for mat, w, h, r, z in ((enamel, .173, .149, .022, -.301),
                            (ink, .157, .134, .018, -.305)):
        ring = _ring(_front, u, y, w, h, r, z)
        _band(m, mat, base, ring)
        base = ring
    m._face(ink, base)
    _label(m, atlas, "TAP", _front, u, 1.017, .065, .019, -.3057)
    # Three arcs fan out from the card. Their negative space survives at arm's length.
    for radius in (.017, .028, .039):
        arc = []
        for j in range(11):
            a = -.94 + 1.88*j/10
            arc.append([_front(u-.012+r*cos(a), y+.014+r*sin(a), -.3058)
                        for r in (radius, radius-.0038)])
        for a, b in zip(arc, arc[1:]):
            m.quad(opal, a[0], b[0], b[1], a[1])
    _disc(m, opal, _front, u-.012, y+.014, .0045, -.3058)


def _collection(m, ink, metal, enamel, ivory, amber, atlas):
    mouth = _ring(_front, 0, TRAY_Y, .531, .202, .022, TRAY_Z-.0005)
    for mat, w, h, r, y, z in ((metal, .522, .193, .019, .000, -.269),
                               (metal, .470, .144, .014, .000, -.269),
                               (enamel, .450, .124, .010, .009, -.247),
                               (ink, .422, .098, .007, .021, TRAY_BACK_Z)):
        ring = _ring(_front, 0, TRAY_Y+y, w, h, r, z)
        _band(m, mat, mouth, ring)
        mouth = ring
    m._face(ink, mouth)
    # The rear floor is higher, so a ticket slides out toward the passenger.
    def floor(u, z, offset):
        y = .785 + (.810-.785) * (z+.247) / (TRAY_BACK_Z+.247)
        return -u, y+offset, z

    def ticket(x, v, lift):
        # A printed pass rests at a slight angle across the sloping tray.
        return floor(-.053+x*.990-v*.139, -.204+x*.139+v*.990, lift)

    _patch(m, ivory, ticket, _rounded(0, 0, .087, .054, .004), .0011)
    _patch(m, amber, ticket, _rounded(0, -.013, .086, .010, .001), .0014)
    for i, width in enumerate((.002, .003, .0015, .004, .002)):
        _patch(m, ink, ticket, _rounded(.013+i*.0048, .009, width, .017, .0005), .0015)
    _patch(m, enamel, _front, _rounded(0, .754, .153, .022, .004), -.2697)
    _label(m, atlas, "COLLECT", _front, 0, .754, .116, .017, -.2704)


def _handles(m, ink, metal):
    # Stainless U-grips return into rubber isolation washers at both ends.
    y0, y1, bend = .800, 1.138, .033
    path = [(y0, TRAY_Z, 0, -1)]
    for j in range(7):
        a = j*pi/12
        path.append((y0+bend*(1-cos(a)), GRIP_Z+bend*(1-sin(a)), sin(a), -cos(a)))
    for j in range(7):
        a = j*pi/12
        path.append((y1-bend+bend*sin(a), GRIP_Z+bend*(1-cos(a)), cos(a), sin(a)))
    path.append((y1, DESK_Z, 0, 1))
    for x in (-GRIP_X, GRIP_X):
        for y, z in ((y0, TRAY_Z), (y1, DESK_Z)):
            seat = _ring(_front, -x, y, .047, .051, .012, z)
            washer = _ring(_front, -x, y, .047, .051, .012, z-.003)
            _band(m, ink, seat, washer)
            boss = _ring(_front, -x, y, .037, .041, .011, z-.009)
            _band(m, metal, washer, boss)
            m._face(metal, boss)
        rings = []
        for y, z, dy, dz in path:
            normals = [(cos(j*tau/12), dz*sin(j*tau/12), -dy*sin(j*tau/12)) for j in range(12)]
            ring = [(x+.013*nx, y+.013*ny, z+.013*nz) for nx, ny, nz in normals]
            rings.append((ring, normals))
        for (a, na), (b, nb) in zip(rings, rings[1:]):
            for i in range(12):
                j = (i+1) % 12
                m._face(metal, (a[i], a[j], b[j], b[i]), normals=(na[i], na[j], nb[j], nb[i]))


def _service_panels(m, enamel, ivory, ink, metal):
    # Front cashbox door, quarter-turn latch and rain-lipped rear service hatch.
    m.profile(ink, _rounded(0, .442, .614, .428, .022), -.212, -.207)
    m.profile(enamel, _rounded(0, .442, .603, .417, .018), -.218, -.211)
    for u in (-.234, .234):
        m.profile(enamel, _rounded(u, .429, .024, .250, .010), -.224, -.217)
    _disc(m, metal, _front, .207, .596, .015, -.219, 16)
    _patch(m, ink, _front, _rounded(.207, .596, .0035, .014, .0014), -.220)
    for y in (.302, .576):
        m.cyl(metal, (.297, y, -.219), .009, .056, 12)

    m.profile(ink, _rounded(0, 1.240, .644, .940, .025), .243, .249)
    m.profile(ivory, _rounded(0, 1.240, .631, .925, .020), .248, .257)
    # Through the low side of each folded rear vent, the inset dark baffle is visible.
    for y in (1.478, 1.525, 1.572):
        m.box(ink, (0, y, .258), (.354, .026, .002))
        end = [(y-.005, .258), (y-.009, .277), (y-.002, .280), (y+.020, .258)]
        a, b = [[(x, *p) for p in end] for x in (-.186, .186)]
        for i in range(4):
            m.quad(ivory, a[i-1], b[i-1], b[i], a[i])
        m._face(ivory, a)
        m._face(ivory, b[::-1])
    def rear(u, y, z):
        return u, y, z

    for x in (-.273, .273):
        for y in (.828, 1.652):
            _disc(m, metal, rear, x, y, .0075, .2579, 10)
            _patch(m, ink, rear, [(x-.0009, y-.0045), (x+.0009, y-.0045),
                                  (x+.0009, y+.0045), (x-.0009, y+.0045)], .2585)


def _side_legends(m, ink, metal, amber, atlas):
    # A passenger approaching along either side can spot the ticket window.
    for side in (-1, 1):
        def place(u, y, depth):
            return side * depth, y, .035 - side * u

        edge = _ring(place, 0, 1.683, .275, .088, .014, .393)
        face = _ring(place, 0, 1.683, .266, .079, .010, .397)
        _band(m, metal, edge, face)
        m._face(ink, face)
        _label(m, atlas, "TICKETS", place, .020, 1.683, .169, .039, .3978)
        for dy in (-.010, .010):
            _patch(m, amber, place, [(-.112, 1.678+dy), (-.084, 1.678+dy),
                                     (-.073, 1.688+dy), (-.101, 1.688+dy)], .3978)


def build(m):
    enamel = m.mat("Ocean Line tide enamel", "#287a72", .44, .23)
    ivory = m.mat("Ocean Line oyster finish", "#e4e6d8", .46, .14)
    metal = m.mat("Ocean Line brushed stainless", "#a9b5b2", .35, .70)
    ink = m.mat("Ocean Line graphite seals", "#293b40", .66, .05)
    glass = m.mat("Ocean Line smoked display", "#214452", .27, .12, .23)
    opal = m.mat("Ocean Line opal phosphor", "#8ce2cb", .37, .04, .37)
    amber = m.mat("Ocean Line golden stripe", "#edb05d", .49, .11)
    atlas = _lettering(m)
    _cabinet(m, enamel, ivory, ink, metal, amber)
    _display(m, ink, metal, glass, enamel, amber, opal, atlas)
    _reader_and_slot(m, ink, metal, enamel, amber, opal, atlas)
    _collection(m, ink, metal, enamel, ivory, amber, atlas)
    _handles(m, ink, metal)
    _service_panels(m, enamel, ivory, ink, metal)
    _side_legends(m, ink, metal, amber, atlas)
