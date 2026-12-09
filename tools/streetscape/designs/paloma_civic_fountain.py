"""Paloma. Three cast-bronze spillways unfold above a tiled public fountain."""

from math import atan2, cos, degrees, exp, hypot, pi, radians, sin, sqrt, tau

from architecture.geometry import cross, normalized, polygon, subtract


TITLE = "Фонтан Paloma"
CATEGORY = "Скамьи и отдых"

OUTSIDE = 2.48
INSIDE = 1.97
SEAT = .465
WATER = .307
SOCKET = .435
# Heading, reach, height above the socket, half-width, twist of each casting.
SPILLS = ((174, 1.02, 1.28, .37, 17), (41, 1.09, .88, .37, -14),
          (291, .94, .64, .32, 13))


def _radial(angle, radius, y):
    return radius * cos(angle), y, radius * sin(angle)


def _turn(m, section, divisions, start=0, stop=tau, ends=None):
    """Turn a radial section outward from the underside, over the lip and back in."""
    angles = [start + (stop-start)*i/divisions for i in range(divisions+1)]
    if start == 0 and stop == tau:
        angles[-1] = angles[0]
    rings = [[_radial(a, r, y) for r, y, _ in section] for a in angles]
    for a, b in zip(rings, rings[1:]):
        for i, (_, _, material) in enumerate(section[:-1]):
            m.quad(material, a[i], a[i+1], b[i+1], b[i])
    if ends:
        # The coping cross section is convex. Omit the repeated closing vertex.
        for i in range(1, len(section)-2):
            m.tri(ends, rings[0][i+1], rings[0][i], rings[0][0])
            m.tri(ends, rings[-1][0], rings[-1][i], rings[-1][i+1])


def _stonework(m, limestone, mortar, glazes):
    _turn(m, ((2.315, 0, mortar), (2.35, .026, mortar),
              (2.35, .065, limestone), (2.378, .078, mortar), (2.378, .298, mortar),
              (2.406, .314, mortar), (2.406, .331, mortar), (INSIDE+.018, .331, glazes[0]),
              (INSIDE+.018, .118, mortar)), 48)
    for i in range(48):
        m.tri(mortar, (0, 0, 0), _radial(i*tau/48, 2.315, 0), _radial((i+1)*tau/48, 2.315, 0))

    # Two courses of handmade tiles. A stepped sea-green chevron repeats around
    # the drum. The exposed mortar in the joints is set behind the glazed faces.
    for course in range(2):
        y = .080 + course*.110
        for i in range(56):
            a = tau*(i + course*.5)/56
            start, end = a+.0021, a+tau/56-.0021
            tile = (i + course) % 7
            glaze = glazes[2 if tile in (2, 3) else 0 if tile in (0, 5) else 1]
            m.quad(glaze, _radial(start, 2.388, y), _radial(start, 2.388, y+.105),
                   _radial(end, 2.388, y+.105), _radial(end, 2.388, y))

    coping = ((INSIDE+.028, .315, limestone), (OUTSIDE-.041, .315, limestone),
              (OUTSIDE-.008, .333, limestone), (OUTSIDE, .420, limestone),
              (OUTSIDE-.008, .445, limestone), (OUTSIDE-.030, SEAT, limestone),
              (INSIDE+.035, SEAT, limestone), (INSIDE+.010, .451, limestone),
              (INSIDE, .429, limestone), (INSIDE, .337, limestone),
              (INSIDE+.028, .315, limestone))
    for i in range(12):
        angle = tau*(i+.5)/12
        _turn(m, coping, 4, angle-pi/12+.0023, angle+pi/12-.0023, ends=limestone)


def _basin_floor(m, mortar, glazes):
    def level(r):
        return .110 + .012*r

    # The floor pitches towards the return. The pale radial paving can be seen
    # through the water even when the surface has no direct sun to reflect.
    _turn(m, ((2.01, level(2.01)-.005, mortar), (.40, level(.40)-.005, mortar)), 48)
    for row, (inner, outer, count) in enumerate(((.43, .965, 24), (.972, 1.475, 32),
                                                 (1.482, 2.00, 40))):
        for i in range(count):
            a = tau*(i+row*.5)/count
            start, end = a+.0025, a+tau/count-.0025
            color = glazes[1] if (i+row) % 8 == 3 else glazes[2]
            m.quad(color, _radial(start, outer, level(outer)), _radial(start, inner, level(inner)),
                   _radial(end, inner, level(inner)), _radial(end, outer, level(outer)))


def _intake(m, patina, bronze, limestone):
    # A bronze grate straddles the water line. Between its inclined radial
    # bridges one sees the darker, recessed wall of the pump sump.
    _turn(m, ((.48, .105, limestone), (.573, .133, limestone), (.565, .205, limestone),
              (.548, .225, bronze), (.520, .236, patina), (.468, .235, patina),
              (.350, .355, patina), (.350, .399, patina)), 24)
    _turn(m, ((.538, .225, bronze), (.542, .239, bronze), (.518, .264, patina)), 24)
    _turn(m, ((.395, .376, bronze), (.375, .397, bronze), (.357, .402, patina),
              (.357, .426, bronze), (.344, SOCKET, bronze)), 24)
    for i in range(24):
        angle = i*tau/24
        m.tri(bronze, (0, SOCKET, 0), _radial(angle+tau/24, .344, SOCKET), _radial(angle, .344, SOCKET))
        half = .028
        section = ((.523, .239, patina), (.524, .262, bronze), (.391, .381, bronze),
                   (.386, .361, patina), (.523, .239, patina))
        _turn(m, section, 1, angle-half, angle+half, ends=patina)


# The invert rises steeply from the socket, then falls gently to the narrowed
# pouring lip. The two sides of the casting have different freeboard.
_STATIONS = ((.072, -.035, .27, .046), (.14, .28, .31, .057), (.245, .60, .51, .082),
             (.37, .82, .81, .137), (.51, .945, 1, .185), (.64, 1, 1.06, .201),
             (.78, .978, .90, .152), (.90, .953, .62, .096), (1, .912, .37, .047))


def _offset(point, axis, distance):
    return tuple(value + direction*distance for value, direction in zip(point, axis))


def _spill_sections(spill):
    heading, reach, height, half_width, twist = spill
    angles = [radians(heading + twist*t*t) for t, _, _, _ in _STATIONS]
    path = [_radial(angle, reach*t, SOCKET+height*h)
            for angle, (t, h, _, _) in zip(angles, _STATIONS)]
    sections = []
    for i, ((reach_fraction, _, w, rise), point, angle) in enumerate(zip(_STATIONS, path, angles)):
        tangent = normalized(subtract(path[min(i+1, len(path)-1)], path[max(0, i-1)]))
        up = normalized(cross((-sin(angle), 0, cos(angle)), tangent))
        across = cross(tangent, up)
        width = half_width*w
        rise *= half_width/.37
        left, right = 1.22*rise, .71*rise
        depth = .060 + .27*width

        def underside(u):
            edge = right if u > 0 else left
            return -depth + (depth+edge-.038)*(abs(u)/.96)**1.68

        # Two raised swages branch from the keel and follow each cantilever.
        # The higher, swept wing ends beyond the open notch that pours.
        rib = .22 + .49*reach_fraction
        fairing = .14*reach_fraction**2 * half_width/.37
        profile = ((-1, left), (-.94, left+.012), (-.62, .29*left), (-.32, 0),
                   (.32, 0), (.62, .29*right), (.94, right+.012), (1, right),
                   (.96, right-.034), (rib+.050, underside(rib+.050)),
                   (rib+.009, underside(rib)-.012), (rib-.018, underside(rib)-.014),
                   (rib-.058, underside(rib-.058)), (.075, -depth+.008), (0, -depth-.008),
                   (-.075, -depth+.008), (-rib+.058, underside(-rib+.058)),
                   (-rib+.018, underside(-rib)-.014), (-rib-.009, underside(-rib)-.012),
                   (-rib-.05, underside(-rib-.05)), (-.96, left-.034))
        rim = []
        for u, v in profile:
            p = _offset(_offset(point, across, u*width), up, v)
            rim.append(_offset(p, tangent, fairing*(max(-u, 0)**2-.58*max(u, 0)**2)))
        sections.append((point, across, up, width, rim))
    return sections


def _casting(m, sections, patina, bronze):
    rims = [row[-1] for row in sections]
    for i in range(len(rims[0])):
        j = (i+1) % len(rims[0])
        material = bronze if i in (0, 6, 7, 10, 17, 20) else patina
        normals = []
        for k, rim in enumerate(rims):
            span = subtract(rim[j], rim[i])
            before, after = rims[max(k-1, 0)], rims[min(k+1, len(rims)-1)]
            normals.append([normalized(cross(span, subtract(after[v], before[v]))) for v in (i, j)])
        for a, b, na, nb in zip(rims, rims[1:], normals, normals[1:]):
            m._face(material, (a[i], a[j], b[j], b[i]), normals=(*na, nb[1], nb[0]))
    # Project the concave, swept end plate into its local section for triangulation.
    point, across, up, _, end = sections[-1]
    local = [tuple(sum(a*b for a, b in zip(subtract(p, point), axis)) for axis in (across, up))
             for p in end]
    coordinates = dict(zip(local, end))
    outline, cap = polygon(local)
    for a, b, c in cap:
        m.tri(bronze, coordinates[outline[c]], coordinates[outline[b]], coordinates[outline[a]])


def _stream(m, sections, water, bronze, patina):
    # A low outlet bridges the invert at its highest point. The narrow dark
    # mouth is visible from downstream; the wet film begins inside it.
    entry, across, up, width, _ = sections[5]
    exit_tangent = cross(up, across)
    for u in (-.38, .38):
        foot = _offset(entry, across, u*width)
        m.beam(bronze, _offset(foot, up, -.004), _offset(foot, up, .044), .021)
    bar = _offset(entry, up, .042)
    m.beam(bronze, _offset(bar, across, -.39*width), _offset(bar, across, .39*width), .022)
    rear = _offset(entry, exit_tangent, -.011)
    opening = [_offset(_offset(rear, across, side*.37*width), up, y)
               for side, y in ((-1, -.002), (-1, .036), (1, .036), (1, -.002))]
    m.quad(patina, *opening)

    rows = []
    folds = (-1, -.31, .38, 1)
    for point, across, up, width, _ in sections[5:]:
        rows.append([_offset(_offset(point, across, u*.35*width), up, .009+.003*(1-abs(u)))
                     for u in folds])

    point, across, up, width, _ = sections[-1]
    previous = sections[-2][0]
    direction = normalized((point[0]-previous[0], 0, point[2]-previous[2]))
    speed = .71
    fall_time = (sqrt(.24**2+2*9.81*(point[1]+.010-WATER))-.24)/9.81
    landing = _offset(point, direction, speed*fall_time)
    for i in range(1, 8):
        fraction = i/7
        t = fraction*fall_time
        center = _offset(point, direction, speed*t)
        y = point[1]+.010-.24*t-4.905*t*t-.014*fraction**4
        half_width = width*.36*(1-.34*sin(pi*fraction))
        row = []
        for u in folds:
            p = _offset((center[0], y, center[2]), across, u*half_width)
            # Shallow flutes give the thin sheet different reflection angles.
            row.append(_offset(p, direction, .020*sin(5.3*u+2.7*fraction)*sin(.6*pi*fraction)))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for i in range(len(folds)-1):
            m.quad(water, a[i], a[i+1], b[i+1], b[i])
    return landing[0], landing[2]


def _water_surface(m, water, crest, impacts):
    def sample(x, z):
        y = WATER+.0024*sin(5*x+3*z)+.0017*cos(2*x-5*z)
        for u, v in impacts:
            d = hypot(x-u, z-v)
            y += .018*exp(-5.3*d)*sin(31*d-.65)
        return y

    def vertex(x, z):
        h = .005
        normal = normalized((sample(x-h, z)-sample(x+h, z), 2*h, sample(x, z-h)-sample(x, z+h)))
        return (x, sample(x, z), z), normal

    def face(*points):
        positions, normals = zip(*points)
        m._face(water, positions, normals=normals)

    # Each spill gets its own locally dense set of wavefronts. Neighbouring
    # fans meet at the same vertices on the radial edges of the three sectors.
    impacts = sorted(impacts, key=lambda p: atan2(p[1], p[0]) % tau)
    angles = [atan2(z, x) % tau for x, z in impacts]
    cuts = [(a + (angles[(i+1) % 3]-a) % tau / 2) % tau for i, a in enumerate(angles)]
    radius = INSIDE+.026
    for i, (x, z) in enumerate(impacts):
        start, end = cuts[i-1], cuts[i]
        perimeter = [_radial(start, radius*j/4, 0) for j in range(4)]
        for j in range(17):
            a = start if j == 0 else end if j == 16 else start+(end-start) % tau*j/16
            perimeter.append(_radial(a, radius, 0))
        perimeter.extend(_radial(end, radius*j/4, 0) for j in (3, 2, 1))
        center = vertex(x, z)
        previous = []
        for distance in (.064, .14, .224, .315, .444, None):
            ring = []
            for px, _, pz in perimeter:
                dx, dz = px-x, pz-z
                scale = 1 if distance is None else distance/hypot(dx, dz)
                ring.append(vertex(x+dx*scale, z+dz*scale))
            for k, point in enumerate(ring):
                if previous:
                    face(previous[k-1], previous[k], point, ring[k-1])
                else:
                    face(center, point, ring[k-1])
            previous = ring
        # At each impact the rebounding water lifts in a broken horseshoe.
        # Its tapered tips submerge on the side where the falling sheet enters.
        previous = None
        heading = angles[i]
        for k in range(12):
            f = k/11
            a = heading + 2.42*(2*f-1)
            swell = sin(pi*f)
            r = .078+.011*cos(3*a+.7)
            rings = []
            for offset, rise in ((-.019*swell, -.0015), (0, .018*swell),
                                 (.021*swell, -.0015)):
                px, pz = x+(r+offset)*cos(a), z+(r+offset)*sin(a)
                rings.append((px, sample(px, pz)+rise, pz))
            if previous:
                for j in range(2):
                    m.quad(crest, previous[j], rings[j], rings[j+1], previous[j+1])
            previous = rings


def _plaque(m, patina, bronze):
    # The foundry's small nameplate sits on two stand-offs beneath the coping.
    outline = ((-.297, .131), (-.311, .146), (-.311, .245), (-.294, .263),
               (.294, .263), (.311, .245), (.311, .146), (.297, .131))
    m.profile(patina, outline, -2.399, -2.363)
    for x in (-.277, .277):
        m.profile(bronze, [(x+.008*cos(i*tau/8), .197+.008*sin(i*tau/8)) for i in range(8)],
                  -2.403, -2.398)
    m.sign("PALOMA", (0, .197, -2.400), .393, .076, color="#e5cda0")


def _colliders():
    # Short chords follow the perimeter; the two intersecting floor strips
    # fill the shallow basin below the water line, including the centre.
    boxes = [((0, .064, 0), (4.00, .128, 2.84), 0),
             ((0, .064, 0), (2.84, .128, 4.00), 0)]
    count = 20
    half_angle = pi/count
    outer = OUTSIDE*cos(half_angle)
    inner = INSIDE-.002
    for i in range(count):
        a = i*tau/count
        center = _radial(a, .5*(outer+inner), .230)
        boxes.append((center, (2*OUTSIDE*sin(half_angle), .460, outer-inner), 90-degrees(a)))
    for y, h, width in ((.196, .151, .800), (.346, .159, .540)):
        for yaw in (0, 45):
            boxes.append(((0, y, 0), (width, h, width), yaw))

    # Separate short boxes sit inside each rising keel and its curved lip.
    # A player wading in the basin retains the space underneath the spouts.
    for spill in SPILLS:
        sections = _spill_sections(spill)
        for lo, hi in ((0, 2), (2, 3), (3, 4), (4, 6), (6, 7), (7, 8)):
            p, q = sections[lo][0], sections[hi][0]
            dx, dz = q[0]-p[0], q[2]-p[2]
            yaw = degrees(atan2(dx, dz))
            span = hypot(dx, dz)
            half_width = min(section[3] for section in sections[lo:hi+1])
            low = min(row[-1][14][1] for row in sections[lo:hi+1])
            high = max(row[0][1] for row in sections[lo:hi+1])+.015
            center = ((p[0]+q[0])*.5, (low+high)*.5, (p[2]+q[2])*.5)
            boxes.append((center, (1.73*half_width, high-low, span+.052), yaw))
    return boxes


COLLIDERS = _colliders()


def build(m):
    limestone = m.mat("Paloma shell limestone", "#e4d1aa", .64, finish="concrete")
    mortar = m.mat("Paloma sandstone bed and grout", "#ac9d80", .84, finish="concrete")
    glazes = (m.mat("Paloma deep teal glaze", "#377b77", .33),
              m.mat("Paloma turquoise glaze", "#629e93", .29),
              m.mat("Paloma sea glass glaze", "#a9c5ad", .34))
    patina = m.mat("Paloma patinated bronze", "#647a68", .48, .56)
    bronze = m.mat("Paloma rubbed bronze lips", "#b99260", .33, .71)
    pool = m.mat("Paloma shallow basin water", "#71b8b8", .17, .08, alpha=.53)
    falling = m.mat("Paloma clear spill water", "#c5e7df", .15, .06, emission=.085, alpha=.72)
    _stonework(m, limestone, mortar, glazes)
    _basin_floor(m, mortar, glazes)
    _intake(m, patina, bronze, limestone)
    _plaque(m, patina, bronze)
    impacts = []
    for spill in SPILLS:
        sections = _spill_sections(spill)
        _casting(m, sections, patina, bronze)
        impacts.append(_stream(m, sections, falling, bronze, patina))
    _water_surface(m, pool, falling, impacts)
