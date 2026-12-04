# Pretzel (Uncommon, Weight 5). Rebuilds the whole model from an empty scene.
# Run: blender.exe -b --factory-startup --python build_pretzel.py
# 1 Blender unit = 1 stud. Blender Z up; FBX export converts to Roblox Y up.
# Roblox X = Blender X, Roblox Y (up) = Blender Z, Roblox Z (depth) = Blender Y.
# Helpers srgb/make_obj copied from ../bread_piece (same as the approved fries_carton_v2 template).
import bpy, bmesh, os
from mathutils import Vector

OUT = os.path.dirname(os.path.abspath(__file__))
NAME = "pretzel"
OBJ_NAME = "Pretzel"

# --- spec numbers ---
SIZE_X, SIZE_H, SIZE_Z = 3.0, 0.8, 2.6
BUDGET = 300
BAKE, CRUST, SALT = "D98312", "B5452B", "FFF4E0"
# --- not in spec, chosen here (reported) ---
# One rope, top view, mirror-symmetric: left end -> twist -> left lobe -> belly -> right lobe -> twist -> right end.
HALF = [(0.0, -1.1), (0.9, -0.85), (1.3, -0.1), (1.15, 0.75), (0.6, 1.1), (0.15, 0.7),
        (0.0, 0.3), (-0.5, -0.35), (-0.74, -0.95)]
PATH = [(-x, y) for x, y in reversed(HALF[1:])] + HALF
SEGS = 22             # rope rings along the path
ROPE_W, ROPE_H = 0.46, 0.48
RAISE = SIZE_H - ROPE_H   # over-strand lift at crossings, so the top lands on the spec height
# Lift per ring (x RAISE): left end lies on the belly and dips under the twist; right strand goes over the twist and onto the belly.
LIFT = [1, 1, 0.5, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0.5, 1, 1, 1, 1]
SALT_R, SALT_UP = 0.13, 0.09
SALT_AT = [4, 6, 8, 10, 11, 13, 15, 16]  # ring indices that get a salt dot (on unraised rope)
# Hexagon profile (lateral, up); faces k->k+1: bottom, lower-R, upper-R, top, upper-L, lower-L
PROFILE = [(-ROPE_W / 4, 0), (ROPE_W / 4, 0), (ROPE_W / 2, ROPE_H / 2),
           (ROPE_W / 4, ROPE_H), (-ROPE_W / 4, ROPE_H), (-ROPE_W / 2, ROPE_H / 2)]
FACE_COL = [BAKE, BAKE, BAKE, CRUST, BAKE, BAKE]


def srgb(h):
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)) + (1.0,)


def make_obj(name, verts, faces, cols):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me.update()
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    me.shade_flat()
    attr = me.color_attributes.new("Col", 'BYTE_COLOR', 'CORNER')
    for poly, hexc in zip(me.polygons, cols):
        c = srgb(hexc)
        for li in poly.loop_indices:
            attr.data[li].color_srgb = c
    me.color_attributes.active_color = attr
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def centreline():
    """Catmull-Rom through PATH, resampled to SEGS points at equal arc length."""
    P = [Vector((x, y, 0)) for x, y in PATH]
    P = [2 * P[0] - P[1]] + P + [2 * P[-1] - P[-2]]
    dense = []
    for i in range(1, len(P) - 2):
        p0, p1, p2, p3 = P[i - 1:i + 3]
        for k in range(40):
            t = k / 40
            dense.append(0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                                + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
    dense.append(P[-2])
    acc = [0.0]
    for a, b in zip(dense, dense[1:]):
        acc.append(acc[-1] + (b - a).length)
    out, j = [], 0
    for i in range(SEGS):
        s = acc[-1] * i / (SEGS - 1)
        while j < len(acc) - 2 and acc[j + 1] < s:
            j += 1
        f = (s - acc[j]) / max(acc[j + 1] - acc[j], 1e-9)
        out.append(dense[j].lerp(dense[j + 1], f))
    return out


def build():
    pts = centreline()
    zs = [RAISE * f for f in LIFT]
    n, m = len(pts), len(PROFILE)
    verts, faces, cols = [], [], []
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
        side = Vector((-t.y, t.x, 0))
        verts += [p + side * a + Vector((0, 0, b + zs[i])) for a, b in PROFILE]
    for i in range(n - 1):
        for k in range(m):
            kk = (k + 1) % m
            faces.append((i * m + k, i * m + kk, (i + 1) * m + kk, (i + 1) * m + k)); cols.append(FACE_COL[k])
    faces.append(tuple(range(m))); cols.append(BAKE)                       # end caps: cut dough
    faces.append(tuple((n - 1) * m + k for k in range(m))); cols.append(BAKE)
    for idx, i in enumerate(SALT_AT):                                       # salt: 3-sided pyramids on the top face
        assert zs[i] == 0, f"salt ring {i} is on a raised strand"
        t = (pts[i + 1] - pts[i - 1]).normalized()
        side = Vector((-t.y, t.x, 0))
        c = pts[i] + side * (0.06 if idx % 2 else -0.06) + Vector((0, 0, ROPE_H - 0.02))
        b = len(verts)
        verts += [c + (t * 1.0 if k == 0 else (-t * 0.5 + side * (0.866 if k == 1 else -0.866))) * SALT_R for k in range(3)]
        verts.append(c + Vector((0, 0, SALT_UP + 0.02)))
        for k in range(3):
            faces.append((b + k, b + (k + 1) % 3, b + 3)); cols.append(SALT)
    # fit the spec box exactly in X and depth (outline proportions are a choice, the box is spec)
    lo = Vector((min(v.x for v in verts), min(v.y for v in verts), 0))
    hi = Vector((max(v.x for v in verts), max(v.y for v in verts), 0))
    for v in verts:
        v.x = (v.x - (lo.x + hi.x) / 2) * SIZE_X / (hi.x - lo.x)
        v.y = (v.y - (lo.y + hi.y) / 2) * SIZE_Z / (hi.y - lo.y)
    return make_obj(OBJ_NAME, verts, faces, cols)


# --- build ---
bpy.ops.wm.read_factory_settings(use_empty=True)
parts = [build()]

# --- checks ---
total = 0
lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3)
for ob in parts:
    me = ob.data
    me.calc_loop_triangles()
    tris = len(me.loop_triangles); total += tris
    for v in me.vertices:
        co = ob.matrix_world @ v.co
        lo = Vector(map(min, lo, co)); hi = Vector(map(max, hi, co))
    colset = sorted({"%02X%02X%02X" % tuple(round(c * 255) for c in d.color_srgb[:3])
                     for d in me.color_attributes["Col"].data})
    print(f"CHECK part={ob.name} tris={tris} colours={colset} materials={len(me.materials)}")
size = hi - lo
print(f"CHECK parts={len(parts)} total_tris={total} (budget {BUDGET})")
print(f"CHECK bounds Roblox X={size.x:.3f} Y={size.z:.3f} Z={size.y:.3f} (spec {SIZE_X} x {SIZE_H} x {SIZE_Z})")
print(f"CHECK min={tuple(round(c, 3) for c in lo)} max={tuple(round(c, 3) for c in hi)}")
assert total <= BUDGET and len(parts) == 1
assert abs(size.x - SIZE_X) < 1e-4 and abs(size.z - SIZE_H) < 1e-4 and abs(size.y - SIZE_Z) < 1e-4
assert abs(lo.z) < 1e-6 and abs(lo.x + hi.x) < 1e-4 and abs(lo.y + hi.y) < 1e-4  # origin = base centre

# --- save + export ---
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, NAME + ".blend"))
bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, NAME + ".fbx"), global_scale=0.01,
                         apply_unit_scale=True, object_types={'MESH'}, mesh_smooth_type='FACE',
                         colors_type='SRGB', use_selection=False, axis_forward='-Z', axis_up='Y')

# --- previews (vertex colours, workbench, ortho, backface culling so flipped faces show as holes) ---
sc = bpy.context.scene
try:
    sc.render.engine = 'BLENDER_WORKBENCH'
except TypeError as e:
    print("engine", e)
sc.display.shading.light = 'STUDIO'
sc.display.shading.color_type = 'VERTEX'
sc.display.shading.show_backface_culling = True
sc.render.resolution_x = sc.render.resolution_y = 512
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
sc.collection.objects.link(cam); sc.camera = cam
cam.data.type = 'ORTHO'; cam.data.ortho_scale = 3.6
centre = Vector((0, 0, SIZE_H / 2))
views = {"front": (0, -10, 0), "side": (10, 0, 0), "top": (0, 0, 10), "three_quarter": (6, -6, 5)}
for name, d in views.items():
    cam.location = centre + Vector(d)
    cam.rotation_euler = (centre - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(OUT, f"preview_{name}.png")
    bpy.ops.render.render(write_still=True)
bpy.data.objects.remove(cam)  # .blend was saved above without the camera
