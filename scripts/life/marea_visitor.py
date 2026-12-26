"""Marea's boardwalk visitor. Portrait and hat dimensions are millimetres
from the eye line. The summer clothes use the shared metre-scale walking rig.
"""
from math import cos, exp, pi, sin, tau

import numpy as np

import make_walker_models as m
import marea_leads as lead
import marea_portraits as heads
from marea_mariner import _front
from marea_street import _cut, _neckline, _power


WARDROBE = ("19747a", "f5ecd8", "b8d5a5", "d7b87d", "a7784b", "985538", "47342b", "254454")
BLACK, CREAM, GOLD, LEATHER, MARINE = 21, 22, 23, 24, 30


def _portrait(mesh, detail):
    """Keep the original eye and mouth seals. Broaden the neck and jowls,
    lift the round tip of the nose and turn out the cheek on either side
    of the smile. Transport the smoothed normals with the same deformation.
    """
    if detail:
        # Remove Bay's single hoop. The rest of the ear follows the jaw.
        index = np.asarray(mesh.index).reshape(-1,3)
        slots = (np.asarray(mesh.uv)[:,0]*32).astype(int)
        index = index[slots[index[:,0]]!=GOLD]
        keep, remap = np.unique(index.ravel(), return_inverse=True)
        mesh.index[:] = remap.ravel().tolist()
        for data in (mesh.pos, mesh.normal, mesh.uv, mesh.rig):
            data[:] = [data[i] for i in keep]

    def warp(points):
        x,y,z = points.T
        w = abs(x)
        def pad(a,b,rx,ry):
            return np.exp(-((w-a)/rx)**2-((y-b)/ry)**2)
        def fade(t):
            t = np.clip(t,0,1)
            return t*t*(3-2*t)
        front = fade((-z-14)/57)
        jaw = pad(55,-77,43,33)
        chin = pad(26,-101,42,21)
        cheek = pad(51,-41,28,30)
        tip = pad(0,-36,21,15)
        fold = pad(24-.49*(y+43),-55,5.6,15)
        brow = pad(25,21,30,15)
        eye = fade((np.hypot((w-35)/22,y/10)-1.04)/.65)
        mouth = fade(np.maximum((abs(y+64)-11)/7,(w-30)/10))
        throat = fade((y+182)/38)*fade((-y-62)/54)*fade((z+92)/40)
        dx = x*(.17*jaw+.061*cheek+.125*chin+.235*tip*front+.23*throat)
        dy = -3.1*jaw-1.6*chin+front*(2.5*tip+1.6*cheek+2*brow)
        dz = front*(-9.1*cheek+3.1*fold-3.8*tip+3.3*pad(0,-14,11,13)
                    +2.6*chin-2.9*brow-5.3*pad(46,-63,15,12))+.17*throat*(z+13)
        return points+np.column_stack((dx,dy,dz))*(eye*mouth*fade((y+166)/24))[:,None]

    p = np.asarray(mesh.pos)*1000-[0,heads.EYES_MM,0]
    jac = np.stack([warp(p+delta)-warp(p-delta) for delta in np.eye(3)*.5],axis=1)
    normal = np.linalg.solve(jac,np.asarray(mesh.normal)[:,:,None])[:,:,0]
    mesh.normal[:] = normal/np.linalg.norm(normal,axis=1,keepdims=True)
    shape = heads._metres(warp(p))
    shape[p[:,1]<=-166] = np.asarray(mesh.pos)[p[:,1]<=-166]
    mesh.pos[:] = shape
    if detail==2:
        index = np.asarray(mesh.index).reshape(-1,3)
        slots = (np.asarray(mesh.uv)[:,0]*32).astype(int)
        cheek = _front(mesh,index[slots[index[:,0]]==m.SKIN])
        for s in (-1,1):
            for trace in [[(23,-42,.07),(28,-47,.63),(34,-56,.86),(37,-65,.51),(38,-70,.06)],
                          [(31,-66,.07),(33,-69,.48),(34,-74,.06)],
                          [(58,-15,.08),(64,-17,.40),(69,-21,.08)]]:
                heads._stripe(mesh,cheek,[(s*x,y,w) for x,y,w in trace],m.SKIN,.85,.61)
            for i in range(5):
                x = s*(46+14*cos(i*2.7+.3*s))
                heads._disc(mesh,cheek,x,-33+6*sin(8*i+s),1.2,.9,m.SKIN,.67,4,.65)


def _aviators(mesh, detail):
    """Curved marine lenses, deep amber hinges and a fine double bridge."""
    n = (8,12,20)[detail]
    for s in (-1,1):
        def shape(a,r=1):
            u,v = _power(cos(a),.83)*r,_power(sin(a),.78)*r
            x = 43+32*u+3*v
            y = -4+22*v+4*u*(1-v)
            return s*x,y,-140+.00395*x*x-.095*y+.0045*(y+4)**2
        angles = np.arange(n)*tau/n
        # Build the lens in two rings with a gently convex centre.
        rings = [[shape(a,r) for a in angles] for r in (.53,1)]
        start = len(mesh.pos)
        mesh.patch(heads._metres(rings),MARINE,heads.JOINT,
                   lambda i,p:.34+.66*m.smooth(1.562,1.589,p[1]),True,s>0)
        for j in range(1,n-1):
            mesh.index.extend((start,start+j+1,start+j) if s>0 else (start,start+j,start+j+1))
        # A passer-by also sees the inside of the shades past each temple.
        mesh.patch(heads._metres(rings)+(0,0,.00048),MARINE,heads.JOINT,.46,True,s<0)
        start = len(mesh.pos)-2*n
        for j in range(1,n-1):
            mesh.index.extend((start,start+j,start+j+1) if s>0 else (start,start+j+1,start+j))
        temple = [shape(.38),(s*85,9,-98),(s*91,7,-46),(s*92,5,-12),(s*92,-7,4)]
        if not detail:
            mesh.patch(heads._metres([np.asarray(temple[0:4:3])+(0,u,0) for u in (-3,3)]),
                       BLACK,heads.JOINT,reverse=s<0)
            continue
        outline = rings[-1]+[rings[-1][0]]
        heads._stroke(mesh,outline,[1.55+1.6*m.smooth(0,12,y) for _,y,_ in outline],
                      BLACK,5 if detail==2 else 3)
        heads._stroke(mesh,temple,[3.8,4.2,3.8,3,2],BLACK,6 if detail==2 else 3)
        if detail==2:
            # A metal eye wire follows the lower half of the acetate rim.
            wire = [np.array(shape(a))+(0,0,-1.45) for a in angles[n//2:]]
            heads._stroke(mesh,wire,[.74]*len(wire),GOLD,4)
            heads._egg(mesh,(s*74,9,-121),(3.1,1.6,1.6),GOLD,6,4)
            heads._stroke(mesh,[(s*82,10,-108),(s*86,10,-99),(s*89,9,-87)],[1.5,1.6,1.3],GOLD,5)
    if detail:
        heads._stroke(mesh,[(-13,4,-138),(0,7,-140),(13,4,-138)],[2.2,2.1,2.2],GOLD,5)
        heads._stroke(mesh,[(-23,15,-139),(0,16,-141),(23,15,-139)],[1.7,1.6,1.7],GOLD,5)
    else:
        mesh.patch(heads._metres([[(-15,y,-139),(15,y,-139)] for y in (4,8)]),GOLD,heads.JOINT)


def _nape(mesh, detail):
    """A receding crown leaves silver at the temples and a short combed nape."""
    angles = np.linspace(.92,tau-.92,(13,15,29)[detail])
    levels = ((0,.45,1),(0,.48,1),(0,.24,.50,.75,.93,1))[detail]
    def curl(a,t,lift=0):
        x,c = sin(a),cos(a)
        edge = -76+98*m.smooth(-.69,.32,c)-42*exp(-((c-.26)/.132)**2)
        y = (1-t)*(65+12*c)+t*(edge+4*sin(9*a+1))
        r = 1-.22*m.smooth(-20,-79,y)-.1*m.smooth(.90,1,t)
        r *= 1+.014*cos(14*a-4*t)-.086*m.smooth(.3,.60,c)*m.smooth(8,41,y)
        if not detail:
            r += .052
        return ((93*r+lift)*x,y,-10-(117*r+lift)*c)
    rows = [[curl(a,t) for a in angles] for t in levels]
    mesh.patch(heads._metres(rows),heads.ROOT,heads.JOINT,reverse=True)
    if detail!=2:
        return
    heads._surface_uv(mesh,[((a-.92)/(tau-1.84),t) for t in levels for a in angles])
    for s in (-1,1):
        for i,path in enumerate([
                [(78,61,-56,3),(79,38,-56,11),(86,13,-44,14),(87,-7,-37,9),(83,-30,-30,.7)],
                [(84,54,-38,3),(90,33,-29,11),(92,20,-11,11),(90,10,7,9),(88,-2,16,.6)],
                [(83,45,-1,8),(89,25,11,15),(91,4,22,12),(86,-18,22,8),(85,-29,12,1)]]):
            heads._lock(mesh,[(s*x,y,z,w) for x,y,z,w in path],detail,
                        .90+.09*cos(i+s),flat=.42,smooth=True,accent=True)
        for i in range(5):
            a = 1.93+.269*i
            guide = []
            for t in [0,.29,.55,.81,1.04]:
                x,y,z = curl(a+.095*sin(pi*t+.5)+.028*s,t,2.4+5*sin(pi*t))
                guide.append((s*x,y,z,1.1+15*max(0,sin(pi*t))))
            heads._lock(mesh,guide,detail,.92+.08*sin(i*3+s),flat=.41)


def _panama(mesh, detail):
    """Turned brim and pinched straw crown. The navy ribbon is part of the
    crown profile. Keep the wide silhouette and ribbon even across the quay.
    """
    n = (12,20,36)[detail]
    angles = np.arange(n)*tau/n
    def hat(a,y,w,d):
        x,c = sin(a),cos(a)
        tilt = min(1,w/76)
        pinch = m.smooth(25,76,w)*m.smooth(95,158,y)*exp(-((abs(x)-.54)/.25)**2)*max(0,c)
        arch = (8.5*c-5*x)*tilt+1.6*sin(3*a)*tilt
        top = m.smooth(120,165,y)
        return ((w-16*pinch)*x-4*top, y+arch-8*pinch+13*top, -10-(d-19*pinch)*c+4*top)
    def weave(rows,slot,shade=1):
        mesh.patch(heads._metres([[hat(a,*row) for a in angles] for row in rows]),
                   slot,heads.JOINT,shade,wrap=True)
    band = [(52,102,128),(54,104,130),(58,105,130),(76,103,128),(83,103,128),(85,101,126)]
    weave(_cut(band,detail,[0,1,4,5],[0,5]),MARINE,.94)
    crown = [band[-1],(88,100,125),(130,97,122),(151,95,119),(161,92,115),
             (166,85,107),(166,78,100),(162,71,91),(153,62,75),(145,42,52),(144,14,22)]
    weave(_cut(crown,detail,[0,3,5,8,10],[0,5,10]),m.PANTS)
    end = len(mesh.pos)-n
    for i in range(1,n-1):
        mesh.index.extend((end,end+i+1,end+i))

    def brim(a,t,h):
        x,c = sin(a),cos(a)
        r = max(0,t)
        y = 52+h+8.5*c-5*x+1.6*sin(3*a)
        y += r*(11*x*x-14*max(c,0)**3+7*max(-c,0)-2*x)+r*r*(6*x*x+2*sin(4*a))
        return (x*(102+58*t),y,-10-c*(128+57*t))
    # Leave an inward return under the crown to catch the back of the head.
    rows = [(-.56,-6),(.00,-6),(.52,-6),(.93,-6),(1,-5),(1.025,-2.5),
            (1,0),(.93,0),(.52,0),(.0,0)]
    rows = _cut(rows,detail,[0,2,4,6,8,9],[0,4,6,9])
    points = heads._metres([[brim(a,*row) for a in angles] for row in rows])
    if detail:
        mesh.patch(points,m.PANTS,heads.JOINT,lambda i,p:.63+.37*m.smooth(-6,-1,rows[i//n][1]),wrap=True)
    else:
        for j in range(3):
            mesh.patch(points[j:j+2],m.PANTS,heads.JOINT,.67 if not j else 1,wrap=True)
    if detail==2:
        for y,w,d in [(58,105.5,130.7),(76,103.7,128.8)]:
            weave([(y,w,d),(y+1.8,w,d)],m.PANTS,.86)
        # A pressed edge traces the slight upward roll over either ear.
        mesh.patch(heads._metres([[brim(a,t,.66) for a in angles] for t in (.91,.865)]),
                   m.THREAD,heads.JOINT,.93,wrap=True)
        # The folded end overlaps the ribbon near the left temple.
        fold = [[hat(a,y,104+h,130+h) for a,h in [(1.02,0),(1.04,3),(1.16,4),
                 (1.3,1),(1.48,5),(1.58,4),(1.60,0)]] for y in (56,66,79)]
        mesh.patch(heads._metres(fold),MARINE,heads.JOINT)
        lead._stud(mesh,heads._metres(hat(1.31,67,108,134)),.0055,GOLD,heads.JOINT,(1,0,-.18),8)


def hair(detail):
    mesh = m.Mesh(m.PREFIX[detail]+"Hair15")
    _nape(mesh,detail)
    _panama(mesh,detail)
    if detail==2:
        heads._tangents(mesh)
    return mesh


def _shirt(mesh, detail):
    """The loose shirt and the fitted vest share the same belly profile.
    Stop the vest inside the open fronts instead of building a second back.
    """
    profile = [
        (.830,.010,.221,.173,.657),(.846,.010,.222,.174,.652),
        (.898,.005,.223,.181,.613),(.943,-.008,.220,.185,.580),
        (.983,-.022,.216,.188,.531),(1.025,-.037,.214,.191,.47),
        (1.078,-.041,.213,.195,.43),(1.136,-.036,.208,.188,.42),
        (1.199,-.026,.208,.180,.414),(1.254,-.014,.210,.172,.403),
        (1.306,-.003,.210,.146,.414),(1.343,.001,.205,.127,.459),
        (1.373,.003,.198,.107,.55),(1.391,.003,.164,.094,.66),
        (1.410,.003,.112,.081,.95),(1.429,.001,.063,.056,1.34)]
    shape = lead._curve(profile)
    def surface(y,a,lift=0,inner=False):
        z,w,d,gap = shape(y)
        s,c = sin(a),cos(a)
        if inner:
            rib = exp(-((y-.933)/.052)**2)
            fold = -.021+.004*sin(88*y-4*a)*rib+.0021*cos(9*a+28*y)
            return np.array([(w+fold+lift)*s,y+.004*rib*sin(5*a+2),z-(d+fold+lift)*c])
        drape = m.smooth(1.235,.861,y)
        fold = drape*(.0075*sin(9*a-2*y)+.004*cos(15*a+10*y))
        fold += .004*sin(5*a+45*y)*s**4*exp(-((y-1.157)/.112)**2)
        fold += .005*sin(15*a+9*y)*m.smooth(.90,.23,c)*m.smooth(1.393,1.14,y)
        lip = m.smooth(.965,.830,y)*(.017*abs(s)**6+.008*sin(3*a+.6)+.012*c)
        return np.array([(w+lift+fold)*s,y+lip,z-(d+lift+fold)*c])
    levels = _cut([r[0] for r in profile],detail,
                  [0,2,4,6,8,9,10,12,13,14,15],[0,3,6,8,10,12,15])
    n = (11,17,29)[detail]
    cloth = [[surface(y,a) for a in np.linspace(shape(y)[3],tau-shape(y)[3],n)]
             for y in levels]
    holes = lead._armholes(mesh,cloth,levels,m.TOP,lead._torso,1,max(1,detail),underarm=1.199)
    angles = np.linspace(-1.07,1.07,(7,9,15)[detail])
    under = _cut([.887,.930,.960,.983,1.025,1.078,1.136,1.199,1.254,1.298],
                 detail,[0,2,4,5,7,9],[0,3,5,8])
    vest = [[surface(y,a,inner=True) for a in angles] for y in under]
    rim = [surface(1.333+.051*sin(a)**2,a,inner=True) for a in angles]
    vest.append([p-[0,.013,-.001] for p in rim])
    mesh.patch(vest,m.UNDER,lead._torso)
    binding = [vest[-1],[p+[0,-.010,-.003] for p in rim],
               [p+[0,0,-.003] for p in rim],rim]
    mesh.patch(binding if detail else binding[::3],m.UNDER,lead._torso,.89)
    _neckline(mesh,rim,detail)
    # A facing runs behind the open collar. It must still hide the far
    # shoulder from a three-quarter view as the neck turns away.
    for side in (-1,1):
        lining = [[(.038,1.376,-.027),(.113,1.378,-.026)],
                  [(.045,1.412,-.017),(.096,1.406,-.028)],
                  [(.055,1.439,-.012),(.080,1.433,-.015)]]
        mesh.patch(np.asarray(lining)*(side,1,1),m.TOP,lead._torso,.58,reverse=side<0)
    if not detail:
        mesh.profile([(1.387,0,0,.097,.083),(1.437,0,0,.079,.068),(1.413,0,0,.056,.049)],
                     m.TOP,lead._torso,8,opening=lambda y:.77)
        for side in (-1,1):
            leaf = [[(.070,1.331,-.131),(.137,1.307,-.125)],
                    [(.056,1.382,-.098),(.139,1.374,-.075)],
                    [(.061,1.429,-.045),(.090,1.422,.016)]]
            mesh.patch(np.asarray(leaf)*(side,1,1),m.TOP,lead._torso,.89,reverse=side<0)
        return holes
    # Turn the fronts in towards the lining, leaving one face for the
    # buttonholes and the opposite face for the coconut shell buttons.
    for side in (-1,1):
        piping = []
        for y in levels:
            gap = shape(y)[3]
            piping.append([surface(y,side*(gap+a),h) for a,h in [
                (.065,-.028),(-.012,-.005),(-.01,.003),(.061,.005),(.122,.003)]])
        mesh.patch(piping if detail==2 else np.asarray(piping)[:,::2],
                   m.TOP,lead._torso,.89,reverse=side<0)
        if detail==2:
            for y in (.918,1.006,1.094,1.181,1.267):
                a = shape(y)[3]+.056
                p = surface(y,side*a,.0055)
                if side<0:
                    axis = np.array([side*sin(a),0,-cos(a)])
                    lead._stud(mesh,p,.0076,m.PANTS,lead._torso,axis,8)
                    lead._stud(mesh,p+axis*.0031,.0024,LEATHER,lead._torso,axis,5)
                else:
                    lead._seam(mesh,[p+(0,t,0) for t in (-.007,.007)],.00135,MARINE,lead._torso)
        collar = np.array([
            [[80,1332,-133],[103,1324,-133],[137,1310,-124]],
            [[63,1358,-119],[105,1350,-118],[148,1346,-102]],
            [[61,1384,-92],[102,1380,-95],[141,1376,-71]],
            [[61,1410,-67],[89,1408,-63],[119,1399,-29]],
            [[69,1431,-45],[86,1430,-27],[95,1422,23]],
            [[76,1440,-18],[82,1439,7],[86,1432,41]]],dtype=float)
        collar[:,:,1] += side*np.linspace(4,0,len(collar))[:,None]
        lead._turned_panel(mesh,collar*(.001*side,.001,.001),side,detail,True,m.TOP)

    mesh.profile([(1.387,0,0,.097,.083),(1.428,0,0,.084,.072),
                  (1.442,0,0,.077,.068),(1.425,0,0,.069,.061),(1.397,0,0,.053,.047)],
                 m.TOP,lead._torso,18 if detail==2 else 10,opening=lambda y:.77)
    if detail==2:
        mesh.patch([[p*(.93,1,.91)+(0,.014,0) for p in cloth[0]],cloth[0]],
                   m.TOP,lead._torso,.56)
        lead._pocket(mesh,surface,1.134,1.25,.601,1.126,1,
                     m.TOP,MARINE,lead._torso,detail,lift=.009)
        lead._seam(mesh,[surface(1.318+.017*cos(2*a),a,.002) for a in np.linspace(2.07,4.21,15)],
                   .0013,MARINE,lead._torso)
    return holes


def _watch(mesh, detail):
    wrist = m.skin(6)
    strap = [(.900,.309,-.024,.028,.030),(.902,.309,-.024,.034,.036),
             (.924,.307,-.021,.035,.037),(.926,.307,-.021,.029,.031)]
    mesh.profile(strap if detail==2 else strap[1:3],LEATHER,wrist,14 if detail==2 else 8)
    axis = m.norm(np.array([1.,.08,-.29]))
    centre = np.array([.340,.913,-.032])
    lead._stud(mesh,centre,.021,GOLD,wrist,axis,15 if detail==2 else 7)
    if detail==2:
        dial = centre+axis*.0086
        lead._stud(mesh,dial,.016,MARINE,wrist,axis,12)
        noon = m.norm(np.cross(axis,[0,0,-1]))
        three = np.cross(axis,noon)
        pivot = dial+axis*.0071
        for angle,length in [(.69,.013),(-.98,.009)]:
            path = [pivot,pivot+length*(noon*cos(angle)+three*sin(angle))]
            lead._seam(mesh,path,.0011,CREAM,wrist)


def _arm(mesh, side, detail, hole):
    def bones(p):
        return m.arm_skin(side,p[1])
    # Carry the fullness out past the hem. The elbow keeps the original
    # joint, with a shallower inside crease and a pad over the olecranon.
    stations = [(.894,.310,-.024,.026,.029),(.929,.307,-.019,.032,.034),
                (.969,.304,-.010,.038,.040),(1.014,.299,-.001,.045,.047),
                (1.056,.293,.007,.051,.052),(1.082,.290,.011,.052,.054),
                (1.106,.286,.012,.049,.051),(1.124,.283,.010,.048,.051),
                (1.143,.281,.008,.052,.056),(1.168,.277,.004,.058,.063),
                (1.210,.274,.002,.062,.069)]
    def bend(p,a,i):
        x,y,z = p
        hinge = exp(-((y-1.123)/.022)**2)
        return x,y-.006*hinge*cos(a),z+.007*hinge*max(0,-cos(a))**4
    wrist = len(mesh.pos)
    count = (6,8,16)[detail]
    mesh.profile([(y,x*side,z,w,d) for y,x,z,w,d in _cut(
        stations,detail,[0,1,3,5,7,9,10],[0,2,5,10])],m.SKIN,bones,count,bend)

    def ring(y,x,z,w,d):
        row = []
        for a in np.linspace(-pi/2,1.5*pi,len(hole),endpoint=False):
            inner = max(0,-sin(a))**3
            height = y+.014*sin(a)-.006*cos(a+.2*side)+.004*sin(3*a+side+43*y)+.014*inner
            fold = .003*sin(4*a+side+7*y)+.002*cos(6*a-13*y)
            row.append([side*(x+(w+fold-.008*inner)*sin(a)),height,z-(d+fold)*cos(a)])
        return row
    cuff = [(1.153,.280,.008,.040,.045),(1.144,.280,.008,.077,.081),
            (1.150,.280,.008,.080,.086),(1.161,.279,.007,.081,.087),
            (1.173,.276,.006,.080,.088),(1.179,.274,.005,.076,.085)]
    roll = [ring(*r) for r in _cut(cuff,detail,[0,1,2,4,5],[1,5])]
    mesh.patch(roll,m.TOP,bones,.90,True,side<0)
    lead._set_in_sleeve(mesh,side,[roll[-1]],hole,m.TOP,bones,detail,1.25)
    if detail==2:
        mesh.patch([ring(y,.279,.007,.082,.088) for y in (1.154,1.156)],
                   MARINE,bones,.7,True,side<0)
    start = len(mesh.pos)
    if detail==1:
        palm = [(.740,.260,-.022,.008,.025),(.759,.272,-.021,.015,.037),
                (.804,.285,-.025,.018,.042),(.839,.286,-.028,.023,.041),
                (.894,.286,-.024,.025,.029)]
        mesh.profile([(y,x*side,z,w,d) for y,x,z,w,d in palm],m.SKIN,bones,8)
        mesh.stroke([(side*x,y,z) for x,y,z in [(.280,.853,-.044),(.274,.838,-.066),
                    (.263,.814,-.075),(.254,.804,-.074)]],[.015,.014,.010,.004],m.SKIN,bones,1,5)
    else:
        lead._hand(mesh,"bay",side,detail)
    for p in mesh.pos[start:]:
        p[0] += .024*side
    palm_top = start+(3,4,6)[detail]*count
    for i in range(count):
        j,k = wrist+i,palm_top+i
        mesh.pos[j] = mesh.pos[k]
        mesh.normal[j] = mesh.normal[k] = m.norm(mesh.normal[j]+mesh.normal[k])
    if side>0 and detail:
        _watch(mesh,detail)


def _shorts(mesh, side, detail):
    """Two separate trouser legs below the fork, a continuous seat above it.
    Grade the central seam onto the pelvis before the thighs swing apart.
    """
    def bones(p):
        x,y,z = p
        inside = m.smooth(.080,.012,abs(x))*m.smooth(.718,.790,y)
        return m.skin(7 if side<0 else 10,m.PELVIS,m.smooth(.781,.949,y)+inside)
    stations = [(.568,.195,.107,-.010,0),(.574,.199,.110,-.010,0),
                (.598,.199,.110,-.008,0),(.604,.195,.105,-.008,0),
                (.652,.196,.111,-.002,0),(.702,.202,.116,.001,0),
                (.742,.205,.120,.002,0),(.776,.206,.122,.003,0),
                (.805,.208,.130,.007,.32),(.844,.210,.151,.009,.90),
                (.875,.209,.154,.009,1),(.917,.207,.158,.005,1),
                (.961,.195,.140,-.007,1)]
    shape = lead._curve(stations)
    def surface(y,a,lift=0):
        w,d,z,seat = shape(y)
        s,c = sin(a),cos(a)
        b = a*.5+pi*.25
        drape = m.smooth(.818,.654,y)
        rise = drape*(.009*s+.006*c+.003*cos(3*a+side))
        fold = drape*(.003*cos(5*a+11*y+side)+.003*sin(4*a-22*y))*m.smooth(-1,-.28,s)
        inner = .009*m.smooth(.79,.652,y)
        width = inner+.5*(1+s)*(w-inner)
        u = width*(1-seat)+w*sin(b)*seat
        v = d*(c*(1-seat)+cos(b)*seat)
        return np.array([side*(u+(fold+lift)*s),y+rise,z-v-(fold+lift)*c])
    levels = _cut([r[0] for r in stations],detail,[0,2,4,6,7,8,9,10,12],[0,4,7,9,12])
    angles = np.linspace(-pi/2,1.5*pi,(9,13,19)[detail])
    panels = [[surface(y,a) for a in angles] for y in levels]
    mesh.patch(panels,m.PANTS,bones,lambda i,p:.84+.16*m.smooth(.564,.594,p[1]),reverse=side<0)
    lining = np.array(panels[0])*(.63,1,.65)+[side*.037,.010,0]
    mesh.patch([lining,panels[0]],m.PANTS,bones,.51,reverse=side<0)
    if detail:
        lead._pocket(mesh,surface,.651,.781,1.03,2.13,side,m.PANTS,m.THREAD,bones,detail,
                     flap=True,lift=.0095)
        if detail==2:
            mesh.patch([[surface(y,a,.0014) for a in angles] for y in (.591,.593)],
                       m.THREAD,bones,.78,reverse=side<0)
            path = [[surface(.772+t*.060,.51+.77*t+edge,.0017) for edge in (-.032,.032)]
                    for t in np.linspace(0,1,7)]
            mesh.patch(path,m.THREAD,bones,.83,reverse=side<0)


def _leg(mesh, side, detail):
    """An uninterrupted skin run from the instep through the ankle and knee."""
    def bones(p):
        if p[1]<.175:
            ankle = 9 if side<0 else 12
            return m.skin(ankle,ankle-1,m.smooth(.091,.165,p[1]))
        return m.leg_skin(side,p[1])
    profile = [(.026,.093,-.020,.048,.118),(.042,.093,-.021,.053,.121),
               (.056,.093,-.019,.053,.117),(.068,.093,-.010,.050,.100),
               (.086,.091,.005,.044,.078),(.103,.090,.016,.039,.056),
               (.123,.090,.017,.036,.044),(.156,.091,.014,.033,.039),
               (.195,.091,.011,.036,.041),(.245,.092,.012,.043,.046),
               (.305,.093,.017,.056,.060),(.355,.094,.015,.062,.066),
               (.391,.094,.006,.061,.063),(.431,.094,-.006,.056,.056),
               (.461,.095,-.014,.055,.055),(.483,.095,-.021,.059,.059),
               (.500,.095,-.022,.060,.060),(.523,.095,-.017,.059,.059),
               (.547,.095,-.014,.064,.066),(.580,.096,-.009,.070,.075),
               (.629,.097,-.003,.078,.084)]
    levels = _cut(profile,detail,[0,1,3,4,5,7,9,11,13,15,16,18,20],[0,2,4,7,11,13,16,20])
    def anatomy(p,a,i):
        x,y,z = p
        s,c = sin(a)*side,cos(a)
        knee = exp(-((y-.491)/.034)**2)
        ankle = exp(-((y-.104+.012*s)/.015)**2)
        calf = exp(-((y-.35)/.057)**2)
        x += side*(.005*ankle*s**5+.05*max(.0,.018-z)*m.smooth(.113,.06,y))
        if not detail:
            x -= .006*sin(a)*m.smooth(.12,.06,y)
            y -= .012*m.smooth(.101,.071,y)*m.smooth(.02,.05,y)
        y += .012*s*calf-.006*c*knee
        z -= .005*knee*max(c,0)**5+.003*calf*max(c,0)**6
        return x,y,z
    n = (8,10,14)[detail]
    angles = np.arange(n)*tau/n
    mesh.patch([[anatomy((x*side+w*sin(a),y,z-d*cos(a)),a,i) for a in angles]
                for i,(y,x,z,w,d) in enumerate(levels)],m.SKIN,bones,wrap=True)
    if detail==2:
        for i,r in enumerate([.015,.011,.010,.009,.008]):
            x = side*(.064+.019*i)
            z = -.145+.003*i+.0008*i*i
            toe = [(.031,.37),(.036,.84),(.047,1),(.047+.76*r,.72),(.047+.90*r,.19)]
            mesh.profile([(y,x,z,r*w,(.023-.001*i)*w) for y,w in toe],m.SKIN,bones,7,shade=.95)


def _sandals(mesh, side, detail):
    bone = m.skin(9 if side<0 else 12)
    n = (8,12,18)[detail]
    def sole(p,a,i):
        x,y,z = p
        # A broad toe, a cut-away arch, and a rocker at both contact points.
        tip = max(0,-(z+.046)/.130)
        heel = max(0,(z-.021)/.084)
        x = _power(x/.065,.77)*.065*(.94+.10*cos(a))+side*(.090+.049*(.018-z))
        return x,y+.008*tip**4+.0038*heel**4,z
    rows = [(.003,0,-.038,.004,.006),(.003,0,-.038,.058,.132),
            (.008,0,-.038,.065,.139),(.018,0,-.038,.065,.139),
            (.021,0,-.038,.065,.139),(.028,0,-.038,.065,.139),
            (.032,0,-.038,.063,.137),(.032,0,-.038,.046,.104)]
    start = len(mesh.pos)
    mesh.profile(_cut(rows,detail,[0,1,2,5,7],[0,1,6]),m.SOLE,bone,n,sole)
    for i in range(1,n-1):
        mesh.index.extend((start,start+i,start+i+1))
    if detail:
        mesh.profile([(y,0,-.038,.066,.140) for y in (.018,.027)],m.THREAD,bone,n,sole,.84)
    # Turn each leather edge under the broad strap. Both ends bury in the
    # welt rather than floating above the sole when the heel lifts.
    for z,peak,breadth in [(-.096,.086,.019),(-.026,.117,.023)]:
        def band(a,t,h=0):
            rise = max(0,sin(a))**.73
            depth = z+t*breadth+.009*cos(a)
            root = .040 if z<-.06 else .051
            width = root+(.058-root)*m.smooth(.00,.38,rise)
            x = side*(.090+.049*(.018-depth)+(width+h)*cos(a))
            y = .028+(peak-.028+h+.011*t)*rise
            return np.array([x,y,depth])
        edges = [(-.98,-.004),(-1,0),(-.86,.003),(.0,.004),(.88,.003),(1,0),(.98,-.004)]
        edges = _cut(edges,detail,[1,3,5],[1,3,5])
        angles = np.linspace(0,pi,(5,8,13)[detail])
        strap = np.array([[band(a,*e) for a in angles] for e in edges])
        mesh.patch(strap,m.SHOE,bone,reverse=side>0)
        mesh.patch(strap[[0,-1]],m.SHOE,bone,.57,reverse=side<0)
        if detail:
            at = band(.44,.0,.004)
            lead._stud(mesh,at,.007,GOLD,bone,(side,.26,0),7)
            if detail==2:
                for t in (-.77,.77):
                    mesh.patch([[band(a,t+dt,.0038) for a in angles] for dt in (-.032,.032)],
                               m.THREAD,bone,reverse=side>0)
    if detail:
        sling = [(.149,.050,-.033),(.143,.069,.027),(.125,.091,.068),
                 (.090,.097,.077),(.055,.091,.068),(.038,.069,.027),(.034,.050,-.033)]
        mesh.stroke([(side*x,y,z) for x,y,z in sling],[.011]*len(sling),
                    m.SHOE,bone,.91,6 if detail==2 else 4)


def body(mesh, detail):
    _portrait(mesh,detail)
    _aviators(mesh,detail)
    holes = _shirt(mesh,detail)
    for side in (-1,1):
        _arm(mesh,side,detail,holes[side])
        _shorts(mesh,side,detail)
        _leg(mesh,side,detail)
        _sandals(mesh,side,detail)
