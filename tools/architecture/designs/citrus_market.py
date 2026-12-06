"""Citrus Corner, a two-storey neighbourhood greengrocer in Luma Bay."""

from math import atan2, cos, degrees, hypot, pi, sin, sqrt, tau
from random import Random


TITLE = "Рынок Citrus Corner"
CATEGORY = "Магазин"


def build(m):
    butter = m.mat("Butter stucco", "#e8b978", .88, finish="plaster")
    ivory = m.mat("Limestone cream", "#f6dfb1", .77, finish="plaster")
    tile = m.mat("Bottle-green shop tile", "#25634e", .35)
    enamel = m.mat("Market green paint", "#204e40", .56)
    mint = m.mat("Painted sage joinery", "#719584", .6)
    amber = m.mat("Marigold sign paint", "#efab46", .58)
    paper = m.mat("Warm white lettering", "#ffedc5", .66)
    cloth = m.mat("Unbleached canvas", "#f8e6bb", .93)
    stripe = m.mat("Tangerine canvas", "#d85e28", .92)
    cedar = m.mat("Produce box cedar", "#af7950", .84, finish="wood")
    pine = m.mat("Fresh-cut pine edges", "#dcaa70", .81, finish="wood")
    stone = m.mat("Apricot terrazzo", "#bb9b83", .72, finish="concrete")
    iron = m.mat("Dark ironwork", "#353f3a", .49, .43)
    zinc = m.mat("Galvanised sheet", "#929a89", .52, .48)
    brass = m.mat("Bronze hardware", "#aa8150", .36, .55)
    roof = m.mat("Mineral roof felt", "#827f70", .92, finish="concrete")
    blue = m.mat("Sea blue upper sash", "#688f97", .22, .22)
    dark = m.mat("Deep interior shades", "#374f4b", .68)
    clear = m.mat("Plate glass", "#a4cdbe", .18, alpha=.19)
    glow = m.mat("Opal pendants", "#ffe0a2", .31, emission=.48)
    brick = m.mat("Kiln red earthenware", "#b66546", .83)
    fruit = [m.mat(name, colour, .63) for name, colour in (
        ("Valencia orange", "#ee7a1d"), ("Sun-kissed orange", "#ff9b27"),
        ("Lisbon lemon", "#ebbc35"), ("Ripe lemon", "#f4d653"),
        ("Lime peel", "#7d9d3e"), ("Bright lime", "#9ba947"),
        ("Market tomato", "#c84c31"), ("Vine tomato", "#e8653b"))]

    # Facade coordinates run along each street or alley. Positive depth faces outside.
    class Face:
        def __init__(self, a, b):
            self.x, self.z = a
            dx, dz = b[0] - a[0], b[1] - a[1]
            self.length = hypot(dx, dz)
            self.tx, self.tz = dx / self.length, dz / self.length
            self.yaw = -degrees(atan2(dz, dx))

        def p(self, s, y, d=0):
            return self.x + s*self.tx + d*self.tz, y, self.z + s*self.tz - d*self.tx

        def box(self, mat, s, y, d, w, h, depth):
            m.box(mat, self.p(s, y, d), (w, h, depth), self.yaw)

        def wall(self, mat, start, end, bottom, top, depth=.34, front=0):
            self.box(mat, (start+end)/2, (bottom+top)/2, front-depth/2,
                     end-start, top-bottom, depth)

        def rod(self, mat, a, b, width, depth=None):
            m.beam(mat, self.p(*a), self.p(*b), width, depth)

        def sign(self, words, s, y, d, w, h, color):
            m.sign(words, self.p(s, y, d), w, h, yaw=self.yaw, color=color)

        def pane(self, mat, a, b, bottom, top, d):
            m.quad(mat, self.p(a, bottom, d), self.p(a, top, d),
                   self.p(b, top, d), self.p(b, bottom, d))

    def footprint(outset=0):
        bevel = (sqrt(2)-1) * outset
        return [(-7.65-outset, -5.40-outset), (3.80+bevel, -5.40-outset),
                (7.65+outset, -1.55-bevel), (7.65+outset, 5.40+outset),
                (-7.65-outset, 5.40+outset)]

    outline = footprint()
    faces = [Face(a, outline[(i+1) % len(outline)]) for i, a in enumerate(outline)]
    front, corner, side, rear, west = faces

    def perimeter(mat, inner, outer, y0, y1):
        inside, outside = footprint(inner), footprint(outer)
        for i in range(len(inside)):
            m.prism(mat, [inside[i-1], inside[i], outside[i], outside[i-1]], y0, y1)

    m.prism(stone, footprint(.27), 0, .13)
    m.prism(stone, footprint(-.02), .13, .18)
    m.prism(ivory, footprint(.08), 3.99, 4.20)
    m.prism(amber, footprint(.12), 4.16, 4.22)
    m.prism(ivory, footprint(.20), 4.22, 4.32)

    # Sashes are set inside true masonry openings. Pulled cafe curtains sit inside the jamb.
    def upstairs(face, windows):
        start = 0
        for index, (s, width, bottom) in enumerate(windows):
            a, b, head = s-width/2, s+width/2, 7.18
            face.wall(butter, start, a, 4.32, 7.76)
            face.wall(butter, a, b, 4.32, bottom)
            face.wall(butter, a, b, head, 7.76)
            face.wall(dark, a+.015, b-.015, bottom+.012, head-.012, .065, -.26)
            face.pane(blue, a+.07, b-.07, bottom+.06, head-.06, -.22)
            if index % 3 != 1:
                edge = a+.10 if index % 2 == 0 else b-.10
                direction = 1 if index % 2 == 0 else -1
                hem = bottom+.30
                points = [face.p(edge, hem, -.207), face.p(edge, head-.10, -.207),
                          face.p(edge+direction*width*.33, head-.10, -.207),
                          face.p(edge+direction*width*.15, hem, -.207)]
                m.quad(ivory, *(points if direction == 1 else reversed(points)))
            for jamb in (a+.055, b-.055):
                face.box(mint, jamb, (bottom+head)/2, -.15, .10, head-bottom, .13)
            for y in (bottom+.055, head-.055, head-.58):
                face.box(mint, s, y, -.12, width, .095, .14)
            if width > 1.25:
                face.box(ivory, s, (bottom+head)/2, -.089, .075, head-bottom-.10, .12)
            for k in (-.25, .25) if width > 1.70 else (0,):
                face.box(ivory, s+k*width, head-.30, -.084, .045, .48, .07)
            face.box(ivory, s, bottom-.07, .045, width+.24, .14, .35)
            face.box(ivory, s, head+.075, .03, width+.18, .15, .25)
            start = b
        face.wall(butter, start, face.length, 4.32, 7.76)

    upstairs(front, [(1.07, 1.12, 5.10), (3.74, 2.12, 5.03),
                     (7.12, 2.12, 5.03), (10.13, 1.46, 5.10)])
    cs = corner.length/2
    upstairs(corner, [(cs, 2.69, 4.65)])
    upstairs(side, [(1.44, 1.64, 5.05), (4.80, 2.08, 5.05)])
    upstairs(rear, [(2.70, 1.48, 5.28), (7.40, 1.72, 5.28), (12.52, 1.28, 5.28)])
    upstairs(west, [(2.61, 1.40, 5.30), (7.87, 1.70, 5.12)])

    # A shallow French balcony on the clipped corner and projecting timber flower boxes.
    corner.box(stone, cs, 4.59, .17, 3.04, .16, .86)
    for y in (4.75, 5.37, 5.45):
        corner.box(iron, cs, y, .55, 2.93, .047 if y < 5.4 else .075, .065)
    for k in range(13):
        s = cs-1.42+k*2.84/12
        corner.box(iron, s, 5.05, .55, .033, .73, .034)
    for s in (cs-1.43, cs+1.43):
        corner.box(iron, s, 5.44, .24, .064, .068, .67)
        corner.rod(iron, (s, 4.46, .40), (s, 4.20, .04), .07)

    for s in (3.74, 7.12):
        front.box(mint, s, 4.99, .27, 1.58, .26, .32)
        front.box(enamel, s, 5.11, .27, 1.66, .065, .38)
        for i in range(7):
            stem = s-.62+.20*i
            for dx, dz, lift in ((-.11, .06, .13), (.10, -.02, .21)):
                a = front.p(stem, 5.13, .27)
                b = front.p(stem+dx, 5.13+lift, .27+dz)
                c = front.p(stem+dx*.53+.054, 5.13+lift*.62, .31+dz*.4)
                e = front.p(stem+dx*.53-.054, 5.13+lift*.62, .31+dz*.4)
                m.tri(tile, a, c, b)
                m.tri(mint, a, b, e)

    # The roof is lower than its coping. A shaped corner parapet carries a painted orange seal.
    m.prism(ivory, footprint(.14), 7.75, 7.89)
    m.prism(roof, footprint(.025), 7.88, 8.00)
    perimeter(butter, -.19, .02, 7.99, 8.29)
    perimeter(ivory, -.245, .12, 8.29, 8.40)

    def crest_section(stations, lower, mat, outer, inner):
        for (s0, y0), (s1, y1) in zip(stations, stations[1:]):
            b0, b1 = lower(y0), lower(y1)
            a, b, c, d = (corner.p(s0, b0, outer), corner.p(s0, y0, outer),
                          corner.p(s1, y1, outer), corner.p(s1, b1, outer))
            e, f, g, h = (corner.p(s0, b0, inner), corner.p(s0, y0, inner),
                          corner.p(s1, y1, inner), corner.p(s1, b1, inner))
            for quad in ((a,b,c,d), (h,g,f,e), (b,f,g,c), (d,h,e,a)):
                m.quad(mat, *quad)
            if s0 == stations[0][0]:
                m.quad(mat, e, f, b, a)
            if s1 == stations[-1][0]:
                m.quad(mat, d, c, g, h)

    crown = [(cs+x, y) for x,y in ((-2.37,8.48), (-1.79,8.48), (-1.40,8.71),
             (-1.09,8.71), (-.76,9.12), (-.48,9.28), (.48,9.28), (.76,9.12),
             (1.09,8.71), (1.40,8.71), (1.79,8.48), (2.37,8.48))]
    crest_section(crown, lambda y: 8.31, butter, .045, -.24)
    crest_section([(s, y+.10) for s,y in crown], lambda y: y-.115, ivory, .105, -.28)

    def paint_shape(face, mat, coords, d):
        area = sum(a[0]*b[1]-a[1]*b[0] for a,b in zip(coords, coords[1:]+coords[:1]))
        ring = coords if area < 0 else list(reversed(coords))
        for i in range(1, len(ring)-1):
            m.tri(mat, face.p(*ring[0], d), face.p(*ring[i], d), face.p(*ring[i+1], d))

    def orange_seal(face, s, y, r, d):
        pts = [(s+r*cos(tau*i/28), y+r*sin(tau*i/28)) for i in range(28)]
        paint_shape(face, paper, pts, d)
        for i in range(8):
            aa, bb = tau*i/8+.047, tau*(i+1)/8-.047
            wedge = [(s+.09*r*cos((aa+bb)/2), y+.09*r*sin((aa+bb)/2))]
            wedge += [(s+.88*r*cos(a), y+.88*r*sin(a)) for a in (aa,(aa+bb)/2,bb)]
            paint_shape(face, stripe if i in (0,3,5) else fruit[1], wedge, d+.007)
        for sign, w, h in ((1, .83, .60),(-1, .66, .41)):
            leaf = [(s,y+r*.84), (s+sign*r*w*.28,y+r*(1+h*.84)),
                    (s+sign*r*w,y+r*(1+h)), (s+sign*r*w*.70,y+r*(.96+h*.18))]
            paint_shape(face, enamel, leaf, d+.011)

    orange_seal(corner, cs, 8.67, .38, .061)

    # Copper-ribbed stair skylight and a capped chimney, visible above the rear parapet.
    sx, sz = -3.60, 1.65
    m.box(zinc, (sx, 8.095, sz), (2.38, .21, 3.08))
    m.profile(blue, [(sx-1.06,8.19), (sx+1.06,8.19), (sx,8.88)], sz-1.43, sz+1.43)
    for z in (sz-1.42, sz-.48, sz+.48, sz+1.42):
        for sign in (-1,1):
            m.beam(zinc, (sx+sign*1.07,8.205,z), (sx,8.90,z), .072, .070)
    m.box(zinc, (sx,8.89,sz), (.10,.075,2.95))
    m.box(butter, (4.22,8.50,3.19), (1.30,1.04,.84))
    m.box(ivory, (4.22,9.025,3.19), (1.43,.12,.96))
    for x in (3.86,4.55):
        m.cyl(brick,(x,9.23,3.19),.20,.31,12,top_radius=.17)
        m.cyl(brick,(x,9.405,3.19),.225,.07,12)
        m.cyl(dark,(x,9.443,3.19),.15,.011,12)

    # Residential entry and shop piers. The salesroom remains open for its full depth.
    def pier(face, a, b):
        face.wall(ivory, a, b, .16, 4.01, .46)
        face.wall(tile, a-.012, b+.012, .15, 1.13, .48, .026)
        face.wall(amber, a-.026, b+.026, 1.13, 1.20, .50, .041)

    for a,b in ((0,.22),(1.72,2.12),(6.74,6.94),(11.17,front.length)):
        pier(front,a,b)
    pier(corner,0,.24)
    pier(corner,corner.length-.24,corner.length)
    pier(side,0,.23)
    front.wall(butter,.22,1.72,2.80,4.0,.48)
    front.wall(enamel,.24,1.70,.18,2.79,.11,-.42)
    front.wall(mint,.39,1.53,.24,2.35,.055,-.353)
    for s in (.61,1.30):
        front.box(enamel,s,1.65,-.319,.39,.94,.045)
        front.box(blue,s,1.67,-.288,.29,.80,.028)
        front.box(enamel,s,.69,-.320,.39,.51,.044)
    front.box(brass,.48,1.13,-.246,.065,.30,.085)
    front.box(blue,.98,2.58,-.35,1.26,.28,.033)
    front.box(stone,.98,.18,-.16,1.51,.10,.67)
    front.sign("28",.98,2.58,-.315,.32,.18,"#ffe7b5")

    # One paired door stands open between fixed sidelights behind the bevel.
    for s in (.30,1.38,corner.length-1.38,corner.length-.30):
        corner.box(enamel,s,1.73,-.60,.12,3.11,.17)
    corner.wall(enamel,.24,corner.length-.28,2.57,2.69,.16,-.51)
    for a,b in ((.35,1.31),(corner.length-1.31,corner.length-.35)):
        corner.pane(clear,a,b,.44,2.57,-.61)
        corner.wall(tile,a,b,.18,.44,.17,-.53)
    corner.pane(clear,.34,corner.length-.39,2.70,3.13,-.60)
    for s in (1.36,2.70,4.01):
        corner.box(mint,s,2.92,-.59,.055,.44,.09)
    for a,b,opens in (((1.44,.0,-.60),(cs,.0,-.60),False),
                      ((corner.length-1.44-.52,.0,-1.74),(corner.length-1.44,.0,-.60),True)):
        ax,_,az=corner.p(*a)
        bx,_,bz=corner.p(*b)
        leaf=Face((ax,az),(bx,bz))
        for s in (.055,leaf.length-.055):
            leaf.box(enamel,s,1.36,0,.11,2.37,.11)
        leaf.wall(mint,.10,leaf.length-.10,.20,.72,.10,.05)
        leaf.wall(enamel,.09,leaf.length-.09,2.35,2.52,.11,.056)
        leaf.pane(clear,.10,leaf.length-.10,.72,2.35,0)
        leaf.box(brass,.15 if opens else leaf.length-.15,1.21,.087,.055,.34,.08)
    corner.box(stone,cs,.175,-.21,corner.length-.45,.11,1.17)

    # The return has a juice counter, a separate delivery door, and wall-mounted service meters.
    for a,b in ((2.67,3.47),(5.05,side.length)):
        side.wall(butter,a,b,.16,4.01,.36)
        side.wall(tile,a,b,.15,.65,.38,.023)
    pier(side,2.50,2.69)
    side.wall(butter,3.47,5.05,2.67,4.01,.37)
    side.wall(iron,3.48,5.04,.18,2.67,.09,-.29)
    side.wall(mint,3.58,4.94,.20,2.55,.09,-.23)
    for k in range(8):
        side.box(enamel,3.65+k*.17,1.35,-.218,.026,2.12,.04)
    side.box(brass,4.78,1.16,-.160,.06,.27,.12)
    side.box(stone,4.26,.17,-.01,1.61,.12,.67)
    side.box(zinc,4.26,2.71,.19,1.82,.095,.85)
    side.sign("DELIVERIES",4.26,3.01,.015,1.38,.21,"#315745")
    for s in (5.66,6.18):
        side.box(zinc,s,1.48,.08,.32,.47,.16)
        side.box(iron,s,1.55,.17,.19,.15,.035)
        side.rod(zinc,(s,.26,.09),(s,1.29,.09),.052)
    side.rod(zinc,(6.61,.37,.09),(6.61,7.77,.09),.095)
    side.rod(zinc,(6.61,.37,.09),(6.61,.19,.24),.095)
    for y in (1.18,3.31,5.67,7.40):
        side.box(iron,6.61,y,.086,.16,.052,.15)
    side.wall(tile,.23,2.50,.17,1.0,.23)
    side.box(pine,1.37,1.03,.095,2.48,.13,.61)
    side.pane(clear,.28,2.46,1.11,2.58,-.14)
    for s in (.29,1.37,2.45):
        side.box(mint,s,1.87,-.135,.07,1.55,.11)
    side.wall(enamel,.23,2.50,2.58,3.28,.19)
    side.sign("JUICE BAR",1.37,2.88,.015,1.87,.29,"#ffe5ae")
    # Glass bottles and the lever press sit on a worktop behind the serving hatch.
    side.wall(ivory,.20,2.57,.18,3.25,.17,-1.64)
    side.box(mint,1.37,.64,-.97,2.29,.94,.71)
    side.box(zinc,1.37,1.14,-.96,2.37,.09,.79)
    for s,colour in ((1.38,fruit[0]),(1.63,fruit[2]),(1.88,fruit[4]),(2.13,fruit[1])):
        x,_,z=side.p(s,0,-.85)
        m.cyl(colour,(x,1.32,z),.075,.27,10)
        m.cyl(colour,(x,1.48,z),.075,.058,10,top_radius=.035)
        m.cyl(paper,(x,1.53,z),.034,.058,10)
    side.box(enamel,.69,1.235,-.88,.46,.10,.39)
    side.rod(zinc,(.69,1.28,-1.01),(.69,1.93,-1.01),.070)
    side.rod(iron,(.69,1.94,-1.01),(.69,2.07,-.63),.047)
    side.rod(zinc,(.69,1.82,-.78),(.69,1.94,-1.01),.053)
    x,_,z=side.p(.69,0,-.78)
    m.cyl(zinc,(x,1.77,z),.13,.098,12,top_radius=.075)
    m.cyl(brass,(x,1.55,z),.075,.10,12,top_radius=.16)

    def alley(face, slits):
        start = 0
        for s,w in slits:
            a,b = s-w/2,s+w/2
            face.wall(butter,start,a,.17,4.01)
            face.wall(butter,a,b,.17,1.87)
            face.wall(butter,a,b,2.91,4.01)
            face.wall(dark,a,b,1.87,2.91,.08,-.17)
            for j in range(5):
                face.box(mint,s,1.99+j*.18,-.045,w-.07,.095,.14)
            face.box(ivory,s,1.84,.014,w+.10,.10,.27)
            start=b
        face.wall(butter,start,face.length,.17,4.01)
        face.wall(tile,0,face.length,.16,.60,.37,.02)

    alley(rear,[(3.7,1.39),(12.08,1.76)])
    alley(west,[(3.12,1.58)])

    # Green fascia and individually sewn, scalloped tangerine-and-cream awnings.
    for f in (front,corner,side):
        end = f.length if f is not side else 2.70
        f.wall(enamel,0,end,3.22,4.02,.37,.055)
        for y in (3.27,3.97):
            f.box(amber,end/2,y,.075,end,.041,.045)

    def awning(face,a,b,count,projection):
        ribs = [(.07,3.22),(.40,3.17),(.83,3.00),(projection,2.70)]
        step=(b-a)/count
        for k in range(count):
            mat = stripe if k%2 == 0 else cloth
            s0,s1=a+step*k,a+step*(k+1)
            for (d0,y0),(d1,y1) in zip(ribs,ribs[1:]):
                points=[face.p(s0,y0,d0),face.p(s1,y0,d0),face.p(s1,y1,d1),face.p(s0,y1,d1)]
                m.quad(mat,*points)
                m.quad(mat,*[(x,y-.024,z) for x,y,z in reversed(points)])
            for j in range(4):
                u,v=j/4,(j+1)/4
                edge0,edge1=s0+u*step,s0+v*step
                y0,y1=2.57-.10*sin(pi*u),2.57-.10*sin(pi*v)
                m.quad(mat,face.p(edge0,2.70,projection),face.p(edge1,2.70,projection),
                       face.p(edge1,y1,projection),face.p(edge0,y0,projection))
            if k in (0,count-1):
                s=s0 if k==0 else s1
                pts=[face.p(s,2.71,.09),face.p(s,3.215,.09),
                     face.p(s,3.00,.83),face.p(s,2.70,projection)]
                m.quad(mat,*(reversed(pts) if k == 0 else pts))
        face.rod(enamel,(a-.025,2.68,projection-.045),(b+.025,2.68,projection-.045),.055)
        for s in (a+.055,b-.055):
            face.rod(iron,(s,2.22,.04),(s,2.68,projection-.04),.048)
            face.rod(iron,(s,2.88,.055),(s,2.52,.75),.035)

    awning(front,2.02,6.73,9,1.43)
    awning(front,6.97,11.32,9,1.43)
    awning(corner,.24,corner.length-.24,9,1.29)
    awning(side,.15,2.57,5,1.13)
    corner.sign("FARM MARKET",cs,3.63,.068,3.83,.41,"#ffedc5")
    side.sign("FRESH PRESSED",1.36,3.62,.068,2.36,.28,"#ffedc5")
    orange_seal(front,.98,3.61,.23,.068)

    # A single-stroke signwriter's alphabet gives the fascia its sloped, painted capitals.
    strokes = {
        'C':[[(.78,.86),(.59,.98),(.25,.97),(.09,.77),(.09,.24),(.22,.06),(.56,.04),(.78,.19)]],
        'I':[[(.13,.97),(.63,.97)],[(.38,.97),(.38,.05)],[(.12,.05),(.64,.05)]],
        'T':[[(.02,.96),(.83,.96)],[(.43,.96),(.43,.05)]],
        'R':[[(.10,.05),(.10,.96),(.51,.96),(.70,.85),(.70,.65),(.55,.53),(.12,.52)],[(.44,.52),(.78,.04)]],
        'U':[[(.08,.96),(.08,.27),(.21,.08),(.44,.035),(.64,.11),(.75,.27),(.75,.97)]],
        'S':[[(.72,.86),(.54,.98),(.26,.96),(.10,.80),(.13,.64),(.59,.44),(.73,.30),(.68,.13),(.51,.035),(.22,.06),(.06,.18)]],
        'O':[[(.24,.96),(.56,.96),(.73,.79),(.73,.23),(.56,.05),(.26,.05),(.09,.22),(.09,.78),(.24,.96)]],
        'N':[[(.10,.05),(.10,.95),(.73,.07),(.73,.97)]],
        'E':[[(.74,.96),(.10,.96),(.10,.06),(.76,.06)],[(.11,.52),(.61,.52)]]}
    name="CITRUS CORNER"
    letter_width, letter_height=.645,.45
    advance=[.66 if ch == ' ' else 1.0 for ch in name]
    sign_start=(2.12+front.length)/2 + sum(advance)*letter_width/2
    def paint_stroke(line, s, dx, dy, mat, plane):
        points=[((x+.10*y)*letter_width, y*letter_height) for x,y in line]
        normals=[]
        for (x0,y0),(x1,y1) in zip(points,points[1:]):
            length=hypot(x1-x0,y1-y0)
            normals.append(((y0-y1)/length,(x1-x0)/length))
        rails=[]
        for j,(x,y) in enumerate(points):
            previous=normals[j-1] if j or points[0] == points[-1] else normals[0]
            following=normals[j%len(normals)] if j < len(normals) or points[0] == points[-1] else normals[-1]
            nx,ny=previous[0]+following[0],previous[1]+following[1]
            k=.026 / max(.36, nx*following[0]+ny*following[1])
            rails.append([front.p(s-x+dx+sign*nx*k,3.395+y+dy-sign*ny*k,plane) for sign in (-1,1)])
        for (a,b),(c,d) in zip(rails,rails[1:]):
            m.quad(mat,b,d,c,a)
    s=sign_start
    for ch, width in zip(name,advance):
        for line in strokes.get(ch,[]):
            paint_stroke(line,s,-.021,-.021,amber,.069)
            paint_stroke(line,s,0,0,paper,.077)
        s-=width*letter_width

    # A split-level produce trestle. The upper faces of the tills rise towards the shop.
    rng=Random(94827)
    def produce(face, s, y, d, style):
        mat=fruit[style + rng.randrange(2)]
        radius=(.084 if style == 0 else .077) * rng.uniform(.87,1.08)
        rx=radius*(1.34 if style == 2 else 1.0)
        ry=radius*(.86 if style == 6 else 1.0)
        rz=radius
        angle=rng.random()*tau
        rings=[]
        for yy,r in ((-.58,.77),(.30,.97),(.78,.62)):
            rings.append([face.p(s+rx*r*cos(angle+j*tau/6),y+yy*ry,
                                 d+rz*r*sin(angle+j*tau/6)) for j in range(6)])
        crown=face.p(s,y+ry,d)
        for j in range(6):
            k=(j+1)%6
            for low,high in zip(rings,rings[1:]):
                m.quad(mat,low[j],low[k],high[k],high[j])
            m.tri(mat,rings[-1][j],rings[-1][k],crown)

    def produce_box(s,d,base,style,label=None):
        w,depth=1.48,.60
        front.box(cedar,s,base+.051,d,w,.10,depth)
        for k in (-1,1):
            ds=d+k*(depth/2-.022)
            for y in (.11,.215):
                front.box(pine if y > .2 else cedar,s,base+y,ds,w,.078,.045)
            for side_sign in (-1,1):
                front.box(pine,s+side_sign*(w/2-.05),base+.14,ds,.076,.28,.066)
            front.box(cedar,s+k*(w/2-.022),base+.165,d,.045,.20,depth-.072)
        front.box(fruit[style],s,base+.175,d,w-.10,.12,depth-.10)
        for row in range(3):
            for col in range(8):
                sx=s+(col-3.5)*.167+(row%2-.5)*.041+rng.uniform(-.015,.015)
                ds=d+(row-1)*.164+rng.uniform(-.014,.014)
                produce(front,sx,base+.241+.010*(1-abs(row-1)),ds,style)
        if label:
            front.box(paper,s,base+.175,d+.326,.71,.18,.022)
            front.sign(label,s,base+.178,d+.341,.62,.105,"#335443")

    for start,styles,labels in ((2.60,(0,2),("ORANGES","LEMONS")),
                                (7.50,(4,6),("LIMES","TOMATOES"))):
        center=start+1.32
        for d,y in ((.22,.46),(-.49,.89)):
            front.box(enamel,center,y,d,3.28,.14,.72)
            for s in (center-1.50, center+1.50):
                front.box(enamel,s,(y+.15)/2,d,.10,y-.12,.33)
            for i,style in enumerate(styles):
                produce_box(center+(i-.5)*1.57,d,y+.07,style,labels[i] if d > 0 else None)

    # The shop can be seen through both open bays. Its backbar, till, shelves and lights
    # form distinct layers behind the crate tops and the swung corner door.
    front.wall(ivory,1.68,11.43,.18,3.99,.23,-4.24)
    front.wall(mint,1.68,2.02,.18,3.99,4.27,-.04)
    front.box(enamel,6.71,.64,-3.04,7.73,.92,.79)
    front.box(pine,6.71,1.14,-3.04,7.94,.12,.94)
    for s in (3.77,5.72,7.67,9.62):
        front.box(mint,s,.65,-2.62,1.71,.64,.06)
    for s in (2.65,7.00,10.82):
        front.box(cedar,s,2.02,-4.02,.085,2.35,.19)
    for j in range(3):
        y=1.46+j*.54
        front.box(pine,6.73,y,-3.97,8.29,.086,.48)
        for g in range(4):
            for k in range(3):
                s=3.10+g*1.97+k*.24
                x,_,z=front.p(s,y+.20,-3.89)
                jar=fruit[2*((g+j)%4)] if k != 2 else tile
                m.cyl(jar,(x,y+.19,z),.088,.28,8)
                m.cyl(brass,(x,y+.342,z),.092,.032,8)
    front.box(iron,9.44,1.25,-2.84,.56,.14,.38)
    front.box(mint,9.45,1.41,-2.96,.43,.22,.21)
    for s in (3.53,6.64,9.85):
        x,_,z=front.p(s,0,-1.59)
        m.cyl(iron,(x,3.64,z),.022,.70,8)
        m.cyl(enamel,(x,3.23,z),.24,.15,14,top_radius=.073)
        m.cyl(glow,(x,3.13,z),.19,.065,14)

