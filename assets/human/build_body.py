"""Builds the body of the players, body.glb, from files of the MakeHuman community, all CC0: the base mesh, its skeleton with its
weights, two shapes that make it a young man, the suit male_elegantsuit01 and the shoes shoes04.
Only the hands are left of the man himself. Everything hangs from one skeleton, which player/body_view.gd moves.

    pip install bpy numpy scipy
    python build_body.py folder_with_the_files body.glb

The base mesh, skeleton and shapes are in github.com/makehumancommunity/makehuman under makehuman/data. The clothes are in the
pack makehuman_system_assets at files.makehumancommunity.org/asset_packs.
MakeHuman's axes, in decimeters: y is up and the face looks along +Z. body.glb stands where the player stands at the table, in
units of the game, and looks along -Z.
"""
import sys, json
sys.path.insert(0, __file__.rsplit('/', 1)[0] if '/' in __file__ else '.')
from shape import *
from mathutils import Matrix

FROM, OUT = sys.argv[1:3]
SCALE, FLOOR, MIDDLE = 30.8, -301., Vector((0, -8.2, .5))

def obj(name):
    V, T, F, FT, G = [], [], [], [], []; group = ''
    for line in open(f'{FROM}/{name}'):
        w = line.split()
        if not w: continue
        if w[0] == 'v': V.append([float(x) for x in w[1:4]])
        elif w[0] == 'vt': T.append([float(x) for x in w[1:3]])
        elif w[0] == 'g': group = w[1]
        elif w[0] == 'f':
            c = [x.split('/') for x in w[1:]]
            F.append([int(x[0]) - 1 for x in c]); FT.append([int(x[1]) - 1 for x in c]); G.append(group)
    return np.array(V), np.array(T), F, FT, G

def place(P):
    """From MakeHuman's place to the game's, in Blender's axes and in meters, 300 units each."""
    x, y, z = (np.asarray(P) - np.array(MIDDLE)).T * SCALE / 300
    return np.stack([-x, -(239 / 300 - z), y + FLOOR / 300], -1)

# The man.
B, BT, BF, BFT, BG = obj('base.obj')
MUSCLE = .35
for name, much in (('caucasian-male-young', 1), ('universal-male-young-averagemuscle-averageweight', 1 - MUSCLE), ('universal-male-young-maxmuscle-averageweight', MUSCLE)):
    for line in open(f'{FROM}/{name}.target'):
        w = line.split()
        if w and w[0][0] != '#': B[int(w[0])] += much * np.array([float(x) for x in w[1:4]])

# His skeleton, with fewer bones: MakeHuman's on the left each go to one of the game's. L and R are the player's own sides.
RIG = json.load(open(f'{FROM}/rig.mhskel')); joint = {k: B[v].mean(0) for k, v in RIG['joints'].items()}
def mine(bone):
    side = bone[-1] if bone[-2:] in ('.L', '.R') else ''; b = bone[:-2] if side else bone
    if b in ('root', 'pelvis', 'spine05'): return 'Lower'
    if b in ('spine04', 'spine03'): return 'Belly'
    if b in ('clavicle', 'shoulder01'): return 'Shoulder' + side
    if b.startswith('upperarm'): return 'Arm' + side
    if b == 'lowerarm01': return 'Fore' + side
    if b == 'lowerarm02': return 'Wrist' + side
    if b == 'wrist' or b.startswith('metacarpal'): return 'Hand' + side
    if b.startswith('finger'): return 'Finger' + b[6] + b[8] + side
    if b.startswith('upperleg'): return 'Thigh' + side
    if b.startswith('lowerleg'): return 'Shin' + side
    if b == 'foot': return 'Foot' + side
    if b.startswith('toe'): return 'Toes' + side
    return 'Upper'
BONES = [('Lower', '', 'spine05', 'spine05'), ('Belly', 'Lower', 'spine04', 'spine03'), ('Upper', 'Belly', 'spine02', 'spine01')]
for s in 'LR':
    BONES += [(a + s, b + s if b != 'Upper' and b != 'Lower' else b, c + '.' + s, d + '.' + s) for a, b, c, d in (
        ('Shoulder', 'Upper', 'clavicle', 'shoulder01'), ('Arm', 'Shoulder', 'upperarm01', 'upperarm02'), ('Fore', 'Arm', 'lowerarm01', 'lowerarm01'),
        ('Wrist', 'Fore', 'lowerarm02', 'lowerarm02'), ('Hand', 'Wrist', 'wrist', 'wrist'),
        *((f'Finger{f}{j}', 'Hand' if j == 1 else f'Finger{f}{j - 1}', f'finger{f}-{j}', f'finger{f}-{j}') for f in range(1, 6) for j in (1, 2, 3)),
        ('Thigh', 'Lower', 'upperleg01', 'upperleg02'), ('Shin', 'Thigh', 'lowerleg01', 'lowerleg02'), ('Foot', 'Shin', 'foot', 'foot'), ('Toes', 'Foot', 'toe1-1', 'toe1-2'))]
NAMES = [b[0] for b in BONES]
pull = np.zeros((len(B), len(NAMES)))
for bone, list_ in json.load(open(f'{FROM}/weights.mhw'))['weights'].items():
    for i, w in list_: pull[i, NAMES.index(mine(bone))] += w

arm = bpy.data.objects.new('Rig', bpy.data.armatures.new('Rig')); SCENE.collection.objects.link(arm)
bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode='EDIT')
for name, parent, head, tail in BONES:
    b = arm.data.edit_bones.new(name)
    b.head, b.tail = place([joint[RIG['bones'][head]['head']], joint[RIG['bones'][tail]['tail']]])
    if parent: b.parent = arm.data.edit_bones[parent]
bpy.ops.object.mode_set(mode='OBJECT')

def worn(name):
    """A piece of clothing on him: every point of it hangs from three points of the base mesh, and is pulled as they are."""
    size = np.ones(3); R = []; on = False
    for line in open(f'{FROM}/{name}.mhclo'):
        w = line.split()
        if not w or w[0][0] == '#': continue
        if w[0].endswith('_scale'):
            i = 'xyz'.index(w[0][0]); size[i] = abs(B[int(w[1])][i] - B[int(w[2])][i]) / float(w[3])
        elif w[0] == 'verts': on = True
        elif on and w[0][0].isalpha(): break
        elif on: R.append([float(x) for x in w] if len(w) > 1 else [int(w[0])] * 3 + [1, 0, 0, 0, 0, 0])
    R = np.array(R); I = R[:, :3].astype(int); W = R[:, 3:6]
    V = (B[I] * W[:, :, None]).sum(1) + R[:, 6:] * size
    W = np.clip(W, 0, None)
    return V, (pull[I] * W[:, :, None]).sum(1), *obj(name + '.obj')[1:4]

def part(name, V, P, T, F, FT, keep, finer=False):
    """One part of the body as an object, out of the faces to keep."""
    F = [f for f, k in zip(F, keep) if k]; FT = [f for f, k in zip(FT, keep) if k]
    used = sorted({i for f in F for i in f}); new = {i: n for n, i in enumerate(used)}
    me = bpy.data.meshes.new(name); me.from_pydata(place(V[used]).tolist(), [], [[new[i] for i in f] for f in F])
    me.uv_layers.new().data.foreach_set('uv', T[[t for f in FT for t in f]].ravel())
    me.polygons.foreach_set('use_smooth', np.ones(len(F), bool))
    o = bpy.data.objects.new(name, me); SCENE.collection.objects.link(o)
    P = P[used]; low = np.sort(P, 1)[:, -4][:, None]; P = np.where(P >= low, P, 0); P /= P.sum(1, keepdims=True)
    for b, n in enumerate(NAMES):
        at = np.nonzero(P[:, b] > .004)[0]
        if len(at):
            g = o.vertex_groups.new(name=n)
            for i in at: g.add([int(i)], float(P[i, b]), 'REPLACE')
    if finer:
        m = o.modifiers.new('finer', 'SUBSURF'); m.levels = 1
        bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_apply(modifier='finer')
    return o

# Which faces are shirt, tie and buttons shows in the picture that came with the suit.
V, P, T, F, FT = worn('male_elegantsuit01')
img = bpy.data.images.load(f'{FROM}/male_elegantsuit01_diffuse.png'); w, h = img.size
px = np.empty(w * h * 4, np.float32); img.pixels.foreach_get(px); px = px.reshape(h, w, 4)[:, :, :3]
def look(ft):
    """The colors across a face."""
    c = T[ft]; u = np.linspace(.12, .88, 6); a, b = np.meshgrid(u, u); a, b = a.ravel()[:, None], b.ravel()[:, None]
    Q = c[0] * (1 - a) * (1 - b) + c[1] * a * (1 - b) + c[2] * a * b + c[-1] * (1 - a) * b
    return px[np.clip((Q[:, 1] * h).astype(int), 0, h - 1), np.clip((Q[:, 0] * w).astype(int), 0, w - 1)]
S = [look(ft) for ft in FT]
bright = np.array([s.max(1).mean() for s in S]); blue = np.array([(s[:, 2] - s[:, 0]).max() for s in S])
# The picture shows the pieces it is sewn of. A mostly light one is the shirt with the tie on it, and a small dark one a button.
from scipy.sparse.csgraph import connected_components
E = np.array([(f[i], f[i - 1]) for f in FT for i in range(len(f))])
piece = connected_components(coo_matrix((np.ones(len(E)), E.T), (len(T), len(T))))[1][[f[0] for f in FT]]
_, piece = np.unique(piece, return_inverse=True)
many = np.bincount(piece); light = np.bincount(piece, bright) / many
white = light[piece] > .3; tie = white & (blue > .04); shirt = white & ~tie; button = ~white & (many[piece] < 120)
if '-v' in sys.argv: print(list(zip(many, light.round(2))))
suit_o = part('suit', V, P, T, F, FT, ~(tie | shirt | button)); shirt_o = part('shirt', V, P, T, F, FT, shirt)
tie_o = part('tie', V, P, T, F, FT, tie); button_o = part('button', V, P, T, F, FT, button)
V, P, T, F, FT = worn('shoes04')
shoe_o = part('shoe', V, P, T, F, FT, np.ones(len(F), bool))

# The hands, up into the cuffs.
P = pull; cuff = np.zeros(len(B), bool)
for s, m in (('L', 'L'), ('R', 'R')):
    hand = joint[RIG['bones']['wrist.' + m]['head']]; elbow = joint[RIG['bones']['lowerarm01.' + m]['head']]
    way = (elbow - hand) / np.linalg.norm(elbow - hand)
    own = P[:, [i for i, n in enumerate(NAMES) if n[-1] == s and n[:4] in ('Wris', 'Hand', 'Fing')]].sum(1) > .5
    cuff |= own & ((B - hand) @ way < .75)
skin_o = part('skin', B, P, BT, BF, BFT, [g == 'body' and cuff[f].all() for f, g in zip(BF, BG)], True)

# Paint: dark in the folds, light on the edges, as on the head. Cloth and shoes get their own color in the game.
parts = [suit_o, shirt_o, tie_o, button_o, shoe_o, skin_o]
for o, light, deep in ((suit_o, .72, .2), (shirt_o, .9, .45), (tie_o, .8, .3), (button_o, .8, .3), (shoe_o, .7, .2)):
    r = ridge(o.data, 3); r /= r.std() + 1e-9
    tint(o, np.repeat((light + .1 * np.clip(r, -2.5, 2.5))[:, None], 3, 1))
    shade(o, parts, .05, np.full(3, deep))
V, N = read(skin_o.data)
paint = np.tile(linear(226, 172, 138), (len(V), 1)); r = ridge(skin_o.data, 4); r /= r.std()
group = {g.index: g.name for g in skin_o.vertex_groups}
for v in skin_o.data.vertices:
    by = {group[g.group][:-1]: g.weight for g in v.groups}
    tip = sum(w for n, w in by.items() if n in ('Finger13', 'Finger23', 'Finger33', 'Finger43', 'Finger53'))
    # Redder at the joints, where two bones pull, and at the tips.
    bend = 1 - max(by.values())
    paint[v.index] += (linear(212, 122, 98) - paint[v.index]) * min(1, .45 * tip + .8 * bend)
paint *= (1 + .07 * np.clip(r, -2, 2))[:, None]
tint(skin_o, paint); shade(skin_o, parts, .02, linear(176, 120, 104))

for o in parts:
    for_godot(o); o.data.transform(Matrix.Scale(300, 4))
    o.parent = arm; o.modifiers.new('rig', 'ARMATURE').object = arm
    print('PART', o.name, len(o.data.vertices), sum(len(p.vertices) - 2 for p in o.data.polygons), np.round(read(o.data)[0].min(0)), np.round(read(o.data)[0].max(0)))
arm.data.transform(Matrix.Scale(300, 4))
if len(sys.argv) > 3:
    exec(open(sys.argv[3]).read())
bpy.ops.object.select_all(action='DESELECT')
for o in parts + [arm]: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, use_selection=True, export_yup=True, export_materials='NONE', export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_animations=False, export_def_bones=False)
