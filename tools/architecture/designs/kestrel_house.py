"""A post-and-beam hillside house with a folded roof over an open living terrace."""
from math import cos, pi, radians, sin
from random import Random


TITLE = "Дом Kestrel House"
CATEGORY = "Жильё"


def build(m):
    zinc = m.mat("Kestrel patinated zinc", "#81948e", .51, .28)
    seam = m.mat("Folded zinc seams", "#82948d", .48, .32)
    steel = m.mat("Bronze black structural steel", "#373e3b", .50, .40)
    bronze = m.mat("Bronze window frames", "#584d3d", .42, .51)
    fir = m.mat("Douglas fir beams", "#986849", .65, finish="wood")
    cedar = m.mat("Honey cedar soffit", "#c99061", .69, finish="wood")
    batten = m.mat("Redwood boarding", "#af7953", .72, finish="wood")
    walnut = m.mat("Oiled walnut", "#7d523a", .57, finish="wood")
    stone = m.mat("Board cast foundation", "#a99c86", .90, finish="concrete")
    sand = m.mat("Sand coloured terrazzo", "#dcc7a5", .69, finish="concrete")
    cream = m.mat("Warm chalk plaster", "#e7d6b8", .86, finish="plaster")
    clear = m.mat("Low iron living room glass", "#9ebec3", .13, .08, alpha=.16)
    tinted = m.mat("Reeded privacy glass", "#739694", .26, .17)
    mortar = m.mat("Recessed sandstone joints", "#988873", .88)
    ledges = [m.mat("Ledge sandstone " + str(i+1), col, .88, finish="concrete")
              for i, col in enumerate(("#c3ac8e", "#b8a185", "#c9b698", "#aa947d"))]
    dark = m.mat("Refractory firebrick", "#554b41", .94)
    door = m.mat("Persimmon enamel", "#ba5636", .44)
    brass = m.mat("Brushed brass", "#c5a366", .38, .56)
    rust = m.mat("Cognac wool", "#bd7952", .86, emission=.025)
    linen = m.mat("Natural linen", "#e8d5aa", .89, emission=.035)
    moss = m.mat("Moss green woven fabric", "#778671", .89)
    opal = m.mat("Opaline light", "#f7e9c7", .30, emission=.35)
    foliage = m.mat("Strelitzia leaves", "#608270", .77)

    floor = 1.46
    west, east, north = -4.85, 7.15, 4.08
    bedroom, entry, living = -2.18, -1.05, -2.98
    valley, eave_w, eave_e = -.35, -5.62, 8.36
    eave_front, eave_back = -4.18, 4.84

    def box(mat, x0, x1, y0, y1, z0, z1):
        m.box(mat, ((x0+x1)/2, (y0+y1)/2, (z0+z1)/2), (x1-x0, y1-y0, z1-z0))

    def height(x):
        return 4.26 + max((valley-x)*.335, (x-valley)*.245)

    def slope_band(mat, a, b, low, high, z0, z1):
        m.profile(mat, [(a,height(a)+low), (b,height(b)+low),
                        (b,height(b)+high), (a,height(a)+high)], z0, z1)

    # The west wing bears on a stepped retaining wall. The living wing spans six
    # isolated footings, with continuous steel joists running out under the deck.
    footprint = [(west,bedroom), (-2.53,bedroom), (-2.53,entry), (.47,entry),
                 (.47,living), (east,living), (east,north), (west,north)]
    m.prism(steel, footprint, floor-.25, floor-.105)
    m.prism(sand, footprint, floor-.105, floor)
    for x0,x1,top,z0 in ((west,-2.53,1.24,bedroom+.07), (-2.53,-.42,1.23,entry+.08),
                         (-.42,1.43,.97,2.28), (1.43,3.26,.60,2.74)):
        box(stone, x0,x1,0,top,z0,north-.07)
    for x in (.88,3.81,6.70):
        for z, foot in ((-2.28,.25), (3.45,.64)):
            m.box(stone, (x,foot/2,z), (.55,foot,.53))
            m.box(steel, (x,foot+.034,z), (.34,.068,.32))
            box(steel, x-.080,x+.080,foot+.05,floor-.245,z-.090,z+.090)
        m.beam(steel, (x,.51,-2.28), (x,1.20,-3.78), .099,.115)
        box(steel, x-.074,x+.074,floor-.33,floor-.193,-5.09,3.66)
    box(steel, .66,6.92,floor-.43,floor-.255,-2.38,-2.17)

    deck = [(.39,living+.015), (.39,-5.36), (7.36,-5.36), (8.47,-4.46),
            (8.47,1.08), (east-.006,1.08), (east-.006,living+.015)]
    m.prism(fir, deck, floor-.193, floor-.075)
    m.prism(cedar, deck, floor-.075, floor-.014)
    # Narrow board joints follow through the mitred corner.
    for i in range(13):
        z = -5.32+i*.184
        edge = min(8.46,7.36+(z+5.36)*1.11/.90)
        box(fir,.405,edge,floor-.014,floor-.011,z,z+.012)
    for i in range(22):
        z = -2.91+i*.183
        box(fir,east+.02,8.46,floor-.014,floor-.011,z,z+.012)

    def guardline(points):
        for a,b in zip(points, points[1:]):
            for h,w,d,mat in ((.33,.034,.030,bronze),(.56,.034,.030,bronze),
                              (.77,.034,.030,bronze),(1.00,.073,.065,walnut)):
                m.beam(mat, (a[0],floor+h,a[1]), (b[0],floor+h,b[1]),w,d)
        for x,z in points:
            m.box(steel, (x,floor+.49,z), (.050,1.035,.059))
    guardline([(.45,-3.09),(.45,-5.28),(2.75,-5.28),(5.04,-5.28),
               (7.33,-5.28),(8.39,-4.42),(8.39,-2.64),(8.39,-.80),
               (8.39,1.00),(7.23,1.00)])

    # Recessed front porch and open-riser stair between the high west bank
    # and the cantilever. The folded steel strings ground at the first tread.
    box(stone,-2.59,.48,floor-.25,floor-.08,-3.06,entry+.01)
    box(sand,-2.63,.48,floor-.08,floor,-3.10,entry)
    for x in (-1.78,-.60):
        m.box(steel,(x,.043,-5.16),(.23,.086,.34))
        m.beam(steel,(x,.082,-5.23),(x,floor-.12,-3.00),.11,.145)
    for i in range(8):
        y, z = (i+1)*floor/8, -5.20+i*.296
        box(sand,-2.005,-.375,y-.098,y,z-.1685,min(z+.1685,-3.102))
        if i in (0,3,7):
            m.box(bronze,(-1.92,y+.41,z),(.042,.88,.042))
    m.beam(bronze,(-1.92,floor/8+.84,-5.20),(-1.92,floor+.84,-3.128),.05,.053)

    # The two roof leaves have a continuous timber soffit, raised metal seams
    # running downhill to a box gutter, and a visible end grain on each bent.
    for a,b in ((eave_w,valley-.046),(valley+.046,eave_e)):
        slope_band(cedar,a,b,0,.131,eave_front,eave_back)
        slope_band(zinc,a,b,.131,.17,eave_front-.014,eave_back+.014)
        for z in (eave_front,eave_back):
            slope_band(steel,a,b,.012,.177,z-.025,z+.025)
        for i in range(14):
            z = -3.99+i*.657
            m.beam(seam,(a,height(a)+.18,z),(b,height(b)+.18,z),.036,.040)
        for z in (-3.05,-.65,1.72,4.12):
            m.beam(fir,(a,height(a)-.12,z),(b,height(b)-.12,z),.167,.251)
        for i in range(21):
            z = -4.04+i*.430
            m.beam(batten,(a,height(a)-.009,z),(b,height(b)-.009,z),.020,.018)
    box(steel,valley-.078,valley+.078,4.223,4.264,eave_front-.028,eave_back+.076)
    box(fir,valley-.107,valley+.107,3.99,4.238,eave_front+.09,eave_back-.07)
    for x in (west,.47,east):
        box(fir,x-.072,x+.072,height(x)-.276,height(x)+.006,
            bedroom-.28 if x==west else living-.27,north+.29)
    m.cyl(bronze,(valley,2.08,4.30),.062,4.10,12)
    m.beam(bronze,(valley,4.12,4.30),(valley,4.23,eave_back-.03),.11,.11)

    def ribbon(mat,a,b,z,base,top):
        m.profile(mat, [(a,base),(b,base),(b,top(b)),(a,top(a))], z-.054,z+.054)

    def post(x,z):
        box(fir,x-.075,x+.075,floor,height(x)-.15,z-.075,z+.075)

    # Bedrooms behind a timber spandrel. A high band of reeded glass climbs
    # with the roof. The lower entrance sits a full bay further back.
    head = floor+2.31
    box(batten,west,-2.53,floor,floor+1.13,bedroom-.104,bedroom+.095)
    box(tinted,west+.06,-2.59,floor+1.13,head,bedroom-.034,bedroom+.018)
    for x in (west,-3.70,-2.53):
        post(x,bedroom)
    for y in (floor+1.13,head):
        box(walnut,west,-2.53,y-.043,y+.043,bedroom-.095,bedroom+.07)
    for i in range(10):
        x=west+.15+i*.225
        box(cedar,x-.021,x+.021,floor+.025,floor+1.09,bedroom-.135,bedroom-.099)
    ribbon(tinted,west,-2.53,bedroom+.014,head+.038,lambda x: height(x)-.14)
    slope_band(fir,west,-2.53,-.154,.003,bedroom-.074,bedroom+.070)
    box(cream,-2.60,-2.48,floor,height(-2.53)-.15,bedroom,entry+.10)
    box(cedar,.37,.53,floor,height(.47)-.16,living,entry+.07)
    box(batten,-2.54,-1.89,floor,head,entry-.087,entry+.10)
    box(batten,-.83,-.46,floor,head,entry-.087,entry+.10)
    box(tinted,-.46,.46,floor+.07,head-.04,entry-.030,entry+.021)
    for x in (-1.90,-.82,-.46,.46):
        box(bronze,x-.040,x+.040,floor,head+.035,entry-.105,entry+.045)
    box(door,-1.85,-.87,floor+.035,head-.048,entry-.052,entry+.058)
    box(brass,-1.710,-1.678,floor+.77,floor+1.38,entry-.122,entry-.084)
    box(brass,-1.712,-1.675,floor+.78,floor+.82,entry-.086,entry-.05)
    box(brass,-1.712,-1.675,floor+1.33,floor+1.37,entry-.086,entry-.05)
    for a,b in ((-2.53,valley),(valley,.47)):
        ribbon(tinted,a,b,entry+.015,head,lambda x: height(x)-.13)
        slope_band(fir,a,b,-.145,.003,entry-.065,entry+.06)
    box(walnut,-2.53,.47,head-.029,head+.052,entry-.111,entry+.060)
    box(bronze,-2.43,-2.05,floor+1.27,floor+1.52,entry-.134,entry-.090)
    m.sign("48",(-2.24,floor+1.395,entry-.138),.26,.155,color="#f2d8ab")

    # A full-height opening in the sliding wall leads to the deck. Separate
    # single glass faces preserve the view past the corner to the fireplace.
    def glass_front(a,b,z,low,top):
        m.quad(clear,(a,low,z),(a,top(a),z),(b,top(b),z),(b,low,z))

    grid = [.47,2.14,3.81,5.48,east]
    for i,(a,b) in enumerate(zip(grid,grid[1:])):
        if i != 1:
            glass_front(a+.035,b-.035,living,floor+.055,lambda x: head-.04)
        glass_front(a+.035,b-.035,living,head+.04,lambda x: height(x)-.15)
    for x in grid:
        if x in (grid[0],grid[-1]):
            post(x,living)
        else:
            box(bronze,x-.027,x+.027,floor,height(x)-.12,living-.037,living+.037)
    for y in (floor+.035,head):
        box(bronze,.48,east,y-.032,y+.032,living-.055,living+.057)
    # The movable sash is parked behind the western fixed light.
    for x in (.57,2.10):
        box(bronze,x-.026,x+.026,floor+.072,head-.043,living+.085,living+.140)
    box(brass,2.04,2.066,floor+.89,floor+1.32,living+.020,living+.086)
    for a,b in ((living,-1.20),(-1.20,.57),(.57,1.48)):
        m.quad(clear,(east,floor+.07,a),(east,head-.035,a),(east,head-.035,b),(east,floor+.07,b))
        m.quad(clear,(east,head+.042,a),(east,height(east)-.18,a),
               (east,height(east)-.18,b),(east,head+.042,b))
    for z in (-1.20,.57,1.48):
        box(bronze,east-.035,east+.035,floor,height(east)-.17,z-.026,z+.026)
    for y in (floor+.042,head):
        box(bronze,east-.055,east+.055,y-.034,y+.034,living,1.49)

    # Privacy wing, rear ribbon windows and the living room's timber sun fins.
    right_top = height(east)-.09
    box(cream,east-.15,east,floor,floor+1.01,1.48,north)
    box(tinted,east-.092,east-.050,floor+1.01,head,1.48,north)
    box(batten,east-.15,east,head,right_top,1.48,north)
    for z in (1.50,2.78,north-.06):
        box(fir,east-.028,east+.038,floor+1.00,head+.043,z-.045,z+.045)
    for i in range(9):
        m.box(cedar,(east+.136,floor+1.82,1.56+i*.294),(.38,2.82,.063),-25)
    for y in (floor+.45,floor+3.17):
        box(bronze,east,east+.13,y-.045,y+.045,1.50,north-.06)
    for y0,y1,mat in ((floor,floor+1.25,cream),(floor+1.25,head-.12,tinted),
                      (head-.12,height(west)-.09,batten)):
        box(mat,west,west+.15,y0,y1,bedroom,north)
    for z in (bedroom+.10,-.16,1.94,north-.08):
        post(west,z)
    for a,b in ((west,valley),(valley,east)):
        ribbon(batten,a,b,north,head-.01,lambda x: height(x)-.095)
    rear_windows = [(-4.40,-2.78),(-2.07,-.67),(4.67,6.64)]
    last=west
    for a,b in rear_windows:
        box(cream,last,a,floor,head,north-.15,north+.045)
        box(cream,a,b,floor,floor+1.07,north-.15,north+.045)
        box(tinted,a,b,floor+1.07,head-.16,north-.051,north+.005)
        box(walnut,a,b,head-.16,head,north-.15,north+.065)
        for x in (a,(a+b)/2,b):
            box(bronze,x-.025,x+.025,floor+1.07,head-.13,north-.091,north+.051)
        box(sand,a-.065,b+.065,floor+1.015,floor+1.085,north-.10,north+.138)
        last=b
    box(cream,last,east,floor,head,north-.15,north+.045)
    box(cream,-.65,-.48,floor,head+.09,entry+.09,1.38)

    # The hearth has a recessed opening and a corbelled, two-width shaft. Its
    # horizontal sandstone courses continue over all four faces above the roof.
    rng=Random(48)
    def ashlar(a,b,z0,z1,y0,y1):
        box(mortar,a,b,y0,y1,z0,z1)
        rows=max(1,round((y1-y0)/.216))
        for j in range(rows):
            low,high=y0+j*(y1-y0)/rows+.008,y0+(j+1)*(y1-y0)/rows-.008
            for front_face,edge,outward in ((True,z0,-1),(True,z1,1),(False,a,-1),(False,b,1)):
                start,end=(a,b) if front_face else (z0,z1)
                pos=start
                while pos < end-.014:
                    span=min(rng.uniform(.36,.88),end-pos)
                    if end-pos-span < .18:
                        span=end-pos
                    mat=rng.choice(ledges)
                    relief=rng.uniform(.023,.046)
                    face0,face1=sorted((edge,edge+outward*relief))
                    if front_face:
                        box(mat,pos+.008,pos+span-.008,low,high,face0,face1)
                    else:
                        box(mat,face0,face1,low,high,pos+.008,pos+span-.008)
                    pos+=span
    box(sand,.10,2.61,floor,floor+.22,-.31,1.54)
    ashlar(.24,.70,.31,1.43,floor+.22,floor+1.21)
    ashlar(1.99,2.47,.31,1.43,floor+.22,floor+1.21)
    box(dark,.684,2.006,floor+.22,floor+1.22,1.01,1.40)
    box(dark,.675,2.012,floor+.22,floor+.255,.331,1.06)
    for i in range(3):
        m.beam(walnut,(.84+i*.13,floor+.28,.62+i*.102),
               (1.65+i*.06,floor+.34,.70+i*.112),.094,.10)
    ashlar(.24,2.47,.31,1.43,floor+1.21,3.67)
    ashlar(.46,2.17,.43,1.36,3.67,6.47)
    box(ledges[2],.389,2.238,6.47,6.575,.363,1.43)
    box(steel,.53,2.08,6.575,6.676,.49,1.29)
    for x in (.61,2.00):
        for z in (.55,1.23):
            m.box(bronze,(x,6.748,z),(.053,.169,.054))
    box(steel,.425,2.185,6.81,6.867,.39,1.39)

    # The lower carport roof is independent of the house. An openwork masonry
    # screen shades the rear of the two parking spaces.
    box(stone,-10.16,west+.02,0,.143,-3.54,2.62)
    box(fir,-10.40,-4.68,2.91,3.045,-3.81,2.95)
    box(zinc,-10.42,-4.66,3.045,3.126,-3.83,2.97)
    for x in (-10.39,-4.71):
        box(steel,x-.025,x+.025,2.945,3.16,-3.84,2.98)
    for z in (-3.81,2.95):
        box(steel,-10.41,-4.67,2.945,3.16,z-.028,z+.028)
    for z in (-3.17,-.38,2.41):
        box(fir,-10.28,-4.75,2.752,2.929,z-.084,z+.084)
        for x in (-9.91,-5.07):
            box(steel,x-.061,x+.061,.143,2.80,z-.068,z+.068)
    box(stone,-9.93,-5.03,.143,.79,2.26,2.46)
    for j in range(5):
        y=.79+j*.448
        box(sand,-9.93,-5.03,y,y+.058,2.25,2.47)
    for i in range(10):
        x=-9.93+i*.537
        box(sand,x,x+.064,.80,2.611,2.252,2.47)
        if i==9:
            break
        for j in range(4):
            y=.84+j*.448
            dx=.334 if (i+j)%2==0 else -.334
            m.beam(sand,(x+.291-dx/2,y,2.35),(x+.291+dx/2,y+.417,2.35),.061,.12)
    for x in (-8.74,-6.34):
        box(stone,x-.55,x+.55,.145,.270,1.39,1.58)
        box(opal,x-.38,x+.38,2.88,2.904,-1.80,-1.72)

    def cushion(mat,x,z,y,w,d,h,clip,angle=0):
        """An upholstered or plywood piece with clipped, softened plan corners."""
        hw,hd=w/2,d/2
        ring=[(-hw+clip,-hd),(hw-clip,-hd),(hw,-hd+clip),(hw,hd-clip),
              (hw-clip,hd),(-hw+clip,hd),(-hw,hd-clip),(-hw,-hd+clip)]
        theta=radians(angle)
        outline=[(x+u*cos(theta)+v*sin(theta),z-u*sin(theta)+v*cos(theta)) for u,v in ring]
        m.prism(mat,outline,y,y+h)

    def chair(x,z,angle,outside=False):
        a=radians(angle)
        def place(u,y,v):
            return x+u*cos(a)+v*sin(a), floor+y-.014*outside, z-u*sin(a)+v*cos(a)
        for side in (-.38,.38):
            m.beam(walnut,place(side,.016,-.40),place(side,.71,.30),.054,.064)
            m.beam(walnut,place(side,.018,.47),place(side,.48,-.30),.061,.071)
            m.beam(cedar,place(side,.585,-.30),place(side,.63,.36),.065,.048)
        cushion(linen if outside else moss,x,z,floor+.326,.71,.67,.118,.074,angle)
        m.beam(linen if outside else moss,place(0,.39,.255),place(0,.89,.448),.70,.117)

    # Furnishings are built into the model so they remain visible through both
    # glazed elevations and the open sliding bay.
    box(moss,3.03,6.37,floor+.001,floor+.018,-2.27,.85)
    for z in (-2.18,-2.09):
        box(linen,3.08,6.32,floor+.018,floor+.022,z,z+.025)
    sx,sz=4.61,.44
    for dx in (-1.06,1.06):
        for dz in (-.32,.32):
            m.beam(walnut,(sx+dx*1.04,floor+.014,sz+dz*1.10),
                   (sx+dx,floor+.29,sz+dz),.059,.063)
    cushion(walnut,sx,sz,floor+.235,2.42,.84,.111,.066)
    cushion(rust,sx,sz+.02,floor+.34,2.47,.88,.12,.064)
    for dx in (-.76,0,.76):
        cushion(rust,sx+dx,sz-.066,floor+.447,.746,.65,.137,.063)
        m.beam(rust,(sx+dx,floor+.48,sz+.29),(sx+dx,floor+.92,sz+.38),.745,.165)
    for dx in (-1.205,1.205):
        cushion(rust,sx+dx,sz,floor+.40,.135,.87,.28,.038)
    m.box(linen,(sx-.91,floor+.724,sz+.17),(.32,.33,.13),-12)
    chair(6.36,-1.52,102)
    chair(6.40,-4.41,126,True)
    # A three-legged surfboard table in front of the sofa.
    tx,tz=4.30,-1.20
    for dx,dz in ((-.63,.05),(.39,.17),(.29,-.19)):
        m.beam(walnut,(tx+dx*1.13,floor+.02,tz+dz*1.24),
               (tx+dx*.74,floor+.42,tz+dz*.75),.052,.057)
    top=[(tx+.90*cos(i*pi/10),tz+.335*sin(i*pi/10)*(1-.19*cos(i*pi/10))) for i in range(20)]
    m.prism(walnut,top,floor+.397,floor+.459)
    m.box(linen,(tx+.18,floor+.482,tz),(.275,.043,.19),17)
    m.cyl(door,(tx-.34,floor+.51,tz+.012),.117,.102,14,.082)
    # Cone lamp and a reading chair punctuate the clear east corner.
    m.cyl(brass,(6.53,floor+.040,-.04),.19,.079,18)
    m.cyl(brass,(6.53,floor+.82,-.04),.024,1.56,12)
    m.beam(brass,(6.53,floor+1.58,-.04),(6.29,floor+1.71,-.25),.037,.04)
    m.cyl(cedar,(6.29,floor+1.64,-.25),.222,.159,20,.075)
    m.cyl(opal,(6.29,floor+1.558,-.25),.210,.011,20)
    # The dining bay has its own pendant, walnut table and bent-ply chairs.
    dx,dz=5.20,2.69
    m.cyl(walnut,(dx,floor+.717,dz),.76,.081,28)
    m.cyl(bronze,(dx,floor+.355,dz),.103,.66,16,.077)
    m.cyl(bronze,(dx,floor+.052,dz),.38,.087,20,.15)
    for q in range(3):
        a=2*pi*q/3
        x,z=dx+.91*sin(a),dz+.91*cos(a)
        cushion(batten,x,z,floor+.426,.455,.45,.068,.07,360*q/3)
        for u in (-.158,.158):
            for v in (-.146,.146):
                xx=x+u*cos(a)+v*sin(a)
                zz=z-u*sin(a)+v*cos(a)
                m.beam(bronze,(xx,floor+.012,zz),(xx,floor+.44,zz),.033,.036)
        m.beam(batten,(x+.16*sin(a),floor+.46,z+.16*cos(a)),
               (x+.26*sin(a),floor+.81,z+.26*cos(a)),.416,.059)
    m.cyl(bronze,(dx,(height(dx)+3.69)/2,dz),.013,height(dx)-3.69,10)
    m.cyl(brass,(dx,3.63,dz),.334,.184,24,.083)
    m.cyl(opal,(dx,3.534,dz),.324,.012,24)
    # Original geometric print on the rear plaster wall.
    box(walnut,2.30,3.95,floor+1.02,floor+2.14,north-.221,north-.148)
    box(linen,2.36,3.89,floor+1.08,floor+2.08,north-.232,north-.222)
    for mat,x,y,rad in ((door,2.87,floor+1.68,.289),(moss,3.36,floor+1.47,.242)):
        outline=[(x+rad*cos(i*pi/12),y+rad*sin(i*pi/12)) for i in range(24)]
        m.profile(mat,outline,north-.241,north-.234)
    # A tall potted bird of paradise between the sidelight and the entry return.
    px,pz=.001,-1.65
    m.cyl(door,(px,floor+.228,pz),.181,.454,16,.267)
    m.cyl(dark,(px,floor+.457,pz),.247,.018,16)
    for i in range(9):
        a=i*2.400
        dx,dz=cos(a),sin(a)
        h=.89+.16*(i%4)
        reach=.29+.06*(i%3)
        start=(px+.09*dx,floor+.46,pz+.09*dz)
        base=(px+reach*.60*dx,floor+h,pz+reach*.60*dz)
        mid=(px+reach*dx,floor+h+.22,pz+reach*dz)
        tip=(px+(reach+.18)*dx,floor+h+.29,pz+(reach+.18)*dz)
        m.beam(foliage,start,base,.018,.018)
        l=(mid[0]-.077*dz,mid[1]-.027,mid[2]+.077*dx)
        r=(mid[0]+.077*dz,mid[1]-.042,mid[2]-.077*dx)
        for f in ((base,l,mid),(l,tip,mid),(mid,tip,r),(base,mid,r)):
            m.tri(foliage,*f)
            m.tri(foliage,*reversed(f))
