# Fries carton (task M1). Rebuilds the whole model from an empty scene.
# Run: blender.exe -b --factory-startup --python build_fries_carton_script.py
# 1 Blender unit = 1 stud. Blender Z up; FBX export converts to Roblox Y up.
import bpy, bmesh, os, math
from mathutils import Vector

OUT = os.path.dirname(os.path.abspath(__file__))
NAME = "fries_carton_script"

# --- spec numbers ---
CARTON_H = 1.2
RIM_HW, RIM_HD = 1.25 / 2, 0.9 / 2
BASE_HW, BASE_HD = 0.95 / 2, 0.7 / 2
CHAMFER = 0.1
FRY = 0.25
RED, FRY_COL, TIP_COL = "D32F25", "F5B323", "D98312"
# --- my choices (not in spec, reported) ---
DIP = 0.15        # depth of the V dip, front and back
WALL = 0.05       # wall thickness
FLOOR_Z = 0.1     # inner floor height
FRY_BOTTOM = 0.5  # fry sticks start here, hidden inside the carton
TIP_LEN = 0.1     # dark top end band length
FAN_X, FAN_Y = 1.35, 1.4  # top centre = bottom centre * fan

# (x, y, height above rim, yaw deg); front is -Y. Tallest 0.80 so the overall height is 2.0
FRIES = [
    (-0.30, 0.17, 0.66, 8), (0.00, 0.17, 0.80, -5), (0.30, 0.17, 0.60, 6),
    (-0.25, 0.00, 0.55, -7), (0.05, 0.00, 0.72, 4), (0.33, 0.00, 0.70, -3),
    (-0.30, -0.17, 0.48, 5), (0.00, -0.17, 0.40, -8), (0.29, -0.17, 0.52, 7),
]


def srgb(h):
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)) + (1.0,)


def ring(hw, hd, c, z, dip=0.0):
    """Chamfered rectangle, 10 points CCW from front centre; dip lowers front/back centres."""
    p = [(0, -hd, z - dip), (hw - c, -hd, z), (hw, -hd + c, z), (hw, hd - c, z), (hw - c, hd, z),
         (0, hd, z - dip), (-hw + c, hd, z), (-hw, hd - c, z), (-hw, -hd + c, z), (-hw + c, -hd, z)]
    return [Vector(v) for v in p]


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


def bridge(a, b, faces):
    n = len(a)
    for i in range(n):
        j = (i + 1) % n
        faces.append((a[i], a[j], b[j], b[i]))


def build_carton():
    def half(z):  # outer half sizes at height z
        t = z / CARTON_H
        return BASE_HW + (RIM_HW - BASE_HW) * t, BASE_HD + (RIM_HD - BASE_HD) * t
    verts = []
    rings = []
    hw_f, hd_f = half(FLOOR_Z)
    for r in (ring(BASE_HW, BASE_HD, CHAMFER, 0.0),
              ring(RIM_HW, RIM_HD, CHAMFER, CARTON_H, DIP),
              ring(RIM_HW - WALL, RIM_HD - WALL, CHAMFER * 0.8, CARTON_H, DIP),
              ring(hw_f - WALL, hd_f - WALL, CHAMFER * 0.8, FLOOR_Z)):
        rings.append(list(range(len(verts), len(verts) + len(r))))
        verts += r
    ob_base, rim_o, rim_i, floor = rings
    faces = []
    bridge(ob_base, rim_o, faces)   # outer wall
    bridge(rim_o, rim_i, faces)     # rim top
    bridge(rim_i, floor, faces)     # inner wall
    faces.append(tuple(floor))      # inner floor
    faces.append(tuple(reversed(ob_base)))  # bottom
    return make_obj("carton", verts, faces, [RED] * len(faces))


def build_fries():
    verts, faces, cols = [], [], []
    z_top_rim = CARTON_H
    for x, y, h, yaw in FRIES:
        zb, zt = FRY_BOTTOM, z_top_rim + h
        b = Vector((x, y)); t = Vector((x * FAN_X, y * FAN_Y))
        a = math.radians(yaw); s = FRY / 2
        sq = [Vector((math.cos(a) * u - math.sin(a) * v, math.sin(a) * u + math.cos(a) * v))
              for u, v in ((-s, -s), (s, -s), (s, s), (-s, s))]
        base = len(verts)
        for z in (zb, zt - TIP_LEN, zt):  # sheared stick: horizontal ends, centre slides outward
            c = b.lerp(t, (z - zb) / (zt - zb))
            verts += [Vector((c.x + q.x, c.y + q.y, z)) for q in sq]
        r0, r1, r2 = [list(range(base + 4 * k, base + 4 * k + 4)) for k in range(3)]
        faces.append(tuple(reversed(r0))); cols.append(FRY_COL)
        for i in range(4):
            j = (i + 1) % 4
            faces.append((r0[i], r0[j], r1[j], r1[i])); cols.append(FRY_COL)
        for i in range(4):
            j = (i + 1) % 4
            faces.append((r1[i], r1[j], r2[j], r2[i])); cols.append(TIP_COL)
        faces.append(tuple(r2)); cols.append(TIP_COL)
    return make_obj("fries", verts, faces, cols)


# --- build ---
bpy.ops.wm.read_factory_settings(use_empty=True)
parts = [build_carton(), build_fries()]

# --- checks ---
dg = bpy.context.evaluated_depsgraph_get()
total = 0
lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3)
for ob in parts:
    me = ob.evaluated_get(dg).data
    me.calc_loop_triangles()
    tris = len(me.loop_triangles); total += tris
    for v in me.vertices:
        co = ob.matrix_world @ v.co
        lo = Vector(map(min, lo, co)); hi = Vector(map(max, hi, co))
    colset = sorted({"%02X%02X%02X" % tuple(round(c * 255) for c in d.color_srgb[:3])
                     for d in me.color_attributes["Col"].data})
    print(f"CHECK part={ob.name} tris={tris} colours={colset} materials={len(me.materials)}")
size = hi - lo
print(f"CHECK parts={len(parts)} total_tris={total} (budget 300)")
print(f"CHECK bounds Roblox X={size.x:.3f} Y={size.z:.3f} Z={size.y:.3f} (spec 1.25 x 2.0 x 0.9)")
print(f"CHECK min={tuple(round(c, 3) for c in lo)} max={tuple(round(c, 3) for c in hi)}")
assert total <= 300 and len(parts) == 2

# --- save + export ---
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
sc.display.shading.background_type = 'VIEWPORT'
sc.render.resolution_x = sc.render.resolution_y = 512
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
sc.collection.objects.link(cam); sc.camera = cam
cam.data.type = 'ORTHO'; cam.data.ortho_scale = 2.6
centre = Vector((0, 0, 1.0))
views = {"front": (0, -10, 0), "side": (10, 0, 0), "top": (0, 0, 10), "three_quarter": (6, -6, 5)}
for name, d in views.items():
    cam.location = centre + Vector(d)
    cam.rotation_euler = (centre - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(OUT, f"preview_{name}.png")
    bpy.ops.render.render(write_still=True)
bpy.data.objects.remove(cam)  # keep the .blend as saved above (camera not in it)
