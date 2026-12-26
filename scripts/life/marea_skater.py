"""Marea park regular. All sections share the Boardwalk rest pose in metres."""
from math import cos, exp, pi, sin, tau

import numpy as np

import make_walker_models as m
import marea_leads as cut
import marea_portraits as heads
from marea_street import _cut, _power


WARDROBE = ("603443", "e6decc", "e9af60", "495974", "a7957a", "2a2933", "efdfbf", "b9563c")
BLACK, CREAM, GOLD, ACCENT, STEEL = 21, 22, 23, 30, 31
BACK = m.skin(m.CHEST)


def _portrait(mesh):
    """Broader alae and cheekbones, a tapered jaw and a shorter chin.

    Warp the entire skin including nostril rims and earring. Transport the
    portrait's hand-blended normals through the same deformation gradient.
    """
    def sculpt(points):
        x,y,z = points.T
        a = abs(x)
        def pad(u,v,w,h):
            return np.exp(-((a-u)/w)**2-((y-v)/h)**2)
        malar = pad(65,-25,24,28)
        mandible = pad(55,-73,31,34)
        nose = pad(0,-35,19,14)
        def soft(t):
            t = np.clip(t,0,1)
            return t*t*(3-2*t)
        front = soft((-z-36)/42)
        chin = soft((-y-78)/35)*front
        # Leave both moving eyelid margins and the lip seal in rig space.
        eye = soft((abs(y)-8)/15)
        mouth = 1-(1-soft((abs(y+62)-10)/13))*(1-soft((a-29)/22))
        mask = eye*mouth*soft((y+126)/11)
        dx = x*(.018*malar-.052*mandible+.29*nose*front-.041*chin)
        dy = 3.2*chin+2.6*nose*front+.96*malar
        dz = front*(3.3*nose+3.1*pad(0,-12,10,19)-1.5*malar
                    +1.4*mandible-1.6*pad(41,23,19,9))
        return points + np.column_stack((dx,dy,dz))*mask[:,None]

    pts = np.asarray(mesh.pos)*1000-[0, heads.EYES_MM, 0]
    jac = np.stack([(sculpt(pts+v)-sculpt(pts-v))*5 for v in np.eye(3)*.10],axis=1)
    normal = np.linalg.solve(jac,np.asarray(mesh.normal)[:,:,None])[:,:,0]
    mesh.normal[:] = normal/np.linalg.norm(normal,axis=1,keepdims=True)
    mesh.pos[:] = heads._metres(sculpt(pts))


def _sunset(mesh, surface, bones, detail, back=False):
    """Broken screen print. Repeat the park's gull on the board and jersey."""
    n = 10 if detail==2 else 6
    def line(low, high, width, slot, rise=.0, center=.0, lift=0):
        mesh.patch([[surface(center+t*width, y+rise*sin(4*t),lift)
                     for t in np.linspace(-1,1,n+1)] for y in (low,high)],
                   slot,bones,.90,reverse=back)
    # Three cuts across the setting sun, separated by the shirt colour.
    for band in range(3 if detail==2 else 1):
        lo = (.39,.218,.048)[band] if detail==2 else .05
        hi = (.917,.326,.153)[band]
        rows = np.linspace(lo,hi,5 if band==0 else 2)
        mesh.patch([[surface(t*(.89**2-(y-.035)**2)**.5,y,0)
                     for t in np.linspace(-1,1,n+1)] for y in rows],
                   m.TRIM if band==0 else ACCENT,bones,.95,reverse=back)
    line(-.190,-.049,1.08,CREAM,.064)
    line(-.415,-.324,.87, m.TRIM if back else m.UNDER,.050,-.04)
    if detail==2:
        line(-.626,-.563,.67,m.UNDER,.032,.08)
        line(-.807,-.771,.45,m.TRIM)
        # Split tail and bent wings in silhouette on the disk.
        bird = [(-.98,.65,.02),(-.70,.57,.10),(-.47,.60,.115),(-.32,.66,.05),
                (-.19,.67,.03),(-.14,.55,.10),(.10,.51,.08),(.44,.62,.045),(.66,.64,.008)]
        mesh.patch([[surface(t,y+s*w,1) for t,y,w in bird] for s in (-1,1)],
                   BLACK,bones,reverse=back)


def _shirt(mesh, detail):
    # Slightly dropped shoulder. The fabric hangs from the straps into a
    # long front panel. Spare cloth gathers at the sides over the hips.
    rows = [(.858,.202,.149,.007),(.863,.206,.151,.007),(.885,.205,.149,.007),
            (.893,.201,.147,.008),(.942,.195,.141,.008),(.981,.185,.134,.006),
            (1.013,.191,.136,.004),(1.052,.186,.131,.004),(1.107,.185,.124,.004),
            (1.178,.190,.126,.001),(1.235,.195,.132,.0),(1.280,.201,.132,-.003),
            (1.320,.206,.125,-.002),(1.348,.201,.110,-.002),(1.373,.181,.093,-.002),
            (1.391,.136,.081,-.003),(1.402,.089,.073,-.005)]
    profile = cut._curve(rows)
    def cloth(y,a,lift=0):
        w,d,z = profile(y)
        c,s = cos(a),sin(a)
        gather = 1-m.smooth(.90,1.26,y)
        flank = abs(s)**3
        fold = (.005*sin(8*a+5*y)+.0045*cos(11*a-4*y))*gather
        fold += .009*sin(47*y+6*c+.62*s)*exp(-((y-1.024)/.104)**2)*flank
        fold += .005*sin(4*a-32*y)*exp(-((y-1.203)/.126)**2)*flank
        fold -= .005*exp(-((abs(s)-.63)/.14)**2)*m.smooth(1.11,1.27,y)
        hem = gather**2*(.009*cos(3*a+.76)+.007*sin(4*a+1.5)+.011*flank)
        neck = m.smooth(1.348,1.402,y)*(.032*max(0,c)**2-.007*max(0,-c))
        shoulder = .013*flank*exp(-((y-1.366)/.028)**2)
        return np.array([(w+fold+lift)*s,y+hem-neck-shoulder,z-(d+fold+lift)*c])
    n = (10,16,32)[detail]
    angles = np.arange(n)*tau/n
    levels = _cut([r[0] for r in rows],detail,[0,3,6,8,9,11,13,14,16],[0,6,9,11,14,16])
    fabric = [[cloth(y,a) for a in angles] for y in levels]
    holes = cut._armholes(mesh,fabric,levels,m.TOP,cut._torso,.98,detail,True,1.178)
    if detail:
        inner = [[cloth(levels[0],a,-.066)+(0,.020,0) for a in angles],fabric[0]]
        mesh.patch(inner,m.TOP,cut._torso,.46,wrap=True)
    if detail==2:
        cut._strip(mesh,cloth,[.877,.879],0,tau,n,m.TOP,cut._torso,lift=.001,shade=.45)
    # Bias binding follows the dipped neckline. Bury the innermost edge
    # inside the neck profile so a turn of the head never opens a gap.
    collar = [(0,0),(.002,.003),(-.003,.014),(-.008,.016),(-.016,.016)]
    ring = [[cloth(1.402,a,lift)+(0,rise,0) for a in angles]
            for lift,rise in _cut(collar,detail,[0,2,4],[0,4])]
    mesh.patch(ring,BLACK,BACK,wrap=True)
    neck = [(x*.69,y+.003,z*.69) for x,y,z in ring[-1]]
    mesh.patch([ring[-1],neck],m.SKIN,BACK,.78,wrap=True)
    # The print uses the sampled shirt profile. Keep it clear of the straps.
    def print_at(x,y,layer):
        return cloth(1.226+y*.088,x*.456,.0026+layer*.0014)
    _sunset(mesh,print_at,cut._torso,detail)
    return holes


def _sleeve(mesh, side, detail, hole):
    def bones(p):
        return m.arm_skin(side,p[1])
    knit = [(.869,.286,-.025,.025),(.874,.286,-.025,.034),(.908,.284,-.022,.038),
            (.914,.284,-.022,.036),(.924,.282,-.020,.046),(.937,.281,-.017,.053),
            (.953,.280,-.016,.049),(.984,.276,-.007,.054),(1.014,.272,-.004,.058),
            (1.042,.268,.003,.055),(1.067,.264,.006,.064),(1.094,.259,.008,.060),
            (1.117,.254,.010,.057),(1.146,.250,.008,.055),(1.183,.245,.004,.056)]
    def gather(p,a,i):
        x,y,z = p
        pull = m.smooth(.907,.948,y)
        fold = (.004*cos(5*a+11*y)+.005*sin(64*y+2.5*sin(a)+side))*pull
        return x+fold*sin(a), y+pull*.009*sin(2*a+18*y), z-fold*cos(a)
    mesh.profile([(y,x*side,z,w,w*1.04) for y,x,z,w in
                  _cut(knit,detail,[0,1,2,5,8,10,12,14],[1,5,10,14])],
                 m.UNDER,bones,(6,10,16)[detail],gather,
                 shade=lambda i,p:.96-.31*m.smooth(1.084,1.139,p[1]))
    if detail==2:
        for y in (.882,.896):
            def rib(height):
                t = (height-.874)/.034
                w = .035+.004*t
                return height,side*(.286-.002*t),-.025+.003*t,w,w*1.04
            mesh.profile([rib(y),rib(y+.006)],m.TOP,bones,16)
    # The jersey sleeve flares at the elbow with a folded-under inner rim.
    rows = [(1.139,.249,.008,.038,.041),(1.127,.249,.008,.074,.079),
            (1.129,.249,.008,.081,.087),(1.136,.248,.007,.082,.087),
            (1.151,.245,.006,.081,.086),(1.158,.243,.006,.077,.082)]
    n = len(hole) if detail else 6
    if not detail:
        rows = rows[2:3]+[(1.261,.218,0,.085,.081),(1.341,.190,0,.074,.071),
                          (1.369,.157,0,.046,.048),(1.365,.128,0,.012,.014)]
    fabric = []
    for y,x,z,w,d in _cut(rows,detail,[0,2,5],range(5)):
        line = []
        for a in np.linspace(-pi/2,1.5*pi,n,endpoint=False):
            fold = .005*cos(4*a+.24*side)+.003*cos(5*a+11*y)
            drop = (.018*sin(a)-.009*cos(a))*(1-m.smooth(1.262,1.355,y))
            line.append((side*(x+(w+fold)*sin(a)),y+drop,z-(d+fold)*cos(a)))
        fabric.append(line)
    if detail:
        cut._set_in_sleeve(mesh,side,fabric,hole,m.TOP,bones,detail,1.13)
        if detail==2:
            edge = np.array(fabric[4])
            edge[:,0] += .0015*np.sin(np.arange(n)*tau/n-pi/2)*side
            edge[:,2] -= .0015*np.cos(np.arange(n)*tau/n-pi/2)
            mesh.patch([edge-(0,.003,0),edge],m.TOP,bones,.48,True,side<0)
    else:
        mesh.patch(fabric,m.TOP,bones,.98,True,side<0)
    if detail!=1:
        cut._hand(mesh,"bay",side,detail)
    else:
        hand = m.skin(4 if side<0 else 6)
        mesh.profile([(y,side*x,z,w,d) for y,x,z,w,d in
                      [(.736,.254,-.031,.006,.014),(.758,.268,-.030,.015,.032),
                       (.803,.284,-.024,.018,.042),(.847,.285,-.029,.023,.040),
                       (.89,.286,-.024,.026,.030)]],m.SKIN,hand,8)
        mesh.stroke([(side*.280,.850,-.045),(side*.270,.819,-.071),
                     (side*.252,.796,-.076)],[.016,.012,.005],m.SKIN,hand,facets=5)


def _jeans(mesh, side, detail):
    # A straight workwear cut with enough space at the heel for the toe-off.
    # Rings below the crotch close on the inseam. Above it the front and back
    # arc ends meet the opposite leg on the pelvis, with shared skin weights.
    rows = [(.094,.090,.018,.065,.080),(.100,.090,.018,.073,.085),
            (.120,.090,.017,.074,.084),(.136,.091,.017,.071,.080),
            (.148,.092,.017,.078,.084),(.171,.094,.012,.083,.086),
            (.189,.095,.011,.076,.079),(.208,.096,.014,.081,.087),
            (.232,.099,.018,.084,.088),(.265,.097,.022,.079,.084),
            (.335,.096,.019,.078,.085),(.413,.095,.001,.079,.085),
            (.446,.095,-.010,.081,.084),(.463,.095,-.017,.077,.081),
            (.489,.095,-.023,.081,.084),(.515,.095,-.022,.080,.086),
            (.548,.095,-.018,.084,.091),(.602,.095,-.009,.085,.097),
            (.672,.095,-.001,.090,.104),(.733,.095,.003,.092,.107),
            (.785,.093,.007,.093,.111),(.815,.091,.009,.094,.115),
            (.853,.090,.009,.093,.118),(.891,.089,.009,.089,.116),
            (.933,.084,.007,.084,.115)]
    profile = cut._curve(rows)
    def denim(y,a,lift=0):
        x,z,w,d = profile(y)
        c,s = cos(a),sin(a)
        shoe = exp(-((y-.181)/.075)**2)*m.smooth(.113,.149,y)
        knee = exp(-((y-.492)/.093)**2)
        pinch = exp(-((y-.445)/.064)**2)*max(0,-c)
        fold = .0032*sin(5*a+11*y+.27*side)
        fold += shoe*(.011*cos(51*y+2.7*c+side)+.006*sin(4*a-38*y))
        fold += knee*(.006-.003*c)*sin(2*a-44*y+.38*side)+pinch*.005*cos(66*y+2*s)
        fold -= .005*exp(-((y-.64)/.082)**2)*cos(3*a+13*y)
        fold *= 1-m.smooth(.706,.784,y)
        shift = .017*sin(a+21*y+side)*shoe + .016*sin(a*2+9*y+side)*knee
        heel = .017*max(0,-c)**2*(1-m.smooth(.13,.25,y))
        shift += .025*max(0,c)**2*(1-m.smooth(.116,.194,y))
        p = np.array([side*(x+(w+lift+fold)*s),y+shift,z-(d+lift+fold)*c+heel])
        if y<=.785:
            return p
        seam = m.smooth(.785,.866,y)
        b = a*.5+pi*.25
        seat = (side*(w+x+lift)*sin(b),y,z-(d+lift+.009)*cos(b))
        p = p*(1-seam)+np.array(seat)*seam
        if abs(a+pi/2)<1e-6 or abs(a-1.5*pi)<1e-6:
            p[0] = 0
        return p
    def bones(p):
        x,y,z = p
        first = 7 if side<0 else 10
        if y>.734:
            seam = m.smooth(.734,.784,y)*(1-m.smooth(.009,.079,abs(x)))
            return m.skin(first,m.PELVIS,seam+m.smooth(.75,.926,y))
        if y<.17:
            return m.skin(first+2,first+1,m.smooth(.087,.174,y))
        return m.leg_skin(side,y)
    def wash(i,p):
        x,y,z = p
        wear = exp(-((y-.499)/.083)**2)*m.smooth(-.038,-.100,z)
        return .89+.17*wear-.085*cos(46*y-9*z)**6-.17*m.smooth(.060,.105,z)
    levels = _cut([r[0] for r in rows],detail,[0,2,5,8,10,12,14,16,18,20,21,22,24],
                  [0,6,10,14,17,20,22,24])
    n = (6,10,16)[detail]
    angles = np.linspace(-pi/2,1.5*pi,n+1)
    fabric = [[denim(y,a) for a in angles] for y in levels]
    mesh.patch(fabric,m.PANTS,bones,wash,reverse=side<0)
    if not detail:
        return
    mesh.patch([[denim(levels[0],a,-.031)+(0,.017,0) for a in angles],fabric[0]],
               m.PANTS,bones,.48,reverse=side<0)
    cut._pocket(mesh,denim,.589,.764,.68,2.14,side,m.PANTS,m.THREAD,bones,2,True,.019)
    if detail==2:
        cut._strip(mesh,denim,[.111,.113],-pi/2,1.5*pi,n,m.THREAD,bones,side,.001,.74)
        cut._strip(mesh,denim,levels,1.55,1.583,1,m.THREAD,bones,side,.0015,.65)
        cut._strip(mesh,denim,[.646,.690,.718],1.313,1.374,1,m.PANTS,bones,side,.028,.47)
        cut._strip(mesh,denim,[.687,.709],.922,1.022,1,ACCENT,bones,side,.022)
        # Sparse broken white wefts across the worn patella.
        for i in range(6 if side<0 else 3):
            y = .482+.0035*i+side*.014
            span = .32+.17*sin(4*i+.27)
            points = [[denim(y+.005*t+.001*cos(8*t+i)+h,.08+t*span,.0025)
                       for t in np.linspace(-1,1,7)] for h in (0,.0013+.0007*cos(i))]
            mesh.patch(points,m.TAPE if i%3==0 else m.THREAD,bones,.46,reverse=side<0)


def _shoe(mesh, side, detail):
    """Broad suede toe, rubber rand, padded tongue and flat crossed laces."""
    ankle = m.skin(9 if side<0 else 12)
    n = (8,12,18)[detail]
    rows = [(.005,-.031,.057,.130),(.009,-.031,.064,.136),(.023,-.031,.065,.137),
            (.033,-.031,.066,.138),(.038,-.031,.064,.137),(.048,-.031,.062,.134),
            (.061,-.028,.062,.130),(.073,-.019,.060,.122),(.084,-.009,.058,.109),
            (.097,.005,.054,.094),(.112,.015,.051,.080),(.129,.022,.049,.069)]
    def last(i,a,lift=0):
        y,z,w,d = rows[i]
        u,v = _power(sin(a),.84),_power(cos(a),.81)
        w *= .965+.080*v+.12*v*v
        roll = .014*max(0,v)**7+.004*max(0,-v)**8
        rise = .005*exp(-((v+.3)/.27)**2)*(1-m.smooth(.006,.029,y))
        return np.array([side*(.09+(w+lift)*u+.008*v),y+rise+roll*(1-m.smooth(.058,.107,y)),
                         z-(d+lift)*v])
    angles = np.arange(n)*tau/n
    def section(ids,slot,shade=1,lift=0):
        mesh.patch([[last(i,a,lift) for a in angles] for i in ids],
                   slot,ankle,shade,True,side<0)
    sole = _cut(range(5),detail,[0,1,4],[0,4])
    section(sole,m.SOLE,lambda i,p:.59+.41*m.smooth(.004,.027,p[1]))
    section(_cut(range(4,12),detail,[0,2,4,6,7],[0,3,7]),m.SHOE)
    if not detail:
        return
    start = len(mesh.pos)
    mesh.pos.extend(last(0,a) for a in angles)
    mesh.normal.extend([(0,-1,0)]*n)
    mesh.uv.extend([((m.SOLE+.5)/32,.44)]*n)
    mesh.rig.extend([mesh.rig[-1]]*n)
    for i in range(1,n-1):
        a,b = start+i,start+i+1
        mesh.index.extend((start,a,b) if side>0 else (start,b,a))
    if detail==2:
        section([2,3],m.SHOE,.81,.0009)
        for flip in (-1,1):
            # A swooping double seam and a dyed heel counter.
            for path,slot in [([(5,1.81),(6,1.76),(7,1.52),(8,1.26),(9,1.14)],m.SOLE),
                              ([(5,2.44),(6,2.41),(7,2.31),(8,2.08),(9,1.98)],ACCENT)]:
                mesh.patch([[last(i,(a+t)*flip,.002) for t in (-.080,.08)] for i,a in path],
                           slot,ankle,.93,reverse=side!=flip)
        cut._seam(mesh,[last(7,a,.001) for a in np.linspace(-1.04,1.04,11)],.0014,m.THREAD,ankle)
    for i in range(7,11):
        for flank in (1,-1) if detail==2 else (1,):
            braid = []
            for t in np.linspace(0,1,5 if detail==2 else 3):
                a = flank*(.51-1.02*t)
                p = (1-t)*last(i,a,.001)+t*last(i+1,a,.001)
                p += np.array([0,1,-1])*(.002+(.003+.001*flank)*sin(pi*t))
                braid.append([p+(0,-.002,-.004),p+(0,.002,.004)])
            mesh.patch(braid,m.SOLE,ankle,reverse=side!=flank)
            if detail==2:
                cut._stud(mesh,braid[0][0],.004,STEEL,ankle,(flank*side*.4,.80,-.60),6)


def _pack(mesh, detail):
    # A softly boxed canvas shell. Its padded back bears against the shirt.
    panels = [(1.005,.086,.041,.178),(1.013,.126,.069,.183),
              (1.034,.150,.080,.187),(1.063,.154,.088,.188),
              (1.095,.148,.085,.189),(1.19,.147,.089,.185),
              (1.290,.145,.087,.187),(1.330,.144,.085,.184),
              (1.366,.136,.080,.178),(1.397,.106,.066,.160),
              (1.409,.067,.046,.142),(1.411,.012,.014,.132)]
    data = cut._curve(panels)
    n = (8,12,20)[detail]
    def shell(y,a,lift=0):
        w,d,z = data(y)
        s,c = _power(sin(a),.60),_power(cos(a),.58)
        fold = .003*sin(5*a+61*y)*abs(s)**5
        return np.array([(w+lift+fold)*s,y,z-(d+lift)*c])
    levels = _cut([p[0] for p in panels],detail,[0,2,4,6,8,9,11],[0,2,7,9,11])
    angles = np.arange(n)*tau/n
    mesh.patch([[shell(y,a) for a in angles] for y in levels],m.INK,BACK,.93,True)
    if detail==2:
        cut._strip(mesh,shell,levels[1:4],0,tau,n,m.BAG,BACK,lift=.002)
        # Webbing loop at the zipper crown.
        mesh.ribbon([(-.059,1.391,.135),(-.035,1.423,.134),(0,1.435,.135),
                     (.035,1.423,.134),(.059,1.391,.135)],[.010]*5,BLACK,BACK,
                    lambda p:np.array([0,0,1]),.32,.93,6)
    for side in (-1,1):
        if detail==2:
            zipper = [shell(y,side*1.68,.003) for y in levels[2:-1]]
            cut._seam(mesh,zipper,.004,BLACK,BACK)
            cut._seam(mesh,zipper,.002,STEEL,BACK)
            cut._seam(mesh,[zipper[-3],zipper[-3]+(side*.008,-.017,.010),
                            zipper[-3]+(side*.006,-.047,.015)],.004,m.TRIM,BACK)
            def pocket(y,a,h):
                return shell(y,a*side,h)
            cut._strip(mesh,pocket,[1.049,1.075,1.118,1.175],1.29,1.96,5,m.BAG,
                       BACK,side,.006,.86)
            cut._strip(mesh,pocket,[1.162,1.175],1.29,1.96,5,BLACK,BACK,side,.008)
        # One continuous padded strap from the lower side seam around the
        # rib cage and over the shoulder, then back to the top of the bag.
        guide = [(.132,1.067,.141,.017),(.182,1.091,.066,.017),
                 (.193,1.117,-.004,.016),(.173,1.152,-.071,.018),
                 (.151,1.195,-.090,.026),(.139,1.241,-.102,.030),
                 (.127,1.302,-.108,.031),(.115,1.351,-.095,.032),
                 (.108,1.378,-.074,.033),(.107,1.391,-.035,.033),
                 (.108,1.395,.012,.033),(.106,1.381,.062,.032),
                 (.089,1.367,.135,.030)]
        guide = _cut(guide,detail,range(13),[0,1,2,3,4,6,8,10,11,12])
        path = np.array([(x*side,y,z) for x,y,z,w in guide])
        # Blend the broad side from vertical on the rib cage to horizontal
        # across the chest while the centreline rounds the shoulder.
        sections = []
        for i,(center,(_,y,z,w)) in enumerate(zip(path,guide)):
            axis = m.norm(path[min(i+1,len(path)-1)]-path[max(0,i-1)])
            t = m.smooth(1.121,1.237,y)
            aim = m.norm(np.array([side*(1-.59*t),1.5*m.smooth(1.339,1.396,y),z*8]))
            out = m.norm(aim-axis*np.dot(aim,axis))
            across = np.cross(axis,out)
            def pad(u,v):
                return center + w*u*across+v*.011*out
            shape = [(-1,-.38),(-.94,.76),(0,1.04),(.94,.76),(1,-.38),(0,-.8)]
            sections.append([pad(u,v) for u,v in _cut(shape,detail,[0,1,3,4],[1,3])])
        mesh.patch(sections,BLACK,cut._torso,wrap=bool(detail),reverse=True)
        if detail==2:
            for j in (1,3):
                cut._seam(mesh,[row[j] for row in sections[3:-1]],.0014,m.INK,cut._torso)
            for i in (4,5):
                cut._seam(mesh,sections[i][1:4],.004,STEEL,cut._torso)
            cut._seam(mesh,[sections[i][2] for i in (4,5)],.005,m.TRIM,cut._torso)


def _board(mesh, detail):
    # 8.25 inch maple deck. Both kicks turn towards the rider's back.
    # Work in board coordinates for trucks and wheels, then cant the whole
    # rigid assembly a few degrees in its two retaining loops.
    def place(x,y,z):
        return np.array([.99499*x+.100*y,1.208-.100*x+.99499*y,.278+z])
    def deck(x,y,offset=0):
        kick = max(0,abs(y)-.249)
        return place(x,y,offset-.54*x*x-.27*kick*m.smooth(.239,.36,abs(y)))
    half = [(0,.104),(.242,.105),(.277,.104),(.307,.101),(.330,.096),
            (.358,.084),(.380,.062),(.394,.036),(.400,.010)]
    edge = _cut(half,detail,[0,1,3,5,7,8],[0,2,5,8])
    outline = [(-y*.980,w) for y,w in edge[:0:-1]]+edge
    cross = np.linspace(-1,1,(3,5,7)[detail])
    for h,slot in ((0,BLACK),(.013,m.INK)):
        mesh.patch([[deck(x*w,y,h) for x in cross] for y,w in outline],
                   slot,BACK,.94,reverse=h>0)
    # Continuous wood veneer wraps over both ends. Include the interior
    # stations on the short end caps so the concavity remains sealed.
    rim = [(w,y) for y,w in outline]
    rim += [(x*outline[-1][1],outline[-1][0]) for x in cross[-2:0:-1]]
    rim += [(-w,y) for y,w in outline[::-1]]
    rim += [(x*outline[0][1],outline[0][0]) for x in cross[1:-1]]
    mesh.patch([[deck(x,y,h) for x,y in rim] for h in (.013,0)],m.THREAD,BACK,wrap=True)
    def mark(x,y,layer):
        return deck(x*.082,y*.095,.0146+layer*.0012)
    _sunset(mesh,mark,BACK,detail,True)

    for sign in (-1,1):
        # Hook-and-loop straps tension around the laminated edge, with the
        # adjuster on the opposite side to the buckle of the other strap.
        row = [(-.137,-.029),(-.109,.011),(-.102,.017),(-.052,.020),
               (.0,.022),(.052,.020),(.102,.017),(.110,.010),(.135,-.034)]
        points = _cut(row,detail,[0,1,2,4,6,7,8],[0,2,4,6,8])
        y = sign*.129
        mesh.patch([[place(x,y+dy,z) for x,z in points]
                    for dy in (-.021,.021)],BLACK,BACK,reverse=True)
        if detail==2:
            for dy in (-.017,.017):
                cut._seam(mesh,[place(x,y+dy,z) for x,z in row],.0013,m.BAG,BACK)
            for x in (.064,.088):
                cut._seam(mesh,[place(x*sign,y+dy,.021) for dy in (-.023,.023)],.003,STEEL,BACK)
            mesh.patch([[place(sign*x,y+dy,.022) for x in (.066,.086)]
                        for dy in (-.015,.015)],ACCENT,BACK,reverse=sign>0)
            # A band of exposed ply over the abraded tips.
            mesh.patch([[deck(x*w,y*sign,.0145) for x in cross]
                        for y,w in [(.328,.095),(.344,.085)]],m.TRIM,BACK,reverse=sign>0)
        _truck(mesh,detail,place,sign)


def _truck(mesh, detail, place, sign):
    y = .207*sign
    def axle(stations,slot,n,shade=1):
        # Lathe axis is +X. Use a short inner return for the urethane lip.
        mesh.patch([[place(x,y+r*cos(a),.066+r*sin(a)) for a in np.arange(n)*tau/n]
                    for x,r in stations],slot,BACK,shade,True,True)
    if detail:
        # Rounded baseplate and rubber pivot cup.
        n = 8 if detail==2 else 4
        mesh.patch([[place(w*_power(sin(a),.51),y+d*_power(cos(a),.51),z)
                     for a in np.arange(n)*tau/n] for w,d,z in
                    [(.027,.039,.011),(.027,.039,.020),(.021,.034,.023),
                     (.012,.017,.024)]],STEEL,BACK,wrap=True)
        mesh.stroke([place(0,y+.021*sign,.019),place(0,y,.056),place(0,y,.066)],
                    [.014,.013,.010],STEEL,BACK,facets=n)
        if detail==2:
            for s in (-1,1):
                for v in (-1,1):
                    cut._stud(mesh,place(s*.018,y+.027*v,.023),.004,BLACK,BACK,(0,0,1),5)
            mesh.stroke([place(0,y-.02*sign,.023),place(0,y-.013*sign,.042),
                         place(0,y,.058)],[.016,.013,.012],ACCENT,BACK,facets=8)
    else:
        mesh.stroke([place(0,y,.012),place(0,y,.066)],[.023,.011],STEEL,BACK,facets=4)
    bar = [(-.081,.007),(-.043,.008),(-.019,.015),(.019,.015),(.043,.008),(.081,.007)]
    axle(_cut(bar,detail,[0,2,3,5],[0,5]),STEEL,(4,6,8)[detail])
    tire = [(.067,.008),(.067,.022),(.071,.027),(.095,.027),(.100,.023),(.100,.010)]
    for s in (-1,1):
        wheel = _cut(tire,detail,[0,2,3,5],[0,2,3,5])
        axle([(s*x,r) for x,r in wheel[::s]],m.SOLE,(5,8,12)[detail])
        if detail==2:
            hub = [(.098,.012),(.101,.009),(.101,.006),(.103,.002)]
            axle([(s*x,r) for x,r in hub[::s]],STEEL,8,.78)


def body(mesh, detail):
    _portrait(mesh)
    holes = _shirt(mesh,detail)
    for side in (-1,1):
        _sleeve(mesh,side,detail,holes.get(side))
        _jeans(mesh,side,detail)
        _shoe(mesh,side,detail)
    _pack(mesh,detail)
    _board(mesh,detail)


def _beanie(mesh, detail):
    # Dimensions here and on the locks are millimetres from the eye line.
    # Roll the cuff twice. Six decreases close the loose crown behind the part.
    profile = [(53,95,115,-9),(51,103,125,-9),(53,110,132,-9),
               (59,112,134,-9),(95,111,132,-7),(99,108,130,-7),
               (98,102,124,-7),(110,102,124,-4),(124,105,124,3),
               (137,101,119,10),(151,96,109,17),(164,84,95,28),
               (176,65,75,37),(185,40,47,45),(189,13,16,51),(188,4,5,51)]
    def hat(row,a,h=0):
        y,w,d,z = profile[row]
        fold = m.smooth(100,166,y)
        crease = (.018*cos(6*a+1.6)+.016*sin(4*a-3))*fold
        crease -= .11*max(0,cos(6*a+1.7+.012*y))**7*fold
        knit = 1 if row==15 else 1+.008*cos(14*a+.3)+crease
        dip = (.5-.5*cos(a))*62+9*sin(a)**4+3*sin(a+.7)
        slouch = y-dip*(1-m.smooth(91,188,y))+2.7*sin(a*3+1)*fold*(1-m.smooth(176,188,y))
        return np.array([(w*knit+h)*sin(a)-13*fold,slouch,z-(d*knit+h)*cos(a)])
    ids = _cut(range(len(profile)),detail,[0,2,4,6,8,10,12,13,15],[0,2,4,8,11,13,15])
    n = (12,20,34)[detail]
    rows = [[hat(i,a) for a in np.arange(n)*tau/n] for i in ids]
    mesh.patch(heads._metres(rows),ACCENT,heads.JOINT,
               lambda i,p:.96-.20*(ids[i//n] in (0,1,6))-.07*(i%2),wrap=True)
    if detail==2:
        heads._surface_uv(mesh,[(j/n,i/(len(ids)-1)) for i in range(len(ids)) for j in range(n)])
    end = len(mesh.pos)-n
    for i in range(1,n-1):
        mesh.index.extend((end,end+i+1,end+i))
    if detail:
        # A folded canvas tab sewn into the lower edge.
        def tab(s,t):
            a = -.63+s*.144
            return hat(3,a,1.9)*(1-t)+hat(4,a,1.9)*t
        mesh.patch(heads._metres([[tab(u,v) for u in (-1,0,1)] for v in (0,.74)]),
                   m.TRIM,heads.JOINT)
        if detail==2:
            for v in (.18,.42):
                line = [tab(u,v+.103*sin(5*u)) for u in (-.68,-.34,0,.34,.68)]
                heads._stroke(mesh,[pt+(-.8,0,-1.1) for pt in line],[1.4]*5,BLACK,4)


def hair(detail):
    mesh = m.Mesh(m.PREFIX[detail]+"Hair11")
    _beanie(mesh,detail)
    n = (12,16,24)[detail]
    def scalp(a,t):
        fall = m.smooth(.84,-.57,cos(a))
        y = 44-103*fall+sin(a)**14*15+4*sin(5*a)
        radius = .72+.29*sin(.75*pi*t)+.06*fall
        if not detail:
            y -= (1-fall)*(17+6*sin(3*a+.6))
            radius += .226*(1-fall)*(1-t)**3
        return (96*sin(a)*radius,y+(73-y)*t,-10-118*cos(a)*radius)
    root = len(mesh.pos)
    mesh.patch(heads._metres([[scalp(a,t) for a in np.arange(n)*tau/n]
                              for t in ((0,.45,1) if detail<2 else (0,.24,.56,1))]),
               m.HAIR,heads.JOINT,.75,wrap=True)
    if detail==2:
        heads._surface_uv(mesh,[(j/n,i/3) for i in range(4) for j in range(n)])
    if detail:
        # Locks emerge from under the rolled edge. Diverging tips leave the
        # ear and its ring clear and break the outline across the back collar.
        for j in range(7):
            a = 1.76+.467*j
            guide = []
            for t in np.linspace(0,1,9):
                b = a+(.18 if detail==2 else .104)*sin(6*t+.6*j)+.05*cos(2.4*j)
                width = .6+(20+3*sin(j))*sin(pi*t)**.75
                flare = .96+.058*cos(7*t+2*j)-.144*t+.232*t**6
                y = 32-104*t+(20 if detail==2 else 11)*t**7+7*sin(2.8*j+t)
                if detail==1:
                    width *= .78
                guide.append((101*flare*sin(b),y,-9-126*flare*cos(b),width))
            heads._lock(mesh,guide,detail,.90+.10*cos(j),flat=.63,accent=j%2==1)
        for s in (-1,1):
            def curl(path):
                heads._lock(mesh,[(s*x,y+3*s,z,r) for x,y,z,r in path],detail,
                            flat=.66,accent=s>0,smooth=detail==2)
            curl([(81,49,-57,8),(94,34,-52,19),(96,15,-42,19),
                  (84,3,-33,14),(83,-12,-29,9),(92,-15,-30,4),(97,-9,-35,.3)])
            curl([(68,60,-90,7),(67,42,-97,17),(78,32,-84,18),
                  (97,28,-65,15),(106,12,-50,8),(106,2,-58,4),(98,1,-65,.4)])
            if detail==2:
                heads._wisp(mesh,[(s*x,y,z) for x,y,z in
                                  [(92,17,26),(110,7,30),(109,-24,36),
                                   (91,-42,29),(98,-53,26),(109,-52,31)]])
        for path in [
            [(-12,63,-112,7),(-34,55,-126,17),(-44,40,-124,15),
             (-42,28,-118,11),(-52,21,-111,6),(-60,28,-109,.5)],
            [(7,62,-117,9),(25,48,-133,19),(43,46,-127,18),
             (59,36,-112,13),(61,22,-97,8),(57,13,-100,.5)],
            [(33,63,-109,6),(20,51,-130,11),(2,46,-139,12),
             (-9,35,-132,8),(-6,25,-124,5),(2,23,-122,.3)]]:
            heads._lock(mesh,path,detail,1.,flat=.70,accent=True,smooth=detail==2)
        # Compress the roots under the cuff. Below its edge loose ends and
        # individual wisps are free to spring out from the temples and nape.
        for i in range(root,len(mesh.pos)):
            x,y,z = mesh.pos[i]
            a = np.arctan2(x/.107,-(z+.009)/.131)
            edge = 1.629-.031*(1-cos(a))-.009*sin(a)**4-.003*sin(a+.7)
            factor = 1-.143*m.smooth(edge-.012,edge+.014,y)
            mesh.pos[i] = np.array([x*factor,y,(z+.009)*factor-.009])
    if detail==2:
        heads._tangents(mesh)
    return mesh
