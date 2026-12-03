# Whole pizza: 8 identical slices round the centre. Rebuilds the whole model from an empty scene.
# Run: blender.exe -b --factory-startup --python build_pizza.py
# 1 Blender unit = 1 stud. Blender Z up; FBX export converts to Roblox Y up.
# FBX holds 8 objects slice_1..slice_8: same geometry, each rotated 45 deg, transforms applied,
# all with origin at the pizza centre on the ground, so the game can remove slices one by one.
# Helpers srgb/make_obj copied from ../fries_carton_v2 (not imported, so that folder stays untouched).
import bpy, bmesh, os, math
from mathutils import Vector, Matrix

OUT = os.path.dirname(os.path.abspath(__file__))
NAME = "pizza"

# --- spec numbers ---
RADIUS = 3.0
TOTAL_H = 0.6
SLICES = 8
CRUST, CHEESE, PEPPERONI = "E9A857", "F5B323", "C8352B"
SLICE_TRI_TARGET = 80
# --- not in spec, chosen here (reported) ---
ARC_SEGS = 3          # arc segments per slice (24 round the pizza)
CHEESE_Z = 0.4        # top of the cheese
CHEESE_THICK = 0.1    # cheese band seen on the cut faces
RIM_IN = 2.5          # where the raised crust starts
RIM_TOP_IN = 2.6      # inner edge of the flat crust top
RIM_TOP_OUT = 2.9     # outer edge of the flat crust top
RIM_OUT_Z = 0.45      # height of the outer crust wall before the chamfer
PEP_R = 0.3           # pepperoni disc radius
PEP_THICK = 0.06      # pepperoni disc height above the cheese
PEP_SIDES = 6
PEPS = [(1.2, -6.0), (2.0, 5.0)]  # (distance from centre, degrees off the slice bisector)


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
    bmesh.ops.triangulate(bm, faces=bm.faces)  # cut faces are concave; triangulate here, not in Roblox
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


def slice_geometry():
    """One slice spanning 0..45 deg. Returns verts, faces, per-face colours."""
    verts, faces, cols = [], [], []

    def add(v):
        verts.append(Vector(v)); return len(verts) - 1

    step = 2 * math.pi / SLICES
    angs = [step * i / ARC_SEGS for i in range(ARC_SEGS + 1)]
    prof = [(RIM_IN, CHEESE_Z), (RIM_TOP_IN, TOTAL_H), (RIM_TOP_OUT, TOTAL_H), (RADIUS, RIM_OUT_Z), (RADIUS, 0.0)]
    arcs = [[add((r * math.cos(a), r * math.sin(a), z)) for a in angs] for r, z in prof]
    c_bot, c_mid, c_top = add((0, 0, 0)), add((0, 0, CHEESE_Z - CHEESE_THICK)), add((0, 0, CHEESE_Z))

    faces.append([c_top] + arcs[0]); cols.append(CHEESE)                      # cheese top
    for k in range(len(prof) - 1):                                              # crust bands
        for i in range(ARC_SEGS):
            faces.append((arcs[k][i], arcs[k][i + 1], arcs[k + 1][i + 1], arcs[k + 1][i])); cols.append(CRUST)
    faces.append([c_bot] + arcs[-1][::-1]); cols.append(CRUST)                 # bottom
    for end in (0, ARC_SEGS):                                                   # two cut faces
        a = angs[end]
        m_rim = add((RIM_IN * math.cos(a), RIM_IN * math.sin(a), CHEESE_Z - CHEESE_THICK))
        faces.append((c_mid, m_rim, arcs[0][end], c_top)); cols.append(CHEESE)
        faces.append([c_bot] + [arcs[k][end] for k in range(len(prof) - 1, -1, -1)] + [m_rim, c_mid]); cols.append(CRUST)

    mid = step / 2
    for dist, off in PEPS:                                                      # pepperoni, open bottom
        a = mid + math.radians(off)
        cx, cy = dist * math.cos(a), dist * math.sin(a)
        ring = lambda z: [add((cx + PEP_R * math.cos(2 * math.pi * j / PEP_SIDES),
                               cy + PEP_R * math.sin(2 * math.pi * j / PEP_SIDES), z)) for j in range(PEP_SIDES)]
        lo, hi = ring(CHEESE_Z), ring(CHEESE_Z + PEP_THICK)
        for j in range(PEP_SIDES):
            k = (j + 1) % PEP_SIDES
            faces.append((lo[j], lo[k], hi[k], hi[j])); cols.append(PEPPERONI)
        faces.append(hi); cols.append(PEPPERONI)
    return verts, faces, cols


def build_slice(idx, verts, faces, cols):
    """Base slice rotated idx * 45 deg, baked into the vertices (no object transform)."""
    rot = Matrix.Rotation(2 * math.pi / SLICES * idx, 3, 'Z')
    return make_obj(f"slice_{idx + 1}", [rot @ v for v in verts], faces, cols)


# --- build ---
bpy.ops.wm.read_factory_settings(use_empty=True)
geo = slice_geometry()
parts = [build_slice(i, *geo) for i in range(SLICES)]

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
    assert abs(tris - SLICE_TRI_TARGET) <= 10
size = hi - lo
print(f"CHECK parts={len(parts)} total_tris={total} (about {SLICE_TRI_TARGET} per slice)")
print(f"CHECK bounds Roblox X={size.x:.3f} Y={size.z:.3f} Z={size.y:.3f} (spec 6 x 0.6 x 6)")
print(f"CHECK min={tuple(round(c, 3) for c in lo)} max={tuple(round(c, 3) for c in hi)}")
assert len(parts) == SLICES
assert abs(size.x - 6) < 1e-4 and abs(size.y - 6) < 1e-4 and abs(size.z - TOTAL_H) < 1e-4 and abs(lo.z) < 1e-6
assert abs(lo.x + hi.x) < 1e-4 and abs(lo.y + hi.y) < 1e-4  # centred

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
cam.data.type = 'ORTHO'; cam.data.ortho_scale = 7.0
centre = Vector((0, 0, 0.3))
views = {"front": (0, -20, 0), "side": (20, 0, 0), "top": (0, 0, 20), "three_quarter": (12, -12, 10)}
for name, d in views.items():
    cam.location = centre + Vector(d)
    cam.rotation_euler = (centre - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(OUT, f"preview_{name}.png")
    bpy.ops.render.render(write_still=True)
bpy.data.objects.remove(cam)  # .blend was saved above without the camera
