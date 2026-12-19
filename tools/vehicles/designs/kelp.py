"""Kelp E2, a four-seat electric kei with a rain visor and individual pixel optics."""
from math import exp

from coachwork import deck_surface, end_inset, end_surface, side_surface, stripe
from geometry import divisions, lerp, samples


SPEC = dict(
    id="kelp", name="Kelp E2", category="compact",
    length=3.16, width=1.47, height=1.73, radius=.257, tire=.145,
    axles=(-1.145, 1.139), track=1.260, clearance=.148, arch_radius=.296,
    paint="#84c5af", accent="#ececda", roof_material="accent", trim="#b6a58d",
    rim=(8, .643, "steel"), rim_color="#cbd4c8",
    seats=(-.300, .585), doors=(-.940, .100, .985), pillars=(.100, .985),
    pillar_halfwidth=.032, windshield_end=-.706, rear_glass_start=1.208,
    side_glass_end=1.244, front_plate_y=.449, rear_plate_y=.647, plate_text="KEP217",
    body=[
        (-1.550, .625, .797, .835), (-1.488, .677, .855, .891),
        (-1.343, .716, .901, .925), (-1.145, .732, .921, .948),
        (-.910, .717, .913, .937), (-.596, .707, .895, .920),
        (-.080, .708, .895, .922), (.450, .713, .912, .933),
        (.830, .720, .934, .952), (1.139, .732, .961, .968),
        (1.387, .719, .976, .986), (1.492, .686, .977, .990),
        (1.548, .642, .956, .980),
    ],
    cabin=[
        (-1.169, .927, .943, .658, .651), (-1.090, .922, 1.072, .661, .649),
        (-.930, .914, 1.386, .663, .634), (-.793, .907, 1.604, .658, .619),
        (-.706, .902, 1.672, .657, .618), (-.516, .900, 1.708, .657, .625),
        (-.150, .900, 1.719, .658, .634), (.450, .917, 1.719, .663, .636),
        (.905, .947, 1.712, .666, .633), (1.208, .968, 1.687, .666, .622),
        (1.295, .974, 1.641, .658, .614), (1.368, .975, 1.452, .648, .612),
        (1.433, .975, 1.145, .634, .617), (1.469, .977, .990, .623, .619),
    ],
)


def flank(z, t):
    # A shallow draw along the broad doors collects light just above the rubbing strips.
    door_span = exp(-((z + .02) / .86) ** 4)
    return door_span * (.014 * exp(-((t - .37) / .11) ** 2)
                        - .023 * exp(-((t - .56) / .23) ** 2))


def _cushion(x, y, r):
    """Outline of a die-cast rectangle with eased corners, given its half extents."""
    k = .293 * r
    return [(-x + r, -y), (x - r, -y), (x - k, -y + k), (x, -y + r),
            (x, y - r), (x - k, y - k), (x - r, y), (-x + r, y),
            (-x + k, y - k), (-x, y - r), (-x, -y + r), (-x + k, -y + k)]


def _lights(g, side):
    for end, cx, cy, width, height, rows in (
        (-1, .431, .670, .144, .104, ((.041, "lamp", "lamp"), (-.041, "lamp", "amber"))),
        (1, .529, .748, .094, .164, ((.096, "brake", "brake"), (0, "brake", "brake"),
                                      (-.096, "reverse_lens", "amber"))),
    ):
        outline = _cushion(width, height, .041 if end < 0 else .031)
        end_inset(g, end, side, cx, cy, outline,
                  [(.973, .976, .021, "paint"), (.931, .932, .027, "rubber"),
                   (.868, .860, .016, "#677e78")], "#283d3a")
        dx, half = (.055, .042) if end < 0 else (.036, .028)
        for dy, inner, outer in rows:
            for offset, material in ((-dx, inner), (dx, outer)):
                end_inset(g, end, side, cx + offset, cy + dy, _cushion(half, .030, .009),
                          [(.98, .98, .025, "metal"), (.84, .83, .035, material)],
                          material, base_gap=.016)


def _nose(g):
    face = end_surface(g, -1)
    end_inset(g, -1, 1, 0, .674, _cushion(.135, .083, .032),
              [(.988, .977, .009, "dark"), (.959, .930, .009, "rubber"),
               (.934, .887, .015, "paint")], "paint")
    # Plug mark pressed into the front charging door. The notch above is the finger pull.
    ink = "#44675b"
    stripe(g, ink, [(-.020, .681), (.020, .681), (.020, .668), (.012, .659),
                    (-.012, .659), (-.020, .668)], .005, face, .019, (0, 0, -1), closed=True)
    for x in (-.011, .011):
        stripe(g, ink, [(x, .681), (x, .695)], .005, face, .019, (0, 0, -1))
    stripe(g, ink, [(0, .659), (0, .650), (.007, .645), (.017, .645)],
           .005, face, .019, (0, 0, -1))
    end_inset(g, -1, 1, 0, .731, _cushion(.034, .007, .005),
              [(.90, .77, .020, "paint")], ink, base_gap=.016)

    inlet = [(-.370, .031), (-.332, .050), (-.160, .045), (0, .042),
             (.160, .045), (.332, .050), (.370, .031), (.364, .003),
             (.316, -.024), (.171, -.042), (0, -.048), (-.171, -.042),
             (-.316, -.024), (-.364, .003)]
    end_inset(g, -1, 1, 0, .293, inlet,
              [(.988, .95, .026, "paint"), (.952, .79, .017, "rubber")], "#263b37")
    stripe(g, "#5c7067", [(-.315, .301), (-.17, .294), (0, .291), (.17, .294), (.315, .301)],
           .011, face, .024, (0, 0, -1))
    for side in (-1, 1):
        end_inset(g, -1, side, .485, .379, _cushion(.094, .027, .021),
                  [(.97, .87, .022, "rubber"), (.88, .68, .030, "#52675d")], "#566d63")
        stripe(g, "#536f64", [(-1.173, .625), (-1.312, .604), (-1.423, .552),
                                (-1.485, .492), (-1.499, .406), (-1.503, 0)],
               .0055, deck_surface(g, side), .005, (0, 1, 0), max_step=.065)


def _rub_strips(g, side):
    for start, finish in ((-.822, .069), (.131, .846)):
        last = None
        for t, scale in ((0, .16), (.028, .74), (.073, 1), (.32, 1),
                         (.59, 1), (.927, 1), (.972, .74), (1, .16)):
            z = lerp(start, finish, t)
            y = .415 + .018 * z
            row = [g.side_point(z, y + dy * scale, side, .004 + depth * scale) for dy, depth in
                   ((-.024, 0), (-.014, .012), (.009, .015), (.022, .004), (.024, 0))]
            if last:
                for j, mat in enumerate(("rubber", "#566d63", "#738e80", "#52675d")):
                    g.quad(mat, last[j], row[j], row[j + 1], last[j + 1], (side, 0, 0))
            last = row
    stripe(g, "amber", [(-1.252, .754), (-1.211, .761), (-1.183, .761)],
           .012, side_surface(g, side), .007, (side, 0, 0))


def _roof(g):
    zs = divisions([g.header, *(z for z in g.cabin.z if g.header < z < g.backlight), g.backlight], .15)
    us = samples(-1, 1, .125)

    # The drip rail folds out from the structural roof edge and back into the window frame.
    for side in (-1, 1):
        sections = [(g.cabin_top(z, side), g.cabin_side(z, .977, side, .014),
                     g.cabin_side(z, .947, side)) for z in zs]
        for a, b in zip(sections, sections[1:]):
            g.quad("accent", a[0], b[0], b[1], a[1], (side, 1, 0))
            g.quad("accent", a[1], b[1], b[2], a[2], (side, -1, 0))
        g.tri("accent", *sections[0], (0, 0, -1))
        g.tri("accent", *sections[-1], (0, 0, 1))

    # The visor starts on the rear glass header and closes around the high stop lamp.
    def visor(u):
        x, y, z = g.cabin_top(g.backlight, u)
        reach = .118 - .049 * abs(u) ** 3
        depth = .048 - .011 * u * u
        return [(x, y, z), (x + .004 * u, y - .005, z + reach - .019),
                (x + .003 * u, y - .014, z + reach), (x, y - depth, z + reach - .002),
                (x - .002 * u, y - .035, z)]

    for a, b in zip(us, us[1:]):
        left, right = visor(a), visor(b)
        stop = "brake" if abs((a + b) / 2) < .25 else "accent"
        for i, (mat, normal) in enumerate((("accent", (0, 1, 0)), ("accent", (0, 1, 1)),
                                           (stop, (0, 0, 1)), ("#52675d", (0, -1, 0)))):
            g.quad(mat, left[i], right[i], right[i + 1], left[i + 1], normal)
        g.quad("accent", left[-1], right[-1], right[0], left[0], (0, 0, -1))
    for side in (-1, 1):
        ring = visor(side)
        for a, b in zip(ring[1:], ring[2:]):
            g.tri("accent", ring[0], a, b, (side, 0, 0))


def _hatch(g):
    for side in (-1, 1):
        stripe(g, "#4a6358", [(.576, .965), (.467, .946), (.432, .920), (.420, .887),
                                (.420, .604), (.432, .559), (.498, .502), (.508, .472),
                                (.478, .447), (.387, .437), (0, .437)],
               .007, end_surface(g, 1, side), .006, (0, 0, 1), max_step=.065)
    end_inset(g, 1, 1, 0, .778, _cushion(.095, .023, .017),
              [(.98, .97, .017, "paint"), (.90, .73, .010, "dark")], "#35473e")
    end_inset(g, 1, 1, 0, .365, _cushion(.535, .032, .027),
              [(.98, .94, .026, "rubber"), (.94, .69, .031, "#52675d")], "#566d63")

    def glass(z, u, stand):
        x, y, pz = g.cabin_top(z, u)
        return x, y + .003, pz + stand

    pivot = glass(1.447, -.28, .025)
    g.cylinder("dark", glass(1.447, -.28, 0), pivot, .019, 10)
    elbow = glass(1.414, -.07, .031)
    g.beam("dark", pivot, elbow, .009)
    g.beam("dark", elbow, glass(1.411, .15, .026), .009)
    blade = [glass(z, u, .020) for z, u in ((1.412, -.24), (1.411, .04),
                                            (1.410, .28), (1.409, .54))]
    for a, b in zip(blade, blade[1:]):
        g.beam("rubber", a, b, .008)


def detail(g):
    _nose(g)
    _hatch(g)
    _roof(g)
    for side in (-1, 1):
        _lights(g, side)
        _rub_strips(g, side)
