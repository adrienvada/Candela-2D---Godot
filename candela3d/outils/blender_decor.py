# Prépare les modèles Poly Haven (CC0) et modélise les deux armes manquantes.
#   python blender_decor.py <dossier des gltf Poly Haven> <dossier de sortie>
# Conventions de sortie (après export, repère Godot) : décor posé au sol et centré ;
# armes : canon vers -Z, origine dans la paume de la main droite.
import bpy, sys, os, math
from mathutils import Vector, Matrix
SRC, DST = sys.argv[1], sys.argv[2]

def vide(): bpy.ops.wm.read_factory_settings(use_empty=True)
def charge(nom):
    vide(); bpy.ops.import_scene.gltf(filepath=f"{SRC}/{nom}/{nom}.gltf"); bpy.context.view_layer.update()
    r = {}
    for o in list(bpy.context.scene.objects):
        if o.type != 'MESH': continue
        m = o.matrix_world.copy(); o.parent = None; o.data.transform(m); o.matrix_world = Matrix.Identity(4); r[o.name] = o
    return r
def bornes(obs):
    p = [v.co for o in obs for v in o.data.vertices]
    return Vector([min(q[k] for q in p) for k in range(3)]), Vector([max(q[k] for q in p) for k in range(3)])
def joindre(obs, nom):
    bpy.ops.object.select_all(action='DESELECT')
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    if len(obs) > 1: bpy.ops.object.join()
    obs[0].name = nom; obs[0].data.name = nom; return obs[0]
def exporte(obs, dossier, nom, qualite=82):
    d = f"{DST}/{dossier}"; os.makedirs(d, exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    for o in obs: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=f"{d}/{nom}.gltf", export_format='GLTF_SEPARATE', use_selection=True,
        export_yup=True, export_apply=True, export_tangents=False, export_image_format='JPEG', export_image_quality=qualite, export_jpeg_quality=qualite, export_animations=False)
    print("OK", dossier, nom, flush=True)

def allege(o, cible):
    if len(o.data.polygons) > cible:
        m = o.modifiers.new('d', 'DECIMATE'); m.ratio = cible / len(o.data.polygons)
        bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_apply(modifier='d')

def decor():
    simples = "steel_frame_shelves_01 steel_frame_shelves_03 wooden_crate_01 wooden_military_crate old_military_crate Barrel_01 Barrel_02 barrel_03 industrial_storage_cart metal_office_desk SchoolChair_01 drawer_cabinet metal_tool_chest concrete_road_barrier_02 power_box_01 utility_box_01 old_military_compressor portable_generator korean_fire_extinguisher_01 cardboard_box_01 hand_truck plastic_crate_01 trashbag worn_metal_rack covered_car metal_jerrycan old_tyre cement_bag industrial_wall_lamp".split()
    for n in (sys.argv[4:] or simples):
        o = joindre(list(charge(n).values()), n); allege(o, 9000)
        a, b = bornes([o])
        if max(b - a) > 9: o.data.transform(Matrix.Scale(.1, 4)); a, b = bornes([o])   # une étagère source est modélisée à l'échelle 10
        o.data.transform(Matrix.Translation((-(a.x+b.x)/2, -(a.y+b.y)/2, -a.z)))
        exporte([o], 'decor', n)
    if sys.argv[4:]: return
    r = charge('rollershutter_door')
    for k, n in (('rollershutter_door', 'rideau'), ('rollershutter_door_graffiti', 'rideau_tag')):
        o = r[k]; a, b = bornes([o]); o.data.transform(Matrix.Translation((-(a.x+b.x)/2, -b.y, -a.z))); o.name = n; exporte([o], 'decor', n)
    r = charge('modular_industrial_pipes_01')
    for k, n in (('02', 'tuyau_droit'), ('08', 'tuyau_vanne'), ('05', 'tuyau_u'), ('04', 'tuyau_coude')):
        o = r['modular_industrial_pipes_01_pipe' + k]; a, b = bornes([o]); o.data.transform(Matrix.Translation((-(a.x+b.x)/2, -b.y, -a.z))); o.name = n; exporte([o], 'decor', n)
    o = joindre(list(charge('hanging_industrial_lamp').values()), 'suspension'); exporte([o], 'decor', 'suspension')
    r = charge('mounted_fluorescent_lights'); o = r['mounted_fluorescent_lights_a']; a, b = bornes([o])
    o.data.transform(Matrix.Translation((0, -(a.y+b.y)/2, 0))); o.name = 'neon'; exporte([o], 'decor', 'neon')
    # Masque : seulement le visage, le tuyau et la cartouche pendraient sans physique.
    o = list(charge('old_gas_mask').values())[0]
    import bmesh
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < -0.235], context='VERTS'); bm.to_mesh(o.data)
    o.name = 'masque'; exporte([o], 'perso', 'masque')

# --- modélisation dure ------------------------------------------------------
MAT = {}
def mat(nom, c=(.05, .05, .055), met=0., rug=.5, emi=None):
    if nom in MAT: return MAT[nom]
    m = bpy.data.materials.new(nom); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*c, 1); b.inputs['Metallic'].default_value = met; b.inputs['Roughness'].default_value = rug
    if emi: b.inputs['Emission Color'].default_value = (*emi, 1); b.inputs['Emission Strength'].default_value = 1
    MAT[nom] = m; return m
def fini(o, m, biseau, seg=2):
    o.data.materials.clear(); o.data.materials.append(m)
    bpy.context.view_layer.objects.active = o; bpy.ops.object.select_all(action='DESELECT'); o.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if biseau:
        k = o.modifiers.new('b', 'BEVEL'); k.width = biseau; k.segments = seg; k.limit_method = 'ANGLE'; k.harden_normals = False
        bpy.ops.object.modifier_apply(modifier='b')
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(35))
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.cube_project(cube_size=.12); bpy.ops.object.mode_set(mode='OBJECT')
    return o
def boite(m, x, y, z, biseau=.002, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=((x[0]+x[1])/2, (y[0]+y[1])/2, (z[0]+z[1])/2), rotation=rot)
    o = bpy.context.object; o.scale = (x[1]-x[0], y[1]-y[0], z[1]-z[0]); return fini(o, m, biseau)
def tube(m, y0, y1, r, z, x=0, biseau=.001, n=28, r2=None):
    bpy.ops.mesh.primitive_cone_add(vertices=n, radius1=r, radius2=r2 if r2 else r, depth=y1-y0, location=(x, (y0+y1)/2, z), rotation=(-math.pi/2, 0, 0))
    return fini(bpy.context.object, m, biseau, 1)
def profil(m, pts, larg, biseau=.004, x=0):
    n = len(pts); v = [(x-larg/2, y, z) for y, z in pts] + [(x+larg/2, y, z) for y, z in pts]
    f = [tuple(range(n)), tuple(range(2*n-1, n-1, -1))] + [(i, i+n, (i+1) % n+n, (i+1) % n) for i in range(n)]
    me = bpy.data.meshes.new('p'); me.from_pydata(v, [], f); me.update()
    o = bpy.data.objects.new('p', me); bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o; bpy.ops.object.select_all(action='DESELECT'); o.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode='OBJECT')
    return fini(o, m, biseau, 3)
def lampe(y, z, e=1., x=0):
    a, p, l = mat('acier'), mat('polymere'), mat('lentille', (1, 1, 1), 0, .1, (1, 1, 1))
    return joindre([tube(a, y-.075*e, y, .0125*e, z, x), tube(a, y, y+.03*e, .0125*e, z, x, r2=.0175*e), tube(a, y+.03*e, y+.042*e, .0175*e, z, x),
        *[tube(p, y-.06*e+i*.012*e, y-.054*e+i*.012*e, .0135*e, z, x, 0) for i in range(4)], tube(l, y+.0415*e, y+.0428*e, .0145*e, z, x, 0)], 'lampe')
def reperes(d):
    r = []
    for k, p in d.items():
        e = bpy.data.objects.new(k, None); e.location = p; bpy.context.scene.collection.objects.link(e); r.append(e)
    return r
def mats():
    MAT.clear(); mat('acier', (.035, .036, .04), .9, .38); mat('polymere', (.018, .018, .02), 0, .62); mat('usure', (.16, .16, .17), 1, .3)

def armes():
    # Pistolet (Poly Haven) + silencieux
    r = charge('service_pistol'); mats(); T = Matrix.Rotation(math.pi/2, 4, 'Z') @ Matrix.Translation((.018, 0, -.012))
    p = 'service_pistol_'
    for k in ('pistol_b', 'magazine_empty', 'magazine_loaded', 'slide_b', 'hammer_b', 'trigger_b', 'bullet'): bpy.data.objects.remove(r[p+k])
    corps = joindre([r[p+'pistol_a'], r[p+'trigger_a'], r[p+'hammer_a']], 'corps'); cul = joindre([r[p+'slide_a']], 'culasse')
    for o in (corps, cul): o.data.transform(T); allege(o, 7000)
    sil = joindre([tube(mat('acier'), .185, .345, .0165, .048), tube(mat('usure'), .178, .186, .012, .048), tube(mat('polymere'), .3445, .3456, .006, .048)], 'silencieux')
    exporte([corps, cul, sil, lampe(.115, .012, .8)] + reperes(dict(canon=(0, .35, .048), torche=(0, .15, .012), main_g=(-.012, .012, -.03), douille=(.015, .04, .06))), 'armes', 'pistolet')
    # Fusil à verrou (Poly Haven)
    r = charge('bolt_action_rifle_7_62'); mats(); T = Matrix.Rotation(math.pi/2, 4, 'Z') @ Matrix.Translation((.345, 0, .004)); q = 'bolt_action_rifle_7_62'
    bpy.data.objects.remove(r[q+'_bullet_54mm'])
    corps = joindre([r[q], r[q+'_wrap'], r[q+'_scope'], r[q+'_trigger'], r[q+'_bolt_b']], 'corps'); cul = joindre([r[q+'_bolt_a']], 'culasse')
    for o in (corps, cul): o.data.transform(T); allege(o, 11000)
    exporte([corps, cul, lampe(.50, .004, 1.25)] + reperes(dict(canon=(0, .945, .035), torche=(0, .56, .004), main_g=(0, .36, -.012), douille=(.02, .12, .05))), 'armes', 'verrou')
    # Pistolet-mitrailleur, modélisé
    vide(); mats(); a, p, u = mat('acier'), mat('polymere'), mat('usure')
    c = [boite(a, (-.019, .019), (-.105, .165), (.032, .088), .006), boite(p, (-.0205, .0205), (-.06, .1), (.026, .05), .004),
         profil(p, [(-.028, .03), (.018, .03), (.004, -.085), (-.05, -.085)], .03, .008), boite(p, (-.004, .004), (.018, .078), (-.006, -.001), .001),
         boite(p, (-.004, .004), (.074, .08), (-.006, .03), .001), boite(u, (-.003, .003), (.036, .042), (.004, .03), .001),
         boite(p, (-.018, .018), (.092, .152), (-.02, .036), .004), boite(p, (-.024, .024), (.165, .325), (.03, .09), .01),
         tube(a, .32, .405, .0085, .066), tube(a, .395, .44, .0125, .066), boite(a, (-.01, .01), (-.1, .32), (.088, .095), .001),
         boite(a, (-.012, .012), (-.012-.075, -.06), (.095, .115), .002), boite(a, (-.003, .003), (.295, .31), (.095, .122), .001), boite(a, (-.013, -.009), (.292, .313), (.095, .118), .001), boite(a, (.009, .013), (.292, .313), (.095, .118), .001),
         tube(a, -.31, -.1, .006, .078, -.012), tube(a, -.31, -.1, .006, .078, .012), boite(p, (-.02, .02), (-.33, -.305), (-.035, .098), .007), boite(p, (-.016, .016), (-.24, -.16), (.066, .1), .006)]
    c += [boite(a, (-.0105, .0105), (-.095+i*.02, -.085+i*.02), (.095, .098), .0005) for i in range(20) if not (i < 2 or i > 18)]
    c += [boite(a, (-.0252, .0252), (.185+i*.028, .199+i*.028), (.052, .066), .002) for i in range(5)]
    corps = joindre(c, 'corps'); cul = joindre([boite(u, (.0185, .021), (.0, .06), (.058, .078), .001), tube(u, .0, .012, .005, .068, .026)], 'culasse')
    ch = joindre([profil(a, [(.1, .02), (.144, .02), (.15, -.08), (.166, -.165), (.122, -.175), (.105, -.085)], .024, .003)], 'chargeur')
    exporte([corps, cul, ch, lampe(.25, .013, .95)] + reperes(dict(canon=(0, .445, .066), torche=(0, .3, .013), main_g=(-.004, .235, .012), douille=(.022, .05, .068))), 'armes', 'mitraillette')
    # Fusil à pompe, modélisé
    vide(); mats(); a, p, u = mat('acier'), mat('polymere'), mat('usure')
    c = [boite(a, (-.0205, .0205), (-.07, .155), (.018, .09), .008), profil(p, [(-.06, .07), (-.06, .022), (-.02, .02), (-.028, -.085), (-.075, -.09), (-.085, -.01), (-.2, -.02), (-.355, -.065), (-.37, -.06), (-.365, .068), (-.35, .072), (-.16, .06)], .036, .010),
         boite(a, (-.0042, .0042), (-.02, .058), (-.012, -.007), .001), boite(a, (-.0042, .0042), (.053, .058), (-.012, .02), .001), boite(u, (-.003, .003), (.012, .018), (-.002, .02), .001),
         tube(a, .15, .655, .0125, .073), tube(a, .15, .52, .0138, .041), tube(a, .515, .535, .0155, .041), boite(a, (-.007, .007), (.5, .52), (.038, .078), .002), tube(u, .652, .657, .0095, .073), boite(u, (-.002, .002), (.63, .64), (.085, .093), .0005),
         boite(p, (.0205, .0265), (-.06, .06), (.04, .07), .002)] + [tube(mat('cartouche', (.35, .02, .015), 0, .45), 0, .055, .0095, .055, .031)] * 0
    corps = joindre(c, 'corps'); pompe = joindre([tube(p, .25, .415, .0255, .041, 0, .004)] + [tube(p, .262+i*.018, .271+i*.018, .0272, .041, 0, .001) for i in range(8)], 'culasse')
    exporte([corps, pompe, lampe(.5, .006, 1.15)] + reperes(dict(canon=(0, .66, .073), torche=(0, .555, .006), main_g=(0, .33, .012), douille=(.024, .05, .06))), 'armes', 'pompe')

if len(sys.argv) < 4 or sys.argv[3] == 'decor': decor()
if len(sys.argv) < 4 or sys.argv[3] == 'armes': armes()
