"""Poppy Surf, a promenade board shop attached to a working shaping room."""

from math import atan2, cos, degrees, pi, radians, sin, tau


TITLE = "Сёрф-магазин Poppy Surf"
CATEGORY = "Магазин"


def _upright(x, y, z, yaw, lean=0, rake=0):
    """Local axes run across the board, from tail to nose, and out of the deck."""
    ca, sa = cos(radians(yaw)), sin(radians(yaw))
    cb, sb = cos(radians(lean)), sin(radians(lean))
    cc, sc = cos(radians(rake)), sin(radians(rake))

    def point(u, v, d):
        rise, run = v * cc - d * sc, v * sc + d * cc
        across = u * cb + rise * sb
        return x + across * ca + run * sa, y - u * sb + rise * cb, z - across * sa + run * ca

    return point


def _fin(m, point, offset, station, base, chord, reach, color, cant=0):
    # The long leading edge sweeps toward the tail. Side fins splay away from the stringer.
    contour = [(0, 0), (.99, 0), (.85, .27), (.64, .54), (.36, .82),
               (.06, .98), (-.18, 1), (-.08, .83), (.15, .55), (.23, .27), (.17, .11)]
    rings = []
    for face in (-1, 1):
        rings.append([point(offset + cant * depth + face * .012 * (1 - .67 * depth),
                            station + v * chord, base - depth * reach) for v, depth in contour])
    # Fan from the root of the swept leading edge; this point sees the whole foil outline.
    for side, ring in enumerate(rings):
        hub = point(offset + (-1, 1)[side] * .012 * (1 - .67 * .27) + cant * .27,
                    station + .47 * chord, base - .27 * reach)
        for i in range(len(ring)):
            if side:
                m.tri(color, hub, ring[i], ring[i - 1])
            else:
                m.tri(color, hub, ring[i - 1], ring[i])
    for i in range(len(contour)):
        m.quad(color, rings[0][i], rings[0][i - 1], rings[1][i - 1], rings[1][i])


_FRACTIONS = (0, .065, .17, .31, .49, .64, .76, .86, .935, .975, 1)
_HALF_WIDTH = {
    "log":    (.41, .61, .78, .92, 1, .99, .94, .84, .66, .43, .025),
    "egg":    (.25, .48, .70, .90, 1, .99, .92, .76, .53, .33, .023),
    "fish":   (.73, .85, .93, .99, 1, .95, .82, .64, .42, .24, .018),
    "squash": (.49, .63, .80, .96, 1, .90, .75, .53, .31, .15, .014),
    "pin":    (.045, .32, .59, .87, 1, .90, .75, .55, .33, .17, .015),
}


def _board(m, point, kind, length, width, body, rail, flash, stringer, scheme, fins, fin_color):
    """Loft both faces over a rockered spine. Tip, tail, rails and fin foils are closed."""
    stripe = .037 if scheme else .012
    lateral = (-1, -.83, -.56, -stripe, stripe, .56, .83, 1)
    girths = _HALF_WIDTH[kind]
    decks, bottoms = [], []
    for t, girth in zip(_FRACTIONS, girths):
        rocker = length * (.038 * t ** 4 + .015 * (1 - t) ** 3)
        thickness = width * (.019 + .044 * sin(t * pi) ** .72)
        rings = [[], []]
        for k in lateral:
            notch = length * .062 * max(0, 1 - t / .10) * (1 - abs(k)) if kind == "fish" else 0
            u, v = k * width * girth / 2, t * length + notch
            crown = .13 + .87 * (1 - abs(k) ** 2.5)
            rings[0].append(point(u, v, rocker + thickness * crown))
            rings[1].append(point(u, v, rocker - thickness * (.24 + .64 * (1 - k * k))))
        decks.append(rings[0])
        bottoms.append(rings[1])

    for i in range(len(decks) - 1):
        for j in range(len(lateral) - 1):
            paint = body
            if j == 3:
                paint = stringer
            elif scheme and j in (0, 6):
                paint = rail
            elif ((scheme == 1 and i in (2, 4)) or (scheme == 2 and j == 1)
                  or (scheme == 3 and i >= 7) or (scheme == 4 and j in (1, 5))
                  or (scheme == 5 and i in (1, 2))):
                paint = flash
            m.quad(paint, decks[i][j], decks[i][j + 1], decks[i + 1][j + 1], decks[i + 1][j])
            m.quad(paint, bottoms[i][j], bottoms[i + 1][j], bottoms[i + 1][j + 1], bottoms[i][j + 1])
        m.quad(rail, bottoms[i][0], decks[i][0], decks[i + 1][0], bottoms[i + 1][0])
        m.quad(rail, bottoms[i][-1], bottoms[i + 1][-1], decks[i + 1][-1], decks[i][-1])
    for i in (0, -1):
        for j in range(len(lateral) - 1):
            cap = (bottoms[i][j], bottoms[i][j + 1], decks[i][j + 1], decks[i][j])
            m.quad(rail, *(cap if i == 0 else cap[::-1]))

    root = -.002 * width
    scale = width / .56
    if fins in ("single", "three"):
        _fin(m, point, 0, .087 * length, root, .208 * scale,
             (.245 if fins == "single" else .161) * scale, fin_color)
    if fins in ("twin", "three"):
        for s in (-1, 1):
            _fin(m, point, s * .26 * width, .13 * length, root,
                 (.232 if fins == "twin" else .165) * scale, .149 * scale, fin_color, s * .055 * scale)


def _across(m, mat, left, right, outline):
    """Extrude a convex Z/Y section between two X stations."""
    if sum(outline[i - 1][0] * p[1] - p[0] * outline[i - 1][1] for i, p in enumerate(outline)) < 0:
        outline = outline[::-1]
    lo, hi = [[(x, y, z) for z, y in outline] for x in (left, right)]
    for i in range(1, len(lo) - 1):
        m.tri(mat, lo[0], lo[i], lo[i + 1])
        m.tri(mat, hi[0], hi[i + 1], hi[i])
    for i in range(len(lo)):
        m.quad(mat, lo[i - 1], hi[i - 1], hi[i], lo[i])


def build(m):
    cedar = m.mat("Poppy heart redwood", "#ba8157", .78, finish="wood")
    salt = m.mat("Poppy silvered redwood", "#b3a68e", .87, finish="wood")
    drift = m.mat("Poppy tawny redwood", "#a68d71", .84, finish="wood")
    bluewood = m.mat("Poppy washed sea green", "#839e94", .81, finish="wood")
    cream = m.mat("Poppy oat enamel", "#f0dcb3", .53)
    kelp = m.mat("Poppy dark marine enamel", "#294650", .47, .16)
    tin = m.mat("Poppy dull galvanized sheets", "#8d9f9e", .61, .34)
    bright = m.mat("Poppy brushed alloy", "#c5cecb", .38, .56)
    deck = m.mat("Poppy aggregate pad", "#bead95", .85, finish="concrete")
    liner = m.mat("Poppy ivory shop lining", "#e7d5b9", .80, finish="plaster")
    shape_blue = m.mat("Poppy shaping-room blue", "#4a7283", .77, finish="plaster")
    clear = m.mat("Poppy storefront plate glass", "#c0e0df", .14, .04, alpha=.105)
    loft_light = m.mat("Poppy bottle-green ribbed glass", "#9accc0", .28, .23, .095)
    loft_dark = m.mat("Poppy blue ribbed glass", "#79a9a9", .30, .24, .075)
    coral = m.mat("Poppy vermilion resin", "#e86546", .31, .10)
    gold = m.mat("Poppy saffron resin", "#eab04d", .34, .08)
    mint = m.mat("Poppy robin's egg resin", "#71beb0", .29, .11)
    indigo = m.mat("Poppy indigo resin", "#456584", .32, .11)
    foam = m.mat("Poppy unglassed foam", "#faf1d5", .79)
    rubber = m.mat("Poppy cradle pads", "#303c40", .84)
    glow = m.mat("Poppy task lamps", "#ffe4aa", .40, emission=.48)

    def wall(a, b, low, high, stock, boards=()):
        # Travel clockwise around the building so the lap and end grain face the street.
        dx, dz = b[0] - a[0], b[1] - a[1]
        span = (dx * dx + dz * dz) ** .5
        ux, uz, yaw = dx / span, dz / span, -degrees(atan2(dz, dx))
        def place(start, end, y, h, out, d, mat):
            s = (start + end) / 2
            m.box(mat, (a[0] + ux * s + uz * out, y, a[1] + uz * s - ux * out),
                  (end - start, h, d), yaw)
        place(0, span, (low + high) / 2, high - low, 0, .19, stock)
        if not boards:
            return
        count = max(1, round((high - low) / .205))
        course = (high - low) / count
        for row in range(count):
            start, cut, k = 0, 2.55 + (row % 3) * .79, 0
            while start < span:
                end = span if cut > span - .32 else cut
                place(start + .003, end - .003, low + (row + .5) * course, course - .009,
                      .108, .032, boards[(row // 3 + k + (row == 2)) % len(boards)])
                start, cut, k = end, cut + 3.68, k + 1

    def roof(mat, x0, x1, z0, z1, h0, h1, thick):
        _across(m, mat, x0, x1, [(z0, h0), (z1, h1), (z1, h1 + thick), (z0, h0 + thick)])

    def front_pane(x0, x1, low, high, z, mat=clear):
        m.quad(mat, (x0, low, z), (x0, high, z), (x1, high, z), (x1, low, z))

    x0, x1, street, yard = -6.38, 6.38, -3.50, 3.57
    y0, eave = .12, 3.41
    greys, greens = (salt, drift, salt, salt), (bluewood, bluewood, salt, bluewood, bluewood)
    m.box(deck, (0, y0 / 2, .035), (12.95, y0, 7.24))
    roof(deck, -6.49, 6.49, -4.46, -3.58, .003, .099, .018)
    for x in (-5.85, -2.72, .56, 3.72):
        roof(tin, x, x + .012, -4.43, -3.59, .022, .117, .003)
    for a, b in ((x0, -6.01), (1.16, 1.53), (6.05, x1)):
        wall((a, street), (b, street), y0, eave, cedar, greys if a < 0 else greens)
    wall((-6.01, street), (-.62, street), y0, .35, bluewood)
    wall((-6.01, street), (1.16, street), 2.93, eave, cedar)

    # Broad retail lights stop at a sunken, timber-lined entry cut into the same elevation.
    glass_z = street + .075
    for a, b in ((-6.005, -3.395), (-3.325, -.625)):
        front_pane(a, b, .362, 2.92, glass_z)
    for x, w in ((-6.04, .135), (-3.36, .070), (-.62, .105)):
        m.box(kelp, (x, 1.64, glass_z - .035), (w, 2.60, .139))
    for y, h, d in ((.365, .092, .27), (2.91, .073, .18)):
        m.box(cedar, (-3.31, y, street), (5.51, h, d))
    wall((-.63, street + .04), (-.49, -2.71), y0, 2.93, cedar)
    wall((1.06, -2.71), (1.17, street + .03), y0, 2.93, bluewood)
    door_z = -2.72
    for x, w in ((-.48, .085), (.68, .081), (1.045, .09)):
        m.box(kelp, (x, 1.53, door_z), (w, 2.82, .125))
    for y, h in ((.235, .23), (2.409, .102), (2.908, .07)):
        m.box(bluewood, (.279, y, door_z), (1.53, h, .13))
    for a, b in ((-.435, .639), (.725, .995)):
        front_pane(a, b, .35, 2.364, door_z + .015)
        front_pane(a, b, 2.46, 2.87, door_z + .015, loft_light)
    m.box(cream, (.57, 1.19, door_z - .108), (.038, .36, .052))
    for y in (1.05, 1.33):
        m.box(bright, (.57, y, door_z - .069), (.035, .031, .092))
    m.box(tin, (.10, .129, door_z - .03), (1.16, .019, .27))

    # Lifted slats, tracks, bearings and the exposed roll leave a car-width shop opening.
    wall((1.53, street), (6.05, street), 3.075, eave, kelp)
    for x in (1.58, 6.00):
        m.box(kelp, (x, 1.63, street + .032), (.105, 3.02, .17))
        m.box(bright, (x, 1.56, street - .035), (.041, 2.85, .058))
    ry, rz, r = 3.08, street + .26, .245
    rings = [[(x, ry + r * cos(i * tau / 18), rz + r * sin(i * tau / 18))
              for i in range(18)] for x in (1.60, 5.98)]
    for i in range(18):
        m.quad(tin if i % 4 else bright, rings[0][i - 1], rings[0][i], rings[1][i], rings[1][i - 1])
        m.tri(kelp, (1.60, ry, rz), rings[0][i], rings[0][i - 1])
        m.tri(kelp, (5.98, ry, rz), rings[1][i - 1], rings[1][i])
    for k in range(5):
        m.box(tin, (3.79, 2.692 + k * .084, street + .033), (4.39, .079, .062))
    m.box(kelp, (3.79, 2.629, street + .025), (4.39, .052, .083))
    m.sign("BOARD WORKS", (3.78, 3.228, street - .102), 3.58, .245)

    # The east shaping-room window and the west showroom return have real through-openings.
    for x, front, back, sill, trim in ((x1, -2.68, .64, 1.04, greens), (x0, -2.77, -.58, .52, greys)):
        outward = 1 if x > 0 else -1
        def side(a, b, low, high, stock, boards=()):
            ends = ((x, a), (x, b))
            wall(*(ends if outward > 0 else ends[::-1]), low, high, stock, boards)
        side(street + .096, front, y0, eave, drift, trim)
        side(front, back, y0, sill, drift, trim)
        side(front, back, 2.66, eave, drift, trim)
        side(back, yard - .095, y0, eave, drift, trim)
        edge = x + outward * .014
        for i in range(3):
            a, b = front + (back - front) * i / 3, front + (back - front) * (i + 1) / 3
            pane = [(edge, sill, a), (edge, 2.66, a), (edge, 2.66, b), (edge, sill, b)]
            m.quad(clear, *(pane if outward > 0 else pane[::-1]))
        for i in range(4):
            z = front + (back - front) * i / 3
            m.box(kelp, (edge + outward * .036, (sill + 2.66) / 2, z), (.135, 2.66 - sill + .028, .058))
        for y in (sill, 2.65):
            m.box(cedar, (edge, y, (front + back) / 2), (.33, .10, back - front + .17))

    # A cyclone empties into a removable steel drum beside the shaping-room window.
    cx, cz = 6.86, 2.28
    m.box(deck, (cx, .069, cz), (.73, .138, .78))
    m.cyl(kelp, (cx, .519, cz), .268, .76, 24)
    for y in (.215, .72, .906):
        m.cyl(bright, (cx, y, cz), .282, .036, 24)
    m.cyl(tin, (cx, 1.26, cz), .097, .68, 24, top_radius=.302)
    m.cyl(tin, (cx, 1.874, cz), .302, .55, 24)
    m.cyl(bright, (cx, 2.158, cz), .318, .044, 24)
    m.cyl(tin, (cx, 2.32, cz), .117, .30, 18)
    m.cyl(bright, (cx, 2.52, cz), .196, .136, 18, top_radius=.051)
    m.box(kelp, (x1 + .132, 1.96, cz + .38), (.057, .32, .36))
    m.box(tin, (6.685, 1.96, cz + .38), (.36, .194, .24))
    m.box(tin, (6.847, 1.96, cz + .25), (.214, .196, .39))
    for dz in (-.17, .17):
        m.beam(kelp, (x1 + .091, 1.25, cz + dz), (cx, 1.655, cz + dz), .046)

    for a, b in ((x1, 3.43), (2.21, x0)):
        wall((a, yard), (b, yard), y0, eave, drift, greens if a > 4 else greys)
    wall((3.43, yard), (2.21, yard), 2.43, eave, drift, greens)
    wall((3.41, yard - .046), (2.23, yard - .046), y0, 2.42, kelp)
    m.box(bluewood, (2.82, 1.26, yard + .034), (1.075, 2.22, .074))
    m.box(loft_dark, (2.82, 1.85, yard + .082), (.73, .65, .041))
    m.box(bright, (2.44, 1.16, yard + .103), (.18, .044, .091))
    m.box(deck, (2.82, .055, yard + .34), (1.55, .11, .59))
    m.box(tin, (2.82, 2.55, yard + .24), (1.68, .086, .69))

    # A single forward-raked clerestory rises through the low shed. The roof beneath it is open.
    split, sill_z, head_z, spring, ridge, rear = -2.31, -1.32, -2.08, eave + .102, 5.43, 3.76
    roof(tin, x0 - .20, split, street - .16, yard + .20, eave, eave + .072, .105)
    roof(tin, split, x1 + .18, street - .16, sill_z, eave, spring - .100, .102)
    def slope(z):
        return ridge + (rear - ridge) * (z - head_z) / (yard - head_z)
    roof(tin, split - .22, x1 + .22, head_z - .25, yard + .20,
         slope(head_z - .25), slope(yard + .20), .128)
    for i in range(12):
        x = split - .16 + .823 * i
        m.beam(bright, (x, slope(head_z - .237) + .146, head_z - .237),
               (x, slope(yard + .185) + .146, yard + .185), .039, .035)
    for x in (-6.22, -5.32, -4.42, -3.52, -2.62):
        m.beam(bright, (x, eave + .124, street - .13), (x, eave + .196, yard + .17), .032, .034)
    for y, z, h in ((spring, sill_z, .145), (ridge - .015, head_z, .15)):
        m.box(kelp, ((split + x1) / 2, y, z), (x1 - split + .13, h, .17))
    def front_edge(t):
        return spring + t * (ridge - spring), sill_z + t * (head_z - sill_z)
    for i in range(8):
        a = split + (x1 - split) * i / 7
        m.beam(cedar, (a, spring, sill_z - .043), (a, ridge, head_z - .043), .096, .156)
        if i < 7:
            b = split + (x1 - split) * (i + 1) / 7
            for f, g, glazing in ((.014, .70, loft_light if i % 4 != 2 else loft_dark),
                                  (.70, .986, loft_dark if i % 4 != 2 else loft_light)):
                yb, zb = front_edge(f)
                yt, zt = front_edge(g)
                m.quad(glazing, (a + .03, yb, zb), (a + .03, yt, zt), (b - .03, yt, zt), (b - .03, yb, zb))
    y, z = front_edge(.70)
    m.box(kelp, ((split + x1) / 2, y, z - .012), (x1 - split, .052, .071))
    # The eastern cheek changes from sea glass to cedar as the headroom falls at the back.
    for x in (split, x1):
        section = [(sill_z, spring), (yard, spring), (yard, rear), (head_z, ridge)]
        m.box(bluewood, (x, (spring + eave) / 2, (sill_z + yard) / 2),
              (.171, spring - eave + .025, yard - sill_z))
        if x == split:
            _across(m, bluewood, x - .064, x + .064, section)
        else:
            for a, b in ((sill_z, .08), (.08, 1.33), (1.33, 2.40), (2.40, yard)):
                _across(m, loft_dark if a < 1.33 else bluewood, x - .067, x + .040,
                        [(a, spring), (b, spring), (b, slope(b)), (a, slope(a))])
                m.box(cedar, (x + .060, (spring + slope(a)) / 2, a), (.112, slope(a) - spring, .075))
            _across(m, bluewood, x - .067, x + .04, [(head_z, ridge), (sill_z, spring), (sill_z, slope(sill_z))])
        m.beam(cedar, (x, spring, sill_z), (x, ridge, head_z), .139, .154)
        m.beam(kelp, (x, ridge, head_z), (x, rear, yard), .155, .122)
    m.box(bluewood, ((split + x1) / 2, (rear + eave) / 2, yard), (x1 - split, rear - eave, .17))
    for x in (x0, x1):
        m.box(cedar, (x, eave - .06, .032), (.263, .17, 7.27))
    for x in (-5.98, -2.29, .27, 3.02, 6.16):
        m.box(cedar, (x, 3.343, -2.56), (.122, .16, 1.93))

    # Shallow canopy over the glass becomes a deep porch across the recessed shop door.
    roof(bluewood, -6.54, 1.31, -4.48, street + .08, 3.027, 3.28, .106)
    m.box(kelp, (-2.615, 3.123, -4.492), (7.89, .409, .11))
    m.box(cream, (-2.615, 3.348, -4.489), (7.95, .044, .16))
    m.sign("POPPY  SURF", (-2.49, 3.128, -4.555), 3.74, .329, color="#fff1d2")
    for x in (-6.19, -3.36, -.62, 1.18):
        m.beam(kelp, (x, 2.68, street - .10), (x, 3.043, -4.375), .049, .064)
    for x in (-4.78, -.05):
        m.box(glow, (x, 3.127, -3.99), (.88, .036, .081))

    # The front rack holds six finished lengths. Fins face the street at alternating angles.
    rack_z = -2.72
    m.box(kelp, (-3.40, .211, rack_z), (5.12, .182, .76))
    m.box(cedar, (-3.40, .327, rack_z), (5.20, .068, .82))
    m.box(bluewood, (-3.40, .414, rack_z + .22), (5.09, .11, .10))
    for x in (-5.82, -3.47, -.98):
        m.box(cedar, (x, .94, rack_z + .43), (.075, 1.16, .074))
    m.box(kelp, (-3.40, 1.44, rack_z + .422), (5.18, .095, .081))
    inventory = [
        (-5.52, -.08, -26, 5, "log", 2.52, .58, cream, coral, gold, 1, "single", indigo),
        (-4.70, .005, 26, -5, "fish", 1.93, .61, mint, kelp, cream, 4, "twin", gold),
        (-3.93, -.045, -33, 5, "pin", 2.34, .50, gold, cream, coral, 3, "three", kelp),
        (-3.10, .08, 32, -4, "squash", 2.06, .52, indigo, cream, mint, 1, "three", coral),
        (-2.30, -.01, -24, 6, "egg", 2.42, .59, coral, gold, cream, 2, "single", cream),
        (-1.43, -.075, 34, 3, "fish", 1.87, .62, cream, indigo, mint, 5, "twin", kelp),
    ]
    for x, dz, yaw, lean, kind, length, width, paint, rail, flash, scheme, fins, foil in inventory:
        pose = _upright(x, .376, rack_z + dz, yaw, lean, 8)
        _board(m, pose, kind, length, width, paint, rail, flash, cedar, scheme, fins, foil)
        for dx in (-.18, .18):
            m.box(rubber, (x + dx, 1.439, rack_z + .27), (.045, .050, .34))

    # Pale wall, hanging shop stock, folded goods and a staffed-size counter form the deeper retail layer.
    m.box(liner, (-2.68, 1.737, 2.45), (7.12, 3.23, .16))
    for x in (-5.60, -3.63):
        m.box(kelp, (x, 2.06, 2.288), (.094, .41, .17))
    _board(m, _upright(-5.79, 2.04, 2.221, 0, 88), "log", 2.63, .58,
           mint, cream, coral, cedar, 1, "single", indigo)
    for y in (.70, 1.17):
        m.box(cedar, (-4.27, y, 2.12), (3.53, .088, .43))
        for i in range(4):
            x = -5.54 + .77 * i
            for j in range(2 + i % 2):
                m.box((cream, indigo, coral, mint)[(i + j + int(10 * y)) % 4],
                      (x, y + .083 + j * .073, 2.10 + .013 * j), (.51 - j * .021, .068, .30))
    m.box(kelp, (-1.30, .21, .53), (1.78, .18, .63))
    m.box(bluewood, (-1.30, .671, .53), (1.84, .80, .68))
    for i in range(10):
        m.box(cedar, (-2.125 + i * .183, .687, .177), (.093, .69, .046))
    m.box(cream, (-1.30, 1.116, .53), (1.98, .10, .80))
    m.box(kelp, (-1.04, 1.238, .47), (.30, .145, .24))
    m.box(loft_dark, (-1.045, 1.342, .507), (.282, .126, .056))
    m.box(cedar, (-1.83, 1.193, .46), (.26, .047, .23))

    # Blue shaping walls carry raking lamps at rail height. A return shelters the stock room.
    m.box(shape_blue, (1.285, 1.73, 1.06), (.17, 3.22, 4.68))
    m.box(shape_blue, (4.26, 1.72, 1.63), (4.16, 3.20, .15))
    for x in (2.91, 4.52, 5.68):
        m.box(kelp, (x, 1.396, 1.50), (1.01, .16, .17))
        m.box(glow, (x, 1.40, 1.404), (.90, .066, .035))
    m.box(kelp, (1.396, 1.365, -.24), (.14, .18, 1.71))
    m.box(glow, (1.481, 1.36, -.24), (.033, .071, 1.62))
    m.box(bluewood, (4.53, .612, .98), (2.94, .89, .66))
    m.box(cedar, (4.53, 1.083, .97), (3.03, .104, .74))
    for x in (3.55, 4.49, 5.42):
        for y in (.47, .77):
            m.box(kelp, (x, y, .638), (.81, .245, .031))
            m.box(bright, (x, y + .047, .609), (.23, .024, .053))
    m.box(tin, (3.68, 1.169, .901), (.34, .064, .14))
    m.box(mint, (3.71, 1.227, .911), (.20, .08, .115))
    m.box(kelp, (3.75, 1.283, .91), (.114, .049, .054))
    for i in range(4):
        m.cyl((cream, gold, mint, coral)[i], (4.64 + i * .23, 1.214, 1.02), .074, .146, 12)

    # The unfinished blank rests on two free-standing cradles, with an ash stringer visible in the foam.
    heading = radians(16)
    def blank(u, v, d):
        return (2.50 + u * sin(heading) + v * cos(heading), 1.13 + d,
                -1.60 + u * cos(heading) - v * sin(heading))
    for v in (.58, 1.92):
        for s in (-1, 1):
            m.beam(kelp, blank(0, v, -.64), blank(s * .32, v - .11, -.96), .069, .081)
            m.beam(kelp, blank(s * .32, v - .26, -.98), blank(s * .32, v + .20, -.98), .081, .06)
            m.beam(tin, blank(0, v, -.22), blank(s * .155, v, -.093), .055)
            m.beam(rubber, blank(s * .13, v, -.075), blank(s * .242, v, -.040), .11, .068)
        m.beam(tin, blank(0, v, -.92), blank(0, v, -.19), .095)
    _board(m, blank, "egg", 2.66, .623, foam, foam, foam, cedar, 0, None, foam)
    for x in (2.47, 5.61):
        m.beam(kelp, (x, 3.27, -.82), (x, 3.01, -.82), .036)
    m.box(tin, (4.04, 2.973, -.82), (3.26, .085, .19))
    m.box(glow, (4.04, 2.923, -.82), (3.09, .022, .14))

    # A real laminated longboard rises above the promenade on a forked steel bracket.
    m.box(kelp, (-5.99, 3.338, -3.687), (.283, .66, .18))
    for y in (3.11, 3.55):
        m.beam(kelp, (-5.99, y, -3.74), (-5.88, y + .42, -4.000), .092)
    m.beam(kelp, (-5.88, 3.48, -4.000), (-5.49, 5.13, -3.980), .109)
    sign = _upright(-5.99, 3.14, -4.124, -22, 14)
    _board(m, sign, "egg", 3.71, .98, cream, coral, gold, cedar, 5, "single", indigo)
    # Four fired-enamel petals float just proud of the convex board face on a single stem.
    for a, b in (((.00, 1.33), (.015, 1.99)), ((.015, 1.68), (-.168, 1.81))):
        m.beam(kelp, sign(*a, -.064), sign(*b, -.064), .034, .032)
    for shift, turn, scale, hue in ((-.13, -42, .84, gold), (.09, 34, .94, gold),
                                    (-.06, -18, 1.00, coral), (.064, 14, .85, coral)):
        a = radians(turn)
        petal = [(-.042, 0), (-.108, .096), (-.110, .226), (-.084, .298),
                 (-.021, .326), (.058, .305), (.105, .241), (.092, .132), (.045, .040)]
        points = [(shift + (u * cos(a) + v * sin(a)) * scale, 1.91 + (-u * sin(a) + v * cos(a)) * scale)
                  for u, v in petal]
        depth = -.079 - .012 * scale - .016 * (hue == coral) - .008 * (shift > 0)
        for i in range(1, len(points) - 1):
            m.tri(hue, sign(*points[0], depth), sign(*points[i], depth), sign(*points[i + 1], depth))
