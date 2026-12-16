"""Gaviota grain terminal, with an exposed bucket leg and six slipform bins."""

from math import cos, sin, tau
from random import Random


TITLE = "Элеватор Gaviota"
CATEGORY = "Промзона"


def build(m):
    paving = m.mat("Grain yard concrete", "#a99e8c", .90, finish="concrete")
    footing = m.mat("Stained concrete plinths", "#a99a84", .94, finish="concrete")
    concrete = m.mat("Dusty slipformed concrete", "#d0c1a8", .91, finish="concrete")
    warm_concrete = m.mat("Older slipform pours", "#c5b59c", .93, finish="concrete")
    patched_concrete = m.mat("Chalky surface repairs", "#d5c9b2", .94, finish="concrete")
    runoffs = m.mat("Tannin and dust runoff", "#b9a78d", .94, finish="concrete")
    joint = m.mat("Recessed concrete pour joints", "#a7967c", .93, finish="concrete")
    iron = m.mat("Oiled machinery and recesses", "#343834", .74, .24)
    steel = m.mat("Blue gray structural steel", "#394a4e", .69, .31)
    zinc = m.mat("Weathered galvanized flashing", "#92988f", .55, .50)
    bright_zinc = m.mat("Clean cut edges of galvanizing", "#aab1a9", .45, .49)
    tarnish = m.mat("Brown galvanized sheet", "#827b6b", .66, .35)
    roof = m.mat("Oxidized tin roofing", "#6f7977", .62, .46)
    red = m.mat("Gaviota oxide red siding", "#a64c38", .71, .18)
    red_faded = m.mat("Chalked oxide red siding", "#b76048", .75, .14)
    red_dark = m.mat("Deep oxide red siding", "#923f30", .74, .20)
    oxide = m.mat("Rust and red flashing", "#75463a", .78, .25)
    yellow = m.mat("Safety ochre enamel", "#e7ae3f", .57, .15)
    green = m.mat("Gray green equipment enamel", "#54625e", .65, .23)
    glass = m.mat("Dusty blue factory glazing", "#58747a", .25, .26)
    light_glass = m.mat("Frosted blue factory glazing", "#829592", .37, .16)
    lamp = m.mat("Warm canopy diffusers", "#f8e4ba", .36, .06, .48)
    rng = Random(605)

    def slab(mat, x0, x1, y0, y1, z0, z1):
        m.box(mat, ((x0+x1)/2, (y0+y1)/2, (z0+z1)/2), (x1-x0, y1-y0, z1-z0))

    def panel(mat, face, a, b, low, high, d0, d1):
        # Local u runs along the wall and d increases toward the outside.
        x, z, ux, uz = face
        u, d = (a+b)/2, (d0+d1)/2
        m.box(mat, (x+ux*u+uz*d, (low+high)/2, z+uz*u-ux*d),
              (b-a, high-low, d1-d0), 0 if ux else 90)

    def cladding(face, a, b, low, high, colors, pitch):
        x, z, ux, uz = face
        panel(colors[0], face, a, b, low, high, -.20, -.01)
        count = max(1, round((b-a)/pitch))
        width = (b-a)/count
        corrugation = ((0, 0), (.36, 0), (.49, .053), (.71, .053), (.84, 0), (1, 0))
        for j in range(count):
            u = a + j*width
            sheet = colors[(int((u-a)*.86)+int(low*.19)) % len(colors)]

            def at(frac, y, d):
                return x+ux*(u+frac*width)+uz*d, y, z+uz*(u+frac*width)-ux*d

            for (p, dp), (q, dq) in zip(corrugation, corrugation[1:]):
                m.quad(sheet, at(p,low,dp), at(p,high,dp), at(q,high,dq), at(q,low,dq))

    def elevation(face, a, b, low, high, colors, openings=(), pitch=.29):
        cursor = a
        for x, width, sill, head in openings:
            left, right = x-width/2, x+width/2
            cladding(face, cursor, left, low, high, colors, pitch)
            if sill > low:
                cladding(face, left, right, low, sill, colors, pitch)
            if head < high:
                cladding(face, left, right, head, high, colors, pitch)
            cursor = right
        cladding(face, cursor, b, low, high, colors, pitch)

    def sash(face, opening, columns):
        x, width, sill, head = opening
        a, b = x-width/2, x+width/2
        panel(iron, face, a, b, sill, head, -.164, -.13)
        for i in range(columns):
            left = a + width*i/columns
            right = a + width*(i+1)/columns
            panel(light_glass if i % 4 == 1 else glass, face, left+.025, right-.025,
                  sill+.035, head-.035, -.126, -.094)
        for i in range(columns+1):
            u = a+.023 + (width-.046)*i/columns
            panel(steel, face, u-.023, u+.023, sill, head, -.129, .029)
        for y in (sill+.026, (sill+head)*.5, head-.026):
            panel(steel, face, a, b, y-.023, y+.023, -.128, .035)
        panel(zinc, face, a-.06, b+.06, sill-.075, sill+.008, -.16, .131)

    def crew_door(face, opening):
        x, width, sill, head = opening
        a, b = x-width/2, x+width/2
        panel(iron, face, a, b, sill, head, -.18, -.071)
        panel(green, face, a+.056, b-.056, sill+.038, head-.065, -.071, -.019)
        panel(steel, face, a+.13, b-.13, sill+.17, sill+.43, -.021, .009)
        panel(glass, face, a+.20, b-.20, head-.55, head-.22, -.021, .010)
        panel(zinc, face, b-.235, b-.15, sill+.91, sill+1.015, -.026, .085)
        panel(zinc, face, a-.065, b+.065, sill-.045, sill+.016, -.19, .13)

    def handwheel(mat, x, y, z, radius):
        for j in range(18):
            a, b = tau*j/18, tau*(j+1)/18
            m.beam(mat, (x+radius*cos(a),y+radius*sin(a),z),
                   (x+radius*cos(b),y+radius*sin(b),z), .16*radius)
        for j in range(3):
            theta = tau*j/3
            m.beam(mat, (x,y,z), (x+radius*cos(theta),y+radius*sin(theta),z), .14*radius)
        m.beam(zinc, (x,y,z-.12*radius), (x,y,z+.80*radius), .43*radius)

    def apron_outline(half_x, half_z):
        bevel = .49
        return [(-half_x+bevel,-half_z), (half_x-bevel,-half_z), (half_x,-half_z+bevel),
                (half_x,half_z-bevel), (half_x-bevel,half_z), (-half_x+bevel,half_z),
                (-half_x,half_z-bevel), (-half_x,-half_z+bevel)]

    apron = apron_outline(17.67, 8.53)
    m.prism(paving, apron, 0, .13)
    for z in (-7.12, -3.32, 4.65, 7.07):
        m.box(footing, (0,.128,z), (34.13,.011,.030))

    # Each sandstone-colored pour wraps continuously around the cylinder.
    # Narrow recessed courses interrupt the slipform surface at construction lifts.
    segments, radius, silo_z = 64, 2.187, 1.19
    step = tau/segments
    centers = [-7.21+4.43*i for i in range(6)]

    def band(x, lo, hi, r0, r1, colors):
        slope = (r0-r1)/(hi-lo)
        length = (1+slope*slope)**.5
        for j, mat in enumerate(colors):
            a, b = step*j, step*(j+1)
            sa, ca, sb, cb = sin(a), cos(a), sin(b), cos(b)
            positions = ((x+r0*ca,lo,silo_z+r0*sa), (x+r1*ca,hi,silo_z+r1*sa),
                         (x+r1*cb,hi,silo_z+r1*sb), (x+r0*cb,lo,silo_z+r0*sb))
            na, nb = (ca/length,slope/length,sa/length), (cb/length,slope/length,sb/length)
            ua, ub = a*radius/3.2, b*radius/3.2
            uv = ((ua,-lo/3.2), (ua,-hi/3.2), (ub,-hi/3.2), (ub,-lo/3.2))
            m._face(mat, positions, uv, (na, na, nb, nb))

    def streak(x, sector, low, high, tint):
        a, b = step*sector, step*(sector+1)
        r = radius+.012
        lean = rng.uniform(-.13, .14)
        width = rng.uniform(.26, .64)

        def at(u, y):
            angle = a + (b-a)*u
            c, s = cos(angle), sin(angle)
            return (x+r*((1-u)*cos(a)+u*cos(b)), y, silo_z+r*((1-u)*sin(a)+u*sin(b))), (c,0,s)

        points = ((low,.50+lean,.022), (low+.21*(high-low),.50+lean*.52,width*.68),
                  (high,.50,width))
        for (y0, u0, w0), (y1, u1, w1) in zip(points, points[1:]):
            patch = ((u0-w0/2,y0), (u1-w1/2,y1), (u1+w1/2,y1), (u0+w0/2,y0))
            positions, normals = zip(*(at(u, y) for u, y in patch))
            uv = tuple(((a+(b-a)*u)*radius/3.2,-y/3.2) for u, y in patch)
            m._face(tint, positions, uv, normals)

    eave, throat = 17.63, 19.09
    for i, x in enumerate(centers):
        m.cyl(footing, (x,.25,silo_z), radius+.021, .24, segments)
        band(x, .37, .48, radius+.021, radius, [footing]*segments)
        band(x, .48, 1.41, radius, radius,
             [runoffs if (j+3*i)%11 < 4 else warm_concrete for j in range(segments)])
        low = 1.41
        for pour, high in enumerate((3.57, 7.02, 10.46, 13.91, 17.42)):
            base_color = (concrete, concrete, warm_concrete, concrete, patched_concrete, concrete)[i]
            colors = [warm_concrete if (j+6*i+4*pour)%47 < 5
                      else patched_concrete if (j+3*i-3*pour)%43 < 4
                      else base_color for j in range(segments)]
            band(x, low, high-.068, radius, radius, colors)
            for j in rng.sample(range(3,62), 7):
                top = high-rng.uniform(.09,.38)
                bottom = max(low+.04, top-rng.uniform(.53,2.44))
                streak(x, j, bottom, top, runoffs if j % 3 else patched_concrete)
            band(x, high-.068, high-.024, radius, radius-.021, [warm_concrete]*segments)
            band(x, high-.024, high+.022, radius-.021, radius-.021, [joint]*segments)
            band(x, high+.022, high+.059, radius-.021, radius, [base_color]*segments)
            low = high+.059
        band(x, low, eave, radius, 2.202, [warm_concrete]*segments)
        band(x, eave, throat, 2.202, .32,
             [(roof, zinc, roof, tarnish, zinc, roof, zinc)[(j//4+i*3)%7] for j in range(segments)])
        band(x, eave-.107, eave, 2.206, 2.206, [tarnish]*segments)
        for j in range(16):
            a = tau*j/16
            m.beam(zinc, (x+2.199*cos(a),eave+.025,silo_z+2.199*sin(a)),
                   (x+.315*cos(a),throat+.027,silo_z+.315*sin(a)), .044, .034)
        m.cyl(zinc, (x,19.18,silo_z), .391, .20, 24)
        m.cyl(tarnish, (x,19.71,silo_z), .263, 1.05, 20, .223)

        # The screw gate is mounted to a cast apron, with a hood over the outlet.
        slab(footing, x-.75,x+.75,.13,.30,-2.16,-.89)
        slab(footing, x-.55,x+.55,.30,1.52,-1.23,-.83)
        slab(steel, x-.447,x+.447,.34,1.46,-1.338,-1.22)
        slab(iron, x-.382,x+.382,.413,1.40,-1.37,-1.334)
        slab(green, x-.342,x+.342,.51,1.32,-1.421,-1.367)
        for side in (-1, 1):
            u = x+side*.326
            m.beam(steel, (u,.44,-1.73), (u,.86,-1.372), .104, .17)
            m.box(zinc, (x+side*.409,1.356,-1.348), (.063,.063,.071))
        slab(iron, x-.277,x+.277,.45,.69,-1.642,-1.47)
        m.beam(zinc, (x,.72,-1.742), (x,.91,-1.378), .677, .084)
        m.box(steel, (x,.429,-1.673), (.674,.095,.126))
        m.cyl(zinc, (x+.173,1.225,-1.447), .035, .65, 12)
        m.box(steel, (x+.173,1.476,-1.448), (.206,.107,.174))
        handwheel(yellow if i in (0, 5) else tarnish, x+.173, 1.276, -1.60, .132)
        slab(green, x-.30,x+.30,2.015,2.435,-1.039,-.96)
        m.sign(f"{i+1:02d}", (x,2.225,-1.045), .42,.294)

    # An enclosed conveyor on twin Warren trusses supplies each roof throat.
    left, right = -10.19, 17.10
    z0, z1 = -.16, 2.55
    conveyor_sill, conveyor_eave, conveyor_ridge = 20.25, 22.35, 22.79
    zinc_sheets = (zinc, roof, zinc, zinc, tarnish, bright_zinc, zinc)
    front_gallery = (0,z0,1,0)
    rear_gallery = (0,z1,-1,0)
    m.box(steel, ((left+right)/2,20.18,(z0+z1)/2), (right-left,.23,z1-z0+.12))
    for face, a, b, windows in (
        (front_gallery, left, right, [(x,1.16,20.99,21.82) for x in centers]),
        (rear_gallery, -right, -left, [(-x+.88,.96,21.01,21.74) for x in reversed(centers)]),
    ):
        elevation(face, a, b, conveyor_sill, conveyor_eave, zinc_sheets, windows, .31)
        for opening in windows:
            sash(face, opening, 3)
        for y in (conveyor_sill+.095, conveyor_eave-.108):
            panel(roof, face, a-.045, b+.045, y, y+.105, -.024, .106)
    end = (right,0,0,1)
    hatch = (1.15,.85,conveyor_sill,22.17)
    elevation(end, z0+.04, z1-.04, conveyor_sill, conveyor_eave, zinc_sheets, (hatch,))
    crew_door(end, hatch)
    m.tri(roof, (right,conveyor_eave,z0),
          (right,conveyor_ridge,(z0+z1)/2), (right,conveyor_eave,z1))
    roof_center = (z0+z1)/2
    for z in (z0-.176, z1+.176):
        m.beam(roof, ((left+right)/2,conveyor_eave+.01,z),
               ((left+right)/2,conveyor_ridge,roof_center), right-left+.31, .128)
        for j in range(33):
            x = left+.17+(right-left-.18)*j/32
            m.beam(zinc, (x,conveyor_eave+.083,z), (x,conveyor_ridge+.074,roof_center), .038)
    m.beam(bright_zinc, (left-.165,conveyor_ridge+.068,roof_center),
           (right+.165,conveyor_ridge+.068,roof_center), .17, .098)
    for z in (z0+.11, z1-.11):
        m.beam(steel, (left,19.28,z), (right,19.28,z), .16,.20)
        m.beam(steel, (left,20.09,z), (right,20.09,z), .17,.18)
        for j in range(12):
            a, b = left+(right-left)*j/12, left+(right-left)*(j+1)/12
            m.beam(steel, (a,19.30,z), ((a+b)/2,20.11,z), .112,.115)
            m.beam(steel, ((a+b)/2,20.11,z), (b,19.30,z), .112,.115)
        for x in centers:
            m.box(steel, (x,19.39,z), (.29,.175,.273))
            m.beam(steel, (x,18.19,z), (x,19.39,z), .154,.17)
            m.beam(steel, (x,18.33,z), (x+.54,19.29,z), .102)
    for x in centers:
        m.beam(steel, (x,19.26,z0+.07), (x,19.26,z1-.07), .18,.195)

    # Red headhouse. The lower annex and canopy are offset to keep the leg visible.
    west, east, front, back = -14.98, -9.93, -1.71, 5.29
    eaves, crown = 25.06, 25.89
    ridge = (west+east)/2
    wall_front = (0,front,1,0)
    wall_back = (0,back,-1,0)
    wall_east = (east,0,0,1)
    wall_west = (west,0,0,-1)
    red_sheets = (red, red, red_dark, red, red_faded, red, red_dark, red)
    slab(footing, west-.055,east+.055,.13,.26,front-.052,back+.052)
    rolling = (-13.06,3.54,.26,3.93)
    middle_lights = (-13.79,1.59,13.39,14.48)
    upper_lights = (-12.74,2.62,23.22,24.34)
    side_lights = (.64,2.43,23.05,24.17)
    service_door = (-10.66,1.04,20.26,22.30)
    for low, high, openings in ((.26,4.68,(rolling,)),(4.68,10.32,()),
                                (10.32,17.92,(middle_lights,)),
                                (17.92,22.71,(service_door,)),
                                (22.71,eaves,(upper_lights,))):
        elevation(wall_front, west, east, low, high, red_sheets, openings)
    for y in (4.68,10.32,17.92,22.71):
        panel(oxide, wall_front, west, east, y-.024, y+.014, -.019, .070)
    crew_door(wall_front, service_door)
    sash(wall_front, middle_lights, 4)
    sash(wall_front, upper_lights, 6)
    for face, a, b, opening in (
        (wall_back,-east,-west,(-ridge,2.62,23.07,24.14)),
        (wall_west,-back,-front,(-2.01,2.14,22.91,24.06)),
        (wall_east,front,back,side_lights),
    ):
        for low, high in ((.26,6.86),(6.86,13.27),(13.27,21.93),(21.93,22.72)):
            elevation(face, a, b, low, high, red_sheets)
        elevation(face, a, b, 22.72, eaves, red_sheets, (opening,))
        sash(face, opening, 5)
        for y in (6.86, 13.27, 21.93):
            panel(oxide, face, a, b, y, y+.065, -.025, .078)
    for x in (west,east):
        for z in (front,back):
            m.box(oxide, (x,(.27+eaves)/2,z), (.127,eaves-.27,.127))
    m.profile(red_dark, [(west,eaves),(east,eaves),(ridge,crown)], front-.037,front+.10)
    m.profile(red, [(west,eaves),(east,eaves),(ridge,crown)], back-.10,back+.037)
    for x in (west-.24,east+.24):
        m.beam(roof, (x,eaves-.037,(front+back)/2), (ridge,crown,(front+back)/2),
               back-front+.52, .149)
        for j in range(17):
            z = front-.18+(back-front+.36)*j/16
            m.beam(zinc, (x,eaves+.063,z), (ridge,crown+.092,z), .055)
    m.beam(oxide, (ridge,crown+.09,front-.275), (ridge,crown+.09,back+.275), .221, .103)
    m.cyl(steel, (ridge-.95,25.86,3.70), .159,.65,20)
    m.cyl(zinc, (ridge-.95,26.21,3.70), .189,.10,20, .129)

    slab(oxide, -14.78,-11.84,20.93,21.79,front-.113,front-.036)
    m.sign("GAVIOTA", (-13.31,21.36,front-.122), 2.72,.59)
    m.sign("GRAIN TERMINAL", (-13.54,20.59,front-.083), 2.31,.247, color="#e5cbaa")

    annex_west, annex_back = -17.17, 7.52
    door = (-16.06,1.09,.26,2.55)
    slab(footing, annex_west-.04,west+.02,.13,.26,front-.04,annex_back+.045)
    annex_front_eave, annex_rear_eave = 7.46, 7.10
    elevation(wall_front, annex_west, west, .26, annex_front_eave, red_sheets, (door,))
    crew_door(wall_front, door)
    west_window = (-1.68,1.93,3.31,4.53)
    annex_west_wall = (annex_west,0,0,-1)
    elevation(annex_west_wall, -annex_back, -front, .26, annex_rear_eave, red_sheets, (west_window,))
    sash(annex_west_wall, west_window, 4)
    elevation((0,annex_back,-1,0), -east, -annex_west, .26, annex_rear_eave, red_sheets)
    elevation(wall_east, back, annex_back, .26, annex_rear_eave, red_sheets)
    for x, z, y, tangent in ((annex_west,front,annex_front_eave,-1),(east,back,7.19,1)):
        base_a, base_b = (x,annex_rear_eave,z), (x,annex_rear_eave,annex_back)
        tip = (x,y,z)
        if tangent < 0:
            m.tri(red_dark, base_a, base_b, tip)
        else:
            m.tri(red_dark, base_b, base_a, tip)
    for a, b, z in ((annex_west-.18,west+.094,front-.14),(west+.094,east+.18,back-.045)):
        mid = (a+b)/2
        roof_y = 7.14+.39*(annex_back+.21-z)/(annex_back+.21-front+.14)
        m.beam(roof, (mid,7.14,annex_back+.21), (mid,roof_y,z), b-a,.137)

    # Receiving shutter, floor grate and steel-framed loading canopy.
    bay_x, bay_width, sill, head = rolling
    bay_a, bay_b = bay_x-bay_width/2, bay_x+bay_width/2
    panel(iron, wall_front, bay_a,bay_b,sill,head,-.44,-.337)
    panel(green, wall_front, bay_a+.11,bay_b-.11,sill+.11,head-.138,-.337,-.279)
    for j in range(16):
        y = sill+.19+j*.208
        panel(zinc, wall_front, bay_a+.14,bay_b-.14,y,y+.026,-.283,-.255)
    for x in (bay_a+.065, bay_b-.065):
        panel(zinc, wall_front, x-.062,x+.062,sill,head,-.31,.119)
    panel(steel, wall_front, bay_a-.105,bay_b+.105,head-.137,head+.141,-.32,.154)
    m.sign("RECEIVING", (bay_x,4.24,front-.089), 2.16,.33, color="#e5cbaa")
    slab(iron, bay_x-1.42,bay_x+1.42,.13,.166,-5.27,-3.64)
    for j in range(13):
        x = bay_x-1.356+.226*j
        m.box(steel, (x,.176,-4.455), (.108,.050,1.61))
    for z in (-5.267,-4.455,-3.643):
        m.box(zinc, (bay_x,.179,z), (2.863,.058,.068))

    outer, canopy_a, canopy_b = -7.09, -17.44, -11.22
    m.beam(zinc, ((canopy_a+canopy_b)/2,4.44,outer), ((canopy_a+canopy_b)/2,5.46,front-.06),
           canopy_b-canopy_a, .127)
    m.beam(steel, (canopy_a,4.26,outer+.37),(canopy_b,4.26,outer+.37), .17,.215)
    for x in (-17.14,-15.27,-11.46):
        z = outer+.43
        m.box(footing, (x,.239,z), (.37,.218,.36))
        m.box(steel, (x,2.305,z), (.172,3.97,.172))
        m.box(yellow, (x,.667,z), (.188,.61,.189))
        m.beam(steel, (x,3.70,z), (x,4.50,z+.87), .117,.16)
        m.beam(steel, (x,4.345,outer+.03), (x,5.355,front-.067), .127,.18)
    for j in range(20):
        x = canopy_a+.086+(canopy_b-canopy_a-.172)*j/19
        m.beam(roof, (x,4.509,outer), (x,5.532,front-.06), .038,.052)
    m.beam(roof, (canopy_a-.022,4.411,outer-.055),(canopy_b+.022,4.411,outer-.055), .174,.12)
    for x in (-16.22,-13.07):
        m.box(steel, (x,4.84,-4.44), (.086,.191,.095))
        m.box(steel, (x,4.71,-4.44), (.663,.142,.197))
        m.box(lamp, (x,4.632,-4.44), (.583,.033,.135))
    for x in (-14.81, -11.33):
        m.cyl(yellow, (x,.606,-2.16), .085, .95, 16)
        m.cyl(oxide, (x,.18,-2.16), .127, .10, 16)

    # The elevator has a paired feed and return leg. Braces deliberately leave
    # the sprocket, motor and lower service section visible from the street.
    leg_a, leg_b = -11.39, -9.49
    leg_front, leg_back = -3.59, front-.035
    levels = (.37,5.60,10.45,15.46,20.30,22.54)
    for x in (leg_a, leg_b):
        for z in (leg_front, leg_back):
            slab(footing, x-.21,x+.21,.13,.37,z-.21,z+.21)
            slab(steel, x-.082,x+.082,.35,22.54,z-.082,z+.082)
        for low, high in zip(levels, levels[1:]):
            m.beam(steel, (x,high,leg_front), (x,high,leg_back), .116,.14)
            m.beam(steel, (x,low+.10,leg_front), (x,high-.11,leg_back), .103)
    for z in (leg_front, leg_back):
        for low, high in zip(levels, levels[1:]):
            m.beam(steel, (leg_a,high,z), (leg_b,high,z), .133,.16)
            if z == leg_back or low in (5.60, 15.46):
                m.beam(steel, (leg_a,low+.16,z), (leg_b,high-.093,z), .105)
    drive_x, shaft_z = -10.43, -2.812
    for x, material in ((drive_x-.37,roof),(drive_x+.37,zinc)):
        m.box(material, (x,11.18,shaft_z+.16), (.47,19.47,.49))
        for y in (2.23,6.32,10.35,14.38,18.41,20.56):
            m.box(steel, (x,y,shaft_z+.16), (.526,.102,.573))
    m.box(iron, (drive_x,.81,shaft_z+.10), (1.27,1.36,.891))
    m.box(roof, (drive_x,21.35,shaft_z+.31), (1.19,1.26,.792))
    m.beam(zinc, (drive_x,21.72,shaft_z+.35),(drive_x,21.53,front+.10), .55,.49)
    m.box(zinc, (drive_x-.63,21.39,shaft_z+.08), (.63,.49,.532))
    handwheel(zinc, drive_x+.105, 21.51, shaft_z-.337, .468)
    handwheel(tarnish, drive_x-.42, 20.96, shaft_z-.348, .216)
    for x in (drive_x-.42,drive_x+.105):
        m.beam(iron, (x,19.83,shaft_z-.34),(x,21.42,shaft_z-.34), .111)
    for j in range(6):
        m.box(oxide, (drive_x+.105,19.92+j*.236,shaft_z-.402), (.215,.114,.143))
    m.beam(zinc, (drive_x-.37,13.93,shaft_z+.13),(-11.55,13.50,-2.14), .41,.40)
    m.beam(zinc, (-11.55,13.50,-2.14),(-12.52,10.52,-2.48), .43,.40)
    m.beam(zinc, (-12.52,10.52,-2.48),(-12.68,6.98,-2.49), .46,.46)
    m.beam(tarnish, (-12.68,6.98,-2.49),(-12.70,5.24,-3.01), .45,.46)
    m.box(steel, (-12.52,10.51,-2.48), (.56,.14,.53))

    def guardrail(points, deck):
        for (x0, z0), (x1, z1) in zip(points, points[1:]):
            for y, size in ((deck+.52,.050),(deck+1.07,.064)):
                m.beam(yellow, (x0,y,z0), (x1,y,z1), size)
            count = max(1, round(((x1-x0)**2+(z1-z0)**2)**.5/1.26))
            for i in range(count+1):
                t = i/count
                m.box(yellow, (x0+(x1-x0)*t,deck+.535,z0+(z1-z0)*t), (.064,1.07,.064))

    for deck in (5.58,20.26):
        a, b, near = -11.78,-9.12,-4.18
        slab(steel, a,b,deck-.145,deck,near,leg_back)
        for j in range(10):
            z = near+.124+(leg_back-near-.25)*j/9
            m.box(zinc, ((a+b)/2,deck+.008,z), (b-a-.132,.030,.058))
        guardrail([(a,leg_back),(a,near),(b,near),(b,-3.24)], deck)
        guardrail([(b,-2.61),(b,leg_back)], deck)
        for x in (leg_a,leg_b):
            m.beam(steel, (x,deck-1.00,leg_front), (x,deck-.11,near+.07), .108,.121)
    ladder_x = -9.21
    for z in (-3.21,-2.65):
        m.beam(steel, (ladder_x,.43,z), (ladder_x,21.27,z), .066)
    for j in range(64):
        y = .53+j*.32
        m.beam(zinc, (ladder_x,y,-3.21), (ladder_x,y,-2.65), .037)
    for y in (1.62,4.79,8.35,11.91,15.47,19.02):
        for z in (-3.21,-2.65):
            m.beam(steel, (leg_b,y,z), (ladder_x,y,z), .067)
