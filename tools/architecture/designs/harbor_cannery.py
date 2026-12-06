"""Anchor Works, a tidewater packing hall expanded around its original boiler stack."""

from math import cos, sin, tau


TITLE = "Консервный цех Anchor Works"
CATEGORY = "Инфраструктура"


def build(m):
    brick = m.mat("Kiln red cannery brick", "#b16b50", .88, finish="brick")
    clinker = m.mat("Burnt red brick dressings", "#874e41", .83, finish="brick")
    stone = m.mat("Salt worn quay concrete", "#b6ab98", .89, finish="concrete")
    wood = m.mat("Oiled wharf timbers", "#926a48", .83, finish="wood")
    board = m.mat("Painted cold store boards", "#91aea0", .70, finish="wood")
    roof = m.mat("Weathered blue zinc roof", "#64797a", .57, .34)
    steel = m.mat("Petrol blue ironwork", "#324e51", .58, .36)
    zinc = m.mat("Galvanized sheet and gutters", "#a3b4b1", .51, .49)
    tin = m.mat("Enamel ice bins", "#c5d0bd", .54, .31)
    teal = m.mat("Aquamarine cannery enamel", "#467b77", .57, .21)
    cream = m.mat("Ivory painted frames", "#dfd3b3", .67)
    glass = m.mat("Sea blue factory glass", "#668e98", .27, .33)
    glass_light = m.mat("Frosted northlights", "#91afb0", .35, .22)
    iron = m.mat("Blackened machinery iron", "#393e3c", .73, .23)
    ochre = m.mat("Packing crate ochre", "#cf9c5e", .73)
    lamp = m.mat("Warm dock lamps", "#ffe4a8", .37, .1, .53)

    west, east, front, back = -17.8, 7.6, -7.3, 8.85
    floor, eave = .96, 7.46
    front_face, back_face = (0, front, 1, 0), (0, back, -1, 0)
    east_face, west_face = (east, 0, 0, 1), (west, 0, 0, -1)

    def slab(mat, x0, x1, y0, y1, z0, z1):
        m.box(mat, ((x0+x1)/2, (y0+y1)/2, (z0+z1)/2), (x1-x0, y1-y0, z1-z0))

    def panel(mat, facade, u0, u1, y0, y1, d0, d1):
        # u runs along the elevation, d points out toward the quay.
        x, z, dx, dz = facade
        u, d = (u0+u1)/2, (d0+d1)/2
        m.box(mat, (x+dx*u+dz*d, (y0+y1)/2, z+dz*u-dx*d),
              (u1-u0, y1-y0, d1-d0), 0 if dx else 90)

    def wall(mat, facade, start, end, bottom, top, openings):
        cursor = start
        for u, width, sill, head in openings:
            left, right = u-width/2, u+width/2
            panel(mat, facade, cursor, left, bottom, top, -.43, 0)
            if bottom < sill:
                panel(mat, facade, left, right, bottom, sill, -.43, 0)
            if head < top:
                panel(mat, facade, left, right, head, top, -.43, 0)
            cursor = right
        panel(mat, facade, cursor, end, bottom, top, -.43, 0)

    def sash(facade, opening, columns=3):
        u, width, sill, head = opening
        a, b = u-width/2, u+width/2
        panel(glass, facade, a, b, sill, head, -.28, -.24)
        panel(glass_light, facade, a+.035, a+width/columns, (sill+head)/2, head-.035, -.237, -.229)
        for i in range(columns+1):
            c = a+.034+(width-.068)*i/columns
            panel(steel, facade, c-.034, c+.034, sill, head, -.235, -.10)
        for h in (sill+.036, sill+.54*(head-sill), head-.036):
            panel(steel, facade, a, b, h-.036, h+.036, -.236, -.097)
        panel(stone, facade, a-.095, b+.095, sill-.11, sill+.018, -.30, .14)

    def staff_door(facade, opening):
        u, width, sill, head = opening
        a, b = u-width/2, u+width/2
        panel(steel, facade, a, b, sill, head, -.34, -.24)
        panel(teal, facade, a+.075, b-.075, sill+.035, head-.08, -.239, -.19)
        panel(glass, facade, a+.19, b-.19, sill+1.12, head-.22, -.187, -.159)
        panel(zinc, facade, a+.25, b-.25, sill+.16, sill+.37, -.19, -.151)
        panel(ochre, facade, b-.22, b-.17, sill+.87, sill+1.10, -.18, -.07)
        panel(stone, facade, a-.09, b+.09, sill-.055, sill+.02, -.35, .16)

    def fish_box(x, y, z, hue, width=1.02):
        m.box(hue, (x, y+.22, z), (width, .415, .68))
        m.box(hue, (x, y+.435, z), (width+.056, .078, .733))
        for side in (-1, 1):
            m.box(iron, (x+side*width*.32, y+.32, z-.343), (.18, .044, .016))

    slab(stone, west-.07, east+.07, 0, floor, front-.025, back+.04)
    doors = [(-10.92, 3.94, floor, 4.36), (-4.65, 4.14, floor, 4.36), (1.59, 4.12, floor, 4.36)]
    staff = (-15.70, 1.29, floor, 3.24)
    weigh_window = (5.60, 1.72, 1.82, 3.25)
    wall(brick, front_face, west, east, floor, 5.57, [staff, *doors, weigh_window])
    staff_door(front_face, staff)
    sash(front_face, weigh_window, 2)
    upper_windows = [(-14.63, 4.04, 5.98, 7.09), (4.72, 4.03, 5.98, 7.09)]
    wall(brick, front_face, west, east, 5.57, eave, upper_windows)
    for window in upper_windows:
        sash(front_face, window, 4)

    for face, start, end, locations in (
        (back_face, -east, -west, (-4.87, .78, 6.46, 13.40)),
        (west_face, -back+.43, -front-.43, (-5.58, -.52, 4.49)),
        (east_face, front+.43, back-.43, (-4.40,)),
    ):
        windows = [(u, 3.04, 2.08, 4.96) for u in locations]
        wall(brick, face, start, end, floor, eave, windows)
        for window in windows:
            sash(face, window, 3)
        panel(clinker, face, start, end, eave-.28, eave-.135, -.42, .058)
    for face, start, end in ((front_face, west, east), (back_face, -east, -west)):
        for u in (start+.24, end-.24):
            panel(clinker, face, u-.22, u+.22, floor, eave-.06, -.07, .106)
        panel(clinker, face, start, end, eave-.19, eave-.075, -.21, .075)

    # Three distinct northlights. The clipped glazing in the ends sits behind the masonry.
    for index, (left, crest, right, high) in enumerate((
        (west, -10.52, -9.34, 10.46), (-9.34, -2.57, -1.13, 11.30), (-1.13, 6.18, east, 10.82),
    )):
        def pitch(x):
            return eave+(high-eave)*(x-left)/(crest-left)

        a, b, sill = left+1.47, crest-.33, eave+.20
        for z, direction in ((front, 1), (back, -1)):
            d0, d1 = sorted((z, z+direction*.22))
            for outline in (
                [(left,eave), (a,eave), (a,pitch(a))],
                [(a,eave), (b,eave), (b,sill), (a,sill)],
                [(a,pitch(a)-.20), (b,pitch(b)-.20), (b,pitch(b)), (a,pitch(a))],
                [(b,eave), (right,eave), (crest,high), (b,pitch(b))],
            ):
                m.profile(board, outline, d0, d1)
            inside = sorted((z+direction*.16, z+direction*.22))
            m.profile(glass, [(a,sill), (b,sill), (b,pitch(b)-.20), (a,pitch(a)-.20)], *inside)
            for i in range(6):
                x = a+.04+(b-a-.08)*i/5
                ytop = pitch(x)-.19
                m.box(cream, (x, (sill+ytop)/2, z+direction*.083), (.075, ytop-sill, .12))
            m.beam(cream, (a, sill, z+direction*.076), (b, sill, z+direction*.076), .13, .11)
            m.beam(cream, (a, pitch(a)-.17, z+direction*.076),
                   (b, pitch(b)-.17, z+direction*.076), .105, .13)
        m.profile(roof, [(left-.065,eave-.015), (crest,high-.015), (crest+.04,high+.15),
                         (left-.065,eave+.15)], front-.22, back+.21)
        divisions = 8
        for j in range(divisions):
            z0 = front-.18+(back-front+.36)*j/divisions
            z1 = front-.18+(back-front+.36)*(j+1)/divisions
            m.profile(glass_light if (j+index)%4 == 2 else glass,
                      [(crest,high), (right,eave), (right+.035,eave+.12), (crest+.035,high+.12)], z0, z1)
        for j in range(divisions+1):
            z = front-.18+(back-front+.36)*j/divisions
            m.beam(zinc, (left-.055, eave+.17, z), (crest, high+.17, z), .055, .061)
            m.beam(cream, (crest+.06, high+.115, z), (right+.055, eave+.115, z), .09, .105)
        m.box(zinc, (crest+.02, high+.16, (front+back)/2), (.22, .17, back-front+.55))
        m.box(steel, ((crest+right)/2+.050, (high+eave)/2+.12, (front+back)/2),
              (.09, .10, back-front+.41))

    # The quay-side shutters roll up independently and expose concrete-floored packing bays.
    for i, ((x, width, sill, head), shutter) in enumerate(zip(doors, (1.025, 2.23, 3.68))):
        a, b = x-width/2, x+width/2
        for c in (a, b):
            slab(clinker, c-.10, c+.10, sill, head+.12, front+.05, front+3.16)
            slab(iron, c-.065, c+.065, sill, head, front+.55, front+.71)
        slab(steel, a, b, sill, head+.10, front+3.08, front+3.16)
        slab(wood, a, b, head-.02, head+.13, front+.41, front+3.15)
        slab(roof if i != 1 else teal, a+.03, b-.03, shutter, head+.02, front+.65, front+.72)
        lines = int((head-shutter)/.225)
        for k in range(lines):
            h = shutter+.10+k*.225
            slab(zinc, a+.055, b-.055, h, h+.032, front+.624, front+.655)
        slab(iron, a+.025, b-.025, shutter, shutter+.071, front+.605, front+.71)
        panel(stone, front_face, a-.19, b+.19, head, head+.23, -.41, .105)
        panel(steel, front_face, a+.08, b-.08, sill-.016, sill+.028, -.81, .21)
        if i:
            for k, hue in enumerate((ochre, teal, ochre)):
                fish_box(a+.69+(k%2)*1.08, sill+(k//2)*.48, front+1.07, hue)
            fish_box(b-.57, sill, front+2.01, tin, .83)
        m.box(steel, (x, 4.79, front-.13), (.77,.29,.26))
        m.box(lamp, (x, 4.71, front-.275), (.58,.092,.043))

    dock = front-2.86
    slab(wood, west-.09, east+.05, .75, floor, dock, front+.01)
    slab(wood, west-.13, east+.09, .44, .75, dock+.015, dock+.24)
    for x in (-17.32, -13.1, -8.0, -1.76, 4.45, 7.22):
        slab(stone, x-.27, x+.27, 0, .74, dock+.20, dock+.82)
        slab(iron, x-.24, x+.24, .38, .82, dock-.12, dock+.02)
    for j in range(6):
        h = (j+1)*.16
        slab(stone, -16.81, -14.58, 0, h, dock-1.86+j*.31, dock-1.55+j*.31)
    for x in (-16.75, -14.64):
        for z, y in ((dock-1.68,.16), (dock-.13,.96)):
            m.box(steel, (x,y+.46,z), (.065,.92,.065))
        m.beam(steel, (x,1.06,dock-1.72), (x,1.91,dock-.10), .073)
    # Heavy timber plate and knee-braces carry a single sloping, standing-seam canopy.
    outer = front-3.10
    m.beam(roof, (-4.68,4.66,outer), (-4.68,5.40,front+.10), 18.59, .15)
    slab(wood, -13.97, 4.62, 4.42, 4.66, outer+.055, outer+.30)
    for x in (-13.45, -7.83, -1.64, 4.16):
        z = outer+.49
        m.box(wood, (x,2.73,z), (.245,3.54,.245))
        m.box(iron, (x,1.15,z), (.263,.38,.263))
        m.beam(wood, (x,4.58,outer+.04), (x,5.28,front-.02), .145, .22)
        for side in (-1,1):
            m.beam(wood, (x,3.84,z), (x+side*.79,4.46,z), .135, .15)
        m.beam(wood, (x,3.77,z), (x,4.82,z+.88), .14, .16)
    for j in range(13):
        x = -13.84+j*1.52
        m.beam(zinc, (x,4.754,outer+.012), (x,5.493,front+.087), .048)

    # Raised painted anchor with a real ring on the enamel sign.
    slab(wood, -11.60, 1.92, 5.70, 7.37, front-.15, front+.015)
    slab(steel, -11.50, 1.82, 5.78, 7.29, front-.205, front-.148)
    ax, ay, az = -10.49, 6.53, front-.244
    for a, b in (((0,.37),(0,-.52)), ((-.30,.21),(.30,.21)), ((0,-.52),(-.42,-.22)),
                 ((0,-.52),(.42,-.22)), ((-.42,-.22),(-.44,-.06)), ((.42,-.22),(.44,-.06))):
        m.beam(ochre, (ax+a[0],ay+a[1],az), (ax+b[0],ay+b[1],az), .093)
    for j in range(12):
        a, b = tau*j/12, tau*(j+1)/12
        m.beam(ochre, (ax+.117*cos(a),ay+.46+.117*sin(a),az),
               (ax+.117*cos(b),ay+.46+.117*sin(b),az), .058)
    m.sign("ANCHOR WORKS", (-4.02,6.70,front-.218), 10.45, .90)
    m.sign("LUMA BAY FISH PACKERS", (-4.02,6.02,front-.219), 8.95, .29, color="#e0b576")

    # The later, lower cold-packing wing wraps around the east side of the hall.
    px, end, pfront, pback = east-.025, 17.48, -1.31, 9.18
    h0, h1 = 7.12, 5.66
    cold_face = (end,0,0,1)
    slab(stone, px, end+.05, 0, .36, pfront-.035, pback+.04)
    for z, d in ((pfront,1), (pback,-1)):
        m.profile(board, [(px,.36),(end,.36),(end,h1),(px,h0)], *sorted((z,z+.29*d)))
        for j in range(22):
            x = px+.16+j*.448
            height = h0+(h1-h0)*(x-px)/(end-px)
            m.box(teal, (x,(height+.38)/2,z-d*.031), (.052,height-.38,.084))
    cold_windows = [(.16,1.95,2.52,4.59), (3.45,2.26,2.52,4.59)]
    cold_door = (7.02,1.28,.36,2.66)
    wall(board, cold_face, pfront+.29, pback-.29, .36, h1, [*cold_windows, cold_door])
    for window in cold_windows:
        sash(cold_face, window)
    staff_door(cold_face, cold_door)
    for j in range(24):
        u = pfront+.13+j*.44
        cuts = [(sill,head) for c,w,sill,head in [*cold_windows,cold_door] if abs(u-c)<w/2+.03]
        spans = [(.36,h1)] if not cuts else [(.36,cuts[0][0]),(cuts[0][1],h1)]
        for low, high in spans:
            if high > low:
                panel(teal,cold_face,u-.027,u+.027,low,high,-.008,.055)
    m.profile(roof, [(px-.08,h0-.015),(end+.28,h1-.065),(end+.28,h1+.14),(px-.08,h0+.19)],
              pfront-.25, pback+.25)
    for j in range(9):
        z = pfront-.12+j*1.34
        m.beam(zinc,(px+.02,h0+.20,z),(end+.25,h1+.154,z),.055)
    panel(cream, cold_face, 5.46, 8.46, 3.74, 4.46, .06, .128)
    m.sign("COLD PACK", (end+.141,4.10,6.96), 2.67, .44, -90, "#375855")
    slab(stone, end, end+.58, 0,.19, 6.11,7.92)
    slab(stone, end,end+.31,.19,.36,6.13,7.90)

    # Twin ice hoppers: the conical outlets clear the stacking tubs below.
    bins = ((10.39,-4.52,1.42,8.48), (15.00,-4.08,1.22,7.92))
    for i, (x,z,r,top) in enumerate(bins):
        ring, toe = 4.26, 2.35
        for side in (-1,1):
            for fore in (-1,1):
                lx, lz = x+side*.69*r, z+fore*.69*r
                m.box(stone,(lx,.14,lz),(.47,.28,.47))
                m.box(steel,(lx,(ring+.28)/2,lz),(.16,ring-.28,.16))
            m.beam(teal,(x+side*.69*r,.59,z-.69*r),(x+side*.69*r,ring-.25,z+.69*r),.093)
            m.beam(steel,(x-.69*r,ring-.22,z+side*.69*r),(x+.69*r,ring-.22,z+side*.69*r),.17,.23)
        m.cyl(zinc,(x,(ring+toe)/2,z),.255,ring-toe,24,r)
        m.cyl(tin,(x,(ring+top)/2,z),r,top-ring,32)
        m.cyl(zinc,(x,top+.23,z),r+.065,.46,32,.16)
        m.cyl(iron,(x,toe-.15,z),.245,.31,18)
        m.cyl(teal,(x,ring+1.67,z),r+.015,.48,32)
        for y in (ring,ring+.82,top-.87,top-.035):
            m.cyl(zinc,(x,y,z),r+.042,.092,32)
        m.box(teal,(x,ring+1.67,z-r-.036),(1.03,.47,.10))
        m.sign(("ICE 1","ICE 2")[i], (x,ring+1.67,z-r-.098), .83,.30)
        fish_box(x,.015,z,teal if i else ochre,1.23)
    slab(steel,8.64,16.62,6.65,6.84,-3.00,-2.16)
    slab(steel,11.74,12.61,6.65,6.84,-2.19,pfront+.11)
    for z in (-2.96,-2.2):
        runs = [(8.67,16.59)] if z < -2.5 else [(8.67,11.75),(12.61,16.59)]
        for a,b in runs:
            for y in (7.33,7.83):
                m.beam(zinc,(a,y,z),(b,y,z),.062)
            count = max(1,round((b-a)/1.52))
            for j in range(count+1):
                x = a+(b-a)*j/count
                m.box(steel,(x,7.34,z),(.066,1.0,.066))
    for x in (9.13, 15.77):
        m.beam(steel,(x,5.27,pfront),(x,6.68,-2.91),.16)
    m.box(teal,(10.15,7.33,1.12),(1.38,1.25,1.66))
    m.box(zinc,(10.15,7.98,1.12),(1.56,.14,1.84))
    m.beam(zinc,(10.16,7.80,.65),(10.39,8.93,-4.50),.45,.42)
    m.beam(roof,(10.39,8.92,-4.50),(15,8.39,-4.08),.34,.28)

    # The old boiler stack flares out into a corbelled crown with a recessed flue.
    cx, cz = -19.16, 5.51
    slab(stone,-20.90,west+.02,0,.37,.84,8.64)
    slab(brick,-20.81,west+.02,.37,3.60,.92,8.57)
    slab(clinker,-20.89,west+.03,3.48,3.68,.83,8.66)
    slab(roof,-20.94,west+.06,3.67,3.84,.77,8.73)
    m.cyl(clinker,(cx,4.23,cz),1.48,.93,32,1.38)
    m.cyl(brick,(cx,12.25,cz),1.38,15.10,40,.92)
    for y in (6.1,10.55,15.07,18.75):
        r = 1.38-.46*(y-4.70)/15.10
        m.cyl(iron,(cx,y,cz),r+.028,.105,40)
    m.cyl(clinker,(cx,19.92,cz),.94,.26,40,1.075)
    m.cyl(brick,(cx,20.18,cz),1.075,.26,40,1.13)
    m.cyl(iron,(cx,20.325,cz),1.131,.040,40)
    for j in range(40):
        a,b = tau*j/40, tau*(j+1)/40
        def point(r,y,t):
            return cx+r*cos(t),y,cz+r*sin(t)
        for mat,lower,upper in ((clinker,(1.13,20.34),(1.20,20.49)),
                                (brick,(1.20,20.49),(1.20,20.76)),
                                (iron,(1.20,20.76),(.75,20.76)),
                                (iron,(.75,20.76),(.75,20.345))):
            m.quad(mat,point(*lower,a),point(*upper,a),point(*upper,b),point(*lower,b))
    for side in (-1,1):
        m.beam(iron,(cx+side*.226,3.84,cz-1.68),(cx+side*.226,17.92,cz-1.23),.064)
    for j in range(35):
        t = j/34
        y, z = 4.04+13.81*t, cz-1.675+.442*t
        m.beam(iron,(cx-.232,y,z),(cx+.232,y,z),.052)
