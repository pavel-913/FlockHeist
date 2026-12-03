# Wedding cake: three stacked tiers and a pigeon figurine topper. Rebuilds the whole model from an empty scene.
# Run: blender.exe -b --factory-startup --python build_wedding_cake.py
# 1 Blender unit = 1 stud. Blender Z up; FBX export converts to Roblox Y up. Front is -Y (the pigeon faces it).
# Helpers srgb/make_obj copied from ../pizza (not imported, so each folder stands alone).
import bpy, bmesh, os, math
from mathutils import Vector, Matrix

OUT = os.path.dirname(os.path.abspath(__file__))
NAME = "wedding_cake"

# --- spec numbers ---
WIDTH = 7.0
TOTAL_H = 9.0
FROSTING, TRIM, TOPPER = "FFF4E0", "FF7FAE", "86828F"
TRI_MIN, TRI_MAX = 800, 2000
# --- not in spec, chosen here (reported) ---
SIDES = 16            # tier polygon sides (a vertex on +-X and +-Y, so the bottom band is exactly 7 wide)
BAND_OUT = 0.2        # pink base band sticks out this far from the tier wall
BAND_H = 0.3          # pink base band height
BEAD_R = 0.25         # pink bead (octahedron) radius on each tier's top edge
BEAD_IN = 0.05        # beads sit this far inside the wall line so the bottom tier stays 7 wide
# (name, wall radius, height); bottom radius = WIDTH/2 - BAND_OUT
TIERS = [("tier_bottom", 3.3, 2.8), ("tier_middle", 2.5, 2.2), ("tier_top", 1.7, 1.8)]
TOPPER_H = TOTAL_H - sum(h for _, _, h in TIERS)  # 2.2
PIGEON_DESIGN_H = 1.7  # pigeon numbers below are drawn for this height, then scaled uniformly to TOPPER_H
# pigeon figurine, all in studs relative to the top of the top tier (z=0), facing -Y
BODY_C, BODY_R = (0.0, 0.15), (0.45, 0.7, 0.45)   # (y, ) centre and x/y/z radii; sits on z=0
HEAD_Y, HEAD_R = -0.45, 0.32                       # head centre y, radius; top of head = PIGEON_DESIGN_H
NECK = ((-0.25, 0.7, 0.28), (-0.42, 1.25, 0.2))   # (y, z, radius) bottom and top of the 6-sided neck
BEAK_LEN, BEAK_W = 0.22, 0.1
TAIL = (0.6, 1.25, 0.35, 0.6, 0.1)                # start y, end y, end z, end width, half thickness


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

    def ring(self, r, z, n=SIDES, cx=0.0, cy=0.0):
        base = len(self.v)
        self.v += [Vector((cx + r * math.cos(2 * math.pi * i / n), cy + r * math.sin(2 * math.pi * i / n), z))
                   for i in range(n)]
        return list(range(base, base + n))

    def bridge(self, a, b, col):
        n = len(a)
        for i in range(n):
            j = (i + 1) % n
            self.f.append((a[i], a[j], b[j], b[i])); self.c.append(col)

    def cap(self, r, col):
        self.f.append(tuple(r)); self.c.append(col)

    def octa(self, p, s, col):
        base = len(self.v)
        self.v += [p + Vector(d) * s for d in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1))]
        for a in (0, 1):
            for b in (2, 3):
                for c in (4, 5):
                    self.f.append((base + a, base + b, base + c)); self.c.append(col)

    def ellipsoid(self, centre, radii, u, v, col):
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=u, v_segments=v, radius=1.0)
        base = len(self.v)
        self.v += [Vector((centre[0] + p.co.x * radii[0], centre[1] + p.co.y * radii[1], centre[2] + p.co.z * radii[2]))
                   for p in bm.verts]
        for fc in bm.faces:
            self.f.append(tuple(base + p.index for p in fc.verts)); self.c.append(col)
        bm.free()


def build_tier(name, r, h, z0):
    m = Mesh()
    bot, top = m.ring(r, z0), m.ring(r, z0 + h)
    m.bridge(bot, top, FROSTING); m.cap(top, FROSTING); m.cap(bot, FROSTING)
    b0, b1 = m.ring(r + BAND_OUT, z0), m.ring(r + BAND_OUT, z0 + BAND_H)   # pink base band
    t1 = m.ring(r, z0 + BAND_H)
    m.bridge(b0, b1, TRIM); m.bridge(b1, t1, TRIM); m.bridge(bot, b0, TRIM)
    for i in range(SIDES):                                                   # pink beads on the top edge
        a = 2 * math.pi * (i + 0.5) / SIDES
        m.octa(Vector(((r - BEAD_IN) * math.cos(a), (r - BEAD_IN) * math.sin(a), z0 + h)), BEAD_R, TRIM)
    return make_obj(name, m.v, m.f, m.c)


def build_topper(z0):
    m = Mesh()
    m.ellipsoid((0, BODY_C[1], z0 + BODY_R[2]), BODY_R, 8, 6, TOPPER)
    m.ellipsoid((0, HEAD_Y, z0 + PIGEON_DESIGN_H - HEAD_R), (HEAD_R,) * 3, 6, 4, TOPPER)
    (y0, zn0, r0), (y1, zn1, r1) = NECK
    m.bridge(m.ring(r0, z0 + zn0, 6, 0, y0), m.ring(r1, z0 + zn1, 6, 0, y1), TOPPER)
    hz = z0 + PIGEON_DESIGN_H - HEAD_R                                              # beak: 4-sided pyramid, forward
    hy = HEAD_Y - HEAD_R * 0.85
    base = len(m.v)
    m.v += [Vector((x, hy, hz + zz)) for x, zz in ((-BEAK_W, 0), (0, -BEAK_W), (BEAK_W, 0), (0, BEAK_W))]
    m.v.append(Vector((0, hy - BEAK_LEN, hz - 0.05)))
    for i in range(4):
        m.f.append((base + i, base + (i + 1) % 4, base + 4)); m.c.append(TOPPER)
    ty0, ty1, tz1, tw, tt = TAIL                                             # tail: flat tapered fan, sloping down
    tz0 = z0 + BODY_R[2] + 0.1
    base = len(m.v)
    for y, z, w in ((ty0, tz0, 0.2), (ty1, z0 + tz1, tw)):
        m.v += [Vector((sx * w, y, z + sz * tt)) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    lo, hi = list(range(base, base + 4)), list(range(base + 4, base + 8))
    m.bridge(lo, hi, TOPPER); m.cap(hi, TOPPER)
    s = TOPPER_H / PIGEON_DESIGN_H
    m.v = [Vector((v.x * s, v.y * s, z0 + (v.z - z0) * s)) for v in m.v]
    return make_obj("topper", m.v, m.f, m.c)


# --- build ---
bpy.ops.wm.read_factory_settings(use_empty=True)
parts, z = [], 0.0
for name, r, h in TIERS:
    parts.append(build_tier(name, r, h, z)); z += h
parts.append(build_topper(z))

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
print(f"CHECK parts={len(parts)} total_tris={total} (budget {TRI_MIN}-{TRI_MAX})")
print(f"CHECK bounds Roblox X={size.x:.3f} Y={size.z:.3f} Z={size.y:.3f} (spec 7 x 9 x 7)")
print(f"CHECK min={tuple(round(c, 3) for c in lo)} max={tuple(round(c, 3) for c in hi)}")
assert TRI_MIN <= total <= TRI_MAX and [p.name for p in parts] == ["tier_bottom", "tier_middle", "tier_top", "topper"]
assert abs(size.x - WIDTH) < 1e-4 and abs(size.y - WIDTH) < 1e-4 and abs(size.z - TOTAL_H) < 1e-4 and abs(lo.z) < 1e-6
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
cam.data.type = 'ORTHO'; cam.data.ortho_scale = 11.0
centre = Vector((0, 0, 4.5))
views = {"front": (0, -30, 0), "side": (30, 0, 0), "top": (0, 0, 30), "three_quarter": (18, -18, 14)}
for name, d in views.items():
    cam.location = centre + Vector(d)
    cam.rotation_euler = (centre - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(OUT, f"preview_{name}.png")
    bpy.ops.render.render(write_still=True)
bpy.data.objects.remove(cam)  # .blend was saved above without the camera
