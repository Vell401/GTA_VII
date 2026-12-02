"""Caprietta Cabrio, a four-seat city convertible with a folding cloth hood."""
from math import cos, exp, pi, sin, tau

from coachwork import deck_surface, ellipse, end_inset, end_surface, patch, side_surface, stripe
from geometry import divisions, lerp, samples


SPEC = dict(
    id="caprietta", name="Caprietta Cabrio", category="compact",
    length=3.87, width=1.77, height=1.455, radius=.310, tire=.199,
    axles=(-1.235, 1.243), track=1.49, rim=(6, .674, "classic"),
    paint="#058edb", accent="#efeee3", trim="#d9d4c8", clearance=.160,
    roof="open", windshield_end=-.402, seat_style="touring",
    seats=(-.123, .756), doors=(-.842, .644), plate_text="CPR716",
    front_plate_y=.399, rear_plate_y=.747,
    body=[
        (-1.935, .733, .723, .744), (-1.865, .784, .774, .766),
        (-1.665, .842, .851, .815), (-1.365, .878, .918, .866),
        (-1.135, .881, .949, .911), (-.861, .870, .954, .955),
        (-.438, .861, .933, .937), (.024, .859, .923, .930),
        (.441, .866, .932, .941), (.816, .877, .961, .968),
        (1.243, .885, 1.009, 1.020), (1.546, .872, 1.040, 1.058),
        (1.781, .835, 1.028, 1.053), (1.888, .804, .990, 1.035),
        (1.935, .773, .968, 1.019),
    ],
    cabin=[
        (-.884, .948, .957, .754, .747), (-.769, .944, 1.092, .774, .728),
        (-.563, .934, 1.337, .780, .673), (-.435, .930, 1.438, .781, .642),
        (-.402, .929, 1.455, .781, .635), (-.123, .921, 1.263, .782, .684),
        (.289, .926, 1.108, .784, .740), (.756, .954, 1.048, .784, .751),
        (1.093, .986, 1.029, .773, .758), (1.363, 1.022, 1.025, .753, .750),
    ],
    deck_open=[(-.884, 1.363, .744)],
)


def flank(z, t):
    door = exp(-((z + .065) / .86) ** 4)
    waist = .65 + .06 * sin(1.7 * z)
    return door * (.016 * exp(-((t - waist) / .091) ** 2)
                   - .041 * exp(-((t - .36) / .240) ** 2))


def _interior(g):
    # Door cards turn under the belt moulding and close against the cabin carpet.
    stations = divisions(g.cabin.z, .19)
    for side in (-1, 1):
        last = None
        rail = []
        for z in stations:
            x, y, _ = g.cabin_side(z, 0)
            row = [(side * (x - dx), yy, z) for dx, yy in (
                (.095, .357), (.035, y - .270), (.048, y - .154),
                (.021, y - .086), (.010, y - .013), (0, y))]
            if last:
                for j, mat in enumerate(("dark", "leather", SPEC["trim"], "leather", "rubber")):
                    g.quad(mat, last[j], row[j], row[j + 1], last[j + 1], (-side, 0, 0))
                g.quad("rubber", (0, .357, last[0][2]), last[0], row[0],
                       (0, .357, z), (0, 1, 0))
            rail.append((side * x, y + .005, z))
            last = row
        rail.extend(g.deck_point(z, side * x, .005) for z, x in
                    ((1.447, .746), (1.534, .725), (1.606, .673),
                     (1.643, .578), (1.655, .415), (1.661, .209), (1.663, 0)))
        for a, b in zip(rail, rail[1:]):
            g.beam("metal", a, b, .009)

    for z, facing in ((g.cowl, 1), (g.tailglass, -1)):
        w, y, _ = g.cabin_side(z, 0)
        g.quad("leather", (-w + .008, y - .012, z), (w - .008, y - .012, z),
               (w - .094, .355, z), (-w + .094, .355, z), (0, 0, facing))

    # The oyster upholstery wraps around each backrest, visible from the street.
    for seat in SPEC["seats"]:
        w, sill, _ = g.cabin_side(seat, 0)
        pitch = (w - .047) * .51
        half = min(.267, (w - .047) * .33)
        cushion, back = sill - .29, min(sill + .365, SPEC["height"] - .095) - .155
        for side in (-1, 1):
            last = None
            for h, width, offset in ((.12, .48, .222), (.43, .64, .236),
                                     (.85, .62, .290), (.970, .47, .293)):
                y = lerp(cushion, back, h)
                row = [(side * pitch + u * width * half, y,
                        seat + offset + .006 * (1 - u * u))
                       for u in (-1, -.62, 0, .62, 1)]
                if last:
                    for j in range(len(row) - 1):
                        g.quad(SPEC["trim"], last[j], last[j + 1],
                               row[j + 1], row[j], (0, 0, 1))
                last = row
    g.loft("leather", [(.576, .112, .536, .639), (.650, .149, .534, .685),
                       (.873, .147, .534, .687), (.984, .123, .562, .665)])


def _folded_hood(g):
    # A single closed textile shell doubles back on itself at each transverse bow.
    # Its ends draw forward into the quarter wells beside the rear backrests.
    section = [
        (1.207, -.040, .649), (1.191, .033, .690), (1.201, .096, .701),
        (1.233, .118, .698), (1.321, .115, .690), (1.358, .100, .683),
        (1.344, .078, .680), (1.423, .085, .704), (1.461, .068, .717),
        (1.447, .047, .709), (1.508, .052, .722), (1.548, .036, .708),
        (1.535, .014, .696), (1.572, .016, .687), (1.592, -.007, .673),
        (1.549, -.027, .654),
    ]
    face_materials = ("leather", "#252c37", "#353d48", "#343b46", "#333a43",
                      "rubber", "#29313b", "#363f4b", "rubber", "#2c333d",
                      "#38404b", "rubber", "#2b3441", "leather", "rubber", "dark")
    rings = []
    for u in samples(-1, 1, .125):
        edge = abs(u) ** 3
        row = []
        for j, (z, lift, width) in enumerate(section):
            x = u * width
            z -= .104 * edge
            sag = .010 * cos(2 * pi * u + .18 * j) * (1 - u * u)
            row.append(g.deck_point(z, x, lift * (1 - .40 * edge) + sag))
        rings.append(row)
    for a, b in zip(rings, rings[1:]):
        for j, mat in enumerate(face_materials):
            k = (j + 1) % len(a)
            normal = (0, section[k][0] - section[j][0], section[j][1] - section[k][1])
            g.quad(mat, a[j], b[j], b[k], a[k], normal)
    for side, row in ((-1, rings[0]), (1, rings[-1])):
        # A fan from the lower hem closes the fabric end beneath its folded lips.
        center = (side * .675, g.body(1.297)[2] + .006, 1.292)
        for j in range(len(row)):
            g.tri("leather", center, row[j], row[(j + 1) % len(row)], (side, 0, 0))


def _stripes(g, side):
    upper = deck_surface(g, side)
    # Two broad cream ribbons separated by a sliver of blue continue over the boot.
    for front, back, center in ((g.front, -.959, .097), (1.620, g.rear, .096)):
        stripe(g, "accent", [(front, center), (back, center)], .136, upper, .005,
               (0, 1, 0), max_step=.065)
    for end, z, bottom in ((-1, g.front, .640), (1, g.rear, .535)):
        face = end_surface(g, end, side)
        top = upper(z, .096)[1]
        stripe(g, "accent", [(.096, bottom), (.096, top)], .136, face, .005,
               (0, 0, end), max_step=.07)
    stripe(g, "rubber", [(-1.914, .435), (-1.778, .487), (-1.498, .541),
                         (-1.188, .601), (-.962, .642)], .006, upper, .004,
           (0, 1, 0), max_step=.068)


def _nose(g):
    face, front = end_surface(g, -1), (0, 0, -1)
    grille = [(-.420, .000), (-.380, .044), (-.226, .061), (.226, .061),
              (.380, .044), (.420, .000), (.387, -.033), (.230, -.047),
              (-.230, -.047), (-.387, -.033)]
    end_inset(g, -1, 1, 0, .574, grille, [(1, 1, .017, "paint"),
              (.969, .83, .019, "metal"), (.937, .73, .006, "dark")], "#19222a")
    stripe(g, "metal", [(-.328, .579), (-.140, .591), (.140, .591), (.328, .579)],
           .012, face, .019, front)
    intake = [(-.614, -.027), (-.540, .045), (-.395, .082), (.395, .082),
              (.540, .045), (.614, -.027), (.558, -.077), (.373, -.096),
              (-.373, -.096), (-.558, -.077)]
    end_inset(g, -1, 1, 0, .346, intake, [(.99, .98, .020, "paint"),
              (.952, .79, .027, "dark"), (.904, .64, .006, "carbon")], "#172026")
    for side in (-1, 1):
        eye = end_surface(g, -1, side)
        lens = [(-.119, -.027), (-.103, .030), (-.065, .087), (.001, .109),
                (.065, .104), (.104, .076), (.119, .028), (.115, -.048),
                (.087, -.091), (.033, -.100), (-.044, -.081), (-.095, -.057)]
        end_inset(g, -1, side, .557, .598, lens, [(.986, .98, .023, "dark"),
                  (.935, .92, .033, "chrome"), (.870, .84, .013, "metal")], "#354550")
        halo = [(.484, .569), (.477, .596), (.489, .633), (.519, .665),
                (.558, .684), (.606, .679), (.637, .655), (.651, .624), (.650, .601)]
        stripe(g, "lamp", halo, .014, eye, .036, front, max_step=.045)
        end_inset(g, -1, side, .558, .609, ellipse(.051, .043, 16),
                  [(.95, .96, .031, "chrome"), (.74, .73, .023, "dark")],
                  "#bfdae1", base_gap=.014, max_step=.044)
        stripe(g, "amber", [(.595, .541), (.626, .546), (.642, .562)],
               .012, eye, .031, front)
        for y in (.310, .354):
            stripe(g, "carbon", [(.186, y), (.359, y), (.491, y + .003)],
                   .012, eye, .017, front)


def _tail(g):
    face, aft = end_surface(g, 1), (0, 0, 1)
    well = [(-.247, .066), (-.208, .101), (.208, .101), (.247, .066),
            (.221, -.085), (.180, -.100), (-.180, -.100), (-.221, -.085)]
    end_inset(g, 1, 1, 0, .745, well, [(1, 1, .016, "paint"),
              (.94, .94, .023, "paint"), (.83, .83, .006, "dark")], "paint")
    valance = [(-.695, -.108), (-.669, -.035), (-.618, .064), (-.542, .093),
               (-.316, .107), (.316, .107), (.542, .093), (.618, .064),
               (.669, -.035), (.695, -.108), (.568, -.087), (.418, -.063),
               (.170, -.048), (-.170, -.048), (-.418, -.063), (-.568, -.087)]
    end_inset(g, 1, 1, 0, .326, valance, [(.990, .96, .022, "paint"),
              (.971, .87, .028, "dark"), (.921, .76, .009, "rubber")], "dark")
    stripe(g, "dark", [(-.173, .986), (-.128, .991), (.128, .991), (.173, .986)],
           .023, face, .017, aft)
    stripe(g, "brake", [(-.143, .988), (-.112, .991), (.112, .991), (.143, .988)],
           .013, face, .022, aft)
    for side in (-1, 1):
        eye = end_surface(g, 1, side)
        surround = [(-.088, .121), (-.061, .149), (.034, .150), (.076, .136),
                    (.099, .098), (.105, .053), (.101, -.104), (.085, -.133),
                    (.051, -.148), (-.063, -.146), (-.096, -.123), (-.100, .068)]
        end_inset(g, 1, side, .607, .802, surround, [(.987, .981, .018, "dark"),
                  (.945, .948, .026, "metal"), (.899, .913, .037, "#902c37"),
                  (.779, .801, .020, "#711e2b")], "#60202b", max_step=.064)
        red_upper = [(.539, .855), (.552, .898), (.572, .913), (.636, .914),
                     (.659, .901), (.677, .876), (.679, .843), (.655, .831),
                     (.549, .833)]
        red_lower = [(.540, .754), (.672, .754), (.672, .713), (.657, .694),
                     (.566, .691), (.544, .702)]
        patch(g, "brake", red_upper, eye, .036, aft, max_step=.065)
        patch(g, "brake", red_lower, eye, .034, aft, max_step=.065)
        stripe(g, "#c55338", [(.542, .794), (.610, .795), (.676, .798)],
               .019, eye, .031, aft)
        stripe(g, "rubber", [(.507, .989), (.506, .816), (.505, .684), (.487, .583),
                             (.451, .547), (.398, .531), (.219, .525), (0, .525)],
               .007, eye, .004, aft)
        stripe(g, "#81303a", [(.449, .379), (.523, .376), (.575, .368)],
               .023, eye, .021, aft)
        stripe(g, "plate", [(.420, .380), (.465, .379)], .012, eye, .024, aft)

    # The rolled ends sit below the valance on short, visibly open tailpipes.
    for x in (-.062, .062):
        rings = []
        y = .245
        z = face(x, y, .017)[2]
        for rx, ry, depth in ((.048, .043, -.079), (.054, .049, .029),
                              (.053, .048, .048), (.043, .039, .048),
                              (.041, .037, .017), (.039, .035, .006)):
            rings.append([(x + rx * cos(tau * i / 20), y + ry * sin(tau * i / 20),
                           z + depth + .009 * sin(tau * i / 20)) for i in range(20)])
        for k, mat in enumerate(("metal", "chrome", "chrome", "metal", "dark")):
            for i, a in enumerate(rings[k]):
                j = (i + 1) % 20
                ang = (i + .5) * tau / 20
                out = (cos(ang), sin(ang), 0) if k < 2 else (
                    (0, 0, 1) if k == 2 else (-cos(ang), -sin(ang), .05))
                g.quad(mat, a, rings[k][j], rings[k + 1][j], rings[k + 1][i], out)
        for i, a in enumerate(rings[-1]):
            g.tri("#14191c", (x, y, z + .004), a, rings[-1][(i + 1) % 20], aft)


def detail(g):
    _interior(g)
    _folded_hood(g)
    for side in (-1, 1):
        _stripes(g, side)
        flank_skin = side_surface(g, side)
        stripe(g, "dark", [(-.834, .232), (-.688, .213), (-.351, .208),
                           (.435, .211), (.699, .221), (.844, .247)],
               .032, flank_skin, .008, (side, 0, 0))
    _nose(g)
    _tail(g)
