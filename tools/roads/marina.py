"""A floating marina for the seaward side of a Northspan promenade."""
from itertools import pairwise

from roads import quay
from roads.profile import WALK_HEIGHT
from roads.sections import sweep


DECK = quay.WATER + .60
HEAD, EDGE = 11, 13.4
ISLA = (8, quay.WATER, 22.2)
BRISA = (22.45, quay.WATER, 17.9)


def _boards(m, p, a, b, width, point):
    # Transverse planks share the continuous collision of the frame below.
    # Rotate the wood grain with the planks and stagger adjacent cuts.
    count = round((b - a) / .16)
    step = (b - a) / count
    for i in range(count):
        start = a + i * step + .004
        end = start + step - .008
        corners = [(start, -width/2), (start, width/2), (end, width/2), (end, -width/2)]
        mat = p["teak"] if i % 7 in (0, 3, 5) else p["wood"]
        m._face(mat, [point(s, u) for s, u in corners],
                [(s / 1.8, u / 1.8 + i * .37) for s, u in corners])


def _gangway(m, p):
    def level(z):
        return WALK_HEIGHT + (DECK - WALK_HEIGHT) * (z - 3) / (HEAD - 3)

    section = [(3, WALK_HEIGHT - .17), (HEAD, DECK - .17), (HEAD, DECK), (3, WALK_HEIGHT)]
    sweep(m, quay.RUN, p["steel"], lambda s: section, start=14.8, end=17.2)
    _boards(m, p, 3, HEAD, 2.15, lambda z, u: (16 - u, level(z) + .008, z))
    for x in (14.9, 17.1):
        quay.railing(m, p, (x, DECK, HEAD), (x, WALK_HEIGHT, 2.75), end_post=False)
        m.beam(p["drain"], (x, WALK_HEIGHT - .15, 3), (x, DECK - .15, HEAD), .24, .20)
        # Alternating braces under the timber cap tie the two stringers to the posts.
        for i in range(5):
            z = 3 + i * 1.6
            a, b = (.04, .95) if i % 2 else (.95, .04)
            m.beam(p["steel"], (x, level(z) + a, z), (x, level(z+1.6) + b, z+1.6), .054)
    for z in (3.08, HEAD - .08):
        m.box(p["metal"], (16, level(z) + .01, z), (2.12, .016, .15))
    quay.railing(m, p, (0, WALK_HEIGHT, 2.75), (14.9, WALK_HEIGHT, 2.75))
    quay.railing(m, p, (17.1, WALK_HEIGHT, 2.75), (32, WALK_HEIGHT, 2.75))
    m.box(p["drain"], (13.94, .875, 2.67), (1.42, .39, .07))
    m.box(p["yellow"], (13.94, .71, 2.63), (1.42, .036, .015))
    m.sign("MARINA", (13.94, .894, 2.628), 1.17, .205, yaw=180)


def _pontoon(m, p, x0, x1, z0, z1):
    x, z = (x0 + x1) / 2, (z0 + z1) / 2
    w, d = x1 - x0, z1 - z0
    m.box(p["steel"], (x, DECK - .10, z), (w, .20, d))
    m.box(p["drain"], (x, DECK - .50, z), (w - .12, .60, d - .12))
    m.box(p["white"], (x, DECK - .265, z), (w - .05, .105, d - .05))
    if w > d:
        _boards(m, p, x0, x1, d, lambda s, u: (s, DECK + .008, z + u))
    else:
        _boards(m, p, z0, z1, w, lambda s, u: (x - u, DECK + .008, s))
        # Sacrificial rubbing strakes and replaceable fenders flank each slip.
        for side in (-1, 1):
            edge = x + w/2 * side
            m.box(p["teak"], (edge, DECK - .11, z), (.065, .14, d))
            for f in (z0 + .6, z, z1 - .6):
                m.box(p["drain"], (edge, DECK - .265, f), (.19, .45, .34))
                m.box(p["white"], (edge + side * .096, DECK - .12, f), (.009, .068, .30))


def _guide(m, p, x, z):
    # The collar attached to the float slides around a fixed pile.
    top = DECK + 1.34
    m.cyl(p["steel"], (x, (top + quay.BED)/2, z), .15, top - quay.BED, 12)
    m.cyl(p["drain"], (x, DECK - .13, z), .22, .21, 12)
    m.cyl(p["yellow"], (x, top - .24, z), .155, .11, 12)
    m.cyl(p["white"], (x, top + .07, z), .17, .14, 12, .045)


def _power(m, p, x):
    z = EDGE - .25
    m.box(p["drain"], (x, DECK + .051, z), (.41, .09, .39))
    m.box(p["metal"], (x, DECK + .45, z), (.28, .72, .29))
    for side in (-1, 1):
        m.box(p["drain"], (x + .145 * side, DECK + .53, z), (.04, .19, .17))
        m.box(p["yellow"], (x + .17 * side, DECK + .55, z), (.033, .115, .12))
    m.box(p["lamp"], (x, DECK + .87, z), (.29, .13, .30))
    m.box(p["drain"], (x, DECK + .96, z), (.35, .065, .36))


def _bollard(m, p, x, z):
    m.box(p["drain"], (x, DECK + .028, z), (.29, .046, .31))
    m.cyl(p["steel"], (x, DECK + .135, z), .095, .17, 10, .079)
    m.cyl(p["yellow"], (x, DECK + .245, z), .137, .055, 10, .124)
    return x, DECK + .16, z


def _moor(m, p, boat, cleat, rim, post):
    # Both vessels are turned stern to the pontoon. Lead the line over the
    # sheer before letting it sag a little on its way to the bollard.
    x, y, z = boat
    dx, dy, dz = cleat
    start = (x - dx, y + dy, z - dz)
    fairlead = (x - rim, y + dy, z - dz)
    m.beam(p["rope"], start, fairlead, .029)
    def point(t):
        a, b, c = (u + (v-u)*t for u, v in zip(fairlead, post))
        return a, b - .24*t*(1-t), c
    for a, b in pairwise((0, .25, .50, .75, 1)):
        m.beam(p["rope"], point(a), point(b), .029)


def build(m):
    p = quay.waterfront(m)
    p["teak"] = m.mat("Sun bleached teak", "#c79a69", .67, finish="wood")
    p["rope"] = m.mat("Braided mooring lines", "#d9c9a9", .82)
    p["lamp"] = m.mat("Marina service light", "#ffe4ab", .34, emission=.84)
    _gangway(m, p)
    _pontoon(m, p, 1.7, 27.3, HEAD, EDGE)
    for x in (2, 27):
        _guide(m, p, x, HEAD - .19)
    for x, end, outlet in ((3, 26.2, 2.5), (13, 26.2, 13.5), (20, 22.2, 19.5), (26, 22.2, 26.5)):
        _pontoon(m, p, x - .8, x + .8, EDGE, end)
        _guide(m, p, x, end + .19)
        _power(m, p, outlet)
    for side in (-1, 1):
        x = 8 - side * 4.4
        _moor(m, p, ISLA, (side * 3.314, 1.56, 4.63), side * 3.66, _bollard(m, p, x, 15.2))
        _moor(m, p, ISLA, (side * 3.307, 1.56, -.18), side * 3.66, _bollard(m, p, x, 25.6))
    _moor(m, p, BRISA, (.865, .70, 3.031), 1.07, _bollard(m, p, 20.6, 14.1))
    _moor(m, p, BRISA, (.385, .95, -2.61), .69, _bollard(m, p, 20.6, 21.6))
    for z in (14.1, 21.6):
        _bollard(m, p, 25.4, z)


def designs():
    fittings = [{"id": "isla_twin", "at": list(ISLA), "yaw": 180},
                {"id": "brisa_runabout", "at": list(BRISA), "yaw": 180}]
    return {"marina_32": quay.quay_design("Марина · яхтенный причал", build, fittings)}
