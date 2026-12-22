"""Model the Luma Bay pedestrians in metres and bake their shared draw surfaces.

The UV channels carry fabric/skin regions and two joint weights. All vertices,
faces, tailoring, haircuts and accessories are constructed here from original
profiles. Run with Python, NumPy and Pillow to rebuild the GLB and shared print atlas.
"""
import json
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
    from marea_portraits import _surface_uv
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
    slices=(12,24,44)[detail]
    rows = (5,8,10)[detail]
    mesh.patch([[hair_point(a,t) for a in np.linspace(0,TAU,slices,endpoint=False)]
                for t in np.linspace(1,0,rows)],26 if detailed else HAIR,solid,wrap=True)
    if detail==1:
        # A few broad tufts break the outline above the forehead and ears;
        # the individual fibre texture is reserved for the close cut.
        part = [.52,-.47,.72,-.34][style]
        for j in range(7):
            angle = -.99+.33*j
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
            mesh.ribbon(path,[width*k for k in [.20,.60,.82,1,.96,.80,.52,.045]],
                        HAIR,solid,lambda p:p-[.006,1.615,-.009],.27,
                        .80+.19*(.5+.5*sin(j*3.1)),6)
            _surface_uv(mesh,[(.5+.5*cos(c*TAU/6),r/7) for r in range(8) for c in range(6)])
    if style==3:
        strands = (1, 3, 7)[detail]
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
    mesh.pos = np.asarray(mesh.pos) - [0, .027, 0]
    return mesh


def sleeves_and_hands(mesh,s,style,detail):
    bones=lambda p:arm_skin(s,p[1])
    n=18 if detail else (10 if mesh.name.startswith("Mid") else 8)
    def rings(rows):
        return [(y,s*x,z,rx,rz) for y,x,z,rx,rz in rows]
    forearm=[(.880,.286,-.025,.030,.029),(.908,.285,-.020,.030,.028),
             (.957,.278,-.011,.033,.031),(1.025,.270,.000,.044,.040),
             (1.073,.261,.008,.046,.043),(1.117,.254,.010,.041,.045),
             (1.150,.251,.008,.043,.046),(1.213,.242,.007,.046,.053),
             (1.287,.222,.004,.057,.055),(1.345,.198,.001,.067,.062),
             (1.374,.183,.002,.048,.052)]
    if style!=2:
        # Stop just inside the sleeve, past the last elbow blend.
        mesh.profile(rings(forearm[:9]),SKIN,bones,n)
    path=[(.882,.288,-.025,.039,.037),(.901,.287,-.022,.045,.042),(.946,.280,-.012,.045,.043),
          (1.005,.272,.000,.055,.048),(1.069,.263,.015,.055,.053),(1.093,.261,.017,.061,.055),
          (1.118,.259,.004,.052,.054),(1.142,.255,.007,.062,.060),(1.192,.243,.006,.064,.062),
          (1.227,.238,.003,.073,.067),(1.259,.230,.002,.078,.073),(1.302,.216,0,.073,.077),
          (1.341,.198,0,.071,.074),(1.371,.183,0,.059,.059),(1.387,.168,0,.037,.036),
          (1.396,.140,0,.014,.017)]
    sleeve_start=[8,9,0,7][style]
    mesh.profile(rings(path[sleeve_start:]),UNDER if style in [2,3] else TOP,bones,n)
    hem=path[sleeve_start]
    a,x,z,rx,rz=hem
    if style==2:
        cuff=[(.878,.288,-.025,.037,.036),(.885,.288,-.024,.044,.042),(.920,.284,-.019,.044,.041)]
        mesh.profile(rings(cuff),TRIM,bones,n)
        mesh.profile(rings([(.892,.287,-.022,.0448,.0426),(.902,.286,-.021,.045,.0424)]),TOP,bones,n)
    else:
        mesh.profile(rings([(a-.003,x,z,rx*.97,rz*.97),(a+.005,x,z,rx*1.019,rz*1.02),
                            (a+.020,x-.003,z,rx*1.026,rz*1.02)]),
                     TRIM if style==1 else (UNDER if style==3 else TOP),bones,n,shade=.92)
    # Relaxed hand with a fleshy thumb pad, tapered fingers and a curved palm.
    hand_bone=skin(4 if s<0 else 6)
    if not detail:
        # Retain finger length and knuckle taper through both LOD changes.
        palm = [(.767,.270,-.026,.006,.008),(.780,.276,-.023,.012,.026),
                (.807,.284,-.024,.016,.035),(.84,.286,-.027,.023,.041),
                (.863,.286,-.026,.023,.037),(.888,.286,-.025,.027,.028)]
        mesh.profile(rings(palm),SKIN,hand_bone,7 if n==10 else 5,shade=.98)
        if n==10:
            mesh.stroke([(s*.278,.853,-.049),(s*.274,.837,-.066),(s*.264,.809,-.064)],
                        [.014,.013,.005],SKIN,hand_bone,.96,5)
        return
    mesh.profile(rings([(.804,.282,-.023,.014,.024),(.818,.283,-.026,.018,.033),
                       (.841,.286,-.027,.023,.041),(.863,.286,-.026,.023,.037),
                       (.888,.286,-.025,.027,.028)]),SKIN,hand_bone,n,shade=.98)
    if detail:
        for j in range(4):
            z=-.052+.017*j
            end=.768+.003*abs(j-1)+.010*max(0,j-2)
            mesh.stroke([(s*.284,.833,z),(s*.284,.812,z+.001),(s*.281,.793,z+.003),
                         (s*.275,end+.003,z+.007),(s*.269,end,z+.009)],
                        [.0090,.0095,.0085,.0074,.0047],SKIN,hand_bone,.96,8)
        mesh.stroke([(s*.278,.853,-.049),(s*.275,.841,-.065),(s*.270,.824,-.070),
                     (s*.264,.809,-.064)],[.014,.012,.010,.0065],SKIN,hand_bone,.98,9)


def bottoms(mesh,s,style,detail):
    n=20 if detail else (10 if mesh.name.startswith("Mid") else 8)
    bones=lambda p:leg_skin(s,p[1])
    def leg(rows):
        return [(y,s*x,z,rx,rz) for y,x,z,rx,rz in rows]
    profile=[(.091,.090,.018,.031,.036),(.138,.091,.014,.034,.039),
             (.203,.092,.013,.040,.050),(.298,.095,.020,.051,.064),
             (.358,.096,.018,.059,.071),(.420,.094,.001,.049,.058),
             (.478,.094,-.020,.049,.051),(.505,.095,-.027,.052,.056),
             (.543,.094,-.016,.057,.060),(.610,.095,-.009,.063,.071),
             (.705,.094,-.002,.072,.084),(.788,.093,.003,.079,.094),
             (.848,.088,.008,.087,.101),(.908,.078,.007,.083,.096)]
    if style==1:
        mesh.profile(leg(profile[:11]),SKIN,bones,n)
        sock=[(.109,.090,.017,.037,.041),(.144,.091,.014,.038,.044),(.176,.091,.012,.040,.047)]
        mesh.profile(leg(sock),UNDER,bones,n)
        mesh.profile(leg([(.153,.091,.013,.0398,.0459),(.160,.091,.0125,.0404,.0464)]),TOP,bones,n)
        pant=leg([(.608,.096,-.009,.075,.082),(.62,.096,-.008,.079,.086),
                  (.65,.097,-.005,.080,.086),(.706,.095,0,.083,.092),
                  (.775,.095,.004,.090,.103),(.839,.089,.009,.095,.110),
                  (.907,.083,.008,.091,.107),(.952,.078,.004,.078,.094)])
    else:
        flare=(.012 if style==2 else 0)
        pant=leg([(.091,.090,.020,.060+flare,.075),(.107,.090,.018,.061+flare,.074),
                  (.125,.090,.013,.063+flare,.078),(.145,.091,.021,.060+flare,.067),
                  (.178,.091,.011,.064+flare,.073),(.228,.091,.013,.059+flare,.064),
                  (.325,.094,.020,.065,.078),(.396,.094,.011,.060,.074),
                  (.450,.094,-.005,.060,.068),(.475,.094,-.012,.063,.073),
                  (.497,.094,-.023,.061,.068),(.520,.094,-.019,.064,.074),
                  (.547,.094,-.010,.066,.079),(.625,.095,-.006,.072,.087),
                  (.718,.095,.001,.083,.094),(.805,.091,.008,.092,.107),
                  (.878,.086,.009,.098,.114),(.936,.079,.006,.090,.097)])
    def crease(p,a,i):
        x,y,z=p
        wrinkle=(.0023*sin(6*a+2.6*y)+.0023*cos(4*a+11*y))*(.45+.55*sin(6*y)**2)
        if style!=1:
            wrinkle+=.0045*cos(2*a+63*y)*exp(-((y-.14)/.07)**2)
            wrinkle+=.0033*sin(3*a+55*y)*exp(-((y-.49)/.07)**2)
        return x+sin(a)*wrinkle,y,z-cos(a)*wrinkle
    mesh.profile(pant,PANTS,bones,n,crease)
    if style==1:
        mesh.profile(leg([(.608,.096,-.009,.077,.084),(.612,.096,-.009,.080,.088),
                          (.637,.096,-.006,.081,.090)]),THREAD,bones,n,shade=.91)

    foot=skin(9 if s<0 else 12)
    boot=style==3
    sole=[(.006,.090,-.026,.055,.132),(.013,.090,-.030,.061,.139),
          (.027,.090,-.029,.064,.143),(.039,.090,-.028,.063,.143)]
    def toe(p,a,_i):
        x,y,z=p
        return x + s*(-.010*cos(a)), y+.011*max(0,cos(a))**4, z
    mesh.profile(leg(sole if detail else [sole[0],sole[2],sole[3]]),SOLE,foot,n,toe)
    upper=[(.039,.09,-.028,.063,.142),(.050,.09,-.028,.063,.141),
           (.061,.09,-.024,.062,.135),(.073,.09,-.007,.056,.117),
           (.087,.09,.009,.051,.099),(.107,.09,.023,.048,.076),
           (.129,.09,.028,.044,.059),(.166 if boot else .135,.09,.028,.040,.054)]
    if not detail:
        upper=[upper[i] for i in [0,2,4,5,7]]
    mesh.profile(leg(upper),SHOE,foot,n,toe)
    if detail:
        for j in range(4):
            z=-.087+j*.020
            y=.081+j*.008
            mesh.stroke([(s*.09-.031,y-.005,z+.006),(s*.09-.010,y+.001,z),
                         (s*.09+.011,y+.001,z+.008),(s*.09+.031,y-.005,z+.002)],
                        [.0017,.0023,.0023,.0017],TRIM,foot,.97,5)
        for side in [-1,1]:
            mesh.stroke([(s*.09+side*.057,.058,-.068),(s*.09+side*.062,.059,-.025),
                         (s*.09+side*.056,.071,.037),(s*.09+side*.045,.091,.063)],
                        [.0012,.0038,.0048,.002],UNDER,foot,.85,6)


def torso(mesh,style,detail):
    bones=lambda p:body_skin(p[1])
    n=32 if detail else (16 if mesh.name.startswith("Mid") else 12)
    row=[(.870,.142,.113),(.897,.155,.122),(.935,.155,.122),(.981,.141,.111),
         (1.028,.132,.107),(1.095,.138,.105),(1.162,.154,.122),(1.220,.170,.130),
         (1.272,.178,.128),(1.323,.185,.115),(1.357,.193,.094),
         (1.378,.174,.083),(1.394,.135,.077),(1.410,.095,.061),(1.425,.068,.054)]
    start=[.863,1.005,.897,.933][style]
    def expand(y, layer=0):
        gain=[.012,.0,.017,.020][style]+layer
        rx=np.interp(y,[r[0] for r in row],[r[1] for r in row])+gain
        rz=np.interp(y,[r[0] for r in row],[r[2] for r in row])+gain
        hip_drape=1-smooth(.960,1.096,y)
        if style!=1:
            rx+=max(0,.201+layer-rx)*hip_drape
            rz+=max(0,.153+layer-rz)*hip_drape
        return rx,rz
    def shell(y,a,layer=0):
        rx,rz=expand(y,layer)
        wrinkle=(.0045*sin(7*a+.8*sin(y*13)+style)+.0028*sin(13*a-y*10))*(
                  .20+.85*(1-smooth(.94,1.29,y)))
        # Diagonal tension at the armpit and softer drape near the side waist.
        wrinkle+=.0045*sin(34*y+3*abs(sin(a)))*abs(sin(a))**3*(1-smooth(.07,.22,abs(y-1.165)))
        return np.array([(rx+wrinkle)*sin(a),y,.006-.009*smooth(1.06,1.32,y)-(rz+wrinkle)*cos(a)])
    heights=sorted(set([start,start+.009,start+.027]+[r[0] for r in row if r[0]>start+.03]))
    # Keep waist, chest, shoulder and collar silhouettes. The extra rows
    # shaping seam rolls fall below a pixel at these distances.
    if not detail:
        levels = ([1.028,1.095,1.220,1.272,1.323,1.357,1.378,1.394,1.410] if n==16
                  else [1.028,1.095,1.220,1.323,1.357,1.394])
        heights=[start]+[y for y in levels if y>start+.035]+[1.425]
    def frontgap(y):
        if style==0:
            return .245+.245*smooth(1.06,1.398,y)
        if style==3:
            return .12+.31*smooth(1.19,1.42,y)
        return 0
    if style in [0,3]:
        mesh.patch([[shell(y,a,-.011) for a in np.linspace(-.75,.75,12 if detail else 6)]
                    for y in heights],UNDER,bones)
    mesh.patch([[shell(y,a) for a in np.linspace(frontgap(y),TAU-frontgap(y),n,endpoint=style in [0,3])]
                for y in heights],TOP,bones,wrap=style not in [0,3])
    # The folded collar has thickness and catches the light on either side of the neck.
    if style in [0,3] and detail:
        for s in [-1,1]:
            rows=[[(1.419,.43),(1.405,1.14)],[(1.379,.37),(1.378,.98)],
                  [(1.327,.44),(1.340,.73)],[(1.300,.51),(1.302,.535)]]
            mesh.patch([[shell(y,s*a,.007+(.006 if j==1 else 0)) for j,(y,a) in enumerate(r)]
                        for r in rows],TOP,bones,.90,reverse=s>0)
            edge=[shell(y,s*(frontgap(y)+.015),.0014) for y in heights]
            mesh.stroke(edge,[.0021]*len(edge),THREAD,bones,.85,5)
            if style==0:
                for y in [1.01,1.105,1.20,1.295]:
                    dot=shell(y,s*(frontgap(y)+.076),.0025)
                    if s<0: mesh.oval(dot,(.0042,.0042,.0023),TRIM,bones,.8,7)
    if style in [1,2]:
        yy=[1.393,1.405,1.422] if style==1 else [1.396,1.410,1.451]
        mesh.profile([(y,0,-.005,.073+(yy[-1]-y)*.8,.062+(yy[-1]-y)*.5) for y in yy],
                     TRIM,bones,24 if detail else 12)
        hem_y=start
        for j,(dy,h,slot) in enumerate([(0,.027,TRIM),(.009,.005,TOP)]):
            mesh.patch([[shell(hem_y+v,a,.0025+j*.0006) for a in np.linspace(0,TAU,n,endpoint=False)]
                        for v in [dy,dy+h]],slot,bones,wrap=True)
    if style==2 and detail:
        for side in [-1,1]:
            a=side*.035
            edge=[shell(y,a,.0028) for y in heights]
            mesh.stroke(edge,[.0023]*len(edge),METAL,bones,.86,6)
            mesh.stroke([shell(y,side*a,.004) for y,a in [(.995,.87),(1.015,.80),(1.076,.64)]],
                        [.004,.006,.004],TRIM,bones,.96,6)
    if style==0 and detail:
        for s in [-1,1]:
            mesh.patch([[shell(y,s*a,.0045) for a in [.55,.79,1.03]] for y in [1.162,1.22,1.245]],TOP,
                       bones,.87,reverse=s<0)
            mesh.stroke([shell(y,s*a,.006) for a,y in [(.53,1.246),(.78,1.238),(1.04,1.244)]],
                        [.002,.004,.002],THREAD,bones,.92,6)
    # Waistband, fly and belt loops remain visible above the tucked Breton top.
    band=[(.807,0,.011,.106,.086),(.85,0,.012,.154,.112),
                  (.906,0,.010,.173,.124),(.956,0,.006,.164,.114),
                  (1.016,0,0,.149,.111),(1.028,0,0,.145,.105)]
    def inseam(point,a,i):
        x,y,z = point
        return x,y+.031*sin(a)**2 if i==0 else y,z
    mesh.profile(band if style==1 else band[:4],PANTS,skin(PELVIS),n,inseam)
    if detail and style==1:
        mesh.profile([(.985,0,.001,.156,.114),(1.008,0,0,.151,.113),(1.022,0,0,.149,.109)],
                     THREAD,skin(PELVIS),n)
        mesh.oval((0,1.005,-.113),(.006,.006,.0025),METAL,skin(PELVIS),.86,8)


# Look indices shared with walker_batches.gd. Keep the existing route cuts
# and independent hair styles, including the port crew's Hair4.
PREFIX = ("Far", "Mid", "")
BODIES = ("club", "breton", "varsity", "crew", "courier", "market",
          "lea", "niko", "bay", "shore", "garage")
HAIRCUTS = ("crew", "courier", "market", "lea", "niko", "bay")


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
        torso(mesh, style, detail == 2)
        for side in (-1, 1):
            bottoms(mesh, side, style, detail == 2)
            sleeves_and_hands(mesh, side, style, detail == 2)
    elif style < 6:
        marea_street.body(mesh, role, detail)
    else:
        marea_leads.body(mesh, role, detail)
    return mesh


def models():
    import marea_portraits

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


def bake_folds(mesh, hair=None):
    """Short-range ambient occlusion, packed with the existing vertex dye.

    Voxelise the rest surface with a 5 mm grid. Only sample a few centimetres
    along each ray so an elbow never bakes a long shadow into a moving shirt.
    """
    step = .005
    vertices = np.asarray(mesh.pos)
    indices = np.asarray(mesh.index)
    if hair is not None:
        # Named characters have a fixed cut. Include its shadow on the
        # temples, forehead and ears, without baking it onto swappable heads.
        indices = np.concatenate((indices, len(vertices) + np.asarray(hair.index)))
        vertices = np.vstack((vertices, hair.pos))
    points = (vertices - vertices.min(axis=0)) / step + 14
    volume = np.zeros(tuple(np.ceil(points.max(axis=0)).astype(int)+15), dtype=bool)
    triangles = points[indices.reshape(-1, 3)]
    points = points[:len(mesh.pos)]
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
    slots = (uv[:,0]*32).astype(int)
    uv[:,1] *= np.where(((slots>=3)&(slots<=6))|(slots==28), 1, np.clip(1-occlusion*.105,.38,1))
    mesh.uv = uv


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
    assets = {mesh.name: mesh for mesh in meshes}
    for i,mesh in enumerate(meshes):
        if "Far" not in mesh.name and ("Look" in mesh.name or "Hair" in mesh.name):
            cut = None
            if mesh.name.startswith("Look"):
                look = int(mesh.name[4:])
                if look >= 3:
                    cut = assets["Hair"+str(min(9,look+1))]
            bake_folds(mesh, cut)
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
    OUT.write_bytes(struct.pack("<4sII",b"glTF",2,28+len(text)+len(data))+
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
                        for j in range(7):
                            branch=(-1)**j
                            tip=point(62*branch-j*3,j*23-38)
                            pen.line([point(-j*4,j*23),tip],fill=236,width=3)
                            for leaf in range(3):
                                a=leaf*.84-1.6
                                dx,dy=scale*branch*cos(a),scale*sin(a)
                                pen.polygon([(tip[0]+k*dx-l*dy,tip[1]+k*dy+l*dx)
                                             for k,l in [(0,0),(14,10),(38,0),(16,-9)]],fill=221)
        # R = leaf print, G = cotton slubs, B = diagonal denim twill. Keep
        # the material channels opaque so the importer retains their RGB.
        rng = np.random.default_rng(42+tile)
        v,u = np.indices((unit,unit))
        def dye(grain):
            return Image.fromarray(np.uint8(np.clip(183 + grain, 0, 255)))
        noise = rng.normal(0, 13, (unit,unit))
        fibre = rng.normal(0, 8, (unit,1)) + rng.normal(0, 6, (1,unit))
        weave = np.cos((v+u)*TAU/8) * np.sin((u-v)*TAU/6.4)
        cotton = dye(noise + fibre + 20*weave)
        denim = dye(.7*noise + .55*fibre + 26*np.cos((u+2*v)*TAU/8))
        image.paste(Image.merge("RGB",(ink,cotton,denim)),(tile*unit,unit))
    image.save(OUT.with_name("club_prints.png"),optimize=True)


def portrait_detail():
    """Linear masks shared by all faces. Coordinates in mm from the eye line.

    R: pigment and cavity, G: flush, B: pores, A: height for skin normals.
    Pigment stays in the wardrobe, so each complexion keeps its own values.
    """
    size = 512
    y,x = np.indices((size,size),dtype=float)
    x = (x+.5)*200/size-100
    y = 80-(y+.5)*220/size
    a = abs(x)
    rng = np.random.default_rng(312)

    def field(n):
        tile = Image.fromarray(rng.standard_normal((n,n)).astype("f"))
        return np.asarray(tile.resize((size,size), Image.Resampling.BICUBIC))

    def mound(x0,y0,rx,ry):
        return np.exp(-((a-x0)/rx)**2-((y-y0)/ry)**2)

    # Orbit, inner canthus, eye bag and brow ridge.
    orbital = mound(35,4,22,12)
    bag = -13+.010*(a-35)**2+.105*(a-35)
    shade = .86-.41*orbital-.12*mound(19,-1,6,6)
    shade -= .14*mound(33,bag,16,1.9)
    shade -= .08*mound(51,-5+.28*(a-49),7,1.1)
    shade += .07*mound(45,bag+3,18,3) + .049*mound(36,16,22,4)
    # Cheek plane, temples, underside of the nostril, philtrum and chin.
    shade += .061*mound(48,-23,18,9)-.094*mound(71,12,16,38)
    shade -= .26*mound(7,-43,12,4)+.11*mound(16,-38,3,7)
    shade -= .092*mound(0,-51,3.8,6)+.11*mound(31,-63,4,5)
    shade += .046*mound(6,-51,3.6,7)-.14*mound(0,-74,15,4)
    shade -= .10*mound(48,-58-.48*(a-48),24,15)+.15*mound(13,50,68,22)
    # Soft return under the hairline and the fold that runs from the
    # side of the nose past the mouth. The corners follow the cheek lift.
    shade -= .24*mound(0,72+.10*a,53,10)
    fold = 17 + .64*(-y-38) - .009*(y+45)**2
    shade -= .10*mound(fold,-56,2.9,14) + .13*mound(31,-62,2.3,3.8)
    shade += .052*mound(fold+4,-50,3.8,13)
    shade += .037*mound(1,-89,20,10)
    shade += .012*field(20)+.012*field(82)+.014*field(280)
    roses = .81*mound(52,-31,24,16)+.69*mound(4,-33,17,14)
    roses += .39*orbital + .33*mound(0,-63,31,11)+.13*mound(16,25,48,32)
    roses += .052*field(26)+.032*field(64)
    # Irregular clusters rather than an evenly spaced grid.
    pores = .5+.083*field(512)+.047*field(196)
    for i in range(360):
        cx = rng.uniform(-68,68)
        cy = rng.normal(-17-.17*abs(cx), 7.3)
        r = rng.uniform(.26,.94)
        u,v = round((cx+100)*size/200),round((80-cy)*size/220)
        patch = np.s_[v-6:v+7,u-6:u+7]
        spot = np.exp(-((x[patch]-cx)/r)**2-((y[patch]-cy)/(.82*r))**2)
        shade[patch] -= spot*rng.uniform(.09,.36)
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
        shade -= .11*edge
        relief -= .076*edge
    shade -= .12*mound(37,lid,18,1.35) + .09*mound(24,-7,7,5)
    shade += .09*mound(40,lid-1.6,15,1.3) - .10*mound(36,9,21,6)
    shade -= .13*mound(19,-38,3,7) + .12*mound(32,-61,3,3)
    shade -= .065*mound(52,41,23,26)+.17*mound(62,-49,21,22)
    roses += .14*mound(23,-5,10,7)+.13*mound(46,8,14,12)
    for _ in range(80):
        cx,cy = rng.uniform(-57,57),rng.uniform(23,65)
        u,v = round((cx+100)*size/200),round((80-cy)*size/220)
        patch = np.s_[v-6:v+7,u-6:u+7]
        spot = np.exp(-((x[patch]-cx)**2+(y[patch]-cy)**2)/rng.uniform(.09,.68))
        shade[patch] -= spot*rng.uniform(.09,.27)
    pack = np.stack((shade,roses,pores,relief),axis=2)
    Image.fromarray(np.uint8(np.clip(pack*255,0,255))).save(OUT.with_name("portrait_detail.png"))


def strand_detail():
    """Linear strand colour, slope and gloss variation in a single lookup."""
    rng = np.random.default_rng(8149)
    v,u = np.indices((192,512),dtype=float)
    v /= 192
    u /= 512
    # Uneven groups of fibres with two independent comb directions.
    def fibres(width, sweep, phase):
        noise = rng.normal(0,1,width)
        x = (u+sweep*np.sin(TAU*(u*3+v)+phase)+.002*np.cos(TAU*(v*2+u*5)))*width
        left = np.floor(x).astype(int)
        f = x-left
        return noise[left%width]*(1-f)+noise[(left+1)%width]*f
    clumps = fibres(24,.012,.9)
    strands = .66*fibres(173,.006,.2)+.39*fibres(330,.004,1.5)
    light = .51+.089*clumps+.165*strands
    slope = .50+.30*np.gradient(.75*clumps+strands,axis=1)
    gloss = .50+.085*clumps+.19*fibres(98,.01,1.1)
    atlas = np.stack([light,slope,gloss],axis=2)
    Image.fromarray(np.uint8(np.clip(atlas*255,0,255))).save(OUT.with_name("strand_detail.png"))


if __name__=="__main__":
    export(list(models()))
    apparel_prints()
    portrait_detail()
    strand_detail()
