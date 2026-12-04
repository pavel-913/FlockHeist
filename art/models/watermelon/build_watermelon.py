# Whole watermelon with one lengthwise wedge cut out. Rebuilds the whole model from an empty scene.
# Run: blender.exe -b --factory-startup --python build_watermelon.py
# 1 Blender unit = 1 stud. Blender Z up; FBX export converts to Roblox Y up.
# Two objects: Melon (melon with a 90 deg gap on top, leaning to the back, +Y) and Wedge (the cut-out
# wedge, swung up 60 deg like a lid on the gap's back rind edge, red face turned to the front camera).
# Both have their origin at the melon's base centre on the ground.
# Helpers srgb/make_obj copied from ../pizza (not imported, so that folder stays untouched).
import bpy, bmesh, os, math
from mathutils import Vector, Matrix

OUT = os.path.dirname(os.path.abspath(__file__))
NAME = "watermelon"

# --- spec numbers ---
RIND, STRIPE, FLESH, SEED = "5FD13B", "3B6D11", "C8352B", "1E1E24"
TRI_BUDGET = 800
BOX = 4.0
# --- not in spec, chosen here (reported) ---
LENGTH = 3.8                      # long axis, Blender X (Roblox X)
DIAM = 3.0                        # the two short axes
SEGS = 16                         # rind+stripe pairs round the long axis
RIND_DEG, STRIPE_DEG = 14.5, 8.0  # uneven meridians: thin dark stripe on a wider rind band
OFFSET_DEG = 11.25                # first pair starts here (phi=0 is +Y, 90 is up)
RING_T = [30, 60, 90, 120, 150]   # ellipse profile angles of the rings along the long axis
CAP_R = 0.4                       # flat end caps instead of pointed poles
WEDGE_PAIRS = range(0, 4)         # 4 pairs = 90 deg gap: 11.25..101.25, both melon cut faces look up
HINGE_EDGE = "back"               # lid swings open on this rind edge of the gap
HINGE_DEG = -60                   # swing about +X (negative opens a back-hinged lid)
LIFT = 0.0                        # no lift: 0.1 more would break the 4-stud height
RIND_IN = 0.88                    # flesh = cut face scaled to 88 %, the outer 12 % is a green rind band
SEED_POS = [(-1.1, 0.5), (-0.35, 0.66), (0.4, 0.45), (1.1, 0.58)]  # (x, fraction of radius) on each cut face
SEED_LEN, SEED_W, SEED_H = 0.32, 0.18, 0.06

RX, RR = LENGTH / 2, DIAM / 2
PAIR = 360 / SEGS
assert abs(RIND_DEG + STRIPE_DEG - PAIR) < 1e-9
# meridian angles (deg), increasing, two per pair: rind start, stripe start
MER = [OFFSET_DEG + PAIR * k + d for k in range(SEGS) for d in (0, RIND_DEG)] + [OFFSET_DEG + 360]
STRIP_COL = [RIND, STRIPE] * SEGS
C = Vector((0, 0, -RR * min(math.sin(math.radians(a)) for a in MER)))  # melon centre, lowest vertex on the ground
PROFILE = [(-RX, CAP_R)] + [(-RX * math.cos(math.radians(t)), RR * math.sin(math.radians(t))) for t in RING_T] + [(RX, CAP_R)]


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
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)  # every island is closed, so this is reliable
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


def radial(deg):   # unit vector round the long axis
    a = math.radians(deg)
    return Vector((0, math.cos(a), math.sin(a)))


def part_geometry(m0, m1):
    """Rind strips between meridian indices m0..m1 (into MER). Full ring if m1 - m0 == 2*SEGS,
    else closed by two flesh cut faces. Returns verts, faces, cols."""
    verts, faces, cols = [], [], []

    def add(v):
        verts.append(Vector(v)); return len(verts) - 1

    full = m1 - m0 == 2 * SEGS
    ms = list(range(m0, m1 + (0 if full else 1)))
    ang = lambda m: MER[m % (2 * SEGS)] + 360 * (m // (2 * SEGS))
    cap_l, cap_r = add(C + Vector((-RX, 0, 0))), add(C + Vector((RX, 0, 0)))
    mer = {m: [add(C + Vector((x, 0, 0)) + r * radial(ang(m))) for x, r in PROFILE] for m in ms}
    nxt = lambda m: ms[0] if full and m == ms[-1] else m + 1
    for m in (ms if full else ms[:-1]):                      # rind strips, end caps as flat fans
        a, b = mer[m], mer[nxt(m)]
        col = STRIP_COL[m % (2 * SEGS)]
        faces.append((cap_l, b[0], a[0])); cols.append(col)
        faces.append((cap_r, a[-1], b[-1])); cols.append(col)
        for k in range(len(PROFILE) - 1):
            faces.append((a[k], b[k], b[k + 1], a[k + 1])); cols.append(col)
    if full:
        return verts, faces, cols

    in_l, in_r = add(C + Vector((-RX * RIND_IN, 0, 0))), add(C + Vector((RX * RIND_IN, 0, 0)))
    for m, side in ((ms[0], -1), (ms[-1], 1)):                # two cut faces
        phi = math.radians(ang(m))
        outer = [cap_l] + mer[m] + [cap_r]
        inner = [in_l] + [add(C + (verts[v] - C) * RIND_IN) for v in mer[m]] + [in_r]
        for i in range(len(outer) - 1):
            faces.append((outer[i], outer[i + 1], inner[i + 1], inner[i])); cols.append(RIND)
        faces.append(inner); cols.append(FLESH)
        n = side * Vector((0, -math.sin(phi), math.cos(phi)))  # out of the part, across the cut
        r_dir = radial(ang(m))
        for x, f in SEED_POS:                                  # seeds: flat teardrop pyramids
            r = f * RR * math.sqrt(1 - (x / RX) ** 2)
            base = C + Vector((x, 0, 0)) + r * r_dir + 0.005 * n
            tri = [add(base + SEED_LEN * 0.6 * r_dir),
                   add(base - SEED_LEN * 0.4 * r_dir + Vector((SEED_W / 2, 0, 0))),
                   add(base - SEED_LEN * 0.4 * r_dir - Vector((SEED_W / 2, 0, 0)))]
            apex = add(base + SEED_H * n)
            faces.append(tri); cols.append(SEED)
            for i in range(3):
                faces.append((tri[i], tri[(i + 1) % 3], apex)); cols.append(SEED)
    return verts, faces, cols


# --- build ---
bpy.ops.wm.read_factory_settings(use_empty=True)
g0, g1 = 2 * WEDGE_PAIRS[0], 2 * (WEDGE_PAIRS[-1] + 1)         # gap meridian indices
melon = make_obj("Melon", *part_geometry(g1, g0 + 2 * SEGS))
hinge = C + RR * radial(MER[g0 if HINGE_EDGE == "back" else g1])  # rind edge of the gap the lid swings on
lid = Matrix.Translation((0, 0, LIFT)) @ Matrix.Translation(hinge) @ Matrix.Rotation(
    math.radians(HINGE_DEG), 4, 'X') @ Matrix.Translation(-hinge)
v, f, c = part_geometry(g0, g1)
wedge = make_obj("Wedge", [lid @ p for p in v], f, c)
parts = [melon, wedge]

# --- checks ---
total = 0
lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3)
for ob in parts:
    me = ob.data
    me.calc_loop_triangles()
    tris = len(me.loop_triangles); total += tris
    plo = Vector((1e9,) * 3); phi_ = Vector((-1e9,) * 3)
    for vx in me.vertices:
        co = ob.matrix_world @ vx.co
        plo = Vector(map(min, plo, co)); phi_ = Vector(map(max, phi_, co))
    lo = Vector(map(min, lo, plo)); hi = Vector(map(max, hi, phi_))
    colset = sorted({"%02X%02X%02X" % tuple(round(x * 255) for x in d.color_srgb[:3])
                     for d in me.color_attributes["Col"].data})
    print(f"CHECK part={ob.name} tris={tris} colours={colset} materials={len(me.materials)} "
          f"min={tuple(round(x, 3) for x in plo)} max={tuple(round(x, 3) for x in phi_)}")
size = hi - lo
print(f"CHECK parts={len(parts)} total_tris={total} (budget {TRI_BUDGET})")
print(f"CHECK bounds Roblox X={size.x:.3f} Y={size.z:.3f} Z={size.y:.3f} (spec fits in 4 x 4 x 4)")
print(f"CHECK min={tuple(round(x, 3) for x in lo)} max={tuple(round(x, 3) for x in hi)}")
assert total <= TRI_BUDGET
assert all(s <= BOX + 1e-4 for s in size) and abs(lo.z) < 1e-6
assert all(-BOX / 2 - 1e-4 <= x for x in (lo.x, lo.y)) and all(x <= BOX / 2 + 1e-4 for x in (hi.x, hi.y))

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
cam.data.type = 'ORTHO'; cam.data.ortho_scale = 5.5
centre = Vector((0, 0, 2.0))
views = {"front": (0, -20, 0), "side": (20, 0, 0), "top": (0, 0, 20), "three_quarter": (12, -12, 10)}
for name, d in views.items():
    cam.location = centre + Vector(d)
    cam.rotation_euler = (centre - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(OUT, f"preview_{name}.png")
    bpy.ops.render.render(write_still=True)
bpy.data.objects.remove(cam)  # .blend was saved above without the camera
