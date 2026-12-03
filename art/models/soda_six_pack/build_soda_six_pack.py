# Soda six-pack. Rebuilds the whole model from an empty scene.
# Run: blender.exe -b --factory-startup --python build_soda_six_pack.py
# 1 Blender unit = 1 stud. Blender Z up; FBX export converts to Roblox Y up.
# Roblox X = Blender X, Roblox Y (up) = Blender Z, Roblox Z (depth) = Blender Y.
# Helpers srgb/make_obj copied from ../fries_carton_v2 (the approved template).
import bpy, bmesh, os, math
from mathutils import Vector

OUT = os.path.dirname(os.path.abspath(__file__))
NAME = "soda_six_pack"

# --- spec numbers ---
SIZE_X, SIZE_H, SIZE_Z = 2.4, 1.6, 1.6
COLS, ROWS = 3, 2
BUDGET = 400
CAN, BAND, TOP, HOLDER = "2E8BFF", "FFF4E0", "C9C6BD", "F2F2F2"
CAN_R = SIZE_X / COLS / 2    # can apothem 0.4: cans touch flat to flat and fill the box exactly
# --- not in spec, chosen here (reported) ---
BAND_Z0, BAND_Z1 = 0.55, 0.95  # light band on the can
SHOULDER_Z = 1.4               # can body ends, grey shoulder tapers up to the lid at SIZE_H
LID_R = 0.3                    # lid apothem
HOLDER_Z0, HOLDER_Z1 = 1.4, 1.5
HOLDER_W = 0.08                # width of the holder frame and bars
UP_PLATE_Z = 0.01              # up-facing gap filler, lifted off the down-facing bottom plate to avoid z-fighting
# No per-can bottoms (one bottom plate closes the pack instead), and the flat sides where two cans touch are left out:
# both hidden, this keeps the pack under 400 triangles.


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


def add(verts, pts):
    i = len(verts); verts += pts
    return list(range(i, i + len(pts)))


def oct_ring(cx, cy, r, z):
    """8-gon, flat sides facing +-X and +-Y (r = apothem). Side k runs from vertex k to k+1, facing 45k + 45 deg."""
    rv = r / math.cos(math.radians(22.5))
    return [Vector((cx + rv * math.cos(math.radians(22.5 + 45 * k)),
                    cy + rv * math.sin(math.radians(22.5 + 45 * k)), z)) for k in range(8)]


def build():
    verts, faces, cols = [], [], []
    centres = [((c - (COLS - 1) / 2) * 2 * CAN_R, (r - (ROWS - 1) / 2) * 2 * CAN_R)
               for c in range(COLS) for r in range(ROWS)]
    for cx, cy in centres:
        rings = [add(verts, oct_ring(cx, cy, CAN_R, z)) for z in (0.0, BAND_Z0, BAND_Z1, SHOULDER_Z)]
        rings.append(add(verts, oct_ring(cx, cy, LID_R, SIZE_H)))
        for row, col in enumerate((CAN, BAND, CAN, TOP)):
            a, b = rings[row], rings[row + 1]
            for k in range(8):
                ang = math.radians(45 * k + 45)
                nb = (round(cx + 2 * CAN_R * math.cos(ang), 3), round(cy + 2 * CAN_R * math.sin(ang), 3))
                if row < 3 and k % 2 == 1 and nb in {(round(x, 3), round(y, 3)) for x, y in centres}:
                    continue  # flat side pressed against the next can
                j = (k + 1) % 8
                faces.append((a[k], a[j], b[j], b[k])); cols.append(col)
        faces.append(tuple(rings[-1])); cols.append(TOP)
    # holder: open frame around the pack plus one bar along X and two along Y between the cans
    hx, hy, w = SIZE_X / 2, SIZE_Z / 2, HOLDER_W
    def rect(x, y, z):
        return [Vector(p) for p in ((-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z))]
    o0, o1 = add(verts, rect(hx, hy, HOLDER_Z0)), add(verts, rect(hx, hy, HOLDER_Z1))
    i0, i1 = add(verts, rect(hx - w, hy - w, HOLDER_Z0)), add(verts, rect(hx - w, hy - w, HOLDER_Z1))
    for a, b in ((o0, o1), (o1, i1), (i1, i0), (i0, o0)):  # outer side, top, inner side, bottom
        for k in range(4):
            j = (k + 1) % 4
            faces.append((a[k], a[j], b[j], b[k])); cols.append(HOLDER)
    bars = [((-hx + w, -w / 2), (hx - w, w / 2))] + \
           [((x - w / 2, -hy + w), (x + w / 2, hy - w)) for x in (-CAN_R, CAN_R)]
    for (x0, y0), (x1, y1) in bars:  # top and two long sides; ends sit inside the frame, no bottom
        b0 = add(verts, [Vector(p) for p in ((x0, y0, HOLDER_Z0), (x1, y0, HOLDER_Z0), (x1, y1, HOLDER_Z0), (x0, y1, HOLDER_Z0))])
        b1 = add(verts, [Vector(p) for p in ((x0, y0, HOLDER_Z1), (x1, y0, HOLDER_Z1), (x1, y1, HOLDER_Z1), (x0, y1, HOLDER_Z1))])
        faces.append(tuple(b1)); cols.append(HOLDER)
        long_sides = (0, 2) if x1 - x0 > y1 - y0 else (1, 3)
        for k in long_sides:
            j = (k + 1) % 4
            faces.append((b0[k], b0[j], b1[j], b1[k])); cols.append(HOLDER)
    # bottom plate: chamfered rectangle through the corner cans' outer vertices, closes the cans and the
    # diamond gaps; wound clockwise seen from above so it faces down
    c = CAN_R - CAN_R * math.tan(math.radians(22.5))  # chamfer 0.234
    plate = [(hx, -hy + c), (hx - c, -hy), (-hx + c, -hy), (-hx, -hy + c),
             (-hx, hy - c), (-hx + c, hy), (hx - c, hy), (hx, hy - c)]
    faces.append(tuple(add(verts, [Vector((x, y, 0.0)) for x, y in plate]))); cols.append(CAN)
    # same plate facing up, just above the ground: fills the diamond gaps seen from above, hidden inside the cans elsewhere
    faces.append(tuple(add(verts, [Vector((x, y, UP_PLATE_Z)) for x, y in reversed(plate)]))); cols.append(CAN)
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
# bottom closed: downward faces at z = 0 cover the whole chamfered footprint
me = parts[0].data
cham = CAN_R - CAN_R * math.tan(math.radians(22.5))
foot = SIZE_X * SIZE_Z - 2 * cham * cham
down = sum(p.area for p in me.polygons
           if p.normal.z < -0.999 and all(abs(me.vertices[v].co.z) < 1e-6 for v in p.vertices))
print(f"CHECK bottom down-facing area={down:.4f} footprint={foot:.4f}")
assert abs(down - foot) < 1e-4
up = sum(p.area for p in me.polygons
         if p.normal.z > 0.999 and all(abs(me.vertices[v].co.z - UP_PLATE_Z) < 1e-6 for v in p.vertices))
print(f"CHECK gap filler up-facing area={up:.4f} footprint={foot:.4f}")
assert abs(up - foot) < 1e-4
# holder frame closed: no open edges at holder height (bars stay open underneath by design, so skip their edges)
bm = bmesh.new(); bm.from_mesh(me)
frame_open = [e for e in bm.edges if e.is_boundary and all(abs(v.co.z - HOLDER_Z0) < 1e-6 for v in e.verts)
              and all(min(abs(abs(v.co.x) - SIZE_X / 2), abs(abs(v.co.x) - SIZE_X / 2 + HOLDER_W)) < 1e-6 and
                      min(abs(abs(v.co.y) - SIZE_Z / 2), abs(abs(v.co.y) - SIZE_Z / 2 + HOLDER_W)) < 1e-6
                      for v in e.verts)]  # both ends on frame corners (outer or inner rectangle)
bm.free()
print(f"CHECK open frame edges at holder bottom={len(frame_open)}")
assert not frame_open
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
cam.data.type = 'ORTHO'; cam.data.ortho_scale = 3.2
centre = Vector((0, 0, SIZE_H / 2))
views = {"front": (0, -10, 0), "side": (10, 0, 0), "top": (0, 0, 10), "three_quarter": (6, -6, 5)}
for name, d in views.items():
    cam.location = centre + Vector(d)
    cam.rotation_euler = (centre - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(OUT, f"preview_{name}.png")
    bpy.ops.render.render(write_still=True)
bpy.data.objects.remove(cam)  # .blend was saved above without the camera
