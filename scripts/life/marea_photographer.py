"""Marea's old-town photographer. Body in rest metres, hair in eye-line mm."""
from math import cos, exp, pi, sin, tau

import numpy as np

import make_walker_models as m
import marea_leads as lead
import marea_portraits as portrait
import marea_street as street


WARDROBE = ("d8b98f", "292632", "946548", "414353", "858192", "713e34", "322631", "b74231")
BLACK, CREAM, GOLD, BELT, RED, STEEL = 21, 22, 23, 24, 30, 31
CHEST = m.skin(m.CHEST)


def _portrait(mesh):
    """Higher cheekbones, a long narrow mandible and a curved nasal bridge.

    Warp the entire fitted portrait in one piece, fixing the orbital and
    oral landmarks so the shared blink and lip seal stay registered.
    """
    def sculpt(points):
        x,y,z = points.T
        w = abs(x)
        def region(u,v,a,b):
            return np.exp(-((w-u)/a)**2-((y-v)/b)**2)
        chin = region(0,-100,33,18)
        jaw = region(49,-70,38,34)
        cheek = region(57,-19,25,17)
        hollow = region(49,-48,19,21)
        arch = region(40,23,29,12)
        ridge = region(0,-14,13,22)
        nose = region(5,-35,17,12)
        dx = x*(-.092*jaw-.032*chin+.041*cheek-.134*nose)
        dy = -5.8*chin-2.6*jaw+2.2*cheek-2.9*nose+(1.6+.043*x)*arch
        dz = -3.2*chin+2.8*hollow-3.5*cheek-6.1*ridge-1.6*nose-1.4*arch
        blend = np.clip((-z-19)/43,0,1)*np.clip((y+137)/23,0,1)
        blend *= np.clip(np.hypot((w-35)/22,y/11)-.81,0,1)
        blend *= np.clip(np.hypot(x/32,(y+64)/12)-1,0,1)
        blend *= blend*(3-2*blend)
        return points+np.column_stack((dx,dy,dz))*blend[:,None]

    points = 1000*np.asarray(mesh.pos)-[0,portrait.EYES_MM,0]
    jac = np.stack([sculpt(points+d)-sculpt(points-d) for d in np.eye(3)*.5],axis=1)
    normal = np.linalg.solve(jac,np.asarray(mesh.normal)[:,:,None])[:,:,0]
    mesh.normal[:] = normal/np.linalg.norm(normal,axis=1,keepdims=True)
    mesh.pos[:] = portrait._metres(sculpt(points))


def _blazer(mesh, detail):
    # Notched linen jacket with a cutaway hem. The opening, welt pockets,
    # dart seams and rolled lapel all follow the same fitted sections.
    profile = [
        (.851,.011,.217,.158,.48),(.865,.011,.216,.157,.41),
        (.894,.010,.211,.152,.30),(.945,.010,.196,.146,.214),
        (1.002,.007,.176,.140,.188),(1.060,.003,.164,.133,.19),
        (1.109,.002,.161,.132,.216),(1.162,-.003,.167,.143,.248),
        (1.203,-.010,.174,.152,.303),(1.236,-.014,.180,.157,.338),
        (1.277,-.009,.187,.144,.358),(1.312,-.006,.189,.128,.371),
        (1.348,-.002,.192,.109,.389),(1.373,.000,.187,.094,.423),
        (1.392,.002,.162,.083,.523),(1.409,.002,.116,.073,.705),
        (1.423,.001,.071,.058,.974)]
    shape = lead._curve(profile)
    def cloth(y,a,lift=0):
        z,w,d,g = shape(y)
        x,c = sin(a),cos(a)
        flare = m.smooth(1.13,.873,y)
        fold = flare*(.004*cos(9*a+5*y)+.0027*sin(15*a-3*y))
        fold += .0048*exp(-((y-1.095)/.122)**2)*sin(32*y-3*c)*x*x
        fold += .003*exp(-((y-1.18)/.12)**2)*sin(45*y+2*x)*max(0,c)
        # A narrow princess seam takes the fabric in at the waist.
        fold -= .005*exp(-((c-.67)/.078)**2-((y-1.087)/.140)**2)
        h = y+.005*flare*sin(3*a+.4)+.007*flare*max(0,c)**8
        return np.array([(w+fold+lift)*x,h,z-(d+fold+lift)*c])

    levels = street._cut([r[0] for r in profile],detail,
                         [0,2,4,6,8,9,11,13,14,16],[0,4,6,9,11,13,16])
    n = (11,17,31)[detail]
    panel = [[cloth(y,a) for a in np.linspace(shape(y)[3],tau-shape(y)[3],n)]
             for y in levels]
    # Keep the seam closed through an arm swing, even on the flight mesh.
    holes = lead._armholes(mesh,panel,levels,m.TOP,lead._torso,1,max(1,detail),underarm=1.203)
    lead._underlayer(mesh,"lea",detail)
    if detail:
        # Return the underside of the open hem and each front facing.
        hem = np.asarray(panel[0])
        mesh.patch([hem*(.89,1,.84)+(0,.006,0),hem*(.979,1,.977),hem],
                   m.TOP,lead._torso,.73)
        mesh.profile([(1.386,0,0,.088,.071),(1.427,0,0,.079,.066),
                      (1.435,0,0,.068,.060),(1.416,0,0,.054,.047)],
                     m.TOP,lead._torso,(0,10,18)[detail],opening=lambda y:.975)
    else:
        # Support the shoulder strap where the folded collar simplifies.
        mesh.profile([(1.385,0,0,.119,.086),(1.428,0,0,.076,.064)],
                     m.TOP,lead._torso,8,opening=lambda y:.91)
    for s in (-1,1):
        front = np.array([cloth(y,s*shape(y)[3]) for y in levels])
        lining = front*(.87,1,.57)+(0,.001,0)
        mesh.patch(np.stack([front,lining],axis=1),m.TOP,lead._torso,.61,reverse=s>0)
        if not detail:
            lapel = [[cloth(y,s*a,.013) for a in (shape(y)[3],g)]
                     for y,g in [(1.072,.246),(1.274,.82),(1.344,.914),(1.417,1.15)]]
            mesh.patch(lapel,m.TOP,lead._torso,.82,reverse=s<0)
            continue
        scale = np.array([.001*s,.001,.001])
        lapel = np.array([
            [[31,1067,-128],[42,1070,-132],[54,1076,-129]],
            [[39,1159,-146],[56,1154,-150],[74,1153,-139]],
            [[55,1237,-177],[82,1239,-172],[109,1241,-151]],
            [[66,1308,-145],[100,1314,-135],[140,1318,-106]],
            [[68,1341,-122],[91,1340,-124],[119,1338,-110]]])
        leaf = np.array([
            [[64,1339,-117],[92,1338,-121],[128,1340,-105]],
            [[57,1372,-99],[79,1369,-106],[116,1365,-92]],
            [[55,1408,-57],[78,1404,-67],[107,1396,-61]],
            [[60,1430,-31],[75,1428,-8],[89,1418,23]]])
        lead._turned_panel(mesh,lapel*scale,s,detail)
        lead._turned_panel(mesh,leaf*scale,s,detail,True)
        # Slightly canted welt and a rolled edge over the pocket bag.
        ts = np.linspace(0,1,7 if detail==2 else 4)
        pocket = [[cloth(.976+.023*t+dy,s*(.529+.783*t),h) for t in ts]
                  for dy,h in [(-.033,.003),(-.029,.010),(.000,.009),(.004,.002)]]
        mesh.patch(pocket,m.TOP,lead._torso,.91,reverse=s<0)
        if detail==2:
            lead._seam(mesh,pocket[1],.001,m.TRIM,lead._torso,.72)
            lead._seam(mesh,[cloth(y,s*.826,.002) for y in levels[4:10]],
                       .0011,m.TOP,lead._torso,.66)
            for y in (.976,1.065):
                button = cloth(y,s*.341,.003)
                if s<0:
                    lead._stud(mesh,button,.011,BELT,lead._torso,(-.29,0,-1),10)
                    lead._stud(mesh,button+(-.0014,0,-.0048),.003,GOLD,lead._torso,(-.29,0,-1),6)
                else:
                    lead._seam(mesh,[cloth(y,a,.002) for a in (.27,.402)],.0018,m.TRIM,lead._torso)
    if detail==2:
        lead._seam(mesh,[cloth(y,pi,.0013) for y in levels],.0013,m.TOP,lead._torso,.66)
        band = [cloth(1.310+.017*cos(a),a,.002) for a in np.linspace(2.17,4.11,14)]
        lead._seam(mesh,band,.0012,m.TOP,lead._torso,.68)
    return holes


def _sleeve(mesh, s, detail, hole):
    def arm(p):
        return m.arm_skin(s,p[1])

    # Tailored full-length sleeves. The fold at the elbow runs diagonally
    # to the inner seam. No arm geometry is needed under the linen.
    n = len(hole)
    angles = np.linspace(-pi/2,1.5*pi,n,endpoint=False)
    def band(y,x,z,w,d):
        row = []
        for a in angles:
            bend = exp(-((y-1.11)/.062)**2)
            r = .002*cos(3*a+17*y)+.005*bend*sin(2*a-57*y+s*.6)
            h = y+.004*sin(a)+bend*(.011*sin(2*a+.4*s)-.009*cos(a))
            h -= .025*m.smooth(1.158,1.201,y)*max(0,-sin(a))**2
            row.append([s*(x+(w+r)*sin(a)),h,z-(d+r)*cos(a)])
        return row
    profile = [
        (.902,.285,-.021,.021,.024),(.878,.286,-.025,.040,.043),
        (.883,.286,-.025,.045,.047),(.910,.284,-.022,.046,.048),
        (.942,.280,-.016,.046,.047),(.983,.275,-.007,.048,.050),
        (1.049,.267,.004,.054,.056),(1.075,.264,.010,.057,.058),
        (1.093,.261,.013,.056,.056),(1.110,.258,.012,.062,.063),
        (1.130,.255,.011,.058,.059),(1.156,.251,.008,.062,.066),
        (1.201,.241,.001,.064,.071)]
    fabric = [band(*r) for r in street._cut(profile,detail,
              [0,1,3,6,8,10,12],[1,6,9,12])]
    lead._set_in_sleeve(mesh,s,fabric,hole,m.TOP,arm,detail,1.13)
    if detail==2:
        cuff = [band(y,.286,-.024,.046,.048) for y in (.888,.890)]
        mesh.patch(cuff,m.TRIM,arm,.74,True,s<0)
        for i in range(3):
            button = np.array([s*(.330-i*.0015),.900+.015*i,-.012+.002*i])
            lead._stud(mesh,button,.0067,BELT,arm,(s,0,.24),7)
    if detail<2:
        # A cupped palm and opposed thumb are enough at this distance.
        joint = m.skin(4 if s<0 else 6)
        palm = [(.743,.257,-.022,.007,.020),(.764,.272,-.024,.014,.035),
                (.806,.285,-.024,.018,.041),(.842,.285,-.028,.022,.038),
                (.903,.286,-.023,.024,.027)]
        if not detail:
            palm = palm[::2]
        mesh.profile([(y,s*x,z,w,d) for y,x,z,w,d in palm],m.SKIN,joint,8 if detail else 5)
        if not detail:
            return
        mesh.stroke([(s*.280,.852,-.044),(s*.275,.838,-.065),(s*.262,.813,-.077),
                     (s*.255,.801,-.074)],[.016,.014,.010,.004],m.SKIN,joint,1,5)
    else:
        lead._hand(mesh,"lea",s,detail)


def _trousers(mesh, s, detail):
    """Pressed wide legs. Both inseams open out into a shared seat."""
    thigh = 7 if s<0 else 10
    def weights(p):
        x,y,z = p
        if y>.74:
            rise = m.smooth(.74,.798,y)*m.smooth(.072,.02,abs(x))
            return m.skin(thigh,m.PELVIS,m.smooth(.752,.948,y)+rise)
        if y<.184:
            return m.skin(thigh+2,thigh+1,m.smooth(.078,.184,y))
        return m.leg_skin(s,y)
    rows = [
        (.109,.092,.008,.071,.084),(.115,.092,.008,.076,.087),
        (.132,.092,.008,.076,.088),(.162,.091,.010,.078,.084),
        (.211,.092,.018,.080,.086),(.277,.094,.018,.080,.086),
        (.385,.094,.010,.078,.085),(.442,.095,-.005,.074,.080),
        (.474,.095,-.017,.078,.080),(.503,.095,-.020,.076,.080),
        (.533,.095,-.017,.078,.086),(.570,.096,-.012,.084,.093),
        (.682,.096,-.002,.088,.098),(.744,.095,.003,.091,.105),
        (.795,.093,.006,.093,.111),(.834,.091,.010,.094,.117),
        (.873,.090,.011,.094,.122),(.935,.090,.011,.094,.122),
        (1.015,.090,.011,.094,.122),(1.057,.090,.011,.094,.122)]
    seat = lead._curve([(.795,.186,.121,.011),(.862,.193,.133,.013),
                        (.935,.181,.126,.011),(1.015,.150,.115,.008),
                        (1.057,.140,.110,.004)])
    def cloth(row,a):
        y,x,z,w,d = row
        front = cos(a)
        outer = sin(a)
        knee = exp(-((y-.497)/.075)**2)
        drape = exp(-((y-.172)/.052)**2)
        # Long pressed ridges, short secondary folds where the trouser
        # rests on the shoe and where the knee compresses the back panel.
        fold = .011*abs(front)**32+.0041*cos(5*a+3*y+s*.4)
        fold += knee*.0063*sin(3*a-49*y+.41*s)*(1-.57*front)
        fold += drape*.007*sin(4*a+44*y+s*.5)
        fold *= m.smooth(.795,.730,y)
        shift = knee*.016*sin(2*a+12*y+s)
        shift += .017*front*m.smooth(.215,.12,y)+drape*.006*sin(a-11*y)
        point = np.array([s*(x+(w+fold)*outer),y+shift,z-(d+fold)*front])
        if y<=.795:
            return point
        w,d,z = seat(y)
        t = m.smooth(.795,.873,y)
        angle = .5*(a+pi*.5)
        # Darts release the fabric into the thigh creases.
        dart = .005*exp(-((y-.909)/.096)**2)*sin(20*(angle-.346))*max(0,cos(angle))**4
        hips = np.array([s*w*sin(angle),y,z-(d+dart)*cos(angle)])
        if y>=.873:
            return hips
        point[0] = s*(x+w*.49*outer)
        point[0] += s*(-x+w*.49)*max(0,-outer)**5
        return (1-t)*point+t*hips

    n = (8,12,20)[detail]
    angles = np.linspace(-pi/2,1.5*pi,n+1)
    levels = street._cut(rows,detail,[0,3,6,8,9,10,12,14,15,16,17,19],
                         [0,5,9,11,14,16,19])
    panel = np.array([[cloth(row,a) for a in angles] for row in levels])
    start = len(mesh.pos)
    mesh.patch(panel,m.PANTS,weights,lambda i,p:.96-.10*max(0,cos(18*p[1]-2*p[0]))**6,
               reverse=s<0)
    # Smooth the inside seam below the fork.
    for i,r in enumerate(levels):
        if r[0]>=.795:
            break
        j = start+i*(n+1)
        mesh.normal[j] = mesh.normal[j+n] = m.norm(mesh.normal[j]+mesh.normal[j+n])
    if not detail:
        return
    hem = panel[0]
    inside = hem*(.50,1,.50)+(s*.046,.004,.004)
    mesh.patch([inside,hem],m.PANTS,weights,.68,reverse=s<0)
    if detail==2:
        # A blind hem and the outseam follow the cuts while walking.
        edge = panel[:15,n//2]+(s*.001,0,0)
        lead._seam(mesh,edge,.0014,m.PANTS,weights,.59)
        lead._seam(mesh,panel[2],.0011,m.PANTS,weights,.58)
        seam = [cloth(r,-.12)+(0,0,-.002) for r in rows[-4:]]
        lead._seam(mesh,seam,.0016,m.THREAD,weights,.54)
    if s>0:
        mesh.profile([(1.020,0,.007,.152,.117),(1.055,0,.004,.145,.114)],
                     BELT,lead._torso,20 if detail==2 else 12)
        path = [(-.019,1.024,-.113),(.019,1.024,-.113),(.019,1.049,-.113),
                (-.019,1.049,-.113),(-.019,1.024,-.113)]
        lead._seam(mesh,path,.0029,GOLD,lead._torso)


def _loafer(mesh, s, detail):
    # The low last, stacked heel and horsebit share Niko's foot pivot.
    lead._shoe(mesh,"niko",s,detail)
    ankle = 9 if s<0 else 12
    mesh.profile([(.097,s*.090,.018,.036,.045),(.164,s*.092,.015,.038,.041)],
                 m.UNDER,lambda p:m.skin(ankle,ankle-1,m.smooth(.078,.184,p[1])),
                 (6,8,12)[detail],shade=.63)


def _strap(mesh, s, detail, lug):
    # A woven shoulder pad continues into the leather lug tab. Keep the
    # first row fixed to the tilted camera as the chest turns.
    stations = [
        (*lug,.005), (s*.079,1.195,-.183,.006), (s*.082,1.216,-.181,.010),
        (s*.085,1.243,-.181,.012),(s*.089,1.274,-.166,.012),
        (s*.092,1.311,-.147,.012),(s*.092,1.338,-.128,.012),
        (s*.090,1.370,-.111,.012),(s*.084,1.390,-.090,.012),
        (s*.079,1.410,-.066,.012),(s*.073,1.425,-.040,.011),
        (s*.067,1.433,-.012,.011),(s*.067,1.428,.018,.011),
        (s*.064,1.415,.045,.011),(s*.058,1.393,.073,.012)]
    path = np.array(street._cut(stations,detail,[0,3,5,7,9,11,13,14],[0,3,5,7,9,11,14]))
    if not detail:
        # Follow the thinner lapel and pass just over its collar stand.
        path[2:6,2] = [-.146,-.103,-.070,-.016]
        path[5,1] = 1.430
    tangent = np.gradient(path[:,:3],axis=0)
    normal = np.cross(tangent,[1.,0,0])
    normal /= np.linalg.norm(normal,axis=1,keepdims=True)
    across = np.array([1.,0,0])*path[:,3:]
    def tape(u,h=0):
        return path[:,:3]+u*across+h*normal
    def strip(left,right,h,slot,start=0,shade=1):
        mesh.patch(np.stack([tape(left,h),tape(right,h)],axis=1)[start:],slot,CHEST,shade)
    strip(-1,1,0,BELT)
    if not detail:
        strip(-.34,.34,.0015,RED,1)
    if detail:
        strip(-.34,.34,.0008,RED,2 if detail==2 else 1)
        if detail==2:
            for u in (-1,1):
                strip(.65*u-.063,.65*u+.063,.0008,CREAM,2,.81)
                mesh.patch(np.stack([tape(u),tape(u,-.004)],axis=1),BELT,CHEST,.66,
                           reverse=u<0)
            strip(1,-1,-.004,BELT,0,.68)
            for i in (2,3):
                lead._seam(mesh,[tape(u,.002)[i] for u in (-1.12,1.12)],.0024,GOLD,CHEST)
            lead._stud(mesh,path[1,:3]+normal[1]*.001,.0035,GOLD,CHEST,normal[1],6)


def _camera(mesh, detail):
    """A compact film SLR. Dimensions below are mm around the camera body.

    The lens, shutter and both strap lugs are rigidly chest-driven. The
    camera hangs at a slight angle as the wearer moves.
    """
    def at(x,y,z):
        u = x*cos(.083)+y*sin(.083)
        v = y*cos(.083)-x*sin(.083)
        return np.array([6+u*cos(.095)-z*sin(.095),1151+v,
                         -184+z*cos(.095)+u*sin(.095)])*.001

    def cap(start,n,reverse):
        # A hard edge separates the planar face from the rounded housing.
        points = np.asarray(mesh.pos[start:start+n])
        axis = m.norm(np.cross(points[1]-points[0],points[2]-points[0]))
        if reverse:
            axis = -axis
        mesh.pos.extend(points)
        mesh.normal.extend([axis]*n)
        mesh.rig.extend(mesh.rig[start:start+n])
        mesh.uv.extend(mesh.uv[start:start+n])
        start = len(mesh.pos)-n
        for i in range(1,n-1):
            tri = (start,start+i,start+i+1)
            mesh.index.extend(tri[::-1] if reverse else tri)

    def casing(stations,slot,shade=1,top=False,base=False):
        # A horizontal octagon, with bevels expressed in millimetres.
        n = 8 if detail else 4
        rings = []
        for y,x,z,w,d,b in stations:
            corner = [(-w+b,-d),(w-b,-d),(w,-d+b),(w,d-b),
                      (w-b,d),(-w+b,d),(-w,d-b),(-w,-d+b)]
            if not detail:
                corner = [(-w,-d),(w,-d),(w,d),(-w,d)]
            rings.append([at(x+dx,y,z+dz) for dx,dz in corner])
        first = len(mesh.pos)
        mesh.patch(rings,slot,CHEST,shade,True)
        if base:
            cap(first,n,False)
        if top:
            cap(len(mesh.pos)-n,n,True)

    casing([(-34,0,0,72,23,7),(18,0,0,72,23,7)],BLACK,.91,base=True)
    casing([(18,0,0,72,23,7),(35,0,0,72,23,7)],STEEL,.94,top=True)
    casing([(34,2,0,27,22,4),(51,2,1,17,17,3)],STEEL,.84,top=True)
    if detail:
        casing([(-36,0,0,70,21,6),(-34,0,0,73,24,7),(-30,0,0,73,24,7)],
               STEEL,.78,base=True)
        casing([(-31,-57,-22,15,12,7),(14,-57,-22,15,12,7),
                (22,-57,-20,13,11,6)],BLACK,.70,top=True,base=True)
        casing([(24,2,-23,18,3,1),(32,2,-23,18,3,1)],BLACK,.76)
        casing([(34,1,21,16,6,2),(47,1,21,16,6,2)],BLACK,.85,top=True)
        for s in (-1,1):
            x,r = (-48,12) if s<0 else (50,14)
            n = 12 if detail==2 else 7
            dial = [[at(x+r*sin(a),h,4-r*cos(a)) for a in np.arange(n)*tau/n]
                    for h in (35,46 if s<0 else 43)]
            mesh.patch(dial,STEEL if s>0 else BLACK,CHEST,.85,True)
            cap(len(mesh.pos)-n,n,True)
            if detail==2:
                mesh.stroke([at(x,44 if s<0 else 42,4),at(x,48 if s<0 else 45,4)],
                            [.008,.007],STEEL if s<0 else BLACK,CHEST,1,10)
                cap(len(mesh.pos)-10,10,False)
                lead._stud(mesh,at(50*s,24,-24),.004,RED if s<0 else GOLD,CHEST,n=8)
                lead._seam(mesh,[at(s*70,19,1),at(s*78,20,0),at(s*78,11,-3),
                                at(s*70,12,-5)],.0024,STEEL,CHEST)
        if detail==2:
            # Pale engraving on the prism and a shutter-release button.
            for x in (-7,-2,3,8):
                lead._seam(mesh,[at(x,26,-26.5),at(x+2,30,-26.5)],.0011,CREAM,CHEST)
            mesh.stroke([at(-57,25,-20),at(-57,38,-20)],[.006,.0054],RED,CHEST,1,9)
            cap(len(mesh.pos)-9,9,False)
    for s in (-1,1):
        _strap(mesh,s,detail,at(s*76,16,-3))

    # Front-facing lens barrel and recessed, coated glass. A shared cross
    # section keeps the silver filter thread concentric at every distance.
    n = (8,12,24)[detail]
    def lens(stations,slot,shade=1,fill=False):
        rings = [[at(2+r*sin(a),-2-r*cos(a),-depth) for a in np.arange(n)*tau/n]
                 for depth,r in stations]
        mesh.patch(rings,slot,CHEST,shade,True)
        if fill:
            cap(len(mesh.pos)-n,n,True)
    if not detail:
        lens([(23,33),(63,33)],BLACK)
        lens([(63,33),(66,25)],STEEL,.85)
        lens([(66,25),(65,19)],BLACK,.52,True)
        return
    lens([(23,34),(31,34)],STEEL,.72)
    lens([(31,34),(36,31),(61,31)],BLACK,.73)
    if detail==2:
        lens([(37,31),(40,32),(51,32),(54,31)],m.INK,.65)
        lens([(56,31),(58,31.5)],m.METAL,.87)
    lens([(61,31),(65,32),(67,29),(67,26)],STEEL,.86)
    lens([(67,26),(65,23),(61,21)],BLACK,.69)
    lens([(61,21),(62,15)],m.INK,.73)
    lens([(62,15),(63,12)],BLACK,.34,True)
    if detail==2:
        for i in range(13):
            a = tau*i/13
            lead._seam(mesh,[at(2+32.45*sin(a),-2-32.45*cos(a),z) for z in (-42,-50)],
                       .00087,BLACK,CHEST)
        lead._stud(mesh,at(10,6,-63),.0041,STEEL,CHEST,n=8)
        lead._stud(mesh,at(-6,-9,-63),.0021,m.METAL,CHEST,n=7)


def body(mesh, detail):
    _portrait(mesh)
    holes = _blazer(mesh,detail)
    for s in (-1,1):
        _sleeve(mesh,s,detail,holes[s])
        _trousers(mesh,s,detail)
        _loafer(mesh,s,detail)
    _camera(mesh,detail)


def _temple(mesh, side, levels, indices, cut):
    """Zip the outer and inner rails exactly at the cut. Reuse each tip's
    strand V so drag during a head turn cannot open the shadowed edge.
    """
    first = len(mesh.pos)
    normal = np.array([-side*cos(cut),0.,-sin(cut)])
    for (i,h),index in zip(levels,indices):
        mesh.pos.append(mesh.pos[index])
        mesh.normal.append(normal)
        mesh.uv.append(((m.HAIR+.5)/32,.75 if h==0 else .60))
        mesh.rig.append(((m.HEAD+.02+.96*(-h)/27)/16,mesh.rig[index][1]))
    i,j = 0,len(indices)-1
    while j>i+1:
        # Either rail may skip a row on the lower resolution cuts.
        if levels[i+1][1]==0 and levels[i+1][0]<=levels[j-1][0]:
            tri = (first+i,first+i+1,first+j)
            i += 1
        else:
            tri = (first+i,first+j-1,first+j)
            j -= 1
        mesh.index.extend(tri if side>0 else tri[::-1])


def hair(detail):
    """A graduated bob. Sweep the fringe away from an off-centre part.

    The blunt cut has a shorter nape and long, scooped-in corners. Keep the
    same broken outline on the distance meshes, simplifying the outer locks.
    """
    mesh = m.Mesh(m.PREFIX[detail]+"HairPhotographer")
    # Height, crown width and depth, fore-aft centre, lateral parting offset.
    rows = [(196,2,3,-8,-21),(191,33,46,-7,-17),(167,62,86,-6,-10),
            (136,86,111,-6,-5),(101,102,128,-7,-3),(71,109,134,-7,-2),
            (48,109,133,-7,-1),(19,109,131,-6,0),(-32,112,126,-4,1),
            (-71,113,120,-3,1),(-97,109,113,-3,0),(-110,100,104,-4,-1)]
    cut = .731
    def bob(a,i,lift=0):
        y,w,d,z,x = rows[i]
        t,c = sin(a),cos(a)
        length = m.smooth(7,11,i)
        fold = min(1,i*.45)*(1.8*sin(9*a+.21*i)+1.4*cos(13*a-.22*i))
        # The silhouette takes over the outer locks at street distance.
        fold += (7,2,0)[detail]*m.smooth(1,5,i)*m.smooth(12,9,i)*t*t
        y += length*(13-19*c+6*t+3.1*cos(11*a+.6)+1.6*sin(17*a))
        y += m.smooth(4,6,i)*m.smooth(8,6,i)*(4*sin(4*a+.2)+2*cos(9*a))
        y += 3.1*t*m.smooth(0,2,i)*m.smooth(6,3,i)
        return np.array([x+(w+lift+fold)*t,y,z-(d+lift+fold)*c])

    # The upper and lower parts have the same columns where the fringe
    # stops. Roll the lower edge back into the shadow beside the neck.
    nf,nb = ((4,10),(6,15),(10,28))[detail]
    fringe = np.linspace(-cut,cut,nf+1)
    back = np.linspace(cut,tau-cut,nb+1)
    crown = np.r_[fringe[:-1],back]
    def panel(angles,levels,shade):
        surface = [[bob(a,i,h) for a in angles] for i,h in levels]
        start = len(mesh.pos)
        mesh.patch(portrait._metres(surface),m.HAIR,portrait.JOINT,shade,reverse=True)
        portrait._surface_uv(mesh,[(u,i/11) for i,h in levels
                                  for u in np.linspace(0,1,len(angles))])
        return start+np.arange(len(levels)*len(angles)).reshape(len(levels),-1)
    top = [(i,0) for i in range(7) if detail or i!=5]
    lower = street._cut([(6,0),(7,0),(8,0),(9,0),(10,0),(11,0),(11,-13),(10,-26)],
                        detail,[0,2,3,5,6,7],[0,2,5,7])
    lower += [(8,-27),(6,-21)] if detail else [(6,-21)]
    dome = panel(crown,top,.80)
    lengths = panel(back,lower,lambda i,p:.84-.28*m.smooth(1.514,1.455,p[1]))
    def blend(j,k):
        mesh.normal[j] = mesh.normal[k] = m.norm(mesh.normal[j]+mesh.normal[k])
    for j,k in zip(dome[-1,nf:],lengths[0]):
        blend(j,k)
    for row in dome:
        blend(row[0],row[-1])
    for j in range(1,len(crown)-2):
        mesh.index.extend((0,j+1,j))
    for s,col in ((-1,-1),(1,0)):
        _temple(mesh,s,lower,lengths[:,col],cut)
    # Roll the bangs over the forehead. Both corners finish at the first
    # inner temple vertex, and the centre continues into the forehead.
    rows_fringe = []
    for layer in ((0,1,2) if detail else (0,2)):
        row = []
        for a in fringe:
            f = 1-(a/cut)**4
            point = bob(a,6,(0,-6,-21-10*f)[layer])
            point[1] -= (0,7*f,0)[layer]
            row.append(point)
        rows_fringe.append(row)
    start = len(mesh.pos)
    mesh.patch(portrait._metres(rows_fringe),m.HAIR,portrait.JOINT,.79,reverse=True)
    portrait._surface_uv(mesh,[(u,6/11+.012*k*sin(pi*u))
                              for k in range(len(rows_fringe)) for u in np.linspace(0,1,nf+1)])
    for i in range(nf+1):
        blend(start+i,dome[-1,i])

    # Overlapping side panels and alternating tips catch a thin moving band
    # of light. The part stays biased to the wearer's right at every LOD.
    # Retain exactly the same parting, phase and outermost locks as the
    # close cut. Only suppress the intervening ridges at a distance.
    keep = ((),(0,1,2,6,9,10,11),range(12))[detail]
    for j,a in enumerate(np.linspace(cut+.055,tau-cut-.055,12)):
        if j not in keep:
            continue
        phase = j*2.39
        width = 17+4*cos(phase)
        path = []
        for i,r in enumerate((.20,.69,.95,1,1,.97,.98,.89,.87,.79,.60,.09)):
            turn = a+.101*sin(.41*i+phase)*sin(i*pi/11)
            lift = (2.6+1.9*sin(phase+.54*i))*m.smooth(0,3,i)
            x,y,z = bob(turn,i,lift)
            if i>=9:
                y -= (i-8)*(2.8+1.75*sin(phase))
            path.append((x,y,z,r*width))
        if detail==1:
            path = portrait._curve(path,False)
        portrait._lock(mesh,path,detail,.92+.09*sin(phase),flat=.42,accent=j%4==0)
        if detail==2 and j%2==0:
            path = [bob(a+.106+.042*sin(.6*i),i,8) for i in range(4,12)]
            path[-1] += (4*sin(a),-14,-3*cos(a))
            portrait._wisp(mesh,path,.85)

    # A shallow arc of separated bangs above the eyebrow. The negative
    # side breaks into a long temple piece, exposing the opposite cheek.
    count = 6 if detail else 3
    for j,t in enumerate(np.linspace(-1,1,count)):
        tip = 39-16*abs(t)**3+5*sin(6*t+.73)+3.6*cos(10*t)
        a = .624*t+.035*sin(8*t)
        shift = .20*sin(2*t+.67)
        width = (24,16,16)[detail]+2.3*sin(7*t)
        path = [(-19+6*t,195,-14,2),(-18+23*t,192,-48,9),
                (-15+51*t,170,-88+11*t*t,width*.91),(-10+71*t,140,-125+27*t*t,width),
                (4+77*t,105,-145+35*t*t,width),
                (111*sin(a+shift*.46),73,-10-138*cos(a),width*.91),
                (112*sin(a),tip+9,-7-136*cos(a),width*.67),
                (110*sin(a)-4+6*sin(8*t),tip,-5-128*cos(a),2)]
        if detail==1:
            path = portrait._curve(path,True)[[0,1,3,5,6,8,10,11,13,14]]
        elif not detail:
            path = portrait._curve(path,False)
            path[2,:3] *= (.84,.95,.93)
            path[4,0] *= .94
        portrait._lock(mesh,path,detail,.95+.045*cos(9*t),flat=.39,accent=j%3==1,
                       smooth=detail==2)
        if detail==2:
            loose = [(x+3.1*cos(k+t),y-6*m.smooth(2,5,k),z-4.1)
                     for k,(x,y,z,_) in enumerate(path[2:])]
            portrait._wisp(mesh,loose,.88,.92)
    for s in (-1,1):
        path = [(s*x,y+max(0,s)*m.smooth(80,-92,y)*21,z,w) for x,y,z,w in [
            (24,169,-72,4),(51,150,-110,13),(66,104,-121,15.8),
            (72,51,-116,15),(79,17,-104,10),(77,-29,-98,8),
            (81,-72,-88,7),(78,-102,-79,4),(68,-120,-72,.8)]]
        if detail<2:
            path = portrait._curve(path,False)
        portrait._lock(mesh,path,detail,.98,flat=.63,smooth=detail==2,accent=True)
        if detail==2:
            portrait._wisp(mesh,[(s*x,y,z) for x,y,z in [
                (72,94,-123),(83,59,-121),(80,25,-105),(71,-4,-104),
                (72,-49,-96),(79,-89,-84),(71,-113,-78)]],1.3,1,True)
    if detail==2:
        portrait._lock(mesh,[(-35,153,-109,4),(-26,132,-132,6),(-16,99,-148,6),
                            (-10,70,-153,5),(-8,51,-149,3),(-13,36,-140,1)],
                       detail,.94,flat=.55,smooth=True)
        portrait._tangents(mesh)
    return mesh
