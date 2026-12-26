"""Marea's morning barista. Cut in metres on the boardwalk rest pose.

The portrait and the kerchief use the portrait library's millimetres and
eye-line origin. The apron and its pockets share the two walking thighs.
"""
from math import cos, exp, pi, sin, tau

import numpy as np

import make_walker_models as m
import marea_leads as lead
import marea_portraits as portrait
import marea_street as street


WARDROBE = ("3e7775", "f1e7cf", "9d5734", "343c4b", "848987", "704232", "392f2c", "ca503f")
CREAM, GOLD, EDGE, SCARF = 22, 23, 24, 30


def _features(mesh):
    """Fuller jaw, raised cheek plane, pronounced bridge and a flatter brow.

    Apply one continuous warp to the fitted face, including its details.
    Preserve the eye and mouth landmarks used by the expression shader.
    """
    def warp(points):
        x, y, z = points.T
        w = np.abs(x)
        def patch(cx, cy, dx, dy):
            return np.exp(-((w-cx)/dx)**2-((y-cy)/dy)**2)
        jaw = patch(56, -74, 39, 29)
        chin = patch(0, -103, 36, 20)
        cheek = patch(55, -32, 25, 25)
        brow = patch(38, 25, 31, 14)
        nose = patch(0, -23, 14, 19)
        tip = patch(0, -39, 19, 11)
        dx = x*(.090*jaw+.033*cheek+.064*chin-.128*tip)
        dy = -3.7*chin-1.6*jaw-1.3*tip-(2.4-.037*x)*brow
        dz = -1.6*chin-1.9*jaw-2.7*cheek-4.7*nose+3.1*tip-.7*brow
        # Fade off around the socket, ears, underside of the neck and lips.
        blend = np.clip((-z-9)/44, 0, 1)
        blend *= np.clip(1.09*np.hypot((w-35)/24,y/12)-.78, 0, 1)
        blend *= np.clip(np.hypot(x/34,(y+64)/13)-.97, 0, 1)
        blend *= np.clip((y+137)/24, 0, 1)
        blend *= blend*(3-2*blend)
        return points+np.column_stack((dx, dy, dz))*blend[:, None]

    p = np.asarray(mesh.pos)*1000 - [0, portrait.EYES_MM, 0]
    # Transport the original softened normals through the warp.
    jacobian = np.stack([warp(p+delta)-warp(p-delta) for delta in np.eye(3)*.5], axis=1)
    normal = np.linalg.solve(jacobian, np.asarray(mesh.normal)[:, :, None])[:, :, 0]
    mesh.normal[:] = normal/np.linalg.norm(normal, axis=1, keepdims=True)
    mesh.pos[:] = portrait._metres(warp(p))


def _body_weights(p):
    return m.body_skin(p[1])


def _shirt(mesh, detail):
    # A tucked linen shirt. The sleeves are set in the cut yoke. The bib
    # occupies the hidden portion of the front below the short placket.
    profile = [
        (1.020,.003,.138,.101), (1.054,.003,.147,.110), (1.069,.004,.157,.115),
        (1.096,.004,.153,.116), (1.136,.002,.148,.118), (1.169,-.005,.153,.127),
        (1.206,-.012,.164,.140), (1.245,-.015,.170,.145), (1.281,-.010,.171,.136),
        (1.314,-.006,.174,.119), (1.342,-.003,.179,.104), (1.373,.000,.174,.090),
        (1.389,.001,.153,.081), (1.402,.002,.115,.071), (1.422,.000,.055,.052)]
    shape = lead._curve(profile)
    def surface(y, a, lift=0):
        z, width, depth = shape(y)
        flank = abs(sin(a))
        tuck = m.smooth(1.035,1.08,y)*m.smooth(1.24,1.065,y)
        fold = tuck*(.004*sin(10*a+9*y)+.003*cos(43*y-3*a))
        fold -= .013*exp(-((y-1.071)/.054)**2)*m.smooth(-.32,.29,cos(a))
        fold += .005*sin(4*a+68*y)*flank**3*exp(-((y-1.20)/.117)**2)
        fold -= .005*max(0,cos(a))**18*exp(-((y-1.24)/.056)**2)
        height = y-.007*flank**4*exp(-((y-1.36)/.056)**2)
        return np.array([(width+fold+lift)*sin(a), height, z-(depth+fold+lift)*cos(a)])

    def gap(y):
        if y >= 1.31:
            return .61*m.smooth(1.308,1.413,y)+.79*m.smooth(1.38,1.413,y)
        return .39+.38*m.smooth(1.30,1.065,y)
    levels = street._cut([v[0] for v in profile],detail,
                         [0,2,4,6,7,9,10,11,13,14], [0,4,7,9,11,14])
    n = (11,17,29)[detail]
    cloth = [[surface(y,a) for a in np.linspace(gap(y),tau-gap(y),n)] for y in levels]
    holes = lead._armholes(mesh,cloth,levels,m.UNDER,_body_weights,1,detail,underarm=1.206)
    # The clavicle and edges of the V continue behind the collar stand.
    yoke = [[surface(y,t*(gap(y)+.138),-.006) for t in np.linspace(-1,1,7 if detail else 3)]
            for y in levels if 1.31<=y<=1.373]
    mesh.patch(yoke,m.SKIN,_body_weights)
    street._neckline(mesh,yoke[-1],detail,blend=True)
    if detail:
        mesh.profile([(1.383,0,0,.088,.068),(1.425,0,0,.076,.064),
                      (1.434,0,0,.065,.060),(1.413,0,0,.052,.049)],
                     m.UNDER,_body_weights,16 if detail==2 else 9,opening=lambda y:.84)
        for side in (-1,1):
            collar = np.array([
                [[26,1335,-118],[39,1325,-126],[58,1314,-128]],
                [[35,1353,-108],[63,1348,-112],[90,1347,-103]],
                [[47,1387,-82],[71,1381,-89],[101,1376,-82]],
                [[50,1416,-54],[71,1410,-61],[99,1402,-51]],
                [[56,1432,-28],[68,1434,-8],[82,1426,27]]])
            lead._turned_panel(mesh,collar*(.001*side,.001,.001),side,detail,True,m.UNDER)
        if detail==2:
            seam = [surface(1.332+.007*cos(2*a),a,.002) for a in np.linspace(2.16,4.12,13)]
            lead._seam(mesh,seam,.0011,m.UNDER,_body_weights,.62)
            for side in (-1,1):
                pleat = [surface(y,pi+side*.36,.002) for y in levels[2:10]]
                lead._seam(mesh,pleat,.0013,m.UNDER,_body_weights,.57)
    return holes, surface


def _sleeve(mesh, side, detail, hole):
    def weights(p):
        return m.arm_skin(side,p[1])
    arm = [
        (.893,.286,-.024,.023,.026),
        (.928,.281,-.019,.026,.030),(.970,.276,-.009,.030,.034),
        (1.013,.270,-.003,.037,.039),(1.056,.264,.006,.043,.045),
        (1.085,.260,.010,.044,.046),(1.105,.256,.010,.041,.045),
        (1.123,.254,.010,.041,.044),(1.148,.249,.007,.045,.048),
        (1.174,.243,.004,.046,.054)]
    def elbow(p,a,_):
        x,y,z = p
        t = exp(-((y-1.12)/.027)**2)
        return x, y-.004*cos(a)*t, z+.006*t*max(0,-cos(a))**4
    wrist = len(mesh.pos)
    count = (6,8,16)[detail]
    mesh.profile([(y,side*x,z,w,d) for y,x,z,w,d in street._cut(
        arm,detail,[0,1,3,5,7,9],[0,4,9])],m.SKIN,weights,count,elbow)
    n = len(hole) if hole is not None else 7
    def band(y,x,z,w,d):
        rim = []
        for a in np.linspace(-pi/2,1.5*pi,n,endpoint=False):
            h = y+.012*sin(a)-.006*cos(a+.5*side)+.004*sin(3*a+side+44*y)
            r = .003*cos(4*a+.2*side+.7)-.002*sin(6*a-19*y)
            rim.append([side*(x+(w+r)*sin(a)),h,z-(d+r)*cos(a)])
        return rim
    cuff = [
        (1.157,.247,.006,.035,.038),(1.145,.247,.006,.062,.066),
        (1.152,.247,.006,.068,.071),(1.171,.244,.004,.069,.073),
        (1.180,.242,.003,.065,.069),(1.185,.241,.003,.072,.077),
        (1.202,.239,.002,.069,.075),(1.204,.238,.002,.059,.067)]
    roll = [band(*r) for r in street._cut(cuff,detail,[0,1,2,6,7],[1,6])]
    mesh.patch(roll,m.UNDER,weights,lambda i,p:.84+.12*sin(103*p[1])**2,True,side<0)
    if hole is not None:
        lead._set_in_sleeve(mesh,side,[roll[-1]],hole,m.UNDER,weights,detail,1.30)
    else:
        shoulder = [band(1.30,.204,.001,.064,.071),band(1.368,.176,.000,.068,.060),
                    band(1.386,.153,0,.024,.027)]
        mesh.patch([roll[-1]]+shoulder,m.UNDER,weights,wrap=True,reverse=side<0)
    if detail==2:
        mesh.patch([band(y,.246,.006,.069,.073) for y in (1.157,1.159)],
                   m.UNDER,weights,.59,True,side<0)
    start = len(mesh.pos)
    if detail==1:
        # From across the footpath the fingers share a single curl.
        hand = m.skin(4 if side<0 else 6)
        palm = [(.745,.260,-.023,.008,.021),(.765,.274,-.024,.014,.036),
                (.806,.285,-.025,.017,.041),(.843,.286,-.028,.022,.039),
                (.886,.286,-.024,.023,.027)]
        mesh.profile([(y,side*x,z,w,d) for y,x,z,w,d in palm],m.SKIN,hand,8)
        mesh.stroke([(side*x,y,z) for x,y,z in [(.280,.853,-.044),(.274,.838,-.066),
                    (.263,.814,-.075),(.254,.804,-.074)]],[.015,.014,.010,.004],m.SKIN,hand,1,5)
    else:
        lead._hand(mesh,"lea",side,detail)
    # Match the metacarpal and radial ends at their shared ring.
    palm_top = start+(3,4,6)[detail]*count
    for i in range(count):
        j,k = wrist+i,palm_top+i
        mesh.pos[j] = mesh.pos[k]
        mesh.normal[j] = mesh.normal[k] = m.norm(mesh.normal[j]+mesh.normal[k])


def _leg(mesh, side, detail):
    # Pressed canvas trousers, cropped above a moccasin. At the crotch
    # each leg opens into one half of a continuous pelvis-weighted seat.
    upper = 7 if side<0 else 10
    def weights(p):
        if p[1]>.75:
            seam = m.smooth(.077,.015,abs(p[0]))*m.smooth(.75,.788,p[1])
            return m.skin(upper,m.PELVIS,m.smooth(.76,.943,p[1])+seam)
        return m.leg_skin(side,p[1])
    rows = [
        (.169,.092,.012,.059,.068),(.174,.092,.012,.066,.074),(.205,.092,.012,.067,.075),
        (.210,.092,.012,.062,.070),(.239,.093,.014,.066,.074),(.315,.094,.018,.069,.078),
        (.38,.094,.012,.070,.080),(.447,.095,-.008,.068,.073),(.475,.095,-.017,.068,.074),
        (.498,.095,-.022,.069,.075),(.524,.095,-.018,.073,.080),(.55,.095,-.015,.075,.082),
        (.611,.096,-.008,.078,.088),(.696,.096,.001,.086,.099),(.75,.094,.004,.090,.105),
        (.788,.093,.006,.093,.110)]
    n = (6,10,16)[detail]
    panel = []
    angles = np.linspace(-pi/2,1.5*pi,n+1)
    for y,x,z,w,d in street._cut(rows,detail,[0,2,5,7,9,11,13,15],[0,5,9,13,15]):
        line = []
        for a in angles:
            knee = exp(-((y-.493)/.068)**2)
            fold = .003*cos(4*a+9*y)+.0023*sin(6*a+10*y+side)
            fold += .006*sin(3*a-45*y+.56*side)*knee*(.81-.4*cos(a))
            fold *= m.smooth(.788,.702,y)
            shift = .015*knee*sin(2*a+13*y+side*.37)+.003*cos(a+side)*m.smooth(.32,.23,y)
            line.append((side*(x+(w+fold)*sin(a)),y+shift,z-(d+fold)*cos(a)))
        panel.append(line)
    hip = [(.831,.189,.126,.011,.59),(.878,.190,.126,.012,1),(.932,.182,.121,.010,1),
           (.990,.154,.115,.006,1),(1.052,.136,.109,.002,1)]
    for y,w,d,z,t in street._cut(hip,detail,[0,1,3,4],[1,4]):
        line = []
        for a in angles:
            h = .5*(a+pi*.5)
            x = .093*(1+sin(a))*(1-t)+w*sin(h)*t
            line.append((side*x,y,z-d*((1-t)*cos(a)+t*cos(h))))
        panel.append(line)
    if detail==2:
        mesh.patch(panel[:3],m.PANTS,weights,.80,reverse=side<0)
    mesh.patch(panel[2:] if detail==2 else panel,m.PANTS,weights,
               lambda i,p:.98-.12*cos(44*p[1]+13*p[2])**6,reverse=side<0)
    if detail==2:
        front = np.array(panel)
        edge = [[p+(side*.001,0,dz) for dz in (-.0015,.0015)] for p in front[:,n//2]]
        mesh.patch(edge,m.THREAD,weights,.75,reverse=side<0)
        under = front[0]*(.63,1,.65)+[side*.036,.015,.006]
        mesh.patch([under,front[0]],m.PANTS,weights,.55,reverse=side<0)
    # A dark ribbed sock fills the ankle through heel roll.
    mesh.profile([(.080,side*.090,.018,.035,.043),(.19,side*.092,.012,.036,.042)],
                 m.PANTS,lambda p:m.skin(upper+2,upper+1,m.smooth(.09,.17,p[1])),(6,8,12)[detail],
                 shade=.61)
    lead._shoe(mesh,"niko",side,detail)


def _apron_weights(p):
    x,y,z = p
    if y>=.95:
        return m.body_skin(y)
    seam = m.smooth(.077,.015,abs(x))*m.smooth(.750,.818,y)
    return m.skin(7 if x<0 else 10,m.PELVIS,m.smooth(.76,.943,y)+seam)


def _apron(mesh, detail, shirt):
    # Two short front panels separate for the stride. The cloth sweeps out
    # over each thigh, then draws in above the pockets to meet the bib.
    stations = [
        (.662,.204,.128,.000,1.56),(.673,.204,.129,.000,1.56),(.733,.204,.139,.002,1.63),
        (.785,.203,.142,.006,1.69),(.820,.202,.143,.009,1.74),(.873,.201,.141,.010,1.79),
        (.929,.194,.135,.007,1.84),(.980,.172,.127,.005,1.88),(1.021,.158,.121,.002,1.88),
        (1.054,.155,.119,.003,1.66),(1.092,.161,.126,.003,1.20),(1.140,.158,.128,.001,1.04),
        (1.170,.163,.137,-.005,.93),(1.206,.174,.151,-.012,.81),
        (1.245,.181,.155,-.015,.715),(1.281,.181,.147,-.010,.635),
        (1.303,.181,.137,-.008,.602),(1.315,.181,.130,-.006,.602)]
    shape = lead._curve(stations)
    def cloth(y,u,lift=0):
        radius,depth,z,extent = shape(y)
        a = u*extent
        ripple = (.0027*cos(9*a+8*y)+.0023*sin(6*a-13*y))*m.smooth(1.047,.774,y)
        ripple += .0031*sin(6*a+11*y)*exp(-((y-1.121)/.079)**2)
        x = (radius+lift+ripple)*sin(a)
        z -= (depth+lift+ripple)*cos(a)
        thigh = m.smooth(.905,.781,y)
        z -= .035*thigh*sin(1.94*a)**2
        x += .007*m.smooth(.812,.66,y)*np.sign(u)*(1-abs(u))**2
        y += (.008*sin(3*a+.32)+.021*abs(u)**5)*m.smooth(.773,.66,y)
        y += .005*u*u*m.smooth(1.277,1.315,y)
        return np.array([x,y,z])

    levels = street._cut([s[0] for s in stations],detail,[0,3,4,5,7,9,10,12,14,17],[0,3,5,9,11,14,17])
    n = (4,6,9)[detail]
    for side in (-1,1):
        def line(y,h=0):
            return [cloth(y,side*u,h) for u in np.linspace(.001,1,n+1)]
        panel = [line(y) for y in levels]
        # A continuous centre seam above the slit, even at full extension.
        for row,y in zip(panel,levels):
            if y>=.82:
                row[0] = cloth(y,0)
        mesh.patch(panel,m.TOP,_apron_weights,reverse=side<0)
        if detail==2:
            mesh.patch([line(levels[0],-.004),panel[0]],m.TOP,_apron_weights,.52,reverse=side<0)
            mesh.patch([panel[-1],line(levels[-1],-.006)],m.TOP,_apron_weights,.62,reverse=side<0)
            mesh.patch([[cloth(y,side,h) for h in (0,-.005)] for y in levels],
                       m.TOP,_apron_weights,.57,reverse=side<0)
            for y in (.672,1.304):
                mesh.patch([line(y,.0018),line(y+.0017,.0018)],
                           m.THREAD,_apron_weights,.88,reverse=side<0)
            mesh.patch([[cloth(y,side*u,.0018) for u in (.938,.95)] for y in levels],
                       m.THREAD,_apron_weights,.87,reverse=side<0)
        if detail:
            # The lining runs to the waist, including the two edges of
            # the slit that swing away from the trousers on a long step.
            inner = [[p*(.985,1,.98) for p in row] for row,y in zip(panel,levels) if y<=1.054]
            mesh.patch(inner,m.TOP,_apron_weights,.52,reverse=side>0)
            mesh.patch([[cloth(y,side,h) for h in (-.005,-.017)]
                        for y in levels if y>=1.054],m.TOP,_apron_weights,.55,reverse=side<0)
            _strap(mesh,detail,side,shirt,cloth)
        else:
            path = [(side*x,y,z) for x,y,z in [( .083,1.294,-.142),(.111,1.372,-.087),
                    (.109,1.411,0),(.090,1.37,.096),(0,1.255,.147),(-.131,1.05,.081)]]
            mesh.patch([[np.array(p)+[dx,0,0] for dx in (-.016,.016)] for p in path],
                       m.TRIM,_body_weights)
    # Waistband and the tie that holds the towel. A single contour continues
    # around the back of the trousers, independent of the front panel edges.
    def belt(y,a,h=0):
        return np.array([(.160+h)*sin(a),y+.002*cos(3*a-.7),.003-(.129+h)*cos(a)])
    if detail:
        n = 30 if detail==2 else 16
        angles = np.arange(n)*tau/n
        mesh.patch([[belt(y,a,h) for a in angles] for y,h in
                   [(1.018,-.023),(1.017,.001),(1.053,.001),(1.051,-.025)]],
                   m.TOP,_body_weights,.54,wrap=True)
        if detail==2:
            for y in (1.022,1.047):
                mesh.patch([[belt(y+d,a,.002) for a in angles] for d in (0,.0013)],
                           m.THREAD,_body_weights,.77,wrap=True)
        _pocket(mesh,detail,cloth)
        _cup(mesh,detail,cloth)
    _towel(mesh,detail,cloth,belt)


def _strap(mesh,detail,side,shirt,cloth):
    # Saddle leather curves over the shoulder and crosses behind the back.
    # Centreline and buckle share the same tangents and width axis.
    guides = [cloth(y,side*u,.008) for y,u in
              [(1.261,.676),(1.285,.752),(1.311,.821)]]
    guides += [shirt(y,a*side,lift) for y,a,lift in [
        (1.342,.625,.007),(1.373,.705,.007),(1.389,.83,.007),(1.402,1.16,.008)]]
    guides += [np.array([side*.112,1.408,.002])]
    guides += [shirt(y,a*side,lift) for y,a,lift in [
        (1.398,2.18,.007),(1.373,2.57,.008),(1.342,2.748,.007),(1.314,2.886,.006),
        (1.281,3.019,.006),(1.245,pi,.008+side*.003),(1.206,3.31,.007),
        (1.17,3.463,.006),(1.136,3.632,.006),(1.096,3.879,.006),(1.064,4.082,.006)]]
    guides += [np.array([-side*.138,1.029,.077])]
    path = np.array(street._cut(guides,detail,[0,2,4,6,7,8,9,11,13,15,17,18,19],[]))
    tangent = np.gradient(path,axis=0)
    up = np.array([m.norm([p[0]*.63,max(0.,p[1]-1.37)*4.5,p[2]]) for p in path])
    across = np.array([m.norm(axis) for axis in np.cross(up,tangent)])
    up = np.array([m.norm(axis) for axis in np.cross(tangent,across)])
    def ribbon(dx,h):
        return path+dx*across+h*up
    if detail==2:
        rails = [(-.016,-.004),(-.016,.000),(-.014,.002),(.014,.002),(.016,.000),(.016,-.004)]
        for sign in (-1,1):
            mesh.patch(np.stack([ribbon(sign*.012+d,.0028) for d in (-.0006,.0006)],axis=1),
                       m.UNDER,_body_weights,.69)
    else:
        rails = [(-.016,0),(.016,0)]
    mesh.patch(np.stack([ribbon(*r) for r in rails],axis=1),m.TRIM,_body_weights,wrap=detail==2)
    if detail==2:
        def buckle(x,y,d=.0048):
            return path[1]+x*across[1]+y*m.norm(tangent[1])+d*up[1]
        corners = [(-.019,-.009),(-.015,-.014),(.015,-.014),(.019,-.009),(.019,.009),
                   (.015,.014),(-.015,.014),(-.019,.009),(-.019,-.009)]
        lead._seam(mesh,[buckle(x,y) for x,y in corners],.0026,GOLD,_body_weights)
        lead._seam(mesh,[buckle(0,-.015,.006),buckle(0,.006,.005)],.0024,GOLD,_body_weights)
        lead._stud(mesh,path[0]+up[0]*.002+tangent[0]*.17,.0045,GOLD,_body_weights,up[0],7)
        # The back straps cross over a round brass rivet.
        if side>0:
            lead._stud(mesh,path[13]+up[13]*.002,.007,GOLD,_body_weights,up[13],9)
    else:
        lead._stud(mesh,path[1]+up[1]*.003,.009,GOLD,_body_weights,up[1],5)


def _pocket(mesh,detail,cloth):
    # Order pad and a separate pencil channel on the left of the apron.
    def patch(y,u,d):
        return cloth(y,-u,d)
    left,right = .080,.546
    lead._pocket(mesh,patch,.827,.956,left,right,-1,m.TOP,m.THREAD,_apron_weights,detail,lift=.013)
    angles = np.linspace(.124,.401,5 if detail==2 else 3)
    def pad(y,u,d):
        return patch(y+.028*(u-.25),u,d)
    mesh.patch([[pad(y,a,d) for a in angles] for y,d in
                [(.948,.002),(.987,.010),(.990,.007),(.989,.001)]],
               CREAM,_apron_weights,reverse=True)
    if detail==2:
        mesh.patch([[pad(y,a,d) for a in angles] for y,d in [(.948,.003),(.981,.012)]],
                   EDGE,_apron_weights,reverse=True)
        lead._seam(mesh,[patch(y,.424,d) for y,d in [(.83,.013),(.863,.017),
                    (.93,.016),(.956,.014)]],.0014,m.THREAD,_apron_weights)
        for u in (left+.011,right-.011):
            lead._stud(mesh,patch(.948,u,.006),.0045,GOLD,_apron_weights,(-u,0,-.75),7)
    for low,high,slot,r in [(.943,.990,SCARF,.0047),(.990,.998,GOLD,.0051),(.998,1.006,CREAM,.0047)]:
        mesh.stroke([patch(y,.477+.4*(y-.948),.005 if y<.95 else .009) for y in (low,high)],[r,r],
                    slot,_apron_weights,1,6 if detail==2 else 4)


def _cup(mesh,detail,cloth):
    # The bistro's embroidered mark, a cup with three curling steam trails.
    def point(x,y):
        return cloth(1.218+y,x/.134,.0035)
    cup = [[point(x,y) for x in (-r,0,r)]
           for y,r in [(-.025,.016),(-.020,.024),(-.008,.031),(.009,.034)]]
    mesh.patch(cup,CREAM,_body_weights)
    if detail==2:
        trail = [point(x,y) for x,y in [(-.031,.006),(-.041,.008),(-.048,.002),
                 (-.048,-.007),(-.041,-.015),(-.027,-.014)]]
        lead._seam(mesh,trail,.0027,CREAM,_body_weights)
        lead._seam(mesh,[point(x,-.031) for x in (-.043,0,.043)],.0024,CREAM,_body_weights)
        for i in (-1,0,1):
            mesh.patch([[point(.014*i+.003*sin(6*t)+dx,.014+(.029-abs(i)*.008)*t)
                         for dx in (-.0022,.0022)] for t in np.linspace(0,1,7)],
                       CREAM,_body_weights)


def _towel(mesh,detail,cloth,belt):
    # A striped bar towel tucked into the belt. The folds fan out slightly
    # below the waist. The bottom moves with the apron over the same thigh.
    def point(y,t):
        u = .664+.176*t
        a = 1.22+.29*t
        b = m.smooth(.958,1.022,y)
        h = .014+(.008*sin(7*t+13*y)+.005*cos(11*t-4*y))*m.smooth(1.026,.96,y)
        p = (1-b)*cloth(y,u,h)+b*belt(y,a,h)
        p[1] += .017*t*m.smooth(.925,.724,y)
        if y>1.026:
            p -= np.array([sin(a),0,-cos(a)])*.025*m.smooth(1.026,1.052,y)
        return p
    ts = np.linspace(-1,1,(4,6,12)[detail])
    rows = street._cut([.732,.742,.754,.761,.767,.771,.820,.873,.929,.977,1.002,1.026,1.040,1.051],
                       detail,[0,2,3,6,8,10,11,13],[0,6,10,13])
    panel = np.array([[point(y,t) for t in ts] for y in rows])
    if detail:
        first = len(mesh.pos)
        for i in range(len(rows)-1):
            slot = SCARF if rows[i] in (.754,.767) else m.UNDER
            mesh.patch(panel[i:i+2],slot,_apron_weights)
        # Smooth the normals across each change of stripe colour.
        n = len(ts)
        for i in range(first+2*n,len(mesh.pos),2*n):
            for j in range(i,i+n):
                mesh.normal[j] = mesh.normal[j-n] = m.norm(mesh.normal[j]+mesh.normal[j-n])
        if detail==2:
            mesh.patch([panel[0]*(.968,1,.97)+(0,.003,0),panel[0]],m.UNDER,_apron_weights,.7)
    else:
        mesh.patch(panel,m.UNDER,_apron_weights)


def body(mesh, detail):
    _features(mesh)
    holes, shirt = _shirt(mesh,detail)
    for side in (-1,1):
        _leg(mesh,side,detail)
        _sleeve(mesh,side,detail,holes.get(side))
    _apron(mesh,detail,shirt)


def _kerchief(mesh, detail):
    # The band slopes from the roots above the brow to the nape, tightening
    # at an off-centre knot. Both the hem and the printed flowers use the
    # same pleated surface as the cloth, inside the existing hair primitive.
    n = (16,24,40)[detail]
    def band(a,t,h=0):
        x,c = sin(a),cos(a)
        front = max(0,c)
        knot = exp(-((c-.715)/.32)**2)*max(0,-x)
        y = 41+54*c+8*front**2+4*sin(2*a+.26)+t*(34-9*knot-5*front)
        y += 1.8*sin(5*a+2.5*t)
        r = (1-((y-12)/145)**2)**.5
        puff = 8+1.6*cos(9*t-1.6*sin(3*a))+3*cos(4*a+2*t)*knot
        puff += 4*(1-t*t)+front*7+(8 if not detail else 2)*x*x
        return np.array([(99*r+puff+h)*x,y,-10-(126*r+puff+h)*c])
    angles = np.arange(n)*tau/n
    rows = street._cut([(-.94,-19),(-1,-1),(-.94,1),(-.50,0),(-.19,0),
                        (.15,0),(.57,0),(.92,1),(1,-1),(.89,-14)],
                       detail,[0,1,3,4,6,8,9],[0,1,4,8,9])
    cloth = np.array([[band(a,t,h) for a in angles] for t,h in rows])
    mesh.patch(portrait._metres(cloth),SCARF,portrait.JOINT,
               lambda i,p:.84+.14*sin(i*.36)**2,wrap=True)
    if detail==2:
        for t in (-.81,.80):
            edge = [[band(a,t+dt,1.8) for a in angles] for dt in (-.022,.022)]
            mesh.patch(portrait._metres(edge),CREAM,portrait.JOINT,.93,wrap=True)
    if detail:
        # A recurring orange-blossom print. Sample the actual triangles,
        # including their diagonal, to avoid flicker on the curved fabric.
        def dye(a,t):
            k = min(len(rows)-2,max(1,np.searchsorted([r[0] for r in rows],t)-1))
            u = a*n/tau % n
            j = int(u)
            f = u-j
            v = (t-rows[k][0])/(rows[k+1][0]-rows[k][0])
            q = (j+1)%n
            pa,pb,pc,pd = cloth[k,j],cloth[k,q],cloth[k+1,j],cloth[k+1,q]
            p = pa+f*(pb-pa)+v*(pc-pa) if v+f<=1 else pd+(1-f)*(pc-pd)+(1-v)*(pb-pd)
            return p+np.array([sin(a),.22,-cos(a)])*1.1
        count = 15 if detail==2 else 13
        for i in range(count):
            a = (i+.30)*tau/count
            t = .16*sin(2.42*i)
            width = 1+.43*max(0.,cos(a))
            if detail==2:
                for j in range(5):
                    theta = tau*j/5+i
                    petal = []
                    for r,w in ((2,.92),(8,3.8),(12,1.4)):
                        petal.append([dye(a+width*(r*cos(theta)-s*w*sin(theta))*.009,
                                     t+(r*sin(theta)+s*w*cos(theta))*.028) for s in (-1,1)])
                    mesh.patch(portrait._metres(petal),CREAM,portrait.JOINT,reverse=True)
            else:
                mesh.patch(portrait._metres([[dye(a+s*width*w,t+r) for s in (-1,1)]
                          for r,w in [(-.29,.018),(0,.105),(.29,.018)]]),CREAM,portrait.JOINT)
            if detail==2:
                mesh.patch(portrait._metres([[dye(a+s*w*width,t+r) for s in (-1,1)]
                          for r,w in [(-.072,.009),(0,.027),(.072,.009)]]),m.HAT,portrait.JOINT)
    portrait._egg(mesh,(-73,88,-84),(22,18,18),SCARF,(6,8,11)[detail],(4,5,6)[detail],.84)
    for guide in [
            [(-70,83,-82,8),(-82,100,-90,12),(-91,116,-85,17),
             (-97,133,-75,16),(-102,145,-59,9),(-104,150,-46,1.2)],
            [(-71,85,-84,8),(-86,85,-93,15),(-105,86,-87,15),
             (-121,82,-76,12),(-131,73,-62,6),(-137,61,-56,1.2)]]:
        path = street._cut(guide,detail,[0,1,2,4,5],[0,2,5])
        points = np.array(path)
        mesh.stroke(portrait._metres(points[:,:3]),points[:,3]*.001,SCARF,
                    portrait.JOINT,1,(4,5,8)[detail],.45)


def _coil(mesh,detail):
    # Tucked spiral at the back. A softly inflated core supports the five
    # wide locks so the silhouette survives the lower resolution cuts.
    if detail==2:
        angles = np.linspace(-pi,pi,15)
        latitudes = np.linspace(-1.56,1.56,8)
        rows = [[(12+68*cos(b)*sin(a),144+55*sin(b),80-63*cos(b)*cos(a))
                 for a in angles] for b in latitudes]
        portrait._scalp_strip(mesh,rows,angles,np.linspace(0,1,len(rows)))
    else:
        portrait._egg(mesh,(12,144,80),(73,62,69),portrait.ROOT,8 if not detail else 12,5)
    if not detail:
        return
    for i in range(5):
        guide = []
        for t in np.linspace(0,1,11):
            a = tau*i/5+2.6*t+.18*sin(5*t+i)
            b = -1+2.46*t+.09*cos(i+4*t)
            r = (69+5*cos(3*a+i))*cos(b)
            guide.append((12+r*sin(a),143+57*sin(b)-6*t**5+3*sin(3*a),
                          80-r*cos(a),4+(22+4*cos(i*2))*sin(pi*t)**.62))
        portrait._lock(mesh,guide,detail,.92+.08*sin(i*1.7),flat=.66,accent=i%2==0)
    if detail==2:
        portrait._lock(mesh,[(-39,132,34,4),(-55,158,40,9),(-38,185,51,10),
                       (-11,201,60,8),(20,205,61,6),(44,191,62,3),(50,169,72,.25)],
                       detail,flat=.78,smooth=True)
        portrait._wisp(mesh,[(-43,160,52),(-54,184,47),(-41,201,64),(-19,208,69),
                       (4,207,69),(21,196,63)],1.9,smooth=True)


def hair(detail):
    mesh = m.Mesh(m.PREFIX[detail]+"Hair10")
    scalp = portrait._cap(mesh,"lea",detail)
    _coil(mesh,detail)
    _kerchief(mesh,detail)
    # One low wave crosses the forehead from the knot. The shorter curl
    # follows the ear, keeping the cheek plane and the hoops visible.
    waves = [
        [(-41,83,-81,9),(-31,79,-105,16),(-11,67,-124,21),(15,52,-128,19),
         (41,49,-119,17),(63,57,-100,16),(79,72,-72,9),(72,69,-46,1)],
        [(-42,73,-86,5),(-58,61,-96,15),(-72,40,-87,14),(-83,33,-75,14),
         (-95,38,-55,12),(-95,47,-39,7),(-79,39,-32,1)],
        [(-16,77,-93,8),(1,70,-124,15),(29,65,-119,19),(53,65,-107,17),
         (68,73,-88,13),(78,78,-72,6),(81,61,-46,.4)],
        [(29,68,-99,5),(47,53,-114,13),(63,42,-106,16),(79,34,-91,13),
         (92,31,-67,12),(97,39,-43,6),(81,44,-30,.4)]]
    for i,guide in enumerate(waves if detail else waves[:2]):
        portrait._lock(mesh,guide,detail,.98,flat=.71,accent=i in (0,3),
                       smooth=detail==2,split=i==0)
    if detail:
        # Lift the short hair at the nape towards the band.
        for i,a in enumerate(np.linspace(1.47,2*pi-1.47,6)):
            guide = []
            for u in np.linspace(0,1,7):
                turn = a+.055*sin(u*pi+i)
                p = scalp(turn,1.015-.184*u,1+2*sin(u*pi))
                guide.append((*p,1.5+13*sin(u*pi)**.65))
            portrait._lock(mesh,guide,detail,.87,flat=.49)
        for s in (-1,1):
            guide = [(s*x,y+s*3,z,r) for x,y,z,r in
                     [(86,49,-52,4),(92,39,-56,12),(90,21,-63,12),(83,3,-58,9),
                      (82,-13,-51,7),(88,-24,-48,5),(93,-39,-53,4),
                      (89,-55,-59,2.4),(80,-60,-58,.18)]]
            portrait._lock(mesh,guide,detail,flat=.72,smooth=detail==2,split=s>0)
            if detail==2:
                portrait._wisp(mesh,[(s*x,y,z) for x,y,z in [(85,32,-60),(91,17,-68),
                               (84,-1,-64),(78,-15,-59),(82,-27,-57),(93,-32,-53),
                               (95,-47,-59),(83,-58,-60)]],1.7,smooth=True)
        if detail==2:
            portrait._wisp(mesh,[(-41,80,-103),(-27,62,-126),(-6,45,-134),
                           (18,32,-131),(40,32,-120),(63,51,-105)],2,smooth=True)
            portrait._tangents(mesh)
    return mesh
