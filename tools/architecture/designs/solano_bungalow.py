"""A low, cross-gabled California bungalow with a sleeping-room bay and a wash porch."""
from math import atan2, ceil, degrees, floor, hypot
from random import Random


TITLE = "Бунгало Solano"
CATEGORY = "Жильё"


def build(m):
    rng = Random(1921)
    sage = [m.mat("Sage lap siding " + str(i), c, .82, finish="wood")
            for i, c in enumerate(("#89906a", "#929873", "#8d946d"))]
    cedar = [m.mat("Oiled gable shake " + str(i), c, .82, finish="wood")
             for i, c in enumerate(("#b18a5c", "#b99266", "#a57f54", "#b58e61"))]
    roof = [m.mat("Smoke-grey roof shake " + str(i), c, .91)
            for i, c in enumerate(("#595a51", "#5b5c53", "#575950", "#606057"))]
    stone = [m.mat("Split fieldstone " + str(i), c, .90, finish="concrete")
             for i, c in enumerate(("#a6987e", "#c5b495", "#af9f85", "#b8aa90"))]
    brick = [m.mat("Kiln clinker " + str(i), c, .84)
             for i, c in enumerate(("#965941", "#ab6c50", "#8a5948", "#784b3e", "#a1654c"))]
    timber = m.mat("Brown-stained Douglas fir", "#664731", .72, finish="wood")
    fir = m.mat("Quarter-sawn porch fir", "#a17b51", .70, finish="wood")
    oak = m.mat("Waxed white oak", "#cfaf79", .61, finish="wood")
    redwood = m.mat("Front door redwood", "#8b5035", .60, finish="wood")
    sash = m.mat("Bottle-green sash", "#3c5143", .62)
    shade = m.mat("Deep joinery shadow", "#363f37", .85)
    glass = m.mat("Sea-grey cylinder glass", "#698f91", .19, .23)
    sky = m.mat("Upper window lights", "#9eb8ad", .20, .17)
    amber = m.mat("Honey art glass", "#dab26e", .30, .11, emission=.055)
    bronze = m.mat("Aged bronze fittings", "#716449", .43, .56)
    lamp = m.mat("Amber mica lamp", "#f0ca85", .36, emission=.32)
    mortar = m.mat("Sandstone mortar", "#817869", .96, finish="concrete")
    brick_joint = m.mat("Clinker lime joints", "#ad9984", .94)
    cap = m.mat("Buff sandstone coping", "#c5b393", .83, finish="concrete")
    clay = m.mat("Fireclay flue tile", "#aa6e51", .81)
    zinc = m.mat("Patinated sheet metal", "#697470", .55, .35)

    deck = .66
    west, east, front, rear = -6.03, 6.05, -2.95, 4.51
    roof_w, roof_e, roof_f, roof_b, ridge_z = -6.78, 6.80, -3.90, 5.46, .78
    porch_x, half, porch_f, bent_z = -1.55, 4.22, -6.20, -5.53
    roof_base, main_pitch, porch_pitch = 3.66, .47, .395
    peak = roof_base + (ridge_z-roof_f)*main_pitch
    porch_peak = roof_base + half*porch_pitch
    valley_run = half*porch_pitch/main_pitch
    plate = peak - main_pitch*(ridge_z-front)
    stack_z0, stack_z1 = 1.10, 2.28

    def main_y(z):
        return peak - main_pitch*abs(z-ridge_z)

    def porch_y(x):
        return porch_peak - porch_pitch*abs(x-porch_x)

    def box(mat, x0, x1, y0, y1, z0, z1):
        m.box(mat, ((x0+x1)/2, (y0+y1)/2, (z0+z1)/2), (x1-x0, y1-y0, z1-z0))

    def facade(x, z, tx, tz):
        length = hypot(tx, tz)
        return x, z, tx/length, tz/length, -degrees(atan2(tz, tx))

    def point(f, u, y, d):
        x, z, tx, tz, _ = f
        return x+tx*u+tz*d, y, z+tz*u-tx*d

    def trim(mat, f, u, y, d, w, h, depth):
        m.box(mat, point(f, u, y, d), (w, h, depth), f[4])

    def panel(mat, f, outline, d):
        points = [point(f, u, y, d) for u, y in outline]
        for i in range(1, len(points)-1):
            m.tri(mat, points[0], points[i], points[i+1])

    ff, ef = facade(0, front, 1, 0), facade(east, 0, 0, 1)
    bf, wf = facade(0, rear, -1, 0), facade(west, 0, 0, -1)

    def wall(f, a, b, openings):
        heights = sorted({deck, plate, *(y for left, right, sill, head in openings for y in (sill, head))})
        for low, high in zip(heights, heights[1:]):
            cuts = sorted((l, r) for l, r, sill, head in openings if sill <= low and head >= high)
            left = a
            for right, next_left in cuts + [(b, b)]:
                if right > left:
                    u, w = (left+right)/2, right-left
                    trim(shade, f, u, (low+high)/2, -.094, w, high-low, .184)
                    for j in range(floor((low-deck)/.197), ceil((high-deck)/.197)):
                        foot = deck+j*.197
                        lo, hi = max(foot, low), min(foot+.197, high)
                        if hi-lo < .0001:
                            continue
                        dl, dh = (.048-.037*(y-foot)/.197 for y in (lo, hi))
                        mat = sage[j % 3]
                        m.quad(mat, point(f,left,lo,dl), point(f,left,hi,dh),
                               point(f,right,hi,dh), point(f,right,lo,dl))
                        if abs(lo-foot) < .0001:
                            m.quad(mat, point(f,left,lo,0), point(f,left,lo,dl),
                                   point(f,right,lo,dl), point(f,right,lo,0))
                left = next_left

    def window(f, a, b, sill, head, bays, art=False):
        w, h, u = b-a, head-sill, (a+b)/2
        rail = head-min(.47, h*.32)
        for just in (a, b):
            trim(timber, f, just, (sill+head)/2, .025, .132, h+.16, .225)
            trim(oak, f, just, (sill+head)/2, .096, .071, h+.06, .048)
        trim(timber, f, u, head+.041, .046, w+.206, .145, .232)
        trim(oak, f, u, head+.102, .084, w+.26, .044, .24)
        trim(fir, f, u, sill-.061, .041, w+.12, .144, .17)
        trim(oak, f, u, sill+.008, .076, w+.24, .085, .285)
        for i in range(bays):
            x = a+(i+.5)*w/bays
            width = w/bays
            trim(glass, f, x, (sill+rail)/2, -.095, width-.045, rail-sill, .044)
            trim(sky, f, x, (rail+head)/2, -.095, width-.045, head-rail, .044)
            for side in (-1, 1):
                q = x+side*width*.307
                trim(oak, f, q, (rail+head)/2, -.052, .027, head-rail-.01, .043)
                if art:
                    tip = q+side*width*.08
                    trim(amber, f, tip, head-.137, -.068, width*.137, .110, .023)
            if art:
                trim(oak, f, x, head-.194, -.051, width-.062, .026, .045)
        for i in range(bays+1):
            trim(sash, f, a+i*w/bays, (sill+head)/2, -.029,
                 .081 if 0 < i < bays else .065, h+.018, .125)
        for y, thick in ((sill+.056,.065), (rail,.073), (head-.036,.064)):
            trim(sash, f, u, y, -.027, w-.019, thick, .126)

    def frustum(mat, lower, upper, y0, y1):
        def ring(b, y):
            l, r, f, back = b
            return [(l,y,f), (r,y,f), (r,y,back), (l,y,back)]
        low, high = ring(lower, y0), ring(upper, y1)
        m.quad(mat, *low)
        m.quad(mat, *reversed(high))
        for i in range(4):
            j = (i+1) % 4
            m.quad(mat, low[i], high[i], high[j], low[j])
        return low, high

    def masonry(lower, upper, y0, y1, joint, palette, rise, length, sides):
        # Individual units follow the taper. Recessed mortar shows between their returns.
        low, high = frustum(joint, lower, upper, y0, y1)
        count = round((y1-y0)/rise)
        for i in sides:
            j = (i+1) % 4
            nx, nz = ((0,-1), (1,0), (0,1), (-1,0))[i]
            def at(u, y, relief):
                t = (y-y0)/(y1-y0)
                a = tuple(p+(q-p)*t for p, q in zip(low[i], high[i]))
                b = tuple(p+(q-p)*t for p, q in zip(low[j], high[j]))
                return a[0]+u*(b[0]-a[0])+nx*relief, y, a[2]+u*(b[2]-a[2])+nz*relief
            for row in range(count):
                bottom = y0+(y1-y0)*row/count+.008
                top = y0+(y1-y0)*(row+1)/count-.008
                a, b = at(0, (bottom+top)/2, 0), at(1, (bottom+top)/2, 0)
                span = hypot(b[0]-a[0], b[2]-a[2])
                n = max(1, round(span/length))
                cuts = [0]+[(k+.47*(row % 2))/n for k in range(n+1)
                            if .04 < (k+.47*(row % 2))/n < .96]+[1]
                for start, end in zip(cuts, cuts[1:]):
                    l, r = start+.008/span, end-.008/span
                    d = rng.choice((.005, .006, .008, .010, .031))
                    mat = rng.choice(palette)
                    p, q, s, t = at(l,bottom,d), at(l,top,d), at(r,top,d), at(r,bottom,d)
                    m.quad(mat, p, q, s, t)
                    if d > .025:
                        m.quad(mat, at(l,top,0), at(r,top,0), s, q)
                        m.quad(mat, q, p, at(l,bottom,0), at(l,top,0))
                        m.quad(mat, t, s, at(r,top,0), at(r,bottom,0))

    def centered(x, z, w, d):
        return x-w/2, x+w/2, z-d/2, z+d/2

    # Crawlspace sill and genuine openings in the wall behind the porch and bay.
    box(mortar, west+.025,east-.025,0,deck-.10,front+.025,rear-.025)
    box(timber, west-.044,east+.044,deck-.10,deck,front-.044,rear+.044)
    front_window = (-4.89, -1.63, 1.40, 3.02)
    front_door = (-.52, 1.29, deck, 2.93)
    bay_cut = (2.91, 5.79, 1.035, 3.14)
    east_windows = [(-2.41, -.16, 1.42, 3.02), (2.91, 4.13, 1.62, 3.02)]
    west_windows = [(-3.87, -1.87, 1.50, 3.02), (-.70, 2.11, 1.40, 3.02)]
    rear_windows = [(-1.59, -.15, 1.88, 3.04), (2.04, 4.91, 1.42, 3.02)]
    service_door = (-5.18, -4.13, deck, 2.91)
    wall(ff, west, east, [front_window, front_door, bay_cut])
    wall(ef, front, rear, east_windows)
    wall(wf, -rear, -front, west_windows)
    wall(bf, -east, -west, [service_door]+rear_windows)
    window(ff, *front_window, 3, True)
    for f, windows in ((ef,east_windows),(wf,west_windows),(bf,rear_windows)):
        for w in windows:
            window(f, *w, 2 if w[1]-w[0] > 1.35 else 1)
    for x in (west, east):
        for z in (front, rear):
            m.box(timber, (x,(deck+plate)/2,z), (.147,plate-deck,.15))
    for f, coordinates in ((wf,(-2.86,1.21)), (ef,(-1.43,3.50)), (ff,(4.26,)), (bf,(1.18,4.76))):
        for u in coordinates:
            trim(shade, f, u, .29, .004, .53, .232, .055)
            for j in (-1,0,1):
                trim(bronze, f, u, .29+j*.063, .040, .475, .029, .054)

    # The canted window seat has glass in all three faces and a bracketed sill.
    bay = [(2.84,front+.026),(3.34,-3.56),(5.37,-3.56),(5.86,front+.026)]
    m.prism(timber, bay, 1.00, 1.40)
    m.prism(fir, bay, 3.005, 3.175)
    for i, (a,b) in enumerate(zip(bay,bay[1:])):
        tx, tz = b[0]-a[0], b[1]-a[1]
        width = hypot(tx,tz)
        f = facade(*a, tx, tz)
        trim(sage[1], f, width/2, 1.22, .022, width-.09, .241, .045)
        window(f, .063, width-.063, 1.426, 3.008, 1, i==1)
        trim(timber, f, width/2, 1.015, .048, width+.03, .115, .181)
    bay_lid = [(2.72,front+.07),(3.25,-3.74),(5.46,-3.74),(5.98,front+.07)]
    def bay_h(z):
        return 3.23+(z+3.74)*.34
    lid = [(x,bay_h(z),z) for x,z in bay_lid]
    for p,q in zip(lid,lid[1:]+lid[:1]):
        m.quad(zinc, p, q, (q[0],q[1]-.073,q[2]), (p[0],p[1]-.073,p[2]))
    m.quad(zinc, *reversed(lid))
    m.quad(fir, *((x,y-.073,z) for x,y,z in lid))
    for x in (3.47, 5.24):
        m.beam(timber, (x,.73,front-.03), (x,1.03,-3.48), .12, .15)

    # A deck four risers above grade, with the opening in the rail aligned to the latch.
    porch_left, porch_right, lip = -5.43, 2.32, -5.84
    box(mortar, porch_left+.07,porch_right-.07,0,deck-.13,lip+.07,front)
    box(timber, porch_left,porch_right,deck-.17,deck-.064,lip,front+.02)
    for i in range(20):
        z0, z1 = lip+i*(front-lip)/20, lip+(i+1)*(front-lip)/20
        box(fir, porch_left,porch_right,deck-.064,deck,z0+.003,z1-.003)
    for i in range(3):
        z, h = lip-(2.5-i)*.326, deck*(i+1)/4
        box(mortar, -.609,1.43,0,h-.039,z-.165,z+.164)
        box(cap, -.65,1.47,h-.039,h,z-.190,z+.165)
    for x in (porch_x-3.47, porch_x+3.47):
        base, neck = centered(x,bent_z,1.00,.96), centered(x,bent_z,.721,.693)
        frustum(cap, centered(x,bent_z,1.10,1.05), base, .055, .23)
        masonry(base, neck, .23, 1.77, mortar, stone, .222, .37, range(4))
        m.box(cap, (x,1.813,bent_z), (.828,.10,.80))
        m.box(timber, (x,1.908,bent_z), (.548,.127,.533))
        frustum(fir, centered(x,bent_z,.46,.445), centered(x,bent_z,.31,.31), 1.96, 3.22)
        m.box(oak, (x,3.215,bent_z), (.428,.087,.44))
        m.box(timber, (x,3.296,bent_z), (.581,.116,.52))
        for s in (-1,1):
            m.beam(timber, (x,2.95,bent_z), (x+s*.46,3.37,bent_z), .12,.147)
        m.beam(timber, (x,2.90,bent_z+.025), (x,3.36,bent_z+.53), .13,.143)
    m.box(timber, (porch_x,3.445,bent_z), (7.68,.255,.32))
    m.box(fir, (porch_x,3.506,bent_z-.169), (7.76,.086,.057))
    for x in (porch_left+.32, porch_right-.32):
        box(timber, x-.095,x+.095,3.31,3.52,bent_z,front+.03)
    for i in range(28):
        x0 = porch_left+.20+i*7.33/28
        box(fir, x0,x0+7.33/28-.006,3.465,3.53,bent_z+.13,front+.012)

    def rail(a, b):
        dx, dz = b[0]-a[0], b[1]-a[1]
        length = hypot(dx,dz)
        for y,w,h,mat in ((.85,.092,.10,timber),(1.376,.123,.07,timber),(1.431,.178,.060,oak)):
            m.beam(mat, (a[0],y,a[1]), (b[0],y,b[1]), w,h)
        pairs = round(length/.38)
        for i in range(pairs):
            for offset in (-.062,.062):
                t = (i+.5)/pairs+offset/length
                m.box(fir, (a[0]+t*dx,1.107,a[1]+t*dz), (.076,.452,.057), -degrees(atan2(dz,dx)))
    rail((porch_x-3.47,bent_z),(-.78,bent_z))
    m.box(timber, (-.79,1.087,bent_z), (.157,.85,.153))
    m.box(oak, (-.79,1.505,bent_z), (.198,.072,.191))
    for x in (porch_x-3.47, porch_x+3.47):
        rail((x,bent_z),(x,front-.047))

    # Entry ensemble: a three-light door, paired amber sidelights, dentil shelf and bell.
    f = ff
    a,b,lo,hi = front_door
    u=(a+b)/2
    trim(redwood, f, u, (lo+hi)/2, -.105, 1.108, hi-lo-.026, .094)
    for side in (-1,1):
        middle = u+side*.721
        trim(sash, f, middle, (lo+hi)/2, -.082, .305, hi-lo, .115)
        trim(sky, f, middle, 2.12, -.018, .196, 1.15, .043)
        panel(amber, f, [(middle-.087,2.18),(middle,2.40),(middle+.087,2.18),(middle,1.96)], .009)
        for rail_y in (1.72,2.54):
            trim(oak, f, middle, rail_y, .017, .20,.030,.037)
        trim(timber, f, u+side*.566, (lo+hi)/2, .016, .096, hi-lo+.023, .204)
        trim(timber, f, u+side*.912, (lo+hi)/2, .034, .137, hi-lo+.104, .224)
    trim(timber, f, u, hi+.043, .048, b-a+.20,.158,.24)
    trim(oak, f, u, hi+.115, .078, b-a+.28,.048,.259)
    trim(amber, f, u, 2.469, -.039, .816,.542,.048)
    for j in (-1,0,1):
        trim(sky, f, u+j*.265, 2.458, -.006, .232,.443,.026)
        trim(redwood, f, u+j*.276, 1.395, -.036, .230,.91,.06)
    trim(oak, f, u, 2.142, .023, .966,.081,.19)
    for off in (-.331,0,.331):
        trim(fir, f, u+off, 2.057, -.006, .080,.107,.099)
    trim(bronze, f, u+.434, 1.632, -.024, .077,.235,.092)
    trim(bronze, f, u+.402, 1.605, .042, .118,.048,.088)
    trim(bronze, f, u, deck+.018, .085, 1.141,.036,.34)
    trim(shade, f, 1.55, 1.997, .059, .158,.229,.08)
    trim(bronze, f, 1.55, 1.985, .115, .067,.079,.049)
    trim(sash, f, -.923, 2.197, .071, .346,.199,.092)
    m.sign("48", point(f,-.923,2.197,.121), .240,.132, color="#e5c992")
    trim(timber, f, 1.64, 2.515, .071, .156,.321,.135)
    trim(bronze, f, 1.64, 2.536, .201, .070,.069,.28)
    trim(lamp, f, 1.64, 2.390, .341, .198,.256,.181)
    for y in (2.245,2.533):
        trim(bronze, f, 1.64, y, .341, .258,.052,.222)
    for off in (-.094,.094):
        trim(bronze, f, 1.64+off, 2.397, .444, .024,.270,.033)

    # The hung seat rocks clear of the board siding and the front handrail.
    seat_x, seat_z = -3.26, -3.81
    for i in range(4):
        m.box(fir, (seat_x,1.104,seat_z-.22+i*.147), (1.89,.083,.132))
    for i in range(4):
        m.box(fir, (seat_x,1.218+i*.107,seat_z+.214+i*.023), (1.83,.078,.073))
    for side in (-1,1):
        x=seat_x+side*.88
        m.beam(timber, (x,1.068,seat_z+.167), (x,1.613,seat_z+.290), .066,.066)
        m.box(timber, (x,1.255,seat_z-.166), (.074,.291,.073))
        m.box(oak, (x,1.41,seat_z), (.107,.068,.59))
        anchor=(x,2.075,seat_z+.015)
        for z in (seat_z-.22,seat_z+.225):
            m.beam(bronze, (x,1.12,z), anchor, .021,.022)
        m.beam(bronze, anchor, (x,3.463,seat_z+.015), .025,.025)

    # Tapered exterior firebox narrows twice before the stack pierces the east verge.
    shoe=(east-.10,7.23,.51,2.87)
    stack=(east-.082,6.97,stack_z0,stack_z1)
    frustum(cap, (east-.13,7.31,.43,2.95), shoe, 0,.22)
    masonry(shoe, shoe, .22,2.34, brick_joint,brick,.112,.274,(0,1,2))
    masonry(shoe, stack, 2.34,3.48, brick_joint,brick,.112,.274,(0,1,2))
    masonry(stack, stack, 3.48,5.05, brick_joint,brick,.112,.274,(0,1,2))
    masonry(stack, stack, 5.05,6.53, brick_joint,brick,.112,.274,range(4))
    for y,wh,hh,mat in ((6.49,.045,.086,brick[3]),(6.57,.087,.095,brick[1]),(6.67,.113,.108,cap)):
        box(mat, stack[0]-wh,stack[1]+wh,y,y+hh,stack_z0-wh,stack_z1+wh)
    for z in (1.40,1.99):
        x=(stack[0]+stack[1])/2
        box(shade,x-.124,x+.124,6.776,6.786,z-.116,z+.116)
        for side in (-1,1):
            box(clay,x+side*.146-.033,x+side*.146+.033,6.774,6.986,z-.174,z+.174)
            box(clay,x-.113,x+.113,6.774,6.986,z+side*.142-.032,z+side*.142+.032)

    def gable(f, center, width, foot, apex, pitch):
        courses = ceil((apex-foot)/.202)
        def reach(y):
            return min(width, max(0, (apex-y)/pitch))
        for j in range(courses):
            low, high = foot+j*.202, min(foot+(j+1)*.202, apex)
            l, h = reach(low), reach(high)
            panel(timber, f, [(center-l,low),(center-h,high),(center+h,high),(center+l,low)], -.009)
            for k in range(floor((-l-.24)/.256), ceil((l+.24)/.256)):
                a = (k+(j%2)*.5)*.256+.003
                b = a+.248
                # Sample the shake head and foot separately where they meet the rake.
                al, bl = max(-l,a), min(l,b)
                if bl-al < .0001:
                    continue
                ah, bh = max(-h,a), min(h,b)
                mat = cedar[(j*7+k*11+k//3) % len(cedar)]
                if bh >= ah:
                    p,q=point(f,center+al,low,.039), point(f,center+bl,low,.039)
                    s,t=point(f,center+ah,high,.014), point(f,center+bh,high,.014)
                    m.tri(mat,p,s,t)
                    m.tri(mat,p,t,q)
                else:
                    nearest = al if al>0 else bl
                    y=max(low,min(high,apex-pitch*abs(nearest)))
                    m.tri(mat,point(f,center+al,low,.039),point(f,center+nearest,y,.026),
                          point(f,center+bl,low,.039))
                m.quad(mat,point(f,center+al,low,0),point(f,center+al,low,.039),
                       point(f,center+bl,low,.039),point(f,center+bl,low,0))

    porch_face = facade(0,bent_z-.10,1,0)
    gable(porch_face,porch_x,3.64,3.485,porch_peak,porch_pitch)
    gable(ef,ridge_z,(rear-front)/2,plate,peak,main_pitch)
    gable(wf,-ridge_z,(rear-front)/2,plate,peak,main_pitch)
    for f, u, y, width in ((porch_face,porch_x,4.56,1.40),(ef,ridge_z-.39,4.70,.81),
                            (wf,-ridge_z,4.74,1.25)):
        trim(timber,f,u,y,.064,width+.177,.496,.143)
        trim(shade,f,u,y,.141,width,.365,.059)
        for i in range(4):
            trim(fir,f,u,y-.135+i*.090,.178,width-.046,.043,.082)
        for offset in (-width*.25,width*.25):
            trim(oak,f,u+offset,y,.215,.041,.366,.046)
        trim(oak,f,u,y-.24,.11,width+.228,.061,.161)
    for x in (porch_x-3.52,porch_x-1.83,porch_x,porch_x+1.83,porch_x+3.52):
        y=porch_y(x)-.161
        box(timber,x-.106,x+.106,y-.105,y+.105,porch_f-.095,bent_z+.20)
        m.beam(fir,(x,y-.35,bent_z-.105),(x,y-.069,porch_f+.20),.112,.105)

    # Stitched roof planes meet on a pair of physical valleys. Only the exposed
    # shingle heads are modelled; their butts lap over the next course.
    def top_ring(points):
        area = sum(p[0]*q[2]-q[0]*p[2] for p,q in zip(points,points[1:]+points[:1]))
        return points[::-1] if area > 0 else points

    def fan(mat, ring):
        for i in range(1,len(ring)-1):
            m.tri(mat,ring[0],ring[i],ring[i+1])

    def clip(poly, bound, keep_right):
        result=[]
        for a,b in zip(poly,poly[1:]+poly[:1]):
            inside_a = a[0]>=bound if keep_right else a[0]<=bound
            inside_b = b[0]>=bound if keep_right else b[0]<=bound
            if inside_a != inside_b:
                t=(bound-a[0])/(b[0]-a[0])
                result.append((bound,a[1]+t*(b[1]-a[1])))
            if inside_b:
                result.append(b)
        return result

    def roof_patch(at, v0, v1, left0, right0, left1, right1):
        outline=[(left0,v0),(right0,v0),(right1,v1),(left1,v1)]
        base=top_ring([at(u,v,0) for u,v in outline])
        fan(fir,base[::-1])
        fan(shade,[(x,y+.096,z) for x,y,z in base])
        course, tab=.284,.432
        for row in range(floor(v0/course),ceil(v1/course)):
            lo,hi=max(row*course,v0),min((row+1)*course,v1)
            if hi-lo < .0001:
                continue
            def extents(v):
                t=(v-v0)/(v1-v0)
                return left0+(left1-left0)*t,right0+(right1-right0)*t
            a,b=extents(lo)
            c,d=extents(hi)
            shift=(row%2)*tab*.51
            if abs(lo-row*course)<.0001 and b-a>.0001:
                # The course shares a narrow strip of exposed end grain between its tab cuts.
                low_a,low_b=at(a,lo,.096),at(b,lo,.096)
                top_a,top_b=at(a,lo,.119),at(b,lo,.119)
                inward=at(a,lo+.01,.096)
                if (low_b[0]-low_a[0])*(inward[2]-low_a[2]) > (low_b[2]-low_a[2])*(inward[0]-low_a[0]):
                    m.quad(roof[2],low_a,top_a,top_b,low_b)
                else:
                    m.quad(roof[2],low_b,top_b,top_a,low_a)
            for j in range(floor((min(a,c)-shift)/tab),ceil((max(b,d)-shift)/tab)):
                left=j*tab+shift+.004
                poly=clip([(a,lo),(b,lo),(d,hi),(c,hi)],left,True)
                poly=clip(poly,left+tab-.008,False)
                if len(poly)<3:
                    continue
                verts=top_ring([at(u,v,.101+.018*(1-(v-row*course)/course)) for u,v in poly])
                mat=roof[(j*7+row*11+j//4) % len(roof)]
                fan(mat,verts)

    main_front=lambda u,v,h: (u,roof_base+v*main_pitch+h,roof_f+v)
    main_back=lambda u,v,h: (u,roof_base+v*main_pitch+h,roof_b-v)
    left_e, right_e=porch_x-half,porch_x+half
    porch_w=lambda u,v,h: (left_e+v,roof_base+v*porch_pitch+h,u)
    porch_e=lambda u,v,h: (right_e-v,roof_base+v*porch_pitch+h,u)
    roof_patch(main_front,0,valley_run,roof_w,left_e,roof_w,porch_x)
    roof_patch(main_front,0,valley_run,right_e,roof_e,porch_x,roof_e)
    roof_patch(main_front,valley_run,ridge_z-roof_f,roof_w,roof_e,roof_w,roof_e)
    z1,z0=roof_b-(stack_z1+.045),roof_b-(stack_z0-.045)
    for v0,v1,r in ((0,z1,roof_e),(z1,z0,stack[0]-.028),(z0,roof_b-ridge_z,roof_e)):
        roof_patch(main_back,v0,v1,roof_w,r,roof_w,r)
    for at in (porch_w,porch_e):
        roof_patch(at,0,half,porch_f,roof_f,porch_f,roof_f+valley_run)
    def board(a,b,mat=timber,w=.114,h=.161):
        m.beam(mat,a,b,w,h)

    for z, spans in ((roof_f,[(roof_w,left_e),(right_e,roof_e)]),(roof_b,[(roof_w,roof_e)])):
        for a,b in spans:
            board((a,main_y(z)+.014,z),(b,main_y(z)+.014,z))
    for x in (roof_w,roof_e):
        spans=[(roof_f,ridge_z),(ridge_z,roof_b)]
        if x == roof_e:
            spans=[(roof_f,ridge_z),(ridge_z,stack_z0-.035),(stack_z1+.035,roof_b)]
        for a,b in spans:
            board((x,main_y(a)+.002,a),(x,main_y(b)+.002,b),timber,.143,.232)
            board((x,main_y(a)+.071,a),(x,main_y(b)+.071,b),oak,.167,.065)
    for x in (left_e,right_e):
        board((x,roof_base+.01,porch_f),(x,roof_base+.01,roof_f))
        board((x,roof_base+.005,porch_f),(porch_x,porch_peak+.005,porch_f),timber,.146,.248)
        board((x,roof_base+.072,porch_f-.023),(porch_x,porch_peak+.072,porch_f-.023),oak,.168,.064)
        board((x,roof_base+.123,roof_f),(porch_x,porch_peak+.123,roof_f+valley_run),zinc,.125,.027)
    board((roof_w,peak+.116,ridge_z),(roof_e,peak+.116,ridge_z),roof[2],.173,.119)
    board((porch_x,porch_peak+.119,porch_f-.069),(porch_x,porch_peak+.119,roof_f+valley_run),roof[2],.163,.106)
    for i in range(26):
        x=roof_w+.12+i*(roof_e-roof_w-.24)/25
        for z, inward in ((roof_f,1),(roof_b,-1)):
            if z==roof_f and left_e-.095<x<right_e+.095:
                continue
            board((x,main_y(z)-.162,z-inward*.092),
                  (x,main_y(z+inward*1.08)-.122,z+inward*1.08),fir,.112,.163)
    for i in range(5):
        z=porch_f+.20+i*.485
        for x, inward in ((left_e,1),(right_e,-1)):
            board((x-inward*.095,roof_base-.152,z),(x+inward*.80,porch_y(x+inward*.80)-.112,z),fir,.116,.166)
    for z in (stack_z0-.033,stack_z1+.033):
        board((stack[0]-.077,main_y(z)+.145,z),(roof_e+.012,main_y(z)+.145,z),zinc,.135,.118)
    board((stack[0]-.045,main_y(stack_z0)+.16,stack_z0),
          (stack[0]-.045,main_y(stack_z1)+.16,stack_z1),zinc,.126,.115)

    # Wash porch: low metal roof, vented screen, utility basin and a second stair.
    sx0,sx1,sz=2.49,5.91,6.41
    box(mortar,sx0+.055,sx1-.055,0,deck-.13,rear,sz-.045)
    box(fir,sx0,sx1,deck-.13,deck,rear-.010,sz)
    for i in range(3):
        z,h=sz+(2.5-i)*.305,deck*(i+1)/4
        box(cap,4.02,5.30,0,h,z-.154,z+.166)
    trim(sash,bf,-4.655,(deck+2.91)/2,-.067,.99,2.242,.105)
    trim(sky,bf,-4.655,2.244,.002,.711,.871,.056)
    for dx in (-.203,.203):
        trim(fir,bf,-4.655+dx,2.247,.048,.032,.842,.052)
    for y in (1.978,2.504):
        trim(fir,bf,-4.655,y,.048,.703,.038,.053)
    for u in (-5.18,-4.13):
        trim(oak,bf,u,1.797,.036,.112,2.34,.174)
    trim(oak,bf,-4.655,2.945,.042,1.22,.117,.18)
    trim(bronze,bf,-4.264,1.616,.035,.065,.132,.095)
    trim(bronze,bf,-4.655,deck+.022,.093,1.052,.044,.251)
    for x in (sx0+.105,sx1-.105):
        box(timber,x-.075,x+.075,deck,2.919,sz-.173,sz-.027)
    m.box(timber,((sx0+sx1)/2,2.955,sz-.10),(sx1-sx0,.176,.175))
    for z in (rear+.126,sz-.101):
        m.box(fir,(sx1-.085,1.955,z),(.14,2.51,.136))
    for j in range(12):
        y=1.069+j*.151
        box(sage[j%3],sx1-.12,sx1-.038,y,y+.083,rear+.122,sz-.091)
    sx=sx0+.50
    for z in (rear+.296,rear+1.12):
        m.box(timber,(sx,1.007,z),(.13,.70,.14))
    m.box(zinc,(sx,1.370,rear+.71),(.651,.118,1.21))
    m.box(shade,(sx,1.436,rear+.71),(.483,.022,.724))
    for side in (-1,1):
        m.box(zinc,(sx+side*.275,1.494,rear+.71),(.07,.163,.94))
        m.box(zinc,(sx,1.494,rear+.71+side*.437),(.50,.163,.066))
    board((sx-.225,1.535,rear+.21),(sx-.225,1.783,rear+.21),bronze,.032,.032)
    board((sx-.225,1.78,rear+.21),(sx-.225,1.78,rear+.40),bronze,.032,.032)
    def wash_y(z):
        return 3.644-(z-rear)*.288
    zf,zb=rear-.09,sz+.32
    wash=top_ring([(x,wash_y(z),z) for x,z in ((sx0-.28,zf),(sx1+.28,zf),(sx1+.28,zb),(sx0-.28,zb))])
    fan(zinc,wash)
    under=[(x,y-.113,z) for x,y,z in wash]
    fan(fir,under[::-1])
    for i in range(4):
        j=(i+1)%4
        m.quad(timber,wash[i],under[i],under[j],wash[j])
    for i in range(8):
        x=sx0-.20+i*.547
        board((x,wash_y(zf)+.020,zf),(x,wash_y(zb)+.020,zb),zinc,.030,.038)
