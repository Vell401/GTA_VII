"""Marea's five principal costumes, cut in the boardwalk rig's rest pose.

Heights and offsets are in metres. The same section curves drive the cloth,
stitched panels and hems so they can be sampled at three resolutions. The
neck, face and hair are separate parts of the cast.
"""
from math import cos, exp, pi, sin, tau

import numpy as np

import make_walker_models as m


BLACK, CREAM, GOLD, BELT = 21, 22, 23, 24
BLUSH, ACCENT, STEEL = 29, 30, 31


def _torso(p):
    if p[1] < .926:
        # A long overshirt is carried forward by the moving thigh.
        swing = (1-m.smooth(.803,.926,p[1]))*m.smooth(.02,.105,abs(p[0]))
        return m.skin(m.PELVIS,7 if p[0]<0 else 10,swing)
    return m.body_skin(p[1])


def _curve(rows):
    """Interpolate cross-sections once per height, including panel edges."""
    data = np.asarray(rows)
    cache = {}

    def at(y):
        if y not in cache:
            cache[y] = tuple(np.interp(y, data[:, 0], column) for column in data.T[1:])
        return cache[y]
    return at


def _strip(mesh, surface, levels, lo, hi, count, slot, bones, side=1, lift=0, shade=1):
    """A panel in the angular coordinates of its underlying garment."""
    mesh.patch([[surface(y, a, lift) for a in np.linspace(lo, hi, count+1)]
                for y in levels], slot, bones, shade, reverse=side < 0)


def _stud(mesh, point, radius, slot, bones, normal=(0, 0, -1), n=9):
    """A low domed snap. The last ring is filled with a fan."""
    axis = m.norm(np.array(normal, dtype=float))
    across = m.norm(np.cross(axis, (0, 1, 0)))
    up = np.cross(across, axis)
    # Tiny eyelets and the dark socket inside a snap only need one bevel.
    section = [(-.12,1),(.38,.76)] if n<=7 else [(-.12,1),(.31,.87),(.43,.52)]
    rings = [[point + radius*(depth*axis + width*(cos(t)*across + sin(t)*up))
              for t in np.linspace(0, tau, n, endpoint=False)]
             for depth, width in section]
    mesh.patch(rings, slot, bones, wrap=True)
    end = len(mesh.pos)-n
    for i in range(1, n-1):
        mesh.index.extend((end, end+i+1, end+i))


def _seam(mesh, path, width, slot, bones, shade=.85):
    mesh.stroke(path, [width]*len(path), slot, bones, shade, 4)


def _pocket(mesh, surface, low, high, left, right, side, slot, thread, bones, detail,
            flap=False, lift=.007):
    """Turned edges and a shallow box pleat, or a pointed patch pocket."""
    count = 6 if detail == 2 else 4
    def edge(y, d, dip=0):
        return [surface(y - dip*(1-abs(2*t-1)), left+(right-left)*t,
                        d * (.38 + .62*min(1, t*count, (1-t)*count)))
                for t in np.linspace(0, 1, count+1)]
    dip = .004 if flap else .014
    fabric = [edge(low, .001, dip), edge(low+.006, lift, dip),
              edge((low+high)*.5, lift*1.14), edge(high, lift)]
    if detail==2:
        fabric.insert(2,edge(low+(high-low)*.24,lift))
        fabric.insert(-1,edge(low+(high-low)*.77,lift))
    mesh.patch(fabric, slot, bones, .93, reverse=side < 0)
    if detail == 2:
        _seam(mesh, fabric[1], .00125, thread, bones)
        for i in (0, -1):
            _seam(mesh, [row[i] for row in fabric[1:]], .0012, thread, bones)
            # Turn the gussets in against the garment at both edges.
            fold = [row[i] for row in fabric]
            angle = (left if i==0 else right)
            normal = np.array([side*sin(angle),0,-cos(angle)])
            mesh.patch([[p,p-normal*(lift*.50+.003)] for p in fold],
                       slot,bones,.67,reverse=(side<0)!=(i==0))
    if flap:
        rows = [edge(high-.042, lift*1.5, .006), edge(high-.035, lift*1.65, .006),
                edge(high+.004, lift*.9), edge(high+.007, .001)]
        mesh.patch(rows, slot, bones, reverse=side < 0)
        _stud(mesh, rows[1][count//2], .0065, m.METAL, bones,
              (side*sin((left+right)*.5), 0, -cos((left+right)*.5)), 7)
    elif detail == 2:
        _seam(mesh, fabric[-1], .002, thread, bones)


def _hand(mesh, role, side, detail):
    bone = m.skin(4 if side < 0 else 6)
    lea = role == "lea"
    # Leave room for the wrist-driven spread and uncurl in walker_rig.
    open_hand = lea and side > 0
    scale = .94 if lea else 1

    def point(x, y, z):
        return np.array([side*(.286+x*scale), .88+(y-.88)*scale, -.025+z*scale])

    def section(y, x, z, w, d):
        px, py, pz = point(x, y, z)
        return py, px, pz, w*scale, d*scale

    def cap(start,n):
        for i in range(1,n-1):
            mesh.index.extend((start,start+i,start+i+1))

    if not detail:
        mesh.profile([section(.748, -.016, .009, .008, .016),
                      section(.80, -.002, 0, .018, .037),
                      section(.842, 0, -.004, .022, .044),
                      section(.90, .001, 0, .026, .028)], m.SKIN, bone, 6)
        return

    def palm(p,a,i):
        x,y,z = p
        # A cupped palm, thenar and hypothenar pads, and an oblique row of
        # knuckles. The outer metacarpals sit slightly behind the index.
        knuckles = m.smooth(.84,.80,y)
        t = cos(a)
        pad = max(0,-side*sin(a))
        hollow = exp(-((y-.839)/.020)**2)
        x += side*(.004*hollow*pad*(1-2.7*t*t) - .006*knuckles*t*t)
        x -= side*.009*pad*max(0,t)*hollow
        x += side*.002*cos(3*pi*t)*knuckles*abs(sin(a))
        y += knuckles*(.009*t*t-.004*t+.002*sin(3*pi*t))
        return x,y,z

    start = len(mesh.pos)
    segments = 16 if detail==2 else 8
    mesh.profile([section(*r) for r in [
        (.791,-.001,.001,.010,.030),(.800,.001,0,.015,.039),
        (.814,.002,-.001,.018,.042),(.838,-.003,-.003,.021,.040),
        (.862,-.002,-.003,.022,.033),(.877,0,0,.022,.028),
        (.894,0,.002,.024,.027)]],m.SKIN,bone,segments,palm,
        shade=lambda i,p:.98-.12*exp(-((p[1]-.803)/.009)**2))
    cap(start,segments)

    # Each row follows a different knuckle, proximal and distal bend. The
    # thumbnail side of each finger rolls out of sight as the fingers curl.
    # base height, depth, length, radius, fan, relaxed curl
    fingers = [(.812,-.030,.076,.0105,-.011,.020),
               (.809,-.009,.083,.0104,-.002,.027),
               (.813,.011,.078,.0095,.003,.034),
               (.821,.029,.065,.0083,.013,.039)]
    for i,(base,z,length,width,fan,curl) in enumerate(fingers):
        if open_hand:
            curl = (.022,.025,.032,.038)[i]
            fan *= .67
        else:
            fan *= .32
            length -= .004*i
        def center(t):
            bend = .22*t + .43*max(0,t-.36)/.64 + .35*max(0,t-.72)/.28
            depth = z + fan*t + .002*sin(t*pi+i*.3)
            return point(.001-.004*(z/.030)**2-curl*bend,base-t*length,depth)
        keys = [(0,.99),(.22,.96),(.43,.91),(.62,.81),(.78,.76),(.91,.70),(.98,.49),(1,.11)]
        if detail==1:
            keys = keys[::2]+keys[-1:]
        path = [center(t) for t,_ in keys]
        n = 7 if detail==2 else 5
        mesh.stroke(path,[w*width*scale for _,w in keys],m.SKIN,bone,
                    lambda j,p:.85+.15*m.smooth(.808,.79,p[1]),n,flat=.94)
        cap(len(mesh.pos)-n,n)
        if detail==2:
            axis = m.norm(path[-2]-path[-4])
            rim = m.norm(np.cross(axis,[side,0,0]))
            back = m.norm(np.cross(rim,axis))
            nail = [[center(t)+width*scale*(back*height+rim*sign*size) for sign in (-1,1)]
                    for t,height,size in [(.77,.74,.34),(.88,.734,.49),(.965,.58,.34)]]
            mesh.patch(nail,BLUSH,bone,reverse=True)
    # Opposed thumb grows from the palm pad, first metacarpal angled out.
    spread = .009 if open_hand else 0
    thumb = [(-.009,.854,-.017),(-.012,.839,-.033),(-.017,.824,-.044-spread*.44),
             (-.023,.814,-.052-spread*.81),(-.030,.801,-.054-spread),
             (-.032,.797,-.053-spread),(-.033,.795,-.051-spread)]
    n = 8 if detail==2 else 5
    mesh.stroke([point(*p) for p in thumb],[r*scale for r in [.016,.016,.013,.011,.010,.007,.002]],
                m.SKIN,bone,.96,n)
    cap(len(mesh.pos)-n,n)


def _armholes(mesh, points, heights, slot, bones, shade, detail, wrap=False, underarm=1.190):
    """Cut two symmetric openings in a sampled yoke. The returned loops
    run from the armpit over the front of the shoulder towards the back.
    All retained vertices keep the smooth normals of the uncut garment.
    """
    points = np.asarray(points)
    rows,cols,_ = points.shape
    width = cols if wrap else cols-1
    start = len(mesh.pos)
    offset = len(mesh.index)
    if not detail:
        mesh.patch(points,slot,bones,shade,wrap)
        return {}
    low = int(np.argmin(np.abs(np.array(heights)-underarm)))
    # Stop on the outer deltoid, before the yoke turns in towards the neck.
    high = int(np.argmin(np.abs(np.array(heights)-1.373)))
    # Keep a generous margin between the armhole and the placket, even
    # where the front opening widens towards the collar.
    half = 2 if detail==2 or width>=22 else 1
    mid = int(np.argmax(points[(low+high)//2,:,0]))
    keep = np.ones((rows-1,width),dtype=bool)
    loops = {}
    for side in (-1,1):
        j = mid if side>0 else width-mid
        left,right = j-half,j+half
        keep[low:high,left:right] = False
        outline = [(low,k) for k in range(j, left, -1)]
        outline += [(i,left) for i in range(low,high)]
        outline += [(high,k) for k in range(left,right)]
        outline += [(i,right) for i in range(high,low,-1)]
        outline += [(low,k) for k in range(right,j,-1)]
        if side<0:
            outline = [outline[0]]+outline[:0:-1]
        # Round the four corners without altering the neighbouring seams.
        original = np.array([points[i,k] for i,k in outline])
        rise = np.ptp(original[:,1])
        center = (original.max(axis=0)+original.min(axis=0))*.5
        depth = np.ptp(original[:,2])*.5
        for a,(i,k) in enumerate(outline):
            if i in (low,high) and k in (left,right):
                points[i,k] = .52*original[a]+.24*(original[a-1]+original[(a+1)%len(outline)])
            angle = tau*a/len(outline)-pi/2
            points[i,k,1] += .55*(center[1]+.5*rise*sin(angle)-points[i,k,1])
            points[i,k,2] += .43*(center[2]-depth*cos(angle)-points[i,k,2])
        loops[side] = [i*cols+k for i,k in outline]
    mesh.patch(points,slot,bones,shade,wrap)
    cells = np.asarray(mesh.index[offset:]).reshape(rows-1,width,6)
    used, remap = np.unique(cells[keep].ravel()-start,return_inverse=True)
    mesh.index[offset:] = (start+remap.ravel()).tolist()
    for data in (mesh.pos,mesh.normal,mesh.uv,mesh.rig):
        data[start:] = [data[start+i] for i in used]
    return {s:start+np.searchsorted(used,loop) for s,loop in loops.items()}


def _set_in_sleeve(mesh, side, fabric, hole, slot, bones, detail, fullness=1):
    """Fit the sleeve cap to the shoulder. The inner arm has a shorter
    path than the deltoid and the skin weights follow each path separately.
    """
    n = len(hole)
    top = np.asarray([mesh.pos[i] for i in hole])
    cuff = np.asarray(fabric[-1])
    a = np.linspace(-pi/2,1.5*pi,n,endpoint=False)
    outward = np.maximum(0,np.sin(a))
    inner = np.maximum(0,-np.sin(a))
    bow = np.stack([side*fullness*(.009+.016*outward-.010*inner),
                    .030*outward**1.5,
                    -.018*fullness*np.cos(a)],axis=1)
    levels = (.23,.47,.70,.87,.966,1.) if detail==2 else (.36,.72,1.)
    for t in levels:
        cap = (1-t)*cuff+t*top+sin(pi*t)*bow
        if t<1:
            # Cloth pulled towards the front of the armpit forms one long
            # diagonal ridge. A shallow recess marks the stitched armhole.
            tuck = .005*np.sin(10*t+2.6*np.sin(a))*np.cos(a)**2*sin(pi*t)
            cap[:,0] += side*tuck*np.sin(a)
            cap[:,2] -= tuck*np.cos(a)
        fabric.append(cap)
    start = len(mesh.pos)
    mesh.patch(fabric,slot,bones,lambda i,p:.96-.10*max(0,cos(p[1]*68+3*p[2]))**4,True,side<0)
    # At the material split duplicate positions but use exactly the weights
    # of the torso. It stays closed even at the crest of a greeting wave.
    for r,t in enumerate(levels):
        for j,index in enumerate(hole):
            k = start+(len(fabric)-len(levels)+r)*n+j
            if t==1:
                mesh.rig[k] = mesh.rig[index]
                seam = m.norm(mesh.normal[k]+mesh.normal[index])
                mesh.normal[k] = m.norm(mesh.normal[k]+seam)
                mesh.normal[index] = m.norm(mesh.normal[index]+seam)
                mesh.uv[k] = (mesh.uv[k][0],.78)
            else:
                weight = m.smooth(.23,1,t)
                mesh.rig[k] = (((3 if side<0 else 5)+.12+.46*weight)/16,(m.CHEST+.5)/16)
                if t>.95:
                    mesh.uv[k] = (mesh.uv[k][0],.62)


def _arm(mesh, role, side, detail, hole=None):
    bone = lambda p: m.arm_skin(side,p[1])
    short = role in ("shore","niko")
    lea = role == "lea"
    if short or lea:
        arm = [(.864,.286,-.025,.024,.026),(.889,.286,-.024,.027,.029),
               (.926,.282,-.019,.030,.031),(.973,.276,-.009,.036,.034),
               (1.028,.271,.002,.046,.042),(1.064,.264,.006,.049,.045),
               (1.092,.259,.010,.046,.046),(1.119,.254,.012,.042,.044),
               (1.15,.250,.008,.045,.047),(1.179,.245,.005,.046,.048)]
        # Stop just inside the rolled lining.
        if lea:
            arm = arm[:5]
        gain = .84 if lea else 1.035 if role=="niko" else .97
        mesh.profile([(y,side*x,z,w*gain,d*gain) for y,x,z,w,d in arm],
                     m.SKIN,bone,[6,10,16][detail],
                     lambda p,a,i: (p[0],p[1],p[2]-.004*sin(2*a)*sin(11*p[1])))
    if role == "niko" and side < 0 and detail:
        # Leather watch strap, brass bezel and porcelain face.
        mesh.profile([(.908,-.285,-.021,.034,.035),(.930,-.282,-.018,.036,.036)],
                     BELT,bone,14)
        axis = np.array([-.65,.05,-.76])
        center = np.array([-.306,.919,-.044])
        _stud(mesh,center,.022,GOLD,bone,axis,14)
        _stud(mesh,center+axis*.007,.017,CREAM,bone,axis,12)
        if detail == 2:
            at = center+axis*.015
            _seam(mesh,[at+(-.006,.007,.005),at,at+(.007,.009,-.006)],.0011,BELT,bone)
            for t in (0,pi*.5,pi,pi*1.5):
                mark = np.array([-.76*cos(t),sin(t),.65*cos(t)])
                _seam(mesh,[at+.011*mark,at+.013*mark],.00075,BELT,bone)
    long = [(.880,.286,-.025,.032,.033),(.888,.286,-.025,.038,.038),
            (.941,.282,-.018,.042,.043),(.95,.282,-.019,.055,.052),
            (.966,.281,-.017,.067,.062),(.986,.279,-.013,.071,.064),
            (1.008,.275,-.009,.060,.060),(1.030,.270,-.002,.068,.064),
            (1.050,.267,.003,.067,.067),(1.068,.265,.008,.061,.061),
            (1.086,.263,.015,.071,.072),(1.108,.261,.017,.075,.075),
            (1.128,.259,.013,.067,.066),(1.145,.256,.004,.064,.067),
            (1.17,.251,.006,.070,.073),(1.206,.244,.004,.073,.077)]
    cap = [(1.254,.232,.002,.075,.079),(1.306,.218,0,.075,.082),
           (1.346,.199,0,.073,.078),(1.372,.185,0,.061,.066),
           (1.387,.171,0,.044,.050),(1.397,.151,0,.020,.023)]
    if short:
        rows = [(1.118,.254,.011,.072,.077),(1.12,.254,.011,.081,.086),
                (1.151,.249,.008,.080,.086),(1.156,.248,.007,.077,.083),
                (1.198,.240,.004,.075,.081)] + cap
    elif lea:
        rows = [(.947,.28,-.015,.042,.045),(.956,.28,-.014,.062,.060),
                (.973,.279,-.013,.069,.066),(1.012,.274,-.006,.066,.067),
                (1.023,.272,-.004,.054,.058)] + long[7:] + cap
    else:
        rows = long+cap
    curve = _curve(rows)
    def cloth(y, a, lift=0):
        x,z,w,d = curve(y)
        strength = m.smooth(.939,1.005,y)*(1-m.smooth(1.19,1.317,y))
        # Bias the leather compression folds across the bent elbow, pulling
        # down towards the inner elbow and gathering fabric over the cuff.
        drift = .016*sin(a+side*.4+(y-1)*21)+.006*cos(3*a-8*y)
        relief = (.006*cos(4*a+11*y)+.005*sin(2*a+53*y+side))*strength
        relief += .0033*sin(6*a+8*y)*m.smooth(.944,1.002,y)
        if short:
            drift = .027*sin(a)+.004*cos(a*3+side)
            relief = .004*cos(5*a+2*y)+.003*sin(4*a+y)
            strength = 1-m.smooth(1.12,1.3,y)
        shoulder = m.smooth(1.1,1.33,y)
        x -= (.025 if lea else .014)*shoulder
        w *= (1-.119*shoulder)*(.87 if lea else .97)
        d *= .90 if lea else .96
        # A long tension fold runs from the armpit onto the front of the
        # biceps. Its edge flattens under the weight of the hanging sleeve.
        relief += .006*sin(45*(y-1.228)+4.2*sin(a)+.38*side)*max(0,cos(a))**2*exp(-((y-1.233)/.10)**2)
        d += .005*exp(-((y-1.275)/.069)**2)*cos(a)
        cap_taper = 1-m.smooth(1.334,1.397,y)
        relief *= cap_taper
        slope = (.014+.014*sin(a)*cap_taper)*shoulder
        return np.array([side*(x+(w+lift+relief)*sin(a)),y+drift*strength-slope,
                         z-(d+lift+relief)*cos(a)])
    n = [7,12,20][detail]
    heights = [r[0] for r in rows]
    if detail < 2:
        heights = sorted(set(heights[::2 if detail else 4]+[rows[-1][0],rows[2][0]]))
        if lea and detail:
            heights = sorted(set(heights+[1.012,1.023]))
    color = m.TRIM if role == "bay" else m.TOP
    if hole is not None:
        n = len(hole)
        heights = [y for y in heights if y<=(1.156 if short else 1.145)]
        angles = np.linspace(-pi/2,1.5*pi,n,endpoint=False)
        fabric = [[cloth(y,a) for a in angles] for y in heights]
        _set_in_sleeve(mesh,side,fabric,hole,color,bone,detail,.90 if lea else 1)
    else:
        angles = np.linspace(0,tau,n,endpoint=False)
        mesh.patch([[cloth(y,a) for a in angles] for y in heights],
                   color,bone,.95,True,side<0)
    if not short and not lea:
        mesh.profile([(.872,side*.286,-.026,.032,.034),(.876,side*.287,-.025,.039,.040),
                      (.883,side*.287,-.025,.042,.043),(.932,side*.283,-.020,.045,.046),
                      (.944,side*.282,-.018,.044,.045)],ACCENT,bone,n)
        if role=="bay":
            def wrist(h):
                t = (h-.883)/.049
                return (h,side*(.287-.004*t),-.025+.005*t,.0435+.003*t,.0445+.003*t)
            for h in (.889,.912):
                mesh.profile([wrist(h),wrist(h+.010)],m.TRIM,bone,n)
    if short or lea:
        # Return the hem into the arm, even on the inside of a waving elbow.
        # Keep the inner ring under the skin, independent of the cloth folds.
        y,x,z,r = (.968,.277,-.010,.014) if lea else (1.141,.251,.009,.019)
        lining = [[(side*(x+r*sin(a)),y,z-r*cos(a)) for a in angles]]
        if short:
            lining.append([cloth(1.118,a,-.012)+(0,.003,0) for a in angles])
        lining.append([cloth(heights[0],a) for a in angles])
        mesh.patch(lining,color,bone,.36,wrap=True,reverse=side<0)
    if detail:
        edge = 1.151 if short else 1.012 if lea else .952
        if detail==2 or short:
            _strip(mesh,cloth,[edge-.006,edge],0,tau,n,color,bone,side,.0015,.67)
        if detail == 2:
            da = tau/n
            outer = round(1.42/da)*da
            if not short:
                _strip(mesh,cloth,[y for y in heights if edge<=y],outer-.025,outer+.025,
                       1,color,bone,side,.0012,.66)
        if role=="garage":
            _pocket(mesh,cloth,1.188,1.296,.71,1.96,side,m.TOP,m.TRIM,bone,detail,True,.016)
            _seam(mesh,[cloth(y,.79,.011) for y in [1.194,1.235,1.271]],.0022,m.METAL,bone)
    _hand(mesh,role,side,detail)


def _shoe(mesh, role, side, detail):
    """Rubber foxing and canvas, a stacked loafer heel, or a lugged boot."""
    boot = role == "garage"
    loafer = role == "niko"
    canvas = not (boot or loafer)
    ankle = 9 if side < 0 else 12
    def foot(p):
        # A high boot bends with the ankle. Keep the lugged sole rigid.
        return m.skin(ankle,ankle-1,m.smooth(.103,.166,p[1]) if boot else 0)
    n = [8,12,18][detail]
    width = .91 if role == "lea" else 1.04 if boot else 1
    thickness = .043 if boot else .031 if loafer else .037
    length = .94 if role == "lea" else 1
    # An asymmetrical last broadens at the ball. The toe and heel roll up,
    # leaving a flat support through the midsole in the neutral stance.
    def last(p,a,i):
        x,y,z = p
        out = (x-side*.09)*side
        u = cos(a)
        out = out*width*(.93+.09*u+.23*u*u) + .008*u
        # A sculpted medial arch, a broader ball and a low toe spring.
        waist = exp(-((z+.004)/.041)**2)
        out *= 1 - waist * (.14 if out<0 else .046)
        rise = (.011 if not canvas else .004)*waist*(1-m.smooth(.006,.035,y))
        z = (z-.018)*length+.018
        roll = .012*max(0,u)**6+.003*max(0,-u)**7
        return side*(.09+out),y+rise+roll*(1-m.smooth(.066,.115,y)),z
    def shape(rows, slot, shade=1):
        mesh.profile([(y,side*.09,z,w,d) for y,z,w,d in rows],slot,foot,n,last,shade)
    bottom = [(.005,-.029,.056,.132),(.009,-.029,.061,.137),
              (.014,-.029,.062,.138),(thickness-.004,-.029,.063,.139),
              (thickness,-.029,.061,.138)]
    shape(bottom if detail else bottom[::4],m.SOLE,
          lambda i,p:.63+.37*m.smooth(.008,.023,p[1]))
    # Join corresponding points of the medial and lateral sole contours so
    # the bottom follows the arch, including when a raised heel faces camera.
    if detail:
        ix = len(mesh.pos)-n*len(bottom)
        start = len(mesh.pos)
        for i in range(n):
            mesh.pos.append(mesh.pos[ix+i])
            mesh.normal.append((0,-1,0))
            mesh.rig.append(mesh.rig[ix+i])
            mesh.uv.append(((m.SOLE+.5)/32,.54))
        for i in range(n//2):
            left = start+i
            right = start+(-i)%n
            if i:
                mesh.index.extend((left,right-1,right))
            if i+1<n//2:
                mesh.index.extend((left,left+1,start+n-i-1))
    rows = [(thickness-.002,-.029,.060,.137),(.048,-.029,.061,.136),
            (.06,-.027,.060,.132),(.072,-.018,.057,.121),
            (.081,-.007,.055,.107),(.098,.011,.051,.086),
            (.114,.022,.049,.071),(.124,.024,.046,.065)]
    if boot:
        rows += [(.15,.021,.047,.061),(.185,.018,.046,.055),
                 (.20,.015,.045,.053),(.207,.013,.043,.050)]
    else:
        rows += [(.128,.022,.039,.056),(.119,.021,.030,.044)]
    shape(rows if detail==2 else rows[::2]+rows[-1:] if detail else rows[::3],m.SHOE)
    if not detail:
        return
    color = m.TRIM if boot else m.SOLE
    if canvas:
        shape([(.023,-.029,.063,.1396),(.026,-.029,.0635,.140)],BELT)
        # A wraparound toe cap sits proud of the vamp.
        mesh.patch([[last((side*.09 + (w+.001)*sin(a),y,z-(d+.002)*cos(a)),a,0)
                    for a in np.linspace(-1.06,1.06,n//2+1)] for y,z,w,d in rows[:4]],
                   m.SOLE,foot)
        if detail == 2:
            for flank in (-1,1):
                edge = [last((side*.09+(w+.0008)*sin(t),y,z-(d+.0008)*cos(t)),t,0)
                        for (y,z,w,d),a in zip(rows,[1.12,1.20,1.30,1.41,1.50,1.57,1.61])
                        for t in (a*flank,)]
                _seam(mesh,edge,.0017,m.SOLE,foot,.87)
            # Woven heel tab and contrast stitch.
            mesh.patch([[last((side*.09+w*sin(t),y,z-(d+.0015)*cos(t)),t,0)
                         for t in (pi-.2,pi,pi+.2)] for y,z,w,d in rows[:8]],
                       m.SHOE,foot,.78)
    if loafer:
        if detail==2:
            seam = [last((side*.09+.054*sin(a),.075,-.016-.119*cos(a)),a,0)
                    for a in np.linspace(-1.24,1.24,13)]
            _seam(mesh,seam,.0027,m.SHOE,foot,.60)
        mesh.patch([[(side*.09+u*.049,y-.018*u*u,z) for u in np.linspace(-1,1,7)]
                    for y,z in [(.087,-.098),(.102,-.078),(.108,-.063)]],BELT,foot)
        if detail==2:
            _seam(mesh,[(side*.09+u*.027,.106-.007*u*u,-.077) for u in (-1,0,1)],
                  .0024,GOLD,foot,.80)
        return
    if boot:
        shape([(.040,-.029,.064,.139),(.046,-.029,.064,.139)],m.SHOE,.70)
        if detail==2:
            for j in range(9):
                a = tau*j/9
                mesh.patch([[last((side*.09+w*sin(t),y,-.029-d*cos(t)),t,0)
                             for t in (a-.205,a,a+.205)] for y,w,d in
                             [(.005,.055,.131),(.004,.064,.141),(.020,.064,.141),(.021,.060,.136)]],
                           m.SOLE,foot,.69)
    # Raised tongue, staggered crossed laces and metal eyelets.
    def vamp(i,a,dy=0,dz=0):
        y,z,w,d = rows[i]
        return np.array(last((side*.09+w*sin(a),y+dy,z-d*cos(a)-dz),a,0))
    ties = list(range(3,10 if boot else 8))
    mesh.patch([[vamp(i,a,.001,.001) for a in np.linspace(-.51,.51,5)]
                for i in ties],m.SHOE,foot,.8)
    for i in ties[:-1]:
        for flank in (-1,1) if detail==2 else (1,):
            path = []
            for t in (0,.25,.5,.75,1):
                a = flank*(.56-1.12*t)
                dy = .002+.003*sin(t*pi)
                dz = .002+(.003+flank*.001)*sin(t*pi)
                path.append(vamp(i,a,dy,dz)*(1-t)+vamp(i+1,a,dy,dz)*t)
            # Flat canvas laces arch over the tongue. Their two edges sit
            # lower than the centre braid, catching light on either side.
            rows_lace = []
            for idx,p in enumerate(path):
                axis = m.norm(path[min(idx+1,len(path)-1)]-path[max(0,idx-1)])
                normal = m.norm(np.array([0,.66,-.75]))
                across = m.norm(np.cross(normal,axis))*.0034
                rows_lace.append([p-across,p+normal*.0017,p+across])
            mesh.patch(rows_lace,GOLD if boot else color,foot,.98)
            if detail==2:
                _stud(mesh,path[0],.0042,m.METAL,foot,(flank*.33,.72,-.70),6)


def _waist(role):
    return {"lea":1.055,"niko":1.040,"shore":1.016,"bay":1.006,"garage":1.004}[role]


def _trousers(mesh, role, side, detail):
    """The two legs open into a single seat above the crotch. Shared waist
    and fly vertices are entirely pelvis-driven, even as the legs separate.
    """
    short = role=="shore"
    loose = role in ("bay","garage")
    lea = role=="lea"
    waisty = _waist(role)
    n = [8,14,20][detail]
    def bones(p):
        x,y,z = p
        if y > .74:
            return m.skin(7 if side<0 else 10,m.PELVIS,
                          m.smooth(.755,.947,y)+m.smooth(.74,.80,y)*(1-m.smooth(.02,.077,abs(x))))
        if y < .17:
            ankle = 9 if side<0 else 12
            return m.skin(ankle,ankle-1,m.smooth(.078,.167,y))
        return m.leg_skin(side,y)
    if short:
        calf = [(.089,.09,.019,.032,.034),(.147,.09,.016,.034,.038),
                (.216,.091,.012,.042,.049),(.273,.092,.017,.05,.058),
                (.320,.094,.020,.057,.070),(.369,.095,.019,.059,.071),
                (.409,.095,.005,.054,.064),(.45,.095,-.012,.05,.055),
                (.48,.095,-.021,.053,.054),(.51,.095,-.023,.054,.058),
                (.544,.095,-.017,.058,.061),(.592,.095,-.010,.061,.07)]
        mesh.profile([(y,side*x,z,w,d) for y,x,z,w,d in calf[4:]],m.SKIN,bones,18)
        leg = _curve(calf)
        def sock(y,lift):
            x,z,w,d = leg(y)
            return y,side*x,z,w+lift,d+lift
        mesh.profile([sock(y,.002) for y in (.089,.147,.216,.273,.320)],CREAM,bones,18)
        for y in (.253,.277):
            mesh.profile([sock(y,.0035),sock(y+.012,.0035)],m.TRIM,bones,18)
        rows = [(.502,.106,-.020,.088,.098),(.509,.106,-.020,.095,.103),
                (.540,.106,-.017,.094,.102),(.545,.105,-.016,.091,.099),
                (.615,.101,-.008,.089,.102),(.69,.098,0,.090,.105)]
    elif loose:
        rows = [(.086,.090,.019,.060,.073),(.093,.09,.017,.068,.080),
                (.112,.09,.017,.070,.081),(.127,.091,.016,.068,.075),
                (.141,.092,.021,.075,.078),(.161,.096,.014,.078,.083),
                (.177,.094,.011,.070,.071),(.193,.097,.012,.075,.079),
                (.210,.1,.015,.082,.086),(.233,.1,.019,.078,.082),
                (.272,.096,.021,.073,.080),(.356,.096,.019,.073,.083),
                (.418,.096,.003,.075,.078),(.459,.095,-.009,.070,.073),
                (.477,.095,-.019,.077,.081),(.5,.095,-.025,.074,.077),
                (.532,.095,-.017,.080,.086),(.571,.095,-.012,.081,.088),
                (.629,.095,-.007,.084,.093),(.7,.094,.002,.088,.099)]
        if role=="garage":
            rows = [(.154,.091,.015,.059,.067),(.16,.091,.015,.070,.077),
                    (.19,.093,.014,.072,.077),(.198,.093,.014,.065,.072),
                    (.207,.098,.014,.082,.087),(.23,.099,.016,.085,.091),
                    (.25,.098,.016,.078,.083)] + rows[10:]
    else:
        rows = [(.115,.092,.017,.065,.078),(.122,.092,.017,.073,.085),
                (.154,.092,.016,.073,.086),(.163,.092,.013,.065,.077),
                (.207,.094,.014,.069,.079),(.318,.096,.018,.074,.081),
                (.415,.096,.004,.073,.081),(.461,.095,-.009,.075,.078),
                (.497,.095,-.022,.073,.075),(.525,.095,-.020,.076,.083),
                (.576,.096,-.011,.081,.086),(.688,.095,.001,.087,.095)]
    rows.extend([(.744,.094,.004,.090,.103),(.794,.093,.006,.093,.112),
                 (.833,.09,.010,.093,.117),(.868,.089,.011,.095,.121)])
    hip = _curve([(.794,.181,.116,.010),(.83,.184,.128,.012),
                  (.88,.188 if lea else .18,.128,.013),(.93,.18 if lea else .175,.121,.010),
                  (.968,.161,.114,.008),(waisty,.135 if lea else .153,.109,.002)])
    leg = _curve(rows)
    def waist(y,angle,lift=0):
        w,d,z = hip(y)
        return np.array([side*(w+lift)*sin(angle),y,z-(d+lift)*cos(angle)])
    def cloth(y,a,lift=0):
        x,z,w,d = leg(y)
        # Diagonal bunching over the shoe and around the knee. The chino
        # profile retains a longer pressed crease and a much cleaner ankle.
        boot = exp(-((y-.190)/.087)**2)*m.smooth(rows[2][0],rows[2][0]+.03,y) if loose else 0
        knee = exp(-((y-.495)/.070)**2) if not short else 0
        fold = (.003*sin(5*a+4*y)+.0023*cos(3*a+13*y+side))
        fold += boot*(.008*sin(3*a+54*y+.6*side)+.005*cos(4*a-35*y))
        # Flexion compresses the hollow behind the knee. The diagonal fold
        # dies away across the patella and the crease above the shoe is deeper.
        fold += knee*.008*sin(3*a-49*y+side*.4)*(.82-.36*cos(a))
        fold += .005*exp(-((y-.620)/.112)**2)*sin(32*y+3*sin(a)+side*.32)*max(0,cos(a))
        shift = boot*(.016*sin(a+23*y)+.006*cos(3*a+side))
        shift += knee*.024*sin(a*2+12*y+side)
        if not loose and not short:
            shift += .004*sin(a+.37*side)*(1-m.smooth(.15,.23,y))
            fold -= .005*exp(-((y-.18)/.052)**2)*max(0,sin(a*3+13*y))
            w += .006*exp(-((y-.683)/.159)**2) if role=="niko" else -.004*exp(-((y-.41)/.13)**2)
        if short:
            shift += .012*sin(a+1.5)+.004*side*cos(2*a)
        if role=="niko":
            fold += .004*(max(0,cos(a))**20+max(0,-cos(a))**20)
        fold *= 1-m.smooth(.704,.794,y)
        point = np.array([side*(x+(w+lift+fold)*sin(a)),y+shift,z-(d+lift+fold)*cos(a)])
        if loose and y<.27:
            # Space over the heel counter, especially through the toe-off.
            point[2] += (.014 if role=="garage" else .019)*max(0,-cos(a))**2*(1-m.smooth(.125,.265,y))
        if y <= .794:
            return point
        t = m.smooth(.794,.875,y)
        seat = waist(y,(a+pi*.5)*.5,lift)
        # Allow extra ease through the back without a hard ledge where the
        # two trouser panels meet. The fly rises continuously in front.
        seat[2] *= 1-.038*exp(-((y-.881)/.052)**2)
        return point*(1-t)+seat*t
    levels = [r[0] for r in rows]+[.884,.926,.965,waisty-.026,waisty]
    if detail==1:
        levels = sorted(set(levels[::2]+[waisty]))
    if not detail:
        levels = [.115,.161,.36,.5,.677,.794,.868,.94,waisty]
    panel = [[cloth(y,a) for a in np.linspace(-pi/2,1.5*pi,n+1)] for y in levels]
    if not detail:
        mesh.patch(panel,m.PANTS,bones,reverse=side<0)
        return
    def denim(i,p):
        x,y,z = p
        crease = .11*cos(43*y-z*11)**6
        compression = .13*exp(-((y-.46)/.043)**2)*m.smooth(.015,.072,z)
        return .99-crease-compression
    # The cuff and trouser share a contour. Change material across the row
    # instead of stacking a separate cylindrical trim over the ankle.
    edge = 2 if detail==2 else 1
    cuff_color = m.PANTS if loose or short else m.THREAD
    mesh.patch(panel[:edge+1],cuff_color,bones,.84 if loose else .95,reverse=side<0)
    mesh.patch(panel[edge:],m.PANTS,bones,denim,reverse=side<0)
    cuff = rows[0][0]
    # Close the underside of loose fabric around the sock or shoe. The
    # lining stays visible when a kicked-up heel faces the chase camera.
    inner = -.050 if short else -.035
    mesh.patch([[cloth(cuff,a,depth)+(0,dy,0) for a in np.linspace(-pi/2,1.5*pi,n+1)]
                for depth,dy in [(inner,.023),(-.012,.003),(0,0)]],
               m.PANTS,bones,.45,reverse=side<0)
    if detail==2:
        # Flat-felled seam and a narrow line of topstitching.
        _strip(mesh,cloth,[y for y in levels if y<waisty-.02],pi*.5-.014,pi*.5+.014,1,
               m.THREAD,bones,side,.001,.76)
        _strip(mesh,cloth,[rows[2][0]-.003,rows[2][0]-.001],-pi/2,1.5*pi,n,
               m.PANTS if cuff_color==m.THREAD else m.THREAD,bones,side,.0012,.85)
    # The outsides of the work trousers have bellows pockets and knee pads.
    if role=="garage":
        _pocket(mesh,cloth,.575,.770,.55,1.92,side,m.PANTS,m.THREAD,bones,detail,True,.024)
        _strip(mesh,cloth,[.408,.452,.478,.50,.53,.568],-.80,.80,8,
               m.PANTS,bones,side,.004,.83)
    if role=="niko":
        for a in (.27,.529):
            path = [(y,a*1.1) for y in [.889,.933,.969,1.013]]
            mesh.patch([[waist(y,b+shift,depth) for shift,depth in
                         [(-.12,.001),(-.024,.010),(0,.011),(.047,.001)]] for y,b in path],
                       m.PANTS,bones,.91,reverse=side<0)
    # Reuse the curved seat for the jean pockets so the top stitching follows
    # the hip as well as the leg. The gold gull is the embroidery on BAY 27.
    if loose or lea:
        low = .822 if role=="bay" else .847
        def patch(y,a,d):
            lower = 2.488+(a-2.088)*1.69
            upper = a*2-pi*.5
            t = m.smooth(.794,.883,y)
            return cloth(y,lower*(1-t)+upper*t,d+.0015)
        _pocket(mesh,patch,low,low+.111,2.088,2.870,side,m.PANTS,
                m.THREAD,bones,detail,False,.009)
        if role=="bay":
            _seam(mesh,[patch(low+.041+d,a,.011) for a,d in
                        [(2.13,.016),(2.28,.018),(2.4,.013),(2.49,.004),
                         (2.598,.013),(2.73,.019),(2.86,.017)]],.0018,m.THREAD,bones)
            for a in (2.15,2.84):
                _stud(mesh,patch(low+.102,a,.006),.004,GOLD,bones,(side*sin(a),0,-cos(a)),7)
    if detail==2:
        _seam(mesh,[waist(y,a,.003) for y,a in
                   [(waisty-.048,.578),(.927,.78),(.901,1.03),(.897,1.29)]],
              .0021,m.THREAD,bones)
    if side < 0:
        _seam(mesh,[waist(y,a,.003) for y,a in
                   [(waisty-.035,.15),(.916,.153),(.889,.145),(.873,.102),(.865,0)]],
              .0015,m.THREAD,bones)
    # Leave only the visible stretch of belt and a margin under the jacket.
    belt_end = {"bay":.68,"lea":1.31,"niko":1.21}.get(role,pi)
    _strip(mesh,waist,[waisty-.048,waisty-.043,waisty-.008,waisty],
           0,belt_end,round(n*belt_end/pi),BELT,m.skin(m.PELVIS),side,.005)
    for a in (.4,1.25,2.61):
        if a+.05>belt_end:
            break
        _strip(mesh,waist,[waisty-.052,waisty-.042,waisty-.01,waisty],
               a-.042,a+.042,2,m.PANTS,m.skin(m.PELVIS),side,.009)
    if side > 0:
        _seam(mesh,[waist(waisty+y,a,.011) for y,a in
                   [(-.037,-.172),(-.042,-.146),(-.042,.146),(-.037,.172),
                    (-.014,.172),(-.009,.146),(-.009,-.146),(-.014,-.172),(-.037,-.172)]],
              .0029,GOLD,m.skin(m.PELVIS))
        _seam(mesh,[waist(waisty-.025,a,.014) for a in (-.035,.166)],.0026,GOLD,m.skin(m.PELVIS))
        if detail==2 and role in ("lea","niko","shore"):
            for a in (.244,.312):
                _stud(mesh,waist(waisty-.025,a,.006),.0025,BLACK,m.skin(m.PELVIS),n=6)
    if role=="shore" and side < 0:
        # The climbing clip hangs from the front belt loop.
        path = [(-.110,.939,-.107),(-.121,.929,-.108),(-.127,.864,-.106),
                (-.119,.852,-.105),(-.093,.852,-.115),(-.086,.864,-.119),
                (-.092,.929,-.119),(-.101,.939,-.114),(-.110,.939,-.107)]
        _seam(mesh,path,.0048,STEEL,m.skin(m.PELVIS))
        _seam(mesh,path[5:7],.0065,BELT,m.skin(m.PELVIS))


def _underlayer(mesh, role, detail):
    """Only keep the visible triangle of the tucked shirt. A separate skin
    panel bridges the scoop neck and the animated neck of each portrait.
    """
    lea = role=="lea"
    start = _waist(role)-.024
    profile = _curve([(start,.129 if lea else .146,.103,.003),
                      (start+.026,.134 if lea else .15,.109,.002),
                      (start+.048,.136 if lea else .15,.115,.002),
                      (1.14,.135 if lea else .15,.113,0),
                      (1.189,.150,.126,-.002),(1.24,.161,.135,-.004),
                      (1.284,.17,.129,-.006),(1.328,.167,.112,-.004),
                      (1.358,.162,.094,-.002),(1.38,.13,.081,0),
                      (1.4,.09,.062,0),(1.414,.056,.046,0)])
    opening = {"bay":1.384,"garage":1.383,"shore":1.351,"lea":1.352,"niko":1.358}[role]
    def shirt(y,a,lift=0):
        x,d,z = profile(y)
        if lea:
            waist = exp(-((y-1.093)/.093)**2)
            x -= .010*waist
            d -= .013*waist
            z += .006*waist
        # Tuck the side of the lining inside the open jacket.
        relief = m.smooth(.39,1.14,abs(a))*(1-m.smooth(1.23,1.35,y))
        x -= .018*relief
        d -= .014*relief
        gather = exp(-((y-start-.045)/.052)**2)
        fold = .004*sin(7*a-12*y)*gather + .0025*sin(9*a+3*y)
        bust = (.013*exp(-((y-1.228)/.063)**2-((abs(a)-.45)/.42)**2)) if lea else 0
        return np.array([(x+lift+fold)*sin(a),y+.008*sin(3*a+y*30)*gather,
                         z-(d+lift+fold+bust)*cos(a)])
    count = [7,13,19][detail]
    angles = np.linspace(-1.26,1.26,count)
    def edge(a):
        return opening+(1.406-opening)*sin(a)**2
    rows = [start,start+.024,start+.057,1.14,1.189,1.24,1.284]
    if not detail:
        rows = [start,1.16,1.29]
    top = [[shirt(y,a) for a in angles] for y in rows]
    top.append([shirt(edge(a)-.011,a) for a in angles])
    if not detail:
        top.append([shirt(edge(a),a) for a in angles])
    mesh.patch(top,m.UNDER,_torso)
    if detail:
        # A continuous rib binding. The Breton stripe stops under the navy hem.
        rib = [[shirt(edge(a)+v,a,d) for a in angles] for v,d in
               [(-.016,.0005),(-.014,.0025),(-.011,.003),(-.003,.0037),(.000,.002)]]
        rib += [[shirt(edge(a),a,d)+(0,v,0) for a in angles]
                for v,d in [(.001,-.001),(-.004,-.005)]]
        mesh.patch(rib,m.PANTS if lea else m.UNDER,_torso,.87)
    # Let the collarbone flow into the portrait's neck. At the join, match
    # its front depth and the direction of the adjoining skin normals.
    radius = .0558 if lea else .0624
    facets = (8,12,18)[detail]
    neck = [(p,n) for p,n,uv in zip(mesh.pos,mesh.normal,mesh.uv)
            if p[1]==1.412 and int(uv[0]*32)==m.SKIN]
    if len(neck)!=facets:
        # Standalone garment previews omit the portrait.
        neck = [(np.array([radius*sin(a),1.412,-.053*cos(a)]),
                 m.norm(np.array([.88*sin(a),.058,-cos(a)])))
                for a in np.linspace(0,tau,facets,endpoint=False)]
    columns = []
    span = detail+1
    for angle,base in zip(np.linspace(-span,span,count),angles):
        j = int(np.floor(angle))
        u = angle-j
        here,normal = neck[j]
        there,next_normal = neck[j+1]
        joint = here*(1-u)+there*u
        normal = m.norm(normal*(1-u)+next_normal*u)
        columns.append((shirt(edge(base)-.004,base,-.0025),joint,normal))
    def chest(base,joint,t):
        p = joint+(base-joint)*(1-t)**1.5
        p[1] = base[1]*(1-t)+joint[1]*t
        # A shallow jugular notch separates the paired clavicles. Both
        # disappear into the neck ring and the rolled rib without a seam.
        x = abs(p[0])
        ridge = exp(-((t-.35-2.8*x)/.16)**2)*m.smooth(.005,.030,x)
        hollow = exp(-(x/.014)**2)
        p[2] += (.003*hollow-.0048*ridge)*sin(pi*t)
        p[1] += (.0018*ridge-.002*hollow)*sin(pi*t)
        return p
    def chest_bones(p):
        return m.skin(m.CHEST,m.HEAD,m.smooth(1.405,1.503,p[1]))
    mesh.patch([[chest(base,joint,t) for base,joint,n in columns]
                for t in ([0,.22,.39,.57,.79,1] if detail==2 else [0,.36,.78,1])],
               m.SKIN,chest_bones,lambda i,p:1-.095*exp(-(p[0]/.017)**2-((p[1]-1.387)/.012)**2))
    for i,(_,_,normal) in enumerate(columns):
        mesh.normal[-count+i] = normal
        mesh.normal[-2*count+i] = m.norm(normal+mesh.normal[-2*count+i]*.35)
    if detail and role=="niko":
        path = [shirt(1.312+.088*(abs(a)/.89)**1.85,a,.008)
                for a in np.linspace(-.89,.89,15)]
        mesh.stroke(path,[.0022]*len(path),GOLD,_torso,1,5)


def _turned_panel(mesh, controls, side, detail, leaf=False, cloth=m.TOP):
    """Interpolate pressed cloth between inner edge, roll and outer edge.
    The facing, piping and inset topstitch follow the same sampled surface.
    """
    rows = np.asarray(controls)
    if detail==2:
        tangents = np.gradient(rows,axis=0)
        # Cubic Hermite midpoints round over the shoulder and lapel notch.
        refined = [rows[0]]
        for i in range(len(rows)-1):
            mid = (rows[i]+rows[i+1])*.5 + (tangents[i]-tangents[i+1])*.125
            refined.extend((mid,rows[i+1]))
        rows = np.asarray(refined)
    # Space the stitching by a physical margin, even where the panel narrows.
    points = []
    for left,mid,right in rows:
        inset = min(.22,.005/max(.004,np.linalg.norm(right-left)))
        ts = (0,inset,.5,1-inset,1) if detail==2 else (0,.5,1)
        bow = mid-(left+right)*.5
        points.append([left*(1-t)+right*t+4*t*(1-t)*bow for t in ts])
    points = np.asarray(points)
    if detail==2:
        points[0,0] += .17*(points[1,0]-points[0,0])
        points[0,-1] += .17*(points[1,-1]-points[0,-1])
    first = len(mesh.pos)
    mesh.patch(points,cloth,_torso,reverse=side<0)
    normals = np.asarray(mesh.normal[first:]).reshape(points.shape)
    # Round off the outer seam and turn the facing down towards the jacket.
    rim = [(i,0) for i in reversed(range(len(points)))]
    rim += [(0,j) for j in range(1,len(points[0])-1)]
    rim += [(i,-1) for i in range(len(points))]
    edge = []
    stitches = []
    for i,j in rim:
        p = points[i,j]
        normal = normals[i,j]
        inner = points[max(1,i),1 if j==0 else -2 if j==-1 else j]
        out = m.norm(p-inner)
        edge.append([p, p+.0018*out-.002*normal, p-.005*normal-.001*out,
                     p-.010*normal-.003*out])
        if detail==2 and (j not in (0,-1) or i>1):
            stitches.append((inner+.0007*normal,normal))
    mesh.patch(edge if detail==2 else [[r[0],r[-1]] for r in edge],
               cloth,_torso,lambda i,p: (1,.94,.75,.49)[i%4] if detail==2 else .7,
               reverse=side<0)
    if not leaf:
        # A lapel lifts away from the jacket around the button and pin.
        # Reuse the perimeter of its turned edge to close the reverse side.
        back = points-.010*normals
        for (i,j),section in zip(rim,edge):
            back[i,j] = section[-1]
        mesh.patch(back[:,::2] if detail==2 else back,cloth,_torso,.51,reverse=side>0)
    if detail==2:
        # Follow the stitch tangent through the corners of the leaf. The
        # width remains constant even as the folded cloth turns underneath.
        tangent = np.gradient([p for p,n in stitches],axis=0)
        strip = []
        for axis,(p,n) in zip(tangent,stitches):
            across = m.norm(np.cross(axis,n))*.0006
            strip.append([p-across,p+across])
        mesh.patch(strip,m.TRIM,_torso,.5,reverse=True)
    # Close the return from the rolled front edge to the neck stand or
    # lapel lining. The turned-in section is visible in profile.
    facing = [[p,p*(.91,1,.65)-(0,.027 if leaf else .004,0)] for p in points[:,0]]
    mesh.patch(facing,cloth,_torso,.56,reverse=side>0)
    if leaf:
        # The back of the roll seats in the shoulder seam and neck band.
        mesh.patch([[p,p*(.84,1,.84)-(0,.027,0)] for p in points[:,-1]],
                   cloth,_torso,.63,reverse=side<0)
        mesh.patch([[p,p*(.84,1,.84)-(0,.027,0)] for p in points[-1]],
                   cloth,_torso,.63,reverse=side>0)
    return points[len(points)//2,len(points[0])//2],normals[len(points)//2,len(points[0])//2]


def _folded_collar(mesh, side, detail, lea, surface):
    """The broad collar leaf folds down over the notched lapel. Dimensions
    in millimetres are in the jacket frame, before applying the chest joint.
    """
    leaf = np.array([
        [[77,1343,-131],[108,1340,-131],[139,1326,-113]],
        [[68,1364,-114],[103,1361,-112],[144,1353,-87]],
        [[58,1387,-90],[96,1383,-89],[140,1372,-55]],
        [[58,1409,-66],[88,1407,-61],[126,1392,-17]],
        [[65,1430,-46],[80,1428,-33],[105,1415,15]],
        [[70,1443,-22],[77,1446,-1],[86,1434,33]],
    ],dtype=float)
    if not lea:
        leaf[:,:,0] *= 1.11
        leaf[:,:,1] += np.linspace(3,0,len(leaf))[:,None]
        leaf[:,:,2] -= 3
    leaf[:,:,1] += side*np.linspace(3,0,len(leaf))[:,None]
    leaf *= (side*.001,.001,.001)
    _turned_panel(mesh,leaf,side,detail,True)
    lapel = [[(1.166,.315,.003),(1.171,.347,.008),(1.174,.392,.005)],
             [(1.224,.286,.007),(1.226,.415,.017),(1.232,.549,.010)],
             [(1.305,.381,.012),(1.288,.562,.026),(1.275,.756,.019)],
             [(1.322,.441,.018),(1.311,.548,.027),(1.292,.723,.020)],
             [(1.346,.498,.009),(1.339,.585,.018),(1.328,.686,.015)]]
    controls = [[surface(h,a,d) for h,a,d in row] for row in lapel]
    point,axis = _turned_panel(mesh,controls,side,detail)
    if lea and side>0:
        # A shallow black record with a warm brass centre.
        point = point-axis*.003
        _stud(mesh,point,.018,BLACK,_torso,axis,16 if detail==2 else 10)
        _stud(mesh,point+axis*.007,.007,GOLD,_torso,axis,10 if detail==2 else 6)
        if detail==2:
            _stud(mesh,point+axis*.010,.0016,BLACK,_torso,axis,6)


def _varsity_neck(mesh):
    """A ribbed band rising at the back. Both stripes share the turned edge
    of the knit, including the short run down towards the front snaps.
    """
    def neck(t, a, d=0):
        x = .102-.025*t + .003*sin(pi*t)
        depth = .080-.014*t
        y = 1.398+.053*t-(.018+.016*t)*max(0,cos(a))**2
        return np.array([(x+d)*sin(a),y,.002-(depth+d)*cos(a)])
    def ring(t,d):
        cut = .42+.21*t+.20*t**4
        return [neck(t,a,d) for a in np.linspace(cut,tau-cut,25)]
    levels = [(0,-.004),(.18,.002),(.31,.002),(.45,.002),(.61,.002),
              (.75,.002),(.93,.002),(1,-.002),(1,-.008),(.48,-.016)]
    rings = [ring(*level) for level in levels]
    for lo,hi,slot in ((0,2,ACCENT),(2,3,m.TRIM),(3,4,ACCENT),(4,5,m.TRIM),(5,9,ACCENT)):
        mesh.patch(rings[lo:hi+1],slot,_torso)
    for side in (-1,1):
        face = []
        for (t,d),row in zip(levels[:8],rings):
            cut = .42+.21*t+.20*t**4
            face.append([row[0 if side>0 else -1],neck(t,side*(cut-.021),-.004),
                         neck(t,side*cut,-.015)])
        mesh.patch(face,ACCENT,_torso,.85,reverse=side>0)


def _jacket(mesh, role, detail):
    varsity = role=="bay"
    work = role=="garage"
    lea = role=="lea"
    shirt = role in ("shore","niko")
    rib = varsity or work
    start = {"bay":.937,"shore":.878,"garage":.945,"lea":.876,"niko":.849}[role]
    if rib:
        hem = [(start,.172,.132,.007),(start+.008,.181,.141,.007),
               (start+.047,.178,.137,.007),(start+.055,.171,.133,.006),
               (start+.066,.188,.144,.006),(start+.086,.191,.146,.006),
               (start+.106,.187,.142,.006)]
    else:
        hem = [(start,.211,.165,.010),(start+.006,.212,.166,.010),
               (start+.028,.211,.166,.010),(.927,.207,.158,.010),
               (.974,.198,.151,.009),(1.028,.187,.144,.006),
               (1.073,.176,.138,.005)]
    rows = hem+[(1.102,.178,.135,.005),(1.147,.180,.138,.002),
                (1.184,.19,.146,-.001),(1.229,.203,.151,-.003),
                (1.266,.213,.150,-.003),(1.304,.219,.140,-.002),
                (1.337,.222,.122,-.001),(1.359,.217,.105,.001),
                (1.376,.197,.092,.002),(1.393,.156,.082,.002),
                (1.409,.102,.069,.002),(1.417,.075,.061,0)]
    silhouette = _curve(rows)
    def gap(y):
        if varsity:
            return (.103+.066*(1-m.smooth(.967,1.106,y))+.37*m.smooth(1.338,1.42,y)
                    +.34*m.smooth(1.397,1.417,y))
        if work:
            return .288-.135*m.smooth(1.03,1.28,y)+.41*m.smooth(1.33,1.42,y)
        if role=="shore":
            return .344-.103*m.smooth(.996,1.26,y)+.42*m.smooth(1.294,1.42,y)
        if lea:
            # Turn the jacket's last two rings back under the standing collar
            # so the front corners clear the moving neck above the lapels.
            opening = .847-.529*m.smooth(.912,1.235,y)+.39*m.smooth(1.278,1.42,y)
            return opening+.61*m.smooth(1.397,1.417,y)
        return .574-.297*m.smooth(.919,1.211,y)+.45*m.smooth(1.284,1.42,y)
    def cloth(y,a,lift=0):
        w,d,z = silhouette(y)
        sa,ca = sin(a),cos(a)
        underarm = abs(sa)**4
        front = max(0,ca)
        waist = exp(-((y-1.082)/.095)**2)
        if lea:
            w -= .016+.015*waist
            d += .008*front*exp(-((y-1.227)/.063)**2)-.009*waist
            z += .009*waist
        elif role=="niko":
            w -= .010*waist+.006*exp(-((y-.933)/.11)**2)
            d -= .009*waist
        elif varsity:
            w += .006*exp(-((y-1.24)/.066)**2)
            d -= .006*exp(-((y-1.33)/.09)**2)
        shoulder = m.smooth(1.204,1.33,y)*(1-m.smooth(1.37,1.414,y))
        w -= (.012 if varsity else .019)*shoulder
        pinch = exp(-((y-start-.083)/.054)**2) if rib else 0
        drape = 1-m.smooth(1.066,1.318,y)
        # Tension lines radiate from the underarm. The bomber blouses above
        # the tight waistband, whereas the camp shirt hangs in vertical flutes.
        fold = .006*underarm*sin(52*y+4*ca+.64*sa)*exp(-((y-1.15)/.126)**2)
        fold += drape*(.005*sin(7*a+4*y)+.0028*sin(13*a-6*y))
        fold += pinch*(.006*sin(12*a+18*y)+.004*sin(7*a+51*y))
        fold += .004*front*exp(-((abs(sa)-.5)/.26)**2)*cos(34*y+4*abs(sa))
        # Pull the fronts towards the nearest pocket. At the back bunch
        # extra cloth above the elastic, leaving the lettering undistorted.
        fold += front*.006*exp(-((y-1.144)/.103)**2)*sin(53*y+8*abs(sa)-.7*sa)
        if rib:
            fold += .007*max(0,-ca)*sin(49*(y-start)+abs(sa)*6)*exp(-((y-start-.095)/.048)**2)
        elif lea:
            fold += .005*front*sin(48*y+4*sa)*exp(-((y-1.262)/.073)**2)
        sag = .006*drape*sin(4*a+10*y)+.008*pinch*cos(7*a+.5)
        sag += shoulder*(.006-.019*underarm)
        # Scapular fullness and a seam falling away from the trapezius.
        fold += .005*max(0,-ca)*sin(2*a)**2*exp(-((y-1.303)/.062)**2)
        sag += .008*exp(-((y-1.386)/.033)**2)*max(0,ca)
        if not rib:
            # The front of the open jackets rides up slightly over the belt.
            sag += (.045 if lea else .018)*front**2*drape
            if role in ("niko","shore"):
                sag += .039*max(0,-sa)**2*front*drape
        return np.array([(w+fold+lift)*sa,y+sag,z-(d+fold+lift)*ca])
    heights = [r[0] for r in rows]
    if detail == 1:
        heights = heights[::2]
    if not detail:
        heights = [start,.947,1.046,1.142,1.24,1.306,1.367,1.409]
    heights = sorted(set(heights+[rows[-1][0]]))
    n = [14,22,34][detail]
    def shadow(i,p):
        x,y,z = p
        return (.986-.12*m.smooth(.135,.20,abs(x))-.05*cos(21*y+x*5)**8
                -.09*exp(-((y-start-.055)/.012)**2))
    shell = [[cloth(y,a) for a in np.linspace(gap(y),tau-gap(y),n+1)] for y in heights]
    holes = _armholes(mesh,shell,heights,m.TOP,_torso,shadow,detail)
    _underlayer(mesh,role,detail)
    # A continuous collar runs behind the head. Front edges meet the plackets
    # and taper to the notch at the base of each lapel.
    def collar(y,a,d=0):
        rise = (y-1.395)/.063
        w = .091-.022*rise+d
        depth = .078-.013*rise+d
        return np.array([w*sin(a),y-.013*max(0,cos(a))**3, .003-depth*cos(a)])
    neck = [(1.394,0),(1.404,.003),(1.433,.004),(1.447,.002),(1.45,-.005),(1.426,-.015)]
    if not detail:
        neck = [neck[0],neck[3],neck[-1]]
    cut = .57 if rib else .978
    if varsity:
        _varsity_neck(mesh)
    else:
        arcs = np.linspace(cut,tau-cut,[14,18,24][detail]+1)
        mesh.patch([[collar(y,a,d) for a in arcs] for y,d in neck],m.TOP,_torso,.89)
        for side in (-1,1):
            mesh.patch([[collar(y,side*cut,d),collar(y,side*cut,-.022)] for y,d in neck[:-1]],
                       m.TOP,_torso,.86,reverse=side>0)
    if not detail:
        return holes
    band = ACCENT if rib else m.TOP
    if varsity:
        stitch = [(0,.001),(.008,.003),(.012,.003),(.021,.003),(.032,.003),(.041,.003),(.049,.003)]
        for i,(lo,hi) in enumerate(zip(stitch,stitch[1:])):
            color = m.TRIM if i in (2,4) else ACCENT
            mesh.patch([[cloth(start+v,a,d) for a in np.linspace(.289,tau-.289,n+1)]
                        for v,d in (lo,hi)],color,_torso)
    else:
        mesh.patch([[cloth(y,a,d) for a in np.linspace(gap(y),tau-gap(y),n+1)]
                    for y,d in [(start+.004,-.010),(start,.002),(start+.006,.004),
                                (start+(.051 if rib else .023),.004)]],band,_torso,.9)
    if work or shirt or lea:
        # A pressed yoke follows one continuous row of the back panel.
        # Run the seam into both armholes and taper its relief to zero.
        armhole = holes[1]
        yoke = 1.298 if work else 1.317
        edge = min(range(len(armhole)//2+1,len(armhole)),
                   key=lambda j: abs(mesh.pos[armhole[j]][1]-yoke))
        segment = slice(armhole[edge],holes[-1][edge]+1)
        path = np.asarray(mesh.pos[segment])
        axis = np.asarray(mesh.normal[segment])
        lift = np.full((len(path),1),.0023)
        lift[[0,-1]] = .0003
        mesh.patch([path+axis*.0006-(0,.002,0),path+axis*lift,
                    path+axis*.0006+(0,.002,0)],m.TRIM if work else m.TOP,
                   _torso,lambda i,p:(.51,.91,.68)[i//len(path)])
    for side in (-1,1):
        def surface(y,a,lift=0):
            return cloth(y,side*a,lift)
        def front(y,u,lift=0):
            return surface(y,gap(y)+u,lift)
        facing = [(-.002,-.009),(-.009,.002),(.016,.006),(.121,.005),(.140,.001)]
        lapelled = lea or role=="niko"
        placket = [y for y in heights if y<1.19 or not lapelled]
        if varsity:
            placket = placket[:-2]
        mesh.patch([[front(y,u,d) for u,d in facing] for y in placket],m.TOP,
                   _torso,.91,reverse=side<0)
        # The inside front of an unfastened jacket is visible in profile.
        lining = [1.304,1.337,1.376,1.393,1.409]
        if not rib:
            lining = [start,.927,1.028,1.102,1.184,1.266]+lining
        mesh.patch([[surface(y,a,-.009) for a in np.linspace(gap(y),1.35,5)]
                    for y in lining],m.TOP,_torso,.49,reverse=side>0)
        if detail==2:
            _seam(mesh,[front(y,.107,.006) for y in placket],.0012,
                  m.TRIM if work else m.TOP,_torso,.65)
        if work:
            _seam(mesh,[front(y,.002,.006) for y in heights],.0024,STEEL,_torso,.89)
        elif varsity or side>0:
            for y in ([.962,1.003,1.073,1.168,1.269,1.363] if varsity
                      else [.964,1.056,1.151,1.247,1.313]):
                if (lea or role=="niko") and y>1.17:
                    continue
                p = front(y,.068,.006)
                axis = (side*sin(gap(y)),0,-cos(gap(y)))
                _stud(mesh,p,.0085 if varsity else .007,m.METAL if varsity else GOLD,
                      _torso,axis,9 if detail==2 else 6)
                if varsity and side<0 and detail==2:
                    _stud(mesh,p+np.asarray(axis)*.004,.0046,BLACK,_torso,axis,7)
                elif not varsity and detail==2:
                    _stud(mesh,p+np.asarray(axis)*.003,.0024,BELT,_torso,axis,6)
        elif detail==2:
            for y in (.964,1.056,1.151):
                _seam(mesh,[front(y,u,.007) for u in (.029,.109)],.0015,BELT,_torso)
        if rib:
            # Slanted hand warmers, with a folded welt and dark recess.
            color = m.TRIM if varsity else ACCENT
            path = [(start+.094,.994),(1.088,.873),(1.14,.755),(1.173,.696)]
            mesh.patch([[surface(y,a+u,d) for u,d in [(-.069,.002),(-.056,.009),
                        (.017,.012),(.053,.002)]] for y,a in path],
                       color,_torso,reverse=side<0)
            _seam(mesh,[surface(y,a+.048,.005) for y,a in path],.0026,BLACK,_torso,.86)
        if lapelled:
            _folded_collar(mesh,side,detail,lea,surface)
        if role=="shore":
            # The camp shirt has a single-point collar without a lapel.
            tip = 1.33
            tabs = [[(tip,.825,.010),(tip+.004,.842,.011),(tip+.005,.855,.009)],
                    [(1.352,.492,.012),(1.355,.724,.020),(1.361,.992,.012)],
                    [(1.389,.451,.013),(1.399,.923,.017),(1.388,1.367,.012)]]
            collar_points = [[surface(y,a,d) for y,a,d in row] for row in tabs]
            collar_points += [[collar(1.415,side*.65,.009),collar(1.422,side*1.117,.012),
                               collar(1.411,side*1.799,.023)],
                              [collar(1.438,side*.944,.006),collar(1.446,side*1.269,.007),
                               collar(1.443,side*1.869,.008)]]
            mesh.patch(collar_points,m.TOP,_torso,reverse=side<0)
            edge = [row[0] for row in reversed(collar_points)]+collar_points[0][1:]
            edge += [row[-1] for row in collar_points[1:]]
            mesh.patch([[p,p*(.78,1,.81)-(0,.023,0)] for p in edge],
                       m.TOP,_torso,.67,reverse=side<0)
            _seam(mesh,edge,.003,m.TOP,_torso,.78)
        if not rib:
            if side < 0 or lea:
                _pocket(mesh,surface,1.152,1.246,.474,1.018,side,
                        m.TOP,ACCENT,_torso,detail,lea,.008)
                if role=="niko":
                    _seam(mesh,[surface(y,.697,.006) for y in [1.209,1.246,1.263,1.285]],
                          .005,BLACK,_torso)
                    _seam(mesh,[surface(y,.671,.012) for y in [1.215,1.246,1.259]],
                          .0024,STEEL,_torso)
                    _stud(mesh,surface(1.282,.697,.009),.0046,STEEL,_torso)
        if varsity and side<0:
            # The chenille L is sewn onto the wearer's left chest. Lay its
            # slabs on the actual chest curve rather than a floating plane.
            for y0,y1,a0,a1 in [(1.222,1.322,.405,.498),(1.218,1.239,.365,.697),
                                (1.309,1.326,.360,.557),(1.234,1.253,.617,.695)]:
                _strip(mesh,surface,np.linspace(y0,y1,4),a0,a1,4,m.TRIM,_torso,
                       side,.007+(y0-1.2)*.011)
    return holes


def body(mesh, role, detail):
    """Append one headless costume to an existing boardwalk draw surface."""
    holes = _jacket(mesh, role, detail)
    for side in (-1,1):
        _arm(mesh, role, side, detail, holes.get(side))
        _trousers(mesh, role, side, detail)
        _shoe(mesh, role, side, detail)
