"""Marea promenade runner. The visor and tied curls travel with the head.

Garments use the boardwalk rest pose in metres. The portrait library takes
millimetres, relative to the eyes.
"""
from math import cos, exp, pi, sin, tau

import numpy as np

import make_walker_models as m
import marea_leads as lead
import marea_portraits as heads
from marea_street import _cut, _torso_skin


WARDROBE = ("e8695a", "26354b", "fff0d6", "31485b", "709597", "77a393", "f3e5c8", "ffb449")
BLACK, MANGO, STEEL = 21, 30, 31


def _portrait(mesh):
    # High, wide cheekbones, a rounded chin, a low bridge with broad alae
    # and a slightly higher arch on the left. Keep the rig landmarks fixed.
    def sculpt(points):
        x,y,z = points.T
        u = abs(x)
        def pad(a,b,w,h):
            return np.exp(-((u-a)/w)**2-((y-b)/h)**2)
        def soft(t):
            t = np.clip(t,0,1)
            return t*t*(3-2*t)
        cheek = pad(59,-27,24,22)
        jaw = pad(58,-72,27,22)
        chin = pad(14,-99,32,18)
        nose = pad(0,-38,24,15)
        brow = pad(38,24,28,12)
        dx = x*(.066*cheek+.053*jaw-.037*chin+.33*nose)
        dy = 1.8*cheek-1.6*chin-1.7*nose+(2+.042*x)*brow
        dz = (-4.2*cheek+1.9*jaw-2.8*chin+5.2*pad(0,-12,14,24)
              +2.6*nose-2.9*pad(18,-38,8,11)-2*brow)
        face = soft((-z-15)/46)*soft((y+125)/13)
        eyes = soft((np.maximum(abs(y),u-46)-9)/11)
        mouth = soft((np.maximum(abs(y+64),u-21)-11)/7)
        return points+np.column_stack((dx,dy,dz))*(face*eyes*mouth)[:,None]

    p = np.asarray(mesh.pos)*1000-[0,heads.EYES_MM,0]
    jac = np.stack([sculpt(p+v)-sculpt(p-v) for v in np.eye(3)*.5],axis=1)
    normal = np.linalg.solve(jac,np.asarray(mesh.normal)[:,:,None])[:,:,0]
    mesh.normal[:] = normal/np.linalg.norm(normal,axis=1,keepdims=True)
    mesh.pos[:] = heads._metres(sculpt(p))


def _wing(mesh, point, bones, detail):
    """Two tapering strokes under a rising sun. Shared by jacket and visor."""
    for i in range(2 if detail==2 else 1):
        mesh.patch([[point(x,y+s*r-.46*i) for x,y,r in
                     [(-1,-.04,.04),(-.28,-.24,.18),(.30,.12,.17),(1,.49,.032)]]
                    for s in (-1,1)],m.UNDER if not i else m.TOP,bones)
    if detail==2:
        mesh.patch([[point(-.48+s*r,y) for s in (-1,1)]
                    for y,r in [(.04,.31),(.26,.26),(.38,.095)]],MANGO,bones)


def _shell(mesh, detail):
    # Light blouson held above the running belt by elastic. The yoke rises
    # towards the underarm, leaving the central zipper on a straight grain.
    stations = [
        (1.025,.154,.118,.004),(1.043,.156,.118,.004),(1.051,.169,.128,.004),
        (1.067,.172,.132,.003),(1.084,.164,.123,.003),(1.117,.157,.119,.001),
        (1.153,.155,.122,-.003),(1.164,.157,.125,-.005),(1.185,.161,.132,-.008),
        (1.207,.167,.139,-.010),(1.246,.173,.144,-.015),(1.283,.174,.137,-.011),
        (1.318,.177,.118,-.006),(1.345,.178,.105,-.002),(1.373,.173,.094,0),
        (1.391,.143,.086,.001),(1.404,.100,.080,0),(1.416,.056,.052,0)]
    shape = lead._curve(stations)
    def cloth(y,a,lift=0):
        w,d,z = shape(y)
        s,c = sin(a),cos(a)
        flank = abs(s)**1.39
        gather = exp(-((y-1.079)/.066)**2)
        fold = (.005*cos(11*a+.69)+.004*sin(7*a+19*y))*gather
        fold += flank*.006*sin(68*y+4*c+s)*exp(-((y-1.154)/.118)**2)
        fold -= .005*max(0,c)**24*exp(-((y-1.245)/.058)**2)
        chevron = .041*flank*exp(-((y-1.173)/.078)**2)
        drop = .027*max(0,c)**2*m.smooth(1.34,1.416,y)
        drop += .009*flank*exp(-((y-1.371)/.033)**2)
        rise = chevron+.006*sin(3*a+.4)*gather-drop
        return np.array([(w+fold+lift)*s,y+rise,z-(d+fold+lift)*c])

    n = (12,20,32)[detail]
    angles = np.arange(n)*tau/n
    levels = _cut([r[0] for r in stations],detail,[0,1,3,5,6,8,9,10,12,14,16,17],
                  [0,3,6,8,10,14,17])
    shell = np.array([[cloth(y,a) for a in angles] for y in levels])
    # The panels meet at common sections. No second coat under the stripes.
    i = levels.index(1.185)
    hem = int(detail>0)
    waist = levels.index(1.153)
    if hem:
        mesh.patch(shell[:2],m.UNDER,_torso_skin,wrap=True)
    mesh.patch(shell[hem:waist+1],m.TOP,_torso_skin,wrap=True)
    if detail==2:
        mesh.patch(shell[waist:waist+2],MANGO,_torso_skin,wrap=True)
        waist += 1
    mesh.patch(shell[waist:i+1],m.UNDER,_torso_skin,wrap=True)
    holes = lead._armholes(mesh,shell[i:],levels[i:],m.TRIM,_torso_skin,.98,detail,
                           wrap=True,underarm=1.207)
    # Turn under the hem and continue to the hidden waistband.
    if detail:
        mesh.patch([shell[0]*(.89,1,.86)+(0,.012,0),shell[0]],m.UNDER,_torso_skin,.59,True)
    def collar(a,t,h=0):
        c,s = cos(a),sin(a)
        front = max(0,c)**2
        r = 1+.032*sin(4*a+2*t)
        return np.array([s*((.095-.014*t)*r+h),1.393+.051*t-.034*front+.002*sin(a),
                         -.003-c*((.086-.011*t)*r+h)])
    ring = _cut([(0,-.013),(.11,0),(.71,0),(.93,.003),(1,.001),
                 (.99,-.005),(.9,-.009),(.14,-.013)],detail,[0,1,4,5,7],[0,4,7])
    band = [[collar(a,t,h) for a in angles] for t,h in ring]
    k = ring.index((1,.001))
    mesh.patch(band[:k+1],m.TOP,_torso_skin,wrap=True)
    mesh.patch(band[k:],m.UNDER,_torso_skin,.75,True)
    if detail==2:
        mesh.patch([[collar(a,t,.0022) for a in angles] for t in (.63,.683)],
                   m.TRIM,_torso_skin,.90,True)
    # Woven storm flap with a narrow metal slider and short pull tab.
    path = [cloth(y,0,.0027) for y in levels if y<=1.345]
    path += [collar(0,t,.004) for t in (.18,.64,.91)]
    mesh.patch([[p+[x,0,0] for x in (-.007,.007)] for p in path],m.UNDER,_torso_skin)
    if detail:
        lead._seam(mesh,path,.0021,STEEL,_torso_skin)
        p = path[-1]+[0,0,-.003]
        lead._stud(mesh,p,.007,STEEL,_torso_skin,n=7)
        mesh.patch([[p+[x+t*.006,-.039*t,-.002-.014*t] for x in (-.005,.005)]
                    for t in (1,.64,0)],MANGO,_torso_skin)
        if detail==2:
            lead._seam(mesh,[p+[0,.003,0],p+[0,0,-.006],p+[.001,-.008,-.006]],
                       .0022,STEEL,_torso_skin)
        for side in (-1,1):
            pocket = [cloth(1.063+t*.108,side*(.98-.40*t),.0037) for t in np.linspace(0,1,6)]
            lead._seam(mesh,pocket,.0037,m.UNDER,_torso_skin)
            if detail==2:
                lead._stud(mesh,pocket[-1],.005,MANGO,_torso_skin,(side*.55,0,-.84),6)
        _wing(mesh,lambda x,y:cloth(1.295+.030*y,.532+.223*x,.0035),_torso_skin,detail)
    return holes


def _arm(mesh, side, detail, hole):
    def bones(p):
        return m.arm_skin(side,p[1])
    # Leave the wrist exposed. Use a single knuckle section at street LOD.
    start = len(mesh.pos)
    if detail==1:
        hand = m.skin(4 if side<0 else 6)
        palm = [(.745,.260,-.023,.008,.021),(.765,.274,-.024,.014,.036),
                (.803,.285,-.025,.018,.041),(.844,.286,-.028,.022,.039),(.893,.286,-.024,.023,.027)]
        mesh.profile([(y,x*side,z,w,d) for y,x,z,w,d in palm],m.SKIN,hand,8)
        mesh.stroke([(side*x,y,z) for x,y,z in [(.280,.853,-.044),(.274,.838,-.066),
                    (.263,.814,-.075),(.254,.804,-.074)]],[.015,.014,.010,.004],m.SKIN,hand,1,5)
    else:
        lead._hand(mesh,"lea",side,detail)
    count = (6,8,16)[detail]
    top = start+(3,4,6)[detail]*count
    arm = [(.893,.286,-.024,.023,.026),(.922,.282,-.020,.025,.029),
           (.951,.278,-.014,.028,.032),(.979,.275,-.009,.030,.034)]
    start = len(mesh.pos)
    mesh.profile([(y,side*x,z,w,d) for y,x,z,w,d in _cut(arm,detail,[0,1,3],[0,3])],
                 m.SKIN,bones,count)
    for j in range(count):
        mesh.pos[start+j] = mesh.pos[top+j]
        mesh.normal[top+j] = mesh.normal[start+j] = m.norm(mesh.normal[top+j]+mesh.normal[start+j])

    sleeve = [(.974,.276,-.010,.018),(.963,.276,-.010,.035),(.968,.276,-.010,.038),
              (.992,.273,-.006,.040),(1.001,.272,-.004,.054),(1.014,.270,-.002,.058),
              (1.031,.268,.002,.052),(1.048,.266,.003,.060),(1.079,.262,.007,.063),
              (1.107,.257,.012,.055),(1.124,.253,.010,.056),(1.145,.251,.008,.058),
              (1.162,.247,.006,.060),(1.179,.245,.004,.061)]
    if not detail:
        sleeve += [(1.295,.210,.001,.067),(1.365,.179,.000,.062),(1.38,.150,0,.022)]
    n = len(hole) if detail else 6
    def cuff(y,x,z,r):
        row = []
        for a in np.linspace(-pi/2,1.5*pi,n,endpoint=False):
            s,c = sin(a),cos(a)
            gather = m.smooth(.99,1.035,y)*m.smooth(1.30,1.14,y)
            dr = (.005*cos(6*a+8*y)+.005*sin(77*y+3*s+side))*gather
            lift = (.023*s-.004*c)*m.smooth(1.04,1.166,y)*m.smooth(1.295,1.180,y)
            lift += .009*sin(25*y+3*a)*gather
            row.append([side*(x+(r+dr)*s),y+lift,z-(r*1.10+dr)*c])
        return row
    sections = _cut(sleeve,detail,[0,1,3,5,7,9,10,12,13],[1,5,10,13,14,15,16])
    cloth = [cuff(*row) for row in sections]
    if detail:
        i = sections.index(sleeve[3])
        mesh.patch(cloth[:i+1],m.UNDER,bones,.90,True,side<0)
        mesh.patch(cloth[i:-2],m.TOP,bones,wrap=True,reverse=side<0)
        mesh.patch(cloth[-3:-1],m.UNDER,bones,.96,True,side<0)
        lead._set_in_sleeve(mesh,side,cloth[-2:],hole,m.TRIM,bones,detail,1.15)
    else:
        mesh.patch(cloth[:4],m.TOP,bones,wrap=True,reverse=side<0)
        mesh.patch(cloth[3:],m.TRIM,bones,wrap=True,reverse=side<0)
    if side>0 and detail:
        # GPS watch, angled towards the front of the wrist.
        mesh.profile([(.905,.285,-.022,.028,.032),(.912,.285,-.022,.029,.034),
                      (.935,.281,-.017,.030,.035)],BLACK,bones,8 if detail==1 else 14)
        axis = np.array([.84,.12,-.53])
        center = np.array([.282,.920,-.019])+.029*axis
        lead._stud(mesh,center,.026,MANGO,bones,axis,n=12 if detail==2 else 7)
        if detail==2:
            lead._stud(mesh,center+.006*axis,.021,BLACK,bones,axis,n=12)
            lead._seam(mesh,[center+.016*axis+offset for offset in
                       [(-.004,.006,-.006),(0,0,0),(.006,.007,.009)]],.0014,m.TRIM,bones)


def _belt(mesh, detail):
    """A sloping, zippered phone pouch worn just off the centreline."""
    n = (10,18,28)[detail]
    def belt(a,y,h=0):
        rise = -.011*cos(a)-.009*sin(a)
        return np.array([(.167+h)*sin(a),y+rise,.005-(.128+h)*cos(a)])
    angles = np.arange(n)*tau/n
    mesh.patch([[belt(a,y,h) for a in angles] for y,h in _cut(
               [(.981,-.015),(.981,.001),(.985,.003),(1.023,.003),(1.025,-.012)],
               detail,[0,1,3,4],[1,3])],m.UNDER,_torso_skin,.76,True)
    def pocket(t,y,h=0):
        r = 1-t*t
        return belt(-.35+.76*t,.998+y*(.36+.64*r),.003+h*(.12+.88*r))
    ts = np.linspace(-1,1,(5,8,13)[detail])
    sections = [(-.046,-.016),(-.052,.017),(-.047,.042),(-.035,.050),
                (.005,.054),(.028,.052),(.040,.043),(.043,.020),(.039,-.013)]
    mesh.patch([[pocket(t,y,h) for t in ts] for y,h in _cut(
               sections,detail,[0,2,4,6,8],[0,3,5,8])],m.PANTS,_torso_skin)
    if detail:
        lead._seam(mesh,[pocket(t,.015,.055) for t in ts],.0032,BLACK,_torso_skin)
        lead._seam(mesh,[pocket(-.60+t*.07,.016-.032*t,.060) for t in (0,.5,1)],
                   .0043,MANGO,_torso_skin)
        if detail==2:
            lead._seam(mesh,[pocket(t,-.042,.048) for t in ts],.0016,m.THREAD,_torso_skin)
            for i in range(3):
                mesh.patch([[pocket(.29+.069*i+x+.05*t,-.029+.028*t,.056)
                             for x in (-.016,.016)] for t in (0,1)],m.TRIM,_torso_skin)
            # Strap keepers alongside the bag.
            for a in (-1.24,.54):
                mesh.patch([[belt(a+u,y,h) for u,h in [(-.058,.001),(-.05,.011),
                            (.05,.011),(.058,.001)]] for y in (.979,1.028)],BLACK,_torso_skin)


def _shorts(mesh, side, detail):
    # Each leg opens into one half of the seat. The centre seam follows the
    # pelvis on both sides, even when the thighs are at opposite extremes.
    thigh = 7 if side<0 else 10
    def bones(p):
        x,y,z = p
        pinch = m.smooth(.077,.015,abs(x))*m.smooth(.739,.790,y)
        return m.skin(thigh,m.PELVIS,m.smooth(.776,.964,y)+pinch)
    rows = [(.677,.193,.109,-.001,0),(.691,.195,.111,.001,0),
            (.736,.192,.113,.002,0),(.760,.190,.114,.004,0),(.795,.188,.117,.006,0),
            (.834,.193,.129,.012,.64),(.872,.192,.132,.013,1),
            (.912,.187,.128,.012,1),(.968,.166,.120,.007,1),(1.044,.149,.112,.003,1)]
    n = (6,10,16)[detail]
    angles = np.linspace(-pi/2,1.5*pi,n+1)
    def cut(row,a,h=0):
        y,w,d,z,t = row
        b = a*.5+pi*.25
        s,c = sin(a),cos(a)
        under = m.smooth(.795,.684,y)
        slit = max(0,s)**9
        fold = under*(.004*cos(a*5+10*y+side)+.003*sin(7*a-8*y))*m.smooth(-1,-.28,s)
        lift = under*(.043*slit+.009*c+.003*cos(3*a+.7*side))
        u = .5*(1+s)*(1-t)+sin(b)*t
        v = c*(1-t)+cos(b)*t
        opening = .013*under*(1-u)**3
        return np.array([side*((w+fold)*u+opening+h*s),y+lift,z-(d+fold)*v-h*c])
    stations = _cut(rows,detail,[0,1,3,4,5,6,8,9],[0,4,6,9])
    panel = np.array([[cut(row,a) for a in angles] for row in stations])
    mesh.patch(panel[1:] if detail else panel,m.PANTS,bones,reverse=side<0)
    if detail:
        # Contrasting binding sweeps up over the outer thigh.
        mesh.patch(panel[:2],m.TRIM,bones,.90,reverse=side<0)
        if detail==2:
            inner = panel[0]*(.63,1,.65)+[side*.036,.013,0]
            mesh.patch([inner,panel[0]],m.PANTS,bones,.54,reverse=side<0)
        for i in range(2 if detail==2 else 1):
            stripe = []
            for row in stations[1:-1]:
                t = m.smooth(.692,.969,row[0])
                a = pi/2+.24-.49*t-.26*i
                width = .108-.041*i
                stripe.append([cut(row,a+u,.0023) for u in (-width,width)])
            mesh.patch(stripe,m.TOP if i else m.TRIM,bones,reverse=side<0)


def _leg(mesh, side, detail):
    def bones(p):
        if p[1]<.175:
            ankle = 9 if side<0 else 12
            return m.skin(ankle,ankle-1,m.smooth(.091,.165,p[1]))
        return m.leg_skin(side,p[1])
    # Rounded quadriceps above the knee, the inner calf sits lower and the
    # Achilles tapers into a ribbed crew sock.
    profile = [(.079,.090,.018,.034,.042),(.135,.091,.016,.034,.039),
               (.168,.091,.012,.034,.038),(.186,.091,.010,.036,.039),
               (.201,.091,.009,.038,.040),(.212,.091,.009,.039,.041),
               (.215,.091,.009,.035,.038),(.248,.092,.012,.041,.045),
               (.315,.094,.021,.054,.059),(.355,.095,.017,.056,.062),
               (.409,.095,.001,.052,.054),(.450,.095,-.011,.049,.051),
               (.476,.095,-.018,.052,.054),(.500,.095,-.021,.053,.056),
               (.524,.095,-.018,.052,.056),(.552,.095,-.014,.054,.060),
               (.606,.096,-.007,.064,.073),(.675,.096,.001,.074,.084),
               (.752,.094,.005,.081,.090)]
    stations = _cut(profile,detail,[0,3,5,7,9,11,13,15,17,18],[0,5,9,13,16,18])
    n = (6,8,14)[detail]
    angles = np.arange(n)*tau/n
    def point(row,a,h=0):
        y,x,z,w,d = row
        c,s = cos(a),sin(a)
        knee = exp(-((y-.491)/.033)**2)
        rise = .013*s*exp(-((y-.35)/.057)**2)-.005*c*knee
        pinch = .0028*knee*cos(a*4+42*y+side)*max(0,-c)
        v = z-(d+h+pinch)*c-.005*knee*max(c,0)**5
        return np.array([side*(x+(w+h+pinch)*s),y+rise,v])
    rows = np.array([[point(row,a) for a in angles] for row in stations])
    k = stations.index(profile[5])
    mesh.patch(rows[:k+1],m.TRIM,bones,wrap=True,reverse=side<0)
    mesh.patch(rows[k:],BLACK,bones,.96,True,side<0)
    if detail:
        for j in range(2 if detail==2 else 1):
            y = .173+.017*j
            mesh.patch([[point((h,.091,.010,.037+j*.002,.040+j*.002),a,.0013) for a in angles]
                        for h in (y,y+.009)],m.TOP if not j else m.UNDER,bones,wrap=True,reverse=side<0)
        # Curved compression panel with a reflective dash at the calf.
        band = []
        for row in stations[k:]:
            t = row[0]
            a = 1.65+.54*cos(10*t)
            w = .082+.19*exp(-((t-.36)/.12)**2)
            band.append([point(row,a+u*w,.0019) for u in (-1,0,1)])
        mesh.patch(band,m.PANTS,bones,.82,reverse=side<0)
        if detail==2:
            for a in (2.32,2.50):
                mesh.patch([[point(row,a+u,.002) for u in (-.049,.049)]
                            for row in profile[8:10]],m.THREAD,bones,reverse=side<0)


def _shoe(mesh, side, detail):
    """Rocker sole, scooped waist and a reinforced heel over the mesh upper."""
    bones = m.skin(9 if side<0 else 12)
    n = (8,12,18)[detail]
    angles = np.arange(n)*tau/n
    def last(row,a,h=0):
        y,z,w,d = row
        s,c = sin(a),cos(a)
        z -= (d+h)*c
        arch = exp(-((z+.008)/.04)**2)
        out = s*(w+h)*(.94+.095*c+.21*c*c)+.005*c
        out *= 1-arch*(.15 if out<0 else .03)
        rise = (.006*arch+.024*max(c,0)**7+.008*max(-c,0)**6)*m.smooth(.116,.026,y)
        return np.array([side*(.09+out),y+rise,z])
    def panel(stations,slot,shade=1):
        mesh.patch([[last(r,a) for a in angles] for r in stations],slot,bones,shade,True,side<0)
    sole = [(.004,-.028,.051,.128),(.011,-.028,.057,.134),
            (.017,-.028,.059,.136),(.034,-.026,.061,.137),(.048,-.026,.058,.132)]
    panel(sole[:2],m.UNDER,.85)
    panel(_cut(sole,detail,[1,3,4],[1,4]) if detail<2 else sole[1:],m.SOLE)
    if detail:
        # Bridge the two contours so the underside follows the raised toe.
        start = len(mesh.pos)
        for a in angles:
            mesh.pos.append(last(sole[0],a))
            mesh.uv.append(((m.UNDER+.5)/32,.55))
            mesh.rig.append(mesh.rig[-1])
            mesh.normal.append((0,-1,0))
        for i in range(n//2):
            left = start+i
            right = start+n-i
            def triangle(a,b,c):
                mesh.index.extend((a,b,c) if side>0 else (a,c,b))
            if i:
                triangle(left,right-1,right)
            if i+1<n//2:
                triangle(left,left+1,right-1)
    upper = [sole[-1],(.057,-.027,.058,.131),(.070,-.020,.056,.123),
             (.081,-.011,.054,.111),(.096,.004,.051,.094),(.112,.015,.048,.077),
             (.123,.020,.045,.066),(.130,.023,.042,.058),(.118,.019,.029,.037)]
    panel(_cut(upper,detail,[0,2,4,6,8],[0,3,6]),m.SHOE)
    if not detail:
        return
    # Two wing-shaped support strips unite the heel counter and lace stay.
    for flank in (-1,1):
        flip = side*flank<0
        for j in range(2 if detail==2 else 1):
            path = []
            for k,angle in [(0,2.38),(2,1.89),(3,1.54),(4,1.18),(5,.82)]:
                path.append([last(upper[k],flank*(angle+u-.56*j),.003)
                             for u in (-.11,.11)])
            mesh.patch(path,m.TRIM if not j else m.TOP,bones,reverse=flip)
    heel = [(0,1.21),(1,1.06),(2,.80),(3,.54),(4,.32),(6,.23),(7,.21)]
    mesh.patch([[last(upper[k],pi+a,.0039) for a in np.linspace(-w,w,10 if detail==2 else 6)]
                for k,w in _cut(heel,detail,[0,2,4,6],[])],m.UNDER,bones,reverse=side<0)
    if detail==2:
        mesh.patch([[last(upper[k],a,.0029) for a in np.linspace(-w,w,9)]
                    for k,w in [(0,1.02),(1,.81),(2,.51)]],m.UNDER,bones,.94,reverse=side<0)
        mesh.patch([[last(sole[k],a,.0019) for a in np.linspace(1.76,4.52,10)]
                    for k in (3,4)],MANGO,bones,reverse=side<0)
        mesh.patch([[last(upper[k],a,.002) for a in np.linspace(-.51,.51,5)]
                    for k in (3,4,5,6,7)],m.UNDER,bones,reverse=side<0)
        for i in range(3,6):
            for flank in (-1,1):
                path = []
                for t in np.linspace(0,1,5):
                    a = flank*(.59-1.18*t)
                    p = (1-t)*last(upper[i],a,.003)+t*last(upper[i+1],a,.003)
                    path.append(p+[0,.003+.003*sin(pi*t),-.002])
                lead._seam(mesh,path,.0023,m.TRIM,bones,1)


def body(mesh, detail):
    _portrait(mesh)
    holes = _shell(mesh,detail)
    _belt(mesh,detail)
    for side in (-1,1):
        _arm(mesh,side,detail,holes.get(side))
        _shorts(mesh,side,detail)
        _leg(mesh,side,detail)
        _shoe(mesh,side,detail)


def _band(a,t,h=0):
    s,c = sin(a),cos(a)
    front = max(0,c)
    y = 23+20*c+5*c*c-2*s+(27+12*front)*t
    r = (1-((y-12)/134)**2)**.5
    w = 98*r+5+6*front*t+h
    d = 127*r+5+14*front*t+h
    return np.array([w*s,y,-10-d*c])


def _visor(mesh, detail):
    n = (10,20,36)[detail]
    angles = np.arange(n)*tau/n
    profile = [(.12,-18),(0,-2),(.05,1),(.26,0),(.81,.8),(.96,1),(1,-2),(.91,-16)]
    rows = _cut(profile,detail,[0,1,3,6,7],[0,1,6,7])
    # Match the widened ten-sided temples of the distant scalp.
    padding = (10,1,0)[detail]
    mesh.patch(heads._metres([[_band(a,t,h+padding*sin(a)**2) for a in angles] for t,h in rows]),
               m.TRIM,heads.JOINT,wrap=True)
    if detail:
        mesh.patch(heads._metres([[_band(a,t,1.9) for a in angles] for t in (.17,.28)]),
                   m.TOP,heads.JOINT,wrap=True)
        _wing(mesh,lambda x,y:heads._metres(_band(.224*x,.63+.325*y,2.1)),heads.JOINT,detail)

    # Curved sandwich bill with a dark underside and orange edge binding.
    def brim(u,v,h):
        x,y,z = _band(u*1.09,.12,-4)
        return (x+v*5*u,y+2*v+3*sin(pi*v)-v*11*u*u+h,z-v*(72-61*u**4))
    across = np.linspace(-1,1,(9,13,21)[detail])
    edge = [(0,0),(.48,0),(.93,0),(1,-1.2),(1,-4),(.93,-5.7),(.50,-5.7),(0,-5.7)]
    shell = heads._metres([[brim(x,v,h) for x in across] for v,h in edge])
    for i,j,slot in ((0,3,m.TOP),(3,4,MANGO),(4,7,m.UNDER)):
        mesh.patch(shell[i:j+1] if detail==2 else shell[[i,j]],slot,heads.JOINT,reverse=True)
    if detail==2:
        heads._stroke(mesh,[brim(u,.88,1.1) for u in across],[.77]*len(across),m.TRIM,4)


def _pony(mesh, detail):
    # The teardrop carries the silhouette at every distance. The large
    # springing curls arch over it, then separate as they reach the ends.
    angles = np.linspace(-pi,pi,(11,13,19)[detail])
    lat = np.linspace(-1.54,1.54,(6,7,8)[detail])
    rows = []
    for b in lat:
        line = []
        for a in angles:
            r = cos(b)*(1+.12*sin(b)+.061*cos(6*a+4*b))
            root = 26*max(0,cos(a))
            line.append((26+56*r*sin(a)-9*sin(b),133+64*sin(b)+4*sin(3*a)*r,
                         159-(54+root)*r*cos(a)-22*sin(b)))
        rows.append(line)
    heads._scalp_strip(mesh,rows,angles,np.linspace(0,1,len(rows)))
    # Elastic tie, seated diagonally at the base of the tail.
    p = [(8,111,63),(10,119,72),(12,128,83),(15,135,90)]
    heads._stroke(mesh,p,[33,39,39,32],m.TOP,(6,8,12)[detail])
    if detail==2:
        heads._stroke(mesh,[(10,120,73),(11,123,76)],[40,40],MANGO,12)
    count = (6,8,10)[detail]
    for i in range(count):
        a = tau*i/count
        s,c = sin(a),cos(a)
        spring = 2*pi*(1.94+.23*cos(3*a))
        guide = []
        # A fan from the tie. Vary pitch, curl radius and terminal length
        # independently so the outer contour breaks up on the skyline.
        for t in np.linspace(0,1,(8,12,15)[detail]):
            wave = spring*t+1.6*i
            u = m.smooth(.03,.62,t)
            drop = m.smooth(.39,1,t)
            wind = (4+17*u)*sin(wave)
            x = 10+16*u+(17+51*u-19*drop)*s+wind
            y = 119+77*sin(pi*min(1.0,t*1.20))+.51*wind+10*c
            y -= (92+36*sin(3.2*i))*drop-10*m.smooth(.91,1,t)
            z = 59+156*m.smooth(0,.82,t)+c*(37+17*drop)+17*u*cos(wave)
            # Keep inner curls clear of the collar even when the head turns.
            z += 13*drop-15*max(c,0)*drop
            width = 8+18*sin(pi*t)**.54+2*cos(wave)
            width *= 1-.982*m.smooth(.78,1,t)
            guide.append((x,y,z,width))
        heads._lock(mesh,guide,detail,.90+.08*cos(4*i),flat=.81,accent=i%3==0)
        if detail==2 and i%2==0:
            windblown = [(x+10*s+3*sin(y*.08),y+9,z+8*c) for x,y,z,w in guide[3:]]
            heads._wisp(mesh,windblown,1.3)


def hair(detail):
    mesh = m.Mesh(m.PREFIX[detail]+"Hair13")
    heads._cap(mesh,"lea",detail)
    if detail:
        # Sweep from just under the visor into the tie. Each lock climbs
        # the ellipsoid along its own meridian and flattens at the root.
        origin = np.array([0,12,-10])
        radii = np.array([98,135,128])
        target = np.array([.094,.79,.64])
        n = 10 if detail==2 else 7
        for i in range(n):
            a = tau*(i+.22)/n
            root = (_band(a,.49,-9)-origin)/radii
            guide = []
            for t in np.linspace(0,1,9):
                turn = sin(pi*t)
                direction = m.norm(root*(1-t)+target*t+[.06*turn*sin(6*t+i),.19*turn,0])
                fringe = max(0,cos(a))*exp(-((t-.155)/.16)**2)
                p = origin+direction*(radii+5*turn-10*(1-t)**5+15*fringe)
                guide.append((*p,4+19*turn**.64))
            heads._lock(mesh,guide,detail,.93+.07*cos(i),flat=.52,accent=i%3==0)
        for s in (-1,1):
            # Short coiled temple locks leave the gold hoops visible.
            strand = [(s*x,y+s*3,z,r) for x,y,z,r in
                      [(84,36,-44,3),(90,21,-45,10),(91,10,-54,11),(86,-4,-57,8),
                       (80,-13,-45,6),(86,-19,-37,5),(92,-27,-41,4),
                       (92,-33,-51,2.5),(85,-36,-53,.2)]]
            heads._lock(mesh,strand,detail,.94,smooth=detail==2,flat=.78)
            if detail==2:
                heads._wisp(mesh,[(x+4*s,y-1,z-6) for x,y,z,r in strand[1:]],1.3)
                heads._egg(mesh,(s*95,-19,-14),(6.1,8.5,6.6),m.TRIM,8,5)
                heads._egg(mesh,(s*100,-18,-16),(2.1,3.8,3.5),m.UNDER,6,4)
    _pony(mesh,detail)
    _visor(mesh,detail)
    if detail==2:
        heads._tangents(mesh)
    return mesh
