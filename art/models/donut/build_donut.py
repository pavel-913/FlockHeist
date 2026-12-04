# Donut: faceted ring with a pink frosting top and six sprinkles. Rebuilds the whole model from an empty scene.
# Run: blender.exe -b --factory-startup --python build_donut.py
# 1 Blender unit = 1 stud. Blender Z up; FBX export converts to Roblox Y up.
# One object "Donut", origin at the centre of the base on the ground, transforms applied (none set).
# Helpers srgb/make_obj copied from ../pizza (not imported, so that folder stays untouched).
import bpy, bmesh, os, math
from mathutils import Vector

OUT = os.path.dirname(os.path.abspath(__file__))
NAME = "donut"

# --- spec numbers ---
WIDTH, HEIGHT = 1.6, 0.6          # Roblox X/Z 1.6, Y 0.6
DOUGH, FROSTING, SPR_CREAM, SPR_BLUE = "E9A857", "FF7FAE", "FFF4E0", "2E8BFF"
TRI_BUDGET = 300
# --- not in spec, chosen here (reported) ---
SEGS = 12                         # sides round the ring
FROST_TOP = 0.52                  # flat frosting top; sprinkles reach HEIGHT
# cross-section (radius, z, colour of the band from this point to the next), closed loop
PROFILE = [
    (0.45, 0.00, DOUGH),     # bottom
    (0.64, 0.00, DOUGH),     # lower outer chamfer
    (0.76, 0.16, DOUGH),     # outer dough wall
    (0.76, 0.30, FROSTING),  # underside of the frosting lip
    (0.80, 0.30, FROSTING),  # frosting outer edge
    (0.80, 0.38, FROSTING),  # upper outer chamfer
    (0.64, FROST_TOP, FROSTING),  # flat top
    (0.44, FROST_TOP, FROSTING),  # upper inner chamfer
    (0.30, 0.40, FROSTING),  # inner frosting edge
    (0.30, 0.32, DOUGH),     # inner dough wall
    (0.30, 0.16, DOUGH),     # lower inner chamfer
]
SPR_LEN, SPR_W = 0.20, 0.08
# (angle deg round the ring, radius, yaw deg off the tangent, colour)
SPRINKLES = [(15, 0.54, 20, SPR_CREAM), (75, 0.55, -35, SPR_BLUE), (140, 0.53, 50, SPR_CREAM),
             (200, 0.54, -15, SPR_BLUE), (255, 0.55, 40, SPR_CREAM), (320, 0.53, -45, SPR_BLUE)]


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


def donut_geometry():
    verts, faces, cols = [], [], []

    def add(v):
        verts.append(Vector(v)); return len(verts) - 1

    angs = [2 * math.pi * i / SEGS for i in range(SEGS)]
    rings = [[add((r * math.cos(a), r * math.sin(a), z)) for a in angs] for r, z, _ in PROFILE]
    n = len(PROFILE)
    for k in range(n):                                   # one quad band per profile edge
        k2 = (k + 1) % n
        for i in range(SEGS):
            i2 = (i + 1) % SEGS
            faces.append((rings[k][i], rings[k][i2], rings[k2][i2], rings[k2][i])); cols.append(PROFILE[k][2])

    for deg, r, yaw, col in SPRINKLES:                   # lying triangular prisms, open bottom
        a = math.radians(deg)
        c = Vector((r * math.cos(a), r * math.sin(a), FROST_TOP))
        t = a + math.pi / 2 + math.radians(yaw)
        d = Vector((math.cos(t), math.sin(t), 0)) * SPR_LEN / 2   # along the sprinkle
        s = Vector((-math.sin(t), math.cos(t), 0)) * SPR_W / 2    # across it
        up = Vector((0, 0, HEIGHT - FROST_TOP))
        e0, e1 = c - d, c + d
        a0, b0, r0 = add(e0 - s), add(e0 + s), add(e0 + up)
        a1, b1, r1 = add(e1 - s), add(e1 + s), add(e1 + up)
        for f in ((a0, a1, r1, r0), (b1, b0, r0, r1), (a0, r0, b0), (a1, b1, r1)):
            faces.append(f); cols.append(col)
    return verts, faces, cols


# --- build ---
bpy.ops.wm.read_factory_settings(use_empty=True)
ob = make_obj("Donut", *donut_geometry())

# --- checks ---
me = ob.data
me.calc_loop_triangles()
tris = len(me.loop_triangles)
lo = Vector((min(v.co[i] for v in me.vertices) for i in range(3)))
hi = Vector((max(v.co[i] for v in me.vertices) for i in range(3)))
size = hi - lo
colset = sorted({"%02X%02X%02X" % tuple(round(c * 255) for c in d.color_srgb[:3]) for d in me.color_attributes["Col"].data})
print(f"CHECK part={ob.name} tris={tris}/{TRI_BUDGET} colours={colset} materials={len(me.materials)}")
print(f"CHECK bounds Roblox X={size.x:.3f} Y={size.z:.3f} Z={size.y:.3f} (spec 1.6 x 0.6 x 1.6)")
print(f"CHECK min={tuple(round(c, 3) for c in lo)} max={tuple(round(c, 3) for c in hi)}")
assert tris <= TRI_BUDGET
assert abs(size.x - WIDTH) < 1e-4 and abs(size.y - WIDTH) < 1e-4 and abs(size.z - HEIGHT) < 1e-4 and abs(lo.z) < 1e-6
assert abs(lo.x + hi.x) < 1e-4 and abs(lo.y + hi.y) < 1e-4  # centred
assert len(colset) == 4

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
cam.data.type = 'ORTHO'; cam.data.ortho_scale = 2.0
centre = Vector((0, 0, 0.3))
views = {"front": (0, -20, 0), "side": (20, 0, 0), "top": (0, 0, 20), "three_quarter": (12, -12, 10)}
for name, d in views.items():
    cam.location = centre + Vector(d)
    cam.rotation_euler = (centre - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(OUT, f"preview_{name}.png")
    bpy.ops.render.render(write_still=True)
bpy.data.objects.remove(cam)  # .blend was saved above without the camera
