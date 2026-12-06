"""Hillcourt, a six-flat dingbat with an orbital relief and a planted side court."""

from math import atan2, cos, degrees, hypot, sin, tau


TITLE = "Апартаменты Hillcourt"
CATEGORY = "Жильё"


def build(m):
    stucco = m.mat("Hillcourt almond dash coat", "#e7d9b8", .86, finish="plaster")
    lilac = m.mat("Dusty orchid mineral paint", "#9584a4", .82, finish="plaster")
    plum = m.mat("Black plum steel", "#413a48", .43, .32)
    raisin = m.mat("Mulberry enamel", "#634c60", .49, .17)
    ochre = m.mat("Saffron porcelain enamel", "#efa944", .38, .20)
    olive = m.mat("Avocado enamel", "#939d69", .53, .10)
    glaze = m.mat("Chrysanthemum ivory", "#f7eac7", .44, .10)
    alloy = m.mat("Champagne aluminium", "#b8aa8a", .35, .58)
    carport = m.mat("Smoked concrete block", "#79706d", .89, finish="concrete")
    floor = m.mat("Rose pebble terrazzo", "#c5b7a5", .76, finish="concrete")
    asphalt = m.mat("Warm grey parking concrete", "#8d8982", .91, finish="concrete")
    block = m.mat("Unpainted biscuit screen block", "#e4d6b4", .84, finish="concrete")
    wood = m.mat("Oiled Philippine mahogany", "#996c4e", .62, finish="wood")
    roof = m.mat("Pearl mineral roof", "#bab7ad", .91, finish="concrete")
    glass = m.mat("Smoked blue apartment sash", "#65777e", .25, .22)
    obscure = m.mat("Reeded sea grey glass", "#a9b5ae", .37, .13)
    clear = m.mat("Hillcourt living room glass", "#a6bbc1", .14, .05, alpha=.19)
    linen = m.mat("Oatmeal curtain linen", "#d9c9ae", .92)
    jade = m.mat("Sage mohair", "#849476", .94)
    leaf = m.mat("Bird of paradise foliage", "#526d50", .83)
    leaf_tip = m.mat("Sunlit spear leaf", "#849765", .78)
    soil = m.mat("Planter soil", "#554a3b", .98)
    opal = m.mat("Cream opal porch lamps", "#ffe4ac", .30, emission=.38)

    def rect(material, x0, x1, y0, y1, z0, z1):
        m.box(material, ((x0+x1)/2, (y0+y1)/2, (z0+z1)/2), (x1-x0, y1-y0, z1-z0))

    def point(f, u, y, d):
        x, z, tx, tz = f
        return x + u*tx - d*tz, y, z + u*tz + d*tx

    def panel(f, mat, u0, u1, y0, y1, d0, d1):
        m.box(mat, point(f, (u0+u1)/2, (y0+y1)/2, (d0+d1)/2),
              (u1-u0, y1-y0, d1-d0), -degrees(atan2(f[3], f[2])))

    def pane(f, mat, u0, u1, y0, y1, d):
        m.quad(mat, point(f,u0,y0,d), point(f,u0,y1,d),
               point(f,u1,y1,d), point(f,u1,y0,d))

    def punched(f, width, lo, hi, holes, mat=stucco):
        edge = 0
        for u, v, sill, head in holes:
            if u > edge:
                panel(f, mat, edge,u, lo,hi, 0,.245)
            if sill > lo:
                panel(f, mat, u,v, lo,sill, 0,.245)
            if head < hi:
                panel(f, mat, u,v, head,hi, 0,.245)
            edge = v
        if edge < width:
            panel(f, mat, edge,width, lo,hi, 0,.245)

    def sash(f, u, v, sill, head, blind, slider=False):
        panel(f, plum, u,v, sill,head, .182,.240)
        pane(f, glass, u+.055,v-.055, sill+.060,head-.054, .178)
        split = u+(v-u)*(.63 if blind % 2 else .37)
        a,b = (u+.065,split-.042) if blind % 2 == 0 else (split+.042,v-.065)
        if blind:
            hem = head-(head-sill)*(.48 if blind == 2 else .67)
            pane(f, obscure if blind == 1 else linen, a,b, hem,head-.067, .173)
            panel(f, alloy, a,b, hem-.016,hem+.016, .150,.178)
        panel(f, alloy, split-.027,split+.027, sill+.048,head-.04, .117,.183)
        panel(f, alloy, u-.04,v+.04, sill-.044,sill+.025, -.078,.209)
        if slider:
            panel(f, plum, split+.064,split+.104, sill+.90,sill+1.16, .066,.143)

    def railing(start, end, base):
        x,z = start
        dx,dz = end[0]-x,end[1]-z
        length = hypot(dx,dz)
        def place(t,y):
            return x+dx*t,base+y,z+dz*t
        for y,material,width,depth in ((.17,raisin,.034,.045),(.77,raisin,.036,.038),
                                        (1.024,plum,.072,.062)):
            m.beam(material,place(0,y),place(1,y),width,depth)
        count = max(1,round(length/.205))
        for i in range(count+1):
            t = i/count
            structural = i % 7 == 0 or i == count
            m.beam(plum if structural else raisin,place(t,.009 if structural else .17),
                   place(t,1.02 if structural else .77),.047 if structural else .023)

    west,east,back = -7.9,4.25,10.60
    front,glazing,garage_back = -10.76,-9.30,-4.14
    ground,upper,soffit = .18,3.24,6.17
    rect(asphalt,-8.12,4.41,0,.10,-11.32,10.71)
    rect(floor,west,east,.10,ground,garage_back,back)
    court = [(4.25,-11.32),(6.26,-11.32),(6.26,-9.75),(8.38,-9.75),
             (8.38,-2.04),(9.53,-.90),(9.53,6.43),(8.62,7.49),
             (6.28,7.49),(6.28,10.74),(4.25,10.74)]
    m.prism(floor,court,0,ground)
    rect(stucco,-8.13,4.43,2.98,upper,-11.18,10.74)
    rect(wood,west,4.24,2.944,2.98,-10.98,garage_back)
    rect(raisin,-8.14,4.44,2.972,3.029,-11.21,-11.17)
    rect(floor,4.43,6.30,3.035,upper,-9.10,10.73)
    rect(stucco,4.43,6.31,2.985,3.035,-9.11,10.74)

    # Three unobstructed parking stalls. The column line sits well behind
    # the upper living room, with the second bearing on the storage wall.
    rect(carport,west,east,ground,2.98,garage_back,garage_back+.24)
    rect(raisin,west,east,.10,.41,garage_back-.021,garage_back+.02)
    for x in (-7.68,-3.84,.12,4.01):
        m.cyl(floor,(x,.21,-8.54),.23,.22,12)
        m.cyl(plum,(x,1.445,-8.54),.121,2.27,12)
        m.cyl(alloy,(x,2.638,-8.54),.123,.12,12,.163)
        rect(raisin,x-.138,x+.138,2.688,2.944,-10.37,garage_back+.09)
    rect(raisin,-7.86,4.19,2.675,2.94,-8.65,-8.43)
    for x in (-5.77,-1.86,2.065):
        rect(wood,x-1.10,x+1.10,1.14,2.34,garage_back-.075,garage_back-.02)
        for dx in (-.52,.52):
            rect(raisin,x+dx-.49,x+dx+.49,1.20,2.28,garage_back-.089,garage_back-.075)
            rect(alloy,x+dx-.072,x+dx+.072,1.31,1.34,garage_back-.12,garage_back-.088)
        rect(plum,x-.335,x+.335,2.898,2.944,-6.69,-6.45)
        rect(opal,x-.294,x+.294,2.866,2.898,-6.656,-6.484)
        stop = [(x-.84,-5.15),(x+.84,-5.15),(x+.96,-5.04),
                (x+.96,-4.88),(x-.96,-4.88),(x-.96,-5.04)]
        m.prism(floor,stop,.10,.245)
    for x in (-7.73,-3.84,.12,4.08):
        rect(glaze,x-.027,x+.027,.1002,.105,-11.10,-5.31)

    def apartment(z, length, y, ceiling, number):
        f = (east,z,0,1)
        d0 = .48 if number % 2 else .69
        d1 = d0+1.065
        w0,w1 = d1+.68,length-.36
        head = y+2.28
        punched(f,length,y,ceiling,[(d0,d1,y,head),(w0,w1,y+1.05,head)])
        panel(f,plum,d0,d1,y+.012,head,.184,.245)
        panel(f,(wood,olive,raisin)[(number-1)%3],d0+.045,d1-.045,y+.030,head-.053,.128,.187)
        near = d0+.17 if number % 2 else d1-.39
        for j in range((number-1)%3+1):
            h = y+1.82-.225*j
            pane(f,alloy,near,near+.23,h,h+.13,.124)
            pane(f,obscure,near+.018,near+.212,h+.017,h+.113,.121)
        panel(f,alloy,d1-.201,d1-.140,y+.89,y+1.055,.084,.132)
        panel(f,plum,d1-.273,d1-.150,y+.979,y+1.012,.045,.089)
        panel(f,alloy,d0-.022,d1+.02,y,y+.027,-.045,.180)
        tag = d1+.29
        panel(f,plum,tag-.132,tag+.132,y+1.48,y+1.72,-.035,.010)
        m.sign(str(number),point(f,tag,y+1.60,-.039),.14,.16,-90,"#f2dfb6")
        panel(f,alloy,tag-.087,tag+.087,y+1.98,y+2.25,-.086,.008)
        panel(f,opal,tag-.077,tag+.077,y+2.015,y+2.211,-.157,-.083)
        sash(f,w0,w1,y+1.05,head,(number+1)%3)

    for level,(start,y,ceiling) in enumerate(((garage_back,ground,2.98),(glazing,upper,soffit))):
        depth = (back-start)/3
        for i in range(3):
            apartment(start+i*depth,depth,y,ceiling,1+i+3*level)

    # West and rear quarters have their own windows and two further balconies.
    for level,(start,y,ceiling) in enumerate(((garage_back,ground,2.98),(front,upper,soffit))):
        depth = (back-start)/3
        for i in range(3):
            z = back-i*depth
            f = (west,z,0,-1)
            balcony = bool(level and i == 1)
            sill = y+.055 if balcony else y+.83
            a,b = .48,depth-.98
            punched(f,depth,y,ceiling,[(a,b,sill,y+2.33)])
            sash(f,a,b,sill,y+2.33,1+(i+level)%2,balcony)
            if balcony:
                lo,hi = z-b-.20,z-a+.22
                rect(floor,-9.14,-8.13,y-.15,y,lo,hi)
                railing((-9.06,lo+.06),(-9.06,hi-.06),y)
                for end in (lo+.06,hi-.06):
                    railing((-9.06,end),(west,end),y)
            else:
                panel(f,stucco,a-.13,b+.14,y+2.41,y+2.49,-.41,.03)
    rear = (east,back,-1,0)
    for y,ceiling,slider in ((ground,2.98,False),(upper,soffit,True)):
        sill = y+.045 if slider else y+.87
        openings = [(.76,3.28,y+1.04,y+2.27),(5.65,10.51,sill,y+2.35)]
        punched(rear,east-west,y,ceiling,openings)
        for i,(a,b,low,hi) in enumerate(openings):
            sash(rear,a,b,low,hi,1+i,slider and i == 1)
    rect(floor,-6.55,-1.09,3.075,upper,10.74,11.93)
    railing((-6.48,11.86),(-1.16,11.86),upper)
    for x in (-6.48,-1.16):
        railing((x,back),(x,11.86),upper)

    # A two-colour enamel swallow passes through a tilted brass orbit on
    # standoffs. Its silhouette and shadow sit above the flush building name.
    divider = -2.54
    rect(lilac,west,divider,upper,soffit,front,front+.245)
    rect(lilac,divider-.19,divider,upper,soffit,front+.245,glazing+.245)
    for x in (-7.68,-7.52,-7.36,-7.20,-2.97,-2.81):
        rect(raisin,x-.019,x+.019,upper+.13,soffit-.06,front-.036,front+.003)
    cx,cy = -5.15,5.08
    def badge(outline, mat, depth):
        m.profile(mat,[(cx+x,cy+y) for x,y in outline],front-depth-.053,front-depth)
    ring = []
    for i in range(32):
        a = tau*i/32
        x,y = 1.70*cos(a),.542*sin(a)
        ring.append((cx+x*.956-y*.292,cy+x*.292+y*.956,front-.113))
    for i,p in enumerate(ring):
        m.beam(alloy,ring[i-1],p,.055)
    for i in (0,10,20):
        x,y,z = ring[i]
        m.beam(plum,(x,y,front+.011),(x,y,z),.075)
    badge([(-1.94,.39),(-.39,.15),(.36,.52),(1.49,.95),(1.00,.38),
           (.01,-.16),(-.42,-.19)],ochre,.175)
    badge([(-.42,-.19),(.03,-.13),(.98,.36),(.48,-.17),(-.87,-.62)],glaze,.187)
    badge([(1.38,-.22),(1.54,-.055),(1.70,-.21),(1.54,-.395)],ochre,.138)
    m.sign("H I L L C O U R T",(cx,3.91,front-.045),3.99,.34,color="#fff0cf")

    # Behind the glazed sliders the street can see the front flat's lounge.
    ff = (divider,glazing,1,0)
    span = east-divider
    a,b = .34,span-.34
    sill,head = upper+.055,upper+2.64
    punched(ff,span,upper,soffit,[(a,b,sill,head)])
    for h in (sill,head):
        panel(ff,alloy,a,b,h-.032,h+.032,.085,.189)
    for i in range(4):
        u = a+i*(b-a)/3
        panel(ff,plum,u-.035,u+.035,sill,head,.07,.19)
        if i < 3:
            pane(ff,clear,u+.036,u+(b-a)/3-.036,sill+.031,head-.031,.139+.012*(i%2))
    latch = a+(b-a)/3
    panel(ff,alloy,latch+.08,latch+.103,upper+.96,upper+1.24,.018,.11)
    rect(stucco,divider+.04,east-.14,upper,soffit,-6.58,-6.42)
    rect(wood,divider+.16,east-.20,upper,upper+.024,glazing+.15,-6.56)
    for x,width in ((divider+.38,.68),(east-.94,.54)):
        edge = [(x+i*width/10,glazing+.32+.069*(i%2)) for i in range(11)]
        m.prism(linen,edge+[(u,z+.027) for u,z in reversed(edge)],sill+.008,head-.018)
    for x in (.09,2.10):
        for z in (-7.51,-6.95):
            m.cyl(wood,(x,upper+.145,z),.047,.25,8,.066)
    rect(jade,-.19,2.37,upper+.25,upper+.45,-7.71,-6.81)
    rect(jade,-.19,2.37,upper+.45,upper+.99,-7.00,-6.81)
    for x in (-.19,2.20):
        rect(jade,x,x+.17,upper+.45,upper+.68,-7.66,-6.98)
    for x in (.42,1.55):
        rect(olive,x-.548,x+.548,upper+.447,upper+.553,-7.59,-7.015)
    m.cyl(raisin,(3.18,upper+.07,-7.23),.24,.095,14)
    m.cyl(alloy,(3.18,upper+.89,-7.23),.026,1.58,8)
    m.cyl(linen,(3.18,upper+1.69,-7.23),.32,.40,18,.24)
    rect(wood,-1.93,-.62,upper+.18,upper+.85,-7.08,-6.62)
    for x in (-1.78,-.77):
        m.box(plum,(x,upper+.102,-6.84),(.083,.19,.30))
    rect(lilac,.48,1.69,upper+1.33,upper+2.14,-6.599,-6.574)
    m.profile(ochre,[(.62,upper+1.47),(1.40,upper+2.02),(1.51,upper+1.57)],
              -6.614,-6.597)
    railing((divider+.07,-11.09),(east-.065,-11.09),upper)
    railing((east-.065,-11.09),(east-.065,glazing),upper)
    rect(lilac,-2.39,-.91,upper,upper+.395,-10.94,-10.43)
    rect(soil,-2.32,-.98,upper+.392,upper+.413,-10.86,-10.50)

    # The upper gallery is carried by outriggers. Its landing is a real
    # opening in the long rail and meets the eighteenth tread at floor level.
    gallery_edge = 6.21
    stair_z = -8.83
    going,rise = .292,(upper-ground)/18
    landing = stair_z+18*going
    landing_plan = [(6.30,landing),(7.83,landing),(7.83,-3.08),(8.05,-3.08),
                    (8.05,landing+1.49),(6.30,landing+1.49)]
    m.prism(floor,landing_plan,3.04,upper)
    for za,zb in ((-9.02,landing+.02),(landing+1.43,10.64)):
        railing((gallery_edge,za),(gallery_edge,zb),upper)
    for z in (-9.02,10.64):
        railing((east,z),(gallery_edge,z),upper)
    railing((gallery_edge,landing+1.43),(7.98,landing+1.43),upper)
    railing((7.98,-3.08),(7.98,landing+1.43),upper)
    for x in (6.48,7.65):
        m.beam(plum,(x,ground+.007,stair_z+.03),(x,upper-.147,landing+.18),.13,.205)
    for i in range(18):
        y = ground+(i+1)*rise
        z = stair_z+i*going
        rect(floor,6.29,7.83,y-.116,y,z,z+going)
        rect(alloy,6.32,7.80,y-.067,y-.017,z-.009,z+.014)
    for x in (6.38,7.72):
        first = (x,ground+rise+.91,stair_z+.055)
        last = (x,upper+.91,landing-going+.055)
        m.beam(plum,first,last,.059)
        m.beam(plum,last,(x,upper+.91,landing+.18),.059)
        for i in (0,4,9,13,17):
            y,z = ground+rise*(i+1),stair_z+going*i+.055
            m.beam(raisin,(x,y,z),(x,y+.91,z),.044)

    # Chamfered through-holes in alternating handed blocks form a woven
    # diagonal pattern. Each opening has its own deep inner reveals.
    z0,base,cw,ch = -8.84,.32,.64,.511
    inside,outside = 7.86,8.095
    courses = (3,3,4,5,5,6,7,7,8)
    outer = [(1,0),(1,1),(0,1),(-1,1),(-1,0),(-1,-1),(0,-1),(1,-1)]
    rect(block,inside-.035,outside+.035,ground,base,z0,z0+len(courses)*cw)
    for col,count in enumerate(courses):
        zc = z0+(col+.5)*cw
        for row in range(count):
            yc = base+(row+.5)*ch
            tilt = 1 if (row+col)%2 == 0 else -1
            def at(x,u,v):
                return x,yc+v*ch/2,zc+u*cw/2
            lips,throats = [],[]
            for i in range(8):
                a = tau*i/8
                # The narrow diagonal waist leaves enough concrete for the web.
                u = .77*cos(a)+tilt*.23*sin(a)
                v = tilt*.23*cos(a)+.77*sin(a)
                lips.append((u,v))
                throats.append((u*.87,v*.87))
            for i in range(8):
                j = (i+1)%8
                oi,oj,li,lj,ti,tj = outer[i],outer[j],lips[i],lips[j],throats[i],throats[j]
                m.quad(block,at(outside,*oj),at(outside,*oi),at(outside,*li),at(outside,*lj))
                m.quad(block,at(outside,*lj),at(outside,*li),
                       at(outside-.039,*ti),at(outside-.039,*tj))
                m.quad(block,at(outside-.039,*tj),at(outside-.039,*ti),at(inside,*ti),at(inside,*tj))
                m.quad(block,at(inside,*oi),at(inside,*oj),at(inside,*tj),at(inside,*ti))
        top = base+count*ch
        zl,zr = zc-cw/2,zc+cw/2
        rect(glaze,inside-.025,outside+.025,top,top+.055,zl,zr)
        for z,neighbor,front_edge in ((zl,courses[col-1] if col else 0,True),
                                       (zr,courses[col+1] if col+1<len(courses) else 0,False)):
            if neighbor < count:
                low = base+neighbor*ch
                corners = [(inside,low,z),(inside,top,z),(outside,top,z),(outside,low,z)]
                m.quad(block,*(corners if front_edge else reversed(corners)))

    for z in (-7.93,-1.18,3.60,8.90):
        rect(raisin,6.016,6.144,ground,2.99,z-.068,z+.068)
        rect(alloy,5.99,6.17,ground,ground+.15,z-.094,z+.094)
        rect(raisin,4.22,6.21,2.855,2.99,z-.071,z+.071)
    for za,zb in ((-8.97,-3.07),(-.98,10.69)):
        rect(wood,4.20,6.33,6.037,6.130,za,zb)
        rect(stucco,4.19,6.38,6.130,6.242,za-.025,zb+.025)
        rect(raisin,4.18,6.395,6.242,6.277,za-.036,zb+.036)
    for z in (-8.31,-4.00,-.41,3.96,8.85):
        m.beam(raisin,(east,5.75,z),(5.56,6.052,z),.061,.09)

    # A stepped coping, scuppers and small shared water-heater flues finish
    # the flat roof; its tall street parapet belongs to the decorated bay.
    rect(wood,-8.14,4.48,soffit,soffit+.087,-11.04,10.88)
    rect(stucco,-8.14,4.48,soffit+.087,6.39,-11.04,10.88)
    rect(roof,-8.075,4.41,6.39,6.425,-10.98,10.82)
    for x in (-8.06,4.40):
        rect(stucco,x-.057,x+.057,6.39,6.555,-10.99,10.83)
        rect(alloy,x-.073,x+.073,6.555,6.582,-11.01,10.85)
    rect(stucco,-8.11,4.45,6.391,6.55,10.75,10.845)
    rect(alloy,-8.12,4.46,6.55,6.58,10.74,10.87)
    cap = [(-8.14,6.39),(4.48,6.39),(4.48,6.52),(-2.44,6.52),
           (-2.95,6.78),(-8.14,6.78)]
    m.profile(stucco,cap,-11.04,-10.91)
    for a,b in zip(cap[2:5],cap[3:6]):
        m.beam(alloy,(a[0],a[1]+.014,-10.977),(b[0],b[1]+.014,-10.977),.158,.032)
    for x,z,h in ((-5.77,7.09,.81),(-5.20,7.09,.66),(-.52,.94,.46)):
        m.cyl(raisin,(x,6.459,z),.21,.074,12,.153)
        m.cyl(alloy,(x,6.49+h/2,z),.089,h,12)
        m.cyl(plum,(x,6.48+h,z),.147,.062,12,.162)
        m.cyl(alloy,(x,6.55+h,z),.19,.078,12,.071)
    for x in (-7.57,3.89):
        rect(alloy,x-.110,x+.11,6.396,6.511,10.66,10.96)
        rect(alloy,x-.053,x+.053,ground+.09,6.44,10.891,10.975)
    rect(raisin,-2.11,-.36,6.42,6.56,4.69,5.79)
    rect(obscure,-2.05,-.42,6.56,6.626,4.75,5.73)
    rect(alloy,-1.26,-1.20,6.626,6.65,4.74,5.74)

    # Six brass mailboxes share the foot of the stairs. The little garden
    # is the outdoor room between the gallery and the angled planter seat.
    mail = (4.62,-8.25,0,1)
    for u in (.15,1.26):
        panel(mail,plum,u-.043,u+.043,ground,1.47,.10,.19)
    panel(mail,wood,0,1.39,1.00,1.83,0,.215)
    for i in range(6):
        u,y = .055+(i%3)*.440,1.071+(i//3)*.357
        panel(mail,alloy,u,u+.417,y,y+.329,-.026,.002)
        panel(mail,plum,u+.062,u+.295,y+.216,y+.238,-.030,-.024)
        panel(mail,raisin,u+.294,u+.344,y+.072,y+.108,-.034,-.025)
    bed = [(8.03,.82),(9.20,1.18),(9.20,5.81),(8.49,6.51),
           (7.60,6.15),(7.78,4.84)]
    m.prism(raisin,bed,ground,ground+.37)
    bx,bz = 8.44,3.77
    inset = [(bx+(x-bx)*.91,bz+(z-bz)*.95) for x,z in bed]
    m.prism(soil,inset,ground+.369,ground+.384)
    for z in (1.55,3.55):
        rect(plum,7.54,8.04,ground,ground+.345,z-.065,z+.065)
    for x in (7.50,7.64,7.78,7.92):
        rect(wood,x,x+.122,ground+.34,ground+.405,1.24,3.89)

    def plant(px,pz,y,size,n):
        for i in range(n):
            angle = i*2.39996+.36
            dx,dz = cos(angle),sin(angle)
            h = size*(.60+.09*(i%4))
            reach = size*(.37+.074*(i%4))
            root = (px+.039*dx,y,pz+.039*dz)
            heel = (px+dx*reach*.27,y+h*.54,pz+dz*reach*.27)
            ridge = (px+dx*reach*.66,y+h*.94,pz+dz*reach*.66)
            tip = (px+dx*reach,y+h*(.89+.06*(i%3)),pz+dz*reach)
            width = size*(.069+.011*(i%3))
            left = (ridge[0]-dz*width,ridge[1]-.079*size,ridge[2]+dx*width)
            right = (ridge[0]+dz*width,ridge[1]-.079*size,ridge[2]-dx*width)
            m.beam(leaf_tip,root,heel,.026*size)
            for a,b,c in ((heel,left,ridge),(left,tip,ridge),(heel,ridge,right),(right,ridge,tip)):
                m.tri(leaf_tip if i%3 == 0 else leaf,a,b,c)
                lower = (ridge[0],ridge[1]-.027*size,ridge[2])
                m.tri(leaf,*(lower if p == ridge else p for p in (c,b,a)))
    plant(8.42,4.39,ground+.384,2.24,11)
    plant(8.45,2.38,ground+.384,1.08,8)
    plant(-1.94,-10.67,upper+.413,.64,7)
    plant(-1.38,-10.66,upper+.413,.51,6)
