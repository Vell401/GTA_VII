"""Salt Flat 84, a copper mid-engine wedge with recessed lamp doors and flying buttresses."""
from math import ceil, hypot

from coachwork import deck_surface, ellipse, end_inset, end_surface, patch, side_surface, stripe
from geometry import (Profile, _deck_normal, _glass_bands, add, body_stations, cross,
                      dot, lerp, mul, parametric, stitch_rows, sub, unit)


# The deck has real openings for the two lamp buckets and the engine bay.
LAMP_ROWS = [(-2.046, .438, .683), (-2.007, .411, .734),
             (-1.710, .439, .778), (-1.646, .473, .740)]
LAMP_BAY = (-2.100, -1.602, .803)
BAY_FRONT, BAY_REAR, BAY_WIDTH = .855, 2.018, .552

SPEC = dict(
    id="salt_flat", name="Salt Flat 84", category="supercar",
    length=4.52, width=1.95, height=1.124, radius=.318, tire=.283,
    axles=(-1.265, 1.324), clearance=.157, arch_radius=.355,
    paint="#c97742", accent="#565352", trim="#a67e62",
    # Five deep cast ports, a turned outer lip and a tall sixteen-inch tyre.
    rim=(5, .640, "steel"), rim_color="metal",
    seats=(-.070,), doors=(-.884, .450), pillars=(-.581,), pillar_halfwidth=.012,
    windshield_end=-.395, rear_glass_start=.369, side_glass_end=.285,
    rear_plate_y=.393, plate_text="SALT084",
    deck_open=[LAMP_BAY, (BAY_FRONT, BAY_REAR, BAY_WIDTH)],
    body=[
        (-2.260, .798, .427, .362), (-2.154, .867, .466, .394),
        (-1.948, .908, .550, .461), (-1.632, .932, .669, .601),
        (-1.300, .950, .739, .716), (-1.212, .949, .744, .745),
        (-1.113, .944, .746, .746), (-.902, .928, .744, .736),
        (-.420, .908, .730, .713),
        (.126, .908, .738, .721), (.628, .936, .761, .729),
        (.950, .966, .791, .738), (1.324, .975, .813, .746),
        (1.655, .969, .820, .761), (1.960, .949, .806, .763),
        (2.152, .918, .781, .751), (2.260, .861, .750, .735),
    ],
    cabin=[
        (-1.133, .741, .752, .762, .758), (-.998, .740, .826, .782, .718),
        (-.747, .727, .958, .791, .657), (-.461, .722, 1.091, .789, .586),
        (-.395, .724, 1.111, .788, .575), (-.204, .729, 1.122, .785, .571),
        (.120, .738, 1.124, .776, .565), (.369, .748, 1.113, .765, .559),
        (.482, .751, 1.083, .757, .550), (.615, .753, .966, .737, .556),
        (.736, .754, .822, .709, .592), (.798, .755, .761, .669, .656),
    ],
)

_DOOR_PRESS = Profile([(-1.01, 0), (-.70, .023), (-.16, .051), (.40, .088),
                       (.69, .109), (.91, .055), (1.01, 0)])


def flank(z, t):
    depth, = _DOOR_PRESS(z)
    return -depth * max(0, 1 - abs(t - .48) / .31)


def _lamp_door(g, side):
    hood = deck_surface(g, side)
    up = (0, 1, 0)
    start, stop, width = LAMP_BAY
    stations = [z for z in body_stations(g) if start <= z <= stop]
    xs = [width * t for t in _glass_bands(False)]
    shell = ([(z, 0.) for z in stations], [(stop, x) for x in xs],
             [(z, width) for z in reversed(stations)], [(start, x) for x in reversed(xs)])
    inner = [(z, left) for z, left, _ in LAMP_ROWS]
    outer = [(z, right) for z, _, right in reversed(LAMP_ROWS)]
    opening = (inner, [inner[-1], outer[0]], outer, [outer[-1], inner[0]])

    def paint_vertex(t, z, x):
        u = side * x / (.94 * g.body(z)[0])
        return t, hood(z, x), _deck_normal(g, z, u)

    # Match the existing bonnet's vertices at all four edges. The surround
    # and the stamped lip also share every vertex of the lamp opening.
    border = []
    for edge_index, (frame, corners) in enumerate(zip(shell, opening)):
        axis = edge_index % 2
        edge = []
        for a, b in zip(corners, corners[1:]):
            count = ceil(hypot(b[0] - a[0], b[1] - a[1]) / .073)
            edge.extend((lerp(a[0], b[0], i / count), lerp(a[1], b[1], i / count))
                        for i in range(count))
        border.extend(edge)
        edge.append(corners[-1])
        span = frame[-1][axis] - frame[0][axis]
        last = [paint_vertex((p[axis] - frame[0][axis]) / span, *p) for p in frame]
        span = corners[-1][axis] - corners[0][axis]
        for across in (1 / 3, 2 / 3, 1.):
            row = []
            for z, x in edge:
                t = ((z, x)[axis] - corners[0][axis]) / span
                fz = lerp(frame[0][0], frame[-1][0], t)
                fx = lerp(frame[0][1], frame[-1][1], t)
                row.append(paint_vertex(t, lerp(fz, z, across), lerp(fx, x, across)))
            stitch_rows(g, "paint", up, last, row)
            last = row

    def lid_skin(z, x, gap):
        normal = _deck_normal(g, z, side * x / (.94 * g.body(z)[0]))
        return add(hood(z, x), mul(normal, gap))

    # Measure the return in the tangent plane of the stamped metal. The front
    # bumper sweeps the deck stations aft, especially at the outer two corners.
    section = [(0., 0.), (.0008, -.0028), (.0053, -.0028), (.0062, -.0009)]
    lid_width, lid_height = section[-1]
    rings, lid = [], []
    for i, (z, x) in enumerate(border):
        along = mul(sub(hood(z + .0005, x), hood(z - .0005, x)), 1000)
        across = mul(sub(hood(z, x + .0005), hood(z, x - .0005)), 1000)
        normal = unit(cross(along, across))
        inward = []
        for a, b in ((border[i - 1], (z, x)), ((z, x), border[(i + 1) % len(border)])):
            edge = add(mul(along, b[0] - a[0]), mul(across, b[1] - a[1]))
            inward.append(unit(cross(normal, edge)))
        miter = mul(add(*inward), 1 / (1 + dot(*inward)))
        dx = side * miter[0]
        dz = (miter[2] - across[2] * dx) / along[2]
        rings.append([lid_skin(z + dz * w, x + dx * w, h) for w, h in section])
        lid.append((z + dz * lid_width, x + dx * lid_width))
    for a, b in zip(rings, rings[1:] + rings[:1]):
        for j, mat in enumerate(("rubber", "dark", "paint")):
            g.quad(mat, a[j], b[j], b[j + 1], a[j + 1], up)
    patch(g, "paint", lid, lid_skin, lid_height, up, max_step=.105)

    # The pressed carrier turns down inside the wing. Its underlap closes
    # the independent bonnet and wing meshes when the distance mesh clusters them.
    last = None
    for z in (start - .084, start + .090, stop - .100, stop + .084):
        half, shoulder, _ = g.body(z)
        row = [hood(z, half * .94 * t, -.017) for t in (0., .48, .75, .98)]
        row.append(g.side_point(z, lerp(g.sill, shoulder, .85), side, -.006))
        if last:
            for j in range(len(row) - 1):
                g.quad("paint", last[j], last[j + 1], row[j + 1], row[j], up)
        last = row


def _nose(g):
    forward = (0, 0, -1)
    throat = [(-.357, -.033), (-.291, .051), (.291, .051),
              (.357, -.033), (.341, -.049), (-.341, -.049)]
    end_inset(g, -1, 1, 0, .236, throat,
              [(1, 1, .015, "paint"), (.94, .81, .024, "accent"),
               (.90, .70, .006, "dark")], "#202428")
    face = end_surface(g, -1)
    for y, width in ((.218, .290), (.242, .280), (.266, .253)):
        stripe(g, "accent", [(-width, y), (0, y), (width, y)], .008, face, .014, forward)
    for x in (-.175, .175):
        stripe(g, "dark", [(x, .204), (x, .268)], .013, face, .018, forward)

    # The bumper carries rectangular driving lamps and separate amber indicators
    # while the main headlamps are stowed in their buckets.
    surround = [(-.175, -.026), (-.161, -.041), (.132, -.041), (.169, -.021),
                (.169, .030), (.147, .043), (-.158, .040), (-.175, .025)]
    for side in (-1, 1):
        face = end_surface(g, -1, side)
        end_inset(g, -1, side, .572, .315, surround,
                  [(1, 1, .017, "rubber"), (.952, .84, .023, "metal"),
                   (.925, .74, .011, "dark")], "#333941")
        clear = [(.424, .298), (.437, .289), (.584, .291), (.592, .302),
                 (.592, .333), (.581, .341), (.432, .339), (.424, .330)]
        indicator = [(.605, .292), (.693, .292), (.719, .309), (.717, .332),
                     (.704, .341), (.605, .341)]
        patch(g, "lamp", clear, face, .019, forward)
        patch(g, "amber", indicator, face, .019, forward)
        stripe(g, "metal", [(.429, .315), (.585, .315)], .0045, face, .021, forward)
        for x in (.633, .674):
            stripe(g, "#c77b36", [(x, .295), (x, .337)], .0045, face, .021, forward)

    # A pressed front boot lid sits between the chamfered headlamp doors.
    half_lid = [(-2.147, .251), (-2.104, .309), (-1.814, .355),
                (-1.603, .389), (-1.257, .540)]
    screen_width = g.cabin_top(g.cowl, 1.)[0]
    back_edge = [(g.cabin_top(g.cowl, x / screen_width)[2] - .047, x)
                 for x in (.524, .393, .262, .131, 0., -.131, -.262, -.393, -.524)]
    outline = half_lid + back_edge + [(z, -x) for z, x in reversed(half_lid)]
    stripe(g, "dark", outline, .0058, deck_surface(g), .0028, (0, 1, 0), closed=True)


def _side_intake(g, side):
    skin, outward = side_surface(g, side), (side, 0, 0)
    opening = [(.131, .403), (.277, .447), (.816, .620), (.889, .624),
               (.906, .574), (.881, .461), (.810, .377), (.294, .372), (.149, .384)]
    patch(g, "#272a2b", opening, skin, .009, outward, max_step=.085)
    for z, bottom, top in ((.691, .397, .553), (.763, .403, .579), (.830, .421, .598)):
        stripe(g, "accent", [(z - .040, bottom), (z, top)], .015, skin, .018, outward)
    # The copper lip stands proud over the sunken door pressing. Its ends land
    # on the panel and the dark underside remains visible from wheel height.
    old = None
    for z, y, reach in ((.120, .406, .004), (.287, .451, .012), (.548, .539, .031),
                        (.750, .607, .049), (.834, .629, .057), (.904, .629, .009)):
        row = [skin(z, y + .014, .004), skin(z, y + .004, reach + .006),
               skin(z, y - .012, reach + .004), skin(z, y - .022, .004)]
        if old:
            for j, (mat, normal) in enumerate((("paint", (side, 1, 0)), ("paint", outward),
                                                ("dark", (side, -1, 0)))):
                g.quad(mat, old[j], row[j], row[j + 1], old[j + 1], normal)
        old = row

    sill = [(-.886, .171), (-.870, .223), (-.800, .239), (.730, .237),
            (.903, .255), (.927, .178), (.826, .162), (-.761, .161)]
    patch(g, "accent", sill, skin, .009, outward, max_step=.16)
    for path, mat in (([(-2.068, .380), (-1.925, .405)], "amber"),
                      ([(2.025, .591), (2.154, .583)], "brake")):
        stripe(g, "rubber", path, .035, skin, .005, outward)
        stripe(g, mat, path, .018, skin, .009, outward)


_SAIL = Profile([
    (.333, .666, .752, .535, .570, .326), (.466, .650, .789, .546, .616, .332),
    (.655, .628, .833, .571, .659, .303), (.880, .610, .863, .599, .707, .260),
    (1.156, .603, .893, .644, .761, .201), (1.469, .607, .902, .693, .809, .128),
    (1.752, .652, .893, .742, .832, .072), (1.932, .708, .876, .773, .843, .031),
    (2.052, .761, .860, .799, .838, -.003),
])


def _buttress(g, side):
    # Keep the long pressed creases across the sail section. Along the rail
    # the nine stations share the tangent of the stamping from roof to deck.
    def section(z):
        foot_i, foot_o, rail_i, rail_o, rise = _SAIL(z)
        bevel = lerp(rail_o, foot_o, .40)
        return [(foot_i, -.009), (rail_i, rise), (rail_o, rise * .98),
                (bevel, rise * .71), (foot_o, -.009)]

    for j, facing in enumerate(((-side, .25, 0), (0, 1, 0), (side, 1, 0), (side, .25, 0))):
        def surface(z, t):
            a, b = section(z)[j:j + 2]
            start = g.deck_point(z, side * a[0], a[1])
            end = g.deck_point(z, side * b[0], b[1])
            return add(start, mul(sub(end, start), t))

        parametric(g, "paint", _SAIL.z, (0., 1.), surface, facing)


def _engine_hatch(g):
    front, rear, w = BAY_FRONT, BAY_REAR, BAY_WIDTH
    for z, facing in ((front, 1), (rear, -1)):
        top = [g.deck_point(z, x) for x in (-w, 0, w)]
        for a, b in zip(top, top[1:]):
            g.quad("dark", a, b, (b[0], .546, z), (a[0], .546, z), (0, 0, facing))
    for side in (-1, 1):
        x = side * (w - .023)
        g.quad("dark", (x, .546, front), (x, .546, rear), g.deck_point(rear, x),
               g.deck_point(front, x), (-side, 0, 0))
        stripe(g, "rubber", [(front, side * (w + .008)), (rear, side * (w + .008))],
               .019, deck_surface(g), .007, (0, 1, 0))
        g.box("#695e53", (side * .243, .620, 1.46), (.237, .113, .815), bevel=.026)
        for dx in (-.060, 0, .060):
            g.box("metal", (side * .243 + dx, .681, 1.46), (.016, .017, .718), bevel=.006)
    g.quad("dark", (-w, .546, front), (w, .546, front), (w, .546, rear),
           (-w, .546, rear), (0, 1, 0))

    # Nine individually folded transverse blades expose the engine through
    # their gaps. Each has a rolled aft hem and cropped ears on the carriers.
    for i in range(9):
        leading = front + .021 + i * .128
        old = None
        for x in (-.568, -.522, -.274, 0, .274, .522, .568):
            ear = max(0, (abs(x) - .522) / .046)
            bow = .018 * (1 - abs(x) / .568)
            section = [(.004 + .014 * ear, -.004), (.006 + .014 * ear, .009),
                       (.075 - .013 * ear, .044), (.092 - .016 * ear, .044),
                       (.092 - .016 * ear, .026)]
            row = [g.deck_point(leading + bow + dz, x, rise) for dz, rise in section]
            if old:
                for j, (mat, normal) in enumerate((("dark", (0, 0, -1)),
                                                    ("accent", (0, 1, -.4)),
                                                    ("#686463", (0, 1, 0)),
                                                    ("dark", (0, 0, 1)))):
                    g.quad(mat, old[j], row[j], row[j + 1], old[j + 1], normal)
            old = row


def _tail(g):
    aft = (0, 0, 1)
    face = end_surface(g, 1)
    apron = [(-.749, .312), (-.682, .334), (.682, .334), (.749, .312),
             (.712, .195), (.651, .169), (-.651, .169), (-.712, .195)]
    patch(g, "accent", apron, face, .009, aft, max_step=.15)
    middle = [(-.155, -.049), (-.158, .035), (-.145, .047), (.145, .047),
              (.158, .035), (.155, -.049)]
    end_inset(g, 1, 1, 0, .591, middle, [(1, 1, .012, "rubber"), (.95, .82, .006, "dark")],
              "#272a2d")
    for y in (.567, .592, .617):
        stripe(g, "accent", [(-.140, y), (.140, y)], .008, face, .013, aft)

    housing = [(-.251, -.080), (.246, -.080), (.306, .059), (.283, .082),
               (-.300, .082), (-.309, .067)]
    for side in (-1, 1):
        face = end_surface(g, 1, side)
        end_inset(g, 1, side, .494, .594, housing,
                  [(1, 1, .015, "rubber"), (.980, .92, .026, "dark"),
                   (.947, .81, .013, "#49363b")], "#592f32", max_step=.09)
        clear = [(.213, .650), (.266, .650), (.298, .536), (.259, .536)]
        stop = [(.277, .650), (.629, .650), (.606, .535), (.309, .535)]
        indicator = [(.641, .650), (.765, .650), (.772, .642), (.727, .536), (.617, .536)]
        for mat, lens in (("reverse_lens", clear), ("brake", stop), ("amber", indicator)):
            patch(g, mat, lens, face, .021, aft, max_step=.09)
        stripe(g, "#90323d", [(.302, .579), (.609, .579)], .006, face, .024, aft)
        stripe(g, "#b76e38", [(.632, .579), (.742, .579)], .006, face, .024, aft)
        end_inset(g, 1, side, .551, .237, ellipse(.086, .044, 18),
                  [(1, 1, .024, "dark"), (.98, .97, .051, "metal"),
                   (.84, .75, .052, "chrome"), (.80, .69, .016, "dark")], "#171b1e")


def detail(g):
    _nose(g)
    _engine_hatch(g)
    _tail(g)
    for side in (-1, 1):
        _lamp_door(g, side)
        _side_intake(g, side)
        _buttress(g, side)
