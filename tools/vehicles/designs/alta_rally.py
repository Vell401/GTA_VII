"""Alta R4, a short three-door homologation hatch with pressed box wings."""

from math import cos, pi, sin

from coachwork import deck_surface, ellipse, end_inset, end_surface, patch, side_surface, stripe
from geometry import add, cross, lerp, mul, samples, smooth, sub, unit


SPEC = dict(
    external_fenders=True,
    id="alta_rally", name="Alta R4", category="sport",
    length=3.76, width=1.82, height=1.423, radius=.302, tire=.208,
    axles=(-1.160, 1.184), track=1.496, clearance=.163, arch_radius=.350,
    rim=(8, .643, "classic"), rim_color="#dfddcb", caliper="#706963",
    paint="#eeeade", accent="#cc332d", trim="#454448",
    seats=(-.178, .677), doors=(-.752, .438), pillars=(.438,),
    pillar_halfwidth=.038, side_glass_end=1.078, windshield_end=-.303,
    rear_glass_start=1.350, plate_text="ALT418", front_plate_y=.422, rear_plate_y=.664,
    deck_open=[(-1.365, -1.031, .303)],
    body=[
        (-1.843, .757, .734, .741), (-1.722, .793, .766, .751),
        (-1.510, .824, .796, .769), (-1.312, .837, .811, .786),
        (-1.000, .836, .825, .820), (-.826, .803, .840, .849),
        (-.642, .777, .850, .860), (.100, .775, .854, .863),
        (.558, .783, .864, .873), (.800, .817, .881, .888),
        (1.020, .843, .902, .897), (1.389, .845, .912, .901),
        (1.600, .821, .912, .901), (1.746, .792, .895, .899),
        (1.853, .768, .861, .891),
    ],
    cabin=[
        (-.794, .845, .853, .717, .712), (-.666, .851, 1.019, .723, .703),
        (-.464, .855, 1.252, .724, .678), (-.303, .856, 1.368, .723, .659),
        (-.176, .857, 1.398, .722, .657), (.181, .857, 1.407, .724, .660),
        (.780, .876, 1.406, .731, .667), (1.170, .895, 1.396, .739, .670),
        (1.350, .901, 1.382, .743, .667), (1.420, .902, 1.346, .745, .666),
        (1.535, .899, 1.204, .742, .684), (1.653, .895, 1.006, .738, .713),
        (1.698, .895, .904, .731, .726),
    ],
)


def flank(z, t):
    door = smooth(-.82, -.60, z) * (1 - smooth(.50, .79, z))
    return -.024 * door * (1 - smooth(.45, .83, t))


def _box_wing(g, axle, side):
    radius = SPEC["radius"]
    front = axle == SPEC["axles"][0]
    rise = .452 if front else .468
    stem = (radius - g.sill - .004) / g.arch
    stations = [-stem, -.68 * stem, -.31 * stem, *samples(0, pi, pi / 28),
                pi + .31 * stem, pi + .68 * stem, pi + stem]

    def ring(station):
        angle = min(pi, max(0, station))
        dz, dy = -cos(angle), sin(angle)
        hub_y = radius - abs(station - angle) * g.arch
        leg = smooth(g.sill + .012, radius + .054, hub_y + g.arch * dy)
        # A fourth-power section keeps a broad, nearly level crown. The rear
        # shoulder of the front wing has to end ahead of the long door.
        half = lerp(.493, .398, smooth(.18, .95, dz)) if front else .493
        edge = ((dz / half) ** 4 + (dy / rise) ** 4) ** -.25
        mouth = g.arch + lerp(.008, -.009, leg)
        band = lerp(.053, edge - mouth, leg)
        skin = abs(g.side_point(axle + mouth * dz, hub_y + mouth * dy, side)[0])
        stand = .052 + .30 * (g.body(axle)[0] - skin)
        # The return starts inside the tub, rolls around the mouth and carries
        # a short flat face before the pressing turns back into the quarter.
        roll = lerp(.36, 1, leg)
        section = ((.016 * roll, -.015), (.0015 * roll, .61 * stand), (0, .80 * stand),
                   (.0045 * roll, .935 * stand), (.23 * band, stand), (.50 * band, .92 * stand),
                   (.81 * band, .22 * stand), (.94 * band, .035 * stand), (band, -.004))
        # Carry the rolled section into the rocker intact so the edge keeps
        # its thickness while the stamping disappears under the sill skin.
        inset = -(1 - leg) * (.36 * stand + .010)
        return [g.side_point(axle + (mouth + offset) * dz, hub_y + (mouth + offset) * dy,
                             side, inset + roll * gap) for offset, gap in section]

    rings = [ring(station) for station in stations]
    previous = None
    for k, points in enumerate(rings):
        before = rings[max(0, k - 1)]
        after = rings[min(len(rings) - 1, k + 1)]
        edges = [unit(sub(b, a)) for a, b in zip(points, points[1:])]
        normals = []
        for i, (a, b) in enumerate(zip(before, after)):
            across = add(edges[max(0, i - 1)], edges[min(i, len(edges) - 1)])
            normals.append(mul(unit(cross(sub(b, a), across)), -side))
        if previous:
            last, last_normals = previous
            for i in range(len(edges)):
                ns = last_normals[i], normals[i], normals[i + 1], last_normals[i + 1]
                g.quad("paint", last[i], points[i], points[i + 1], last[i + 1],
                       add(ns[0], ns[2]), ns)
        previous = points, normals


def _flank_graphic(g, side):
    wing = side_surface(g, side)
    outward = (side, 0, 0)
    # The flash changes direction on the door and breaks at its trailing seam.
    for flash in (
        [(-.670, .330), (-.232, .342), (.035, .374), (.421, .613),
         (.421, .477), (.094, .312), (-.236, .290), (-.670, .296)],
        [(.456, .635), (.756, .794), (.811, .802), (.704, .666),
         (.456, .495)],
    ):
        patch(g, "accent", flash, wing, .008, outward, max_step=.10)
    stripe(g, "#595856", [(-.625, .270), (-.224, .269), (.102, .292), (.419, .445)],
           .012, wing, .008, outward)
    # Three pressed louvers vent the rear quarter, below the edge of the roof.
    def sail(z, t, gap):
        return g.cabin_side(z, t, side, gap)
    surround = [(1.277, .263), (1.329, .655), (1.470, .585), (1.507, .238)]
    patch(g, "dark", surround, sail, .005, outward)
    for t in (.315, .419, .523):
        stripe(g, "#677074", [(1.307 + (t - .315) * .14, t),
                               (1.482 - (t - .315) * .11, t - .034)],
               .019, sail, .009, outward)


def _extractor(g):
    front, back, half = SPEC["deck_open"][0]
    deck = deck_surface(g)

    def loop(inset, clip):
        a, b, w = front + inset, back - inset, half - inset
        return [(a, -w + clip), (a, w - clip), (a + clip, w), (b - clip, w),
                (b, w - clip), (b, -w + clip), (b - clip, -w), (a + clip, -w)]

    rings = [(loop(-.022, .018), .005), (loop(-.006, .017), .011),
             (loop(.006, .022), -.003), (loop(.020, .025), -.053)]
    for ((outer, high), (inner, low)), mat in zip(zip(rings, rings[1:]), ("paint", "dark", "rubber")):
        for i in range(len(outer)):
            j = (i + 1) % len(outer)
            g.quad(mat, deck(*outer[i], high), deck(*outer[j], high),
                   deck(*inner[j], low), deck(*inner[i], low), (0, 1, 0))
    patch(g, "dark", rings[-1][0], deck, -.053, (0, 1, 0))
    for z in (-1.304, -1.234, -1.164, -1.094):
        blade = [(-.030, -.039), (-.012, -.012), (.013, .010), (.023, .009), (.025, .003)]
        for (a, h0), (b, h1) in zip(blade, blade[1:]):
            for left, right in zip((-.291, -.150, 0, .150), (-.150, 0, .150, .291)):
                g.quad("#636a6b" if b < .024 else "dark", deck(z + a, left, h0),
                       deck(z + a, right, h0), deck(z + b, right, h1),
                       deck(z + b, left, h1), (0, 1, 0))
    patch(g, "accent", [(-1.806, -.364), (-1.795, -.470), (-.916, -.603),
                        (-.847, -.595), (-.867, -.568), (-1.440, -.420)],
          deck, .006, (0, 1, 0))
    stripe(g, "#653b3b", [(-1.791, -.487), (-1.423, -.544), (-.956, -.615)],
           .014, deck, .006, (0, 1, 0))


def _driving_lights(g, side):
    pod = [(-.196, .059), (-.160, .095), (.153, .091), (.195, .066),
           (.184, -.056), (.149, -.088), (-.146, -.092), (-.190, -.065)]
    end_inset(g, -1, side, .463, .417, pod,
              [(.98, .93, .052, "paint"), (.94, .87, .059, "rubber"),
               (.89, .78, .025, "dark")], "#292e31")
    face = end_surface(g, -1, side)
    for x, glass in ((.382, "#e5bd72"), (.544, "#dce5df")):
        end_inset(g, -1, side, x, .421, ellipse(.072, .070, 20),
                  [(.95, .95, .056, "rubber"), (.88, .88, .063, "metal"),
                   (.80, .80, .056, "chrome"), (.54, .54, .048, glass),
                   (.25, .25, .055, glass)], "lamp", base_gap=.026)
        for dx in (-.032, 0, .032):
            stripe(g, glass, [(x + dx - .002, .392), (x + dx + .003, .451)],
                   .005, face, .058, (0, 0, -1))


def _nose(g):
    face = end_surface(g, -1)
    grille = [(-.330, .057), (-.315, .079), (.315, .079), (.330, .057),
              (.308, -.054), (.286, -.071), (-.286, -.071), (-.308, -.054)]
    end_inset(g, -1, 1, 0, .632, grille,
              [(.98, .96, .022, "rubber"), (.94, .87, .014, "dark")], "#222729")
    for y in (.592, .620, .648, .676):
        stripe(g, "#565c5c", [(-.294, y), (0, y + .002), (.294, y)],
               .012, face, .024, (0, 0, -1))
    patch(g, "accent", [(-.043, .615), (.012, .677), (.043, .677), (-.012, .615)],
          face, .028, (0, 0, -1))
    for side in (-1, 1):
        glass = [(-.185, .052), (-.167, .073), (.146, .068), (.180, .049),
                 (.173, -.051), (.150, -.073), (-.169, -.070), (-.185, -.052)]
        end_inset(g, -1, side, .539, .635, glass,
                  [(.98, .94, .027, "rubber"), (.92, .84, .023, "metal"),
                   (.87, .70, .018, "chrome")], "#becac9")
        lens = end_surface(g, -1, side)
        for x in (.405, .446, .487, .528, .569, .610):
            stripe(g, "lamp", [(x - .004, .600), (x, .668)], .012, lens, .024, (0, 0, -1))
        patch(g, "amber", [(.641, .591), (.679, .592), (.695, .610), (.692, .666),
                           (.644, .674)], lens, .025, (0, 0, -1))
        _driving_lights(g, side)
    bar = [(-.740, .018), (-.702, .031), (.702, .031), (.740, .018),
           (.731, -.021), (.686, -.032), (-.686, -.032), (-.731, -.021)]
    end_inset(g, -1, 1, 0, .536, bar,
              [(.998, .89, .044, "rubber"), (.988, .59, .051, "dark")], "rubber")
    aperture = [(-.447, .041), (.447, .041), (.415, -.018), (.366, -.040),
                (-.366, -.040), (-.415, -.018)]
    end_inset(g, -1, 1, 0, .249, aperture,
              [(.97, .90, .022, "paint"), (.92, .67, .010, "carbon")], "dark")
    stripe(g, "#6a7072", [(-.372, .254), (0, .253), (.372, .254)], .010,
           face, .018, (0, 0, -1))


def _spoiler(g):
    # A shallow blade on two shoes at the sides of the hatch glass.
    def blade(u, dz, lift):
        x, y, z = g.cabin_top(g.backlight, u)
        return x * 1.026, y + lift, z + dz * (1 - .11 * u * u)

    section = [(-.021, .010), (.002, .026), (.119, .034), (.200, .038),
               (.207, .023), (.177, .015), (.063, .011)]
    spans = samples(-1, 1, .18)
    for i, (dz, lift) in enumerate(section):
        end, height = section[(i + 1) % len(section)]
        material = ("paint", "paint", "accent", "accent", "dark", "dark", "dark")[i]
        for a, b in zip(spans, spans[1:]):
            g.quad(material, blade(a, dz, lift), blade(b, dz, lift), blade(b, end, height),
                   blade(a, end, height), (0, 1 if i < 3 else -1, 1 if i >= 3 else -1))
    for side in (-1, 1):
        cap = [blade(side, dz, h) for dz, h in section]
        for j in range(1, len(cap) - 1):
            g.tri("dark", cap[0], cap[j], cap[j + 1], (side, 0, 0))
        sections = []
        for u in (side * .902, side * .948):
            sections.append([g.cabin_top(g.backlight + .027, u, -.002),
                             g.cabin_top(g.backlight + .132, u, -.002),
                             blade(u, .145, .015), blade(u, .017, .014)])
        a, b = sections
        g.quad("dark", *a, (-side, 0, 0))
        g.quad("dark", *b, (side, 0, 0))
        for i, outward in enumerate(((0, -1, 0), (0, 0, 1), (0, 1, 0), (0, 0, -1))):
            j = (i + 1) % len(a)
            g.quad("rubber", a[i], b[i], b[j], a[j], outward)


def _tail(g):
    face = end_surface(g, 1)
    stripe(g, "rubber", [(-.352, .851), (-.344, .591), (-.306, .558), (.306, .558),
                         (.344, .591), (.352, .851)], .009, face, .006, (0, 0, 1))
    grip = [(-.084, .012), (-.071, .024), (.073, .024), (.087, .011),
            (.068, -.017), (-.067, -.017)]
    end_inset(g, 1, 1, 0, .789, grip, [(.94, .80, .017, "rubber")], "dark")
    for side in (-1, 1):
        cluster = [(-.159, .065), (.134, .069), (.168, .049), (.159, -.057),
                   (.138, -.073), (-.139, -.071), (-.162, -.050)]
        end_inset(g, 1, side, .561, .740, cluster,
                  [(.97, .94, .034, "rubber"), (.94, .87, .030, "#622f33")], "#953b3e")
        lens = end_surface(g, 1, side)
        for y in (.696, .729, .762):
            stripe(g, "brake", [(.426, y), (.537, y + .002), (.623, y + .004)],
                   .019, lens, .035, (0, 0, 1))
        stripe(g, "amber", [(.642, .756), (.693, .756)], .047, lens, .035, (0, 0, 1))
        stripe(g, "reverse_lens", [(.643, .704), (.687, .705)], .024, lens, .035, (0, 0, 1))
    bumper = [(-.737, .035), (-.705, .056), (.705, .056), (.737, .035),
              (.719, -.038), (.676, -.053), (-.676, -.053), (-.719, -.038)]
    end_inset(g, 1, 1, 0, .436, bumper,
              [(.994, .87, .047, "rubber"), (.976, .57, .053, "dark")], "rubber")
    for x in (-.577, -.485):
        end_inset(g, 1, 1, x, .228, ellipse(.042, .033, 16),
                  [(1, 1, .075, "metal"), (.80, .78, .078, "chrome"),
                   (.74, .73, .038, "dark")], "dark")
    pivot = g.cabin_top(1.647, -.31, .017)
    middle = g.cabin_top(1.595, .047, .022)
    g.beam("dark", pivot, middle, .009)
    for a, b in ((-.267, .047), (.047, .371)):
        g.beam("rubber", g.cabin_top(1.595, a, .024), g.cabin_top(1.595, b, .024), .008)


def detail(g):
    for side in (-1, 1):
        for axle in SPEC["axles"]:
            _box_wing(g, axle, side)
        _flank_graphic(g, side)
    _extractor(g)
    _nose(g)
    _spoiler(g)
    _tail(g)
