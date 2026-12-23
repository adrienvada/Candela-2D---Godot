# Fabrique l'opérateur habillé et son squelette de jeu à partir du corps MakeHuman (CC0).
#   python blender_operateur.py <dossier makehuman> <masque.gltf> <sortie.gltf>
# Repère Blender de travail : z en haut, visage vers +Y (donc -Z une fois dans Godot).
import bpy, bmesh, sys, json, math, re
from mathutils import Vector, Matrix, noise
from collections import defaultdict
MH, MASQUE, SORTIE = sys.argv[1:4]
bpy.ops.wm.read_factory_settings(use_empty=True)

# --- corps ------------------------------------------------------------------
V, UV, F = [], [], []; g = ''
for l in open(f'{MH}/base.obj'):
    p = l.split()
    if not p: continue
    if p[0] == 'v': V.append(Vector(map(float, p[1:4])))
    elif p[0] == 'vt': UV.append((float(p[1]), float(p[2])))
    elif p[0] == 'g': g = p[1]
    elif p[0] == 'f' and g == 'body': F.append([tuple(int(x) - 1 for x in c.split('/')[:2]) for c in p[1:]])
for t, k in (('caucasian-male-young', 1.), ('universal-male-young-maxmuscle-averageweight', .45)):
    for l in open(f'{MH}/{t}.target'):
        p = l.split()
        if len(p) == 4 and p[0] != '#': V[int(p[0])] += Vector(map(float, p[1:])) * k
sol = min(V[i[0]].y for f in F for i in f)
haut = max(V[i[0]].y for f in F for i in f)
ech = 1.80 / (haut - sol)
V = [Vector((-v.x, v.z, v.y - sol)) * ech for v in V]
sk = json.load(open(f'{MH}/default.mhskel')); W = json.load(open(f'{MH}/default_weights.mhw'))['weights']
J = {k: sum((V[i] for i in ids), Vector()) / len(ids) for k, ids in sk['joints'].items()}
tete_de = lambda b: J[sk['bones'][b]['head']]; queue_de = lambda b: J[sk['bones'][b]['tail']]

def cible(b):
    s = b[-2:] if b[-2:] in ('.L', '.R') else ''; n = b[:-2] if s else b
    if n in ('root', 'pelvis'): return 'hanches'
    if n in ('spine05', 'spine04'): return 'dos1'
    if n in ('spine03', 'spine02'): return 'dos2'
    if n in ('spine01', 'breast'): return 'torse'
    if n.startswith('neck'): return 'cou'
    d = {'clavicle': 'clavicule', 'shoulder01': 'clavicule', 'upperarm01': 'bras', 'upperarm02': 'bras', 'lowerarm01': 'avantbras', 'lowerarm02': 'poignet', 'wrist': 'main',
         'upperleg01': 'cuisse', 'upperleg02': 'cuisse', 'lowerleg01': 'tibia', 'lowerleg02': 'tibia', 'foot': 'pied'}
    if n in d: return d[n] + s
    if n.startswith('metacarpal'): return 'main' + s
    if n.startswith('toe'): return 'orteils' + s
    m = re.match(r'finger(\d)-(\d)', n)
    if m:
        i, j = int(m[1]), int(m[2]); return ('pouce' if i == 1 else 'index' if i == 2 else 'doigts') + ('1' if j == 1 else '2') + s
    return 'tete'
poids = defaultdict(lambda: defaultdict(float))
for b, l in W.items():
    for i, w in l: poids[i][cible(b)] += w
OS = {'hanches': (None, J[sk['bones']['root']['head']], tete_de('spine04')), 'dos1': ('hanches', tete_de('spine05'), tete_de('spine03')), 'dos2': ('dos1', tete_de('spine03'), tete_de('spine01')),
      'torse': ('dos2', tete_de('spine01'), tete_de('neck01')), 'cou': ('torse', tete_de('neck01'), tete_de('head')), 'tete': ('cou', tete_de('head'), queue_de('head'))}
for s in ('.L', '.R'):
    t = lambda b: tete_de(b + s)
    OS.update({'clavicule'+s: ('torse', t('clavicle'), t('upperarm01')), 'bras'+s: ('clavicule'+s, t('upperarm01'), t('lowerarm01')), 'avantbras'+s: ('bras'+s, t('lowerarm01'), t('lowerarm02')),
        'poignet'+s: ('avantbras'+s, t('lowerarm02'), t('wrist')), 'main'+s: ('poignet'+s, t('wrist'), t('finger3-1')),
        'pouce1'+s: ('main'+s, t('finger1-1'), t('finger1-2')), 'pouce2'+s: ('pouce1'+s, t('finger1-2'), queue_de('finger1-3'+s)),
        'index1'+s: ('main'+s, t('finger2-1'), t('finger2-2')), 'index2'+s: ('index1'+s, t('finger2-2'), queue_de('finger2-3'+s)),
        'doigts1'+s: ('main'+s, t('finger4-1'), t('finger4-2')), 'doigts2'+s: ('doigts1'+s, t('finger4-2'), queue_de('finger4-3'+s)),
        'cuisse'+s: ('hanches', t('upperleg01'), t('lowerleg01')), 'tibia'+s: ('cuisse'+s, t('lowerleg01'), t('foot')), 'pied'+s: ('tibia'+s, t('foot'), t('toe2-1')), 'orteils'+s: ('pied'+s, t('toe2-1'), queue_de('toe2-3'+s))})
arm = bpy.data.armatures.new('squelette'); ao = bpy.data.objects.new('squelette', arm); bpy.context.scene.collection.objects.link(ao)
bpy.context.view_layer.objects.active = ao; bpy.ops.object.mode_set(mode='EDIT')
for n, (p, a, b) in OS.items():
    e = arm.edit_bones.new(n); e.head = a; e.tail = b; e.roll = 0
    if p: e.parent = arm.edit_bones[p]
bpy.ops.object.mode_set(mode='OBJECT')

# --- habits -----------------------------------------------------------------
noms = list(OS); idx = {n: i for i, n in enumerate(noms)}
def somme(i, f): return sum(w for b, w in poids[i].items() if f(b))
est_tete = lambda b: b in ('tete',); est_main = lambda b: b[:4] in ('main', 'pouc', 'inde', 'doig'); est_pied = lambda b: b[:4] in ('pied', 'orte')
S_T = {}; S_M = {}; S_P = {}
for f in F:
    for i, _ in f:
        if i not in S_T: S_T[i] = somme(i, est_tete); S_M[i] = somme(i, est_main); S_P[i] = somme(i, est_pied)
z = lambda i: V[i].z
COU = OS['cou'][1].z; CHEV = OS['pied.L'][1].z
def region(test):
    bm = bmesh.new(); dl = bm.verts.layers.deform.new(); uv = bm.loops.layers.uv.new(); m = {}
    for f in F:
        ids = [i for i, _ in f]
        if not all(test(i) for i in ids): continue
        for i in ids:
            if i not in m:
                m[i] = bm.verts.new(V[i]); t = sum(poids[i].values()) or 1
                for b, w in poids[i].items(): m[i][dl][idx[b]] = w / t
        try: nf = bm.faces.new([m[i] for i in ids])
        except ValueError: continue
        nf.smooth = True
        for lo, (_, t) in zip(nf.loops, f): lo[uv].uv = UV[t]
    bm.normal_update(); return bm
def lisse(bm, n, f=.5, bord=False):
    for _ in range(n):
        vs = [v for v in bm.verts if bord or not v.is_boundary]
        bmesh.ops.smooth_vert(bm, verts=vs, factor=f, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bm.normal_update()
def gonfle(bm, fn):
    bm.normal_update(); d = [(v, v.normal * fn(v)) for v in bm.verts]
    for v, k in d: v.co += k
    bm.normal_update()
def subdivise(bm, n=1): bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=n, use_grid_fill=True, smooth=.6); bm.normal_update()
def objet(bm, nom, matiere, cube=True, epais=0):
    if epais: bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=epais); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(nom); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = True
    m = bpy.data.materials.get(matiere) or bpy.data.materials.new(matiere); me.materials.append(m)
    o = bpy.data.objects.new(nom, me); bpy.context.scene.collection.objects.link(o)
    for n in noms: o.vertex_groups.new(name=n)
    if cube:
        bpy.context.view_layer.objects.active = o; bpy.ops.object.select_all(action='DESELECT'); o.select_set(True)
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.cube_project(cube_size=1.); bpy.ops.object.mode_set(mode='OBJECT')
    return o
def rigide(bm, os): 
    dl = bm.verts.layers.deform.verify()
    for v in bm.verts:
        v[dl].clear()
        for b, w in os.items(): v[dl][idx[b]] = w
def boite(bm, c, d, biseau, rot=None, os={'torse': 1}):
    b2 = bmesh.new(); bmesh.ops.create_cube(b2, size=1, matrix=Matrix.Translation(c) @ (rot or Matrix.Identity(4)) @ Matrix.Diagonal((*d, 1)))
    bmesh.ops.bevel(b2, geom=b2.edges[:], offset=biseau, segments=3, profile=.6, affect='EDGES'); rigide(b2, os)
    me = bpy.data.meshes.new('t'); b2.to_mesh(me); b2.free()
    dl = bm.verts.layers.deform.verify(); n0 = len(bm.verts); bm.from_mesh(me)
    bm.verts.ensure_lookup_table()
    for v in bm.verts[n0:]:
        v[dl].clear()
        for b, w in os.items(): v[dl][idx[b]] = w

plis = lambda p, e, a: a * (noise.noise(Vector((p.x*e, p.y*e, p.z*e*2.4))) + .5 * noise.noise(Vector((p.x*e*2.3+7, p.y*e*2.3, p.z*e*4.5))))
genoux = [OS['tibia.L'][1], OS['tibia.R'][1]]; coudes = [OS['avantbras.L'][1], OS['avantbras.R'][1]]; chev = [OS['pied.L'][1], OS['pied.R'][1]]
def ampleur(v):
    p = v.co; r = .019 if p.z > 1.0 else .024
    d = min((p - q).length for q in genoux + coudes); r += .009 * max(0, 1 - d/.22)
    d = min((p - q).length for q in chev); r += .014 * max(0, 1 - abs(d-.16)/.12)
    return r
# combinaison
bm = region(lambda i: S_T[i] < .5 and S_M[i] < .55 and z(i) > CHEV + .11 and z(i) < COU + .075)
lisse(bm, 9); gonfle(bm, ampleur); subdivise(bm, 1); lisse(bm, 1)
def pl(v):
    p = v.co; d = min((p - q).length for q in genoux + coudes + chev); a = .009 + .011 * max(0, 1 - d/.2)
    if .8 < p.z < 1.02: a += .003
    return plis(p, 9, a)
gonfle(bm, pl); gonfle(bm, lambda v: plis(v.co, 26, .0022))
for s, c in (('.L', -1), ('.R', 1)):   # poches cargo, tenues par la cuisse
    a, b = OS['cuisse'+s][1], OS['tibia'+s][1]; q = a.lerp(b, .52)
    boite(bm, (q.x + c*.098, q.y - .002, q.z), (.030, .135, .17), .010, Matrix.Rotation(c*.09, 4, 'Y'), {'cuisse'+s: 1}); boite(bm, (q.x + c*.103, q.y - .002, q.z + .075), (.034, .142, .045), .008, Matrix.Rotation(c*.09, 4, 'Y'), {'cuisse'+s: 1})
objet(bm, 'combinaison', 'tissu')
# cagoule
bm = region(lambda i: (S_T[i] > .3 or z(i) > COU - .01) and S_M[i] < .1 and abs(V[i].x) < .16 and z(i) > COU - .03)
lisse(bm, 3); gonfle(bm, lambda v: .004 + (.012 if v.co.z < COU + .06 else 0) + plis(v.co, 22, .0016))
HD = [v.co.copy() for v in bm.verts if v.co.z > COU + .13]
cen = sum(HD, Vector())/len(HD)
for v in bm.verts:
    t = min(1, max(0, (v.co.z - COU - .03) / .04)); v.co = v.co.lerp(cen + (v.co - cen)*.74 + Vector((0, -.018, .012)), t)
objet(bm, 'cagoule', 'maille')
# gants
bm = region(lambda i: S_M[i] > .25); gonfle(bm, lambda v: .0022); subdivise(bm, 1); gonfle(bm, lambda v: plis(v.co, 60, .0008)); objet(bm, 'gants', 'gant')
# rangers : volume du pied refondu, puis semelle
def remaille(bm, voxel, tours):
    me = bpy.data.meshes.new('r'); bm.to_mesh(me); bm.free(); o = bpy.data.objects.new('r', me); bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o; k = o.modifiers.new('r', 'REMESH'); k.mode = 'VOXEL'; k.voxel_size = voxel; k.use_smooth_shade = True; bpy.ops.object.modifier_apply(modifier='r')
    k = o.modifiers.new('s', 'SMOOTH'); k.iterations = tours; k.factor = .5; bpy.ops.object.modifier_apply(modifier='s')
    r = bmesh.new(); r.from_mesh(o.data); r.verts.layers.deform.verify(); bpy.data.objects.remove(o); return r
tout = None
for s in ('.L', '.R'):
    c = -1 if s == '.L' else 1
    bm = region(lambda i: V[i].x * c > 0 and (S_P[i] > .3 or z(i) < CHEV + .20)); gonfle(bm, lambda v: .011 + .012 * min(1, max(0, (v.co.z - CHEV) / .1)))
    be = [e for e in bm.edges if e.is_boundary]; bmesh.ops.holes_fill(bm, edges=be, sides=0)
    a = OS['orteils'+s][1]; e = bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1, matrix=Matrix.Translation(a + Vector((0, .0, .014))) @ Matrix.Diagonal((.046, .058, .036, 1)))
    bm = remaille(bm, .009, 7); 
    for v in bm.verts: v.co.z = max(v.co.z, .012)
    dl = bm.verts.layers.deform.verify()
    for v in bm.verts:
        t = min(1, max(0, (v.co.z - CHEV - .02) / .06)); o = min(1, max(0, (v.co.y - a.y + .01) / .03))
        v[dl][idx['tibia'+s]] = t; v[dl][idx['pied'+s]] = (1-t)*(1-o); v[dl][idx['orteils'+s]] = (1-t)*o
        for k in range(7):
            if abs(v.co.z - (CHEV - .01 + k*.026)) < .004 and v.co.y > OS['pied'+s][1].y + .0: v.co += v.normal * .003
    # semelle : contour extrudé vers le bas
    pts = [v.co.copy() for v in bm.verts if v.co.z < .035]; cen = sum(pts, Vector())/len(pts); ray = []
    for k in range(40):
        an = k/40*math.tau; d = Vector((math.cos(an), math.sin(an), 0)); ray.append(cen + d * (max((p-cen).dot(d) - 1.8*abs((p-cen).dot(Vector((-d.y, d.x, 0)))) for p in pts) + .003))
    hb = [[bm.verts.new((p.x, p.y, h)) for p in ray] for h in (.0, .028)]
    for r in hb:
        for v in r:
            o = min(1, max(0, (v.co.y - a.y + .01) / .03)); v[dl][idx['pied'+s]] = 1-o; v[dl][idx['orteils'+s]] = o
    for k in range(40): bm.faces.new((hb[0][k], hb[0][(k+1) % 40], hb[1][(k+1) % 40], hb[1][k]))
    bm.faces.new(hb[1]); bm.faces.new(hb[0][::-1]); bm.normal_update()
    objet(bm, 'bottes'+s, 'cuir')
# gilet porte-plaques
T0, T1 = OS['dos1'][1].z + .03, COU + .005
bm = region(lambda i: somme(i, lambda b: b in ('torse', 'dos1', 'dos2', 'clavicule.L', 'clavicule.R', 'cou')) > .62 and T0 < z(i) < T1 and abs(V[i].x) < .185 and not (z(i) > COU - .10 and abs(V[i].x) < .058))
lisse(bm, 22); gonfle(bm, lambda v: .034 - .008 * min(1, max(0, (v.co.z - COU + .08) / .06))); lisse(bm, 12, .5, True); subdivise(bm, 1); gonfle(bm, lambda v: plis(v.co, 14, .0025))
dl = bm.verts.layers.deform.verify()
for v in bm.verts:   # les emmanchures suivent le torse, pas la clavicule
    for c in ('.L', '.R'):
        k = idx['clavicule'+c]
        if k in v[dl]: w = v[dl][k]; v[dl][k] = w*.35; v[dl][idx['torse']] = v[dl].get(idx['torse'], 0) + w*.65
objet(bm, 'gilet', 'sangle', epais=-.012)
def surface(x, zz, avant=True):   # point du gilet le plus en avant (ou en arrière)
    c = [v.co for v in bpy.data.objects['gilet'].data.vertices if abs(v.co.x - x) < .03 and abs(v.co.z - zz) < .03]
    return (max if avant else min)(p.y for p in c)
zb = OS['dos2'][1].z
bm = bmesh.new(); bm.verts.layers.deform.new(); mil = {'dos2': .6, 'torse': .4}
for x in (-.085, 0, .085):
    y = surface(x, zb - .02); boite(bm, (x, y + .018, zb - .02), (.074, .044, .135), .010, Matrix.Rotation(-x*3.2, 4, 'Z'), mil); boite(bm, (x, y + .023, zb + .035), (.078, .050, .045), .009, Matrix.Rotation(-x*3.2, 4, 'Z'), mil)
y = surface(0, zb + .15); boite(bm, (0, y + .006, zb + .15), (.20, .024, .15), .012, Matrix.Rotation(.16, 4, 'X'), {'torse': 1})
y = surface(0, zb + .08, False); boite(bm, (0, y - .006, zb + .10), (.25, .032, .32), .014, None, {'torse': .7, 'dos2': .3})
boite(bm, (-.105, surface(-.10, zb + .16) + .012, zb + .17), (.055, .04, .11), .008, None, {'torse': 1})
objet(bm, 'poches', 'sangle')
bm = bmesh.new(); bm.verts.layers.deform.new(); y = surface(0, zb + .08, False)
boite(bm, (0, y - .085, zb + .10), (.29, .15, .40), .045, None, {'torse': .8, 'dos2': .2}); boite(bm, (0, y - .165, zb + .04), (.22, .05, .22), .022, None, {'torse': .8, 'dos2': .2})
subdivise(bm, 1); gonfle(bm, lambda v: plis(v.co, 10, .007)); objet(bm, 'sac', 'sangle')
# ceinture, étui, genouillères
bm = bmesh.new(); bm.verts.layers.deform.new(); zc = OS['hanches'][2].z - .015; h = [v.co for v in bpy.data.objects['combinaison'].data.vertices if abs(v.co.z - zc) < .025 and abs(v.co.x) < .24]
r = []
for k in range(36):
    d = Vector((math.cos(k/36*math.tau), math.sin(k/36*math.tau), 0)); m = max(p.dot(d) for p in h); r.append(d * m)
dl = bm.verts.layers.deform.verify(); an = [[bm.verts.new((p + p.normalized()*e) + Vector((0, 0, zc + q))) for p in r] for e, q in ((.002, -.024), (.010, -.022), (.010, .022), (.002, .024))]
for a_ in an:
    for v in a_: v[dl][idx['hanches']] = 1
for j in range(3):
    for k in range(36): bm.faces.new((an[j][k], an[j][(k+1) % 36], an[j+1][(k+1) % 36], an[j+1][k]))
xm = max(p.x for p in h)
for sx in (-1, 1): boite(bm, (sx*(xm + .03), -.0, zc - .035), (.045, .10, .12), .010, None, {'hanches': 1})
boite(bm, (xm*.55, -max(-p.y for p in h) - .022, zc - .01), (.13, .05, .10), .012, None, {'hanches': 1})
objet(bm, 'ceinture', 'sangle')
bm = bmesh.new(); bm.verts.layers.deform.new()
for s in ('.L', '.R'):
    g_ = OS['tibia'+s][1]; e = bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=14, radius=1, matrix=Matrix.Translation(g_ + Vector((0, .038, -.01))) @ Matrix.Diagonal((.066, .046, .088, 1)))
    for v in e['verts']: v[bm.verts.layers.deform.verify()][idx['tibia'+s]] = .7; v[bm.verts.layers.deform.verify()][idx['cuisse'+s]] = .3
objet(bm, 'genouilleres', 'polymere')
# masque à gaz (Poly Haven), ajusté sur le visage, avec cartouche courte
av = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=MASQUE); mo = [o for o in bpy.data.objects if o not in av and o.type == 'MESH'][0]
mo.data.transform(mo.matrix_world); mo.parent = None; mo.matrix_world = Matrix.Identity(4); mo.data.transform(Matrix.Rotation(math.pi, 4, 'Z'))
bm = bmesh.new(); bm.from_mesh(mo.data); bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < -.172], context='VERTS'); bm.to_mesh(mo.data)
hd = HD; mn = Vector([min(p[k] for p in hd) for k in range(3)]); mx = Vector([max(p[k] for p in hd) for k in range(3)]); c = (mn + mx)/2
p = [v.co for v in mo.data.vertices]; a = Vector([min(q[k] for q in p) for k in range(3)]); b = Vector([max(q[k] for q in p) for k in range(3)])
print('masque', a, b, 'tete', mn, mx)
ex = (mx.x - mn.x + .026)/(b.x - a.x); mo.data.transform(Matrix.Translation((c.x, mx.y + .040 - b.y*ex, mx.z + .010 - b.z*ex)) @ Matrix.Diagonal((ex, ex, ex, 1)))
mo.name = 'masque'
for n in noms: mo.vertex_groups.new(name=n)
mo.vertex_groups['tete'].add(range(len(mo.data.vertices)), 1, 'REPLACE')
bas = min((v.co for v in mo.data.vertices), key=lambda q: q.z)
bm = bmesh.new(); bmesh.ops.create_cone(bm, cap_ends=True, segments=32, radius1=.036, radius2=.036, depth=.05, matrix=Matrix.Translation(bas + Vector((0, .012, .012))) @ Matrix.Rotation(-.95, 4, 'X'))
bmesh.ops.bevel(bm, geom=[e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > .8], offset=.003, segments=2, affect='EDGES'); rigide(bm, {'tete': 1}); objet(bm, 'filtre', 'casque')

# casque
hd = [v.co for v in mo.data.vertices if v.co.z > mx.z - .13]
mn = Vector([min(p[k] for p in hd) for k in range(3)]); mx = Vector([max(p[k] for p in hd) for k in range(3)]); c = (mn + mx)/2
zc = mx.z - .115; R = Vector(((mx.x-mn.x)/2 + .020, (mx.y-mn.y)/2 + .016, mx.z - zc + .020)); C = Vector((c.x, c.y, zc))
bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=48, v_segments=32, radius=1)
def bord(v):   # découpe : front haut, oreilles couvertes, nuque basse
    a_ = math.atan2(v.co.y, abs(v.co.x)); av = max(0, math.sin(a_)); ar = max(0, -math.sin(a_)); return -.34 + av*.50 - ar*.14
bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < bord(v) - .1], context='VERTS')
for v in bm.verts:
    if v.co.z < bord(v): h_ = bord(v); e = math.sqrt(max(0, 1-h_*h_)) / max(1e-6, math.hypot(v.co.x, v.co.y)); v.co = Vector((v.co.x*e, v.co.y*e, h_))
bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=.004)
for v in bm.verts:
    q = v.co.copy(); q.x = math.copysign(abs(q.x)**.93, q.x); v.co = C + Vector((q.x*R.x, q.y*R.y, q.z*R.z))
lisse(bm, 3, .5, True); bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=.007); rigide(bm, {'tete': 1})
for sx in (-1, 1): boite(bm, C + Vector((sx*(R.x+.004), -.005, -.005)), (.012, .13, .026), .004, None, {'tete': 1})
boite(bm, C + Vector((0, R.y*.93, R.z*.42)), (.05, .018, .045), .005, Matrix.Rotation(.5, 4, 'X'), {'tete': 1})
o = objet(bm, 'casque', 'casque')
obs = [o for o in bpy.context.scene.objects if o.type == 'MESH']
for o in obs:
    if o.name in ('filtre', 'poches', 'ceinture', 'casque', 'gilet'):
        bpy.context.view_layer.objects.active = o; bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))
    o.parent = ao; k = o.modifiers.new('a', 'ARMATURE'); k.object = ao
    print(o.name, len(o.data.polygons))
print({n: tuple(round(x, 3) for x in OS[n][1]) for n in ('hanches', 'cou', 'tete', 'bras.R', 'avantbras.R', 'main.R', 'doigts1.R', 'cuisse.R', 'tibia.R', 'pied.R', 'orteils.R')})
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=SORTIE, export_format='GLTF_SEPARATE', export_yup=True, export_animations=False, export_skins=True, export_image_format='JPEG', export_jpeg_quality=85, export_influence_nb=4, export_def_bones=False)
