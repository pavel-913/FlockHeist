# Bread piece (torn chunk). Rebuilds the whole model from an empty scene.
# Run: blender.exe -b --factory-startup --python build_bread_piece.py
# 1 Blender unit = 1 stud. Blender Z up; FBX export converts to Roblox Y up.
# Roblox X = Blender X, Roblox Y (up) = Blender Z, Roblox Z (depth) = Blender Y.
# Helpers srgb/make_obj copied from ../fries_carton_v2 (the approved template).
import bpy, bmesh, os
from mathutils import Vector

OUT = os.path.dirname(os.path.abspath(__file__))
NAME = "bread_piece"

# --- spec numbers ---
SIZE_X, SIZE_H, SIZE_Z = 1.6, 0.5, 1.2
BUDGET = 100
CRUMB, CRUST = "FFF4E0", "D98312"
# --- not in spec, chosen here (reported) ---
# Outline (x, y, top height, crust edge to the next point). Back (+Y) and left (-X) are the loaf's crust, front and right are torn.
OUTLINE = [
    (-0.80, -0.20, 0.36, False), (-0.55, -0.60, 0.32, False), (0.00, -0.45, 0.40, False),
    (0.35, -0.60, 0.34, False), (0.80, -0.25, 0.38, False), (0.70, 0.30, 0.46, True),
    (0.45, 0.60, 0.50, True), (-0.30, 0.55, 0.48, True), (-0.75, 0.35, 0.42, True),
]
CENTRE = (0.0, 0.05, 0.44)  # top fan centre; the bottom fan uses the same x, y on the ground
CRUST_INSET = 0.7           # inner top ring at 70 % toward the centre; the band outside it is crust on crust edges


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


def build():
    n = len(OUTLINE)
    c = Vector(CENTRE)
    bot = [Vector((x, y, 0)) for x, y, _, _ in OUTLINE]
    top = [Vector((x, y, z)) for x, y, z, _ in OUTLINE]
    inner = [c + (t - c) * CRUST_INSET for t in top]
    verts = bot + top + inner + [c, Vector((c.x, c.y, 0))]
    B, T, I, CT, CB = 0, n, 2 * n, 3 * n, 3 * n + 1
    faces, cols = [], []
    for i in range(n):
        j = (i + 1) % n
        col = CRUST if OUTLINE[i][3] else CRUMB
        faces.append((B + i, B + j, T + j, T + i)); cols.append(col)      # side
        faces.append((T + i, T + j, I + j, I + i)); cols.append(col)      # top edge band
        faces.append((I + i, I + j, CT)); cols.append(CRUMB)              # top fan
        faces.append((B + j, B + i, CB)); cols.append(CRUMB)              # bottom fan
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
cam.data.type = 'ORTHO'; cam.data.ortho_scale = 2.0
centre = Vector((0, 0, SIZE_H / 2))
views = {"front": (0, -10, 0), "side": (10, 0, 0), "top": (0, 0, 10), "three_quarter": (6, -6, 5)}
for name, d in views.items():
    cam.location = centre + Vector(d)
    cam.rotation_euler = (centre - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(OUT, f"preview_{name}.png")
    bpy.ops.render.render(write_still=True)
bpy.data.objects.remove(cam)  # .blend was saved above without the camera
