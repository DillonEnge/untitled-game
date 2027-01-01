"""What build_head.py and build_body.py share. Meters, in Blender's axes: the face looks along -Y."""
import sys
import bpy, bmesh
import numpy as np
from scipy.sparse import coo_matrix, diags
from mathutils import Vector
from mathutils.bvhtree import BVHTree

BUNDLE = sys.argv[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
SCENE = bpy.context.scene

def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

def load(names):
    with bpy.data.libraries.load(BUNDLE) as (_, to):
        to.objects = list(names)
    out = []
    for o in to.objects:
        SCENE.collection.objects.link(o)
        for m in o.modifiers:
            m.levels = min(m.total_levels, 4)
        out.append(fixed(o))
    return out

def fixed(o):
    """The object with its modifiers applied."""
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    n = bpy.data.objects.new('part', me)
    SCENE.collection.objects.link(n)
    bpy.data.objects.remove(o)
    return n

def read(me):
    V = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', V)
    N = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('normal', N)
    return V.reshape(-1, 3), N.reshape(-1, 3)

def write(me, V):
    me.vertices.foreach_set('co', V.ravel()); me.update()

def edges(me):
    E = np.empty(len(me.edges) * 2, int); me.edges.foreach_get('vertices', E)
    return E.reshape(-1, 2)

def around(me):
    """A matrix that averages each vertex's neighbours."""
    E = edges(me); n = len(me.vertices); one = np.ones(len(E))
    A = coo_matrix((np.r_[one, one], (np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]])), (n, n)).tocsr()
    return diags(1 / np.maximum(np.asarray(A.sum(1)).ravel(), 1)) @ A

def relax(me, mask, times):
    V, _ = read(me); A = around(me)
    for _ in range(times):
        V += (A @ V - V) * .6 * mask[:, None]
    write(me, V)

def remesh(o, size):
    m = o.modifiers.new('one', 'REMESH'); m.mode = 'VOXEL'; m.voxel_size = size
    return fixed(o)

def join(parts):
    bpy.ops.object.select_all(action='DESELECT')
    for o in parts: o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    return parts[0]

def copy(o):
    n = o.copy(); n.data = o.data.copy(); SCENE.collection.objects.link(n)
    return n

def trim(o, inside, near):
    """Keeps the part where inside(points) is above 0, with a clean edge: the vertices within near of it move onto it."""
    V, _ = read(o.data); d = inside(V); h = near * .05
    G = np.stack([(inside(V + h * np.eye(3)[i]) - d) / h for i in range(3)], 1)
    steep = np.maximum((G ** 2).sum(1), .2)
    edge = abs(d) < near
    V[edge] -= (d / steep)[edge, None] * G[edge]
    write(o.data, V)
    gone = (d < 0) & ~edge
    bm = bmesh.new(); bm.from_mesh(o.data); bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.verts[i] for i in np.nonzero(gone)[0]], context='VERTS')
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
    bm.to_mesh(o.data); bm.free()
    return ~gone

def outline(Q, poly):
    """How far inside a flat outline each point is, less than 0 outside."""
    a, b = poly, np.roll(poly, -1, 0); best = np.full(len(Q), 9.); hit = np.zeros(len(Q), bool)
    for p, q in zip(a, b):
        w = q - p; t = np.clip(((Q - p) @ w) / (w @ w), 0, 1)
        best = np.minimum(best, np.hypot(*(Q - p - t[:, None] * w).T))
        up = (p[1] > Q[:, 1]) != (q[1] > Q[:, 1])
        with np.errstate(divide='ignore', invalid='ignore'):
            hit ^= up & (Q[:, 0] < (q[0] - p[0]) * (Q[:, 1] - p[1]) / (q[1] - p[1]) + p[0])
    return np.where(hit, best, -best)

def along(Q, line):
    """How far each point is from a line, and how far along it that is, 0 to 1."""
    best = np.full(len(Q), 9.); part = np.zeros(len(Q)); total = len(line) - 1
    for i in range(total):
        p, w = line[i], line[i + 1] - line[i]; t = np.clip(((Q - p) @ w) / (w @ w), 0, 1)
        f = np.linalg.norm(Q - p - t[:, None] * w, axis=1)
        part = np.where(f < best, (i + t) / total, part); best = np.minimum(best, f)
    return best, part

def tint(o, rgb):
    """Paint on the vertices. It survives the thinning of the mesh."""
    a = o.data.color_attributes.new('Color', 'FLOAT_COLOR', 'POINT')
    a.data.foreach_set('color', np.c_[np.clip(rgb, 0, 1), np.ones(len(rgb))].ravel())

def thin(o, faces, fine=None):
    """Fewer faces, but not at the vertices in fine."""
    m = o.modifiers.new('thin', 'DECIMATE')
    if fine is not None:
        m.vertex_group = o.vertex_groups.new(name='fine').name; m.invert_vertex_group = True
        o.vertex_groups[0].add(np.nonzero(fine)[0].tolist(), 1., 'REPLACE')
    m.ratio = min(1, faces / (2 * len(o.data.polygons)))
    n = fixed(o); return n
def linear(r, g, b):
    c = np.array([r, g, b]) / 255.; return np.where(c < .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)

# How much of the sky each point sees, over the head with its hair on.
def open_sky(points, normals, tree, reach):
    rng = np.random.default_rng(4); D = rng.normal(size=(56, 3)); D /= np.linalg.norm(D, axis=1)[:, None]
    out = np.empty(len(points))
    for i, (p, n) in enumerate(zip(points, normals)):
        s = D + n * 1.02; s /= np.linalg.norm(s, axis=1)[:, None]; o = Vector(p + n * .0006); hit = 0.
        for d in s:
            h = tree.ray_cast(o, Vector(d), reach)[3]
            if h is not None: hit += 1 - h / reach * .5
        out[i] = 1 - hit / len(s)
    return out
def ridge(me, rounds):
    """Edges between planes stand out, and the folds between them are less than 0."""
    V, N = read(me); A = around(me); M = V
    for _ in range(rounds): M = A @ M
    return ((V - M) * N).sum(1)

def shade(o, scene, reach, deep):
    """Darkens the paint where little light gets in, toward the color deep."""
    bm = bmesh.new()
    for other in scene: bm.from_mesh(other.data)
    V, N = read(o.data); sky = open_sky(V, N, BVHTree.FromBMesh(bm), reach); bm.free()
    a = o.data.color_attributes['Color']; C = np.empty(len(V) * 4); a.data.foreach_get('color', C); C = C.reshape(-1, 4)
    dim = np.clip((.92 - sky) / .8, 0, 1)[:, None]
    C[:, :3] *= (1 - dim) + dim * deep
    a.data.foreach_set('color', C.ravel())

def for_godot(o):
    """The Compatibility renderer takes vertex colors for sRGB."""
    a = o.data.color_attributes['Color']; C = np.empty(len(o.data.vertices) * 4); a.data.foreach_get('color', C); C = C.reshape(-1, 4)
    L = np.clip(C[:, :3], 0, 1); C[:, :3] = np.where(L < .0031308, L * 12.92, 1.055 * L ** (1 / 2.4) - .055)
    a.data.foreach_set('color', C.ravel())
    o.data.polygons.foreach_set('use_smooth', np.ones(len(o.data.polygons), bool))
