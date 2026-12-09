"""Balsa Freight, a break-bulk transit shed on Luma Bay's working quay."""

from architecture.geometry import polygon


TITLE = "Грузовой склад Balsa"
CATEGORY = "Инфраструктура"


def build(m):
    concrete = m.mat("Balsa salt aggregate", "#bcb39e", .87, finish="concrete")
    siding = m.mat("Warm grey folded siding", "#c5bfab", .63, .18)
    roof = m.mat("Weathered blue zinc", "#81948e", .54, .38)
    steel = m.mat("Harbour blue structural steel", "#394e53", .53, .41)
    teal = m.mat("Balsa marine enamel", "#387674", .46, .22)
    cream = m.mat("Bone white sign paint", "#f0e2bd", .55, .08)
    oxide = m.mat("Red oxide flashing", "#b65b42", .55, .27)
    ochre = m.mat("Dock safety ochre", "#e7ae4c", .66)
    rubber = m.mat("Graphite dock seals", "#363938", .88)
    timber = m.mat("Freight crate fir", "#af825a", .80, finish="wood")
    wireglass = m.mat("Reeded sea glass", "#97bcb9", .33, .18, emission=.055, alpha=.76)
    glass = m.mat("Dispatch glazing", "#98c4bd", .20, .18, alpha=.27)
    lamp = m.mat("Warm dock diffusers", "#ffe4aa", .34, emission=.63)

    west, east = -22.00, 21.85
    front, back = -7.60, 11.84
    floor, dock_edge = 1.08, -11.85
    quay, yard = (0, front, 1, 0), (0, back, -1, 0)
    west_end, east_end = (west, 0, 0, -1), (east, 0, 0, 1)

    def block(mat, x0, x1, y0, y1, z0, z1):
        m.box(mat, ((x0+x1)/2, (y0+y1)/2, (z0+z1)/2), (x1-x0, y1-y0, z1-z0))

    def point(face, u, y, d=0):
        x, z, tx, tz = face
        return x + tx*u + tz*d, y, z + tz*u - tx*d

    def panel(mat, face, a, b, low, high, inner, outer):
        m.box(mat, point(face, (a+b)/2, (low+high)/2, (inner+outer)/2),
              (b-a, high-low, outer-inner), 90 if face[3] else 0)

    def skin(mat, face, a, b, low, high, d, inward=False):
        corners = [point(face, a, low, d), point(face, a, high, d),
                   point(face, b, high, d), point(face, b, low, d)]
        m.quad(mat, *(reversed(corners) if inward else corners))

    def edge_u(mat, face, u, low, high, inner, outer, positive):
        corners = [point(face, u, low, inner), point(face, u, high, inner),
                   point(face, u, high, outer), point(face, u, low, outer)]
        m.quad(mat, *(reversed(corners) if positive else corners))

    def edge_y(mat, face, a, b, y, inner, outer, top):
        corners = [point(face, a, y, outer), point(face, a, y, inner),
                   point(face, b, y, inner), point(face, b, y, outer)]
        m.quad(mat, *(corners if top else reversed(corners)))

    def batten(mat, face, a, b, low, high, inner, outer, vertical=False):
        skin(mat, face, a, b, low, high, outer)
        if vertical:
            edge_u(mat, face, a, low, high, inner, outer, False)
            edge_u(mat, face, b, low, high, inner, outer, True)
        else:
            edge_y(mat, face, a, b, high, inner, outer, True)
            edge_y(mat, face, a, b, low, inner, outer, False)

    def section(mat, outline, x0, x1):
        """Close a transverse Z,Y section between two longitudinal stations."""
        ring, cap = polygon(outline)
        left, right = ([(x, y, z) for z, y in ring] for x in (x0, x1))
        for a, b, c in cap:
            m.tri(mat, left[a], left[b], left[c])
            m.tri(mat, right[c], right[b], right[a])
        for j in range(len(ring)):
            m.quad(mat, right[j-1], right[j], left[j], left[j-1])

    def folded_rib(face, u, low, high):
        # Folded seams share the finish of the sheet and close against its two courses.
        fold = ((u-.073, -.003), (u, .062), (u+.073, -.003))
        for (u0, d0), (u1, d1) in zip(fold, fold[1:]):
            m.quad(siding, point(face, u0, low, d0), point(face, u0, high, d0),
                   point(face, u1, high, d1), point(face, u1, low, d1))
        for y, top in ((low, False), (high, True)):
            cap = [point(face, c, y, d) for c, d in fold]
            m.tri(siding, *(reversed(cap) if top else cap))

    def wall(face, start, end, top, openings):
        """The two wall courses stop at actual door and window reveals."""
        ordered = sorted(openings)
        for mat, low, high in ((concrete, floor, 2.64), (siding, 2.64, top)):
            cursor = start
            tiles = []
            for a, b, sill, head in ordered:
                if head <= low or sill >= high:
                    continue
                if a > cursor:
                    tiles.append((cursor, a, low, high))
                if sill > low:
                    tiles.append((a, b, low, sill))
                    edge_y(mat, face, a, b, sill, -.28, 0, True)
                if high > head:
                    tiles.append((a, b, head, high))
                    edge_y(mat, face, a, b, head, -.28, 0, False)
                edge_u(mat, face, a, max(low, sill), min(head, high), -.28, 0, True)
                edge_u(mat, face, b, max(low, sill), min(head, high), -.28, 0, False)
                cursor = b
            if cursor < end:
                tiles.append((cursor, end, low, high))
            for a, b, lo, hi in tiles:
                skin(mat, face, a, b, lo, hi, 0)
                skin(mat, face, a, b, lo, hi, -.28, inward=True)
            edge_u(mat, face, start, low, high, -.28, 0, False)
            edge_u(mat, face, end, low, high, -.28, 0, True)
        count = round((end-start)/1.21)
        for i in range(count):
            u = start+(end-start)*(i+.5)/count
            span = next(((s, h) for a, b, s, h in ordered if a-.08 < u < b+.08), None)
            runs = ((2.64, top),) if span is None else ((2.64, span[0]), (span[1], top))
            for lo, hi in runs:
                if hi > lo+.02:
                    folded_rib(face, u, lo, hi)

    def sash(face, aperture, count, glazing=wireglass):
        a, b, sill, head = aperture
        skin(glazing, face, a, b, sill, head, -.197)
        for i in range(count+1):
            u = a+.037+(b-a-.074)*i/count
            batten(steel, face, u-.037, u+.037, sill, head, -.20, -.065, vertical=True)
        for y in (sill+.038, sill+(head-sill)*.65, head-.038):
            batten(steel, face, a, b, y-.038, y+.038, -.202, -.064)
        batten(roof, face, a-.095, b+.095, sill-.084, sill+.008, -.25, .115)

    def staff_door(face, aperture):
        a, b, sill, head = aperture
        panel(steel, face, a, b, sill, head, -.26, -.17)
        panel(teal, face, a+.07, b-.07, sill+.035, head-.09, -.172, -.123)
        skin(wireglass, face, a+.20, b-.20, sill+1.12, head-.22, -.095)
        batten(roof, face, a+.13, b-.13, sill+.10, sill+.29, -.124, -.094)
        panel(ochre, face, a+.12, a+.30, sill+.93, sill+.985, -.126, -.038)
        panel(steel, face, a-.04, b+.04, sill-.014, sill+.012, -.28, .115)

    def decal(mat, face, u, y, d, outline, scale=1):
        # Printed artwork is drawn as seen by someone looking at this elevation.
        ring, triangles = polygon(outline)
        vertices = [point(face, u-s*scale, y+h*scale, d) for s, h in ring]
        for a, b, c in triangles:
            m.tri(mat, vertices[a], vertices[b], vertices[c])

    def raft(face, u, y, d, scale):
        # Three squared spars lash to a single upturned bow on the Balsa freight mark.
        for h, length in ((.33, .82), (.08, 1.07), (-.17, 1.28)):
            decal(ochre, face, u, y, d,
                  [(-length, h), (.30+h*.48, h), (.43+h*.48, h+.16), (-length+.12, h+.16)], scale)
        decal(cream, face, u, y, d, [(-1.28, -.29), (.34, -.29), (.86, .43),
                                     (1.13, .43), (.50, -.48), (-1.10, -.48)], scale)

    def guard(a, b, divisions):
        m.beam(steel, (a[0], a[1]+.99, a[2]), (b[0], b[1]+.99, b[2]), .072)
        m.beam(teal, (a[0], a[1]+.53, a[2]), (b[0], b[1]+.53, b[2]), .053)
        for i in range(divisions+1):
            p = tuple(v+(w-v)*i/divisions for v, w in zip(a, b))
            m.box(steel, (p[0], p[1]+.49, p[2]), (.065, .99, .065))

    # The bowstring hall carries two raised ridge lanterns with open light wells.
    lower_roof = [(-7.96, 7.42), (-5.85, 8.29), (-3.73, 8.94), (-1.76, 9.25)]
    upper_roof = [(5.80, 9.25), (7.82, 8.94), (10.02, 8.29), (12.18, 7.42)]
    roof_line = lower_roof+upper_roof

    def roof_height(z):
        for (a, ya), (b, yb) in zip(roof_line, roof_line[1:]):
            if a <= z <= b:
                return ya+(yb-ya)*(z-a)/(b-a)
        raise ValueError(f"Outside the shed roof at {z}")

    hall_top = 6.40
    block(concrete, west-.035, east+.035, 0, floor, front, back+.04)
    bays = (-17.87, -10.26, -2.65, 4.96)
    portals = [(x-2.25, x+2.25, floor, 5.19) for x in bays]
    wall(quay, west, east, roof_height(front)+.02, portals)
    back_door = (7.82, 9.06, floor, 3.34)
    yard_windows = [(u-1.83, u+1.83, 4.50, 5.93) for u in (-15.61, -8.13, -.64, 15.97)]
    wall(yard, -east, -west, roof_height(back)+.02, [back_door, *yard_windows])
    staff_door(yard, back_door)
    for window in yard_windows:
        sash(yard, window, 3)
    for face, start, end, windows in (
        (west_end, -back+.28, -front-.28, (-8.38, -2.22, 3.88)),
        (east_end, front+.28, back-.28, (-3.83, 2.15, 8.21)),
    ):
        apertures = [(u-1.87, u+1.87, 3.15, 5.34) for u in windows]
        wall(face, start, end, hall_top, apertures)
        for opening in apertures:
            sash(face, opening, 3)
            a, b, _, head = opening
            panel(roof, face, a-.23, b+.23, head+.15, head+.25, -.03, .57)
            for u in (a+.28, b-.28):
                m.beam(steel, point(face, u, head-.12, .025), point(face, u, head+.18, .52), .079)
        x0, x1 = sorted((point(face, 0, 0, 0)[0], point(face, 0, 0, -.26)[0]))
        wall_curve = [(front, roof_height(front)), *roof_line[1:-1], (back, roof_height(back))]
        section(siding, [(front, hall_top), (back, hall_top), *reversed(wall_curve)], x0, x1)
        panel(steel, face, start-.22, end+.22, hall_top-.11, hall_top+.08, -.07, .084)
        for u in (start+.04, (windows[0]+windows[1])/2, (windows[1]+windows[2])/2, end-.04):
            panel(concrete, face, u-.13, u+.13, .04, hall_top-.11, -.015, .096)

    def roof_sheet(mat, line, left, right, thickness):
        section(mat, line+[(z, y+thickness) for z, y in reversed(line)], left, right)

    def roof_lap(line, x):
        for (za, ya), (zb, yb) in zip(line, line[1:]):
            for xa, ha, xb, hb in ((x-.042, .167, x, .231), (x, .231, x+.042, .167)):
                m.quad(roof, (xa, ya+ha, za), (xa, yb+ha, zb),
                       (xb, yb+hb, zb), (xb, ya+hb, za))

    roof_left, roof_right = west-.30, east+.30
    for pitch in (lower_roof, upper_roof):
        roof_sheet(roof, pitch, roof_left, roof_right, .17)
        for i in range(15):
            x = roof_left+.14+(roof_right-roof_left-.28)*i/14
            # Raised longitudinal laps end under the clerestory sill flashing.
            roof_lap(pitch, x)
    lights = ((-20.28, -3.49), (-1.32, 19.89))
    for a, b in ((roof_left, lights[0][0]), (lights[0][1], lights[1][0]), (lights[1][1], roof_right)):
        roof_sheet(roof, [lower_roof[-1], upper_roof[0]], a, b, .17)
    for z, s in ((lower_roof[0][0], -1), (upper_roof[-1][0], 1)):
        m.box(steel, ((west+east)/2, 7.45, z+s*.035), (east-west+.65, .26, .17))

    for a, b in lights:
        z0, z1 = lower_roof[-1][0], upper_roof[0][0]
        mid, sill, eave, peak = (z0+z1)/2, 9.57, 11.10, 12.22
        for z, s in ((z0, -1), (z1, 1)):
            f = (0, z, -s, 0)
            left, right = (a, b) if s < 0 else (-b, -a)
            panel(teal, f, left, right, 9.20, sill, -.14, .10)
            skin(wireglass, f, left+.08, right-.08, sill, eave, -.075)
            panel(steel, f, left, right, sill-.11, sill+.03, -.15, .12)
            panel(steel, f, left, right, eave-.125, eave+.045, -.16, .14)
            count = round((b-a)/2.06)
            for i in range(count+1):
                u = left+.062+(right-left-.124)*i/count
                batten(cream, f, u-.058, u+.058, sill, eave, -.13, .042, vertical=True)
        for x0, x1 in ((a, a+.14), (b-.14, b)):
            section(teal, [(z0, 9.23), (z1, 9.23), (z1, eave), (mid, peak), (z0, eave)], x0, x1)
        cap = [(z0-.21, eave+.023), (mid, peak+.08), (z1+.21, eave+.023)]
        roof_sheet(roof, cap, a-.24, b+.24, .14)
        m.box(oxide, ((a+b)/2, peak+.205, mid), (b-a+.52, .13, .27))
        for z in (z0-.22, z1+.22):
            m.box(oxide, ((a+b)/2, eave+.087, z), (b-a+.51, .18, .10))

    # Concrete dock, hinged levellers and laminated rubber bumpers at every truck stop.
    office_west, office_east, office_front = 9.35, 21.74, -10.19
    block(concrete, west-.06, office_east+.10, 0, floor, dock_edge, front)
    for i, (x, opening) in enumerate(zip(bays, portals)):
        a, b, sill, head = opening
        for c in (a, b):
            panel(steel, quay, c-.087, c+.087, sill, head+.12, -.46, .11)
            panel(rubber, quay, c-.12, c+.12, sill+.15, head-.02, .10, .215)
        panel(steel, quay, a-.16, b+.16, head-.02, head+.27, -.45, .22)
        bottom = (sill+.018, 3.83, sill+.018, 1.53)[i]
        panel(teal, quay, a+.045, b-.045, bottom, head+.014, -.42, -.33)
        seam_count = round((head-bottom)/.55)
        for j in range(1, seam_count):
            y = bottom+(head-bottom)*j/seam_count
            batten(roof, quay, a+.07, b-.07, y-.021, y+.021, -.334, -.294)
        if i in (0, 2):
            for offset in (-1.19, 0, 1.19):
                panel(rubber, quay, x+offset-.46, x+offset+.46, 3.50, 3.87, -.332, -.283)
                panel(wireglass, quay, x+offset-.40, x+offset+.40, 3.55, 3.82, -.282, -.260)
        panel(rubber, quay, a+.025, b-.025, bottom, bottom+.086, -.43, -.292)
        block(steel, x-1.64, x+1.64, floor-.075, floor+.015, dock_edge-.075, dock_edge+1.64)
        for side in (-1, 1):
            c = x+side*1.94
            block(steel, c-.32, c+.32, .26, 1.03, dock_edge-.10, dock_edge+.015)
            block(rubber, c-.249, c+.249, .33, .98, dock_edge-.29, dock_edge-.093)
            for shift in (-.115, .115):
                batten(rubber, (0, dock_edge, 1, 0), c+shift-.035, c+shift+.035,
                       .335, .977, .285, .32, vertical=True)
        for c in (a-.42, b+.42):
            batten(ochre, quay, c-.095, c+.095, sill, sill+1.04, -.03, .102, vertical=True)

    # The open middle bay looks into a working receipt pen with fork pockets and strapped crates.
    def crate(x, z, bottom, width, depth, height):
        for dx in (-.34, 0, .34):
            m.box(timber, (x+dx*width, bottom+.10, z), (.13, .20, depth+.11))
        m.box(timber, (x, bottom+.24, z), (width+.12, .10, depth+.13))
        m.box(timber, (x, bottom+.29+height/2, z), (width, height, depth))
        for dx in (-.31, .31):
            c = x+dx*width
            skin(steel, (0, z-depth/2, 1, 0), c-.034, c+.034, bottom+.29, bottom+.29+height, .011)
            skin(steel, (0, z+depth/2, -1, 0), -c-.034, -c+.034, bottom+.29, bottom+.29+height, .011)
            m.quad(steel, (c-.034, bottom+.30+height, z-depth/2-.011),
                   (c-.034, bottom+.30+height, z+depth/2+.011),
                   (c+.034, bottom+.30+height, z+depth/2+.011),
                   (c+.034, bottom+.30+height, z-depth/2-.011))
        for d in (-1, 1):
            zface = z+d*(depth/2+.025)
            m.box(timber, (x, bottom+.34, zface), (width+.042, .102, .061))
            m.box(timber, (x, bottom+.24+height, zface), (width+.042, .102, .061))
        m.beam(timber, (x-width*.44, bottom+.42, z-depth/2-.078),
               (x+width*.44, bottom+height+.13, z-depth/2-.078), .087, .055)

    for x in (-13.40, -7.09):
        block(siding, x-.12, x+.12, floor, 6.12, front+.28, .71)
    block(teal, -13.49, -7.01, floor, 6.12, .59, .82)
    block(roof, -13.49, -7.01, 6.10, 6.28, front, .80)
    crate(-11.56, -4.52, floor, 1.75, 1.48, 1.09)
    crate(-11.55, -4.52, floor+1.39, 1.40, 1.18, .86)
    crate(-8.66, -1.30, floor, 1.64, 1.42, 1.41)
    crate(-20.40, -8.84, floor, 1.18, 1.02, .83)
    block(siding, 2.53, 7.42, floor, 4.64, front+2.59, front+2.78)

    # Tapered steel outriggers leave a continuous clear truck approach across the dock edge.
    canopy_edge, steel_low, steel_high = -12.56, 5.76, 6.37
    canopy_line = [(canopy_edge, steel_low), (front+.08, steel_high)]
    roof_sheet(roof, canopy_line, west-.25, office_west+.06, .17)
    block(oxide, west-.265, office_west+.075, steel_low-.17, steel_low+.21, canopy_edge-.07, canopy_edge+.072)
    block(steel, west-.25, office_west+.06, steel_low-.16, steel_low-.012, canopy_edge+.09, canopy_edge+.28)
    for x in (-21.47, -14.06, -6.45, 1.15, 8.78):
        panel(steel, quay, x-.19, x+.19, 4.36, steel_high, -.045, .18)
        m.beam(steel, (x, steel_high-.11, front-.13), (x, steel_low-.08, canopy_edge+.10), .16, .21)
        m.beam(steel, (x, 4.48, front-.13), (x, steel_low-.11, canopy_edge+.34), .14, .17)
        m.beam(steel, (x, 5.12, front-2.30), (x, 6.12, front-1.77), .090)
        section(oxide, [(front-.14, 4.50), (front-.14, 5.03), (front-.85, 4.71)], x-.095, x+.095)
    for i in range(13):
        x = west+.07+i*2.56
        roof_lap(canopy_line, x)

    # A single painted surface carries all four dock numbers.
    top, mid, foot = .39, 0, -.39
    strokes = {
        "a": ((-.22, top-.037), (.22, top-.037), (.22, top+.037), (-.22, top+.037)),
        "g": ((-.22, mid-.037), (.22, mid-.037), (.22, mid+.037), (-.22, mid+.037)),
        "d": ((-.22, foot-.037), (.22, foot-.037), (.22, foot+.037), (-.22, foot+.037)),
    }
    for key, x, y0, y1 in (("b", .225, .047, .34), ("c", .225, -.34, -.047),
                            ("e", -.225, -.34, -.047), ("f", -.225, .047, .34)):
        strokes[key] = ((x-.041, y0), (x+.041, y0), (x+.041, y1), (x-.041, y1))
    lip = (0, canopy_edge, 1, 0)
    for x, numeral in zip(bays, ("bc", "abged", "abgcd", "fgbc")):
        panel(steel, lip, x-.54, x+.54, 5.27, 6.16, -.045, .122)
        for stroke in numeral:
            decal(cream, lip, x, 5.72, .130, strokes[stroke], .87)
        block(steel, x-.68, x+.68, 5.94, 6.16, -9.83, -9.56)
        block(lamp, x-.57, x+.57, 5.902, 5.945, -9.80, -9.59)

    # Dispatch: a glazed counter overlooks the quay. Six steps lead directly to its recessed door.
    desk_front = (0, office_front, 1, 0)
    door = (17.18, 18.48, floor, 3.43)
    counter_window = (10.33, 16.37, 1.94, 3.71)
    shell_top = 4.28
    panel(teal, desk_front, office_west, counter_window[0], floor, shell_top, -.23, 0)
    panel(teal, desk_front, counter_window[0], counter_window[1], floor, counter_window[2], -.23, 0)
    panel(teal, desk_front, counter_window[0], counter_window[1], counter_window[3], shell_top, -.23, 0)
    panel(teal, desk_front, counter_window[1], door[0], floor, shell_top, -.23, 0)
    panel(teal, desk_front, door[0], door[1], door[3], shell_top, -.23, 0)
    panel(teal, desk_front, door[1], office_east, floor, shell_top, -.23, 0)
    staff_door(desk_front, door)
    sash(desk_front, counter_window, 4, glass)
    block(teal, office_west, office_west+.19, floor, shell_top, office_front+.23, front+.01)
    office_side = (office_east, 0, 0, 1)
    side_window = (office_front+.54, front-.36, 1.94, 3.71)
    for z0, z1, y0, y1 in ((office_front+.23, side_window[0], floor, shell_top),
                           (side_window[1], front+.01, floor, shell_top),
                           (side_window[0], side_window[1], floor, side_window[2]),
                           (side_window[0], side_window[1], side_window[3], shell_top)):
        panel(teal, office_side, z0, z1, y0, y1, -.18, 0)
    sash(office_side, side_window, 2, glass)
    block(timber, 10.02, 16.58, floor, 1.98, office_front+.49, office_front+1.18)
    block(cream, 9.99, 16.62, 1.97, 2.06, office_front+.42, office_front+1.25)
    block(steel, 13.23, 13.40, 2.06, 2.31, office_front+.83, office_front+.98)
    block(rubber, 12.97, 13.66, 2.30, 2.72, office_front+.80, office_front+.96)
    block(timber, 14.06, 16.47, 2.52, 2.61, front-.54, front-.04)
    for j in range(6):
        x = 14.18+.31*j
        block(oxide if j%3 == 0 else cream, x, x+.21, 2.61, 2.99, front-.44, front-.11)
    block(steel, office_west-.34, office_east+.33, shell_top, 4.49, office_front-.96, front+.13)
    block(cream, office_west-.36, office_east+.35, 4.41, 4.56, office_front-.99, front+.15)
    panel(oxide, desk_front, 16.29, 19.40, 3.62, 4.12, -.015, .092)
    m.sign("DISPATCH", point(desk_front, 17.845, 3.87, .102), 2.73, .37)
    for x in (16.88, 18.78):
        for z, y in ((-13.73, .18), (-12.70, .72), (-11.91, floor)):
            m.box(steel, (x, y+.48, z), (.07, .96, .07))
        m.beam(steel, (x, 1.10, -13.87), (x, 2.06, -11.91), .075)

    step_rise, nose_run, nose_drop = floor/6, .122, .103

    def stair_flight(tread):
        # A 77 mm lower riser meets a sloped precast nosing. The visitor can roll
        # onto this surface at walking speed, with a flat tread behind every nose.
        outline = [(0, 0), (6*tread, 0)]
        for i in reversed(range(6)):
            s, y = i*tread, (i+1)*step_rise
            outline.extend(((s+tread, y), (s+nose_run, y), (s, y-nose_drop)))
        return outline

    tread = .341
    front_toe = dock_edge-6*tread
    section(concrete, [(front_toe+s, y) for s, y in stair_flight(tread)], 16.80, 18.86)
    for i in range(6):
        z = front_toe+i*tread+nose_run
        y = (i+1)*step_rise+.004
        edge_y(ochre, (0, z, 1, 0), 16.89, 18.77, y, -.067, 0, True)
        m.quad(ochre, (16.89, y-.036, z-.036*nose_run/nose_drop), (16.89, y, z),
               (18.77, y, z), (18.77, y-.036, z-.036*nose_run/nose_drop))
    for a, b in ((9.54, 16.83), (18.84, office_east+.02)):
        guard((a, floor, dock_edge+.08), (b, floor, dock_edge+.08), max(1, round((b-a)/1.8)))
    guard((office_east+.02, floor, dock_edge+.08), (office_east+.02, floor, office_front+.02), 1)

    for x in (10.04, 15.58, 21.41):
        block(steel, x-.092, x+.092, 4.53, 6.22, office_front-.52, office_front-.35)
        m.beam(steel, (x, 4.53, office_front+.83), (x, 5.78, office_front-.45), .096)
    sign_face = (0, office_front-.53, 1, 0)
    panel(oxide, sign_face, 9.79, 21.65, 4.88, 6.72, -.19, .005)
    panel(teal, sign_face, 9.91, 21.53, 5.00, 6.60, .003, .064)
    raft(sign_face, 19.65, 5.84, .075, 1.18)
    m.sign("BALSA", point(sign_face, 14.47, 6.03, .078), 6.48, .98)
    m.sign("LUMA BAY FREIGHT", point(sign_face, 14.47, 5.29, .080), 6.12, .365)
    panel(teal, west_end, -5.36, 1.03, 6.72, 8.15, -.015, .085)
    raft(west_end, -.23, 7.43, .101, .74)
    m.sign("BALSA", point(west_end, -3.23, 7.44, .103), 3.48, 1.08, 90)

    # Behind the shed the return stair runs along the wall, beside a louvred utility enclosure.
    block(concrete, -9.53, -7.40, 0, floor, back-.01, back+1.62)
    rear_tread = .33
    rear_toe = -7.40+6*rear_tread
    m.profile(concrete, [(rear_toe-s, y) for s, y in stair_flight(rear_tread)], back+.02, back+1.62)
    guard((-9.45, floor, back+1.55), (-7.27, floor, back+1.55), 1)
    guard((-7.27, floor, back+1.55), (-5.60, .18, back+1.55), 1)
    guard((-9.45, floor, back+.10), (-9.45, floor, back+1.55), 1)
    block(steel, -9.57, -7.32, 3.54, 3.69, back-.025, back+.92)
    panel(steel, yard, 7.54, 7.77, 2.59, 2.98, -.015, .16)
    panel(lamp, yard, 7.57, 7.74, 2.64, 2.90, .158, .210)
    block(concrete, 7.67, 16.69, 0, .19, back+.01, back+1.57)
    block(teal, 7.87, 16.45, .19, 2.49, back+.01, back+1.32)
    block(roof, 7.76, 16.56, 2.48, 2.65, back-.01, back+1.46)
    service = (0, back+1.32, -1, 0)
    for u in (-14.80, -12.08, -9.39):
        skin(steel, service, u-1.03, u+1.03, .51, 2.20, .047)
        for j in range(5):
            y = .64+j*.30
            m.quad(roof, point(service, u-.94, y, .15), point(service, u-.94, y+.14, .047),
                   point(service, u+.94, y+.14, .047), point(service, u+.94, y, .15))
            edge_y(steel, service, u-.94, u+.94, y, .047, .15, False)

    for x in (-20.94, .52, 20.86):
        z = back+.16
        m.beam(roof, (x, 7.49, back+.29), (x, 6.96, z), .16)
        m.box(roof, (x, 3.75, z), (.16, 6.47, .16))
        m.beam(roof, (x, .52, z), (x, .23, z+.34), .16)
        for y in (1.63, 5.24):
            m.box(steel, (x, y, z-.025), (.211, .097, .22))
    for x, z, height in ((11.62, 8.89, 1.28), (14.21, 8.89, .93)):
        lo, hi = z-.52, z+.52
        base = max(roof_height(lo), roof_height(hi))+.29
        section(steel, [(lo, roof_height(lo)+.14), (hi, roof_height(hi)+.14),
                        (hi, base), (lo, base)], x-.54, x+.54)
        block(roof, x-.34, x+.34, base, base+height, z-.37, z+.37)
        block(steel, x-.30, x+.30, base+height, base+height+.16, z-.32, z+.32)
        lid = base+height+.15
        upper = [(x+dx*.27, lid+.22, z+dz*.29) for dx, dz in ((-1,-1), (-1,1), (1,1), (1,-1))]
        lower = [(x+dx*.53, lid, z+dz*.55) for dx, dz in ((-1,-1), (-1,1), (1,1), (1,-1))]
        m.quad(roof, *upper)
        m.quad(roof, *reversed(lower))
        for i in range(4):
            m.quad(roof, lower[i-1], lower[i], upper[i], upper[i-1])
