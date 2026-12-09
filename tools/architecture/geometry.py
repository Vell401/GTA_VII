"""Metre-scale architectural solids with outward-facing glTF triangles."""
from math import cos, dist, radians, sin, tau


def subtract(a, b):
    return tuple(x - y for x, y in zip(a, b))


def cross(a, b):
    x, y, z = a
    u, v, w = b
    return y*w - z*v, z*u - x*w, x*v - y*u


def normalized(v):
    length = dist(v, (0, 0, 0))
    return tuple(x / length for x in v) if length > 1e-10 else None


def turn(a, b, c):
    return (b[0]-a[0]) * (c[1]-a[1]) - (b[1]-a[1]) * (c[0]-a[0])


def polygon(points):
    """Clean and ear-clip a simple outline, returning a CCW ring and its cap."""
    ring = [tuple(p) for p in points]
    if len(ring) > 1 and ring[0] == ring[-1]:
        ring.pop()
    while len(ring) > 2:
        for i, p in enumerate(ring):
            if abs(turn(ring[i-1], p, ring[(i+1) % len(ring)])) < 1e-9:
                del ring[i]
                break
        else:
            break
    if len(ring) < 3:
        raise ValueError(f"Collapsed polygon: {points}")
    if sum(turn((0, 0), ring[i-1], p) for i, p in enumerate(ring)) < 0:
        ring.reverse()
    left = list(range(len(ring)))
    faces = []
    while len(left) > 3:
        for i, b in enumerate(left):
            a, c = left[i-1], left[(i+1) % len(left)]
            pa, pb, pc = ring[a], ring[b], ring[c]
            if turn(pa, pb, pc) <= 1e-9:
                continue
            if any(min(turn(pa, pb, ring[k]), turn(pb, pc, ring[k]), turn(pc, pa, ring[k])) >= -1e-9
                   for k in left if k not in (a, b, c)):
                continue
            faces.append((a, b, c))
            del left[i]
            break
        else:
            raise ValueError(f"Polygon has intersecting edges: {points}")
    faces.append(tuple(left))
    return ring, faces


class Surface:
    def __init__(self):
        self.vertices = []
        self.indices = []
        self.lookup = {}

    def index(self, position, normal, uv):
        key = (tuple(position), tuple(normal), tuple(uv))
        idx = self.lookup.get(key)
        if idx is None:
            idx = len(self.vertices)
            self.lookup[key] = idx
            self.vertices.append(key)
        return idx


TILE_METRES = {"brick": 2.0, "concrete": 3.2, "plaster": 2.0, "wood": 1.8, "cypress": .82}


class Model:
    def __init__(self):
        self.materials = {}
        self.surfaces = {}
        self.lettering = {}
        self.cutouts = {}
        self.two_sided = set()

    def cutout(self, name, image, tint="#ffffff", roughness=.8):
        """A double-sided PNG mask. Supply explicit UVs on its faces."""
        mat = self.mat(name, tint, roughness)
        self.cutouts[mat] = image
        return mat

    def mat(self, name, hex_color, roughness=.65, metal=0.0, emission=0.0, alpha=1.0, finish=None,
            double_sided=False):
        if finish is not None and finish not in TILE_METRES:
            raise ValueError(f"Unknown finish {finish!r}")
        values = (hex_color, roughness, metal, emission, alpha, finish)
        if self.materials.setdefault(name, values) != values:
            raise ValueError(f"Different materials share the name {name!r}")
        if double_sided:
            self.two_sided.add(name)
        return name

    def _face(self, mat, points, uvs=None, normals=None):
        normal = normalized(cross(subtract(points[1], points[0]), subtract(points[2], points[0])))
        if normal is None:
            return
        finish = self.materials[mat][-1]
        if uvs is None and finish:
            axis = max(range(3), key=lambda k: abs(normal[k]))
            scale = TILE_METRES[finish]
            uv_axes = ((2, 1), (0, 2), (0, 1))[axis]
            uvs = [(p[uv_axes[0]] / scale, -p[uv_axes[1]] / scale) for p in points]
        if mat not in self.surfaces:
            self.surfaces[mat] = Surface()
        surface = self.surfaces[mat]
        ids = [surface.index(p, normals[i] if normals else normal, uvs[i] if uvs else (0, 0))
               for i, p in enumerate(points)]
        for i in range(1, len(ids)-1):
            surface.indices.extend((ids[0], ids[i], ids[i+1]))

    def tri(self, mat, a, b, c):
        self._face(mat, (a, b, c))

    def quad(self, mat, a, b, c, d):
        self._face(mat, (a, b, c, d))

    def _block(self, mat, center, size, axes):
        if min(size) <= 0:
            raise ValueError(f"Invalid box dimensions {size}")
        sides = [tuple(component * span * .5 for component in axis) for axis, span in zip(axes, size)]
        corners = [tuple(center[k] + i*sides[0][k] + j*sides[1][k] + l*sides[2][k] for k in range(3))
                   for l in (-1, 1) for j in (-1, 1) for i in (-1, 1)]
        for face in ((0, 2, 3, 1), (4, 5, 7, 6), (0, 4, 6, 2),
                     (1, 3, 7, 5), (0, 1, 5, 4), (2, 6, 7, 3)):
            self._face(mat, [corners[i] for i in face])

    def box(self, mat, center, size, yaw=0.0):
        theta = radians(yaw)
        self._block(mat, center, size, ((cos(theta), 0, -sin(theta)), (0, 1, 0), (sin(theta), 0, cos(theta))))

    def beam(self, mat, a, b, width, depth=None):
        along = normalized(subtract(b, a))
        if along is None:
            return
        reference = (0, 1, 0) if abs(along[1]) < .999 else (0, 0, 1)
        right = normalized(cross(reference, along))
        center = tuple((x+y) * .5 for x, y in zip(a, b))
        self._block(mat, center, (width, width if depth is None else depth, dist(a, b)),
                    (right, cross(along, right), along))

    def cyl(self, mat, center, radius, height, segments=32, top_radius=None):
        top_radius = radius if top_radius is None else top_radius
        x, y, z = center
        low_y, high_y = y - height*.5, y + height*.5
        angles = [tau*i / segments for i in range(segments)]
        low = [(x+radius*cos(t), low_y, z+radius*sin(t)) for t in angles]
        high = [(x+top_radius*cos(t), high_y, z+top_radius*sin(t)) for t in angles]
        normals = [normalized((cos(t), (radius-top_radius)/height, sin(t))) for t in angles]
        for j in range(segments):
            i = j-1
            if radius:
                self.tri(mat, (x, low_y, z), low[i], low[j])
            if top_radius:
                self.tri(mat, (x, high_y, z), high[j], high[i])
            if min(radius, top_radius) > 0:
                self._face(mat, (low[i], high[i], high[j], low[j]), normals=(normals[i], normals[i], normals[j], normals[j]))
            elif radius:
                self.tri(mat, low[i], high[i], low[j])
            else:
                self.tri(mat, low[i], high[i], high[j])

    def _extrude(self, mat, points, start, end, vertical):
        if end <= start:
            raise ValueError(f"Invalid extrusion span {start}, {end}")
        ring, cap = polygon(points)
        def place(level, pair):
            return (pair[0], level, pair[1]) if vertical else (pair[0], pair[1], level)
        low, high = ([place(level, p) for p in ring] for level in (start, end))
        # A counter-clockwise XZ outline faces -Y. An XY outline faces +Z.
        front, back = (low, high) if vertical else (high, low)
        for a, b, c in cap:
            self.tri(mat, front[a], front[b], front[c])
            self.tri(mat, back[c], back[b], back[a])
        for i in range(len(ring)):
            self.quad(mat, back[i-1], back[i], front[i], front[i-1])

    def prism(self, mat, footprint, y0, y1):
        self._extrude(mat, footprint, y0, y1, True)

    def profile(self, mat, outline, z0, z1):
        self._extrude(mat, outline, z0, z1, False)

    def sign(self, text, center, width, height, yaw=0.0, color="#fff4dd"):
        from PIL import ImageFont
        font = ImageFont.load_default(size=96)
        left, top, right, bottom = font.getbbox(text)
        if right <= left or bottom <= top:
            return
        pad = 4
        ratio = (right-left+2*pad) / (bottom-top+2*pad)
        height = min(height, width / ratio)
        width = height * ratio
        name = self.mat("Sign " + text + " " + color, color, roughness=.56, emission=.12)
        self.lettering[name] = (text, font, (left, top, right, bottom), pad)
        angle = radians(yaw)
        x, y, z = center
        corners = [(x - u*width*cos(angle), y + v*height, z + u*width*sin(angle))
                   for u, v in ((-.5, -.5), (.5, -.5), (.5, .5), (-.5, .5))]
        self._face(name, corners, ((0, 1), (1, 1), (1, 0), (0, 0)))
