"""Marea shipwright. The portrait and cap use millimetres from the eyes.
The oilskin, waders and boots share the cast's rest pose in metres.
"""
from math import cos, exp, pi, sin, tau

import numpy as np

import make_walker_models as m
import marea_leads as cut
import marea_portraits as heads
from marea_street import _cut, _neckline, _power


WARDROBE = ("d99535", "24384e", "b66827", "374456", "e2b569", "60412f", "29272b", "233249")
CREAM, BRASS, LEATHER, NAVY, STEEL = 22, 23, 24, 30, 31


def _front(mesh, triangles):
    """Interpolate detail on the actual triangles in the eye-line frame."""
    points = np.asarray(mesh.pos)*1000-[0,heads.EYES_MM,0]
    a,b,c = points[triangles].transpose(1,0,2)
    e,f = b-a,c-a
    det = e[:,0]*f[:,1]-e[:,1]*f[:,0]
    keep = det < -1e-8
    a,e,f,det = a[keep],e[keep],f[keep],det[keep]
    def at(x,y,lift=0):
        dx,dy = x-a[:,0],y-a[:,1]
        u = (dx*f[:,1]-dy*f[:,0])/det
        v = (dy*e[:,0]-dx*e[:,1])/det
        z = a[:,2]+u*e[:,2]+v*f[:,2]
        depth = z[(u>=-1e-7)&(v>=-1e-7)&(u+v<=1.0000001)]
        return x,y,depth.min()-lift
    return at


def _beard(mesh, detail, skin):
    """Close grey crop from sideburn to chin. Copy the cheek diagonals
    exactly, including where the lower lip moves away from the chin.
    """
    x,y,z = (np.asarray(mesh.pos)*1000-[0,heads.EYES_MM,0]).T
    a = abs(x)
    def slope(a,b,v):
        t = np.clip((v-a)/(b-a),0,1)
        return t*t*(3-2*t)
    edge = -81+4*np.exp(-(a/9)**2)+34*slope(19,54,a)+32*slope(56,82,a)
    dist = np.minimum(edge-y,-z-22+7*slope(51,84,-y))
    dist += 1.4*np.sin(.44*x+.17*y)+.87*np.sin(.23*z-.6*x)
    layer = skin[(dist[skin].max(axis=1)>0)&(y[skin].max(axis=1)<-9)
                 &(y[skin].min(axis=1)>-116)]
    used, remap = np.unique(layer.ravel(), return_inverse=True)
    mesh.index.extend((remap.ravel()+len(mesh.pos)).tolist())
    normals = np.asarray(mesh.normal)[used]
    v = slope(-2,14,dist[used])
    lift = -.65+v*(2.45+1.23*np.exp(-(x[used]/25)**2)+.32*np.sin(.30*x[used]))
    mesh.pos.extend(np.asarray(mesh.pos)[used]+normals*(lift*.001)[:,None])
    mesh.normal.extend(normals)
    mesh.uv.extend([((heads.ROOT+.5)/32,.82+.18*f) for f in v])
    mesh.rig.extend([mesh.rig[i] for i in used])
    if detail==2:
        u = .5+.17*np.arctan2(x[used],-z[used]-10)
        heads._surface_uv(mesh,list(zip(u,.04+.51*v)))


def _features(mesh, detail):
    """Set a heavy jaw, an aquiline nose and a weathered orbital ridge.
    Apply one deformation to skin and attachments. Use its inverse transpose
    on the portrait's smoothed normals and leave the moving eye and lip seals.
    """
    if detail:
        # A single brass hoop remains in the left ear. Replace the short
        # goatee and pencil moustache of the underlying portrait.
        keep = [i for i,(uv,p) in enumerate(zip(mesh.uv, mesh.pos))
                if int(uv[0]*32) != heads.ROOT and not
                (int(uv[0]*32)==BRASS and p[0]>0 or int(uv[0]*32)==m.BROW and p[1]<1.55)]
        remap = np.full(len(mesh.pos), -1)
        remap[keep] = np.arange(len(keep))
        for data in (mesh.pos, mesh.uv, mesh.normal, mesh.rig):
            data[:] = [data[i] for i in keep]
        triangles = remap[np.asarray(mesh.index)].reshape(-1, 3)
        mesh.index[:] = triangles[(triangles >= 0).all(axis=1)].ravel().tolist()
    else:
        # Retain dark eyes on the distant grey-haired portrait.
        for i,(uv,p) in enumerate(zip(mesh.uv,mesh.pos)):
            if int(uv[0]*32)==m.BROW and abs(p[1]-1.578)<.010:
                mesh.uv[i] = ((m.LASH+.5)/32,uv[1])

    triangles = np.asarray(mesh.index).reshape(-1,3)
    skin = triangles[np.floor(np.asarray(mesh.uv)[triangles[:,0],0]*32)==m.SKIN]
    _beard(mesh,detail,skin)
    if detail:
        point = _front(mesh, skin)
        # A swept moustache with a central part.
        for s in (-1, 1):
            sections = []
            for v in ((-1,-.38,.36,1) if detail==2 else (-1,1)):
                row = []
                for t in np.linspace(.0,1,18 if detail==2 else 7):
                    x = .8 + 34*t
                    y = -51.3-7.5*t*t-9*t**6+.55*cos(10*t+s)
                    w = (3.4+2.55*sin(pi*t))*(1-.82*t**10)
                    row.append(point(s*x,y+v*w,2.1+3.3*(1-v*v)+1.2*sin(pi*t)))
                sections.append(row)
            mesh.patch(heads._metres(sections),m.BROW,heads.JOINT,reverse=s<0)
            heads._face_hair_uv(mesh,sections)
            if detail==2:
                # Shallow sun creases fan out beyond the canthus.
                for path in ([(54,-.7,.1),(58,1,.50),(63,4,.09)],
                             [(54,-2,.1),(60,-2,.45),(67,-.5,.1)],
                             [(53,-4,.1),(58,-6,.62),(63,-7,.14)],
                             [(25,-41,.1),(31,-49,.71),(36,-59,.82),(38,-68,.12)]):
                    heads._stripe(mesh,point,[(s*x,y,w) for x,y,w in path],m.SKIN,.74,.58)
                for i in range(5):
                    x = 33+(i*19+3*s)%31
                    y = -24+9*sin(i*2.7+.3*s)
                    heads._disc(mesh,point,s*x,y,1.08+sin(i)*.45,.67,m.SKIN,.53,4,.68)

    def sculpt(points):
        x,y,z = points.T
        a = abs(x)
        def pad(u,v,w,h):
            return np.exp(-((a-u)/w)**2-((y-v)/h)**2)
        front = np.clip((-z-14)/63,0,1)
        jaw = pad(49,-76,39,26)
        chin = np.clip((-y-76)/32,0,1)**1.37*front
        ridge = pad(0,-14,12,25)
        tip = pad(0,-35,17,13)
        cheek = pad(60,-43,17,19)
        socket = pad(36,-14-.17*(a-35),18,5.7)
        brow = pad(34,20,27,10)
        ear = pad(87,-33,12,15)
        dx = x*(.17*jaw+.16*chin+.046*cheek-.16*tip*front+.04*ear)
        dy = -5.7*chin-2.2*jaw-2.8*ear-front*(3.3*tip+1.6*cheek+1.8*brow)
        dz = front*(-9.3*ridge-4.9*tip-5.8*chin-4.7*brow+3.6*cheek
                    +3.1*socket-2.2*pad(36,-11,18,4)-3.4*pad(42,-48,13,16)
                    +3.5*pad(34,-54,5.2,15))
        eye = np.clip(np.maximum((abs(y)-9)/8,(a-55)/15),0,1)
        eye = np.maximum(eye,np.clip((17-a)/9,0,1))
        mouth = np.clip(np.maximum((abs(y+64)-12)/7,(a-31)/12),0,1)
        strength = eye*mouth*np.clip((y+126)/13,0,1)
        return points + np.column_stack((dx,dy,dz))*strength[:,None]

    pts = np.asarray(mesh.pos)*1000-[0, heads.EYES_MM, 0]
    jac = np.stack([(sculpt(pts+v)-sculpt(pts-v))*5 for v in np.eye(3)*.10],axis=1)
    normal = np.linalg.solve(jac,np.asarray(mesh.normal)[:,:,None])[:,:,0]
    mesh.normal[:] = normal/np.linalg.norm(normal,axis=1,keepdims=True)
    mesh.pos[:] = heads._metres(sculpt(pts))


def _nape(mesh, detail):
    # Hair recedes behind each ear, then turns back under the collar.
    angles = np.linspace(1.02,tau-1.02,(9,15,27)[detail])
    levels = ((0,1),(0,.57,1),(0,.24,.53,.74,.92,1))[detail]
    rows = []
    for t in levels:
        row = []
        for a in angles:
            c, s = cos(a), sin(a)
            edge = -76+99*m.smooth(-.59,.49,c)-36*exp(-((c-.24)/.16)**2)
            y = (1-t)*(36+18*c)+t*(edge+4.8*sin(9*a+.45))
            gather = 1-.22*m.smooth(-25,-80,y)-.12*m.smooth(.84,1,t)
            d = gather*(1+.024*cos(13*a+5*t)-.105*m.smooth(.12,.46,c)*m.smooth(7,32,y))
            row.append((93*d*s, y, -9-122*d*c))
        rows.append(row)
    mesh.patch(heads._metres(rows),heads.ROOT,heads.JOINT,reverse=True)
    if detail!=2:
        return
    heads._surface_uv(mesh,[((a-.89)/(tau-1.78),t) for t in levels for a in angles])
    for s in (-1,1):
        # Two curling sideburns sit in front of the ear, the rest sweeps
        # behind it. The upper ends disappear under the hat band.
        for i,path in enumerate([
                [(73,39,-54,8),(80,18,-50,13),(84,3,-40,15),(83,-12,-32,11),(79,-36,-29,1)],
                [(82,34,-30,10),(87,16,-24,14),(88,7,-4,12),(90,4,13,8),(87,-4,25,1)],
                [(83,31,16,12),(90,6,17,16),(87,-14,31,12),(87,-29,25,5),(85,-38,15,1)],
                [(74,26,38,10),(85,4,43,15),(80,-22,54,16),(70,-42,49,11),(73,-56,30,1)],
                [(59,17,57,9),(72,2,68,17),(68,-21,77,14),(55,-50,72,13),(58,-65,49,1)],
                [(38,21,81,12),(48,-4,94,19),(52,-29,91,16),(40,-52,84,12),(45,-72,74,1)],
                [(10,21,96,11),(19,-4,108,19),(26,-31,104,19),(23,-59,95,13),(30,-72,80,1)]]):
            heads._lock(mesh,[(s*x,y+s*sin(i)*2,z,r) for x,y,z,r in path],
                        detail,.94+.06*cos(i*4+s),flat=.54,smooth=2,accent=i<3)


def _cap(mesh, detail):
    # A soft Breton crown, fuller at the front. Pull its top slightly to
    # one side and turn the lower edge under the headband.
    n = (10,16,32)[detail]
    angles = np.linspace(0,tau,n,endpoint=False)
    def dome(a,y,w,d,z):
        c, s = cos(a), sin(a)
        mass = m.smooth(62,115,y)
        tilt = min(1,w/76)
        dent = mass*tilt*(2.3*sin(7*a+.027*y)+1.4*cos(11*a))
        return ((w+dent)*s+4*mass,y+tilt*(c*(14-.08*y)-3*s),-10+z-(d+dent)*c)
    profile = [(26,85,110,0),(26,95,119,0),(32,97,121,0),(56,97,122,0),
               (61,104,127,-2),(72,113,134,-5),(90,116,137,-9),
               (102,113,134,-11),(119,103,127,-12),(134,85,104,-12),
               (144,57,70,-8),(149,26,33,-6),(150,4,6,-5)]
    levels = _cut(profile,detail,[0,1,3,6,8,10,12],[1,3,6,9,12])
    start = len(mesh.index)
    mesh.patch(heads._metres([[dome(a,*r) for a in angles] for r in levels]),
               NAVY,heads.JOINT,lambda i,p:.73+.27*m.smooth(1.63,1.68,p[1]),wrap=True)
    crown = np.asarray(mesh.index[start:]).reshape(-1,3)
    end = len(mesh.pos)-n
    for i in range(1,n-1):
        mesh.index.extend((end,end+i+1,end+i))

    # The bill slopes down at the temples. The visible underside is ink
    # blue and the lip rolls around to the underside at the leading edge.
    u = np.linspace(-1,1,(7,11,19)[detail])
    def brim(t,v,offset):
        x = (85+4*v)*sin(t*1.35)
        inner = -127+78*t*t
        z = inner-v*(55+15*t*t-65*t**4)
        y = 44-15*t*t-4*v+3*sin(pi*v)-3*t+offset
        return (x,y,z)
    edge = [(0,0),(.52,0),(.95,0),(1,-1.5),(1,-5),(.93,-6),(.48,-6),(0,-6)]
    if detail==2:
        mesh.patch(heads._metres([[brim(t,v,h) for t in u] for v,h in edge]),
                   NAVY,heads.JOINT,lambda i,p:1 if i//len(u)<4 else .63,reverse=True)
    else:
        for a,b in [(0,2),(2,5),(5,7)]:
            mesh.patch(heads._metres([[brim(t,v,h) for t in u] for v,h in (edge[a],edge[b])]),
                       NAVY,heads.JOINT,1 if a==0 else .63,reverse=True)
    if not detail:
        return
    # The shipyard's gull and two short gold crests. Follow the seam of
    # the crown so the embroidery reads on the oblique view as well.
    badge = _front(mesh,crown)
    gull = [(-33,102,.4),(-24,100,2.4),(-16,98,3.8),(-9,93,3.2),(-3,87,3.0),
            (2,86,3.7),(9,93,3.7),(20,97,2.8),(32,98,.3)]
    if detail==2:
        smooth = heads._curve([(x,y,0,w) for x,y,w in gull],3)
        gull = [(x,y,w) for x,y,_,w in smooth]
    heads._stripe(mesh,badge,gull,CREAM,1.45)
    for y,w in ((77,15),(71,9)):
        heads._stripe(mesh,badge,[(x,y+1.0*sin(x*.32),1.2) for x in np.linspace(-w,w,7)],
                      BRASS,1.3)
    if detail==2:
        # A turned cord runs from one brass stud to the other.
        arc = np.linspace(-1.36,1.36,25)
        for k in (-1,1):
            rope = [dome(a,46+k*1.8+4.5*sin(a)**2,99,124,0) for a in arc]
            heads._stroke(mesh,rope,[1.76]*len(rope),BRASS,4,.86 if k<0 else 1)
        for s in (-1,1):
            at = heads._metres(dome(s*1.36,51,99,124,0))
            cut._stud(mesh,at,.0069,BRASS,heads.JOINT,(s,0,-.18))
        points = [[brim(t,v,.64) for t in u] for v in (.79,.82)]
        mesh.patch(heads._metres(points),m.INK,heads.JOINT,reverse=True)


def hair(detail):
    mesh = m.Mesh(m.PREFIX[detail]+"HairMariner")
    _nape(mesh,detail)
    _cap(mesh,detail)
    if detail==2:
        heads._tangents(mesh)
    return mesh


def _trousers(mesh, s, detail):
    """Put the taper inside the shaft and blouse spare cloth just above it."""
    def bones(p):
        x,y,_ = p
        if y < .734:
            return m.leg_skin(s,y)
        seam = 1-m.smooth(.0,.082,abs(x))
        return m.skin(7 if s<0 else 10,m.PELVIS,
                      m.smooth(.746,.949,y)+seam*m.smooth(.734,.783,y))

    n = (8,12,18)[detail]
    angles = np.linspace(-pi/2,1.5*pi,n+1)
    stations = [(.296,.094,.018,.056,.062),(.333,.094,.018,.065,.069),
                (.343,.094,.018,.070,.075),(.353,.094,.016,.081,.090),
                (.371,.094,.015,.083,.090),(.386,.094,.012,.075,.083),
                (.406,.095,.005,.080,.088),(.439,.095,-.009,.076,.085),
                (.475,.095,-.019,.079,.084),(.501,.095,-.021,.075,.088),
                (.533,.095,-.021,.079,.094),(.568,.095,-.016,.082,.091),
                (.623,.096,-.008,.085,.097),(.683,.097,-.003,.091,.102),
                (.738,.098,.002,.095,.108)]
    fabric = []
    for y,x,z,w,d in _cut(stations,detail,[0,1,3,6,8,9,10,12,14],[0,3,9,12]):
        row = []
        for a in angles:
            c, u = cos(a),sin(a)
            knee = exp(-((y-.491)/.077)**2)
            gather = exp(-((y-.380)/.057)**2)
            relief = .004*sin(5*a+4*y+s)+.002*cos(9*a+13*y)
            relief += .009*sin(73*y+2*a+.41*s)*gather
            relief += .006*knee*sin(65*y-2*a+.39*s)*(.90-.41*c)
            inset = .010*max(0,-u)**3*(1-m.smooth(.66,.775,y))
            rise = .010*sin(3*a+9*y+s)*gather+.013*knee*sin(a+.7*c+s*.36)
            row.append((s*(x+(w+relief)*u+inset),y+rise,z-(d+relief)*c))
        fabric.append(row)
    # Continue each half into a single saddle. Both inseams end on the
    # same pelvis-weighted centreline so swinging the legs leaves no gap.
    for y,t,gain in ((.786,0,1),(.829,.51,1.02),(.877,1,1),(.952,1,.92)):
        if not detail and y==.829:
            continue
        row = []
        for a in angles:
            angle = (a+pi*.5)*.5
            leg_x = .098*(1+sin(a))
            leg_z = .008-.115*cos(a)
            x = leg_x*(1-t)+.196*gain*sin(angle)*t
            z = leg_z*(1-t)+(.012-.131*gain*cos(angle))*t
            row.append((s*x,y,z))
        fabric.append(row)
    mesh.patch(fabric,m.PANTS,bones,wrap=False,reverse=s<0)
    if detail==2:
        # A faded double felled seam follows the outer meridian through
        # each knee fold, including both live bone weights.
        for dz in (.003,.010):
            rows = [[np.asarray(r[n//2])+(s*.0009,0,dz+v) for v in (-.001,.001)]
                    for r in fabric[1:-1]]
            mesh.patch(rows,m.PANTS,bones,.56,reverse=s<0)


def _boot(mesh, s, detail):
    foot = 9 if s<0 else 12
    def bones(p):
        return m.skin(foot,foot-1,m.smooth(.085,.184,p[1]))
    n = (8,12,20)[detail]
    angles = np.linspace(0,tau,n,endpoint=False)
    def last(y,z,w,d):
        line = []
        for a in angles:
            c, u = cos(a), sin(a)
            arch = 1-m.smooth(.047,.154,y)
            depth = z-d*_power(c,1-.34*arch)
            instep = .073*exp(-((depth-.012)/.059)**2)
            width = w*(1+arch*(.072*c-instep))
            x = .090+.046*(.018-depth)+width*_power(u,1-.24*arch)
            roll = .015*max(0,-(depth+.055)/.144)**3*arch
            ripple = sin(6*a+33*y+s)*m.smooth(.166,.25,y)*.002
            line.append((s*(x+ripple*u),y+roll,depth-ripple*c))
        return np.array(line)
    # Separate the rubber welt from the toe box at a shared rim.
    bottom = [(.005,-.044,.064,.148),(.013,-.044,.067,.150),
              (.018,-.044,.065,.148),(.031,-.044,.068,.151),
              (.038,-.044,.069,.151),(.042,-.044,.063,.147)]
    base = [last(*r) for r in _cut(bottom,detail,[0,1,4,5],[0,4])]
    start = len(mesh.pos)
    mesh.patch(base,m.SOLE,bones,wrap=True,reverse=s<0)
    for i in range(1,n-1):
        pair = (i,i+1) if s>0 else (i+1,i)
        mesh.index.extend((start,start+pair[0],start+pair[1]))
    upper = [(.042,-.044,.063,.147),(.054,-.044,.064,.147),
             (.070,-.042,.063,.144),(.086,-.035,.061,.134),
             (.097,-.019,.057,.118),(.118,.003,.055,.092),
             (.145,.019,.052,.073),(.159,.019,.054,.071),
             (.176,.019,.052,.067),(.193,.017,.056,.069),
             (.220,.016,.054,.067),(.271,.017,.066,.076),
             (.310,.017,.073,.082),(.332,.017,.074,.083),
             (.336,.017,.055,.061)]
    leather = [last(*r) for r in _cut(upper,detail,[0,2,4,6,8,11,13,14],[0,2,5,8,13])]
    if not detail:
        leather[0] = base[-1]
    mesh.patch(leather,m.SHOE,bones,wrap=True,reverse=s<0)
    # Darkened toe guard, heel counter and a turned top with pull tabs.
    cuff = [(.299,.017,.072,.082),(.305,.017,.077,.085),
            (.332,.017,.078,.087),(.338,.017,.073,.081),(.338,.017,.061,.069)]
    mesh.patch([last(*r) for r in _cut(cuff,detail,[1,2,4],[1,2,4])],
               LEATHER,bones,.88,wrap=True,reverse=s<0)
    if detail!=2:
        return
    mesh.patch([last(y,-.044,.069,.152) for y in (.031,.034)],m.THREAD,
               bones,.69,wrap=True,reverse=s<0)
    for j in (0,n//2):
        columns = np.arange(j-3,j+4)
        box = [last(y,z,w+.0017,d+.0021)[columns] for y,z,w,d in upper[:5]]
        mesh.patch(box,m.SHOE,bones,.60,reverse=s<0)
        mesh.patch([box[-1]+(0,-.002,-.0004 if j==0 else .0004),box[-1]],
                   LEATHER,bones,reverse=s<0)
    loop = [(.311,.078),(.348,.084),(.358,.081),(.361,.074),(.354,.068),(.328,.067)]
    mesh.patch([[(s*(.091+w),y,z) for z in (.001,.032)] for y,w in loop],
               m.SHOE,bones,reverse=s<0)
    cut._stud(mesh,np.array([s*.170,.320,.017]),.005,BRASS,bones,(s,0,0),7)


def _keyring(mesh,surface,detail):
    """A leather tab secured through the pocket flap. Both workshop keys
    use the pelvis joint, held clear of the folds over the moving thigh.
    """
    fixed = m.skin(m.PELVIS)
    tab = [[surface(y,a,d) for a in (.32,.39,.46)]
           for y,d in [(.992,.019),(.995,.029),(1.017,.031),(1.047,.028),(1.055,.006)]]
    mesh.patch(tab,LEATHER,cut._torso,reverse=True)
    cut._stud(mesh,tab[3][1],.0053,BRASS,cut._torso,(-.38,0,-.92),7)
    origin = tab[1][1]+np.array([.0,-.011,-.0008])
    axis = np.array([-.38,0,-.925])
    lateral = np.array([.925,0,-.38])
    up = np.array([0,1,0])
    n = 15 if detail==2 else 9
    ring = [origin+.015*(lateral*cos(a)+up*sin(a)) for a in np.linspace(0,tau,n)]
    mesh.stroke(ring,[.0021]*n,STEEL,fixed,facets=5 if detail==2 else 4)
    # One darkened brass blank, one bright nickel blank. Their notches
    # face outward and each bow loops through the split ring.
    for sign,slot in ((-1,BRASS),(1,STEEL)):
        base = origin+sign*.007*lateral-.021*up+(.003*sign+.003)*axis
        vertical = m.norm(up-lateral*(.30*sign-.061))
        across = np.cross(vertical,-axis)
        bow = [base+.009*(across*cos(a)+vertical*sin(a)) for a in np.linspace(0,tau,n)]
        mesh.stroke(bow,[.0026]*n,slot,fixed,facets=4)
        width = [(6,4),(12,4),(27,3),(30,6),(33,4),(35,6),(38,5),(40,2)]
        blade = [[base+.001*(-h*vertical+w*across+z*axis)
                  for w,z in ((-3,1),(r,1),(r,-1),(-3,-1))]
                 for h,r in _cut(width,detail,[0,3,7],[])]
        mesh.patch(blade,slot,fixed,wrap=True,reverse=True)


def _welt(mesh,surface,detail):
    # Waterproof slanted breast pocket, recessed tape and a folded zip pull.
    def seam(t,y,d):
        return surface(1.217+.028*t+y,.444+.494*t,d)
    count = 10 if detail==2 else 6
    across = np.linspace(0,1,count)
    def panel(controls,slot,shade):
        mesh.patch([[seam(t,y,d) for t in across] for y,d in controls],
                   slot,cut._torso,shade)
    panel([(-.016,.002),(-.012,.011),(.009,.013),(.016,.000)],m.TRIM,.97)
    panel([(-.003,.014),(.003,.014)],NAVY,.93)
    if detail==2:
        panel([(.006,.014),(.008,.014)],m.THREAD,.95)
        for t in np.linspace(.212,.916,15):
            mesh.patch([[seam(u,y,.0146) for u in (t,t+.021)]
                        for y in (-.0016,.0016)],STEEL,cut._torso,.73)
    tab = [seam(.116,y,d) for y,d in ((.002,.016),(-.008,.021),(-.019,.024),(-.030,.023))]
    mesh.stroke(tab,[.005,.004,.004,.005],BRASS,cut._torso,facets=6,flat=.49)
    mesh.stroke(tab[2:],[.004,.006],LEATHER,cut._torso,facets=6,flat=.54)


def _jacket(mesh,detail):
    profile = [(.858,.222,.168,.006),(.864,.225,.171,.006),
               (.887,.224,.170,.006),(.932,.220,.168,.006),
               (.991,.212,.165,.003),(1.034,.207,.161,.000),
               (1.072,.207,.164,-.005),(1.117,.203,.166,-.007),
               (1.152,.206,.163,-.009),(1.184,.209,.162,-.008),
               (1.236,.214,.165,-.006),(1.280,.216,.159,-.004),
               (1.318,.214,.143,-.003),(1.351,.205,.126,.000),
               (1.373,.190,.105,.001),(1.393,.148,.086,.002),
               (1.410,.111,.077,.001),(1.420,.068,.061,.000)]
    levels = _cut([p[0] for p in profile],detail,
                  [0,3,5,7,9,10,12,14,15,17],[0,4,7,10,12,14,17])
    outline = cut._curve(profile)
    def gap(y):
        return (.026+.19*m.smooth(.939,.852,y)+.41*m.smooth(1.091,1.337,y)
                +.61*m.smooth(1.33,1.42,y))
    def cloth(y,a,d=0):
        w,r,z = outline(y)
        c, u = cos(a), sin(a)
        front = max(0,c)
        flank = abs(u)**3
        waist = exp(-((y-1.114)/.119)**2)
        hem = 1-m.smooth(.858,1.163,y)
        fold = .0087*flank*waist*sin(58*y-5*c+.32*u)
        fold += (.0053*sin(9*a+3*y)+.0041*cos(13*a-6*y))*hem
        fold += .0057*sin(51*y+8*abs(u)-.91*u)*front*waist
        fold += .006*exp(-((y-1.303)/.088)**2)*cos(8*a+3*y)
        rise = hem*(.007*sin(4*a+1.4)+.010*cos(3*a)+.027*flank)
        rise -= .018*flank*exp(-((y-1.362)/.041)**2)
        return np.array([(w+d+fold)*u,y+rise,z-(r+d+fold)*c])
    n = (12,18,32)[detail]
    def ring(y,d=0):
        return np.array([cloth(y,a,d) for a in np.linspace(gap(y),tau-gap(y),n+1)])
    shell = [ring(y) for y in levels]
    holes = cut._armholes(mesh,shell,levels,m.TOP,cut._torso,
                          lambda i,p:.98-.09*m.smooth(.144,.206,abs(p[0])),detail)

    # The upper storm flap is open, revealing the striped rib jersey. The
    # collarbone loop has the same weights and normals as the moving neck.
    arc = np.linspace(-1,1,(5,7,13)[detail])
    def shirt(y,turn=0,lift=0):
        return [cloth(y+turn*t*t,.75*t,-.022+lift) for t in arc]
    top = [shirt(y) for y in levels if 1.034<=y<=1.319]+[shirt(1.354,.032)]
    mesh.patch(top,m.UNDER,cut._torso,.89)
    if detail:
        rib = [shirt(y,.032,d) for y,d in
               ((1.342,.001),(1.346,.004),(1.358,.004),(1.360,-.003))]
        mesh.patch(rib,NAVY,cut._torso)
    _neckline(mesh,shirt(1.354,.032,-.002),detail)
    # Split the front just below the last fastener so both hem panels
    # can swing independently with the legs.
    mesh.patch([[cloth(y,u*gap(y),-.005) for u in (-1,0,1)]
                for y in levels if y<=1.12],m.TRIM,cut._torso,.77)
    if detail:
        mesh.patch([ring(.858,-.045)+(0,.007,0),shell[0]],m.TRIM,cut._torso,.58)
        if detail==2:
            mesh.patch([ring(.883,.0020),ring(.885,.0020)],m.TOP,cut._torso,.58)
    # Roll the heavy stand away from the back of the neck.
    stand = [(1.372,.121,.100),(1.401,.110,.091),(1.431,.093,.083),
             (1.451,.089,.078),(1.456,.081,.072),(1.408,.049,.048)]
    collar = [[(sin(a)*w,y-.027*max(0,cos(a)),.005-d*cos(a))
               for a in np.linspace(.80,tau-.80,(9,13,21)[detail])]
              for y,w,d in _cut(stand,detail,[0,3,5],[0,3,5])]
    mesh.patch(collar,m.TRIM,cut._torso,.92)
    if detail==2:
        # A vented yoke sheds rain down the back, slightly longer in
        # the middle. It stops short of both articulated armholes.
        flap = [[cloth(y-.017*max(0,-cos(a))**4,a,d)
                 for a in np.linspace(2.26,tau-2.26,14)]
                for y,d in [(1.244,.001),(1.247,.012),(1.258,.013),
                            (1.298,.009),(1.345,.007),(1.365,-.002)]]
        mesh.patch(flap,m.TOP,cut._torso)
        mesh.patch([flap[2],np.asarray(flap[2])+(0,.002,0)],m.TOP,cut._torso,.52)
    for s in (-1,1):
        def surface(y,a,d=0):
            return cloth(y,s*a,d)
        edge = [(-.015,-.029),(-.029,.001),(.008,.005),(.140,.004),(.147,-.001)]
        if s<0:
            edge = [(a+.023,d-.003) for a,d in edge]
        facing = [[surface(y,gap(y)+a,d) for a,d in _cut(edge,detail,[0,1,3],[0,3])]
                  for y in levels]
        mesh.patch(facing,m.TOP,cut._torso,.90,reverse=s<0)
        # Raised weather collar with the front corner folded outwards.
        leaf = np.array([
            [[70,1300,-164],[90,1303,-156],[123,1314,-148]],
            [[75,1341,-142],[105,1344,-136],[145,1338,-111]],
            [[66,1382,-108],[99,1384,-100],[151,1375,-70]],
            [[61,1418,-78],[90,1417,-70],[134,1406,-26]],
            [[68,1444,-46],[85,1449,-29],[104,1427,25]],
        ],dtype=float)
        leaf *= (s*.001,.001,.001)
        mesh.patch([[p,p*(.60,1,.41)-(0,.019,0)] for p in leaf[1:,0]],
                   m.TRIM,cut._torso,.75,reverse=s>0)
        if detail:
            cut._turned_panel(mesh,leaf,s,detail,True,m.TOP)
        else:
            mesh.patch(leaf[::2],m.TOP,cut._torso,reverse=s<0)
        if not detail:
            continue
        cut._pocket(mesh,surface,.907,1.061,.234,1.01,s,m.TOP,m.TRIM,
                    cut._torso,detail,True,.014)
        if s<0:
            _keyring(mesh,surface,detail)
        else:
            _welt(mesh,surface,detail)
        if detail==2:
            # Offset the front snaps to one side of the windproof fold.
            side = [surface(y,gap(y)+.114,.006) for y in levels[:-2]]
            mesh.patch([[p,p+(s*.0018,0,.0001)] for p in side],
                       m.TRIM,cut._torso,.78,reverse=s<0)
            for y in (.924,1.010,1.096,1.180,1.264):
                p = surface(y,gap(y)+.054,.007)
                axis = (s*sin(gap(y)),0,-cos(gap(y)))
                cut._stud(mesh,p,.0079,BRASS if s>0 else LEATHER,cut._torso,axis,7)
                if s<0:
                    cut._stud(mesh,p+np.asarray(axis)*.0034,.0042,BRASS,cut._torso,axis,6)
    return holes


def _sleeve(mesh,s,detail,hole):
    def bones(p):
        return m.arm_skin(s,p[1])
    # A bent elbow compresses the oilcloth into oblique creases. The
    # buttoned tab holds the loose sleeve above a snug inner cuff.
    stations = [(.867,.286,-.025,.022,.023),(.865,.286,-.025,.046,.042),
                (.871,.286,-.025,.051,.047),(.910,.284,-.022,.054,.051),
                (.919,.283,-.020,.050,.047),(.932,.281,-.017,.061,.055),
                (.954,.279,-.013,.064,.059),(.977,.276,-.007,.056,.055),
                (1.008,.272,-.002,.063,.060),(1.046,.267,.004,.068,.065),
                (1.077,.262,.011,.071,.070),(1.098,.259,.011,.063,.068),
                (1.124,.254,.010,.067,.067),(1.152,.251,.008,.075,.075),
                (1.175,.248,.007,.072,.077)]
    n = len(hole) if hole is not None else 7
    angles = np.linspace(-pi/2,1.5*pi,n,endpoint=False)
    def cuff(row):
        y,x,z,w,d = row
        line = []
        elbow = exp(-((y-1.11)/.081)**2)
        for a in angles:
            c, u = cos(a),sin(a)
            ripple = .0032*sin(5*a+11*y)*m.smooth(.89,.97,y)
            ripple += .0065*elbow*sin(67*y+2*a+.29*s)
            rise = .006*u-.004*c+.010*elbow*sin(2*a+17*y+.51*s)
            line.append((s*(x+(w+ripple)*u),y+rise,z-(d+ripple)*c))
        return line
    fabric = [cuff(r) for r in _cut(stations,detail,[0,1,3,5,7,9,11,12,14],[1,5,9,12,14])]
    if hole is not None:
        cut._set_in_sleeve(mesh,s,fabric,hole,m.TOP,bones,detail,1.13)
    else:
        fabric.extend(cuff(r) for r in [(1.264,.232,.003,.082,.085),
                      (1.330,.216,.001,.088,.085),(1.383,.195,.0,.059,.047),
                      (1.399,.179,.0,.008,.007)])
        mesh.patch(fabric,m.TOP,bones,wrap=True,reverse=s<0)
    if detail!=2:
        return
    def tab(y,a,d):
        return np.array([s*(.285+d*sin(a)),y+.006*sin(a)-.004*cos(a),-.023-(d-.004)*cos(a)])
    flap = [[tab(y,a,d) for a in np.linspace(.36,2.52,10)]
            for y,d in [(.873,.050),(.876,.055),(.901,.057),(.904,.052)]]
    mesh.patch(flap,m.TRIM,bones,reverse=s<0)
    cut._stud(mesh,tab(.888,.69,.057),.0072,BRASS,bones,(s*.64,0,-.77),7)


def body(mesh,detail):
    _features(mesh,detail)
    holes = _jacket(mesh,detail)
    for side in (-1,1):
        _sleeve(mesh,side,detail,holes.get(side))
        cut._hand(mesh,"niko",side,detail)
        _trousers(mesh,side,detail)
        _boot(mesh,side,detail)
