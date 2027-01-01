"""Builds the head of the players, head.glb, from two models of Blender Studio's Human Base Meshes (CC0):
the planar head, whose face is cut into clean planes, and the neck of the realistic one.
The hair is that head's own scalp, raised into locks. The paint is baked into the vertices.

    pip install bpy numpy scipy
    python build_head.py human_base_meshes_bundle.blend head.glb

The bundle is at https://www.blender.org/download/demo-files/ under asset bundles.
Blender's axes, in meters: the face looks along -Y. head.glb is in units of the game, 300 to a meter, and looks along -Z.
"""
import sys
import bpy, bmesh
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, __file__.rsplit('/', 1)[0] if '/' in __file__ else '.')
from shape import *

OUT = sys.argv[2]
VOXEL = .0011

# The head and the neck under it.
head, neck = load(['Head - Planar', 'GEO-head_sculpting_realistic'])
V, _ = read(head.data)
near = (abs(V[:, 0] - .032) < .006) & (abs(V[:, 2] - .0195) < .0035) & (V[:, 1] < -.03)
P = V[near]
fit = np.linalg.lstsq(np.c_[2 * P, np.ones(len(P))], (P ** 2).sum(1), rcond=None)[0]
EYE = fit[:3]; EYE_R = (fit[3] + EYE @ EYE) ** .5

neck.data.transform(Matrix.Translation((0, .088, -.236)) @ Matrix.Diagonal((.86, .84, .84, 1)))
bm = bmesh.new(); bm.from_mesh(neck.data)
for at, out in (((0, -.02, -.080), (0, -.8, 1)), ((0, 0, -.215), (0, 0, -1))):
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=at, plane_no=out, clear_outer=True)
    bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary])
bmesh.ops.triangulate(bm, faces=bm.faces[:])
bm.to_mesh(neck.data); bm.free()
# It stays narrow under the jaw and in the collar.
V, _ = read(neck.data)
mid = np.array([0, .062]); d = V[:, :2] - mid; far = np.hypot(*d.T)
most = .0615 + .006 * smooth(-.11, -.07, V[:, 2])
V[:, :2] = mid + d * (most / (most ** 6 + far ** 6) ** (1 / 6))[:, None]
write(neck.data, V)
join([head, neck])
head = remesh(head, VOXEL); me = head.data

# The seam under the jaw melts away. The forehead is calmer than in the study, and the other planes stay.
V, _ = read(me)
seam = np.exp(-((V[:, 2] + .088 - .8 * (V[:, 1] + .02)) / .017) ** 2)
chin = smooth(-.036, -.016, V[:, 1])
relax(me, seam * chin, 260)
V, _ = read(me)
relax(me, smooth(.045, .06, V[:, 2]) * .9, 70)
relax(me, np.full(len(V), .25), 3)

# Hair: what of the scalp grows it, by its outline seen from the side, as (y, z).
LINE = np.array([(-.060, .094), (-.030, .090), (-.012, .086), (-.006, .066), (-.008, .045), (-.004, .028), (.002, .004), (.012, .004), (.016, .030), (.030, .044),
    (.046, .040), (.056, .018), (.060, -.012), (.072, -.034), (.100, -.046), (.160, -.050), (.200, .0), (.160, .200), (-.060, .200)])
for _ in range(2):  # round its corners
    LINE = np.stack([.75 * LINE + .25 * np.roll(LINE, -1, 0), .25 * LINE + .75 * np.roll(LINE, -1, 0)], 1).reshape(-1, 2)
def lock(u, seed):
    """Rounded locks side by side, 0 in the grooves, each with its own height."""
    i = np.floor(u); f = u - i
    own = .65 + .35 * np.modf(np.abs(np.sin(i * 12.9898 + seed) * 43758.5))[0]
    return own * (1 - np.abs(2 * f - 1) ** 2.4)
def grows(P): return np.minimum(outline(P[:, 1:], LINE), (.0795 - abs(P[:, 0])) + 2 * np.maximum.reduce([P[:, 2] - .046, -.006 - P[:, 1], P[:, 1] - .066, np.zeros(len(P))]))
hair = copy(head)
trim(hair, grows, .0009)
V, N = read(hair.data)
x, y, z = V.T
grow = grows(V)
top = smooth(.072, .098, z + .25 * np.clip(y - .02, 0, 1) * 0)
PART = .030
over = x - PART + .05 * (y + .03)
bend = .004 * np.sin(y * 55 + x * 20)
up = lock((over + .42 * y + bend) / .0135 + 40, 3.)
side = lock((z + 1.1 * y + 1.2 * bend + .003 * np.sin(z * 90)) / .0125 + 40, 8.)
thick = .0045 + .0004 * side
crown = .0135 + .0058 * up + .012 * np.exp(-((y + .038) / .034) ** 2) * smooth(.055, .02, abs(x))
# The short side of the parting lies flat.
crown *= 1 - .42 * smooth(-.002, .006, over)
parting = np.exp(-(over / .0022) ** 2) * smooth(.075, .05, y)
crown -= .009 * parting
thick = thick * (1 - top) + crown * top
thick *= smooth(0, .0045, grow) * .75 + .25 * smooth(0, .03, grow)
V += N * thick[:, None]
# The front of it stands up and leans back.
lift = top * np.exp(-((y + .045) / .03) ** 2)
V[:, 1] += .006 * lift; V[:, 2] += .003 * lift
write(hair.data, V)
locks = up * top + side * (1 - top)
marks = np.c_[locks, parting * top, smooth(.088, .05, z) * smooth(-.03, .0, y)]

# Brows are hair too: a low ridge along a line, thicker toward the nose.
BROW = np.array([(.0115, .0365), (.022, .0395), (.033, .0420), (.044, .0405), (.0525, .0345)])
def brows(P):
    far, part = along(np.c_[abs(P[:, 0]), P[:, 2]], BROW)
    return np.where(P[:, 1] < 0, .0034 * (1 - .6 * part ** 1.6) - far, -1)
browmesh = copy(head); trim(browmesh, brows, .0009)
V2, N2 = read(browmesh.data)
write(browmesh.data, V2 + N2 * (.0002 + .0013 * np.sqrt(np.clip(brows(V2) / .003, 0, 1)))[:, None])


V, N = read(me); x, y, z = V.T; ax = abs(x)
skin = np.tile(linear(226, 172, 138), (len(V), 1))
def paint(color, much):
    global skin
    skin += (color - skin) * np.clip(much, 0, 1)[:, None]
def spot(cx, cy, cz, r):
    return np.exp(-(((ax - cx) ** 2 + (y - cy) ** 2 + (z - cz) ** 2) / r ** 2))
front = smooth(.02, -.01, y)
paint(linear(238, 190, 148), .55 * smooth(.04, .07, z))                      # the forehead is lighter and yellower
paint(linear(212, 120, 96), .36 * spot(.045, -.03, -.022, .024))             # cheeks
paint(linear(214, 122, 98), .32 * spot(0, -.078, -.012, .013))                # the tip of the nose
paint(linear(210, 116, 96), .5 * smooth(.074, .082, ax) * (z > -.03) * (z < .05))   # ears
paint(linear(176, 134, 114), .4 * smooth(-.022, -.045, z - .35 * np.clip(ax - .03, 0, 1)) * smooth(.045, .02, y) * smooth(-.105, -.088, z))  # a shaved jaw
paint(linear(168, 104, 88), .55 * spot(.0283, -.045, .0221, .0185))          # around the eyes
# The lips end where the face has its edge around them, and meet in the groove: how high each line is, from the middle to the corner.
OUT_X = [0, .004, .008, .012, .016, .019, .022, .025, .027]
high, line, low = (np.interp(ax, OUT_X, np.array(h) / 1000) for h in (
    [-40.2, -38.4, -37.4, -38.2, -39.7, -41.3, -43, -44.4, -45.6], [-45.7, -45, -44, -44.7, -45.1, -45.2, -45.5, -45.7, -45.8], [-51.2, -51.2, -51.2, -50.6, -49.4, -48.2, -47.2, -46.4, -45.9]))
mouth = smooth(high + .0005, high - .0008, z) * smooth(low - .0008, low + .0008, z) * (ax < .027) * (y < -.035)
paint(linear(190, 120, 100), mouth * np.where(z > line, .6, .42))
r1 = ridge(me, 6); r2 = ridge(me, 40)
edge = np.clip(r1 / .00012, -1, 1) * .5 + np.clip(r2 / .0009, -1, 1) * .5
skin *= (1 + .16 * np.clip(edge, 0, 1) - .1 * np.clip(-edge, 0, 1))[:, None]
paint(linear(92, 44, 38), .6 * smooth(.0019, .0003, abs(z - line)) * smooth(.027, .024, ax) * (y < -.035))         # between the lips
tint(head, skin); tint(browmesh, np.tile(linear(74, 56, 44), (len(V2), 1)))
dark, warm, grey = linear(52, 38, 31), linear(104, 76, 56), linear(128, 110, 94)
rgb = dark + (warm - dark) * (marks[:, :1] ** 2 * (.8 - .5 * marks[:, 2:]))
rgb += (grey - rgb) * (marks[:, 2:] * (.5 + .2 * marks[:, :1]))
rgb += (linear(150, 104, 84) - rgb) * marks[:, 1:2] * .6
tint(hair, rgb)

# The eyes are their own models, which roll and blink. Here their sockets open.
d = np.linalg.norm(np.c_[ax, y, z] - EYE, axis=1)
# The skin over an eye lies on it. It opens along the line where the lids rise off it, across the faces there.
V, _ = read(me); Q = np.c_[abs(V[:, 0]), V[:, 1:]]
off = np.maximum.reduce([np.linalg.norm(Q - EYE, axis=1) - EYE_R * 1.02, Q[:, 1] - EYE[1], .3 * (abs(Q[:, 0] - EYE[0]) - .0165), .3 * (abs(Q[:, 2] - EYE[2]) - .011)])
A = around(me)
for _ in range(14): off = .5 * off + .5 * (A @ off)
bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table()
shut = {v for v in bm.verts if off[v.index] < 0}
rim = []
for e in [e for e in bm.edges if (e.verts[0] in shut) != (e.verts[1] in shut)]:
    v, w = e.verts; rim.append(bmesh.utils.edge_split(e, v, float(off[v.index] / (off[v.index] - off[w.index])))[1])
bmesh.ops.connect_verts(bm, verts=rim)
bmesh.ops.delete(bm, geom=list(shut), context='VERTS')
bm.to_mesh(me); bm.free()
skin_o, hair_o, brow_o = thin(head, 34000, ((y < -.035) & (ax < .031) & (z < -.034) & (z > -.056)) | ((y < -.01) & (abs(ax - EYE[0]) < .02) & (abs(z - EYE[2]) < .015))), thin(hair, 9000), thin(browmesh, 1600)
# The hair lies on the skin, so it would only make a ragged edge there.
shade(skin_o, [skin_o], .06, linear(120, 44, 36) * 2.2)
shade(hair_o, [skin_o, hair_o], .06, np.zeros(3))
# The neck bends and the jaw drops, so they need short edges.
bm = bmesh.new(); bm.from_mesh(skin_o.data)
for _ in range(3):
    bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if e.calc_length() > (.007 if (e.verts[0].co.z + e.verts[1].co.z) / 2 < -.06 else .004) and (e.verts[0].co.z + e.verts[1].co.z) / 2 < -.025], cuts=1)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
bm.to_mesh(skin_o.data); bm.free()
join([hair_o, brow_o])
skin_o.name = 'skin'; hair_o.name = 'hair'
for o in (skin_o, hair_o):
    print('PART', o.name, len(o.data.vertices), len(o.data.polygons))
print('EYE', EYE, EYE_R)
if len(sys.argv) > 3:
    exec(open(sys.argv[3]).read())
for o in (skin_o, hair_o): for_godot(o)
# The eyes come to lie a little above the middle of the head, which is where the camera of a player is.
AT = Vector((0, -EYE[1] - 13.6 / 300, -EYE[2] + 3.5 / 300))
for o in (skin_o, hair_o):
    o.data.transform(Matrix.Scale(300, 4) @ Matrix.Rotation(np.pi, 4, 'Z') @ Matrix.Translation(AT))
bpy.ops.object.select_all(action='DESELECT'); skin_o.select_set(True); hair_o.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, use_selection=True, export_yup=True, export_materials='NONE', export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_texcoords=False)
