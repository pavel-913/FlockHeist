# Hot dog. Rebuilds the whole model from an empty scene.
# Run: blender.exe -b --factory-startup --python build_hot_dog.py
# 1 Blender unit = 1 stud. Blender Z up; FBX export converts to Roblox Y up.
# Roblox X = Blender X, Roblox Y (up) = Blender Z, Roblox Z (length) = Blender Y.
# Helpers srgb/make_obj copied from ../fries_carton_v2 (the approved template).
import bpy, bmesh, os
from mathutils import Vector

OUT = os.path.dirname(os.path.abspath(__file__))
NAME = "hot_dog"

# --- spec numbers ---
SIZE_X, SIZE_H, SIZE_LEN = 1.2, 1.2, 3.6
BUDGET = 300
BUN, SAUSAGE, MUSTARD = "E9A857", "B5452B", "F5B323"
# --- not in spec, chosen here (reported) ---
BUN_LEN = 3.0          # bun length; sausage sticks out (3.6 - 3.0) / 2 = 0.3 each end
BUN_END = 0.15         # length of the chamfered end of each bun lobe
BUN_END_SCALE = 0.8    # bun lobe end face size relative to its middle
# Left bun lobe cross-section (x, z), convex; the right lobe is its mirror. Top of bun 0.9.
BUN_PROFILE = [(0.0, 0.0), (-0.45, 0.0), (-0.6, 0.25), (-0.6, 0.75), (-0.45, 0.9), (-0.3, 0.9), (0.0, 0.5)]
SAUSAGE_Z = 0.8        # sausage axis height
SAUSAGE_R = 0.3        # sausage apothem (8 sides, flat top at 0.8 + 0.3 = 1.1)
SAUSAGE_TIP = 0.15     # length of the rounded-off (tapered) sausage tip
SAUSAGE_TIP_R = 0.2    # sausage apothem at the very end
MUSTARD_ZIG = 7        # zigzag corner points (6 straight segments)
MUSTARD_LEN = 2.6      # zigzag runs from -1.3 to 1.3 along the length
MUSTARD_AMP = 0.15     # zigzag sideways swing (+/- X)
MUSTARD_W = 0.12       # strip width
MUSTARD_Z0 = 0.98      # strip bottom, sunk below the slanted sausage facets so the zigzag corners do not float; top = SIZE_H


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


def loft(verts, faces, cols, rings, col):
    """Bridge consecutive closed rings, cap both ends with convex n-gons. One colour."""
    idx = []
    for r in rings:
        idx.append(list(range(len(verts), len(verts) + len(r))))
        verts += r
    n = len(rings[0])
    for a, b in zip(idx, idx[1:]):
        for i in range(n):
            j = (i + 1) % n
            faces.append((a[i], a[j], b[j], b[i])); cols.append(col)
    faces.append(tuple(idx[0])); cols.append(col)
    faces.append(tuple(reversed(idx[-1]))); cols.append(col)


def octagon_xz(cy, r):
    """8-gon around the Y axis at length cy, flat faces up/down/sideways (r = apothem)."""
    import math
    rv = r / math.cos(math.radians(22.5))
    return [Vector((rv * math.cos(math.radians(22.5 + 45 * k)), cy,
                    SAUSAGE_Z + rv * math.sin(math.radians(22.5 + 45 * k)))) for k in range(8)]


def build():
    verts, faces, cols = [], [], []
    # bun: two convex lobes meeting at x = 0, ends chamfered
    for side in (1, -1):
        prof = [(x * side, z) for x, z in BUN_PROFILE]
        cx = sum(p[0] for p in prof) / len(prof)
        def ring(y, s):
            return [Vector((cx + (x - cx) * s, y, z * s)) for x, z in prof]
        h = BUN_LEN / 2
        loft(verts, faces, cols, [ring(-h, BUN_END_SCALE), ring(-h + BUN_END, 1), ring(h - BUN_END, 1),
                                  ring(h, BUN_END_SCALE)], BUN)
    # sausage: octagonal prism with tapered tips
    h = SIZE_LEN / 2
    loft(verts, faces, cols, [octagon_xz(-h, SAUSAGE_TIP_R), octagon_xz(-h + SAUSAGE_TIP, SAUSAGE_R),
                              octagon_xz(h - SAUSAGE_TIP, SAUSAGE_R), octagon_xz(h, SAUSAGE_TIP_R)], SAUSAGE)
    # mustard: zigzag of straight box segments, each stretched half a width past its ends to close the corners
    pts = [Vector((MUSTARD_AMP * (1 if k % 2 else -1), -MUSTARD_LEN / 2 + MUSTARD_LEN * k / (MUSTARD_ZIG - 1), 0))
           for k in range(MUSTARD_ZIG)]
    for p0, p1 in zip(pts, pts[1:]):
        d = (p1 - p0).normalized(); n = Vector((-d.y, d.x, 0))
        a, b = p0 - d * MUSTARD_W / 2, p1 + d * MUSTARD_W / 2
        quad = [a - n * MUSTARD_W / 2, b - n * MUSTARD_W / 2, b + n * MUSTARD_W / 2, a + n * MUSTARD_W / 2]
        loft(verts, faces, cols, [[q + Vector((0, 0, MUSTARD_Z0)) for q in quad],
                                  [q + Vector((0, 0, SIZE_H)) for q in quad]], MUSTARD)
    return make_obj(NAME, verts, faces, cols)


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
print(f"CHECK bounds Roblox X={size.x:.3f} Y={size.z:.3f} Z={size.y:.3f} (spec {SIZE_X} x {SIZE_H} x {SIZE_LEN})")
print(f"CHECK min={tuple(round(c, 3) for c in lo)} max={tuple(round(c, 3) for c in hi)}")
assert total <= BUDGET and len(parts) == 1
assert abs(size.x - SIZE_X) < 1e-4 and abs(size.z - SIZE_H) < 1e-4 and abs(size.y - SIZE_LEN) < 1e-4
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
cam.data.type = 'ORTHO'; cam.data.ortho_scale = 4.0
centre = Vector((0, 0, SIZE_H / 2))
views = {"front": (0, -10, 0), "side": (10, 0, 0), "top": (0, 0, 10), "three_quarter": (6, -6, 5)}
for name, d in views.items():
    cam.location = centre + Vector(d)
    cam.rotation_euler = (centre - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(OUT, f"preview_{name}.png")
    bpy.ops.render.render(write_still=True)
bpy.data.objects.remove(cam)  # .blend was saved above without the camera
