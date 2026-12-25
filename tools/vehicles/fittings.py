"""Cabin upholstery, controls, coachwork fittings and rolling stock, in metres."""

from math import cos, hypot, sin, sqrt, tau

from coachwork import side_surface, stripe
from geometry import _roof_stations, add, cross, divisions, mul, parametric, sub, unit


def _mix(a, b, amount):
    return a + (b - a) * amount


def _soft_seat(g, material, x, sections):
    """Horizontal upholstery sections (height, half width, half depth, centre Z)."""
    last = None
    corners = ((-.72, -1), (.72, -1), (1, -.62), (1, .61),
               (.70, 1), (-.70, 1), (-1, .61), (-1, -.62))
    for y, w, d, z in sections:
        ring = [(x + u * w, y, z + v * d) for u, v in corners]
        if last:
            for i, (u, v) in enumerate(corners):
                j = (i + 1) % len(ring)
                g.quad(material, last[i], last[j], ring[j], ring[i],
                       (u + corners[j][0], 0, v + corners[j][1]))
        for i in range(1, len(ring) - 1):
            if last is None or y == sections[-1][0]:
                g.tri(material, ring[0], ring[i], ring[i + 1],
                      (0, 1 if last else -1, 0))
        last = ring


def _seat(g, spec, x, z, half, sport, distant=False):
    base = g.cabin_side(z, 0)[1]
    head_z = min(z + .245, spec["cabin"][-1][0] - .12)
    if spec.get("roof") == "open":
        head_limit = spec["height"] - .095
    else:
        head_limit = g.cabin_top(head_z, .55)[1] - .060
    head_top = min(base + (.335 if sport else .365), head_limit)
    cushion_y = min(base - (.32 if sport else .29), head_top - .47)
    back_y = head_top - .155
    insert = spec.get("trim", "#78665b" if sport else "#806e61")
    shell = "leather"
    if distant:
        # A convertible still shows the upper seat silhouette from the street.
        height = back_y - cushion_y
        g.box(shell, (x, back_y - height * .5, head_z - .034),
              (half * 1.64, height, .118))
        g.ellipsoid(insert, (x, head_top - .067, head_z), (half * .52, .071, .069), 6, 4)
        return

    _soft_seat(g, shell, x, [
        (cushion_y - .09, half * .85, .173, z + .016),
        (cushion_y - .050, half, .219, z),
        (cushion_y + .016, half * .97, .224, z - .007),
        (cushion_y + .035, half * .84, .199, z - .010),
    ])
    _soft_seat(g, insert, x, [
        (cushion_y + .030, half * .59, .195, z - .013),
        (cushion_y + .047, half * .65, .185, z - .013),
    ])
    for side in (-1, 1):
        _soft_seat(g, shell, x + side * half * .78, [
            (cushion_y + .002, half * .23, .171, z + .016),
            (cushion_y + .061, half * .18, .152, z + .015),
            (cushion_y + .078, half * .105, .118, z + .041),
        ])

    lumbar_y = _mix(cushion_y, back_y, .43)
    shoulder_y = _mix(cushion_y, back_y, .85)
    _soft_seat(g, shell, x, [
        (cushion_y - .025, half * .91, .073, z + .140),
        (lumbar_y, half * .90, .071, z + .164),
        (shoulder_y, half * (.98 if sport else .91), .062, head_z - .018),
        (back_y, half * (.67 if sport else .78), .047, head_z),
    ])
    _soft_seat(g, insert, x, [
        (cushion_y + .068, half * .61, .016, z + .075),
        (lumbar_y, half * .63, .019, z + .094),
        (shoulder_y, half * .69, .016, head_z - .087),
        (back_y - .017, half * .51, .010, head_z - .050),
    ])
    if sport:
        for side in (-1, 1):
            _soft_seat(g, shell, x + side * half * .75, [
                (cushion_y + .09, half * .14, .040, z + .084),
                (lumbar_y, half * .21, .061, z + .102),
                (shoulder_y, half * .17, .044, head_z - .050),
                (back_y - .03, half * .10, .016, head_z - .038),
            ])
    for side in (-1, 1):
        g.cylinder("metal", (x + side * .054, back_y - .003, head_z),
                   (x + side * .054, back_y + .042, head_z), .008, 6)
    _soft_seat(g, insert, x, [
        (back_y + .027, half * .36, .043, head_z),
        (back_y + .059, half * .50, .064, head_z),
        (head_top - .037, half * .49, .063, head_z + .006),
        (head_top, half * .34, .043, head_z + .011),
    ])


def _steering(g, x, y, z, radius, distant=False):
    # Wheel plane tilts toward the windscreen. The short oval is the airbag pad.
    tilt = .30
    up = sqrt(1 - tilt * tilt)
    n = (0, tilt, up)

    def at(u, v, depth=0):
        return (x + u, y + up * v + tilt * depth, z - tilt * v + up * depth)

    def rim(a, b):
        section = .015
        distance = radius + section * cos(b)
        p = at(cos(a) * distance, sin(a) * distance, section * sin(b))
        normal = (cos(a) * cos(b), up * sin(a) * cos(b) + tilt * sin(b),
                  -tilt * sin(a) * cos(b) + up * sin(b))
        return p, normal

    segments, section = (8, 3) if distant else (24, 6)
    for i in range(segments):
        for j in range(section):
            face = [rim(a * tau / segments, b * tau / section)
                    for a, b in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))]
            points, normals = zip(*face)
            g.quad("leather", *points, normals[0], normals=normals)
    for sign in (-1, 1):
        g.quad("metal", at(sign * .036, .005), at(sign * radius * .95, .031),
               at(sign * radius * .97, .005), at(sign * .043, -.020), n)
    g.quad("metal", at(-.031, -.02), at(.031, -.02), at(.013, -radius),
           at(-.013, -radius), n)
    if distant:
        g.cylinder("dark", at(0, 0, -.16), at(0, 0, .018), .053, 4)
        return
    g.cylinder("dark", at(0, 0, -.16), at(0, 0, -.003), .042, 10)
    g.ellipsoid("leather", at(0, -.004, .008), (.061, .044, .026), 12, 6)


def _driver_face(g, x, top, z, cut):
    """Details share the three driver slots so a parked cabin stays empty."""
    def at(u, drop, depth):
        return x + u, top - drop, z + depth

    skin, dark = "driver_skin", "driver_hair"
    # Wrap the lenses back towards the ears. A deeper lower rim and a
    # different parting distinguish the touring cut from the sport one.
    if cut in (0, 2, 4):
        lens = [(.009, .095), (.022, .085), (.053, .084), (.067, .092),
                (.065, .110), (.048, .126), (.027, .124), (.012, .112)]
    else:
        lens = [(.007, .092), (.014, .086), (.059, .082), (.073, .087),
                (.069, .112), (.054, .119), (.024, .118), (.011, .112)]
    g.cylinder(dark, at(-.012, .095, -.099), at(.012, .095, -.099), .0038, 6)
    for side in (-1, 1):
        g.ellipsoid(skin, at(side * .069, .121, .003), (.014, .027, .016), 7, 4)
        front = [at(side * u, v, -.104 + .31 * u) for u, v in lens]
        back = [add(p, (0, 0, .006)) for p in front]
        for i, (u, v) in enumerate(lens):
            j = (i + 1) % len(lens)
            g.quad(dark, front[i], front[j], back[j], back[i],
                   (side * (lens[j][1] - v), lens[j][0] - u, 0))
        for i in range(1, len(lens) - 1):
            g.tri(dark, front[0], front[i], front[i + 1], (0, 0, -1))
            g.tri(dark, back[0], back[i], back[i + 1], (0, 0, 1))
        g.cylinder(dark, at(side * .064, .093, -.082), at(side * .078, .105, .004), .004, 5)

        # A tapered nose bridge meets the cheek beneath each lens.
        ridge, tip = at(0, .092, -.095), at(0, .137, -.112)
        wing = at(side * .015, .141, -.090)
        g.quad(skin, ridge, tip, wing, at(side * .009, .102, -.085), (side, 0, -1))
        g.tri(skin, tip, at(0, .148, -.090), wing, (side, -1, 0))
        g.quad(dark, at(0, .159, -.091), at(side * .020, .158, -.085),
               at(side * .020, .160, -.085), at(0, .163, -.090), (0, 0, -1))


def _driver(g, spec, x, seat_z, wheel_y, wheel_z, distant=False):
    """Driver fragments use the same trim atlas, with parked visibility set by the traffic shader."""
    sill = g.cabin_side(seat_z, 0)[1]
    head_z = seat_z + .058
    head_top = min(sill + .347, spec["height"] - .066)
    if spec.get("roof") != "open":
        head_top = min(head_top, g.cabin_top(head_z, -.52)[1] - .051)
    shoulder = head_top - .245
    waist = min(shoulder - .251, sill - .191)
    if distant:
        g.ellipsoid("driver_cloth", (x, shoulder - .115, seat_z + .04), (.193, .179, .106), 6, 4)
        g.ellipsoid("driver_skin", (x, head_top - .112, head_z), (.077, .110, .094), 7, 4)
        g.ellipsoid("driver_hair", (x, head_top - .058, head_z + .014), (.081, .060, .093), 7, 3)
        return
    cut = sum((i + 1) * ord(c) for i, c in enumerate(spec["id"])) % 5
    part = (-1, 0, 1, 1, -1)[cut]
    fringe = (.038, .002, .019, .032, .027)[cut]
    long = cut in (0, 4)

    def contour(rows, count, head=False):
        # Share tangent normals across the hairline and along the jaw. The
        # first two rings continue straight into the neck inside the collar.
        grid = []
        for k, (y, width, depth, offset) in enumerate(rows):
            ring = []
            for i in range(count):
                u, v = sin(tau * i / count), cos(tau * i / count)
                sweep = max(0., v) * (.55 + part * u * .55) if head else 0.
                dx = part * .012 if head and k >= 7 else 0.
                drop = fringe * sweep if head and k == 6 else 0.
                fall = max(0., .45 - v) if long and head and 2 <= k <= 6 else 0.
                crown = (fringe * sweep if k == 7 else drop * .6)
                ring.append((x + u * (width + .013 * fall) + dx, y - drop,
                             head_z + offset - v * depth + .009 * fall - crown))
            grid.append(ring)
        normals = []
        for k, row in enumerate(grid):
            above, below = grid[min(k + 1, len(grid) - 1)], grid[max(0, k - 1)]
            normals.append([unit(cross(sub(above[i], below[i]), sub(row[(i + 1) % count], row[i - 1])))
                            for i in range(count)])
        for k in range(1, len(grid)):
            lo, hi = grid[k - 1], grid[k]
            n, m = normals[k - 1], normals[k]
            for i in range(count):
                j = (i + 1) % count
                v = cos(tau * (i + .5) / count)
                hair = k >= 7 or (k >= 4 and v < .17) or (k >= 2 and v < (.14 if long else -.50))
                material = ("driver_hair" if hair else "driver_skin") if head else "driver_cloth"
                g.quad(material, lo[i], hi[i], hi[j], lo[j], add(n[i], m[j]), (n[i], m[i], m[j], n[j]))
        for i in range(1, count - 1):
            g.tri("driver_hair" if head else "driver_cloth", grid[-1][0], grid[-1][i], grid[-1][i + 1],
                  (0, 1, 0), (normals[-1][0], normals[-1][i], normals[-1][i + 1]))

    contour([(waist - .075, .132, .081, -.035), (waist, .143, .095, -.036),
             (shoulder - .095, .180, .096, -.014), (shoulder - .035, .193, .085, .002),
             (shoulder + .005, .141, .070, .008), (shoulder + .019, .063, .056, .005),
             (shoulder + .030, .055, .048, .004)], 12)
    contour([(head_top - .250, .046, .044, .005), (head_top - .211, .046, .045, .004),
             (head_top - .198, .042, .061, -.010), (head_top - .176, .055, .075, -.012),
             (head_top - .140, .068, .087, -.006), (head_top - .091, .075, .092, .001),
             (head_top - .055, .076, .089, .009), (head_top - .020, .062, .079, .010),
             (head_top, .022, .036, .008)], 16, head=True)
    _driver_face(g, x, head_top, head_z, cut)
    for side in (-1, 1):
        elbow = (x + side * .184, wheel_y - .128, seat_z - .118)
        hand = (x + side * .132, wheel_y + .059, wheel_z - .009)
        sleeve = (x + side * .144, shoulder - .044, head_z + .004)
        g.ellipsoid("driver_cloth", sleeve, (.054, .054, .054), 8, 4)
        g.cylinder("driver_cloth", sleeve, elbow, .051, 9)
        g.cylinder("driver_skin", elbow, hand, .031, 9)
        g.ellipsoid("driver_skin", hand, (.031, .038, .033), 8, 5)
        g.cylinder("driver_cloth", (x + side * .080, waist - .050, seat_z + .022),
                   (x + side * .116, waist - .058, seat_z - .284), .064, 9)


def _cabin_ceiling(g, spec):
    if spec.get("roof") == "open" or g.backlight <= g.header:
        return

    stations = [z for z in _roof_stations(g, False) if g.header <= z <= g.backlight]
    across = (-1., -.855, -.612, -.306, 0., .306, .612, .855, 1.)

    def lining(z, u):
        # Leave room to turn the headlining up into the weatherstrip. On a
        # bulkhead the glass height can fall to a few mm in the last row.
        height = g.cabin_side(z, 1)[1] - g.cabin_side(z, 0)[1]
        x, y, depth = g.cabin_top(z, u, -min(.036, height * .38))
        return x - .017 * u, y, depth

    parametric(g, "leather", stations, across, lining, (0, -1, 0))
    for z, facing in ((g.header, -1), (g.backlight, 1)):
        for a, b in zip(across, across[1:]):
            g.quad("dark", lining(z, a), lining(z, b), g.cabin_top(z, b),
                   g.cabin_top(z, a), (0, 0, facing))
    for side in (-1, 1):
        for a, b in zip(stations, stations[1:]):
            g.quad("leather", lining(a, side), lining(b, side), g.cabin_side(b, .947, side),
                   g.cabin_side(a, .947, side), (-side, -.4, 0))

    # A panel van can have its bulkhead right at the end of the ceiling.
    if not spec["seats"] or g.tailglass - g.backlight < .035 or not spec.get("rearview_mirror", True):
        return
    z = g.header + min(.040, (g.backlight - g.header) * .22)
    _, roof_y, roof_z = lining(z, 0)
    if roof_y - g.cabin_side(z, 0)[1] < .19:
        return
    pad = (0, roof_y + .003, roof_z)
    g.ellipsoid("dark", pad, (.022, .010, .025), 8, 4)

    # The glass faces rearward and is turned slightly toward the left seat.
    def point(x, y, depth):
        return x, roof_y - .091 + y, roof_z + .068 + .145 * x + depth

    g.cylinder("dark", pad, point(0, .012, -.018), .008, 8)
    outline = [(-.112, .016), (-.102, .030), (.098, .030), (.113, .018),
               (.113, -.013), (.099, -.028), (-.096, -.028), (-.111, -.017)]
    back = [point(x * .89, y * .86, -.021) for x, y in outline]
    lip = [point(x, y, .004) for x, y in outline]
    face = [point(x * .93, y * .78, .002) for x, y in outline]
    for i, (x, y) in enumerate(outline):
        j = (i + 1) % len(outline)
        g.quad("dark", back[i], back[j], lip[j], lip[i],
               (x + outline[j][0], y + outline[j][1], -.005))
        g.quad("dark", lip[i], lip[j], face[j], face[i], (0, 0, 1))
    for i in range(1, len(outline) - 1):
        g.tri("dark", back[0], back[i], back[i + 1], (0, 0, -1))
        g.tri("chrome", face[0], face[i], face[i + 1], (-.145, 0, 1))


def _interior(g, spec, distant=False):
    rows = spec["seats"]
    cabin = spec["cabin"]
    if not rows:
        return
    sport = spec.get("seat_style", "sport" if spec["height"] <= 1.39 else "touring") == "sport"
    front_z = rows[0]
    sill = g.cabin_side(front_z, 0)[1]
    inner_width = abs(g.cabin_side(front_z, 0)[0]) - .047
    driver_x = -inner_width * .51
    for z in rows:
        width = abs(g.cabin_side(z, 0)[0]) - .047
        for side in (-1, 1):
            _seat(g, spec, side * width * .51, z, min(.267, width * .33), sport, distant)
    dash_front = cabin[0][0] + .047
    dash_back = max(dash_front + .16, front_z - .455)
    dash_width = min(inner_width, abs(g.cabin_side(dash_back, 0)[0]) - .037)
    dash_y = min(cabin[0][1] + .025, g.cabin_top(dash_front, .76)[1] - .018)
    face_z = dash_back + .069
    wheel_z = max(face_z + .085, front_z - .318)
    wheel_radius = .150 if sport else .164
    wheel_y = sill + .004
    if spec.get("roof") != "open":
        wheel_y = min(wheel_y, g.cabin_top(wheel_z, -.52)[1] - wheel_radius - .033)
    if distant:
        # Open cars expose the dashboard and the driver's reach against
        # the sky. Keep these connected at the same landmarks as the cabin.
        g.box("leather", (0, dash_y - .051, (dash_front + dash_back) * .5),
              (dash_width * 2, .120, dash_back - dash_front))
        g.ellipsoid("leather", (driver_x, dash_y + .019, face_z - .090),
                    (.196, .072, .122), 6, 3)
        _steering(g, driver_x, wheel_y, wheel_z, wheel_radius, distant=True)
        _driver(g, spec, driver_x, front_z, wheel_y, wheel_z, distant=True)
        shoulder_y = min(sill + .347, spec["height"] - .066) - .281
        for side in (-1, 1):
            upper = (driver_x + side * .144, shoulder_y, front_z + .062)
            elbow = (driver_x + side * .184, wheel_y - .128, front_z - .118)
            hand = (driver_x + side * .132, wheel_y + .059, wheel_z - .009)
            g.cylinder("driver_cloth", upper, elbow, .052, 4)
            g.cylinder("driver_skin", elbow, hand, .034, 4)
        return

    # Crown the crash pad across the cabin. The driver's binnacle has its own hood.
    previous = None
    for t in (-1, -.82, -.46, 0, .46, .82, 1):
        x = t * dash_width
        curve = 1 - t * t
        front = dash_front + .087 * (1 - curve)
        back = dash_back + .043 * curve
        row = [(x, dash_y - .055, front), (x, dash_y + .004 * curve, front + .054),
               (x, dash_y + .018 * curve, back - .065), (x, dash_y - .008, back),
               (x, dash_y - .126, back - .014)]
        if previous:
            for i, normal in enumerate(((0, 1, -1), (0, 1, 0), (0, 1, 1), (0, 0, 1))):
                g.quad("leather" if i < 3 else "dark", previous[i], row[i],
                       row[i + 1], previous[i + 1], normal)
        previous = row
    g.ellipsoid("leather", (driver_x, dash_y + .019, face_z - .090),
                (.196, .072, .122), 14, 6)
    g.box("dark", (driver_x, dash_y + .013, face_z),
          (.310, .085, .022), bevel=.018)
    for side in (-1, 1):
        cx = driver_x + side * .064
        g.cylinder("metal", (cx, dash_y + .016, face_z + .010),
                   (cx, dash_y + .016, face_z + .015), .033, 14)
        g.cylinder("dark", (cx, dash_y + .016, face_z + .016),
                   (cx, dash_y + .016, face_z + .018), .028, 14)
        g.beam("plate", (cx, dash_y + .016, face_z + .020),
               (cx + side * .015, dash_y + .029, face_z + .020), .0025)
    for vent_x in (-dash_width * .82, dash_width * .08, dash_width * .82):
        vz = dash_back + .043 * (1 - (vent_x / dash_width) ** 2) + .002
        g.box("dark", (vent_x, dash_y - .049, vz), (.130, .035, .012), bevel=.006)
        g.box("metal", (vent_x, dash_y - .048, vz + .008), (.116, .003, .005))

    _steering(g, driver_x, wheel_y, wheel_z, wheel_radius)
    _driver(g, spec, driver_x, front_z, wheel_y, wheel_z)

    console_y = sill - .221
    console_rear = max(front_z + .044, min(cabin[-1][0] - .10, front_z + .28))
    tunnel_start = min(dash_back - .06, front_z - .14)
    g.loft("dark", [(tunnel_start, .105, console_y - .15, dash_y - .06),
                    (_mix(tunnel_start, front_z, .55), .095, console_y - .14, console_y + .035),
                    (front_z + .008, .091, console_y - .11, console_y + .016),
                    (console_rear, .096, console_y - .10, console_y + .038)])
    knob_z = _mix(dash_back, front_z, .55)
    g.box("metal", (0, console_y + .031, knob_z), (.095, .011, .119), bevel=.005)
    g.cylinder("dark", (0, console_y + .025, knob_z), (0, console_y + .080, knob_z + .013), .011, 8)
    g.ellipsoid("leather", (0, console_y + .084, knob_z + .013), (.024, .023, .034), 10, 5)
    g.box("leather", (0, console_y + .045, _mix(front_z, console_rear, .62)),
          (.153, .058, max(.10, console_rear - front_z)), bevel=.021)

    # Upholstered armrests sit on the interior faces of the door cards.
    for z in rows:
        width = abs(g.cabin_side(z, 0)[0])
        for side in (-1, 1):
            ax = side * (width - .070)
            ay = g.cabin_side(z, 0)[1] - .108
            g.box("leather", (ax, ay, z - .086), (.10, .070, .390), bevel=.022)
            g.beam("metal", (ax - side * .050, ay + .033, z - .19),
                   (ax - side * .055, ay + .045, z - .094), .009)


def _mirror_base(g, z, side=1, rise=0, gap=0):
    drop = .034 if g.spec["category"] == "classic" else .043
    return g.side_point(z, g.body(z)[1] - drop + rise, side, gap)


def _mirror_layout(g):
    """Door mounting point, housing centre and half sizes, measured on the right."""
    spec = g.spec
    category = spec["category"]
    if category == "transit":
        w, h = .103, .142
    elif category in ("service", "utility") or spec["height"] > 2.1:
        w, h = .111, .088
    elif category in ("suv", "pickup", "van"):
        w, h = .115, .074
    elif category in ("supercar", "sport"):
        w, h = .097, .048
    elif category == "classic":
        w, h = .092, .059
    else:
        w, h = .105, .059

    # Keep the entire footprint behind the door shut, even on a cab-over.
    # Sample the pressing below its rolled shoulder, never the glazing.
    z = max(g.cowl + .176, _mix(g.cowl, g.header, .45))
    if spec["doors"]:
        z = max(z, spec["doors"][0] + .111)
    foot = _mirror_base(g, z)
    # Allow for flared wings without extending to the tips of service tools.
    x = max(foot[0] + w + .020, min(spec["width"] * .5 + .040, foot[0] + .194))
    y = max(g.body(z)[1], g.cabin_side(z, 0)[1]) + h + .033
    return z, (x, y, foot[2] + .033), w, h


def mirror_center(g, side):
    """Anchor for extra steady bars on truck mirrors."""
    _, (x, y, z), _, _ = _mirror_layout(g)
    return side * x, y, z


def mirror_stay(g, side, z, y, finish, radius):
    """Brace a truck's lower mirror to a second boss on the door."""
    mx, my, mz = mirror_center(g, side)
    g.cylinder("dark", g.side_point(z, y, side, -.008), g.side_point(z, y, side, .013),
               2.15 * radius, 8)
    g.beam(finish, g.side_point(z, y, side, .006),
           (mx - side * .023, my - .045, mz - .012), radius)


def _mirror_arm(g, side, station, center, w, h):
    x, y, z = _mirror_base(g, station)
    mx, my, mz = center
    if g.spec["category"] == "classic":
        # A low oval gasket clears the painted coachline on the door.
        section = [(-cos(i * tau / 8), sin(i * tau / 8)) for i in range(8)]
        length, height, finish = .048, .022, "metal"
    else:
        section = ((-1, .06), (-.77, .77), (.48, 1), (.94, .72),
                   (1, .29), (.16, -.84), (-.53, -1), (-.90, -.59))
        length, height, finish = .060, .029, "dark"

    def pad(scale, gap):
        return [_mirror_base(g, station + u * length * scale, side, v * height * scale, gap)
                for u, v in section]

    # Rotate the section as the arm turns up into the underside of the cap.
    def neck(cx, cy, cz, dx, dy, depth):
        return [(side * (cx - dx * v), cy + dy * v, cz + depth * u) for u, v in section]

    pivot = mx - .46 * w
    rows = [pad(1, -.006), pad(.97, .010),
            neck(x + .035, y + .011, z, .011, .015, .034),
            neck(_mix(x, pivot, .76), _mix(y, my - .52 * h, .60), mz - .030, .014, .009, .023),
            neck(pivot, my - .52 * h, mz - .025, .019, .008, .024)]
    for k, (a, b) in enumerate(zip(rows, rows[1:])):
        for i in range(len(section)):
            j = (i + 1) % len(section)
            outward = mul(cross(sub(a[j], a[i]), sub(b[i], a[i])), side)
            g.quad("rubber" if not k else finish, a[i], a[j], b[j], b[i], outward)


def mirror_housing(g, side, center, w, h, cap="paint", distant=False):
    """Swept clamshell with a return lip and recessed reflective face."""
    x, y, z = center
    if g.spec["category"] == "classic":
        contour = [(cos(i * tau / 12), sin(i * tau / 12)) for i in range(12)]
    elif h >= .07:
        contour = ((1, .45), (.91, .81), (.65, .97), (-.58, 1), (-.88, .91), (-1, .62),
                   (-1, -.61), (-.90, -.91), (-.64, -1), (.63, -.98), (.91, -.85), (1, -.57))
    else:
        contour = ((1, .03), (.94, .42), (.65, .79), (.08, 1), (-.60, .95), (-.91, .73),
                   (-1, .24), (-.98, -.40), (-.80, -.82), (-.41, -.94), (.47, -.89), (.86, -.63))

    # Sweep the outer edge back and tilt the glass up toward the driver's eye.
    def ring(depth, scale, tilt):
        return [(x + side * u * w * scale, y + v * h * scale,
                 z + depth + (.30 * u * w - .085 * v * h) * scale * tilt) for u, v in contour]

    nose = (x, y, z - .086)
    if distant:
        # Retain the swept silhouette and the rear reflective plane with
        # two rings. The lip is subpixel at the traffic transition.
        contour = [contour[i] for i in (0, 2, 3, 5, 6, 8, 9, 11)]
        back, face = ring(-.056, .78, .28), ring(.025, 1, 1)
        for i, (u, v) in enumerate(contour):
            du, dv = contour[i - 1]
            mat = "dark" if v + dv < -1.32 else cap
            g.tri(cap, nose, back[i - 1], back[i], (0, 0, -1))
            g.quad(mat, back[i - 1], back[i], face[i], face[i - 1], (side * (u + du), v + dv, 0))
        for i in range(1, len(face) - 1):
            g.tri("chrome", face[0], face[i], face[i + 1], (0, 0, 1))
        return

    rings = [ring(-.083, .26, 0), ring(-.061, .76, .25), ring(-.022, .98, .70),
             ring(.014, 1, 1), ring(.035, .95, 1), ring(.031, .85, 1)]

    def normal(k, i):
        row = rings[k]
        tangent = sub(row[(i + 1) % len(row)], row[i - 1])
        sweep = sub(rings[k + 1][i], rings[k - 1][i] if k else nose)
        return mul(unit(cross(tangent, sweep)), side)

    # Continuous highlights across the cap, sharp edges at the recessed glass.
    normals = [[normal(k, i) for i in range(len(contour))] for k in range(len(rings) - 1)]
    for k, (a, b) in enumerate(zip(rings, rings[1:])):
        for i, (_, v) in enumerate(contour):
            j = (i + 1) % len(a)
            if k == 4:
                g.quad("dark", a[i], a[j], b[j], b[i], (0, 0, 1))
                continue
            face = (normals[k][i], normals[k][j], normals[k + 1][j], normals[k + 1][i])
            material = "dark" if k == 3 or v + contour[j][1] < -1.32 else cap
            g.quad(material, a[i], a[j], b[j], b[i], add(face[0], face[2]), normals=face)
    for i, point in enumerate(rings[0]):
        g.tri(cap, nose, rings[0][i - 1], point, (0, 0, -1),
              ((0, 0, -1), normals[0][i - 1], normals[0][i]))
    for i in range(1, len(contour) - 1):
        g.tri("chrome", rings[-1][0], rings[-1][i], rings[-1][i + 1], (0, 0, 1))


def _mirror(g, spec, side, distant=False):
    station, center, w, h = _mirror_layout(g)
    x, y, z = center
    cap = "metal" if spec["category"] == "classic" else "paint"
    if distant:
        finish = "metal" if spec["category"] == "classic" else "dark"
        g.cylinder(finish, _mirror_base(g, station, side, gap=-.008),
                   (side * (x - .46 * w), y - .52 * h, z - .025), .018, 4)
    else:
        _mirror_arm(g, side, station, center, w, h)
    mirror_housing(g, side, (side * x, y, z), w, h, cap, distant)


def _arch_floor(spec, z):
    radius = spec["radius"]
    arch = spec.get("arch_radius", radius + .045) + .032
    offset = min(abs(z - axle) for axle in spec["axles"])
    return radius + sqrt(max(0, arch * arch - offset * offset)) if offset <= arch + 1e-8 else 0


def _door_panels(g, spec, side):
    boundaries = spec["doors"]
    if not boundaries:
        return
    base = max(.22, spec["radius"] * .77, g.sill + .042)
    skin = side_surface(g, side)
    facing = (side, 0, 0)
    for i, z in enumerate(boundaries):
        top = min(g.cabin_side(z, 0)[1], g.body(z)[1]) - .008
        sign = 1 if i == 0 else -1
        low = max(base, _arch_floor(spec, z + sign * .037))
        if top <= low + .035:
            continue
        path = [(z + sign * bend, _mix(low, top, t)) for t, bend in
                ((0, .037), (.05, .021), (.14, .010), (.38, -.005), (.57, -.009),
                 (.78, -.006), (1, 0))]
        stripe(g, "dark", path, .006, skin, .0038, facing, max_step=.024)
        if i or len(boundaries) == 1:
            hz = z - .123
            hy = g.cabin_side(hz, 0)[1] - .097
            center = g.side_point(hz, hy, side, .004)
            outline = [(-.081, -.004), (-.059, .019), (.042, .019),
                       (.076, .005), (.057, -.018), (-.048, -.018)]
            for j, (dz, dy) in enumerate(outline):
                nz, ny = outline[(j + 1) % len(outline)]
                g.tri("dark", center, g.side_point(hz + dz, hy + dy, side, .004),
                      g.side_point(hz + nz, hy + ny, side, .004), (side, 0, 0))
            a = g.side_point(hz - .052, hy + .006, side, .010)
            b = g.side_point(hz + .044, hy + .006, side, .010)
            g.beam("paint" if spec["height"] < 1.80 else "metal", a, b, .008)
    if len(boundaries) > 1:
        a, b = boundaries[0] + .037, boundaries[-1] - .037
        legs = [axle + sign * (g.arch + .032) for axle in spec["axles"] for sign in (-1, 1)]
        path = []
        for z in divisions([a, b] + [leg for leg in legs if a < leg < b], .032):
            floor = max(base, _arch_floor(spec, z))
            if path and floor > base == path[-1][1]:
                path.append((z, base))
            if path and floor == base < path[-1][1]:
                path.append((path[-1][0], base))
            path.append((z, floor))
        stripe(g, "dark", path, .006, skin, .0038, facing)


def _wipers(g, spec):
    first = spec["cabin"][0]
    length = max(.15, g.header - first[0])

    def point(u, t):
        return g.cabin_top(first[0] + length * t, u, .009)

    for pivot, left, right in ((.23, -.83, -.09), (.85, -.01, .69)):
        center = (left + right) * .5
        g.beam("dark", point(pivot, .055), point(center + .12, .17), .0075)
        g.beam("dark", point(center + .12, .17), point(center, .182), .006)
        g.beam("rubber", point(left, .205), point(center, .182), .007)
        g.beam("rubber", point(center, .182), point(right, .165), .007)


# Five rows of three pixels, baked as horizontal strokes on the registration.
_GLYPHS = dict(zip("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ", (
    "75557", "26227", "71747", "71717", "55711", "74717", "74757", "71111", "75757", "75717",
    "25755", "65656", "34443", "65556", "74647", "74644", "34553", "55755", "72227",
    "11152", "55655", "44447", "57755", "57775", "25552", "65644", "25573", "65655",
    "34216", "72222", "55557", "55552", "55775", "55255", "55222", "71247")))


def _plate(g, spec, end, y):
    edge = max(end * g.end_point(end, x, y + dy)[2]
               for x in (-.164, 0, .164) for dy in (-.073, 0, .073))
    z = end * (edge + .012)
    g.box("dark", (0, y, z), (.328, .165, .023), bevel=.010)
    g.box("plate", (0, y, z + end * .013), (.306, .147, .007), bevel=.003)
    lettering = z + end * .0175

    def mark(x, dy, width, height, mat="dark"):
        # Rear and front plates read left-to-right when viewed from outside.
        l, r = end * (x - width / 2), end * (x + width / 2)
        g.quad(mat, (l, y + dy, lettering), (r, y + dy, lettering),
               (r, y + dy + height, lettering), (l, y + dy + height, lettering), (0, 0, end))

    model = spec["id"]
    text = spec.get("plate_text", model.replace("_", "")[:3].upper() +
                    str(sum((i + 5) * ord(c) for i, c in enumerate(model)) % 1000).zfill(3))
    text = text.upper()[:8]
    cell = min(.0108, .255 / max(1, 4 * len(text) - 1))
    for index, character in enumerate(text):
        left = (4 * index - (4 * len(text) - 1) / 2) * cell
        for row, digit in enumerate(_GLYPHS.get(character, "")):
            pattern = f"{int(digit):03b}"
            start = 0
            while start < 3:
                if pattern[start] == "0":
                    start += 1
                    continue
                finish = start + 1
                while finish < 3 and pattern[finish] == "1":
                    finish += 1
                mark(left + (start + finish) * cell / 2, .019 - row * .0132,
                     (finish - start) * cell, .0132)
                start = finish
    mark(0, .049, .095, .004, "#37667b")
    for side in (-1, 1):
        mark(side * .101, .053, .009, .004)


def _caliper(g, h, rim):
    """One saddle around the rotor, shared by left and right wheel instances."""
    # Pads clear the disc at .47 h. The narrowest spokes reach .76 h - 14 mm.
    pad = h * .47 + .0007
    cheek = min(h * .61, h * .76 - .018)
    last = None
    for angle, low, high in ((-.25, .65, .832), (-.16, .55, .855),
                             (.06, .53, .86), (.28, .54, .86),
                             (.49, .57, .851), (.62, .66, .832)):
        y, z = sin(angle), cos(angle)
        section = [(-cheek, low), (-cheek, high - .018), (-cheek + .003, high),
                   (cheek - .003, high), (cheek, high - .018), (cheek, low),
                   (pad, low), (pad, .802), (-pad, .802), (-pad, low)]
        row = [(x, y * radius * rim, z * radius * rim) for x, radius in section]
        if last:
            for i, (x, radius) in enumerate(section):
                prev_x, prev_r = section[i - 1]
                normal = ((prev_r - radius) * rim, (x - prev_x) * y, (x - prev_x) * z)
                g.quad("caliper", last[i - 1], last[i], row[i], row[i - 1], normal)
        if last is None or angle == .62:
            outward = (0, z, -y) if last else (0, -z, y)
            for a, b, c, d in ((0, 1, 8, 9), (1, 2, 3, 4), (1, 4, 7, 8), (4, 5, 6, 7)):
                g.quad("caliper", row[a], row[b], row[c], row[d], outward)
        last = row


def build_fittings(g, spec, distant=False):
    if distant:
        if g.exposed_windscreen:
            _interior(g, spec, distant=True)
        for side in (-1, 1):
            _mirror(g, spec, side, distant=True)
        return
    _cabin_ceiling(g, spec)
    _interior(g, spec)
    for side in (-1, 1):
        _mirror(g, spec, side)
        _door_panels(g, spec, side)
    if spec.get("wipers", True):
        _wipers(g, spec)
    if spec.get("plates", True):
        _plate(g, spec, 1, spec.get("rear_plate_y", spec["body"][-1][2] - .19))
        if "front_plate_y" in spec:
            _plate(g, spec, -1, spec["front_plate_y"])


def _radial(x, radius, angle):
    return (x, radius * cos(angle), radius * sin(angle))


def _wheel_band(g, mat, start, end, normals, sectors):
    x1, r1 = start
    x2, r2 = end
    (nx1, nr1), (nx2, nr2) = normals
    norm1, norm2 = hypot(nx1, nr1), hypot(nx2, nr2)
    nx1, nr1 = nx1 / norm1, nr1 / norm1
    nx2, nr2 = nx2 / norm2, nr2 / norm2
    for step in range(sectors):
        a, b = tau * step / sectors, tau * (step + 1) / sectors
        m = (a + b) * .5
        ns = (_radial(nx1, nr1, a), _radial(nx2, nr2, a),
              _radial(nx2, nr2, b), _radial(nx1, nr1, b))
        g.quad(mat, _radial(x1, r1, a), _radial(x2, r2, a), _radial(x2, r2, b),
               _radial(x1, r1, b), _radial(nx1 + nx2, nr1 + nr2, m), normals=ns)


def _spoke(g, mat, side, h, rim, angle, stations, flank="dark"):
    """Cross-sections from hub to hoop: r, swept angle, angular width, dish depth."""
    previous = None
    for r, sweep, width, depth in stations:
        a = angle + side * sweep
        x = side * h * depth
        row = (_radial(x, rim * r, a - width), _radial(x, rim * r, a + width),
               _radial(x - side * .014, rim * r, a - width),
               _radial(x - side * .014, rim * r, a + width))
        if previous:
            p = previous
            g.quad(mat, p[0], p[1], row[1], row[0], (side, 0, 0))
            g.quad(flank, p[0], row[0], row[2], p[2], (0, sin(a), -cos(a)))
            g.quad(flank, p[1], row[1], row[3], p[3], (0, -sin(a), cos(a)))
        previous = row


def _wheel_center(g, side, h, rim, count, style, metal):
    hub_r = rim * (.43 if style == "steel" else .25)
    hub_x = side * h * .88
    g.cylinder(metal, (side * h * .55, 0, 0), (hub_x, 0, 0), hub_r, 24)
    g.cylinder("dark", (hub_x, 0, 0), (hub_x + side * .005, 0, 0), rim * .144, 16)
    g.cylinder(metal, (hub_x + side * .005, 0, 0), (hub_x + side * .009, 0, 0), rim * .113, 16)
    lug_ring = rim * (.285 if style == "steel" else .19)
    for j in range(5 if count != 6 or style != "steel" else 6):
        angle = tau * j / (6 if count == 6 and style == "steel" else 5) + .27
        g.cylinder("chrome", _radial(hub_x, lug_ring, angle),
                   _radial(hub_x + side * .006, lug_ring, angle), rim * .042, 6)


def build_wheel(g, spec):
    """A two-faced wheel. The tyre shader cancels roll only on the caliper."""
    radius, h = spec["radius"], spec["tire"] * .5
    count, ratio, style = spec["rim"]
    rim = radius * ratio
    segments = 36
    # The shoulder and sidewall bulge; longitudinal grooves separate the tread ribs.
    profile = [(0, 1, 0, 1), (.25, 1, 0, 1), (.29, .989, 0, 1), (.33, 1, 0, 1),
               (.57, .997, .06, .998), (.76, .982, .25, .968), (.90, .950, .54, .842),
               (.99, .904, .84, .54), (1.025, (ratio + .904) / 2, .995, .10),
               (1.005, ratio, 1, 0)]
    metal = spec.get("rim_color", "metal")
    for side in (-1, 1):
        for a, b in zip(profile, profile[1:]):
            _wheel_band(g, "rubber", (side * h * a[0], radius * a[1]), (side * h * b[0], radius * b[1]),
                        ((side * a[2], a[3]), (side * b[2], b[3])), segments)
        # Turned lip, the concave inside of the barrel and the swept brake surface.
        _wheel_band(g, metal, (side * h, rim * 1.013), (side * h * 1.03, rim * .95),
                    ((side, 0), (side, 0)), segments)
        _wheel_band(g, "dark", (side * h * 1.03, rim * .95), (0, rim * .90),
                    ((side * .18, -.982), (0, -1)), segments)
        _wheel_band(g, "metal", (side * h * .47, rim * .40), (side * h * .47, rim * .785),
                    ((side, 0), (side, 0)), 28)
        _wheel_band(g, "dark", (side * h * .47, rim * .785), (side * h * .24, rim * .785),
                    ((0, 1), (0, 1)), 28)
        g.cylinder("dark", (0, 0, 0), (side * h * .52, 0, 0), rim * .425, 18)
        pitch = tau / count
        for i in range(count):
            angle = pitch * i
            if style == "split":
                _spoke(g, metal, side, h, rim, angle, [
                    (.18, 0, .235, .80), (.51, .055, .103, .77)])
                for branch in (-1, 1):
                    _spoke(g, metal, side, h, rim, angle, [
                        (.46, .05 + branch * .044, .068, .77),
                        (.70, .07 + branch * .106, .052, .82),
                        (.967, .085 + branch * .183, .044, .988)])
            elif style == "mesh":
                for branch in (-1, 1):
                    _spoke(g, metal, side, h, rim, angle, [
                        (.20, branch * pitch * .21, .10, .82),
                        (.54, branch * pitch * .34, .046, .76),
                        (.965, branch * pitch * .58, .039, .965)])
            elif style == "steel":
                _spoke(g, metal, side, h, rim, angle, [
                    (.35, 0, pitch * .51, .81), (.49, 0, pitch * .40, .79),
                    (.69, 0, pitch * .24, .60), (.81, 0, pitch * .38, .63),
                    (.953, 0, pitch * .505, .86)], metal)
            elif style == "classic":
                _spoke(g, metal, side, h, rim, angle, [
                    (.19, 0, pitch * .30, .84), (.59, 0, pitch * .19, .82),
                    (.77, .015, pitch * .205, .88), (.963, .018, pitch * .12, .97)])
            elif style == "turbine":
                _spoke(g, metal, side, h, rim, angle, [
                    (.20, -.09, pitch * .34, .80), (.53, .10, pitch * .28, .76),
                    (.79, .21, pitch * .22, .89), (.97, .27, pitch * .15, .965)])
            elif style == "blade":
                _spoke(g, metal, side, h, rim, angle, [
                    (.17, -.11, .26, .84), (.43, -.045, .22, .79),
                    (.73, .12, .15, .80), (.966, .245, .075, .98)])
            else:
                raise ValueError(f"Unknown rim style {style!r}")
        _wheel_center(g, side, h, rim, count, style, metal)
    if style != "steel":
        _caliper(g, h, rim)
