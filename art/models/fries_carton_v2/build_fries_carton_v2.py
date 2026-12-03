# Fries carton v2. Rebuilds the whole model from an empty scene.
# Run: blender.exe -b --factory-startup --python build_fries_carton_v2.py
# 1 Blender unit = 1 stud. Blender Z up; FBX export converts to Roblox Y up.
# Helpers srgb/ring/make_obj/bridge copied from ../fries_carton_script (not imported, so that folder stays untouched).
import bpy, bmesh, os, math
from mathutils import Vector, Matrix

OUT = os.path.dirname(os.path.abspath(__file__))
NAME = "fries_carton_v2"

# --- spec numbers ---
CARTON_H = 1.2
TOTAL_H = 2.0
RIM_HW, RIM_HD = 1.25 / 2, 0.9 / 2
BASE_HW, BASE_HD = 0.95 / 2, 0.7 / 2
CHAMFER = 0.1
FRY = 0.25
RED, FRY_COL, TIP_COL = "D32F25", "F5B323", "D98312"
# --- not in spec, reused from fries_carton_script (reported) ---
DIP = 0.15        # depth of the V dip, front and back
WALL = 0.05       # wall thickness
FLOOR_Z = 0.1     # inner floor height
FRY_BOTTOM = 0.5  # stick bottoms, hidden inside the carton
TIP_LEN = 0.1     # dark top-end band, measured along the stick

# (bottom x, bottom y, height above rim, lean toward +X deg, lean toward +Y deg, yaw deg); front is -Y.
# Height = top of the stick (highest vertex) minus rim height 1.2. Tallest 0.80 so overall height is exactly 2.0.
ROW_Y = 0.15  # back/front row offset. 0.2 was tried: with the 5-6 deg lean the tops poke 0.031 past the 0.9 rim depth.
# Heights spread evenly 0.40..0.80 in 0.05 steps; front row shortest.
FRIES = {
    "fries_back": [   # back row + middle row (6 sticks)
        (-0.25, ROW_Y, 0.65, -9, 6, 8), (0.00, ROW_Y, 0.80, 0, 5, -5), (0.25, ROW_Y, 0.60, 9, 6, 6),
        (-0.25, 0.00, 0.55, -10, 0, -7), (0.03, 0.00, 0.75, 2, 0, 4), (0.25, 0.00, 0.70, 10, 0, -3),
    ],
    "fries_front": [  # front row (3 sticks)
        (-0.25, -ROW_Y, 0.45, -9, -6, 5), (0.00, -ROW_Y, 0.40, 0, -5, -8), (0.25, -ROW_Y, 0.50, 9, -6, 7),
    ],
}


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
    verts, rings = [], []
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


def build_fries(name, sticks):
    """Straight square sticks tilted outward (fan). No bottom cap: it sits hidden in the carton."""
    verts, faces, cols = [], [], []
    s = FRY / 2
    sq = [Vector((u, v, 0)) for u, v in ((-s, -s), (s, -s), (s, s), (-s, s))]
    for x, y, h, tilt_x, tilt_y, yaw in sticks:
        # tilt_x leans the top toward +X, tilt_y toward +Y
        rot = (Matrix.Rotation(math.radians(tilt_x), 3, 'Y') @ Matrix.Rotation(-math.radians(tilt_y), 3, 'X')
               @ Matrix.Rotation(math.radians(yaw), 3, 'Z'))
        axis = rot @ Vector((0, 0, 1))
        corners = [rot @ q for q in sq]
        # length so the highest top corner lands exactly at rim + h
        top_z = CARTON_H + h
        length = (top_z - FRY_BOTTOM - max(c.z for c in corners)) / axis.z
        b = Vector((x, y, FRY_BOTTOM))
        base = len(verts)
        for d in (0.0, length - TIP_LEN, length):
            verts += [b + axis * d + c for c in corners]
        r0, r1, r2 = [list(range(base + 4 * k, base + 4 * k + 4)) for k in range(3)]
        for lo_r, hi_r, col in ((r0, r1, FRY_COL), (r1, r2, TIP_COL)):
            for i in range(4):
                j = (i + 1) % 4
                faces.append((lo_r[i], lo_r[j], hi_r[j], hi_r[i])); cols.append(col)
        faces.append(tuple(r2)); cols.append(TIP_COL)
    return make_obj(name, verts, faces, cols)


# --- build ---
bpy.ops.wm.read_factory_settings(use_empty=True)
parts = [build_carton()] + [build_fries(n, s) for n, s in FRIES.items()]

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
print(f"CHECK parts={len(parts)} total_tris={total} (budget 300)")
print(f"CHECK bounds Roblox X={size.x:.3f} Y={size.z:.3f} Z={size.y:.3f} (spec 1.25 x 2.0 x 0.9)")
print(f"CHECK min={tuple(round(c, 3) for c in lo)} max={tuple(round(c, 3) for c in hi)}")
assert total <= 300 and len(parts) == 3
assert sum(len(s) for s in FRIES.values()) == 9
assert sorted(f[2] for s in FRIES.values() for f in s) == [round(0.40 + 0.05 * i, 2) for i in range(9)]
assert max(-lo.x, hi.x) <= RIM_HW + 1e-4 and max(-lo.y, hi.y) <= RIM_HD + 1e-4  # fries inside the rim footprint
assert size.x <= 1.25 + 1e-4 and size.y <= 0.9 + 1e-4 and abs(size.z - TOTAL_H) < 1e-4 and abs(lo.z) < 1e-6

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
bpy.data.objects.remove(cam)  # .blend was saved above without the camera
