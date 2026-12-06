"""A bent-plate display window and a daylight cutting room in a corner dressmaker's."""
from math import atan2, cos, degrees, hypot, pi, radians, sin, tau


TITLE = "Ателье Sienna"
CATEGORY = "Магазин"


class Elevation:
    """Horizontal measurements along a wall, with positive offsets towards the street."""

    def __init__(self, m, start, end):
        self.m = m
        self.x, self.z = start
        dx, dz = end[0] - self.x, end[1] - self.z
        self.length = hypot(dx, dz)
        self.tx, self.tz = dx / self.length, dz / self.length
        self.yaw = -degrees(atan2(dz, dx))

    def p(self, u, y, d=0):
        return self.x + u * self.tx + d * self.tz, y, self.z + u * self.tz - d * self.tx

    def box(self, mat, u, y, d, w, h, depth):
        self.m.box(mat, self.p(u, y, d), (w, h, depth), self.yaw)

    def pane(self, mat, a, b, low, high, d):
        self.m.quad(mat, self.p(a, low, d), self.p(a, high, d),
                    self.p(b, high, d), self.p(b, low, d))


def build(m):
    stucco = m.mat("Sienna lime stucco", "#d9ab88", .82, finish="plaster")
    clay = m.mat("Burnished red terra cotta", "#b96e55", .58)
    biscuit = m.mat("Ivory glazed terra cotta", "#ead2a6", .44)
    stone = m.mat("Warm grey terrazzo", "#a99c87", .66, finish="concrete")
    timber = m.mat("Oxblood mahogany joinery", "#54373c", .39, .075)
    dark = m.mat("Blackened bronze", "#3b4442", .43, .40)
    bronze = m.mat("Satin gold bronze", "#c79a5b", .36, .51)
    green = m.mat("Sea-green glazed ceramic", "#577d70", .38, .12)
    copper = m.mat("Patinated copper coping", "#73948a", .46, .35)
    roof = m.mat("Warm grey roof membrane", "#75746d", .92, finish="concrete")
    oak = m.mat("Oiled cutting-room oak", "#af7950", .59, finish="wood")
    maple = m.mat("Blonde maple shop floor", "#d4ae7c", .67, finish="wood")
    chalk = m.mat("Fitting-room ivory plaster", "#e7d5b6", .79, emission=.055, finish="plaster")
    plate = m.mat("Low-iron bent display plate", "#b7d3ce", .13, .045, alpha=.105)
    upper_glass = m.mat("Bent cylinder sash glass", "#9abcb8", .19, .10, alpha=.235)
    opal = m.mat("Opalescent sea-glass fanlight", "#8cb9a8", .29, .08, emission=.08, alpha=.70)
    amber = m.mat("Straw gold leadlight", "#ddb879", .32, .06, emission=.16)
    sash = m.mat("Weathered sky-reflecting sash", "#779397", .22, .23)
    linen = m.mat("Unbleached mannequin linen", "#eed9af", .86, emission=.095)
    canvas = m.mat("Oat canvas and calico", "#e4c695", .91)
    madder = m.mat("Madder silk twill", "#b85648", .63, emission=.12)
    damson = m.mat("Damson wool", "#744455", .89, emission=.10)
    teal = m.mat("Peacock wool gabardine", "#397875", .84, emission=.13)
    saffron = m.mat("Saffron crepe", "#e3a650", .73, emission=.12)
    lamp = m.mat("Warm opal work lights", "#ffe4ab", .30, emission=.56)

    left, right, front, back = -3.76, 3.95, -5.65, 5.55
    r = 3.25
    cx, cz = right - r, front + r
    arc = r * pi / 2
    west_end, east_end = left - cx, arc + back - cz
    display_start, display_end = -2.52, arc + 3.10

    # The tangent streets and the quarter-circle share one continuous set of stations.
    def street(s, y, d=0):
        t = min(pi / 2, max(0, s / r))
        return (cx + min(s, 0) + (r + d) * sin(t), y,
                cz + max(0, s - arc) - (r + d) * cos(t))

    def stations(a, b, n=1):
        points = sorted([a + (b - a) * i / n for i in range(n + 1)]
                        + [t for t in (0, arc) if a < t < b])
        return [v for i, v in enumerate(points) if i == 0 or v - points[i-1] > 1e-7]

    def facade(a, b):
        return [a]+[s for s in stations(0,arc,18) if a < s < b]+[b]

    def footprint(d=0, stairwell=False):
        points = [street(s, 0, d) for s in [west_end-d] + stations(0, arc, 18) + [east_end+d]]
        plan = [(x, z) for x, _, z in points] + [(left-d, back+d)]
        if stairwell:
            plan += [(left-d, 4.45), (-2.21, 4.45), (-2.21, -.54), (left-d, -.54)]
        return plan

    def sweep(mat, stops, section):
        """Close a four-sided moulding or valance. Each cross-section lists (out, up)."""
        frames = [[street(s, y, d) for d, y in section(s)] for s in stops]
        for a, b in zip(frames, frames[1:]):
            for i in range(4):
                j = (i + 1) % 4
                m.quad(mat, a[i], a[j], b[j], b[i])
        m.quad(mat, *reversed(frames[0]))
        m.quad(mat, *frames[-1])

    def band(mat, stops, low, high, face, inside):
        sweep(mat, stops, lambda s: ((face, low), (face, high), (inside, high), (inside, low)))

    def sheet(mat, stops, low, high, d):
        for a, b in zip(stops, stops[1:]):
            m.quad(mat, street(a, low, d), street(a, high, d),
                   street(b, high, d), street(b, low, d))

    def post(mat, s, y, d, w, h, thick):
        angle = min(90, max(0, degrees(s / r)))
        m.box(mat, street(s, y, d), (w, h, thick), -angle)

    def stem(mat, points, width):
        for a, b in zip(points, points[1:]):
            m.beam(mat, a, b, width)

    def reed(mat, path, place, d, width, depth, closed=False):
        """Mitre the lead and bronze profiles at their bends without overlapping end blocks."""
        normals=[]
        for a,b in zip(path,path[1:]+([path[0]] if closed else [])):
            dx,dy=b[0]-a[0],b[1]-a[1]
            length=hypot(dx,dy)
            normals.append((-dy/length,dx/length))
        frames=[]
        for i,(u,y) in enumerate(path):
            x0,y0=normals[i-1] if i or closed else normals[0]
            x1,y1=normals[i % len(normals)] if closed else normals[min(i,len(normals)-1)]
            scale=.5*width/(1+x0*x1+y0*y1)
            dx,dy=(x0+x1)*scale,(y0+y1)*scale
            frames.append((place(u-dx,y-dy,d),place(u+dx,y+dy,d),
                           place(u+dx,y+dy,d-depth),place(u-dx,y-dy,d-depth)))
        for a,b in zip(frames,frames[1:]+([frames[0]] if closed else [])):
            for i in range(4):
                j=(i+1)%4
                m.quad(mat,a[i],a[j],b[j],b[i])
        if not closed:
            m.quad(mat,*reversed(frames[0]))
            m.quad(mat,*frames[-1])

    m.prism(stone, footprint(.075), 0, .13)
    m.prism(maple, footprint(-.014), .13, .18)
    for mat, y0, y1, reach in ((timber, 3.47, 3.54, .125), (bronze, 3.54, 3.585, .155),
                               (timber, 3.585, 4.10, .07), (clay, 4.10, 4.21, .14),
                               (biscuit, 4.21, 4.33, .215), (maple, 4.33, 4.37, .105),
                               (timber, 7.40, 7.55, .14), (biscuit, 7.55, 7.64, .19),
                               (clay, 7.64, 7.78, .23), (biscuit, 7.78, 7.87, .285)):
        m.prism(mat, footprint(reach, stairwell=y0 < 5), y0, y1)

    front_bays = [display_start, 0, arc / 3, 2 * arc / 3, arc, display_end]
    glass_stations = facade(display_start, display_end)
    band(timber, glass_stations, .18, .45, .012, -.196)
    band(clay, glass_stations, .20, .30, .032, -.015)
    band(bronze, glass_stations, .444, .48, .054, -.19)
    band(timber, glass_stations, .48, .545, .093, -.23)
    sheet(plate, glass_stations, .545, 2.92, -.059)
    sheet(opal, glass_stations, 2.92, 3.47, -.065)
    band(timber, glass_stations, 2.865, 2.94, .012, -.13)
    for i, s in enumerate(front_bays):
        w = .17 if i in (0, len(front_bays)-1) else .087
        post(timber, s, 1.91, -.008, w, 3.11, .16)
        post(bronze, s, 1.79, .078, .025, 2.55, .026)
        post(timber, s, 3.28, .002, w + .09, .35, .22)
        post(bronze, s, 3.405, .025, w + .16, .075, .24)
    for a, b in zip(front_bays, front_bays[1:]):
        half = (b-a) / 2
        for k in (-1, 0, 1):
            s = (b+a)/2 + half*k*.56
            po = [(s-.14, 2.94), (s-.075, 3.10), (s, 3.20), (s+.075, 3.10), (s+.14, 2.94)]
            reed(bronze,po,street,.014,.028,.033)

    # Behind the curved plate, a deep continuous oak-topped island supports the dress forms.
    lip = facade(display_start+.10, arc+.80)
    stage = [street(s, 0, -.16) for s in lip] + [street(s, 0, -1.60) for s in reversed(lip)]
    plan = [(x, z) for x, _, z in stage]
    m.prism(timber, plan, .18, .415)
    m.prism(maple, plan, .415, .48)

    # The entrance has brick-sized jambs, a deep tiled reveal and a separate fanlight.
    door_l, door_r = left + .28, cx + display_start - .11
    mid, half = (door_l + door_r)/2, (door_r-door_l)/2
    for x, w in ((left+.14, .28), (door_r+.053, .106)):
        m.box(stucco, (x, 1.826, front+.13), (w, 3.29, .30))
    for x in (door_l+.046, door_r-.046):
        m.box(timber, (x, 1.69, front+.34), (.09, 3.01, .79))
        m.box(biscuit, (x, .38, front+.28), (.14, .39, .86))
    m.box(stone, (mid, .08, front-.19), (door_r-door_l+.28, .16, .55))
    m.box(biscuit, (mid, .19, front+.15), (door_r-door_l-.06, .038, .99))
    for i in range(6):
        m.box(green, (door_l+.18+i*(door_r-door_l-.35)/5, .213, front+.12),
              (.088, .012, .088), 45)
    inner = [(mid-half*cos(pi*i/16), 2.64+.59*sin(pi*i/16)) for i in range(17)]
    outer = [(mid-(half+.06)*cos(pi*i/16), 2.64+.72*sin(pi*i/16)) for i in range(17)]
    m.profile(stucco, outer+[(outer[-1][0], 3.47), (outer[0][0], 3.47)], front-.018, front+.67)
    m.profile(biscuit, outer+inner[::-1], front-.115, front+.13)
    for a, b in zip(inner, inner[1:]):
        m.tri(opal, (mid, 2.64, front+.22), (b[0], b[1], front+.22), (a[0], a[1], front+.22))
    for i in (3, 6, 10, 13):
        x, y = inner[i]
        m.beam(bronze, (mid, 2.64, front+.17), (x, y, front+.17), .038)
    m.box(timber, (mid, 2.586, front+.23), (2*half, .11, .59))
    door_z = front+.69
    for u in (-half+.115, half-.115):
        m.box(timber, (mid+u, 1.37, door_z), (.13, 2.37, .12))
    m.box(timber, (mid, .417, door_z), (2*half-.19, .42, .11))
    m.box(bronze, (mid, .42, door_z-.061), (2*half-.29, .19, .023))
    m.box(timber, (mid, 2.39, door_z), (2*half-.19, .27, .13))
    m.sign("ATELIER", (mid, 2.39, door_z-.071), 1.12, .18, color="#ffe9bd")
    m.quad(plate, (door_l+.15, .62, door_z), (door_l+.15, 2.285, door_z),
           (door_r-.15, 2.285, door_z), (door_r-.15, .62, door_z))
    m.box(bronze, (door_l+.227, 1.21, door_z-.112), (.045, .34, .080))

    # The lower curve carries a retractable awning assembled from seamed, striped canvas widths.
    shade_a, shade_b = display_start+.07, arc+2.37
    awning_ribs = ((.058, 3.49), (.30, 3.406), (.59, 3.205), (.84, 3.145))
    for i in range(13):
        a = shade_a + (shade_b-shade_a)*i/13
        b = shade_a + (shade_b-shade_a)*(i+1)/13
        for f0, f1, cloth in ((0, .52, canvas), (.52, .60, madder), (.60, .69, canvas),
                              (.69, .88, madder), (.88, 1, canvas)):
            stops = stations(a+(b-a)*f0, a+(b-a)*f1, 2 if f0 == 0 else 1)
            for (d0,y0), (d1,y1) in zip(awning_ribs, awning_ribs[1:]):
                for u,v in zip(stops, stops[1:]):
                    top = [street(u,y0,d0), street(v,y0,d0), street(v,y1,d1), street(u,y1,d1)]
                    m.quad(cloth, *top)
                    m.quad(cloth, *((x,y-.025,z) for x,y,z in reversed(top)))
            def hem(s):
                return 3.015-.093*sin(pi*(s-a)/(b-a))
            sweep(cloth, stops, lambda s: ((.842,hem(s)),(.842,3.146),(.813,3.146),(.813,hem(s))))
            for u,v in zip(stops,stops[1:]):
                m.quad(linen,street(u,hem(u)+.006,.846),street(u,hem(u)+.029,.846),
                       street(v,hem(v)+.029,.846),street(v,hem(v)+.006,.846))
    for s in (shade_a, 0, arc/2, arc, shade_b):
        stem(dark, [street(s,3.45,.055), street(s,3.12,.813), street(s,2.77,.059)], .044)
        post(bronze, s, 2.79, .066, .105, .13, .08)
    for s in (shade_a, shade_b):
        for (d0,y0),(d1,y1) in zip(awning_ribs, awning_ribs[1:]):
            m.beam(bronze, street(s,y0-.012,d0), street(s,y1-.012,d1), .035)

    # Broad bow windows on the fitting floor. Curved transoms have cast whiplash tracery.
    upper_bays = [west_end+.19] + front_bays
    upper_course = facade(west_end, display_end)
    band(clay, upper_course, 4.37, 4.58, .062, -.24)
    band(biscuit, upper_course, 4.58, 4.68, .156, -.25)
    sheet(upper_glass, upper_course, 4.68, 6.69, .018)
    sheet(opal, upper_course, 6.69, 7.40, .012)
    band(timber, upper_course, 6.65, 6.715, .098, -.035)
    for i, s in enumerate(upper_bays):
        w = .22 if i in (0,len(upper_bays)-1) else .136
        post(timber, s, 6.07, .034, w, 2.78, .18)
        post(biscuit, s, 6.60, .134, .071, 1.56, .059)
        for y, h, add in ((4.78,.16,.11),(6.68,.12,.07),(7.32,.16,.14)):
            post(clay if y < 5 else biscuit, s, y, .077, w+add, h, .22)
    for a, b in zip(upper_bays, upper_bays[1:]):
        stops = stations(a,b,13)
        def fan(s):
            return 6.76+.49*sin(pi*(s-a)/(b-a))**2
        sweep(biscuit, stops, lambda s: ((.159,fan(s)),(.159,fan(s)+.086),
                                          (.082,fan(s)+.086),(.082,fan(s))))
        for direction in (-1,1):
            u = (a+b)/2
            pivot = [(u+direction*(b-a)*k, y) for k,y in
                     ((.455,6.735),(.31,6.755),(.19,6.87),(.105,7.015),(0,7.13))]
            reed(bronze,pivot,street,.115,.038,.034)
        u, w = (a+b)/2, min(.22,(b-a)*.10)
        m.quad(amber, street(u,6.74,.058), street(u-w,6.90,.058),
               street(u,7.095,.058), street(u+w,6.90,.058))
        if b-a > 2.18:
            post(timber, u, 5.685, .054, .061, 1.99, .104)

    # An enamel nameplate bridges two corbels at the tangent of the bend.
    s = arc*.48
    t = s/r
    x, _, z = street(s,0,.135)
    signwall = Elevation(m, (x-1.42*cos(t), z-1.42*sin(t)), (x+1.42*cos(t), z+1.42*sin(t)))
    def plaque(mat, half_w, half_h, distance, depth):
        ring = [(1.42+half_w*cos(tau*i/36),3.853+half_h*sin(tau*i/36)) for i in range(36)]
        for i in range(len(ring)):
            a, b = ring[i-1], ring[i]
            m.tri(mat, signwall.p(1.42,3.853,distance), signwall.p(*b,distance), signwall.p(*a,distance))
            m.tri(mat, signwall.p(1.42,3.853,distance-depth), signwall.p(*a,distance-depth),
                  signwall.p(*b,distance-depth))
            m.quad(mat, signwall.p(*a,distance), signwall.p(*b,distance),
                   signwall.p(*b,distance-depth), signwall.p(*a,distance-depth))
    for offset in (-.96,.96):
        signwall.box(dark,1.42+offset,3.85,-.056,.13,.31,.33)
    plaque(bronze,1.35,.39,.074,.115)
    plaque(timber,1.295,.342,.085,.023)
    m.sign("SIENNA",signwall.p(1.42,3.858,.097),2.02,.405,signwall.yaw,"#ffe7b0")
    for u in (.37,2.47):
        m.quad(bronze,signwall.p(u-.064,3.86,.103),signwall.p(u,3.927,.103),
               signwall.p(u+.064,3.86,.103),signwall.p(u,3.793,.103))
    m.sign("DRESSMAKERS", (mid,3.84,front-.079), 1.97,.23,color="#e9c78e")

    # Rear and adjoining elevations have punched openings, with sills and deep sash reveals.
    side = Elevation(m,(right,cz+display_end-arc),(right,back))
    rear = Elevation(m,(right,back),(left,back))
    west = Elevation(m,(left,back),(left,front))

    def masonry(wall, bottom, top, openings):
        def fill(a,b,lo,hi):
            if b-a > .001 and hi-lo > .001:
                wall.box(stucco,(a+b)/2,(lo+hi)/2,-.145,b-a,hi-lo,.29)
        last = 0
        for a,b,lo,hi,kind,pieces in openings:
            fill(last,a,bottom,top)
            fill(a,b,bottom,lo)
            fill(a,b,hi,top)
            u = (a+b)/2
            width = b-a
            for k in (-1,1):
                wall.box(timber,u+k*(width/2-.055),(hi+lo)/2,-.112,.105,hi-lo,.14)
            if kind == "door":
                wall.box(timber,u,(hi+lo)/2,-.185,width-.16,hi-lo-.02,.088)
                wall.box(green,u,lo+.69,-.131,width-.32,.91,.036)
                wall.box(sash,u,hi-.565,-.127,width-.31,.76,.032)
                wall.box(bronze,b-.225,lo+1.05,-.094,.12,.042,.063)
            else:
                pane = plate if kind == "clear" else sash
                wall.pane(pane,a+.07,b-.07,lo+.047,hi-.048,-.202)
                for i in range(1,pieces):
                    wall.box(timber,a+i*width/pieces,(lo+hi)/2,-.115,.068,hi-lo,.15)
                wall.box(timber,u,hi-(hi-lo)*.31,-.142,width-.09,.06,.12)
                wall.box(biscuit,u,lo+.022,.025,width+.24,.105,.48)
            wall.box(clay,u,hi+.047,-.020,width+.27,.14,.41)
            wall.box(biscuit,u,hi+.126,.017,width+.34,.049,.46)
            last=b
        fill(last,wall.length,bottom,top)

    masonry(side,.18,3.47,[(.42,side.length-.52,.81,3.07,"clear",3)])
    masonry(side,4.37,7.40,[(.50,side.length-.62,4.96,7.01,"clear",3)])
    masonry(rear,.18,3.47,[(.72,2.86,1.13,2.95,"clear",2),(4.36,5.67,.18,2.61,"door",1)])
    masonry(rear,4.37,7.40,[(.77,3.01,4.99,7.02,"sash",2),(4.69,6.70,4.99,7.02,"sash",2)])
    masonry(west,.18,3.47,[(.80,2.55,2.20,3.07,"sash",2),(4.04,5.82,2.20,3.07,"sash",2)])
    masonry(west,4.37,7.40,[(.84,2.50,5.10,6.95,"sash",2),(4.27,5.95,5.10,6.95,"sash",2),
                             (8.04,9.76,5.10,6.95,"sash",2)])
    west.box(stucco,west.length/2,3.924,-.17,west.length, .916,.22)
    for wall in (side,west):
        wall.box(clay,wall.length/2,.27,.005,wall.length,.16,.33)
    for a,b in ((0,4.36),(5.67,rear.length)):
        rear.box(clay,(a+b)/2,.27,.005,b-a,.16,.33)
    for z in (back-.20, .99):
        for y, h, w, mat in ((1.85,3.25,.25,clay),(5.89,3.02,.26,clay),
                             (4.52,.23,.39,biscuit),(7.27,.20,.43,biscuit)):
            m.box(mat,(right+.022,y,z),(.20,h,w))

    m.prism(roof,footprint(-.09),7.867,7.907)
    roof_course=facade(west_end,east_end)
    def crest(s):
        return 8.115+1.04*sin(pi*min(1,max(0,s/arc)))**2
    sweep(clay,roof_course,lambda s: ((.079,7.86),(.079,crest(s)),(-.17,crest(s)),(-.17,7.86)))
    sweep(copper,roof_course,lambda s: ((.132,crest(s)-.044),(.132,crest(s)+.051),
                                        (-.215,crest(s)+.051),(-.215,crest(s)-.044)))
    arc_stops=stations(0,arc,27)
    sweep(green,arc_stops,lambda s: ((.091,7.986),(.091,crest(s)-.115),(.067,crest(s)-.115),(.067,7.986)))
    # A pressed-bronze pair of dressmaker's shears is set into the raised ceramic tympanum.
    badge=arc*.50
    for offset, tilt in ((-.188,-.38),(.188,.38)):
        loop=[]
        for i in range(20):
            a=tau*i/20
            u,v=.104*cos(a),.143*sin(a)
            loop.append((badge+offset+u*cos(tilt)-v*sin(tilt),8.345+u*sin(tilt)+v*cos(tilt)))
        reed(bronze,loop,street,.142,.051,.041,True)
        k=1 if offset > 0 else -1
        stem(bronze,[street(badge+k*.125,8.446,.122),street(badge,8.565,.122)],.067)
        blade=(street(badge-k*.046,8.553,.134),street(badge+k*.027,8.602,.134),
               street(badge-k*.323,8.974,.134))
        m.tri(biscuit,*(reversed(blade) if k>0 else blade))
    for wall in (rear,west):
        wall.box(clay,wall.length/2,7.979,-.06,wall.length,.27,.25)
        wall.box(copper,wall.length/2,8.121,-.055,wall.length+.17,.075,.32)

    # A ridge lantern brings north light to the sewing loft; the curb, rolls and head flashings remain visible.
    skylight=[(-1.23,7.91),(1.57,7.91),(1.57,8.25),(-.20,8.86),(-1.23,8.24)]
    m.profile(copper,skylight,.83,4.63)
    for left_edge,edge_y,right_edge,other_y in ((-1.24,8.26,-.20,8.88),(-.20,8.88,1.58,8.27)):
        for i in range(5):
            za=.88+i*.735
            zb=za+.675
            m.quad(sash,(left_edge,edge_y,za),(left_edge,edge_y,zb),
                   (right_edge,other_y,zb),(right_edge,other_y,za))
        for i in range(6):
            zz=.855+i*.735
            m.beam(copper,(left_edge,edge_y+.019,zz),(right_edge,other_y+.019,zz),.069)
    m.box(copper,(-.20,8.894,2.725),(.113,.087,3.91))

    # A three-quarter dress form, a loose coat and an evening cape have different cuts on the same display.
    def dress_form(x,z,yaw,style):
        angle=radians(yaw)
        def p(u,y,v):
            return (x+u*cos(angle)+v*sin(angle), .48+y, z-u*sin(angle)+v*cos(angle))
        def shell(rings, cloth, accent=None, n=24):
            frames=[]
            for y,rx,rz,dx,dz,pleat in rings:
                row=[]
                for i in range(n):
                    ang=tau*i/n
                    fullness=1+pleat*cos(8*ang)
                    row.append(p(dx+rx*cos(ang)*fullness,y,dz+rz*sin(ang)*fullness))
                frames.append(row)
            for j,(lo,hi) in enumerate(zip(frames,frames[1:])):
                for i in range(n):
                    k=(i+1)%n
                    mat=accent if accent and j==0 else cloth
                    m.quad(mat,lo[i],hi[i],hi[k],lo[k])
            for row,ring,top in ((frames[0],rings[0],False),(frames[-1],rings[-1],True)):
                y,_,_,dx,dz,_=ring
                for i in range(n):
                    a,b=row[i-1],row[i]
                    m.tri(cloth,p(dx,y,dz),b if top else a,a if top else b)

        m.cyl(dark,p(0,.036,0),.204,.072,20)
        m.cyl(bronze,p(0,.081,0),.139,.038,20,top_radius=.086)
        m.cyl(bronze,p(0,.442,0),.032,.71,12)
        shoulders=[(1.386,.181,.078,0,0,0),(1.435,.076,.065,0,0,0)]
        if style == "dress":
            shoulders=[(1.227,.215,.133,0,-.010,0),(1.313,.237,.104,0,0,0)]+shoulders
        shell(shoulders,linen,n=16)
        m.cyl(maple,p(0,1.485,0),.066,.105,16,top_radius=.057)
        m.cyl(bronze,p(0,1.555,0),.069,.048,16,top_radius=.028)
        if style == "dress":
            shell([(.105,.454,.322,0,.026,.067),(.149,.453,.320,0,.026,.067),
                   (.49,.34,.263,0,.022,.052),(.77,.222,.175,0,.015,.025),
                   (.985,.154,.118,0,0,.010),(1.12,.185,.146,0,-.012,0),
                   (1.238,.221,.142,0,-.013,0)],madder,damson,32)
            for k in (-1,1):
                stem(madder,[p(.166*k,1.215,-.089),p(.168*k,1.383,-.054),
                             p(.174*k,1.374,.042),p(.167*k,1.202,.087)],.048)
            shell([(.939,.164,.127,0,0,0),(.985,.157,.122,0,0,0)],saffron)
        elif style == "coat":
            for k in (-1,1):
                shell([(.16,.095,.105,.112*k,.014,0),(.48,.093,.10,.111*k,.014,0),
                       (.77,.111,.13,.101*k,.008,0),(.91,.102,.127,.089*k,0,0)],canvas,n=16)
            shell([(.641,.228,.158,0,0,0),(.72,.221,.151,0,0,0),(.96,.174,.139,0,0,0),
                   (1.19,.224,.165,0,-.005,0),(1.33,.257,.136,0,0,0),(1.393,.164,.099,0,0,0)],
                  teal)
            for k in (-1,1):
                shell([(.705,.070,.080,.313*k,.018,0),(.759,.072,.082,.313*k,.018,0),
                       (.995,.074,.085,.297*k,.016,0),(1.215,.091,.099,.248*k,0,0),
                       (1.33,.068,.084,.223*k,0,0)],teal,dark,16)
                collar=(p(0,1.122,-.169),p(.106*k,1.351,-.128),p(.056*k,1.386,-.101))
                lapel=(p(0,1.066,-.166),p(.155*k,1.237,-.148),p(.113*k,1.332,-.128))
                m.tri(biscuit,*(reversed(collar) if k>0 else collar))
                m.tri(dark,*(reversed(lapel) if k>0 else lapel))
            for y in (.831,.931,1.031):
                m.box(bronze,p(.033,y,-.149),(.033,.033,.026),yaw)
        else:
            shell([(.195,.270,.211,0,.013,.047),(.246,.27,.207,0,.013,.045),
                   (.74,.198,.155,0,.009,.02),(1.014,.155,.119,0,0,0),
                   (1.28,.222,.139,0,0,0)],damson,madder,32)
            shell([(.772,.352,.222,0,.018,.062),(.812,.349,.221,0,.018,.055),
                   (1.13,.303,.180,0,.008,.035),(1.32,.266,.139,0,0,.01),
                   (1.394,.166,.095,0,0,0),(1.425,.085,.075,0,0,0)],saffron,linen,32)
            stem(linen,[p(-.086,1.402,-.073),p(.023,1.284,-.15),p(.14,1.08,-.167),
                        p(.222,.82,-.166)],.029)
    dress_form(-.48,-4.88,-9,"dress")
    dress_form(1.84,-4.37,-33,"coat")
    dress_form(3.02,-2.89,-72,"cape")

    # The wardrobe wall is also the divider between the shop and the working sewing room.
    divide=1.00
    m.box(chalk,(-1.17,1.83,divide),(2.14,3.28,.15))
    for a,b in ((-.069,1.89),(3.04,3.84)):
        m.box(timber,((a+b)/2,.49,divide),(b-a,.62,.14))
        m.box(maple,((a+b)/2,.835,divide),(b-a,.075,.18))
    m.box(chalk,(.86,3.305,divide),(5.98,.33,.15))
    for x in (-.069,.93,1.90,3.04,3.72):
        m.box(oak,(x,2.008,divide),(.084,2.30,.105))
    m.box(oak,(1.84,2.74,divide),(3.87,.064,.11))
    for a,b in ((-.053,.925),(.97,1.87),(3.08,3.68)):
        m.quad(plate,(a,.88,divide),(a,3.14,divide),(b,3.14,divide),(b,.88,divide))
    m.quad(plate,(1.94,2.738,divide),(1.94,3.14,divide),(3.0,3.14,divide),(3.0,2.738,divide))
    door=Elevation(m,(3.035,divide),(2.76,divide+1.02))
    for u in (.045,door.length-.045):
        door.box(oak,u,1.461,0,.089,2.54,.105)
    door.box(timber,door.length/2,.529,0,door.length-.13,.67,.092)
    door.box(oak,door.length/2,2.668,0,door.length-.13,.12,.099)
    door.pane(plate,.08,door.length-.08,.86,2.61,0)
    door.box(bronze,door.length-.158,1.19,.079,.12,.041,.070)
    # The opening at the left clears the stairs where they pass through the partition.
    m.box(timber,(-2.268,1.64,divide),(.09,2.91,.145))
    m.box(oak,(-1.17,2.97,divide-.15),(2.10,.14,.28))
    swatches=(madder,canvas,teal,saffron,damson)
    for i, cloth in enumerate(swatches):
        x=-2.05+i*.427
        low=1.32+(.0,.24,.13,.33,.085)[i]
        for j in range(6):
            a,b=x-.18+j*.06,x-.18+(j+1)*.06
            da=.14+.067*(1-cos(pi*j/3))
            db=.14+.067*(1-cos(pi*(j+1)/3))
            m.quad(cloth,(a,low+.02*cos(j),divide-da),(a,2.909,divide-da),
                   (b,2.909,divide-db),(b,low+.02*cos(j+1),divide-db))
        m.beam(bronze,(x-.151,2.932,divide-.18),(x+.151,2.932,divide-.18),.028)
    for y in (.37,.82,1.15):
        m.box(oak,(-1.18,y,divide-.23),(2.02,.061,.42))
    for i in range(5):
        for j in range(2):
            m.box(swatches[(2*i+j)%5],(-1.934+i*.376,.43+j*.090,divide-.24),
                  (.318,.086,.32), (i%2)*4)

    # Cutting table in the second plane. The cloth lies flat, bends over the bullnose and hangs clear.
    tx,tz=-.42,-.97
    for x in (tx-1.08,tx+1.08):
        for z in (tz-.40,tz+.40):
            m.box(oak,(x,.63,z),(.103,.90,.104))
    m.box(oak,(tx,.425,tz),(2.28,.085,.82))
    m.box(maple,(tx,1.123,tz),(2.48,.133,1.10))
    m.box(teal,(tx-.34,1.202,tz-.065),(.82,.022,.935))
    m.quad(teal,(tx-.75,.65,tz-.562),(tx-.75,1.206,tz-.562),
           (tx+.07,1.206,tz-.562),(tx+.07,.72,tz-.562))
    pattern=[(tx-.61,tz-.34),(tx-.04,tz-.29),(tx-.17,tz+.00),(tx-.11,tz+.30),
             (tx-.38,tz+.32),(tx-.55,tz+.12)]
    m.prism(linen,pattern,1.216,1.224)
    m.box(bronze,(tx+.64,1.201,tz+.23),(.69,.018,.055),-8)
    for i, mat in enumerate((canvas,damson,madder)):
        m.box(mat,(tx-.65+i*.65,.524,tz),(.53,.113,.62))
    for x,z in ((tx-.48,tz-.16),(tx-.25,tz+.18)):
        m.cyl(bronze,(x,1.244,z),.045,.04,10,top_radius=.036)

    # A treadle machine stands broadside to the separate, low-silled workroom window.
    work=Elevation(m,(2.57,2.02),(2.57,4.55))
    work.box(maple,1.20,1.025,0,1.96,.106,.80)
    for u in (.38,2.03):
        for d in (-.279,.279):
            work.box(dark,u,.578,d,.074,.80,.069)
    work.box(dark,1.19,.385,-.17,1.67,.058,.068)
    work.box(dark,1.18,.348,.045,.58,.048,.29)
    work.box(dark,1.22,1.111,0,.83,.063,.355)
    work.box(dark,1.54,1.34,-.024,.176,.43,.224)
    work.box(dark,1.252,1.535,-.024,.66,.146,.204)
    work.box(dark,.968,1.408,-.024,.14,.242,.177)
    work.box(bronze,.967,1.237,.005,.026,.113,.030)
    work.box(bronze,1.272,1.558,.084,.47,.029,.026)
    wheel=[(1.688+.171*cos(tau*i/20),1.454+.171*sin(tau*i/20)) for i in range(20)]
    reed(dark,wheel,work.p,.069,.037,.039,True)
    for i in range(5):
        a=tau*i/5
        m.beam(dark,work.p(1.688,1.454,.05),work.p(1.688+.152*cos(a),1.454+.152*sin(a),.05),.021)
    for u,mat in ((.43,madder),(.60,linen),(2.025,teal)):
        m.cyl(mat,work.p(u,1.165,-.22),.055,.165,12,top_radius=.044)
    m.cyl(oak,(1.82,.704,3.17),.25,.085,18)
    for a in (0,tau/3,2*tau/3):
        m.beam(dark,(1.82+.19*cos(a),.18,3.17+.19*sin(a)),(1.82+.12*cos(a),.67,3.17+.12*sin(a)),.067)
    # Pattern blocks pinned by the machine read from the side street across the bench.
    board=Elevation(m,(.87,2.10),(.87,4.47))
    board.box(copper,1.18,2.04,-.015,2.13,1.45,.11)
    for i,outline in enumerate((
        [(-.29,-.47),(.20,-.44),(.19,-.10),(.27,.20),(.12,.40),(.06,.30),(-.18,.35),(-.28,.10)],
        [(-.19,-.44),(.18,-.44),(.24,.23),(.12,.39),(-.07,.42),(-.23,.27)],
        [(-.24,-.39),(.25,-.27),(.17,.05),(.22,.32),(.03,.38),(-.18,.23)])):
        u=.56+i*.62
        for j in range(len(outline)):
            a,b=outline[j-1],outline[j]
            m.tri(canvas,board.p(u,2.06,.051),board.p(u+b[0],2.06+b[1],.051),
                  board.p(u+a[0],2.06+a[1],.051))
        board.box(bronze,u,2.37,.063,.038,.038,.026)
    for u in (.17,2.18):
        board.box(oak,u,1.18,-.031,.076,1.99,.09)

    # A straight stair against the party wall rises through a real notch in the fitting-room floor.
    start,end=-2.16,4.45
    steps=23
    for i in range(steps):
        z=start+(end-start)*(i+.5)/steps
        top=.18+(4.37-.18)*(i+1)/steps
        m.box(oak,(-2.955,top-.041,z),(1.15,.082,(end-start)/steps+.020))
        if i%3==0:
            m.box(timber,(-2.375,top+.386,z),(.045,.79,.045))
    m.beam(timber,(-2.375,1.05,start),(-2.375,5.28,end),.063)
    for x in (-3.50,-2.41):
        m.beam(timber,(x,.195,start),(x,4.28,end),.087,.147)
    m.box(timber,(-2.18,4.89,1.955),(.074,1.04,4.99))

    # Fitting room in the upper bow, with a fern-green settee and a folding mirror.
    for x in (.47,1.73):
        for z in (-2.38,-1.84):
            m.box(oak,(x,4.55,z),(.079,.36,.080))
    m.box(teal,(1.10,4.77,-2.10),(1.71,.19,.77))
    m.box(teal,(1.10,5.05,-1.77),(1.71,.53,.17))
    for x in (.25,1.95):
        m.box(green,(x,4.96,-2.09),(.15,.43,.76))
    m.box(chalk,(.64,5.89,.83),(5.61,3.04,.18))
    for x,angle in ((-.76,-14),(-.09,0),(.58,14)):
        m.box(oak,(x,5.59,.66-abs(x+.09)*.15),(.66,1.99,.086),angle)
        m.box(sash,(x,5.61,.603-abs(x+.09)*.15),(.552,1.85,.042),angle)
    for x,z,top,drop in ((-.43,-.95,3.47,.56),(2.53,3.22,3.47,.74),(.70,-2.60,7.40,.63)):
        m.cyl(bronze,(x,top-drop/2,z),.019,drop,10)
        m.cyl(timber,(x,top-drop-.073,z),.248,.146,20,top_radius=.060)
        m.cyl(lamp,(x,top-drop-.182,z),.189,.071,20,top_radius=.229)
    m.cyl(copper,(right+.085,3.96,4.89),.067,7.31,14)
    m.box(copper,(right+.077,7.71,4.89),(.23,.26,.25))
    for y in (.66,3.40,6.96):
        m.box(bronze,(right+.072,y,4.89),(.185,.051,.172))
