"""Araluz export row, Puerto Luma. Metres, +Y up, the open quay faces -Z."""
from math import cos, sin, pi
from random import Random


TITLE = "Контейнерный штабель Аралуз"
CATEGORY = "Промзона"

# The short boxes leave 76 mm between their blind ends. Castings, not the
# thin roof panels, transfer load across the 10 mm inter-tier twistlocks.
LONG, SHORT, WIDTH, HEIGHT = 12.192, 6.058, 2.438, 2.591
PITCH = HEIGHT + .010
ROW = 1.321
HALF = (LONG - SHORT) / 2

# centre x, centre z, tier, length, door end, paint, shipping line, yard stencil
BOXES = (
    (-HALF, -ROW, 0, SHORT, -1, "lagoon", "ARALUZ", "276052"),
    ( HALF, -ROW, 0, SHORT,  1, "ochre",  "BRUMA",  "170583"),
    ( HALF, -ROW, 1, SHORT,  1, "coral",  "PUNTA",  "445138"),
    (0, ROW, 0, LONG,  1, "ink",    "PUNTA",  "302875"),
    (0, ROW, 1, LONG, -1, "mist",   "ARALUZ", "683259"),
    (0, ROW, 2, LONG,  1, "lagoon", "ARALUZ", "901364"),
)


def _paint(m):
    # The architecture importer binds the same rolled-metal scans as the
    # harbour warehouses to the folded siding and enamel steel groups.
    return {key: m.mat(label, colour, rough, metallic) for key, label, colour, rough, metallic in (
        ("lagoon", "Araluz turquoise corrugated siding", "#198183", .52, .23),
        ("ochre", "Bruma sunflower folded siding", "#de9632", .55, .20),
        ("coral", "Punta coral oxide red siding", "#bd4837", .60, .18),
        ("ink", "Punta ink weathered blue steel", "#2c5065", .57, .25),
        ("mist", "Araluz sea salt folded siding", "#b9ccc6", .67, .18),
        ("cast", "Worn cast iron corners", "#647171", .54, .52),
        ("seam", "Compression gasket and lifting pockets", "#202d30", .81, .02),
        ("bar", "Galvanised lock rods", "#b7bfbb", .38, .68),
        ("latch", "Polished latch hardware", "#d0ceb7", .31, .75),
        ("rust", "Dried oxide around contact metal", "#985338", .88, .11),
        ("paper", "Cream stencil and cargo docket", "#f0eaca", .71, .02),
        ("safety", "High visibility safety tape", "#fabe3b", .57, .10),
    )}


def _face(m, mat, points, normal):
    """Orient an extruded strip in any of the six exterior frames."""
    a, b, c = points[:3]
    x, y, z = (i - j for i, j in zip(b, a))
    u, v, w = (i - j for i, j in zip(c, a))
    if (y*w - z*v)*normal[0] + (z*u - x*w)*normal[1] + (x*v - y*u)*normal[2] < 0:
        points = points[::-1]
    m._face(mat, points)


def _folds(low, high, n, depth):
    pitch = (high - low) / n
    yield low, 0
    for i in range(n):
        for step, h in ((.17, 0), (.32, -depth), (.68, -depth), (.83, 0)):
            yield low + (i + step) * pitch, h
    yield high, 0


def _sides(m, p, paint, cx, cy, cz, length, line, outside, rng):
    """Continuous press-brake panels and placards mounted on the crests."""
    xl, xr = cx - length/2 + .157, cx + length/2 - .157
    low, high = cy + .135, cy + HEIGHT - .117
    for sign in (-1, 1):
        normal = (0, 0, sign)
        show = sign == outside or cy > PITCH
        def at(x, y, relief=0):
            return x, y, cz + sign*(WIDTH/2 - .026 + relief)

        # The narrow shadow slot between rows is panelled too.
        count = (40 if length == LONG else 20) if show else (20 if length == LONG else 10)
        run = list(_folds(xl, xr, count, .047))
        for (x0, d0), (x1, d1) in zip(run, run[1:]):
            _face(m, paint, [at(x0, low, d0), at(x0, high, d0),
                             at(x1, high, d1), at(x1, low, d1)], normal)
        for bottom, top in ((.026, .175), (HEIGHT - .149, HEIGHT - .021)):
            m.box(paint, (cx, cy + (bottom+top)/2, cz + sign*(WIDTH/2 - .069)),
                  (length-.336, top-bottom, .124))
        if not show:
            continue

        # Raised carrier placard riveted to the crests. Beside it are two
        # swept blades of the bay pilotage flag and a recessed grille.
        width = 3.14 if length == SHORT else 4.82
        middle = cx + sign*(.44 if length == SHORT else 1.36)
        mid_y = cy + 1.53
        trim = p["lagoon"] if paint == p["mist"] else paint
        m.box(trim, at(middle, mid_y, .009), (width, .851, .026))
        m.sign(line, at(middle - sign*.265, mid_y, .029), width-.78, .62,
               0 if sign < 0 else 180, "#173d4c" if paint == p["ochre"] else "#fff2cc")
        for i in range(2):
            x0 = middle + sign*(width/2-.55+i*.19)
            _face(m, p["paper"] if i else (p["coral"] if paint != p["coral"] else p["safety"]),
                  [at(x0, mid_y-.29, .029), at(x0+sign*.15, mid_y-.29, .029),
                   at(x0+sign*.035, mid_y+.29, .029), at(x0-sign*.115, mid_y+.29, .029)], normal)
        for edge in (-1, 1):
            x = cx + edge*(length*.5 - .455)
            m.box(p["cast"], at(x, cy+2.218, .008), (.288, .152, .031))
            for i in range(3):
                m.box(p["seam"], at(x, cy+2.181+i*.037, .025), (.232, .014, .009))
            m.box(p["safety"], (x, cy+.104, cz+sign*(WIDTH*.5-.004)), (.26, .046, .006))
            # Chipped lower flange. Sparse oxide trails start at sling impacts.
            for i in range(4):
                x0 = x - edge*(i*.23+rng.uniform(-.06,.06))
                wide, y = rng.uniform(.025,.137), cy+rng.uniform(.064,.142)
                _face(m, p["rust"] if i else p["cast"],
                      [at(x0, y, .022), at(x0+wide, y+.005, .022),
                       at(x0+wide*.7, y+.017, .022), at(x0+.005, y+.013, .022)], normal)
        # Fork pockets only occur on the short boxes.
        if length == SHORT:
            for x in (cx-1.026, cx+1.026):
                m.box(p["cast"], at(x, cy+.105, .02), (.363, .134, .012))
                m.box(p["seam"], at(x, cy+.108, .027), (.313, .096, .007))


def _roof(m, p, paint, cx, cy, cz, length, visible):
    w = WIDTH/2-.068
    left, right = cx-length/2+.080, cx+length/2-.080
    high = cy + HEIGHT - .026
    if not visible:
        m.box(paint, (cx, high-.022, cz), (length-.169, .035, WIDTH-.13))
        return
    run = list(_folds(left, right, 30 if length == LONG else 15, .034))
    for (x0, d0), (x1, d1) in zip(run, run[1:]):
        m.quad(paint, (x0, high+d0, cz+w), (x1, high+d1, cz+w),
               (x1, high+d1, cz-w), (x0, high+d0, cz-w))
    # Chalk-white tie marks on the two upper longitudinal members.
    for sign in (-1, 1):
        for edge in (-1, 1):
            m.box(p["paper"], (cx+edge*(length/2-.51), cy+HEIGHT-.019, cz+sign*(WIDTH/2-.07)),
                  (.36, .005, .086))


def _socket(m, p, x, y, z, nx, nz, top):
    """Chamfered corner casting with an inward sleeve, a dark back and
    a machined lip. Inner ends only need their visible side and top faces."""
    side, end, depth = .162, .178, .118
    def face(at, normal, width, height, aperture):
        if not aperture:
            _face(m, p["cast"], [at(u, v, 0) for u, v in
                  [(-width, -height), (width, -height), (width, height), (-width, height)]], normal)
            return
        bevel = .011
        outer = [(width-bevel, height), (-width+bevel, height), (-width, height-bevel),
                 (-width,-height+bevel),(-width+bevel,-height),(width-bevel,-height),
                 (width,-height+bevel),(width,height-bevel)]
        loop = [(u*.56, v*.48) for u,v in outer]
        x0 = at(0,0,0)
        a = tuple(s-t for s,t in zip(at(1,0,0), x0))
        b = tuple(s-t for s,t in zip(at(0,1,0), x0))
        for j in range(8):
            _face(m, p["cast"], [at(*outer[j-1],0),at(*outer[j],0),
                  at(*loop[j],0),at(*loop[j-1],0)], normal)
            u,v = loop[j]
            _face(m, p["cast"], [at(*loop[j-1],0),at(*loop[j],0),
                  at(u,v,-.019),at(*loop[j-1],-.019)],
                  tuple(-s*u-t*v for s,t in zip(a,b)))
        _face(m,p["seam"],[at(u,v,-.019)for u,v in loop],normal)
    xx, zz, yy = x - nx*end/2, z - nz*side/2, y + depth*.5
    # Cast body is set back from the machined faces. The shoulders hide its seams.
    m.box(p["cast"], (xx-nx*.012, yy-.012, zz-nz*.012), (end-.023,.094,side-.023))
    face(lambda u,v,k:(x+nx*k,yy+v,zz+u),(nx,0,0),side/2,depth/2,abs(x)>1)
    face(lambda u,v,k:(xx+u,yy+v,z+nz*k),(0,0,nz),end/2,depth/2,abs(z)>1)
    face(lambda u,v,k:(xx+u,y+depth+k,zz+v),(0,1,0),end/2,side/2,top)


def _serial(m, p, at, n, number, x, y):
    """Raised inspection frame with a six-digit punched serial."""
    segments = ("abcdef","bc","abged","abgcd","fgbc","afgcd","afgecd","abc","abcdefg","abcdfg")
    paths = dict(a=(0,2,1,2),b=(1,2,1,1),c=(1,1,1,0),d=(1,0,0,0),
                 e=(0,0,0,1),f=(0,1,0,2),g=(0,1,1,1))
    for j,digit in enumerate(number):
        for name in segments[int(digit)]:
            x0,y0,x1,y1 = paths[name]
            dx,dy=(.007,0) if x0==x1 else (0,.007)
            base=x-j*.082
            a,b,c,d=base-x0*.052,y+y0*.057,base-x1*.052,y+y1*.057
            _face(m,p["paper"],[at(a-dx,b-dy,.034),at(c-dx,d-dy,.034),
                  at(c+dx,d+dy,.034),at(a+dx,b+dy,.034)],(n,0,0))


def _doors(m, p, paint, end, cy, cz, n, serial):
    # Door leaf faces are 110 mm behind the face of the corner pieces.
    def at(u,y,t=0):
        return end+n*(t-.110), cy+y, cz+n*u
    def box(mat,u,y,t,w,h,depth):
        m.box(mat,at(u,y,t),(depth,h,w))
    box(p["seam"],0,1.30,-.032,2.29,2.405,.034)
    for edge in (-1,1):
        u=edge*.555
        box(paint,u,1.30,-.013,1.076,2.348,.027)
        # Wide pressed panels and folded reinforcement in each door.
        for j in range(4):
            y=.303+j*.523
            for y0,t0,y1,t1 in ((y,.001,y+.043,.022),(y+.043,.022,y+.36,.022),
                                (y+.36,.022,y+.403,.001)):
                _face(m,paint,[at(u-.507,y0,t0),at(u-.507,y1,t1),
                       at(u+.507,y1,t1),at(u+.507,y0,t0)],(n,0,0))
        for y in (.33,.97,1.61,2.25):
            box(p["cast"],edge*1.014,y,.039,.268,.078,.034)
            m.cyl(p["bar"],at(edge*1.084,y,.059),.036,.138,8)
        # Two full-height locking bars per leaf with keeper cams and tagged levers.
        for j,s in enumerate((.165,.913)):
            rod=edge*s
            m.cyl(p["bar"],at(rod,1.306,.061),.018,2.322,8)
            for y in (.164,.644,1.556,2.416):
                box(p["cast"],rod,y,.045,.089,.092,.082)
                box(p["latch"],rod,y,.087,.057,.032,.011)
            step=.875 + j*.121 + edge*.043
            reach=edge*(.313 if j==0 else -.295)
            box(p["cast"],rod,step,.066,.081,.094,.069)
            box(p["latch"],rod+reach*.5,step,.089,abs(reach),.036,.029)
            box(p["seam"],rod+reach*.78,step,.093,.083,.045,.033)
            if j==0:
                box(p["safety"],rod+reach*.75,step-.07,.095,.026,.097,.012)
    box(p["ink"],-.54,2.053,.026,.618,.188,.009)
    _serial(m,p,at,n,serial,-.313,2.0)
    box(p["paper"],.48,.49,.028,.381,.204,.009)
    for y,w in ((.43,.265),(.48,.195),(.526,.296)):
        box(p["ink"],.48,y,.035,w,.015,.006)
    # Inspection diamond with a contrasting band.
    for span,material,depth in ((.193,p["paper"],.026),(.167,p["coral"],.030)):
        _face(m,material,[at(.524+span*cos(i*pi/2),1.837+span*sin(i*pi/2),depth)for i in range(4)],(n,0,0))
    box(p["paper"],.524,1.839,.036,.168,.034,.008)


def _box(m,p,cx,cz,tier,length,n,key,line,serial,rng):
    cy,paint = tier*PITCH,p[key]
    higher = (tier==2 if length==LONG else (cx<0 or tier==1))
    for sx in (-1,1):
        x=cx+sx*length*.5
        for sz in (-1,1):
            z=cz+sz*WIDTH*.5
            # Rolled posts stand between the corner castings.
            a,b=x-.086*sx,z-.078*sz
            w,r,lip=.082,.072,.012
            ring=[(-w+lip,-r),(w-lip,-r),(w,-r+lip),(w,r-lip),
                  (w-lip,r),(-w+lip,r),(-w,r-lip),(-w,-r+lip)]
            m.prism(paint,[(a+i,b+j)for i,j in ring],cy+.115,cy+HEIGHT-.115)
            _socket(m,p,x,cy,z,sx,sz,False)
            _socket(m,p,x,cy+HEIGHT-.118,z,sx,sz,higher)
            if tier:
                m.box(p["seam"],(a,cy-.005,b),(.111,.010,.112))
        for level,h in ((.077,.125),(HEIGHT-.081,.13)):
            m.box(paint,(x-sx*.069,cy+level,cz),(.119,h,WIDTH-.308))
        if sx==n:
            _doors(m,p,paint,x,cy,cz,n,serial)
        else:
            folds=list(_folds(-1.081,1.081,9,.044))
            for (u,h),(v,k) in zip(folds,folds[1:]):
                _face(m,paint,[(x+sx*(h-.039),cy+.121,cz+u),(x+sx*(h-.039),cy+HEIGHT-.13,cz+u),
                    (x+sx*(k-.039),cy+HEIGHT-.13,cz+v),(x+sx*(k-.039),cy+.121,cz+v)],(sx,0,0))
    _sides(m,p,paint,cx,cy,cz,length,line,-1 if cz<0 or tier==2 else 1,rng)
    _roof(m,p,paint,cx,cy,cz,length,higher)
    m.box(p["cast"],(cx,cy+.103,cz),(length-.254,.11,WIDTH-.132))


def build(m):
    p=_paint(m)
    rng=Random(708315)
    for row in BOXES:
        _box(m,p,*row,rng)
