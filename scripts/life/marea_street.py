"""Marea's port crew, bike messenger and market regular, in boardwalk rig space."""
from math import cos, exp, pi, sin, tau

import numpy as np

import make_walker_models as m
from marea_leads import _armholes, _set_in_sleeve, _turned_panel


BLACK, CREAM, GOLD, LEATHER = 21, 22, 23, 24
ACCENT, STEEL = 30, 31


def _torso_skin(p):
    return m.body_skin(p[1])


def _blouse_skin(p):
    # Allow each hem panel to lift with its own thigh. Ease the weight out
    # before the central placket to keep the buttons in a continuous line.
    x, y, _ = p
    if y >= .93:
        return m.body_skin(y)
    weight = m.smooth(.002, .067, abs(x)) * (1-m.smooth(.839, .930, y))
    return m.skin(m.PELVIS, 7 if x < 0 else 10, .96*weight)


def _power(value, power):
    return np.copysign(abs(value) ** power, value)


def _cut(rows, detail, medium, far):
    if detail == 2:
        return rows
    return [rows[i] for i in (medium if detail else far)]


def _stud(mesh, center, radius, slot, bones):
    x, y, z = center
    mesh.profile([(y + r * radius, x, z, w * radius, w * radius)
                  for r, w in [(-1, .14), (-.48, .9), (.48, .9), (1, .14)]],
                 slot, bones, 6)


def _seam(mesh, path, width, slot, bones, shade=1, facets=5):
    mesh.stroke(path, [width] * len(path), slot, bones, shade, facets)


# Centre depth, width and depth at each height. The vest flares over a belt,
# the shell gathers on elastic, and the loose linen blouse hangs past the hips.
_SHAPES = {
    'crew': [
        (.902, .011, .227, .171), (.916, .010, .229, .173), (.957, .010, .224, .169),
        (1.030, .006, .205, .161), (1.070, .005, .200, .157), (1.115, .002, .200, .159),
        (1.165, -.005, .204, .164), (1.209, -.012, .207, .173), (1.248, -.014, .210, .174),
        (1.289, -.010, .210, .158), (1.338, -.004, .206, .129), (1.375, .001, .191, .105),
        (1.394, .002, .159, .090), (1.415, .002, .110, .071), (1.431, .001, .057, .050)],
    'courier': [
        (.948, .006, .178, .127), (.974, .006, .180, .128), (.989, .004, .191, .135),
        (1.008, .004, .195, .143), (1.025, .003, .188, .135), (1.057, -.002, .182, .136),
        (1.084, .002, .174, .129), (1.135, .001, .173, .132), (1.191, -.003, .182, .137),
        (1.254, -.004, .196, .146), (1.319, -.002, .207, .140), (1.365, .002, .213, .113),
        (1.388, .003, .184, .097), (1.407, .003, .132, .083), (1.429, .001, .056, .054)],
    'market': [
        (.812, .011, .229, .165), (.832, .011, .228, .165), (.867, .012, .225, .163),
        (.933, .006, .216, .159), (1.002, -.001, .204, .156), (1.048, -.004, .196, .150),
        (1.110, -.007, .191, .147), (1.156, -.011, .190, .152), (1.207, -.015, .194, .158),
        (1.252, -.013, .193, .151), (1.315, -.006, .191, .123), (1.369, .002, .187, .101),
        (1.393, .004, .149, .087), (1.410, .003, .110, .071), (1.423, .000, .048, .045)]
}


def _neckline(mesh, opening, detail, blend=False):
    # Match the positions, weights and normals of the neck ring. Full
    # resolution has six segments across its front, with an intermediate
    # vertex per segment for the collarbone. Keep the join under the lapel.
    neck = [(p,n) for p,n,uv in zip(mesh.pos,mesh.normal,mesh.uv)
            if p[1]==1.412 and int(uv[0]*32)==m.SKIN]
    span = detail+1
    if not neck:
        # Standalone garment build.
        neck = [(np.array([.059*sin(a),1.412,-.053*cos(a)]),np.array([sin(a),0,-cos(a)]))
                for a in np.linspace(0,tau,(8,12,18)[detail],endpoint=False)]
    columns = []
    for base,a in zip(opening,np.linspace(-span,span,len(opening))):
        j = int(np.floor(a))
        p,n = neck[j]
        q,z = neck[j+1]
        t = a-j
        columns.append((base,p+(q-p)*t,m.norm(n+(z-n)*t)))
    def inset(start, end, t):
        p = end + (start-end)*(1.-t)**1.21
        p[1] = start[1]+(end[1]-start[1])*t
        return p
    def bones(p):
        return m.skin(m.CHEST,m.HEAD,m.smooth(1.405,1.503,p[1]))
    start = len(mesh.pos)
    rows = [[inset(a,b,t) for a,b,n in columns] for t in (0,.55,1)]
    mesh.patch(rows,m.SKIN,bones,1 if not blend else .94)
    for i,(_,_,normal) in enumerate(columns):
        if blend:
            base = start-len(columns)+i
            mesh.normal[base] = mesh.normal[start+i] = m.norm(mesh.normal[base]+mesh.normal[start+i])
        mesh.normal[i-len(columns)] = normal
        j = i-2*len(columns)
        mesh.normal[j] = m.norm(mesh.normal[j]+.67*normal)
    # Continue the clavicle behind the folded collar. Without this short
    # return an oblique view can see daylight between the flap and neck.
    for sign in (-1,1):
        side = 0 if sign<0 else len(columns)-1
        seam = [row[side] for row in rows]
        tucked = [(p[0]+sign*.052,p[1]-.014,p[2]+.025) for p in seam]
        first = len(mesh.pos)
        mesh.patch([[p,q] for p,q in zip(seam,tucked)],m.SKIN,bones,.78,reverse=sign<0)
        for i in range(len(rows)):
            edge = mesh.normal[start+i*len(columns)+side]
            mesh.normal[first+i*2] = edge
            mesh.normal[first+i*2+1] = m.norm(edge+.35*mesh.normal[first+i*2+1])


def _jacket(mesh, role, detail):
    crew, courier = role == 'crew', role == 'courier'
    bones = _blouse_skin if role == 'market' else _torso_skin
    profile = np.array(_SHAPES[role])
    start = profile[0, 0]
    n = [12 if courier else 14, 22, 32][detail]
    levels = _cut(profile[:, 0], detail, [0, 1, 3, 5, 6, 8, 9, 10, 11, 12, 13, 14],
                  [0, 3, 6, 8, 11, 13, 14])

    def point(y, a, lift=0):
        z, rx, rz = [np.interp(y, profile[:, 0], col) for col in profile.T[1:]]
        side, front = sin(a), cos(a)
        lower = 1 - m.smooth(start, 1.31, y)
        fold = (.0052 * sin(9*a + 4*y) + .0042 * cos(13*a - 7*y + .8)) * (.19 + lower)
        fold += .0055 * sin(46*y - 5*abs(front)) * abs(side)**3 * exp(-((y-1.11)/.17)**2)
        # A lifted side vent on the linen hem and the shorter back of the windbreaker.
        height = y + lower**2 * (.009*sin(5*a + .5) + .006*sin(2*a))
        shoulder = exp(-((y-1.355)/.050)**2)
        height -= (.019 if crew else .013)*shoulder*abs(side)**3
        rx -= (.011 if courier else .018)*shoulder
        # A close-cut shell for the courier, upright coveralls and the
        # generous back and asymmetric drape of the linen blouse.
        if courier:
            rx -= .016*exp(-((y-1.109)/.094)**2)
            fold += .005*sin(46*y+3*side)*exp(-((y-1.184)/.145)**2)
        elif crew:
            rx -= .011*exp(-((y-1.08)/.100)**2)
            z += .009*exp(-((y-1.035)/.104)**2)
        else:
            z -= .011*m.smooth(1.09,1.34,y)
            fold += .006*lower*sin(7*a-6*y)
        if role == 'market':
            height += (.045 * side**12 + .009*front) * lower**3
        if not courier:
            fold -= .007 * max(front, 0)**30 * exp(-((y-1.25)/.07)**2)
            # Take in the upper chest below the collar roll. At this height
            # the cut changes from a vertical panel to the shoulder slope.
            fold -= .011*max(0,front)*m.smooth(.29,.80,abs(side))*exp(-((y-1.378)/.047)**2)
        return np.array([(rx + fold + lift)*side, height, z - (rz + fold + lift)*front])

    def gap(y):
        # Sweep the front edges behind the collar leaf before they reach
        # the moving neck. The visible bib and blouse still meet at the V.
        behind = .87*m.smooth(1.374,1.414,y)
        if crew:
            return .135 + .26 * (1-m.smooth(.90, 1.113, y)) + .43*m.smooth(1.195, 1.414, y) + behind
        return 0 if courier else .53*m.smooth(1.261, 1.422, y)+behind

    def panel(ys, a, b, slot, cols, lift, shade=1):
        mesh.patch([[point(y, t, lift) for t in np.linspace(a, b, cols)] for y in ys],
                   slot, bones, shade)

    if crew:
        # Only the panel visible between the two fronts of the vest.
        mesh.patch([[point(y, a, -.012-.041*m.smooth(1.36,1.41,y)*max(0,cos(a))**2)
                     for a in np.linspace(-min(.91,gap(y)+.18),min(.91,gap(y)+.18),[5,7,9][detail])]
                    for y in levels if y<1.416], m.UNDER, _torso_skin, .95)
        # A pale crew-neck tee tucked behind the coverall collar.
        arc = np.linspace(-1,1,13 if detail else 5)
        def tee(y, w, bend, lift=0):
            return [point(y+t*t*bend,t*w,-.004+lift) for t in arc]
        mesh.patch([tee(y,w,bend) for y,w,bend in [
                (1.31,.016,0), (1.346,.27,.005), (1.377,.42,.006), (1.392,.63,.021)]],
                   m.TAPE, _torso_skin, .84)
        if detail:
            mesh.patch([tee(1.38,.54,.021,.001),tee(1.391,.63,.021,.003),
                        tee(1.394,.63,.021,-.005)], m.TAPE, _torso_skin, .68)
        _neckline(mesh,tee(1.387,.63,.021,-.005),detail)
    elif not courier:
        chest = [[point(y,t*(gap(y)+.10),-.006) for t in np.linspace(-1,1,7)]
                 for y in levels if 1.206 <= y < 1.38]
        if len(chest)>1:
            mesh.patch(chest,m.SKIN,_torso_skin,.94)
        _neckline(mesh,chest[-1],detail,blend=len(chest)>1)
    panel_points = [[point(y,a) for a in np.linspace(gap(y),tau-gap(y),n,endpoint=not courier)]
                    for y in levels]
    holes = _armholes(mesh,panel_points,levels,m.TOP,bones,1,detail,courier)
    # Turned-in edge of the hem and close the neck ring into the neck.
    for y, sign in [(start, -1), (levels[-1], 1)]:
        if not detail and courier:
            continue
        angles = np.linspace(gap(y), tau-gap(y), n, endpoint=not courier)
        mesh.patch([[point(y, a, delta) for a in angles] for delta in [0, -.020]],
                   m.UNDER if crew else m.TOP, bones, .66,
                   wrap=courier, reverse=sign < 0)
    if crew:
        _vest(mesh, point, gap, levels, detail)
    if courier:
        _windbreaker(mesh, point, levels, detail)
        return holes

    if not detail:
        return holes
    shirt = m.UNDER if crew else ACCENT
    for s in (-1, 1):
        # The collar stand runs behind the neck. Each leaf seats on the
        # shoulder with the inner edge returning under the neck band.
        leaf = np.array([
            [[62,1337,-151],[78,1323,-151],[99,1311,-144]],
            [[63,1360,-127],[95,1358,-125],[138,1353,-99]],
            [[60,1388,-96],[97,1387,-99],[145,1379,-69]],
            [[56,1412,-68],[90,1411,-63],[122,1405,-20]],
            [[67,1433,-29],[79,1436,-8],[90,1426,24]],
        ],dtype=float)
        if not crew:
            leaf[:,:,0] *= .96
            leaf[:,:,2] -= 3
            leaf[0,:,1] -= 9
            leaf[1,:,1] -= 5
        _turned_panel(mesh,leaf*(s*.001,.001,.001),s,detail,True,shirt)
        # Back the opening between the stand, the neck and the leaf. The
        # viewer can see its lining even at a grazing angle by the shoulder.
        inner = leaf[:,0]*(s*.001,.001,.001)
        turn = [[p,(s*.042,p[1]-.010,p[2]*.49),(s*.047,p[1]-.008,.005)]
                for p in inner[1:]]
        mesh.patch(turn,shirt,_torso_skin,.49,reverse=s>0)
        if crew:
            mesh.patch([[point(y, s*gap(y), v) for v in [-.016, .001]] for y in levels],
                       m.TOP, _torso_skin, .72, reverse=s < 0)
            _seam(mesh, [point(y, s*gap(y), .002) for y in levels if y < 1.36], .0038, m.TOP,
                  _torso_skin, .60)
    mesh.profile([(1.384,0,0,.099,.076),(1.426,0,0,.082,.070),(1.432,0,0,.073,.064),
                  (1.405,0,0,.057,.051)],shirt,_torso_skin,16 if detail==2 else 9,
                 opening=lambda y:.85)
    center = [y for y in levels if y <= 1.27]
    panel(center, -.057, .057, shirt, 4, -.008 if crew else .004, .90)
    for y in np.arange(.953 if crew else .887, 1.29, .094):
        _stud(mesh, point(y, .002, -.004 if crew else .008), .0068, m.METAL if crew else CREAM,
              bones)
    if detail == 2:
        _seam(mesh, [point(y, .059, -.007 if crew else .005) for y in center],
              .0015, shirt, bones, .67)
        if not crew:
            _seam(mesh, [point(start + .023, a, .003) for a in np.linspace(0, tau, n)],
                  .0012, ACCENT, bones)
            chain = [point(1.311 + .088*abs(t)**1.7, .53*t, .001)
                     for t in np.linspace(-1, 1, 15)]
            _seam(mesh, chain, .0019, GOLD, _torso_skin)
            _stud(mesh, chain[7], .0055, GOLD, _torso_skin)
    return holes


def _vest(mesh, point, gap, levels, detail):
    for y in [1.052, 1.127]:
        # The reflective strip follows the same folds as the shell.
        ys = [y]+[h for h in levels if y+.008<h<y+.036]+[y+.044]
        mesh.patch([[point(h, a, .007 if detail==2 else .011)
                     for a in np.linspace(gap(h), tau-gap(h), [14, 22, 32][detail])]
                    for h in ys], m.TAPE, _torso_skin)
    for s in [-1, 1]:
        for back in [False, True]:
            end = 1.375 if back else 1.336
            ys = [1.152]+[y for y in levels if 1.160 <= y < end]+[end]
            mesh.patch([[point(y, s*(pi-a if back else a), .006 if detail else .012)
                         for a in [.50, .64, .79]] for y in ys],
                       m.TAPE, _torso_skin, reverse=(s < 0) != back)
        if not detail:
            continue
        # Gusseted patch pockets with a flap overlapping the top seam.
        for a, b, lift, shade in [(.927, 1.017, .011, .84), (.998, 1.044, .017, 1)]:
            mesh.patch([[point(y, s*t, h) for t in np.linspace(.47, 1.13, 7)]
                        for y, h in [(a, .001), (a+.005, lift), (b, lift-.003), (b+.003, 0)]],
                       m.TOP, _torso_skin, shade, reverse=s < 0)
        _stud(mesh, point(1.011, s*.78, .019), .0053, m.METAL, _torso_skin)
    if detail:
        _work_gloves(mesh, detail)
        # Hand radio with a raised speaker, a talk key and a short whip aerial.
        mesh.patch([[point(h,a,d) for a,d in ((.42,0),(.46,.018),(.60,.028),(.76,.022),(.78,0))]
                    for h in (1.222,1.261,1.296)], BLACK, _torso_skin,.74)
        mesh.profile([(1.209, .108, -.163, .023, .013), (1.216, .108, -.165, .032, .019),
                      (1.302, .108, -.154, .032, .022), (1.310, .108, -.154, .024, .015)],
                     BLACK, _torso_skin, 10)
        _seam(mesh, [(.119, 1.297, -.155), (.129, 1.372, -.138)], .005, BLACK, _torso_skin)
        _stud(mesh, (.099, 1.292, -.174), .005, m.TOP, _torso_skin)
        if detail == 2:
            for y in [1.238, 1.246, 1.254, 1.262]:
                _seam(mesh, [(.091, y, -.18), (.108, y, -.182), (.125, y, -.18)],
                      .0016, STEEL, _torso_skin, .65)
            for j in range(2):
                _seam(mesh, [point(y,-.576-j*.108-.29*(y-1.195),.011)
                             for y in (1.196,1.248,1.285,1.306-.008*j)],
                      .005, [m.SHOE, BLACK][j], _torso_skin)
            # A webbing loop catches both pens on the reflective strap.
            mesh.patch([[point(y,-a,d) for a,d in
                         ((.51,.005),(.55,.020),(.64,.021),(.73,.020),(.77,.005))]
                        for y in (1.222,1.244)],m.UNDER,_torso_skin,.86,reverse=True)


def _work_gloves(mesh, detail):
    """A pair of ochre work gloves hooked to the right hip.

    The fingertips follow the thigh as it swings towards the chest.
    """
    def weight(p):
        return m.skin(m.PELVIS,10,.72*(1-m.smooth(.765,.921,p[1])))
    def at(x,y,h):
        return np.array([.177+.81*x+.58*h+.11*(.91-y),y,-.126+.58*x-.81*h])
    n = 8 if detail==2 else 5
    for turn in ([0,1] if detail==2 else [1]):
        def centre(y):
            return (.044 if turn else -.34)*(.914-y)
        def ring(y,r,d):
            return [at(centre(y)+r*sin(t),y,.023*turn+d*cos(t))
                    for t in np.linspace(0,tau,n,endpoint=False)]
        palm = [(.798,.042,.013),(.844,.046,.017),(.880,.033,.015),(.927,.038,.010)]
        if detail==1:
            palm = [(.724,.019,.004),(.761,.044,.009)]+palm
        mesh.patch([ring(*r) for r in palm],m.SHOE,weight,.93 if turn else .75,wrap=True)
        if detail==1:
            continue
        for i in range(4):
            x = (1.5-i)*.021
            extent = (.066,.078,.073,.059)[i]
            pts = [at(centre(.805-t*extent)+x*(1+.14*t),.805-t*extent,
                      .023*turn+.008*sin(t*pi)) for t in (0.,.32,.81,1.)]
            mesh.stroke(pts,[.012,.011,.010,.003],m.SHOE,weight,.86 if turn else .69,5)
        mesh.stroke([at(centre(y)-x,y,.023*turn+.012) for x,y in
                     [(.026,.858),(.042,.834),(.061,.807),(.064,.791)]],
                    [.017,.015,.013,.004],m.SHOE,weight,.91,6)
        mesh.patch([ring(.871,.037,.018),ring(.885,.036,.018)],LEATHER,weight,.86,wrap=True)
    if detail==2:
        _seam(mesh,[at(x,y,h) for x,y,h in [(-.008,.951,-.012),(-.012,.918,.042),
              (0.,.907,.046),(.012,.919,.037),(.008,.952,-.013)]],.004,STEEL,weight)


def _windbreaker(mesh, point, levels, detail):
    mesh.profile([(.913, 0, .006, .189, .133), (.948, 0, .006, .178, .127),
                  (.969, 0, .006, .165, .115)], m.UNDER, _torso_skin, [8, 20, 32][detail],
                 lambda p, a, i: (p[0],p[1]+.006*sin(4*a+.8),p[2]))
    n = [12, 20, 32][detail]
    mesh.patch([[point(y, a, .005) for a in np.linspace(0, tau, n, endpoint=False)]
                for y in [.948, .978]], m.TRIM, _torso_skin, wrap=True)
    # A folded down hood over the back of the shell with a contrasting deep lining.
    hood = [(1.192, 0, .125, .034, .032), (1.217, 0, .141, .084, .045),
            (1.269, 0, .144, .125, .066), (1.322, 0, .134, .149, .075),
            (1.361, 0, .125, .150, .063), (1.400, 0, .087, .134, .074),
            (1.439, 0, .059, .113, .068), (1.463, 0, .055, .100, .056),
            (1.455, 0, .050, .090, .044), (1.393, 0, .031, .060, .032)]
    mesh.profile(_cut(hood, detail, [0, 1, 2, 3, 5, 6, 7, 9], [0, 2, 3, 5, 7, 9]),
                 m.TOP, _torso_skin, [8, 12, 20][detail],
                 lambda p, a, i: (p[0]+.009*cos(2*a), p[1]+.005*sin(3*a+9*p[1]), p[2]))
    mesh.profile([(1.341, 0, 0, .133, .116), (1.397, 0, .005, .116, .121),
                  (1.447, 0, .006, .107, .114), (1.441, 0, .005, .101, .107),
                  (1.389, 0, .004, .082, .087)], m.TRIM, _torso_skin, [8, 14, 22][detail],
                 lambda p,a,i: (p[0],p[1]-.044*max(0,cos(a))**3+.004*sin(3*a),p[2]),
                 opening=lambda y: .07 + .22*m.smooth(1.35, 1.44, y))
    _seam(mesh, [point(y, 0, .005) for y in levels if y < 1.37] +
          [(0, 1.406, -.115)], .0048, BLACK, _torso_skin, facets=4)
    if detail:
        for s in [-1, 1]:
            _seam(mesh, [point(y, s*a, .006) for y, a in
                         [(.997, .76), (1.036, .74), (1.088, .64), (1.145, .54)]],
                  .005, m.TRIM, _torso_skin, .58)
            _stud(mesh, point(1.137, s*.56, .010), .006, STEEL, _torso_skin)
            _seam(mesh, [point(1.215 + .040*a, s*a, .005) for a in np.linspace(.02, 1.23, 9)],
                  .0018, m.TRIM, _torso_skin)
        _seam(mesh, [(.001, 1.345, -.133), (.012, 1.302, -.160)], .005, STEEL, _torso_skin)
        if detail==2:
            for s in (-1,1):
                cord = [(s*.053,1.399,-.098),(s*.058,1.368,-.115),
                        (s*.052,1.325,-.139),(s*.059,1.292+s*.011,-.153)]
                _seam(mesh,cord,.0029,m.UNDER,_torso_skin,.78,4)
                _seam(mesh,[cord[-1],np.asarray(cord[-1])+[s*.003,-.017,-.004]],.0033,
                      STEEL,_torso_skin,.88,5)


def _arm(mesh, role, s, detail, hole=None):
    crew, courier = role == 'crew', role == 'courier'
    bones = lambda p: m.arm_skin(s, p[1])
    n = [6, 10, 15][detail]
    add = .011 if crew else .004 if not courier else 0

    def rings(rows):
        result = []
        for y, x, z, rx, rz in rows:
            # Slope the cap down from the shoulder. Keep the elbow joint and
            # wrist centres on the shared rig so all three cuts use one gait.
            inset = m.smooth(1.04,1.27,y) * (.009 if courier else .026)
            drop = m.smooth(1.22,1.40,y) * (.006 if courier else .019)
            scale = 1.0 - (.05 if courier else .14)*m.smooth(1.08,1.25,y)
            result.append((y-drop, s*(x+add-inset), z, (rx+add*.55)*scale, (rz+add*.65)*scale))
        return result

    def gather(p, a, i):
        x, y, z = p
        w = .0035*sin(a*5 + 13*y) + .006*sin(66*y + 2*s*a)*exp(-((y-1.10)/.12)**2)
        return x + w*sin(a), y + .009*cos(a*2 + 23*y), z - w*cos(a)

    shoulder = [(1.123 if courier else 1.142, .254, .009, .062, .069), (1.150, .252, .006, .074, .076),
                (1.174, .248, .004, .076, .081), (1.211, .241, .000, .075, .081),
                (1.240, .238, .001, .079, .082), (1.275, .226, .000, .082, .084),
                (1.316, .210, .001, .085, .083), (1.356, .197, .002, .079, .078),
                (1.380, .179, .001, .069, .067), (1.391, .173, .001, .048, .052),
                (1.387, .151, .000, .004, .005)]
    sleeve = _cut(shoulder, detail, [0, 1, 3, 5, 6, 7, 8, 10], [0, 5, 7, 9])
    if courier:
        lower = [(.900, .284, -.021, .045, .041), (.916, .283, -.020, .054, .052),
                 (.932, .281, -.015, .062, .061), (.957, .279, -.014, .059, .054),
                 (.980, .276, -.007, .063, .059), (1.024, .270, .001, .066, .061),
                 (1.058, .266, .009, .074, .064), (1.080, .263, .013, .073, .072),
                 (1.106, .257, .010, .064, .066)]
        sleeve = _cut(lower, detail, [0, 2, 4, 6, 7], [0, 5]) + sleeve
        cuff = [(.871, .286, -.024, .038, .034), (.876, .286, -.024, .043, .039),
                (.916, .283, -.020, .046, .044), (.923, .282, -.019, .042, .040)]
    else:
        forearm = [(.866, .285, -.025, .026, .029), (.894, .286, -.024, .028, .030),
                   (.928, .282, -.019, .030, .032), (.967, .277, -.010, .035, .034),
                   (1.010, .272, -.003, .042, .041), (1.065, .264, .010, .050, .049),
                   (1.105, .256, .012, .048, .047), (1.143, .251, .008, .053, .056),
                   (1.192, .244, .001, .055, .061)]
        mesh.profile(rings(_cut(forearm, detail, [0, 1, 3, 5, 6, 7, 8], [0, 3, 5, 8])),
                     m.SKIN, bones, n)
        cuff = [(1.120, .255, .008, .049, .050), (1.120, .255, .008, .078, .079),
                (1.131, .253, .007, .084, .083), (1.168, .248, .004, .084, .089),
                (1.181, .247, .003, .082, .088), (1.186, .246, .003, .073, .078)]
    color = m.UNDER if crew else m.TOP
    if not courier:
        def rolled(row):
            y,x,z,w,d = rings([row])[0]
            return [(x+s*w*sin(a),y+.009*sin(a)-.005*cos(a),z-d*cos(a))
                    for a in np.linspace(-pi/2,1.5*pi,len(hole) if hole is not None else n,endpoint=False)]
        cuff[0] = (1.132,.255,.008,.031,.034)
        cuff[-1] = (1.176,.246,.003,.070,.075)
        rim = [rolled(row) for row in (cuff if detail else cuff[:2]+cuff[-2:])]
        mesh.patch(rim,ACCENT,bones,wrap=True,reverse=s<0)
    if hole is not None:
        fabric = []
        for i,(y,x,z,w,d) in enumerate(rings(sleeve)):
            if y>1.150:
                break
            line = []
            for a in np.linspace(-pi/2,1.5*pi,len(hole),endpoint=False):
                p = (x+s*w*sin(a),y,z-d*cos(a))
                line.append(gather(p,a*s,i))
            fabric.append(line)
        if not courier:
            fabric = [rim[-1]]
        _set_in_sleeve(mesh,s,fabric,hole,color,bones,detail,.92 if not crew else 1.12)
    else:
        mesh.profile(rings(sleeve),color,bones,n,gather)
    if courier:
        mesh.profile(rings(cuff),m.TRIM,bones,n)
    if detail == 2 and not courier:
        # Match the fold's angular segments and skin weights. A separate
        # circular stroke would disappear in and out of the tilted cuff.
        a,b = np.asarray(rim[-3:-1])
        axis = np.asarray(rings(cuff)[-2][1:3])
        stitch = []
        for t in (.53,.73):
            edge = a+t*(b-a)
            edge[:,[0,2]] += .012*(edge[:,[0,2]]-axis)
            stitch.append(edge)
        mesh.patch(stitch,ACCENT,bones,.62,wrap=True,reverse=s<0)
    elif detail == 2:
        y, x, z, rx, rz = rings(cuff)[-2]
        mesh.profile([(y+dy,x,z,rx+.001,rz+.001) for dy in (-.006,-.003)],
                     m.TRIM,bones,n,shade=.62)
    hand = m.skin(4 if s < 0 else 6)
    carrying = role == 'market' and s < 0
    palm = [(.804, .281, -.024, .016, .034), (.828, .286, -.027, .022, .040),
            (.851, .287, -.027, .025, .040), (.876, .286, -.025, .026, .033),
            (.893, .286, -.024, .026, .029)]
    if detail < 2:
        palm = [(.773, .266, -.021, .005, .020), (.785, .275, -.022, .014, .033)] + palm
    mesh.profile(rings(_cut(palm, detail, [0, 1, 2, 4, 6], [0, 2, 4, 6])), m.SKIN, hand, n)
    if detail:
        mesh.stroke([(s*(x+add), y, z) for x, y, z in
                     [(.280,.858,-.045), (.276,.841,-.062), (.265,.824,-.070), (.258,.811,-.063)]],
                    [.015, .013, .010, .004], m.SKIN, hand, .96, 7)
    if detail == 2:
        for i in range(4):
            z = -.053 + i*.018
            tip = (.771, .765, .771, .783)[i]
            path = [(.285,.831,z), (.284,.811,z)]
            if carrying:
                path += [(.276,.799,z), (.259,.798,z), (.249,.809,z), (.250,.820,z)]
            else:
                path += [(.281,.794,z+.002), (.273,tip+.007,z+.005),
                         (.267,tip,z+.009), (.264,tip+.001,z+.010)]
            mesh.stroke([(s*(x+add), y, zz) for x, y, zz in path],
                        [.010, .010, .009, .0085, .006, .002], m.SKIN, hand, .97, 7)
    if detail and s == 1 and not crew:
        # A digital sport watch, or three separate stacked bracelets.
        if courier:
            mesh.profile(rings([(.863,.286,-.025,.030,.037), (.889,.286,-.025,.031,.034)]),
                         BLACK, hand, 12)
            mesh.oval((.316,.876,-.026), (.009,.023,.021), STEEL, hand, .8, 8)
            mesh.oval((.322,.876,-.027), (.005,.019,.018), BLACK, hand, 1, 8)
        else:
            for j in range(3):
                y = .880 + .012*j
                mesh.profile(rings([(y+h,.286-.001*j,-.024+.001*j,w+.001*j,w+.002+.001*j)
                                    for h,w in [(0,.023),(.002,.030),(.006,.030),(.007,.023)]]),
                             GOLD, hand, 12 if detail==2 else 8)


def _leg(mesh, role, s, detail):
    crew, courier = role == 'crew', role == 'courier'
    def bones(p):
        x,y,z = p
        if y>.741:
            center = 1-m.smooth(.01,.08,abs(x))
            return m.skin(7 if s<0 else 10,m.PELVIS,m.smooth(.760,.942,y)+center*m.smooth(.741,.789,y))
        return m.leg_skin(s,y)
    n = [6 if courier else 8, 12, 16][detail]
    def leg(rows):
        return [(y, s*x, z, rx, rz) for y, x, z, rx, rz in rows]

    if not crew:
        shin = [(.070,.090,.018,.034,.044), (.108,.090,.018,.034,.039),
                (.147,.090,.013,.031,.036), (.199,.092,.012,.036,.043),
                (.263,.094,.014,.044,.055), (.316,.094,.020,.055,.067),
                (.369,.095,.017,.058,.068), (.422,.094,-.002,.048,.057),
                (.468,.094,-.015,.046,.054), (.499,.095,-.024,.053,.058),
                (.520,.095,-.023,.053,.058), (.551,.095,-.016,.057,.060),
                (.610,.095,-.009,.065,.076), (.682,.094,-.002,.074,.084)]
        if courier:
            # Begin the calf inside the ribbing. A coarse shank hidden inside
            # a separate coarse sock otherwise cuts through it during a step.
            exposed = [(.284,.094,.018,.048,.056)] + _cut(shin[5:], detail, [0,1,3,4,6,7,8], [1,4,8])
            mesh.profile(leg(exposed), m.SKIN, bones, n)
            sock = [(.101,.090,.019,.037,.045), (.141,.090,.014,.037,.042),
                    (.199,.092,.013,.039,.047), (.273,.094,.015,.049,.060),
                    (.297,.094,.019,.055,.065), (.297,.094,.019,.048,.059)]
            mesh.profile(leg(sock if detail else sock[:5:2]), m.UNDER, bones, n)
            if detail:
                mesh.profile(leg([(.268,.094,.015,.050,.061), (.282,.094,.017,.053,.064)]),
                             m.TAPE, bones, n)
        else:
            mesh.profile(leg(shin[:6] if detail else shin[:6:2]), m.SKIN, bones, n)

    # Canvas bunches above the work boot. The cropped jeans hang straight.
    if courier:
        pants = [(.608,.098,-.009,.094,.109), (.624,.098,-.008,.095,.110),
                 (.662,.097,-.006,.095,.107), (.724,.095,.000,.095,.108),
                 (.793,.092,.004,.098,.112), (.863,.088,.007,.101,.117),
                 (.916,.082,.007,.097,.113), (.961,.078,.003,.085,.100)]
        lower = _cut(pants, detail, [0, 1, 3, 5, 7], [0, 3, 5, 7])
    else:
        base = [(.204,.091,.013,.060,.068), (.230,.092,.013,.067,.074),
                (.254,.092,.017,.076,.083), (.274,.092,.022,.088,.098),
                (.302,.094,.024,.094,.104), (.335,.094,.017,.089,.092),
                (.372,.095,.012,.086,.093), (.414,.096,.003,.084,.093),
                (.450,.096,-.007,.086,.089), (.477,.097,-.018,.083,.086),
                (.510,.097,-.019,.084,.092), (.542,.098,-.017,.087,.094),
                (.617,.100,-.007,.091,.101), (.705,.102,.001,.099,.108),
                (.785,.103,.008,.105,.119), (.848,.102,.013,.110,.128),
                (.904,.094,.012,.109,.126), (.975,.087,.007,.097,.114)]
        if not crew:
            base[:6] = [(.197,.092,.014,.084,.090), (.213,.092,.014,.085,.091),
                        (.231,.092,.015,.086,.092), (.262,.092,.016,.085,.092),
                        (.307,.094,.018,.085,.094), (.345,.094,.017,.085,.092)]
        lower = _cut(base, detail, [0, 2, 4, 5, 7, 9, 11, 12, 13, 14, 15, 17], [0, 4, 9, 12, 15, 17])

    def folds(p, a, _):
        x, y, z = p
        tuck = m.smooth(.796,.928,y)
        x *= 1-.12*tuck
        z *= 1-.20*tuck
        clearance = (.016 if courier else .011) * (1-m.smooth(.69,.80,y))
        x += s * clearance * max(0,-s*sin(a))**3
        fold = .0038*sin(5*a*s + 9*y) + .0034*sin(7*a*s - 6*y)
        if not courier:
            fold += .0055*sin(58*y + 2*a*s)*exp(-((y-.493)/.083)**2)
            if crew:
                fold += .010*cos(79*y - 2*a*s)*exp(-((y-.300)/.079)**2)*m.smooth(.240,.284,y)
        return x + fold*sin(a), y + .009*cos(3*a*s+13*y), z - fold*cos(a)

    # Open each leg into a single half of the seat. Both front and back
    # inseams are pelvis-weighted, so no independent crotch cap is visible.
    angles = np.linspace(-pi/2,1.5*pi,n+1)
    garment = []
    for level in lower:
        y,x,z,rx,rz = level
        if y>=.78:
            break
        garment.append([folds((s*(x+rx*sin(a)),y,z-rz*cos(a)),s*a,0) for a in angles])
    w = .197 if crew else .178 if courier else .202
    for y,t,gain in ((.786,0,1),(.829,.51,1.02),(.877,1,1),(.949,1,.91)):
        if not detail and y==.829:
            continue
        ring = []
        for a in angles:
            leg_x = .5*w*(1+sin(a))
            leg_z = .008-w*.602*cos(a)
            h = (a+pi*.5)*.5
            hip_x = w*gain*sin(h)
            hip_z = .012-.664*w*gain*cos(h)
            ring.append((s*((1-t)*leg_x+t*hip_x),y,(1-t)*leg_z+t*hip_z))
        garment.append(ring)
    mesh.patch(garment,m.PANTS,bones,reverse=s<0)
    y, x, z, rx, rz = lower[0]
    if crew:
        rx, rz = .075, .082
    h = .028 if courier else .051
    cuff = [(y-.005,x,z,.047,.050), (y-.006,x,z,rx+.005,rz+.007),
            (y+.003,x,z,rx+.010,rz+.011), (y+h,x,z,rx+.011,rz+.010),
            (y+h+.006,x,z,rx,rz)]
    mesh.profile(leg(cuff if detail else [cuff[0], cuff[1], cuff[3]]),
                 ACCENT if crew else m.PANTS, bones, n, folds, .88)
    if detail and role != 'market':
        top, bottom = (.823, .652) if courier else (.782, .555)
        # Side cargo pocket and its floating flap follow the thigh, including the knee bend.
        def pocket(y, a, d):
            cx, cz, rx, rz = [np.interp(y, np.asarray(lower)[:,0], col)
                              for col in np.asarray(lower).T[1:]]
            return (s*(cx+(rx+d)*sin(a)), y, cz-(rz+d)*cos(a))
        for lo, hi, depth, shade in [(bottom, top-.022, .014, .78), (top-.047, top, .024, .98)]:
            mesh.patch([[pocket(y,.76,-.010)] + [pocket(y, a, d) for a in np.linspace(.80, 2.26, 7)]
                        + [pocket(y,2.30,-.010)] for y, d in
                        [(lo,-.006), (lo+.006,depth), (hi,depth), (hi+.005,-.006)]],
                       m.PANTS, bones, shade, reverse=s < 0)
            if detail == 2:
                _seam(mesh, [pocket(lo+.011, a, depth+.001) for a in np.linspace(.83, 2.22, 7)],
                      .0014, m.THREAD, bones, .87)
        for a in [1.01, 2.04]:
            _stud(mesh, pocket(top-.028, a, .025), .0045, m.METAL, bones)
    if detail == 2:
        mesh.patch([[np.asarray(line[n//2])+(s*.001,0,d) for d in (-.0016,.0016)]
                    for line in garment[1:]],m.THREAD,bones,.83,reverse=s<0)


def _shoe(mesh, role, s, detail):
    boot, sandal = role == 'crew', role == 'market'
    bone = m.skin(9 if s < 0 else 12)
    n = [6 if role == 'courier' else 7, 12, 18][detail]
    width = .067 if boot else .059 if sandal else .064
    depth = .153 if boot else .133 if sandal else .148
    sole_h = .031 if sandal else .044

    def centre(z):
        return s*(.090 + .040*(.020-z))

    def toe(p, a, i):
        x, y, z = p
        x = centre(z) + x*(1-.09*abs(cos(a)) + .11*cos(a))
        y += (.008 if sandal else .015)*max(0, -(z+.031)/depth)**4
        return x, y, z

    sole = [(.003,0,-.031,.003,.003), (.003,0,-.031,width-.006,depth-.006),
            (.012,0,-.031,width,depth), (sole_h-.006,0,-.031,width+.001,depth),
            (sole_h,0,-.031,width,depth-.002), (sole_h,0,-.031,width-.017,depth-.021)]
    mesh.profile(_cut(sole, detail, [0, 1, 2, 4, 5], [0, 1, 4]), m.SOLE, bone, n, toe)
    if detail:
        edge = m.SHOE if boot or sandal else m.UNDER
        mesh.profile([(sole_h*.55,0,-.031,width+.0015,depth+.001),
                      (sole_h*.92,0,-.031,width+.0015,depth+.001)], edge, bone, n, toe, .89)
    if sandal:
        foot = [(.030,0,-.017,.051,.110), (.042,0,-.020,.054,.116),
                (.057,0,-.018,.054,.116), (.066,0,-.013,.051,.103),
                (.082,0,.002,.045,.080), (.109,0,.013,.037,.054),
                (.142,0,.014,.032,.039)]
        mesh.profile(_cut(foot, detail, [0,1,3,4,5,6], [0,2,4,6]), m.SKIN, bone, n, toe)
        if detail == 2:
            for i, size in enumerate([.015, .011, .010, .009, .008]):
                mesh.oval((s*(.057+.019*i), .052, -.139+.005*i),
                          (size, size*.85, .022-.002*i), m.SKIN, bone, .95, 6)
        # Leather bands arch from one sole edge to the other.
        for z, h, w in [(-.096, .087, .019), (-.025, .125, .024)]:
            mesh.patch([[(centre(z)+.058*cos(a), .033+(h-.033)*sin(a)**.66+dz*.22*sin(a), z+dz)
                         for a in np.linspace(0, pi, n//2+2)] for dz in [-w,w]],
                       m.SHOE, bone, reverse=True)
            if detail:
                _stud(mesh, (centre(z)+s*.055, .033+.52*(h-.033), z), .008, GOLD, bone)
        _seam(mesh, [(s*.144,.054,-.032),(s*.135,.077,.034),(s*.120,.094,.069),
                     (s*.090,.099,.075),(s*.059,.094,.069),(s*.042,.077,.034),
                     (s*.036,.054,-.032)], .010, m.SHOE, bone, facets=5 if detail else 3)
        return

    # Taper the vamp towards the tongue without narrowing the toe box.
    upper = [(.043,0,-.031,width-.001,depth-.004), (.058,0,-.031,width,depth-.006),
             (.072,0,-.030,width-.002,depth-.009), (.081,0,-.020,width-.004,depth-.020),
             (.092,0,-.007,width-.007,depth-.036), (.109,0,.012,width-.011,depth-.057),
             (.127,0,.019,width-.015,depth-.073), (.146,0,.020,width-.017,depth-.085)]
    if boot:
        upper.extend([(.174,0,.020,.051,.063), (.205,0,.017,.052,.061), (.230,0,.015,.045,.055)])
    else:
        upper.extend([(.151,0,.021,.043,.053), (.126,0,.021,.031,.040)])
    mesh.profile(_cut(upper, detail, [0, 2, 3, 5, 6, 7, -1], [0, 2, 5, 7, -1]),
                 m.SHOE, bone, n, toe)
    if not detail:
        return
    if boot:
        mesh.profile([(.181,0,.019,.053,.065), (.193,0,.019,.055,.066),
                      (.213,0,.019,.054,.065)], LEATHER, bone, n, toe)
    else:
        mesh.profile([(.131,0,.019,.051,.076), (.144,0,.020,.048,.067)],
                     ACCENT, bone, n, toe)
    if detail == 2:
        for j in range(7 if boot else 4):
            y, _, z, rx, rz = upper[j+2]
            path = []
            for t in [-.42, 0, .42]:
                a = t*(-1 if j % 2 else 1)
                path.append(toe((rx*sin(a), y+.007+.006*t, z-rz*cos(a)-.003), a, 0))
            _seam(mesh, path, .0028, GOLD if boot else CREAM, bone)
        for k in (-1, 1):
            path = [(centre(z)+k*(width-d), h, z) for d,h,z in
                    [(.013,.061,-.113), (.002,.063,-.066), (.004,.070,-.020),
                     (.010,.084,.023), (.023,.097,.068)]]
            _seam(mesh, path, .004 if boot else .008, LEATHER if boot else ACCENT, bone, .84)
        if not boot:
            _seam(mesh, [(s*.144,.055,-.080), (s*.157,.062,-.058), (s*.150,.082,-.016),
                         (s*.137,.109,.024)], .005, m.UNDER, bone)
            _seam(mesh, [(s*.152,.027,.008), (s*.137,.030,.071), (s*.090,.030,.116)],
                  .007, m.BAG, bone)


def _satchel(mesh, detail):
    """Waxed messenger bag. Local X rises towards the right shoulder."""
    bones = m.skin(m.CHEST)

    def at(x, y, z):
        return np.array([-.034 + x*.974 - y*.226, 1.047 + x*.226 + y*.974, .195 + z])

    def shell(y, width, depth):
        return [at(width*_power(sin(a), .45), y, depth*_power(-cos(a), .44))
                for a in np.linspace(0, tau, [8, 12, 20][detail], endpoint=False)]

    rows = [(-.164,.030,.012), (-.163,.126,.055), (-.151,.150,.071),
            (-.106,.155,.076), (.096,.156,.078), (.154,.151,.072),
            (.167,.129,.054), (.168,.010,.008)]
    mesh.patch([shell(*r) for r in _cut(rows, detail, [0,1,2,4,5,6,7], [0,2,5,7])],
               m.BAG, bones, wrap=True)
    flap = [(-.041,.131,.079), (-.034,.150,.085), (.091,.157,.088),
            (.145,.151,.081), (.166,.138,.059), (.168,.119,-.017)]
    selected = flap if detail else [flap[i] for i in [0,2,5]]
    edges = [np.array([at(x*w, y, z-.016*x**6) for x in np.linspace(-1,1,[4,7,11][detail])])
             for y, w, z in selected]
    mesh.patch(edges, m.BAG, bones, reverse=True)
    _seam(mesh, list(edges[0]), .005, BLACK, bones, facets=5 if detail else 3)
    for s in [-1,1]:
        x = s*.095
        path = [at(x,y,z) for y,z in [(-.158,-.054), (-.167,.031), (-.149,.073),
                                       (-.079,.081), (-.031,.089), (.017,.092)]]
        if detail:
            mesh.ribbon(path, [.015]*6, BLACK, bones, lambda p: np.array([0.,-.45,1.]), .21, .94)
            _seam(mesh, [at(x-.019,-.044,.093), at(x+.019,-.044,.093)],
                  .008, STEEL, bones)
            _seam(mesh, [at(x,-.067,.095), at(x,-.034,.095)], .013, BLACK, bones)
        else:
            _seam(mesh, path[2::2], .012, BLACK, bones, facets=3)
    # The strap runs from one side seam around the torso and over the shoulder.
    strap = [at(-.144,-.071,.014), (-.178, .977,.098), (-.200,.996,.015),
             (-.175,1.020,-.093), (-.100,1.097,-.127), (-.034,1.183,-.146),
             (.033,1.257,-.157), (.088,1.329,-.142), (.110,1.379,-.100),
             (.114,1.411,-.058), (.114,1.420,.007), (.115,1.402,.076),
             (.117,1.361,.137), (.119,1.304,.159), at(.144,.110,.015)]
    if detail:
        mesh.ribbon(strap, [.025]*len(strap), BLACK, _torso_skin,
                    lambda p: np.array([p[0], max(0,p[1]-1.350)*2, p[2]]), .18, 1)
        if detail == 2:
            for col in [0, -1]:
                _seam(mesh, [edge[col] for edge in edges], .004, BLACK, bones)
            _seam(mesh, [(-.035,1.240,-.159), (.013,1.198,-.160)], .007, STEEL, _torso_skin)
            _seam(mesh, [(.001,1.263,-.162), (.044,1.226,-.162)], .005, STEEL, _torso_skin)
            _seam(mesh, [at(-.037,.091,.092), at(.037,.091,.092)], .011, LEATHER, bones)
            _seam(mesh, [at(-.019,.091,.103), at(.019,.091,.103)], .003, GOLD, bones)
    else:
        _seam(mesh, strap[::2], .022, BLACK, _torso_skin, facets=4)


def _basket(mesh, detail):
    # The handles meet inside the curled fingers. The base is offset outwards
    # to clear the calf on the supporting leg during a stride.
    bones = m.skin(4)
    n = [8, 16, 24][detail]
    def ring(y, rx, rz, ripple=0):
        return [(-.334+rx*_power(sin(a),.73),
                 y+ripple*sin(a*12)+.007*cos(a*2)*min(1,rx/.040),
                 -.022-rz*_power(cos(a),.78)) for a in np.linspace(0, tau, n, endpoint=False)]
    rows = [(.352,.0006,.0007), (.353,.050,.116), (.366,.059,.128), (.394,.062,.133),
            (.442,.067,.145), (.487,.072,.155), (.540,.077,.166), (.584,.082,.173),
            (.596,.081,.172), (.597,.074,.165), (.548,.071,.157), (.391,.054,.123),
            (.379,.002,.003)]
    mesh.patch([ring(*r) for r in _cut(rows, detail, [0,1,2,4,7,9,10,12], [0,2,7,9,12])],
               m.BAG, bones, lambda i,p: .55 if abs(p[0]+.334) < .035 and p[1]<.391 else 1, wrap=True)
    for height in ([.459,.497] if detail else [.470]):
        mesh.patch([ring(y, .070+(y-.443)*.12, .150+(y-.443)*.216) for y in [height,height+.020]],
                   m.TRIM, bones, wrap=True)
    for s in [-1,1]:
        x = -.334+s*.076
        path = [(x,.550,-.125), (x,.603,-.123), (x+.014,.699,-.097),
                (-.282+s*.020,.790,-.074), (-.267+s*.006,.821,-.050),
                (-.266+s*.006,.821,-.002), (-.282+s*.020,.790,.026),
                (x+.014,.699,.059), (x,.603,.078), (x,.550,.083)]
        if detail:
            _seam(mesh, path, .0095, m.BAG, bones, .85, 7)
            for z in [-.125,.080]:
                _stud(mesh, (x,.567,z), .008, GOLD, bones)
        else:
            _seam(mesh, [path[i] for i in [0,3,5,6,9]], .012, m.BAG, bones, facets=4)
    if detail == 2:
        for y in [.387, .404, .421, .438, .533, .550, .567]:
            mesh.patch([ring(h, .069+(h-.442)*.12, .149+(h-.442)*.216, .002)
                        for h in [y,y+.005]], m.TAPE, bones, .91, wrap=True)
        rim = ring(.593,.080,.171)
        _seam(mesh, rim+[rim[0]], .007, m.BAG, bones, .79)


def body(mesh, role, detail):
    """Add the outfit and integrated accessories. Heads and hair share a separate pass."""
    holes = _jacket(mesh, role, detail)
    for s in [-1,1]:
        _arm(mesh, role, s, detail, holes.get(s))
        _leg(mesh, role, s, detail)
        _shoe(mesh, role, s, detail)
    if role == 'courier':
        _satchel(mesh, detail)
    elif role == 'market':
        _basket(mesh, detail)
