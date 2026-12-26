"""Model the Luma Bay pedestrians in metres and bake their shared draw surfaces.

The UV channels carry fabric/skin regions and two joint weights. All vertices,
faces, tailoring, haircuts and accessories are constructed here from original
profiles. Run with Python, NumPy and Pillow to rebuild the GLB and shared print atlas.
"""
import json
import io
import math
import struct
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[2] / "assets" / "people" / "boardwalk.glb"
TAU = math.tau
PI = math.pi
sin, cos, exp = math.sin, math.cos, math.exp
PELVIS, CHEST, HEAD = 0, 1, 2
SKIN, LIP, BROW, IVORY, IRIS, LASH, GLINT, HAIR = range(8)
TOP, UNDER, TRIM, PANTS, THREAD, SHOE, SOLE, INK, METAL, BAG, TAPE, HAT, FRECKLE = range(8, 21)


def clamp(t):
    return max(0.0, min(1.0, float(t)))


def smooth(a, b, x):
    t = clamp((x-a)/(b-a))
    return t*t*(3-2*t)


def norm(v):
    return v / max(1e-10, np.linalg.norm(v))


def skin(a, b=None, weight=0.0):
    return a, a if b is None else b, clamp(weight)


def body_skin(y):
    return skin(PELVIS, CHEST, smooth(.95, 1.215, y))


def leg_skin(s, y):
    first = 7 if s < 0 else 10
    if y > .83:
        return skin(first, PELVIS, smooth(.83, .965, y))
    return skin(first + 1, first, smooth(.44, .565, y))


def arm_skin(s, y):
    first = 3 if s < 0 else 5
    if y > 1.30:
        return skin(first, CHEST, smooth(1.31, 1.407, y)*.83)
    return skin(first + 1, first, smooth(1.085, 1.168, y))


class Mesh:
    def __init__(self, name):
        self.name = name
        self.pos, self.normal, self.uv, self.rig, self.index = [], [], [], [], []

    def patch(self, points, slot, bones, shade=1.0, wrap=False, reverse=False):
        points = np.asarray(points, dtype=float)
        rows, cols, _ = points.shape
        indices = []
        for r in range(rows-1):
            for c in range(cols if wrap else cols-1):
                a, b = r*cols+c, r*cols+(c+1) % cols
                indices.extend([(a, a+cols, b), (b, a+cols, b+cols)])
        idx = np.array(indices, dtype=np.int32)
        if reverse:
            idx = idx[:, [0, 2, 1]]
        pts = points.reshape(-1, 3)
        faces = np.cross(pts[idx[:, 1]]-pts[idx[:, 0]], pts[idx[:, 2]]-pts[idx[:, 0]])
        normals = np.zeros_like(pts)
        for c in range(3):
            np.add.at(normals, idx[:, c], faces)
        normals /= np.maximum(1e-10, np.linalg.norm(normals, axis=1, keepdims=True))
        self.index.extend((idx.flatten()+len(self.pos)).tolist())
        self.pos.extend(pts)
        self.normal.extend(normals)
        for i, p in enumerate(pts):
            value = shade(i, p) if callable(shade) else shade
            a, b, w = bones(p) if callable(bones) else bones
            self.uv.append(((slot+.5)/32, clamp(value)))
            self.rig.append(((a + w*.46 + .12)/16, (b+.5)/16))

    def profile(self, rings, slot, bones, facets=18, shape=None, shade=1, opening=None):
        # Rings rise from hem to crown and specify centre, radii and fore-aft offset.
        if self.name.startswith("Far"):
            facets=min(8,facets)
            if len(rings)>6:
                indices=np.round(np.linspace(0,len(rings)-1,6)).astype(int)
                rings=[rings[i] for i in indices]
        points = []
        for row, (y, x, z, rx, rz) in enumerate(rings):
            line = []
            for c in range(facets + (1 if opening else 0)):
                gap = opening(y) if opening else 0
                angle = gap + (TAU - 2*gap)*c/facets
                p = (x + rx*sin(angle), y, z-rz*cos(angle))
                line.append(shape(p, angle, row) if shape else p)
            points.append(line)
        self.patch(points, slot, bones, shade, not opening)

    def stroke(self, path, radii, slot, bones, shade=1, facets=7, flat=1):
        # A tapered lock, embossed seam or leather edge. Transport the side axis
        # along each stroke, including where a curl turns back toward the scalp.
        path = np.asarray(path, dtype=float)
        tangent = norm(path[1]-path[0])
        reference = np.array([0., 0., 1.]) if abs(tangent[2]) < .90 else np.array([0., 1., 0.])
        side = norm(np.cross(tangent, reference))
        rings = []
        for i, center in enumerate(path):
            axis = norm(path[min(len(path)-1, i+1)]-path[max(0, i-1)])
            side = norm(side-axis*np.dot(side, axis))
            other = np.cross(axis, side)
            rings.append([center + radii[i]*(side*cos(TAU*j/facets)+other*sin(TAU*j/facets)*flat)
                          for j in range(facets)])
        self.patch(rings, slot, bones, shade, wrap=True, reverse=True)

    def ribbon(self, path, widths, slot, bones, outward, thickness, shade, facets=8):
        # A flattened cross-section follows the underlying cheek, scalp or
        # fabric instead of twisting into a round cord at a change of direction.
        path=np.asarray(path,dtype=float)
        rings=[]
        for i,point in enumerate(path):
            axis=norm(path[min(i+1,len(path)-1)]-path[max(0,i-1)])
            direction=norm(outward(point))
            normal=norm(direction-axis*np.dot(axis,direction))
            across=norm(np.cross(axis,normal))
            rings.append([point+widths[i]*cos(a)*across+thickness*widths[i]*sin(a)*normal
                          for a in np.linspace(0,TAU,facets,endpoint=False)])
        self.patch(rings,slot,bones,shade,wrap=True)

    def oval(self, center, radii, slot, bones, shade=1, facets=12):
        x,y,z = center
        rx,ry,rz = radii
        self.profile([(y+ry*sin(t), x, z, rx*max(.025,cos(t)), rz*max(.025,cos(t)))
                      for t in np.linspace(-PI/2,PI/2,7)], slot, bones, facets, shade=shade)


# The separate front and occipital profiles place the chin, cheek, eye socket
# and forehead in front of the neck. Each row is height, width, front and back.
FACE = np.array([
    (1.480,.014,.073,.018),(1.488,.036,.087,.030),(1.504,.054,.099,.042),
    (1.522,.067,.099,.062),(1.539,.077,.100,.076),(1.552,.082,.101,.084),
    (1.564,.085,.103,.091),(1.576,.088,.104,.096),(1.585,.089,.104,.100),
    (1.597,.088,.102,.103),(1.608,.088,.102,.104),(1.618,.087,.104,.106),
    (1.63,.088,.108,.107),(1.644,.090,.107,.107),(1.665,.089,.105,.106),
    (1.687,.084,.101,.100),(1.707,.072,.089,.084),(1.727,.050,.064,.061),
    (1.738,.028,.034,.036),(1.742,.006,.007,.009)])


def face_z(x, y, backwards=False):
    width, front, back = [np.interp(y, FACE[:,0], FACE[:,i]) for i in [1,2,3]]
    edge = max(0, 1 - min(1,abs(x)/width)**2.12)
    if backwards:
        return -.014 + back * edge**.55
    gain = edge**.47
    def bump(xc,yc,sx,sy):
        return exp(-((abs(x)-xc)/sx)**2-((y-yc)/sy)**2)
    relief = (.018*bump(0,1.603,.013,.043)+.027*bump(0,1.578,.016,.013)
              +.010*bump(.013,1.574,.009,.009)-.008*bump(.039,1.604,.026,.014)
              +.006*bump(.040,1.627,.038,.010)+.007*bump(.059,1.583,.023,.020)
              +.004*bump(0,1.532,.030,.020)+.006*bump(0,1.498,.031,.013))
    return -.014 - front*gain - relief*gain


def hairstyle(style, detail):
    from marea_portraits import _surface_uv, _card, _tangents
    mesh=Mesh(PREFIX[detail]+"Hair"+str(style))
    detailed=detail==2
    solid=skin(HEAD)
    def hair_point(a,t, extra=0):
        front=(1+cos(a))*.5
        ear=abs(sin(a))
        bottom=[1.549,1.472,1.550,1.559][style] + [.107,.191,.099,.115][style]*front**2
        bottom += [.024,.021,.036,.012][style]*sin(a)*front**1.3
        bottom+=.008*sin(3*a+.42)+.005*sin(7*a+.7)
        if style in [0,3]:
            bottom+=.021*ear**8
        width=[.099,.109,.108,.099][style]
        depth=[.121,.133,.127,.121][style]
        crown=[1.748,1.755,1.763,1.746][style]
        end=math.acos(max(-.94,min(.96,(bottom-1.621)/(crown-1.621))))
        pitch=.022+t*(end-.022)
        wave=sin(14*a+1.6*pitch+.9*sin(a))*sin(pitch)
        mass=sin(pitch)
        if style==1:
            mass=max(mass,.95*smooth(.37,.87,t))
        if style==2:
            mass*=1+.04*cos(9*a+3*pitch)
        radius=mass*(1+.025*wave)+extra
        p=np.array([width*radius*sin(a)+(.012 if style in [0,1] else -.006)*cos(pitch)**2,
                    1.621+(crown-1.621)*cos(pitch),-.009-depth*radius*cos(a)])
        if style==2:
            p[1]+=.0048*sin(a*7-t*1.7)*sin(PI*t)
        if p[1]<FACE[-1,0]:
            # The sculpted brow and temples are flatter than a sphere. Seat
            # the scalp outside that same cross-section, up to the hairline.
            width_at_y=np.interp(p[1],FACE[:,0],FACE[:,1])
            if abs(sin(a))>.55 and abs(p[0])<(width_at_y+.005)*abs(sin(a)):
                p[0]=(width_at_y+.005)*sin(a)
            if abs(p[0])<width_at_y and abs(cos(a))>.18:
                skin_z=face_z(p[0],p[1],cos(a)<0)
                p[2]=min(p[2],skin_z-.005) if cos(a)>0 else max(p[2],skin_z+.004)
        return p
    slices=(11,20,36)[detail]
    rows = (5,7,9)[detail]
    mesh.patch([[hair_point(a,t) for a in np.linspace(0,TAU,slices,endpoint=False)]
                for t in np.linspace(1,0,rows)],26 if detailed else HAIR,solid,wrap=True)
    if detail==1:
        # A few broad tufts break the outline above the forehead and ears;
        # the individual fibre texture is reserved for the close cut.
        part = [.52,-.47,.72,-.34][style]
        for j in range(6):
            angle = -1.+.4*j
            path = []
            for t in (0.,.39,.76,1.):
                a = angle + (part-angle)*.62*(1-t)
                u = .18+(.83+.032*sin(3.21*j))*t
                p = hair_point(a,u,.044*sin(PI*t))
                p[1] += .005*sin(PI*t)-.003*t
                path.append(p)
            mesh.ribbon(path,[.005,.023,.016,.001],HAIR,solid,
                        lambda p:p-[.006,1.615,-.009],.34,.88+.09*cos(j*2.7),4)
    if detailed:
        _surface_uv(mesh,[((.5+j/slices)%1, i/(rows-1)) for i in range(rows) for j in range(slices)])
        # Overlapping tapered locks run diagonally across the part, then turn
        # around each temple. Short, bobbed, textured and tied cuts end differently.
        n=[20,23,24,17][style]
        for j in range(n):
            angle=TAU*j/n
            part=[.52,-.47,.72,-.34][style]
            to_part=math.atan2(sin(part-angle),cos(part-angle))
            sweep=[.61,.71,.88,.40][style]*to_part
            path=[]
            for t in np.linspace(0,1,8):
                a=angle+sweep*(1-t)**1.05+(.19 if style==2 else .075)*sin(t*TAU+2*angle)*sin(PI*t)
                u=.18+(.81+.032*sin(j*2.7))*t
                p=hair_point(a,u,.025*sin(PI*t))
                p[1]+=.004*sin(PI*t)-.003*t
                if style==2:
                    p+=np.array([sin(a),.28,-cos(a)])*.009*sin(t*TAU+1.5)**2
                path.append(p)
            width=[.013,.018,.020,.011][style]*(.92+.12*sin(j*1.7))
            widths = np.array([.20,.60,.82,1,.96,.80,.52,.045])*width
            mesh.ribbon(path,widths,HAIR,solid,lambda p:p-[.006,1.615,-.009],.29,
                        .80+.19*(.5+.5*sin(j*3.1)),5)
            _surface_uv(mesh,[(.5+.5*cos(c*TAU/5),r/7) for r in range(8) for c in range(5)])
            # At the temples and part, swap one hidden facet for a tapered
            # edge. _card works in mm from eye level, this cut is in metres.
            if j%2==0 or abs(to_part)<.64:
                tips = []
                for r,p in enumerate(path[1:],1):
                    drift = norm(p-[.006,1.615,-.009])
                    point = p+drift*(.29*widths[r]+.0007+.0016*(r/7)**2)
                    tips.append((point-[0,1.578,0])*1000.)
                _card(mesh,tips,width*880,.91)
    if style==3:
        strands = (1, 2, 6)[detail]
        for j in range(strands):
            a=TAU*j/strands
            q=sin(a)*.021
            path=[(q*.45,1.634,.075),(q,1.633,.102),(q*1.5,1.596,.132),
                  (q*1.6+.014,1.53,.152),(q+.025,1.466,.145),(q*.7+.033,1.42+.013*cos(a),.124)]
            mesh.stroke(path,[.010,.023,.027,.023,.018,.002],HAIR,solid,.86+.10*cos(a),6)
            if detailed:
                _surface_uv(mesh,[(abs(1-c/3),r/5) for r in range(6) for c in range(6)])
        if detail:
            mesh.oval((0,1.624,.104),(.038,.024,.025),TRIM,solid,.86,8)
    if detailed:
        _tangents(mesh)
    mesh.pos = np.asarray(mesh.pos) - [0, .027, 0]
    return mesh


def sleeves_and_hands(mesh,s,style,detail,hole=None):
    from marea_leads import _hand, _set_in_sleeve

    mid = mesh.name.startswith("Mid")
    n = 13 if detail else 8 if mid else 6
    bones = lambda p: arm_skin(s,p[1])
    def rings(rows):
        return [(y,s*x,z,w,d) for y,x,z,w,d in rows]
    if style!=2:
        forearm = [(.865,.286,-.025,.024,.026),(.907,.284,-.021,.028,.029),
                   (.965,.276,-.010,.033,.035),(1.029,.269,.003,.043,.041),
                   (1.072,.260,.010,.047,.045),(1.114,.254,.012,.042,.044),
                   (1.154,.248,.007,.044,.047),(1.21,.239,.002,.050,.054),
                   (1.253,.226,.003,.053,.056)]
        if style==0:
            forearm = forearm[:-1]
        if not detail:
            forearm = [forearm[i] for i in ([0,2,3,4,5,6,-1] if mid else [0,2,4,5,-1])]
        mesh.profile(rings(forearm),SKIN,bones,n)
    if style==2:
        cuff = [(.875,.286,-.025,.034,.033),(.888,.286,-.024,.039,.037),
                (.905,.285,-.020,.039,.038),(.931,.282,-.016,.040,.041)]
        fore = [(.944,.281,-.014,.055,.052),(.973,.278,-.011,.061,.056),
                (1.004,.272,-.004,.054,.052),(1.067,.266,.010,.061,.058),
                (1.099,.261,.017,.065,.062),(1.122,.255,.008,.057,.058),
                (1.154,.247,.004,.064,.061),(1.207,.235,.002,.067,.066)]
        if not detail:
            cuff = cuff[::3]
            fore = [fore[i] for i in ([1,2,3,5,6,7] if mid else [1,5,7])]
    else:
        y = 1.165 if style==0 else 1.196
        x = .244 if style==0 else .236
        cuff = [(y,x,.006,.064,.069),(y+.006,x,.006,.071,.074),
                (y+.029,x-.005,.005,.071,.075)]
        fore = [(y+.034,x-.006,.005,.068,.072)]
        if not detail:
            cuff = cuff[::2]
            fore = []
    # Match the circular order of the armhole, starting under the arm.
    angles = np.linspace(-.25*TAU,.75*TAU,len(hole) if hole is not None else n,endpoint=False)

    def ring(section):
        y,x,z,w,d = section
        c = smooth(1.235,1.359,y)
        fold = exp(-((y-1.071)/.12)**2) if style==2 else 0
        line = []
        for a in angles:
            pinch = .003*sin(5*a+8*y)*(1-c)+.006*sin(3*a+43*y+s*.5)*fold
            tilt = -(.006+.011*sin(a))*c
            tilt += .016*sin(a)*(1-c) if style!=2 else .013*fold*cos(a+27*y)
            pinch += .004*max(0,cos(a))**2*sin(52*y+4*sin(a))*exp(-((y-1.23)/.092)**2)
            line.append((s*x+(w+pinch)*s*sin(a),y+tilt,z-(d+pinch)*cos(a)))
        return line
    rim = [ring(row) for row in cuff]
    mesh.patch(rim,TOP if style==0 else TRIM,bones,.84,True,s<0)
    fabric = [rim[-1]]+[ring(row) for row in fore]
    cloth = UNDER if style==2 else TOP
    if hole is not None:
        _set_in_sleeve(mesh,s,fabric,hole,cloth,bones,2 if detail else 1,
                       (.96,.81,1.05)[style])
    else:
        # A low-cost cap for the distant silhouette.
        cap = [(1.254,.221,.002,.067,.071),(1.342,.188,0,.065,.070),
               (1.383,.151,.002,.037,.042)]
        mesh.patch(fabric+[ring(row) for row in cap],cloth,bones,.96,True,s<0)
    if detail or mid:
        y,x,z,w,d = cuff[0]
        inset = ring((y+.012,x,z,w*.51,d*.51))
        mesh.patch([inset,rim[0]],UNDER if style==2 else TOP,bones,.41,True,s<0)
    if detail:
        # Keep the same finger proportions and wrist pivot as the heroes.
        _hand(mesh, BODIES[style], s, 1)
    else:
        palm = [(.749,.263,-.019,.008,.017),(.772,.277,-.022,.013,.031),
                (.811,.285,-.025,.017,.038),(.843,.286,-.028,.022,.041),
                (.89,.286,-.025,.025,.028)]
        hand = skin(4 if s<0 else 6)
        mesh.profile(rings(palm if mid else [palm[i] for i in [0,2,3,4]]),
                     SKIN,hand,7 if mid else 5,shade=.95)
        if mid:
            mesh.stroke([(s*.278,.850,-.046),(s*.273,.828,-.070),(s*.26,.801,-.076)],
                        [.014,.013,.006],SKIN,hand,.96,5)


def _walking_shoe(mesh,s,style,detail):
    """The same last, toe spring and contrasting sole through the LOD switch."""
    mid = mesh.name.startswith("Mid")
    n = 16 if detail else 10 if mid else 8
    bone = skin(9 if s<0 else 12)
    sole = [(.005,-.028,.055,.132),(.010,-.028,.060,.137),
            (.029,-.028,.061,.139),(.035,-.028,.059,.137)]
    vamp = [sole[-1],(.049,-.027,.060,.135),(.064,-.024,.059,.130),
            (.077,-.012,.055,.115),(.091,.001,.051,.097),(.111,.019,.048,.077),
            (.127,.024,.044,.060),(.123,.025,.031,.048)]

    def last(row,a,extra=0):
        y,z,w,d = row
        t = cos(a)
        # Asymmetric ball, instep, and a heel wide enough to support the ankle.
        x = (.94+.10*t+.23*t*t)*(w+extra)*sin(a)
        return np.array([s*(.090+.008*t)+x,y+.012*max(0,t)**6*(1-smooth(.065,.108,y)),
                         z-(d+extra)*t])
    def panel(rows,slot,shade):
        mesh.patch([[last(r,a) for a in np.linspace(0,TAU,n,endpoint=False)]
                    for r in rows],slot,bone,shade,True)
    if not detail:
        sole = [sole[i] for i in ([0,1,3] if mid else [0,3])]
        vamp = [vamp[i] for i in ([0,2,4,5,6] if mid else [0,2,4,6])]
    base = len(mesh.pos)
    panel(sole,SOLE,lambda i,p:.47+.21*smooth(.005,.029,p[1]))
    if detail or mid:
        for i in range(1,n-1):
            mesh.index.extend((base,base+i,base+i+1))
    panel(vamp,SHOE,.92)
    if detail:
        # Lace strips follow the rise of the vamp. Heel and toe overlays
        # are limited to the visible part of their respective arcs.
        for j in range(2,6):
            mesh.patch([[last(vamp[j],a,.003)+(0,dy,0) for a in np.linspace(-.51,.51,5)]
                        for dy in [0,.004]],TAPE,bone,.98)
        mesh.patch([[last(vamp[i],a,.002) for a in np.linspace(-1.04,1.04,8)]
                    for i in range(3)],SOLE if style==1 else SHOE,bone,.81)
        mesh.patch([[last(vamp[i],a,.002) for a in np.linspace(PI-.51,PI+.51,5)]
                    for i in [0,2,4,5]],UNDER,bone,.89)


def bottoms(mesh,s,style,detail):
    mid = mesh.name.startswith("Mid")
    short = style==1
    n = 18 if detail else 10 if mid else 7
    first = 7 if s<0 else 10
    def bones(p):
        x,y,z = p
        if y>.747:
            # Preserve a shared fly while letting each outside hip swing.
            seat = smooth(.765,.953,y)+smooth(.752,.796,y)*(1-smooth(.014,.073,abs(x)))
            return skin(first,PELVIS,seat)
        if y<.17:
            return skin(first+2,first+1,smooth(.076,.163,y))
        return leg_skin(s,y)
    if short:
        rows = [(.103,.090,.018,.034,.040),(.161,.091,.012,.038,.045),
                (.196,.091,.011,.041,.048),(.245,.092,.012,.045,.054),
                (.31,.095,.019,.054,.068),(.362,.095,.020,.057,.070),
                (.426,.095,.001,.049,.057),(.481,.095,-.022,.050,.054),
                (.516,.095,-.023,.053,.056),(.568,.095,-.014,.057,.064),
                (.652,.095,-.005,.068,.079)]
        profile = [(y,s*x,z,w,d) for y,x,z,w,d in rows]
        mesh.profile(profile[:3] if detail else profile[0:3:2],UNDER,bones,n,shade=.9)
        if detail:
            mesh.profile([(.164,s*.091,.012,.039,.046),(.174,s*.091,.012,.04,.047)],TOP,bones,n)
        calf = [2,3,4,5,6,7,8,9,10] if detail else [2,4,5,6,8,10]
        mesh.profile([profile[j] for j in calf],SKIN,bones,n)
        leg = [(.588,.099,-.010,.081,.090),(.596,.099,-.008,.086,.093),
               (.618,.099,-.007,.086,.093),(.625,.099,-.005,.082,.090),
               (.691,.096,-.001,.086,.098),(.749,.095,.004,.091,.104)]
    else:
        leg = [(.097,.090,.020,.065,.082),(.112,.090,.017,.068,.085),
               (.128,.090,.015,.066,.081),(.15,.093,.017,.071,.082),
               (.174,.095,.011,.064,.075),(.207,.096,.014,.069,.077),
               (.32,.096,.018,.070,.081),(.413,.095,.006,.064,.076),
               (.460,.095,-.012,.065,.072),(.485,.095,-.022,.069,.075),
               (.511,.095,-.022,.065,.070),(.538,.095,-.017,.070,.078),
               (.599,.094,-.008,.074,.084),(.70,.094,-.001,.084,.096),
               (.755,.094,.004,.090,.101)]
    if not detail:
        if short:
            keep = [0,2,4,5] if mid else [0,2,5]
        else:
            keep = [0,2,4,6,7,9,11,13,14] if mid else [0,5,6,9,13]
        leg = [leg[i] for i in keep]
    def panel(row):
        y,x,z,w,d = row
        calf = exp(-((y-.306)/.222)**2)
        knee = exp(-((y-.49)/.068)**2)
        ankle = exp(-((y-.151)/.062)**2)
        ring = []
        for a in np.linspace(-PI/2,1.5*PI,n+1):
            tuck = (.004*sin(5*a+9*y)+.002*cos(3*a-12*y+s))*(1-smooth(.692,.79,y))
            tuck += .006*ankle*cos(3*a+62*y+s)+.004*knee*sin(2*a+42*y+s)
            tuck += .006*calf if style==2 else 0
            bias = .012*sin(a+33*y)*ankle+.016*sin(2*a+13*y+s)*knee
            if short:
                bias += .009*sin(a+1.6)*(1-smooth(.62,.768,y))
            heel = .014*max(0,-cos(a))**2*(1-smooth(.11,.23,y))
            ring.append(np.array([s*(x+(w+tuck)*sin(a)),y+bias,z-(d+tuck)*cos(a)+heel]))
        return ring

    # At the crotch each leg opens along the inseam into one half of
    # the pelvis. The first and last vertex now run up the front and back.
    def hips(y,w,d,z):
        return [np.array([s*w*sin(a),y,z-d*cos(a)]) for a in np.linspace(0,PI,n+1)]
    rings = [panel(r) for r in leg]
    junction = panel((.793,.093,.007,.093,.109))
    rings.append(junction)
    rise = panel((.833,.092,.008,.092,.114))
    seat = hips(.833,.185,.127,.013)
    rings.append([p*.47+q*.53 for p,q in zip(rise,seat)])
    rings.append(hips(.871,.183,.126,.012))
    if detail or mid:
        rings.append(hips(.927,.172,.12,.007))
    if short:
        rings.append(hips(.983,.153,.113,.002))
        band = [rings[-1],hips(1.023,.146,.11,0),hips(1.024,.132,.096,0)]
        mesh.patch(band,THREAD,bones,.90,reverse=s<0)
    else:
        rings.append(hips(.968,.160,.114,.004))
    split = 2 if detail else 1
    if detail or short or mid:
        mesh.patch(rings[:split+1],THREAD if short else PANTS,bones,.84,reverse=s<0)
        rings = rings[split:]
    mesh.patch(rings,PANTS,bones,lambda i,p:.98-.12*exp(-((p[1]-.489)/.044)**2),reverse=s<0)
    if detail:
        # A returned cuff leaves no hole when the shoe lifts towards camera.
        y,x,z,w,d = leg[0]
        mesh.patch([panel((y+.018,x,z,w*.5,d*.5)),panel(leg[0])],
                   PANTS,bones,.49,reverse=s<0)
        # Side seams run up the same section angles as the trousers.
        edge = [[p[n//2]+(s*.001,0,depth) for depth in (-.0016,.0016)] for p in rings]
        mesh.patch(edge,THREAD,bones,.84,reverse=s<0)
    if short and (detail or mid):
        for a in (.37,1.27,2.4):
            mesh.patch([[(s*w*sin(b),y,z-d*cos(b)) for b in (a-.049,a+.049)]
                        for y,w,d,z in [(.974,.159,.119,.003),(1.024,.15,.113,0)]],
                       PANTS,bones,reverse=s<0)
        if s>0:
            from marea_leads import _stud
            _stud(mesh,np.array([0,1.004,-.114]),.006,METAL,bones,n=8)
        if detail:
            for back in (False,True):
                points = []
                for y,w,d,z in [(.865,.185,.126,.012),(.927,.172,.12,.007),(.977,.155,.114,.002)]:
                    a = 2.45 if back else 1.06-(y-.865)*3.2
                    extent = .33 if back else .026
                    row = [(s*(w+.003)*sin(t),y,z-(d+.003)*cos(t))
                           for t in np.linspace(a-extent,a+extent,5 if back else 2)]
                    points.append(row)
                mesh.patch(points,PANTS if back else THREAD,bones,.81,reverse=s<0)
    _walking_shoe(mesh,s,style,detail)


def torso(mesh,style,detail):
    from marea_leads import _armholes, _stud, _turned_panel

    mid = mesh.name.startswith("Mid")
    n = 28 if detail else 16 if mid else 10
    open_shirt = style==0
    breton = style==1
    jacket = style==2
    def bones(p):
        if open_shirt and p[1]<.93:
            t = (1-smooth(.798,.93,p[1]))*smooth(.018,.091,abs(p[0]))
            return skin(PELVIS,7 if p[0]<0 else 10,t)
        return body_skin(p[1])
    if breton:
        hem = [(1.012,.133,.097),(1.022,.138,.101),(1.039,.149,.113),
               (1.057,.142,.107),(1.102,.139,.108)]
    elif jacket:
        hem = [(.923,.184,.146),(.934,.188,.15),(.964,.187,.146),(.974,.181,.140),
               (.988,.196,.152),(1.02,.191,.147),(1.062,.172,.132)]
    else:
        hem = [(.862,.204,.161),(.867,.206,.161),(.885,.204,.159),
               (.932,.195,.152),(.993,.182,.143),(1.068,.163,.127)]
    chest = [(1.13,.161,.123),(1.185,.173,.136),(1.236,.185,.142),
             (1.287,.193,.137),(1.328,.198,.122),(1.35,.196,.107),
             (1.372,.174,.091),(1.393,.145,.077),(1.411,.095,.063),
             (1.423,.050,.042)]
    rows = hem+chest
    if detail:
        levels = rows
    elif mid:
        levels = [hem[0],hem[2],hem[-1]]+[chest[i] for i in [0,2,3,4,6,7,9]]
    else:
        levels = [hem[0],hem[2],hem[-1]]+[chest[i] for i in [2,4,6,7,9]]
    def shape(row,a,lift=0):
        y,w,d = row
        x,z = sin(a),cos(a)
        underarm = abs(x)**3
        ease = 1-smooth(1.34,1.418,y)
        if breton:
            w -= .015*smooth(1.11,1.204,y)*ease
            d -= .006*smooth(1.13,1.296,y)*ease
        elif jacket:
            w += .012*ease
            d += .008*ease
        tuck = .006*cos(6*a+10*y+style)*(1-smooth(1.046,1.27,y))
        tuck += .006*underarm*sin(48*y+4*z)*exp(-((y-1.153)/.12)**2)
        tuck += .004*sin(3*a+38*y)*exp(-((y-hem[-1][0])/.075)**2)
        tilt = -.012*underarm*exp(-((y-1.35)/.048)**2)
        tilt += .006*sin(4*a+11*y)*(1-smooth(1.019,1.24,y))
        if breton:
            tuck *= smooth(1.023,1.045,y)
            tilt *= smooth(1.023,1.045,y)
            if y>=1.411:
                # The last ring tucks under the neck. The outer edge drops
                # lower on the chest than at the nape.
                forward = max(0,z)**2
                sewn = y>1.418
                return np.array([(.051 if sewn else .093)*x,
                                 (1.415 if sewn else 1.397)-(.012 if sewn else .025)*forward,
                                 -(.048 if sewn else .067)*z-(.002 if sewn else .025)*forward])
        elif jacket:
            w -= .033*exp(-((y-1.379)/.048)**2)
        edge = max(0,z)**3*smooth(1.361,1.42,y)
        neckline = (.044 if breton else .018)*edge
        return np.array([(w+tuck+lift)*x,y+tilt-neckline,
                        .005-.008*smooth(1.03,1.31,y)-(d+tuck+lift+.024*edge)*z])
    def gap(row):
        return .25+.056*(1-smooth(.93,1.04,row[0]))+.27*smooth(1.264,1.397,row[0])
    def ring(row):
        a = gap(row) if open_shirt else 0
        return [shape(row,t) for t in np.linspace(a,TAU-a,n,endpoint=open_shirt)]
    if breton and not detail:
        levels.insert(-1,chest[-2])
    outer = [ring(row) for row in levels]
    if breton:
        mesh.patch(outer[-2:],TRIM,bones,.88,True)
        outer = outer[:-1]
    if jacket:
        edge = 2 if detail else 1
        mesh.patch(outer[:edge+1],TRIM,bones,.90,True)
        outer = outer[edge:]
    heights = [row[0] for row in levels]
    if jacket:
        heights = heights[edge:]
    holes = _armholes(mesh,outer,heights[:len(outer)],TOP,bones,
                      lambda i,p:.98-.12*smooth(.107,.20,abs(p[0])),
                      2 if detail else 1 if mid else 0,wrap=not open_shirt,underarm=1.236)
    if open_shirt:
        # Match the placket exactly at both endpoints. A broader panel
        # pokes through the coarser facets at the waist in distant views.
        mesh.patch([[shape(row,t*gap(row),-.008*(1-t*t))
                     for t in np.linspace(-1,1,7 if detail else 4)]
                    for row in levels],UNDER,bones)
        if detail or mid:
            mesh.profile([(1.389,0,0,.091,.077),(1.417,0,0,.080,.069),
                          (1.435,0,0,.071,.061),(1.425,0,0,.062,.054)],
                         TOP,bones,18 if detail else 10,opening=lambda y:.69)
            for s in (-1,1):
                def edge(row,offset,d):
                    return shape(row,s*(gap(row)+offset),d)
                mesh.patch([[edge(row,u,d) for u,d in [(-.01,-.013),(-.012,.003),(.112,.003)]]
                            for row in levels[:-1]],TOP,bones,.85,reverse=s<0)
                # A rolled edge tapers to the turned point at the neck.
                leaf = np.array([
                    [[88,1335,-124],[105,1321,-126],[119,1305,-121]],
                    [[73,1364,-110],[109,1350,-109],[148,1346,-82]],
                    [[65,1394,-83],[98,1389,-76],[136,1372,-45]],
                    [[59,1418,-57],[84,1412,-44],[107,1396,-9]],
                    [[65,1432,-31],[75,1433,-9],[82,1426,19]],
                ])*(s*.001,.001,.001)
                _turned_panel(mesh,leaf,s,2 if detail else 1,True)
                if detail:
                    for row in (hem[3],hem[4],chest[0],chest[2],chest[3]):
                        if s<0:
                            _stud(mesh,edge(row,.056,.005),.0062,METAL,bones,(s*.27,0,-1),7)
                    pocket = [[shape(row,s*a,.007) for a in np.linspace(.48,.97,5)]
                              for row in (chest[0],chest[1],chest[2])]
                    mesh.patch(pocket,TOP,bones,.89,reverse=s<0)
                    mesh.stroke(pocket[-1],[.0018]*5,TOP,bones,.65,4)
        return holes
    if jacket:
        rim = [(1.39,0,0,.099,.080),(1.414,0,0,.087,.072),
               (1.435,0,0,.077,.064),(1.438,0,0,.065,.054)]
        mesh.profile(rim if detail else rim[::2],TRIM,bones,n)
        if detail or mid:
            mesh.patch([[shape(row,a,.003) for a in (-.021,.021)]
                        for row in levels[:-1]],METAL,bones,.78)
        if detail or mid:
            for s in (-1,1):
                welt = [[shape(row,s*(a+u),.006) for u in (-.048,.048)]
                        for row,a in [(hem[4],1.015),(hem[5],.914),(hem[6],.817),(chest[0],.70)]]
                mesh.patch(welt,TRIM,bones,.88,reverse=s<0)
    return holes


# Look indices shared with walker_batches.gd. Keep the existing route cuts
# and independent hair styles, including the port crew's Hair4.
PREFIX = ("Far", "Mid", "")
BODIES = ("club", "breton", "varsity", "crew", "courier", "market",
          "lea", "niko", "bay", "shore", "garage")
HAIRCUTS = ("crew", "courier", "market", "lea", "niko", "bay")

# Additional residents start after the three playable outfits. Their
# silhouettes each have their own mid and far cut, including headgear.
RESIDENTS = ("barista", "skater", "mariner", "runner", "photographer", "visitor")
FACES = ("lea", "bay", "courier", "lea", "crew", "bay")


def clothes(style, detail):
    import marea_leads
    import marea_portraits
    import marea_street

    role = BODIES[style]
    mesh = Mesh(PREFIX[detail]+"Look"+str(style))
    portrait = ("bay", "lea", "courier")[style] if style < 3 else role
    if role in ("shore", "garage"):
        portrait = "bay"
    marea_portraits.head(mesh, portrait, detail)
    if style < 3:
        holes = torso(mesh, style, detail == 2)
        for side in (-1, 1):
            bottoms(mesh, side, style, detail == 2)
            sleeves_and_hands(mesh, side, style, detail == 2, holes.get(side))
    elif style < 6:
        marea_street.body(mesh, role, detail)
    else:
        marea_leads.body(mesh, role, detail)
    return mesh


def models():
    import marea_portraits
    import marea_barista, marea_skater, marea_mariner, marea_runner, marea_photographer, marea_visitor

    extras = (marea_barista, marea_skater, marea_mariner, marea_runner, marea_photographer, marea_visitor)
    assert tuple(mod.__name__[6:] for mod in extras) == RESIDENTS

    for detail in (2, 1, 0):
        for style in range(len(BODIES) if detail == 2 else 8):
            yield clothes(style, detail)
        for style in range(4):
            yield hairstyle(style, detail)
        for style, role in enumerate(HAIRCUTS, 4):
            if role == "bay" and detail != 2:
                continue
            mesh = marea_portraits.hair(role, detail)
            mesh.name = PREFIX[detail]+"Hair"+str(style)
            yield mesh
        for i, mod in enumerate(extras):
            body = Mesh(PREFIX[detail]+"Look"+str(i+11))
            marea_portraits.head(body, FACES[i], detail)
            mod.body(body,detail)
            hair = mod.hair(detail)
            hair.name = PREFIX[detail]+"Hair"+str(i+10)
            count = (len(body.index)+len(hair.index))//3
            if count > (1600,5500,21000)[detail]:
                raise ValueError(f"{RESIDENTS[i]} at tier {detail}: {count} triangles")
            if detail != 2:
                # Each route role owns a fixed cut. At street scale both
                # halves need only opaque dyes and the same pose row. Join
                # them here so a new role costs one draw instead of two.
                body.index.extend(len(body.pos)+v for v in hair.index)
                for attr in ("pos","normal","uv","rig"):
                    getattr(body,attr).extend(getattr(hair,attr))
            yield body
            if detail == 2:
                yield hair
    yield bag(1)
    yield bag(2)
    for i in range(3):
        yield handheld(i)


def bag(kind):
    mesh=Mesh("Carry"+str(kind))
    bones=skin(CHEST)
    bag_skin=lambda p:body_skin(p[1])
    def exterior(p):
        return np.array([p[0]*.71,max(0,p[1]-1.363)*2.6,p[2]])
    if kind==1:
        mesh.profile([(.999,0,.120,.075,.047),(1.017,0,.145,.115,.073),(1.052,0,.156,.128,.087),
                      (1.215,0,.149,.126,.081),(1.273,0,.140,.112,.060),(1.299,0,.125,.076,.035)],
                     BAG,bones,26)
        for s in [-1,1]:
            path=[(s*.110,1.034,.166),(s*.152,1.055,.078),(s*.151,1.080,-.029),
                  (s*.136,1.130,-.089),(s*.113,1.224,-.132),(s*.111,1.295,-.135),
                  (s*.113,1.345,-.116),(s*.111,1.385,-.082),(s*.109,1.404,-.031),
                  (s*.103,1.405,.027),(s*.104,1.380,.082),(s*.097,1.307,.135)]
            mesh.ribbon(path,[.010,.012,.015,.017,.018,.017,.017,.016,.016,.016,.015,.012],
                        BAG,bag_skin,exterior,.21,.9)
            mesh.stroke([(s*.120-.016,1.199,-.124),(s*.120,1.198,-.127),(s*.120+.016,1.198,-.125)],
                        [.0017,.0025,.0017],METAL,bag_skin,.84,6)
        mesh.profile([(1.026,0,.211,.090,.020),(1.043,0,.217,.108,.026),
                      (1.136,0,.216,.104,.022),(1.156,0,.205,.090,.016)],BAG,bones,20,shade=.82)
    else:
        mesh.profile([(.815,.182,.012,.047,.063),(.838,.190,.015,.059,.086),
                      (.983,.188,.014,.066,.091),(1.018,.180,.013,.054,.076)],BAG,skin(PELVIS),22)
        path=[(.193,.980,-.054),(.153,1.060,-.094),(.065,1.162,-.148),(-.032,1.282,-.154),
              (-.105,1.369,-.106),(-.114,1.392,-.055),(-.113,1.405,.011),
              (-.110,1.377,.075),(-.099,1.336,.122),(-.033,1.243,.151),
              (.047,1.143,.140),(.121,1.055,.103),(.177,.982,.075)]
        mesh.ribbon(path,[.016]*len(path),BAG,bag_skin,exterior,.17,.9)
    return mesh


def handheld(kind):
    mesh=Mesh(["Coffee","Camera","Phone"][kind])
    bone=skin(13)
    if kind==0:
        mesh.profile([(-.055,0,0,.026,.026),(-.052,0,0,.029,.029),
                      (.059,0,0,.038,.038),(.064,0,0,.039,.039)],UNDER,bone,18)
        mesh.profile([(-.026,0,0,.0325,.0325),(.028,0,0,.037,.037)],BAG,bone,18)
        mesh.profile([(.060,0,0,.040,.040),(.067,0,0,.041,.041),(.073,0,0,.037,.037)],INK,bone,18)
    elif kind==1:
        mesh.profile([(-.036,0,0,.067,.041),(-.030,0,0,.075,.047),
                      (.031,0,0,.075,.047),(.038,0,0,.065,.042)],INK,bone,16)
        mesh.stroke([(0,0,-.021),(0,0,-.049),(0,0,-.071)], [.031,.035,.030],METAL,bone,.77,18)
        mesh.oval((0,0,-.071),(.024,.024,.004),IRIS,bone,1,16)
    else:
        mesh.profile([(-.058,0,0,.027,.008),(-.054,0,0,.035,.011),
                      (.055,0,0,.035,.011),(.062,0,0,.028,.007)],INK,bone,12)
        mesh.oval((-.018,.046,.006),(.008,.010,.007),METAL,bone,.9,8)
    return mesh


def bake_folds(mesh):
    """Short-range ambient occlusion, packed with the existing vertex dye.

    Voxelise the rest surface with a 5 mm grid. Only sample a few centimetres
    along each ray so an elbow never bakes a long shadow into a moving shirt.
    """
    step = .005
    vertices = np.asarray(mesh.pos)
    indices = np.asarray(mesh.index)
    # Keep removable hair and hats out of the face bake. Only their real
    # shadows should move over the brow when changing styles in the studio.
    slots = (np.asarray(mesh.uv)[:,0]*32).astype(int)
    if "Hair" in mesh.name:
        faces = indices.reshape(-1,3)
        indices = faces[slots[faces[:,0]]!=27].flatten()
    points = (vertices - vertices.min(axis=0)) / step + 14
    volume = np.zeros(tuple(np.ceil(points.max(axis=0)).astype(int)+15), dtype=bool)
    triangles = points[indices.reshape(-1, 3)]
    while len(triangles):
        a, b, c = triangles.transpose(1, 0, 2)
        volume[tuple(((a+b+c)/3).astype(int).T)] = True
        # Bisect the longest edge until the remaining facets fit in a voxel.
        edges = triangles - np.roll(triangles, -1, axis=1)
        lengths = (edges**2).sum(axis=2)
        ids = np.flatnonzero(lengths.max(axis=1) > 2.25)
        first = lengths[ids].argmax(axis=1)
        a, b, c = (triangles[ids, (first+i)%3] for i in range(3))
        mid = (a+b)*.5
        triangles = np.concatenate((np.stack((a,mid,c), axis=1),np.stack((mid,b,c), axis=1)))
    normal = np.asarray(mesh.normal)
    occlusion = np.zeros(len(points))
    for i in range(32):
        z = (i+.5)/16 - 1
        r = math.sqrt(1-z*z)
        ray = np.array([cos(i*2.39996)*r, sin(i*2.39996)*r, z])
        weight = normal @ ray
        ids = np.flatnonzero(weight > .10)
        start = points[ids] + normal[ids]*.87
        blocked = np.zeros(len(ids))
        for distance in range(1, 12):
            hit = volume[tuple((start+distance*ray).astype(int).T)]
            blocked = np.maximum(blocked, hit*(1-distance/12))
        occlusion[ids] += blocked*weight[ids]
    uv = np.asarray(mesh.uv)
    # Eyelid dye also encodes distance to the lash line for the blink.
    strength = np.where((slots==SKIN)&(vertices[:,1]>1.45), .067, .105)
    uv[:,1] *= np.where(((slots>=3)&(slots<=6))|(slots==28), 1, np.clip(1-occlusion*strength,.38,1))
    mesh.uv = uv


def _output(path, data):
    # Godot watches these paths. A repeat bake should leave unmodified
    # resources alone, including masks currently in use by the importer.
    if not path.is_file() or path.read_bytes() != data:
        path.write_bytes(data)


def _png(image, filename, **options):
    stream = io.BytesIO()
    image.save(stream, format="PNG", **options)
    _output(OUT.with_name(filename),stream.getvalue())


def export(meshes):
    data=bytearray()
    doc={"asset":{"version":"2.0","generator":"Luma Bay boardwalk cast"},
         "scene":0,"scenes":[{"nodes":list(range(len(meshes)))}],"nodes":[],
         "meshes":[],"accessors":[],"bufferViews":[]}
    def accessor(values,shape,index=False,bounds=False):
        arr=np.array(values,dtype="<u2" if index else "<f4")
        while len(data)%4: data.append(0)
        view=len(doc["bufferViews"])
        doc["bufferViews"].append({"buffer":0,"byteOffset":len(data),"byteLength":arr.nbytes,
                                   "target":34963 if index else 34962})
        data.extend(arr.tobytes())
        item={"bufferView":view,"componentType":5123 if index else 5126,"count":len(arr),"type":shape}
        if bounds:
            item.update(min=arr.min(axis=0).tolist(),max=arr.max(axis=0).tolist())
        doc["accessors"].append(item)
        return len(doc["accessors"])-1
    for i,mesh in enumerate(meshes):
        if "Far" not in mesh.name and ("Look" in mesh.name or "Hair" in mesh.name):
            bake_folds(mesh)
        if not (0 < len(mesh.pos) <= 65536 and len(mesh.index) % 3 == 0
                and min(mesh.index) >= 0 and max(mesh.index) < len(mesh.pos)
                and all(np.isfinite(v).all() for v in (mesh.pos, mesh.normal, mesh.uv, mesh.rig))):
            raise ValueError(f"Invalid Boardwalk mesh {mesh.name}")
        attributes={"POSITION":accessor(mesh.pos,"VEC3",bounds=True),"NORMAL":accessor(mesh.normal,"VEC3"),
                    "TEXCOORD_0":accessor(mesh.uv,"VEC2"),"TEXCOORD_1":accessor(mesh.rig,"VEC2")}
        if hasattr(mesh,"tangent"):
            tangent = np.asarray(mesh.tangent)
            if (tangent.shape != (len(mesh.pos),4) or not np.isfinite(tangent).all()
                    or not np.allclose(np.linalg.norm(tangent[:,:3],axis=1),1,atol=.001)
                    or not np.all(np.abs(tangent[:,3])==1)):
                raise ValueError(f"Invalid strand directions in {mesh.name}")
            attributes["TANGENT"] = accessor(tangent, "VEC4")
        doc["meshes"].append({"name":mesh.name,"primitives":[{"attributes":attributes,
                              "indices":accessor(mesh.index,"SCALAR",True),"mode":4}]})
        doc["nodes"].append({"name":mesh.name,"mesh":i})
        print(f"{mesh.name:12s} {len(mesh.index)//3:6d} triangles")
    while len(data)%4: data.append(0)
    doc["buffers"]=[{"byteLength":len(data)}]
    text=json.dumps(doc,separators=(",",":")).encode()
    text+=b" "*((-len(text))%4)
    OUT.parent.mkdir(exist_ok=True,parents=True)
    _output(OUT,struct.pack("<4sII",b"glTF",2,28+len(text)+len(data))+
                    struct.pack("<I4s",len(text),b"JSON")+text+
                    struct.pack("<I4s",len(data),b"BIN\0")+data)


def apparel_prints():
    # Hand-lettered screen print and a two-layer tackle-twill back number.
    # Stroke coordinates are our own lettering and work without an installed font.
    unit=512
    navy=(40,66,73,255)
    sea=(107,152,146,255)
    clay=(178,88,68,255)
    cream=(237,221,185,255)
    image=Image.new("RGBA",(unit*2,unit*2))
    d=ImageDraw.Draw(image)
    glyphs={
        "A":[[(0,1),(.42,0),(1,1)],[(.19,.60),(.77,.60)]],
        "B":[[(0,1),(0,0),(.62,0),(.93,.18),(.86,.43),(.52,.51),(0,.52)],
             [(.43,.50),(.89,.59),(.98,.82),(.72,1),(0,1)]],
        "L":[[(.05,0),(.05,1),(.98,1)]],
        "M":[[(0,1),(0,0),(.48,.57),(.98,0),(.98,1)]],
        "U":[[(0,0),(0,.74),(.20,.98),(.70,1),(.98,.76),(.98,0)]],
        "Y":[[(0,0),(.48,.48),(.99,0)],[(.48,.48),(.48,1)]],
        "2":[[(.04,.22),(.19,.035),(.74,.035),(.95,.19),(.95,.41),
              (.10,.88),(.10,.99),(.98,.99)]],
        "7":[[(0,.04),(.98,.04),(.98,.18),(.30,1)]],
    }
    def label(text,cx,y,w,h,stroke,color,arc=0):
        pitch=w/len(text)
        for i,letter in enumerate(text):
            if letter==" ": continue
            x=cx-w*.5+pitch*(i+.1)
            center=(i+.5-len(text)*.5)/(len(text)*.5)
            top=y+arc*center**2
            for path in glyphs[letter]:
                pts=[(x+u*pitch*.77,top+v*h) for u,v in path]
                d.line(pts,fill=color,width=stroke,joint="curve")
    label("LUMA BAY",256,37,464,61,13,navy,25)
    d.ellipse((111,129,390,409),outline=navy,width=9)
    d.arc((126,143,375,392),188,352,fill=sea,width=6)
    d.ellipse((178,167,270,259),fill=clay)
    # Windward rock, a lifted wing, a white neck bent toward the water.
    d.polygon([(90,321),(170,281),(228,291),(279,274),(322,292),(411,285),
               (394,307),(321,316),(255,309),(179,320)],fill=sea)
    d.polygon([(99,289),(173,247),(213,239),(237,226),(251,198),
               (276,185),(301,191),(322,208),(356,219),(320,216),
               (297,204),(280,204),(267,222),(266,246),(251,265),
               (212,281),(164,285),(131,295),(176,268)],fill=navy)
    d.polygon([(154,274),(208,244),(230,240),(212,254),(190,262)],fill=cream)
    d.polygon([(227,276),(256,257),(267,241),(263,266),(248,282)],fill=cream)
    for j in range(3):
        y=330+j*12
        d.line([(140+j*11,y),(191,y-5),(243,y+2),(300,y-5),(369-j*14,y-7)],
               fill=navy if j!=1 else sea,width=5)
    d.line([(167,415),(345,415)],fill=clay,width=5)
    d.line([(201,427),(312,427)],fill=navy,width=4)
    # Chenille lettering with a dark keyline and recessed red stitch.
    for stroke,color in [(38,(66,26,32)),(27,cream),(3,(197,152,103))]:
        label("BAY",unit+256,48,369,106,stroke,color,23)
    for stroke,color in [(68,(66,26,32)),(54,cream),(4,(197,152,103))]:
        label("27",unit+256,219,348,224,stroke,color)
    # Lower tiles are seamless, monochrome dye masks. Repeat the same
    # branches across tile edges and let the imported mips filter the print.
    for tile in range(2):
        ink = Image.new("L", (unit,unit))
        pen = ImageDraw.Draw(ink)
        for u,v,scale,angle in [(70,110,.97,-.24),(342,377,.83,.44),
                                (292,79,.54,-.48),(15,334,.55,.09)]:
            for x in (u-unit,u,u+unit):
                for y in (v-unit,v,v+unit):
                    def point(a,b):
                        return x+scale*(a*cos(angle)-b*sin(angle)),y+scale*(b*cos(angle)+a*sin(angle))
                    pen.line([point(0,0),point(-14,79),point(-35,171)],fill=172,width=round(8*scale))
                    if tile == 0:
                        for a in [-2.99,-2.36,-1.82,-1.19,-.63,.02,.72,2.50]:
                            def leaf(t,off=0):
                                return point(122*t*cos(a)-off*sin(a),113*t*sin(a)+56*t*t+off*cos(a))
                            pen.line([leaf(j/12) for j in range(13)],fill=245,width=4)
                            for j in range(2,18):
                                t=j/18
                                for side in (-1,1):
                                    r=side*20*sin(PI*t)**.65
                                    pen.polygon([leaf(t),leaf(t+.16,r),leaf(t+.049)],fill=218)
                    else:
                        # Two-tone botanical block print on the market blouse.
                        # Repeated stems cross the edge of the swatch.
                        def petal(cx,cy,a,length,width,tone):
                            def pt(t,w):
                                return point(cx+t*cos(a)-w*sin(a),cy+t*sin(a)+w*cos(a))
                            ring = [pt(length*k,side*width*sin(PI*k)**.74)
                                   for side in (-1,1) for k in (np.linspace(0,1,7) if side<0
                                                                 else np.linspace(.92,.08,6))]
                            pen.polygon(ring,fill=tone)
                            pen.line([pt(1,0),pt(.88*length,.06*width)],fill=56,width=2)
                        for j in range(7):
                            side = (-1)**j
                            cx,cy = -j*4, j*23+4
                            a = -.63 if side>0 else PI+.63
                            petal(cx,cy,a,79-abs(j-3)*7,15,222)
                        for cx,cy,r in [(0,-16,48),(73,66,34),(-92,124,39)]:
                            for j in range(6):
                                petal(cx,cy,j*TAU/6+.19,r,13 if r>40 else 10,244)
                            px,py=point(cx,cy)
                            pen.ellipse([px-7,py-7,px+7,py+7],fill=114,outline=255,width=2)
        # R = leaf print, G = cotton slubs, B = diagonal denim twill. Keep
        # the material channels opaque so the importer retains their RGB.
        rng = np.random.default_rng(42+tile)
        v,u = np.indices((unit,unit))
        def dye(grain):
            return Image.fromarray(np.uint8(np.clip(183 + grain, 0, 255)))
        noise = rng.normal(0, 13, (unit,unit))
        fibre = rng.normal(0, 8, (unit,1)) + rng.normal(0, 6, (1,unit))
        weave = np.cos((v+u)*TAU/8) * np.sin((u-v)*TAU/6.4)
        if tile==0:
            cotton = dye(noise + fibre + 20*weave)
            denim = dye(.7*noise + .55*fibre + 26*np.cos((u+2*v)*TAU/8))
        else:
            # Low frequency mottling survives mip filtering; use G and B
            # in the second swatch to break up worn cuffs, canvas and shoes.
            def weather(n):
                samples = rng.standard_normal((n,n))
                q = np.arange(unit)*n/unit
                i,j = q.astype(int),(q.astype(int)+1)%n
                w = q-i
                h = samples[:,i]*(1-w)+samples[:,j]*w
                return h[i,:]*(1-w[:,None])+h[j,:]*w[:,None]
            cotton = dye(21*weather(6)+13*weather(23)+8*weather(56)+.4*noise)
            denim = dye(17*weather(11)+17*weather(37)+10*weather(110)+.6*noise)
        image.paste(Image.merge("RGB",(ink,cotton,denim)),(tile*unit,unit))
    _png(image,"club_prints.png",optimize=True)


def _complexion(role, size, seed):
    """Linear masks in mm from the eye line. A shared origin keeps the
    freckles and creases attached to the rest mesh as the expression changes.

    R: pigment and cavity, G: flush, B: pores, A: height for skin normals.
    Pigment stays in the wardrobe, so each complexion keeps its own values.
    """
    age = {"crew":.59,"market":1.,"niko":.21,"bay":.07}.get(role,.0)
    y,x = np.indices((size,size),dtype=float)
    x = (x+.5)*200/size-100
    y = 80-(y+.5)*220/size
    a = abs(x)
    rng = np.random.default_rng(seed)

    def field(n):
        tile = Image.fromarray(rng.standard_normal((n,n)).astype("f"))
        return np.asarray(tile.resize((size,size), Image.Resampling.BICUBIC))

    def mound(x0,y0,rx,ry):
        return np.exp(-((a-x0)/rx)**2-((y-y0)/ry)**2)

    # Orbit, inner canthus, eye bag and brow ridge.
    orbital = mound(35,4,22,12)
    bag = -12.3-2.8*age+.010*(a-35)**2+.105*(a-35)+.5*np.sin(.18*x)
    shade = .86-.32*orbital-.12*mound(19,-1,6,6)
    shade -= (.105+.115*age)*mound(33,bag,16,1.9)
    shade -= .08*mound(51,-5+.28*(a-49),7,1.1)
    shade += .07*mound(45,bag+3,18,3) + .049*mound(36,16,22,4)
    # Cheek plane, temples, underside of the nostril, philtrum and chin.
    shade += .061*mound(48,-23,18,9)-.094*mound(71,12,16,38)
    shade -= .145*mound(7,-43,12,4)+.073*mound(16,-38,3,7)
    shade -= .045*mound(0,-51,3.8,6)+.08*mound(31,-63,4,5)
    shade += .046*mound(6,-51,3.6,7)-.14*mound(0,-74,15,4)
    shade -= .07*mound(48,-58-.48*(a-48),24,15)+.15*mound(13,50,68,22)
    # Soft return under the hairline and the fold that runs from the
    # side of the nose past the mouth. The corners follow the cheek lift.
    shade -= .24*mound(0,72+.10*a,53,10)
    fold = 18 + .67*(-y-38) - .009*(y+45)**2+age+.47*np.sin(.32*y)
    shade -= (.08+.13*age)*mound(fold,-56,2.9,14+age*7) + .13*mound(31,-62,2.3,3.8)
    shade += .052*mound(fold+4,-50,3.8,13)
    shade += .037*mound(1,-89,20,10)
    shade += .012*field(20)+.012*field(82)+.014*field(280)
    roses = .81*mound(52,-31,24,16)+.69*mound(4,-33,17,14)
    roses += .39*orbital + .33*mound(0,-63,31,11)+.13*mound(16,25,48,32)
    roses += .052*field(26)+.032*field(64)
    # Irregular clusters rather than an evenly spaced grid.
    pores = .5+.083*field(512)+.047*field(196)
    for i in range({"lea":470,"bay":220,"crew":185,"market":145,"niko":68,"courier":48}[role]):
        cx = rng.uniform(-68,68)
        cy = rng.normal(-17-.17*abs(cx), 7.3)
        r = rng.uniform(.25,1.03) * (1+.31*age)
        u,v = round((cx+100)*size/200),round((80-cy)*size/220)
        patch = np.s_[v-6:v+7,u-6:u+7]
        spot = np.exp(-((x[patch]-cx)/r)**2-((y[patch]-cy)/(.82*r))**2)
        shade[patch] -= spot*rng.uniform(.08,.38)
        roses[patch] += spot*.14
    # Local relief between profile stations. Heights soften the planar
    # cheek into the lower eyelid, nose wing and philtrum under moving light.
    lid = -7+.009*(a-35)**2+.105*(a-35)
    relief = .51+.18*mound(36,lid,16,3.8)-.115*mound(33,bag,17,1.9)
    relief += .18*mound(35,17,24,7)-.14*mound(38,11+.17*(a-35),18,2)
    relief += .19*mound(9,-36,6,6) - .18*mound(17,-39,3,7)
    relief += .16*mound(6,-51,3.5,6) - .23*mound(0,-75,18,3)
    relief -= .24*mound(fold,-56,3,13)+.18*mound(32,-62,3.1,4.2)
    relief += .035*field(76) + .023*field(178) + .17*(pores-.5)
    # Fine outer-eye creases, broken edges and a softer, cooler orbit.
    for j in range(3):
        track = -4-j*2 + (.33-j*.3)*(a-50) + .52*field(22)
        edge = mound(54,track,7.3,.57)
        shade -= (.078+.17*age)*edge
        relief -= (.068+.16*age)*edge
    shade -= .12*mound(37,lid,18,1.35) + .09*mound(24,-7,7,5)
    shade += .09*mound(40,lid-1.6,15,1.3) - .10*mound(36,9,21,6)
    shade -= .071*mound(19,-38,3,7) + .096*mound(32,-61,3,3)
    shade -= .065*mound(52,41,23,26)+.125*mound(62,-49,21,22)
    roses += .14*mound(23,-5,10,7)+.13*mound(46,8,14,12)
    # Sun exposure and glabella folds. Vary their spacing between faces,
    # and keep the high-frequency relief soft enough for handheld cameras.
    if age:
        for i in range(3):
            line = 33+8*i+.0018*x*x+1.12*np.sin(.12*x+seed+i*.3)+.33*field(41)
            shade -= age*(.086*mound(14,line,30,1.)-.035*mound(15,line-2,33,1.4))
            relief -= .13*age*mound(18,line,30,1.3)
        shade -= age*(.13*mound(7+.15*(y-19),21,1.1,10)+.12*mound(34,-78,2,9))
        shade -= age*.10*mound(32,bag-4.1,13,1.16)
        relief -= age*.18*mound(fold,-60,2.8,20)
        shade += .024*age*field(50)
    if role in ("bay","niko","courier"):
        # A cool five-o'clock shadow stops at the border of the lips.
        beard = np.clip((-y-40+.40*(a-26))/22,0,1)*(1-mound(0,-62,33,13))
        beard *= {"bay":.42,"niko":1.,"courier":.87}[role]
        shade -= beard*(.15+.095*field(size))
        roses *= 1.-.7*beard
        pores += beard*.084*field(size)
    if role=="lea":
        # Soft lid fold and a narrow highlight along the wet lower rim.
        upper = 10.1-.012*(a-37)**2+.15*(a-35)
        shade -= .105*mound(40,upper,17,1.7)
        shade += .067*mound(34,upper-2.4,14,1.65)
        shade += .088*mound(36,lid+.42,15,.88)
        roses += .12*mound(48,-23,23,9)+.12*mound(41,upper,19,4.2)
        # The curved mouth casts a soft shadow into the chin crease.
        shade -= .108*mound(3,-76+.011*a*a,15,2.9)
        shade += .072*mound(6,-56-.009*a*a,8,2.2)
        relief += .09*mound(6,-56-.009*a*a,8,2.2)
    for _ in range(100 if role in ("lea","crew","market") else 28):
        cx,cy = rng.uniform(-57,57),rng.uniform(23,65)
        u,v = round((cx+100)*size/200),round((80-cy)*size/220)
        patch = np.s_[v-6:v+7,u-6:u+7]
        spot = np.exp(-((x[patch]-cx)**2+(y[patch]-cy)**2)/rng.uniform(.09,.68))
        shade[patch] -= spot*rng.uniform(.09,.27)
    # Fine, directional creases and colour zones are precomputed in the
    # existing maps. They remain attached to the rest mesh while smiling.
    pores += .105*mound(30,-9,24,7) - .056*mound(4,-32,15,12)
    cheek = mound(46,-26,24,14)
    flush = .052*field(12)+.059*field(71)+.082*field(157)
    roses += flush*(.44+cheek) + .14*cheek + .092*mound(19,-34,3,7)
    roses -= .18*mound(27,-9,15,5)
    bridge = mound(3,-21,6,16)
    shade += .066*bridge - .058*mound(12,-17,6,18)
    shade += .052*mound(8,-48,5,7) + .039*mound(49,-22,19,10)
    shade -= .047*mound(65,-68,34,27)+.052*mound(5,-103,26,9)
    # Wrinkles converge on the inner brow and fan out at the corners.
    for k in range(2):
        rise = 19+5*k+.087*(a-27)+.73*field(26)
        arc = mound(31,rise,23,.71)
        relief -= (.08+.11*age)*arc
        shade -= (.05+.1*age)*arc
    # Compress pore spacing on the nose and break up the surface film
    # around the jaw, independently of the diffuse pigmentation.
    stain = field(242)
    bump = field(size)
    local = (.021*stain+.022*bump)*(.62+.3*cheek+.31*bridge)
    relief += local-.066*np.maximum(.0,stain-1.42)
    relief += .055*mound(35,-7.3+.008*(a-35)**2,16,2)
    shade += .007*bump + .023*field(18)
    pack = np.stack((shade,roses,pores,relief),axis=2)
    return np.uint8(np.clip(pack*255,1,255))


def _iris():
    # Use the remaining cell for the iris stroma. Interrupted radial
    # fibres and the ring around the pupil are filtered by the same mips.
    rng = np.random.default_rng(112)
    y,x = (np.indices((256,256))+.5-128)/120.
    r = np.hypot(x,y)
    a = np.arctan2(y,x)
    def radial(n, delta):
        samples = rng.normal(0,1,n)
        return np.interp((a+delta)*n/TAU,np.arange(n),samples,period=n)
    warp = .012*np.sin(17*a+11*r)+.019*np.sin(4*a-4*r)
    fibres = radial(243,warp)*.68+radial(123,.43*warp)*.51+radial(49,warp)*.44
    ring = .53+.039*radial(46,warp)
    corona = np.exp(-((r-ring)/.075)**2)
    flecks = np.exp(-((r-.72-.04*fibres)/.11)**2)*np.clip(.4*radial(88,warp),0,1)
    edge = np.clip((1.-r+.017*fibres)*5.25,0,1)
    return np.uint8(np.clip(np.stack((.53+.21*fibres,corona,flecks,edge),axis=2)*255,1,255))


def portrait_detail():
    # Three 512px lead portraits, three 256px pedestrians and one iris.
    atlas = np.empty((1024,1024,4),dtype=np.uint8)
    for i,role in enumerate(("lea","bay","niko","crew","courier","market")):
        n = 512 if i<3 else 256
        x,y = [(0,0),(512,0),(0,512),(512,512),(768,512),(512,768)][i]
        atlas[y:y+n,x:x+n] = _complexion(role,n,312+141*i)
    atlas[768:,768:] = _iris()
    _png(Image.fromarray(atlas),"portrait_detail.png")


def strand_detail():
    """Linear strand colour, slope, gloss and four cutout patterns."""
    rng = np.random.default_rng(8149)
    v,u = np.indices((256,512),dtype=float)
    v /= 256
    u /= 512
    # Uneven groups of fibres with two independent comb directions.
    def fibres(width, sweep, phase):
        noise = rng.normal(0,1,width)
        x = (u+sweep*np.sin(TAU*(u*3+v)+phase)+.002*np.cos(TAU*(v*2+u*5)))*width
        left = np.floor(x).astype(int)
        f = x-left
        return noise[left%width]*(1-f)+noise[(left+1)%width]*f
    clumps = .76*fibres(31,.014,.9)+.34*fibres(79,.006,2.4)
    strands = .61*fibres(193,.009,.2)+.54*fibres(361,.005,1.5)
    flow = np.cos(TAU*(u*16+v*.99+.13*np.sin(6*TAU*u)))
    filament = fibres(435,.002,.81)
    light = .51+.071*clumps+.161*strands+.048*filament+.014*flow
    slope = .50+.33*np.gradient(.65*clumps+strands+.26*filament,axis=1)
    gloss = .50+.069*clumps+.136*fibres(111,.008,1.1)+.052*strands+.05*flow
    # Four curved clumps in the spare alpha channel. Root and tip lengths
    # vary by fibre, leaving openings in the outline without a blend pass.
    coverage = np.zeros_like(u)+.005
    for index,count in enumerate((37,28,21,17)):
        lane = np.s_[:,index*128:(index+1)*128]
        across = u[lane]*4-index
        t = v[lane]
        bend = (.012+.013*index)*np.sin(t*TAU+.4*index)
        for j in range(count):
            start = rng.uniform(-.37,.37)
            end = .44*start + rng.uniform(-.223,.223)
            length = rng.uniform(.61,.99)
            track = .5+start+(end-start)*t+bend + rng.uniform(-.13,.13)*np.sin(PI*t)
            track += .033*np.sin(t*rng.uniform(3.,7.)+rng.uniform(0,TAU))
            width = rng.uniform(.009,.021)*np.sqrt(np.clip(1.-t/length,0,1))
            ink = np.clip((width-np.abs(across-track))*112+.45,0,1)*np.clip(36*(length-t),0,1)
            coverage[lane] = np.maximum(coverage[lane],ink)
    atlas = np.stack([light,slope,gloss,coverage],axis=2)
    _png(Image.fromarray(np.uint8(np.clip(atlas*255,0,255))),"strand_detail.png")


if __name__=="__main__":
    export(list(models()))
    apparel_prints()
    portrait_detail()
    strand_detail()
