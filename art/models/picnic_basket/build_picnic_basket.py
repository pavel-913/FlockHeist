# Picnic basket: woven body (with checked cloth), hinged lid propped open a little, arched handle.
# Rebuilds the whole model from an empty scene.
# Run: blender.exe -b --factory-startup --python build_picnic_basket.py
# 1 Blender unit = 1 stud. Blender Z up; FBX export converts to Roblox Y up. Front is -Y (the cloth pokes out there).
# Helpers srgb/make_obj copied from ../wedding_cake (not imported, so each folder stands alone).
import bpy, bmesh, os, math
from mathutils import Vector

OUT = os.path.dirname(os.path.abspath(__file__))
NAME = "picnic_basket"

# --- spec numbers ---
WIDTH, HEIGHT, DEPTH = 5.0, 3.0, 3.5     # Roblox X, Y, Z
WICKER, WEAVE, RED, CREAM = "D9824E", "A65E36", "D32F25", "FFF4E0"
TRI_MAX = 1200
# --- not in spec, chosen here (reported) ---
BOT_H = (2.2, 1.45)        # wall half sizes at the floor (x, y)
TOP_H = (2.4, 1.65)        # wall half sizes at the top of the wall
WALL_Z = 1.45              # top of the woven wall
RIM_Z = 1.6                # top of the rim; rim outer = full WIDTH x DEPTH
ROWS, NX, NY = 4, 8, 6     # weave cells: rows up, columns along x and along y
CLOTH_OFF = 0.03           # cloth flap sits this far out from the rim / wall
INSET = 0.05              # each weave row starts this far in at its bottom edge (sawtooth strands)
LID_HX, LID_D, LID_T = 2.15, 3.4, 0.15   # lid half width, depth, thickness
LID_NX, LID_NY = 6, 4      # weave cells on the lid top
LID_OPEN = math.radians(10)               # lid propped open at the front, hinged at the back
HANDLE = [(-2.35, 1.55), (-2.35, 2.35), (-1.85, 2.8), (-0.9, 2.9),
          (0.9, 2.9), (1.85, 2.8), (2.35, 2.35), (2.35, 1.55)]   # (x, z) centreline
HANDLE_HW, HANDLE_HD = 0.1, 0.28          # handle half thickness in its plane, half depth along y (deep so it reads from above)


def srgb(h):
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)) + (1.0,)


def make_obj(name, verts, faces, cols):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], [tuple(f) for f in faces])
    src = me.attributes.new("src", 'INT', 'FACE')  # source face index, survives triangulation
    for i in range(len(faces)):
        src.data[i].value = i
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    me.shade_flat()
    attr = me.color_attributes.new("Col", 'BYTE_COLOR', 'CORNER')
    for poly in me.polygons:
        c = srgb(cols[me.attributes["src"].data[poly.index].value])
        for li in poly.loop_indices:
            attr.data[li].color_srgb = c
    me.attributes.remove(me.attributes["src"])
    me.color_attributes.active_color = attr
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


class Mesh:
    def __init__(self):
        self.v, self.f, self.c = [], [], []

    def add(self, pts):
        base = len(self.v)
        self.v += [Vector(p) for p in pts]
        return list(range(base, base + len(pts)))

    def rect(self, hx, hy, z, nx=1, ny=1):
        """Ring round a rectangle, counter-clockwise from the front-left corner, nx/ny segments per side."""
        pts = [(-hx + 2 * hx * i / nx, -hy, z) for i in range(nx)]
        pts += [(hx, -hy + 2 * hy * i / ny, z) for i in range(ny)]
        pts += [(hx - 2 * hx * i / nx, hy, z) for i in range(nx)]
        pts += [(-hx, hy - 2 * hy * i / ny, z) for i in range(ny)]
        return self.add(pts)

    def bridge(self, a, b, cols):
        n = len(a)
        for i in range(n):
            j = (i + 1) % n
            self.f.append((a[i], a[j], b[j], b[i])); self.c.append(cols(i) if callable(cols) else cols)

    def face(self, idx, col):
        self.f.append(tuple(idx)); self.c.append(col)


def lerp(a, b, t):
    return a + (b - a) * t


def build_basket():
    m = Mesh()
    checker = lambda r: (lambda i: WICKER if (i + r) % 2 == 0 else WEAVE)
    prev_top = None
    for r in range(ROWS):
        z0, z1 = WALL_Z * r / ROWS, WALL_Z * (r + 1) / ROWS
        hx0, hy0 = lerp(BOT_H[0], TOP_H[0], r / ROWS), lerp(BOT_H[1], TOP_H[1], r / ROWS)
        hx1, hy1 = lerp(BOT_H[0], TOP_H[0], (r + 1) / ROWS), lerp(BOT_H[1], TOP_H[1], (r + 1) / ROWS)
        d = INSET if r else 0.0
        bot = m.rect(hx0 - d, hy0 - d, z0, NX, NY)
        top = m.rect(hx1, hy1, z1, NX, NY)
        m.bridge(bot, top, checker(r))
        if prev_top is None:
            m.face(bot, WEAVE)                       # floor
        else:
            m.bridge(prev_top, bot, WEAVE)           # small ledge under each strand row
        prev_top = top
    # rim: dark band, its outer edge is the full spec footprint
    hw, hd = WIDTH / 2, DEPTH / 2 - CLOTH_OFF   # the front cloth flap takes the last CLOTH_OFF of depth
    r_in = m.rect(TOP_H[0] - 0.1, TOP_H[1] - 0.1, RIM_Z - 0.05)
    r0 = m.rect(TOP_H[0], TOP_H[1], WALL_Z - 0.1)
    r1 = m.rect(hw, hd, WALL_Z)
    r2 = m.rect(hw, hd, RIM_Z)
    r3 = m.rect(TOP_H[0] - 0.1, TOP_H[1] - 0.1, RIM_Z)
    m.bridge(r0, r1, WEAVE); m.bridge(r1, r2, WEAVE); m.bridge(r2, r3, WEAVE); m.bridge(r3, r_in, WEAVE)
    m.face(r_in, CREAM)                              # inside: cloth fills the basket
    # cloth bunched in the front gap under the lid: broad, uneven, low folds (not teeth)
    xs = [-2.1, -1.3, -0.7, 0.3, 1.0, 2.1]
    folds = [(0.32, 0.35), (0.22, 0.6), (0.38, 0.4), (0.26, 0.55), (0.34, 0.45)]   # (height, tip position across)
    yb0, yb1, ytip = -0.5, -1.55, -1.6
    for i, (h, t) in enumerate(folds):
        xa, xb = xs[i], xs[i + 1]
        tip = (lerp(xa, xb, t), ytip, RIM_Z + h)
        b = m.add([(xa, yb1, RIM_Z - 0.05), (xb, yb1, RIM_Z - 0.05), (xb, yb0, RIM_Z - 0.05), (xa, yb0, RIM_Z - 0.05), tip])
        for k in range(4):
            m.face((b[k], b[(k + 1) % 4], b[4]), RED if (i + k) % 2 == 0 else CREAM)
    # a corner of cloth hanging over the front wall: 2x2 checks and a pointed tip
    fx0, fx1, fz1, fz0 = 0.5, 1.7, RIM_Z, 0.95
    wall_y = lambda z: -lerp(BOT_H[1], TOP_H[1], z / WALL_Z) - CLOTH_OFF
    rows = [(fz1, -DEPTH / 2), (WALL_Z - 0.1, -DEPTH / 2), (fz0, wall_y(fz0))]   # over the rim, then down the wall
    grid = [[m.add([(lerp(fx0, fx1, i / 2), y, z)])[0] for i in range(3)] for z, y in rows]
    for j in range(2):
        for i in range(2):
            m.face((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]), RED if (i + j) % 2 == 0 else CREAM)
    tip = m.add([(fx0 + 0.3, wall_y(fz0 - 0.35), fz0 - 0.35)])[0]
    m.face((grid[2][0], grid[2][1], tip), CREAM)
    m.face((grid[2][1], grid[2][2], tip), RED)
    # cloth thrown over the front-left corner of the lid: 3x3 checks on the lid top, then a fold down to the rim
    hy = LID_D / 2
    top_z = RIM_Z + LID_T + 0.03
    xs, ys = [-2.15, -1.55, -0.95, -0.35], [-hy, -1.25, -0.8, -0.3]
    lift = lambda i, j: 0.07 if 0 < i < 3 and 0 < j < 3 else 0.0     # a little puff in the middle
    grid = [[m.add([lid_xf(Vector((x, y, top_z + lift(i, j))))])[0] for i, x in enumerate(xs)] for j, y in enumerate(ys)]
    for j in range(3):
        for i in range(3):
            m.face((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]), RED if (i + j) % 2 == 0 else CREAM)
    drape = m.add([(x, -DEPTH / 2 + 0.01, RIM_Z + 0.03) for x in xs])                 # hangs over the lid front onto the rim
    for i in range(3):
        m.face((drape[i], drape[i + 1], grid[0][i + 1], grid[0][i]), CREAM if i % 2 == 0 else RED)
    return make_obj("Basket", m.v, m.f, m.c)


def lid_xf(v):
    """Lid hinge at the back bottom edge; the front lifts by LID_OPEN."""
    hy0, hz0, s, c = LID_D / 2, RIM_Z, math.sin(LID_OPEN), math.cos(LID_OPEN)
    return Vector((v.x, hy0 + (v.y - hy0) * c + (v.z - hz0) * s, hz0 - (v.y - hy0) * s + (v.z - hz0) * c))


def build_lid():
    m = Mesh()
    hy = LID_D / 2
    grid = [[m.add([(lerp(-LID_HX, LID_HX, i / LID_NX), lerp(-hy, hy, j / LID_NY), RIM_Z + LID_T)])[0]
             for i in range(LID_NX + 1)] for j in range(LID_NY + 1)]
    for j in range(LID_NY):
        for i in range(LID_NX):
            m.face((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]), WICKER if (i + j) % 2 == 0 else WEAVE)
    top = ([grid[0][i] for i in range(LID_NX)] + [grid[j][LID_NX] for j in range(LID_NY)] +
           [grid[LID_NY][LID_NX - i] for i in range(LID_NX)] + [grid[LID_NY - j][0] for j in range(LID_NY)])
    bot = m.rect(LID_HX, hy, RIM_Z, LID_NX, LID_NY)
    m.bridge(bot, top, WEAVE)
    m.face(bot, WEAVE)
    m.v = [lid_xf(v) for v in m.v]
    return make_obj("Lid", m.v, m.f, m.c)


def build_handle():
    m = Mesh()
    P = [Vector((x, 0, z)) for x, z in HANDLE]
    rings = []
    for k, p in enumerate(P):
        dirs = [(P[k] - P[k - 1]).normalized()] if k else []
        if k < len(P) - 1:
            dirs.append((P[k + 1] - P[k]).normalized())
        t = sum(dirs, Vector()).normalized()
        nrm = Vector((-t.z, 0, t.x))                       # in-plane normal
        scale = 1 / max(0.3, nrm.dot(Vector((-dirs[0].z, 0, dirs[0].x))))   # mitre
        o = nrm * HANDLE_HW * scale
        rings.append(m.add([p - o + Vector((0, -HANDLE_HD, 0)), p + o + Vector((0, -HANDLE_HD, 0)),
                            p + o + Vector((0, HANDLE_HD, 0)), p - o + Vector((0, HANDLE_HD, 0))]))
    for k in range(len(rings) - 1):
        m.bridge(rings[k], rings[k + 1], WEAVE)   # one solid colour so it stands out on the lid checker
    m.face(rings[0], WEAVE); m.face(rings[-1], WEAVE)
    return make_obj("Handle", m.v, m.f, m.c)


# --- build ---
bpy.ops.wm.read_factory_settings(use_empty=True)
parts = [build_basket(), build_lid(), build_handle()]

# --- checks ---
total = 0
lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3)
for ob in parts:
    me = ob.data
    me.calc_loop_triangles()
    tris = len(me.loop_triangles); total += tris
    plo = Vector((1e9,) * 3); phi = Vector((-1e9,) * 3)
    for v in me.vertices:
        co = ob.matrix_world @ v.co
        plo = Vector(map(min, plo, co)); phi = Vector(map(max, phi, co))
    lo = Vector(map(min, lo, plo)); hi = Vector(map(max, hi, phi))
    colset = sorted({"%02X%02X%02X" % tuple(round(c * 255) for c in d.color_srgb[:3])
                     for d in me.color_attributes["Col"].data})
    print(f"CHECK part={ob.name} tris={tris} colours={colset} materials={len(me.materials)} "
          f"min={tuple(round(c, 3) for c in plo)} max={tuple(round(c, 3) for c in phi)}")
size = hi - lo
print(f"CHECK parts={len(parts)} total_tris={total} (budget max {TRI_MAX})")
print(f"CHECK bounds Roblox X={size.x:.3f} Y={size.z:.3f} Z={size.y:.3f} (spec {WIDTH} x {HEIGHT} x {DEPTH})")
print(f"CHECK min={tuple(round(c, 3) for c in lo)} max={tuple(round(c, 3) for c in hi)}")
assert total <= TRI_MAX and [p.name for p in parts] == ["Basket", "Lid", "Handle"]
assert lo.x >= -WIDTH / 2 - 1e-4 and hi.x <= WIDTH / 2 + 1e-4 and lo.y >= -DEPTH / 2 - 1e-4 and hi.y <= DEPTH / 2 + 1e-4
assert abs(lo.z) < 1e-6 and hi.z <= HEIGHT + 1e-4                      # fits the grey-box
assert size.x >= 0.95 * WIDTH and size.y >= 0.95 * DEPTH and size.z >= 0.95 * HEIGHT   # and fills it

# --- save + export ---
bpy.context.preferences.filepaths.save_version = 0  # no .blend1 backups
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, NAME + ".blend"))
bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, NAME + ".fbx"), global_scale=0.01,
                         apply_unit_scale=True, object_types={'MESH'}, mesh_smooth_type='FACE',
                         colors_type='SRGB', use_selection=False, axis_forward='-Z', axis_up='Y')

# --- previews (vertex colours, workbench, ortho) ---
sc = bpy.context.scene
try:
    sc.render.engine = 'BLENDER_WORKBENCH'
except TypeError as e:
    print("engine", e)
sc.display.shading.light = 'STUDIO'
sc.display.shading.color_type = 'VERTEX'
sc.view_settings.view_transform = 'Standard'  # show the sRGB hex colours as they are
sc.render.resolution_x = sc.render.resolution_y = 512
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
sc.collection.objects.link(cam); sc.camera = cam
cam.data.type = 'ORTHO'; cam.data.ortho_scale = 6.5
centre = Vector((0, 0, 1.5))
views = {"front": (0, -30, 0), "side": (30, 0, 0), "top": (0, 0, 30), "three_quarter": (18, -18, 14)}
for name, d in views.items():
    cam.location = centre + Vector(d)
    cam.rotation_euler = (centre - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(OUT, f"preview_{name}.png")
    bpy.ops.render.render(write_still=True)
bpy.data.objects.remove(cam)  # .blend was saved above without the camera
