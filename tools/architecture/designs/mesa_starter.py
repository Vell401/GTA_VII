"""Mesa Vista. A 1950s tract house with half the old garage door still in place."""
from math import ceil, cos, floor, sin, tau
from random import Random

from architecture.geometry import polygon


TITLE = "Дом Mesa Vista"
CATEGORY = "Жильё"


def build(m):
    rng = Random(1956)
    mint = m.mat("Mesa seafoam render", "#a0c9b8", .91, finish="plaster")
    chalk = m.mat("Limewashed repairs", "#c5d3b8", .94, finish="plaster")
    skim = m.mat("Unpainted scratch coat", "#b39e84", .94, finish="plaster")
    tide = m.mat("Splash line", "#809e8c", .93, finish="plaster")
    walk = m.mat("Broom finish concrete", "#c8baa5", .90, finish="concrete")
    foundation = m.mat("Weathered cement", "#a79985", .92, finish="concrete")
    clay = m.mat("Oxide red", "#b56143", .81, finish="plaster")
    ivory = m.mat("Chalked cream paint", "#f0e2c5", .72, finish="wood")
    timber = m.mat("Salvaged fir", "#af8a65", .83, finish="wood")
    bottle = m.mat("Flaking green trim", "#406d65", .79, finish="wood")
    door = m.mat("Vermilion door", "#b75537", .69, finish="wood")
    iron = m.mat("Blackened metalwork", "#393e39", .60, .30)
    zinc = m.mat("Pitted galvanizing", "#87918c", .55, .50)
    tin = m.mat("Aluminium channel", "#bdbdb0", .48, .55)
    almond = m.mat("Old almond enamel", "#dfd3b7", .56, .16)
    red = m.mat("Faded paprika enamel", "#c15f45", .61, .16)
    shade = m.mat("Room shade", "#293f44", .87)
    pane = m.mat("Float glass", "#7ca8af", .17, .24, alpha=.30)
    fabric = m.mat("Curtain lining", "#dbbb91", .91, double_sided=True)
    lath = m.mat("Dusty venetians", "#ddd4ba", .82, double_sided=True)
    opal = m.mat("Porch light", "#ffda8b", .40, emission=.61)
    leaf = m.mat("Agave", "#6f8651", .84, double_sided=True)
    straw = m.mat("Straw tips", "#b19c60", .86, double_sided=True)
    asphalt = [m.mat("Asphalt granules "+str(i), c, .94, finish="concrete")
               for i, c in enumerate(("#746962", "#6b625d", "#716660", "#796f66", "#464b4b", "#505453"))]

    west, east, step = -6.72, 5.42, -3.00
    front, garage, rear = -3.13, -3.73, 3.74
    slab, plate = .056, 2.60
    entry, kitchen = 1.50, -1.05
    # In wall coordinates u follows the perimeter and d points out of the house.
    street, bay = (1, 0, -front, 0), (1, 0, -garage, 0)
    back = (-1, 0, rear, 180)
    left, right, cheek = (0, -1, -west, 90), (0, 1, east, -90), (0, 1, step, -90)

    def at(f, u, y, d):
        tx, tz, offset, _ = f
        return tx*u+tz*(offset+d), y, tz*u-tx*(offset+d)

    def trim(mat, f, u, y, d, w, h, depth):
        m.box(mat, at(f, u, y, d), (w, h, depth), f[3])

    def band(mat, f, a, b, low, high, d, top=None):
        top = d if top is None else top
        m.quad(mat, at(f,a,low,d), at(f,a,high,top), at(f,b,high,top), at(f,b,low,d))

    def patch(mat, f, outline, d=.005):
        ring, cap = polygon(outline)
        for i,j,k in cap:
            m.tri(mat, at(f,*ring[k],d), at(f,*ring[j],d), at(f,*ring[i],d))

    def wall(f, a, b, openings=()):
        levels = sorted({slab, plate, *(y for _,_,lo,hi in openings for y in (lo,hi))})
        for lo,hi in zip(levels, levels[1:]):
            cuts = sorted((l,r) for l,r,sill,head in openings if sill <= lo and head >= hi)
            start = a
            for end,resume in cuts+[(b,b)]:
                if end > start:
                    trim(mint, f, (start+end)/2, (lo+hi)/2, -.113, end-start, hi-lo, .226)
                start = resume
        # The rain has discoloured the lower edge around the building.
        start = a
        for end,resume in sorted((l,r) for l,r,sill,_ in openings if sill == slab)+[(b,b)]:
            n = max(1, ceil((end-start)/.34))
            y = .18
            for i in range(n):
                l = start+(end-start)*i/n
                r = start+(end-start)*(i+1)/n
                h = .18 if i == n-1 else rng.uniform(.14,.25)
                m.quad(tide, at(f,l,slab,.003), at(f,l,y,.003), at(f,r,h,.003), at(f,r,slab,.003))
                y = h
            start = resume

    # A narrow louvre and a fixed centre light share a single recessed opening.
    def window(f, a, b, lo, hi, style):
        u, y, w, h = (a+b)/2, (lo+hi)/2, b-a, hi-lo
        trim(shade, f, u, y, -.255, w+.04, h+.04, .066)
        if style in ("parlour", "bedroom"):
            # The outside folds hang nearer the pane than the centre folds.
            width = w*(.22 if style == "parlour" else .39)
            for edge,s in ((a,1),(b,-1)):
                for i in range(10):
                    c, e = (edge+s*width*j/10 for j in (i,i+1))
                    p, q = (-.186+.047*(j%2) for j in (i,i+1))
                    m.quad(fabric, at(f,c,lo+.04,p), at(f,c,hi,p),
                           at(f,e,hi,q), at(f,e,lo+.04,q))
            splits = [a,a+.61,b-.61,b] if style == "parlour" else [a,u,b]
        else:
            splits = [a,u,b] if w > 1.10 else [a,b]
            for i,(l,r) in enumerate(zip(splits,splits[1:])):
                drop = {"bath":.94, "kitchen":.35, "ac":.39, "studio":.75}.get(style,.55)
                rows = int((h-.078)*(drop-.07*i)/.069)
                for j in range(rows):
                    top = hi-.03-j*.069
                    band(lath,f,l+.018,r-.018,top-.058,top,-.134,-.177)
                hem = hi-.03-rows*.069
                trim(almond,f,(l+r)/2,hem,-.15,r-l-.04,.029,.035)
                for x in (l+.118,r-.118):
                    band(fabric,f,x-.009,x+.009,hem,hi,-.13)
        band(pane,f,a,b,lo,hi,-.091)
        for x in splits:
            border = x == a or x == b
            trim(almond,f,x,y,-.066,.066 if border else .043,h+.04,.166 if border else .083)
            trim(tin,f,x,y,.022 if border else -.017,.023,h,.018)
        for v in (lo+.027,hi-.027):
            trim(almond,f,u,v,-.059,w+.06,.054,.14)
        if style == "parlour":
            for x in (a+.305,b-.305):
                for j in range(1,5):
                    trim(almond,f,x,lo+h*j/5,-.043,.60,.024,.064)
        elif style == "ac":
            trim(tin,f,u,lo+.53,-.043,w,.045,.099)
        trim(bottle,f,u,lo-.047,-.034,w+.164,.091,.31)
        trim(ivory,f,u,lo-.006,.064,w+.183,.037,.178)
        trim(ivory,f,u,hi+.033,.012,w+.132,.068,.14)

    living = (-2.53,.20,.72,2.18,"parlour")
    bed = (3.02,4.90,.96,2.18,"ac")
    converted = (-5.02,-3.62,1.08,2.02,"studio")
    front_door = (entry-.533,entry+.533,slab,2.19)
    back_door = (kitchen-.505,kitchen+.505,slab,2.18)
    garage_door = (-6.40,-3.31,slab,2.31)
    kitchen_lights = [(-4.64,-2.36,1.03,2.15,"kitchen"),(.18,1.33,1.51,2.15,"bath"),
                      (3.36,5.75,.95,2.15,"bedroom")]
    east_lights = [(-2.01,-.33,1.06,2.18,"bedroom"),(1.38,2.74,1.13,2.18,"kitchen")]
    west_lights = [(-2.90,-1.16,.95,2.15,"bedroom"),(.94,2.44,1.59,2.15,"bath")]
    footprint = [(west,garage),(step,garage),(step,front),(east,front),(east,rear),(west,rear)]
    m.prism(foundation,footprint,0,slab)
    wall(bay,west,step,[garage_door])
    wall(cheek,garage+.226,front)
    for f,a,b,lights,doors in ((street,step,east,[living,bed],[front_door]),
                               (back,-east,-west,kitchen_lights,[back_door]),
                               (right,front+.226,rear-.226,east_lights,[]),
                               (left,-rear+.226,-garage-.226,west_lights,[])):
        wall(f,a,b,[cut[:4] for cut in lights]+doors)
        for cut in lights:
            window(f,*cut)

    # Hand-trowelled repairs have uneven feathered margins and a few exposed edges.
    for f,x,y,w,h,mat in ((street,-2.86,.24,.63,.54,chalk),(street,-1.38,.26,1.14,.24,skim),
                          (street,2.32,.19,.56,1.16,chalk),(street,4.06,.28,.96,.29,chalk),
                          (bay,-6.69,.13,.25,.84,skim),(back,-4.24,.17,1.01,.36,chalk),
                          (back,.49,.21,1.31,.69,skim),(back,4.46,.33,.79,.34,chalk),
                          (left,-.62,.21,.76,.98,chalk),(right,-2.38,.17,.74,.41,skim),
                          (right,.26,.23,.55,1.03,chalk),(right,2.65,.18,.79,.70,chalk)):
        outline = [(0,.12),(.01,.58),(.12,.59),(.14,.96),(.48,1),(.52,.89),
                   (.87,.88),(.86,.64),(.98,.58),(1,.19),(.73,.18),(.70,.01),(.23,0),(.20,.10)]
        patch(mat,f,[(x+w*(u+rng.uniform(-.017,.017)),y+h*(v+rng.uniform(-.02,.02)))
                     for u,v in outline],.009)
    for f,x,y in ((street,-2.32,.44),(street,4.49,.42),(right,2.99,.64),(back,.85,.66)):
        patch(skim,f,[(x+u,y+v) for u,v in ((0,0),(.08,.02),(.12,.087),(.24,.074),(.25,.01),
                                            (.17,-.017),(.11,-.065),(.021,-.08))],.014)

    # A strip of the old sectional door survives. Battens and sheets of differing
    # age close the other two thirds, leaving a real opening for the new slider.
    a,b,lo,hi = garage_door
    joint = -5.23
    trim(iron,bay,(a+joint)/2,(lo+hi)/2,-.133,joint-a,hi-lo,.102)
    pitch = (hi-lo)/5
    for i in range(5):
        y = lo+(i+.5)*pitch
        trim(almond,bay,(a+joint)/2,y,-.066,joint-a-.016,pitch-.012,.067)
        for j in range(2):
            c = a+(joint-a)*(j+.5)/2
            trim(ivory,bay,c,y,-.023,.49,pitch-.067,.039)
            trim(almond,bay,c,y,.002,.438,pitch-.128,.026)
        for x in (a+.051,joint-.05):
            trim(zinc,bay,x,y+.186,-.017,.072,.089,.037)
    trim(iron,bay,a+.55,1.005,.046,.179,.046,.075)
    l,r,sill,head,_ = converted
    for x0,x1,y0,y1 in ((joint,b,lo,sill),(joint,l,sill,head),(r,b,sill,head),(joint,b,head,hi)):
        trim(timber,bay,(x0+x1)/2,(y0+y1)/2,-.116,x1-x0,y1-y0,.176)
    for i in range(7):
        x = joint+.155+i*.267
        top = sill-.085 if l < x < r else hi
        trim(ivory if i in (0,5) else timber,bay,x,(top+lo)/2,-.005,.044,top-lo,.053)
        if top < hi:
            trim(timber,bay,x,(hi+head)/2,-.005,.044,hi-head,.053)
    trim(bottle,bay,(joint+b)/2,.136,.004,b-joint,.158,.085)
    trim(ivory,bay,joint,(hi+lo)/2,-.016,.098,hi-lo,.191)
    window(bay,*converted)
    for x in (a,b):
        trim(bottle,bay,x,(lo+hi)/2,.006,.136,hi-lo,.196)
        trim(ivory,bay,x,(lo+hi)/2,.108,.072,hi-lo,.039)
    trim(bottle,bay,(a+b)/2,hi+.033,.031,b-a+.182,.164,.19)
    trim(ivory,bay,(a+b)/2,hi+.113,.071,b-a+.254,.046,.221)

    # An AC unit packed into the lower sash. Narrow blades catch sunlight
    # above a dark condenser grille, with a braced shelf under the casing.
    x = (bed[0]+3*bed[1])/4
    trim(timber,street,x,1.227,-.044,.904,.489,.109)
    trim(almond,street,x,1.223,.188,.730,.435,.600)
    trim(zinc,street,x,1.444,.194,.747,.031,.612)
    trim(iron,street,x,1.223,.491,.662,.346,.019)
    for j in range(10):
        y = 1.073+.033*j
        band(tin,street,x-.328,x+.328,y,y+.013,.519,.502)
    for dx in (-.216,0,.216):
        trim(zinc,street,x+dx,1.224,.518,.019,.355,.029)
    for side in (-1,1):
        for i in range(8):
            trim(iron,street,x+side*.366,1.233,.101+.036*i,.009,.222,.017)
        p = x+side*.253
        trim(zinc,street,p,.989,.303,.043,.039,.434)
        m.beam(zinc,at(street,p,.612,.009),at(street,p,.981,.418),.038,.033)
        trim(zinc,street,p,.646,.021,.065,.132,.054)
    trim(red,street,x-.209,1.032,.494,.104,.028,.018)

    # Bent aluminium pan awning, made up of alternating flanged strips.
    awning_left, awning_width = -2.724, 3.124
    for i in range(16):
        p = awning_left+i*awning_width/16
        q = p+awning_width/16
        mat = almond if i%4 == 1 else red
        m.beam(mat, at(street,(p+q)/2,2.426,.016), at(street,(p+q)/2,2.063,.786), q-p,.027)
        m.beam(mat, at(street,p+.012,2.447,.016), at(street,p+.012,2.084,.786), .023,.040)
        trim(mat,street,(p+q)/2,2.015,.785,q-p,.122,.043)
    trim(almond,street,-1.162,1.95,.788,awning_width+.03,.029,.048)
    for x in (awning_left+.031,awning_left+awning_width-.031):
        m.beam(almond,at(street,x,1.715,.01),at(street,x,2.026,.766),.027,.034)
        trim(zinc,street,x,1.74,.024,.062,.157,.052)

    # A single slight rise at the pavement. Joints and cracks are marks on
    # continuous treads so there are no internal risers to catch the capsule.
    def pavement(outline, joints, cracks):
        m.prism(walk,outline,0,slab)
        for x0,x1,z in joints:
            m.quad(foundation,(x0,slab+.002,z-.009),(x0,slab+.002,z+.009),
                   (x1,slab+.002,z+.009),(x1,slab+.002,z-.009))
        for crack in cracks:
            for (p,q),(r,s) in zip(crack,crack[1:]):
                m.quad(foundation,(p,slab+.003,q-.007),(p,slab+.003,q+.007),
                       (r,slab+.003,s+.007),(r,slab+.003,s-.007))

    pavement([(.46,front),(.46,-4.32),(.965,-4.32),(.965,-5.84),(2.035,-5.84),
              (2.035,-4.32),(2.65,-4.32),(2.65,front)],
             [(.97,2.03,-5.09),(.97,2.03,-4.32)],
             [[(.97,-5.57),(1.19,-5.51),(1.26,-5.40),(1.35,-5.43),(1.52,-5.35)]])
    pavement([(-6.48,garage),(-6.48,-5.35),(-3.23,-5.35),(-3.23,garage)],
             [(-6.47,-3.24,-4.90)],
             [[(-5.84,-5.34),(-5.45,-4.94),(-5.20,-4.90),(-5.17,-4.77),(-4.83,-4.50),(-4.16,-4.34)],
              [(-5.45,-4.94),(-5.10,-5.11),(-4.88,-5.08),(-4.66,-5.17)]])
    pavement([(.25,rear),(1.85,rear),(1.85,4.76),(.25,4.76)],[],[])

    def mesh(f, a, b, lo, hi, d, pitch, gauge, mat):
        # Continuous diagonals lie either side of the centre plane.
        cols, rows = round((b-a)/pitch), round((hi-lo)/pitch)
        for side in (-1,1):
            start = a if side > 0 else b
            for i in range(1-rows,cols):
                points = [at(f,start+side*(i+j)*(b-a)/cols,lo+j*(hi-lo)/rows,d+side*gauge/2)
                          for j in (max(0,-i),min(rows,cols-i))]
                m.beam(mat,*points,gauge)

    for f,u,opening in ((street,entry,front_door),(back,kitchen,back_door)):
        a,b,lo,hi = opening
        y,w,h = (lo+hi)/2,b-a,hi-lo
        trim(door if f == street else bottle,f,u,y,-.137,w,h,.088)
        for side in (-1,1):
            trim(ivory,f,u+side*w/2,y,-.039,.109,h,.242)
            trim(bottle,f,u+side*(w/2+.065),y,.038,.057,h,.094)
        trim(ivory,f,u,hi+.023,.001,w+.203,.132,.208)
        trim(tin,f,u,slab+.01,-.008,w,.02,.22)
        trim(iron,f,u+.373,1.042,-.067,.073,.193,.069)
        trim(tin,f,u+.336,1.024,-.009,.143,.044,.065)
        if f == back:
            trim(ivory,f,u,1.578,-.082,.77,.909,.049)
            trim(shade,f,u,1.578,-.05,.661,.808,.022)
            band(pane,f,u-.331,u+.331,1.171,1.983,-.022)
            for i in range(1,4):
                trim(almond,f,u,1.173+i*.202,-.007,.681,.027,.039)
            trim(almond,f,u,1.574,-.01,.028,.814,.042)
        else:
            for j in range(3):
                trim(ivory,f,u,1.493+.183*j,-.076,.657,.125,.043)
                trim(shade,f,u,1.493+.183*j,-.045,.608,.087,.032)
        x = u-.781
        trim(iron,f,x,1.977,.054,.143,.281,.123)
        m.cyl(opal,at(f,x,1.973,.168),.083,.174,12,.069)
        for height in (1.871,2.079):
            m.cyl(iron,at(f,x,height,.168),.097,.033,12)

    # A secondary flyscreen with a pressed kick panel, wire diamonds, latch
    # and three barrel hinges over the painted front door.
    for sign in (-1,1):
        trim(iron,street,entry+sign*.457,1.11,.086,.057,2.045,.046)
    for y,h in ((.215,.255),(1.055,.091),(2.101,.061)):
        trim(iron,street,entry,y,.086,.919,h,.045)
    for lo,hi in ((.334,1.016),(1.095,2.078)):
        mesh(street,entry-.435,entry+.435,lo,hi,.083,.045,.0045,iron)
    for y in (.228,1.033,1.962):
        m.cyl(zinc,at(street,entry-.477,y,.121),.019,.096,8)
    trim(iron,street,entry+.398,1.059,.124,.099,.156,.046)
    trim(tin,street,entry+.377,1.054,.163,.126,.029,.057)
    trim(iron,street,2.351,1.91,.039,.392,.198,.077)
    m.sign("1728",at(street,2.351,1.91,.083),.344,.141)
    trim(almond,street,2.35,1.223,.074,.343,.285,.128)
    trim(red,street,2.35,1.379,.095,.377,.051,.172)
    trim(iron,street,2.35,1.297,.143,.217,.022,.021)
    for x in (2.221,2.479):
        trim(zinc,street,x,1.028,.105,.021,.122,.046)
        trim(zinc,street,x,.979,.149,.021,.027,.11)

    # Paired steel angles carry the projecting soffit. One welded lozenge
    # at each end of the post leaves the lamp and the mailbox visible.
    for u in (.61,2.50):
        for x in (u-.082,u+.082):
            m.box(iron,(x,1.314,-4.07),(.032,2.516,.035))
        for y in (.077,.41,2.19,2.54):
            m.box(iron,(u,y,-4.07),(.20,.037,.046))
        for y in (.243,2.365):
            for side in (-1,1):
                for up in (-1,1):
                    m.beam(iron,(u+side*.082,y,-4.07),(u,y+up*.16,-4.07),.016,.016)

    cx, half, run = (east+west)/2, 6.70, 4.32
    eave, pitch = 2.78, .255
    peak = eave+pitch*run
    m.box(ivory,(cx,2.643,0),(2*half,.166,2*run))
    for z in (-run,run):
        m.box(bottle,(cx,2.664,z),(2*half+.062,.197,.082))
        m.box(ivory,(cx,2.748,z),(2*half+.14,.064,.125))
        for i in range(24):
            x = cx-half+.26+i*.56
            m.box(ivory,(x,2.533,z+(.74 if z < 0 else -.40)),(.073,.086,1.40 if z < 0 else .735))
    for x in (cx-half,cx+half):
        m.box(bottle,(x,2.664,0),(.082,.197,2*run))
        m.box(ivory,(x,2.748,0),(.125,.064,2*run))
    for f,span in ((street,-front),(back,rear)):
        centre = cx*f[0]
        d = run-span
        trim(almond,f,centre,2.649,d+.086,2*half+.041,.113,.121)
        trim(tin,f,centre,2.711,d+.141,2*half+.067,.027,.042)
        for j in range(13):
            trim(zinc,f,centre-half+.51+1.034*j,2.655,d+.151,.026,.13,.017)
        u = east-.186 if f == street else -west-.196
        bends = [(2.66,d+.08),(2.47,d+.08),(2.26,.085),(.251,.085),(.147,.232)]
        for p,q in zip(bends,bends[1:]):
            m.beam(almond,at(f,u,*p),at(f,u,*q),.092,.096)
        for y in (.407,2.072):
            trim(zinc,f,u,y,.072,.118,.043,.151)

    # Three-tab shingles. Clip every course at the two hips, leaving a dark
    # sheet underneath the staggered kerfs. Replacement stock is cooler grey.
    def clip(points, side, extent):
        result = []
        for p,q in zip(points,points[1:]+points[:1]):
            a,b = extent-side*p[0]-p[1],extent-side*q[0]-q[1]
            if a >= 0:
                result.append(p)
            if a*b < 0:
                t = a/(a-b)
                result.append((p[0]+t*(q[0]-p[0]), p[1]+t*(q[1]-p[1])))
        return result

    def slope(f, renewals):
        tx,tz = f[:2]
        width, depth = (half,run) if tx else (run,half)
        def roof(u,v,h):
            return cx+tx*u+tz*(depth-v), eave+v*pitch+h, tz*u-tx*(depth-v)

        p,q = roof(-width,0,0), roof(width,0,0)
        a,b = roof(run-width,run,0), roof(width-run,run,0)
        m.tri(asphalt[4],p,a,q)
        if tx:
            m.tri(asphalt[4],a,b,q)
        n, tab = 26, .355
        for row in range(n):
            lo,hi = row*run/n, (row+1)*run/n
            left = lo-width
            m.quad(asphalt[4],roof(left,lo,0),roof(left,lo,.014),
                   roof(-left,lo,.014),roof(-left,lo,0))
            start = left - ((left-(row%2)*tab*.5) % tab)
            for i in range(ceil((-left-start)/tab)):
                u = start+i*tab+.004
                v = u+tab-.008
                outline = [(u,lo),(u,hi),(v,hi),(v,lo)]
                for side in (-1,1):
                    outline = clip(outline,side,width)
                if len(outline) < 3:
                    continue
                new = any(r0 <= row < r1 and x0 <= (u+v)/2 < x1 for x0,x1,r0,r1 in renewals)
                mat = asphalt[rng.randrange(4,6) if new else rng.randrange(4)]
                points = [roof(x,z,.002+.012*(hi-z)/(hi-lo)) for x,z in outline]
                for j in range(1,len(points)-1):
                    m.tri(mat,points[0],points[j],points[j+1])

    slope(street,[(-3.43,-1.89,6,11),(-3.04,-1.58,11,13),(2.09,2.82,17,20)])
    slope(back,[(-2.01,-.65,7,10),(-1.83,-.57,10,14)])
    slope(right,[(.48,2.01,2,6)])
    slope(left,[(-1.81,-.85,9,13)])
    ridge = half-run
    m.beam(asphalt[1],(cx-ridge-.07,peak+.018,0),(cx+ridge+.07,peak+.018,0),.21,.058)
    for sx in (-1,1):
        for sz in (-1,1):
            m.beam(asphalt[1],(cx+sx*ridge,peak+.012,0),(cx+sx*half,eave+.012,sz*run),.169,.049)

    def roof_y(x,z):
        return eave+min(half-abs(x-cx),run-abs(z))*pitch

    # Sheet-metal boots and a dented telescoping television aerial.
    for x,z,h in ((-4.14,.91,.39),(-.78,2.47,.56),(1.54,1.95,.32)):
        y = roof_y(x,z)
        m.cyl(zinc,(x,y+.018,z),.18,.163,12,.095)
        m.cyl(zinc,(x,y+h/2,z),.079,h,12)
        m.cyl(iron,(x,y+h,z),.092,.074,12)
        m.cyl(tin,(x,y+h+.053,z),.129,.048,12,.083)

    mast_x, mast_z = 2.97, -.74
    foot = roof_y(mast_x,mast_z)
    m.cyl(zinc,(mast_x,foot+.605,mast_z),.034,1.39,10)
    m.cyl(tin,(mast_x,foot+1.626,mast_z),.021,.955,10)
    for i in range(3):
        angle = tau*i/3
        x,z = mast_x+.56*cos(angle),mast_z+.56*sin(angle)
        y = roof_y(x,z)
        m.cyl(zinc,(x,y+.022,z),.086,.092,8,.053)
        m.beam(zinc,(x,y+.053,z),(mast_x,foot+.62,mast_z),.027,.023)

    def aerial(u,v=0,h=0):
        return mast_x+.86*u+.51*v,foot+2.041-.041*u+h,mast_z-.51*u+.86*v
    m.beam(zinc,aerial(-.93),aerial(1.02),.035,.035)
    for j in range(8):
        u, span = -.855+.255*j, .749-.054*j
        m.beam(tin,aerial(u,-span,.023),aerial(u,span,.023 if j != 2 else -.126),.019,.019)
        m.box(iron,aerial(u,0,.014),(.055,.058,.054))
    cable = [aerial(-.395),aerial(-.206,0,-.344),aerial(.04,0,-.611),
             (mast_x+.044,foot+.14,mast_z),(mast_x+.154,foot+.027,mast_z)]
    for p,q in zip(cable,cable[1:]):
        m.beam(iron,p,q,.012)

    # A short length of chain link returns towards the house at the front
    # but leaves the walk to the service yard open. Tension bars carry the net.
    fence_x, fence_z = 7.18, -3.08
    fence = (0,1,fence_x,-90)
    corner = (1,0,-fence_z,0)
    posts = [(6.60,fence_z),(fence_x,fence_z),(fence_x,-.92),(fence_x,1.24)]
    for x,z in posts:
        m.cyl(foundation,(x,.043,z),.086,.086,10,.073)
        m.cyl(zinc,(x,.659,z),.034,1.222,10)
        m.cyl(tin,(x,1.277,z),.044,.045,10,.026)
        for y in (.16,.65,1.156):
            m.cyl(iron,(x,y,z),.039,.021,10)
    for f,a,b in ((corner,6.6,fence_x),(fence,fence_z,-.92),(fence,-.92,1.24)):
        mesh(f,a+.051,b-.051,.091,1.20,.029,.094,.0058,zinc)
        trim(zinc,f,(a+b)/2,1.214,0,b-a,.037,.04)
        trim(zinc,f,(a+b)/2,.094,.029,b-a-.07,.014,.014)
        for x in (a+.051,b-.051):
            trim(zinc,f,x,.643,.029,.014,1.122,.013)
            for y in (.16,.65,1.156):
                trim(zinc,f,x,y,.025,.085,.023,.023)

    # Utility cabinet and two galvanised cans by the converted bedroom.
    trim(zinc,right,.47,1.467,.093,.379,.624,.211)
    trim(iron,right,.47,1.469,.205,.317,.568,.021)
    trim(tin,right,.47,1.47,.221,.284,.531,.023)
    trim(iron,right,.56,1.45,.242,.023,.094,.034)
    trim(almond,right,.47,1.62,.237,.166,.064,.016)
    for pos in (.39,.55):
        trim(zinc,right,pos,.61,.087,.039,1.219,.043)
        trim(iron,right,pos,.28,.069,.061,.037,.103)
    trim(zinc,right,.47,2.173,.094,.058,.816,.061)
    for i,z in enumerate((-1.962,-1.301)):
        x = east+.368
        mat = zinc if i else bottle
        m.cyl(mat,(x,.362,z),.215,.724,18,.266)
        for j in range(14):
            angle = j*tau/14
            m.beam(mat,(x+.219*cos(angle),.093,z+.219*sin(angle)),
                   (x+.258*cos(angle),.648,z+.258*sin(angle)),.019,.02)
        m.cyl(tin,(x,.042,z),.225,.039,18)
        m.cyl(iron,(x,.717,z),.274,.036,18)
        m.cyl(mat,(x,.757,z),.289,.071,18,.19)
        m.box(iron,(x,.819,z),(.047,.063,.149))
        for sign in (-1,1):
            m.box(iron,(x,.638,z+sign*.267),(.134,.048,.045))

    # A garden hose wound around a saddle, with its loose end at the tap.
    hose = m.mat("Rubber hose", "#3b7067", .72)
    x = -2.35
    m.box(zinc,(x,1.026,rear+.128),(.255,.075,.271))
    m.box(zinc,(x,1.045,rear+.266),(.26,.143,.032))
    for j in range(4):
        for i in range(16):
            p,q = (i*tau/16,(i+1)*tau/16)
            def coil(t):
                return x+.235*cos(t), .788+.269*sin(t), rear+.071+.046*j+.029*sin(2*t)
            m.beam(hose,coil(p),coil(q),.028)
    m.box(zinc,(x-.568,.791,rear+.116),(.059,.062,.243))
    m.cyl(red,(x-.568,.858,rear+.15),.067,.023,10)
    points = [(x-.568,.796,rear+.221),(x-.57,.418,rear+.205),(x-.465,.311,rear+.19),
              (x-.346,.335,rear+.17),(x-.241,.515,rear+.16),(x-.232,.807,rear+.142)]
    for p,q in zip(points,points[1:]):
        m.beam(hose,p,q,.029)

    # Sunburnt plants beside the steps, outside the footpath.
    def aloe(x,z,scale):
        m.cyl(clay,(x,.151*scale,z),.135*scale,.302*scale,14,.206*scale)
        m.cyl(clay,(x,.296*scale,z),.217*scale,.065*scale,14)
        m.cyl(iron,(x,.332*scale,z),.185*scale,.013*scale,14)
        for i in range(15):
            angle = i*2.40
            reach = rng.uniform(.26,.44)*(1-i/19)
            height = rng.uniform(.21,.36)+.022*i
            def tip(r,y,s=0):
                return (x+scale*(r*cos(angle)-s*sin(angle)), scale*(.337+y),
                        z+scale*(r*sin(angle)+s*cos(angle)))
            a,b = tip(.047,0,-.023),tip(.047,0,.023)
            p,q = tip(reach*.49,height*.72,-.048),tip(reach*.49,height*.72,.048)
            centre = tip(reach*.56,height*.66)
            end = tip(reach,height)
            mat = straw if i in (0,2,7) else leaf
            m.tri(mat,a,p,centre)
            m.tri(mat,b,a,centre)
            m.tri(mat,b,centre,q)
            m.tri(mat,p,end,centre)
            m.tri(mat,centre,end,q)
    aloe(-2.586,-3.612,1.07)
    aloe(-2.15,-3.457,.735)
    aloe(3.008,-3.556,.94)
    aloe(-3.594,4.212,1.22)
