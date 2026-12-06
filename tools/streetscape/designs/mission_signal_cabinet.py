"""Mission's sea-green intersection cabinet with a folded lid and two louver banks."""

from math import cos, pi, sin, tau


TITLE = "Шкаф управления перекрёстком Mission"
CATEGORY = "Освещение и сети"
COLLIDERS = [
    ((0, .0565, 0), (.902, .113, .626), 0),
    ((0, .770, 0), (.782, 1.314, .484), 0),
    ((0, 1.459, -.134), (.823, .064, .268), 0),
    ((0, 1.443, .134), (.823, .032, .268), 0),
    ((-.152, .406, .277), (.238, .116, .065), 0),
]


def _outline(cx, cy, w, h, cut):
    a, b = w / 2, h / 2
    return [(cx + u, cy + v) for u, v in (
        (-a + cut, -b), (a - cut, -b), (a, -b + cut), (a, b - cut),
        (a - cut, b), (-a + cut, b), (-a, b - cut), (-a, -b + cut))]


def _band(m, mat, a, b):
    for i in range(len(a)):
        m.quad(mat, a[i - 1], b[i - 1], b[i], a[i])


def _cap(m, mat, ring):
    for i in range(1, len(ring) - 1):
        m.tri(mat, ring[0], ring[i + 1], ring[i])


def _front(u, y, out):
    return u, y, -out


def _rear(u, y, out):
    return -u, y, out


def _right(u, y, out):
    return out, y, u


def _left(u, y, out):
    return -out, y, -u


def _ring(place, cx, cy, w, h, cut, out):
    return [place(x, y, out) for x, y in _outline(cx, cy, w, h, cut)]


def _sheet(m, mat, place, cx, cy, w, h, cut, out, holes):
    """Folded sheet face with genuine openings and clipped outside corners."""
    low, high = cy - h / 2, cy + h / 2
    bands = {low, high, low + cut, high - cut}
    for _, y, _, height in holes:
        bands.update((y - height / 2, y + height / 2))
    levels = sorted(bands)
    for y0, y1 in zip(levels, levels[1:]):
        half0 = w / 2 - max(0, cut - min(y0 - low, high - y0))
        half1 = w / 2 - max(0, cut - min(y1 - low, high - y1))
        left0, left1 = cx - half0, cx - half1
        cuts = sorted((x - width / 2, x + width / 2) for x, y, width, height in holes
                      if abs((y0 + y1) / 2 - y) < height / 2)
        for start, end in cuts:
            m.quad(mat, place(left0, y0, out), place(left1, y1, out),
                   place(start, y1, out), place(start, y0, out))
            left0 = left1 = end
        m.quad(mat, place(left0, y0, out), place(left1, y1, out),
               place(cx + half1, y1, out), place(cx + half0, y0, out))


def _plate(m, mat, place, cx, cy, w, h, cut, seat, lip, bevel):
    a = _ring(place, cx, cy, w, h, cut, seat)
    inner_w, inner_h = w - 2*bevel, h - 2*bevel
    inner_cut = min(cut - bevel / 2, .46 * min(inner_w, inner_h))
    b = _ring(place, cx, cy, inner_w, inner_h, inner_cut, lip)
    _band(m, mat, a, b)
    _cap(m, mat, b)


def _footprint(w, d, cut, y, pitch=0):
    return [(x, y - pitch*z, z) for x, z in _outline(0, 0, w, d, cut)]


def _base(m, concrete, dark_paint, rubber, zinc):
    bottom = _footprint(.902, .626, .029, 0)
    edge = _footprint(.902, .626, .029, .104)
    top = _footprint(.884, .608, .026, .113)
    _cap(m, concrete, bottom[::-1])
    _band(m, concrete, bottom, edge)
    _band(m, concrete, edge, top)
    _cap(m, concrete, top)

    gasket = _footprint(.768, .472, .022, .113)
    sill = _footprint(.768, .472, .022, .122)
    _band(m, rubber, gasket, sill)
    for w, d, cut, y in ((.786, .491, .024, .128), (.786, .491, .024, .192),
                         (.777, .480, .023, .204), (.776, .479, .023, .211)):
        row = _footprint(w, d, cut, y)
        _band(m, dark_paint, sill, row)
        sill = row
    for x in (-.400, .400):
        for z in (-.155, .155):
            m.prism(dark_paint, _outline(x, z, .059, .060, .011), .113, .123)
            m.cyl(zinc, (x * 1.014, .1255, z), .012, .005, 12)
            m.cyl(zinc, (x * 1.014, .132, z), .0092, .008, 6)
    # Two local rubs on the service edge expose the zinc beneath the enamel.
    for x, length, y in ((.212, .040, .171), (.245, .018, .167)):
        m.quad(zinc, (x, y, -.2457), (x + .004, y + .0022, -.2457),
               (x + length, y + .0013, -.2457), (x + length - .004, y, -.2457))


def _case(m, body, door, dark_paint, rubber, zinc):
    low = _footprint(.782, .484, .022, .207)
    upper = _footprint(.782, .484, .022, 1.445, .092)
    for i in (1, 2, 3, 5, 6, 7):
        j = (i + 1) % 8
        m.quad(body, low[i], upper[i], upper[j], low[j])
    open_front = (0, .806, .694, 1.144)
    back_vent = (.027, 1.201, .372, .162)
    for place, height, aperture in ((_front, upper[0][1], open_front),
                                    (_rear, upper[4][1], back_vent)):
        _sheet(m, body, place, 0, (height + .207) / 2, .738, height - .207,
               0, .242, [aperture])
    jamb = _ring(_front, 0, .806, .716, 1.167, .008, .242)
    for mat, w, h, cut, out in ((body, .706, 1.157, .008, .248),
                                 (body, .690, 1.141, .007, .248),
                                 (dark_paint, .684, 1.135, .006, .221),
                                 (rubber, .662, 1.112, .004, .221)):
        row = _ring(_front, 0, .806, w, h, cut, out)
        _band(m, mat, jamb, row)
        jamb = row

    door_edge = _ring(_front, 0, .806, .678, 1.128, .010, .221)
    fold = _ring(_front, 0, .806, .678, 1.128, .010, .231)
    face = _ring(_front, 0, .806, .672, 1.122, .009, .235)
    _band(m, dark_paint, door_edge, fold)
    _band(m, door, fold, face)
    front_vent = (0, .515, .498, .184)
    handle_pan = (.245, .936, .079, .166)
    _sheet(m, door, _front, 0, .806, .672, 1.122, .009, .235, [front_vent, handle_pan])

    # Broad panels acquire stiffness at these shallow, tapered pressings.
    for place in (_left, _right):
        for u in (-.098, .103):
            _plate(m, body, place, u, .815, .039, .747, .017, .391, .397, .009)
    for u in (-.223, .223):
        _plate(m, body, _rear, u, .776, .030, .470, .013, .242, .247, .007)

    # The hem returns underneath the sloped lid. The low edge sheds water to the rear.
    seam = _footprint(.778, .482, .020, 1.436, .092)
    for mat, w, d, cut, y in ((rubber, .791, .496, .022, 1.440),
                               (dark_paint, .820, .537, .024, 1.439),
                               (zinc, .831, .546, .025, 1.443),
                               (body, .831, .546, .025, 1.468),
                               (door, .817, .532, .023, 1.476)):
        row = _footprint(w, d, cut, y, .092)
        _band(m, mat, seam, row)
        seam = row
    _cap(m, door, seam)
    return front_vent, back_vent


def _vent(m, place, opening, out, bays, rows, enamel, dark_paint, rubber):
    x, y, w, h = opening
    rim = _ring(place, x, y, w + .024, h + .024, .009, out)
    for mat, dw, dh, cut, depth in ((enamel, .014, .014, .007, .007),
                                     (enamel, -.004, -.004, .005, .006),
                                     (dark_paint, -.009, -.009, .004, -.023)):
        ring = _ring(place, x, y, w + dw, h + dh, cut, out + depth)
        _band(m, mat, rim, ring)
        rim = ring
    _cap(m, rubber, rim)

    bay_w = (w - .014) / bays
    for bay in range(bays):
        u0 = x - (w - .014) / 2 + bay * bay_w
        u1 = u0 + bay_w
        for index in range(rows):
            v = y + ((index + .5) / rows - .5) * (h - .016)
            section = [(v + .012, out - .014), (v - .005, out + .013),
                       (v - .012, out + .013), (v + .007, out - .014)]
            a = [place(u0, vy, depth) for vy, depth in section]
            b = [place(u1, vy, depth) for vy, depth in section]
            for i, mat in enumerate((enamel, enamel, dark_paint, dark_paint)):
                j = (i + 1) % 4
                m.quad(mat, a[i], b[i], b[j], a[j])
            m.quad(dark_paint, *a)
            m.quad(dark_paint, *b[::-1])
    if bays == 2:
        _plate(m, enamel, place, x, y, .016, h - .007, .003,
               out - .020, out + .014, .002)


def _disc(m, mat, place, x, y, radius, seat, lip, sides):
    circle = [(x + radius*cos(i*tau/sides), y + radius*sin(i*tau/sides)) for i in range(sides)]
    base = [place(u, v, seat) for u, v in circle]
    top = [place(u, v, lip) for u, v in circle]
    _band(m, mat, base, top)
    _cap(m, mat, top)


def _door_hardware(m, dark_paint, rubber, zinc, bright):
    x, y = .245, .936
    rim = _ring(_front, x, y, .104, .193, .013, .235)
    for mat, w, h, cut, depth in ((zinc, .098, .187, .012, .240),
                                   (zinc, .073, .158, .012, .240),
                                   (dark_paint, .060, .146, .010, .214)):
        row = _ring(_front, x, y, w, h, cut, depth)
        _band(m, mat, rim, row)
        rim = row
    _cap(m, rubber, rim)
    # The return of the folded lever stands clear of its finger well.
    _plate(m, zinc, _front, x - .012, y + .048, .034, .040, .008, .214, .244, .002)
    lever = [(x - .021, y - .060), (x - .005, y - .060), (x + .003, y - .051),
             (x + .008, y + .045), (x + .005, y + .058), (x - .016, y + .062),
             (x - .023, y + .052), (x - .025, y - .051)]
    m.profile(zinc, lever, -.249, -.232)
    _disc(m, bright, _front, x - .011, y - .040, .0105, .249, .252, 16)
    m.profile(rubber, _outline(x - .011, y - .040, .003, .010, .0008), -.2524, -.252)
    for hinge_y in (.505, 1.155):
        for xx, width, depth in ((-.327, .045, .235), (-.356, .021, .248)):
            _plate(m, zinc, _front, xx, hinge_y, width, .057, .005, depth, .250, .0015)
        for offset, length in ((-.036, .026), (0, .040), (.036, .026)):
            m.cyl(zinc, (-.344, hinge_y + offset, -.2515), .0095, length, 12)
        m.cyl(bright, (-.344, hinge_y + .052, -.2515), .0074, .006, 10)


def _glands(m, dark_paint, rubber, zinc, bright):
    # Two sealed conduit entries sit under the cast rear gland cover.
    for x, radius in ((-.099, .016), (-.201, .020)):
        for mat, r, y0, y1, count in ((rubber, radius + .008, .113, .123, 12),
                                       (zinc, radius + .005, .123, .134, 8),
                                       (zinc, radius, .131, .333, 16),
                                       (rubber, radius + .003, .325, .337, 12),
                                       (bright, radius + .007, .336, .350, 8),
                                       (zinc, radius + .005, .349, .359, 12)):
            m.cyl(mat, (x, (y0 + y1) / 2, .275), r, y1 - y0, count)
    _plate(m, dark_paint, _rear, .152, .406, .247, .119, .015, .241, .300, .004)
    _plate(m, rubber, _rear, .152, .406, .237, .110, .012, .300, .304, .001)
    _plate(m, zinc, _rear, .152, .406, .235, .108, .012, .304, .311, .004)
    for u in (.056, .248):
        _disc(m, bright, _rear, u, .406, .0055, .311, .313, 8)


def _badge(m, dark_paint, zinc, amber):
    x, y = -.118, 1.227
    _plate(m, dark_paint, _front, x, y, .252, .074, .008, .235, .238, .002)
    sun_x = x + .087
    arch = [(sun_x + .016*cos(i*pi/12), y + .003 + .016*sin(i*pi/12)) for i in range(13)]
    m.profile(amber, arch, -.2392, -.238)
    for offset, width in ((-.003, .040), (-.009, .030)):
        m.box(amber, (sun_x, y + offset, -.2387), (width, .0028, .0014))
    m.sign("MISSION 04", (x - .023, y, -.2393), .161, .031, color="#eae4c8")
    for u in (x - .116, x + .116):
        _disc(m, zinc, _front, u, y, .0028, .238, .2392, 8)


def build(m):
    concrete = m.mat("Mission cast footing", "#99998b", .88, finish="concrete")
    body = m.mat("Mission weathered eucalyptus enamel", "#74978c", .52, .26)
    door = m.mat("Mission satin celadon panels", "#94afa0", .48, .24)
    dark_paint = m.mat("Mission deep tide enamel", "#3f5b55", .58, .26)
    rubber = m.mat("Mission shadow seals", "#293532", .82, .05)
    zinc = m.mat("Mission aged zinc", "#929e95", .46, .62)
    bright = m.mat("Mission polished contact metal", "#bfc2ac", .32, .72)
    amber = m.mat("Mission ochre civic seal", "#dbac68", .55, .13)
    _base(m, concrete, dark_paint, rubber, zinc)
    front_vent, back_vent = _case(m, body, door, dark_paint, rubber, zinc)
    _vent(m, _front, front_vent, .235, 2, 5, door, dark_paint, rubber)
    _vent(m, _rear, back_vent, .242, 1, 4, body, dark_paint, rubber)
    _door_hardware(m, dark_paint, rubber, zinc, bright)
    _glands(m, dark_paint, rubber, zinc, bright)
    _badge(m, dark_paint, zinc, amber)
