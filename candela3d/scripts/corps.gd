class_name Corps
extends Node3D
## Le corps visible d'un acteur. Aucune animation enregistrée : la marche, la visée et les
## mains sur l'arme sont calculées (cinématique inverse) ; la chute est un ragdoll de Verlet.

const COUCHES := 0x3FFC0     ## calques de rendu « acteurs » : un par personne, pour que sa torche ignore l'ombre de sa propre arme
static var _suivante := 0
var couche := 1 << 6; var couche_tete := 4
const COUCHES_TETE := 4 | 8       ## calque « tête locale », caché à la caméra à la première personne

var acteur: Acteur
var arme: Node3D             ## modèle de l'arme, repère : canon vers -Z
var arme_t := Transform3D()  ## pose de l'arme demandée par l'acteur (monde)
var _sk: Skeleton3D
var _r: Array[Transform3D] = []; var _g: Array[Transform3D] = []; var _parent: PackedInt32Array = []; var _ordre: PackedInt32Array = []
var _b := {}
var _phase := 0.0
var _allure := 0.0           ## 0 arrêt .. 1 marche .. 1,6 course
var _dirv := Vector3.FORWARD
var _hanche := 0.95
var _lacet_h := 0.0
var _pose_faite := {}
# ragdoll
var _pts: PackedVector3Array = []; var _prec: PackedVector3Array = []; var _liens: Array = []; var mort := false; var _t_mort := 0.0
var _tetes: Array[MeshInstance3D] = []
var culasse: Node3D; var chargeur: Node3D; var _cul0 := Vector3.ZERO
var recul := 0.0             ## 0..1, piloté par l'acteur au tir

static var _mats := {}

func _init(a: Acteur) -> void:
	acteur = a; top_level = true; couche = 1 << (6 + _suivante % 12); _suivante += 1
	var s: Node3D = (load("res://modeles/perso/operateur.gltf") as PackedScene).instantiate(); add_child(s)
	_sk = s.find_children("*", "Skeleton3D", true, false)[0]
	s.rotation = Vector3.ZERO
	for i in _sk.get_bone_count():
		_b[_sk.get_bone_name(i).replace(".", "_")] = i; _r.append(_sk.get_bone_global_rest(i)); _g.append(_r[i]); _parent.append(_sk.get_bone_parent(i))
	var fait := {}   # parents avant enfants
	while _ordre.size() < _r.size():
		for i in _r.size():
			if not fait.has(i) and (_parent[i] < 0 or fait.has(_parent[i])): fait[i] = true; _ordre.append(i)
	_sk.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	_habiller(s)
	arme = (load("res://modeles/armes/%s.gltf" % a.def.arme) as PackedScene).instantiate(); add_child(arme); arme.top_level = true
	for m: MeshInstance3D in arme.find_children("*", "MeshInstance3D", true, false):
		m.layers = couche
		for k in m.mesh.get_surface_count():
			var n := str(m.mesh.surface_get_material(k).resource_name) if m.mesh.surface_get_material(k) else ""
			if n in ["acier", "polymere", "usure", "lentille"]: m.set_surface_override_material(k, _matiere(n, a))
			if n == "lentille": a.lentilles.append(m.get_surface_override_material(k))
	culasse = arme.find_child("culasse", true, false); chargeur = arme.find_child("chargeur", true, false)
	if culasse: _cul0 = culasse.position

func marque(n: String) -> Node3D: return arme.find_child(n, true, false)

func _habiller(s: Node) -> void:
	var d: Dictionary = acteur.def
	for m: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
		var n := StringName(m.name); m.layers = couche; m.extra_cull_margin = 1.0
		if n in [&"casque", &"gilet", &"poches", &"sac", &"genouilleres", &"ceinture"] and not n in d.pieces: m.queue_free(); continue
		if n in [&"casque", &"cagoule", &"masque", &"filtre"]: _tetes.append(m)
		for k in m.mesh.get_surface_count():
			var mt := str(m.mesh.surface_get_material(k).resource_name)
			if mt != "" and mt in ["tissu", "maille", "gant", "cuir", "sangle", "casque", "polymere"]: m.set_surface_override_material(k, _matiere(mt, acteur))

static func _matiere(n: String, a: Acteur) -> StandardMaterial3D:
	var cle := n if not n in ["tissu", "sangle", "casque", "lentille"] else n + str(a.classe)
	if n != "lentille" and _mats.has(cle): return _mats[cle]
	var m := StandardMaterial3D.new(); _mats[cle] = m
	var p: Array = {   # couleur, métal, rugosité, normale, échelle uv, force
		"tissu": [a.def.tenue, 0.0, 1.0, "tissu", 3.2, 2.2], "sangle": [a.def.sangle, 0.0, 0.95, "toile", 4.0, 2.4], "casque": [(a.def.tenue as Color).lerp(Color(0.1, 0.1, 0.1), 0.3), 0.0, 0.62, "cuir", 7.0, 0.35],
		"maille": [Color(0.03, 0.03, 0.032), 0.0, 1.0, "maille", 7.0, 1.0], "gant": [Color(0.035, 0.034, 0.033), 0.0, 0.8, "cuir", 9.0, 1.0], "cuir": [Color(0.035, 0.028, 0.022), 0.0, 0.55, "cuir", 5.0, 0.8],
		"polymere": [Color(0.025, 0.025, 0.027), 0.0, 0.55, "cuir", 9.0, 0.5], "acier": [Color(0.09, 0.09, 0.1), 0.85, 0.42, "cuir", 14.0, 0.12], "usure": [Color(0.32, 0.31, 0.3), 1.0, 0.32, "cuir", 14.0, 0.1], "lentille": [Color(0.7, 0.75, 0.8), 0.0, 0.08, "", 1.0, 0.0]}[n]
	m.albedo_color = p[0]; m.metallic = p[1]; m.roughness = p[2]; m.uv1_scale = Vector3.ONE * p[4]
	if p[3] != "":
		m.normal_enabled = true; m.normal_texture = load("res://textures/%s_n.jpg" % p[3]); m.normal_scale = p[5]; m.roughness_texture = load("res://textures/%s_arm.jpg" % p[3]); m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN; m.ao_enabled = true; m.ao_texture = m.roughness_texture
	if n == "tissu": m.rim_enabled = true; m.rim = 0.08; m.rim_tint = 0.6
	if n == "lentille": m.emission_enabled = true; m.emission = a.def.torche.teinte; m.emission_energy_multiplier = 0.0
	return m

## À la première personne, la tête reste dans les ombres mais pas dans l'image.
func cacher_tete(oui: bool) -> void:
	for m in _tetes: m.layers = couche_tete if oui else couche

# --- outils de pose ---------------------------------------------------------
static func _repere(d: Vector3, pole: Vector3) -> Basis:
	var x := d.normalized(); var z := x.cross(pole)
	if z.length_squared() < 1e-6: z = x.cross(Vector3.UP if absf(x.y) < 0.9 else Vector3.RIGHT)
	z = z.normalized(); return Basis(x, z.cross(x), z)

func _oriente(os: int, d0: Vector3, p0: Vector3, d1: Vector3, p1: Vector3) -> Basis:
	return _repere(d1, p1) * _repere(d0, p0).transposed() * _r[os].basis

func _mets(os: String, t: Transform3D) -> void: var i: int = _b[os]; _g[i] = t; _pose_faite[i] = true

func _suite(os: String) -> Transform3D:   ## pose qu'aurait l'os s'il suivait son parent
	var i: int = _b[os]; var p := _parent[i]; return _g[p] * (_r[p].affine_inverse() * _r[i])

## Deux segments vers une cible : renvoie [milieu, bout atteint].
static func _deux_os(a: Vector3, cible: Vector3, l1: float, l2: float, pole: Vector3) -> Array[Vector3]:
	var v := cible - a; var d := clampf(v.length(), 0.05, (l1 + l2) * 0.998); var u := v.normalized(); var x := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d); var h := sqrt(maxf(0.0, l1 * l1 - x * x))
	var q := (pole - u * pole.dot(u)).normalized(); return [a + u * x + q * h, a + u * d]

func _membre(haut: String, bas: String, bout: String, a: Vector3, m: Vector3, e: Vector3, pole: Vector3) -> void:
	var ih: int = _b[haut]; var ib: int = _b[bas]; var ie: int = _b[bout]; var ra := _r[ih].origin; var rm := _r[ib].origin; var re := _r[ie].origin
	var ax := (re - ra).normalized(); var p0 := (rm - ra) - ax * (rm - ra).dot(ax)
	if bas.begins_with("tibia"): p0 = Vector3(0, 0, -1)
	_mets(haut, Transform3D(_oriente(ih, rm - ra, p0, m - a, pole), a)); _mets(bas, Transform3D(_oriente(ib, re - rm, p0, e - m, pole), m))

# --- pose vivante (repère local : origine aux pieds, -Z devant) --------------
func animer(dt: float) -> void:
	if mort: _ragdoll(dt); return
	var a := acteur; var inv := Transform3D(Basis(Vector3.UP, a.lacet), a.pos_vue); global_transform = inv; var loc := inv.affine_inverse(); _pose_faite.clear()
	var v := loc.basis * Vector3(a.velocity.x, 0, a.velocity.z); var sp := v.length()
	_allure = lerpf(_allure, sp / 3.2, 1.0 - exp(-dt * 12.0))
	if sp > 0.3: _dirv = _dirv.slerp(v / sp, 1.0 - exp(-dt * 10.0)).normalized() if _dirv.dot(v / sp) > -0.98 else v / sp
	var acc := a.accroupi_f; var foulee := lerpf(1.25, 2.1, clampf(_allure - 0.6, 0, 1)) * lerpf(1.0, 0.72, acc); _phase = fposmod(_phase + sp * dt / foulee, 1.0)
	var k := clampf(_allure * 1.6, 0.0, 1.0); var course := clampf(_allure - 1.15, 0.0, 0.6) / 0.45
	# Bassin : tourné vers la marche quand on se déplace de biais
	var biais := clampf(atan2(-_dirv.x, -_dirv.z), -PI, PI)
	if absf(biais) > PI * 0.6: biais -= signf(biais) * PI
	_lacet_h = lerpf(_lacet_h, clampf(biais, -0.75, 0.75) * k, 1.0 - exp(-dt * 8.0))
	var bob := absf(sin(_phase * TAU)) * 0.028 * k
	_hanche = lerpf(0.925, 0.56, acc) - bob - 0.02 * course
	var pb := Vector3(sin(_phase * TAU) * 0.018 * k, _hanche, 0.05 + 0.10 * acc); var bh := Basis(Vector3.UP, _lacet_h) * Basis(Vector3.RIGHT, -0.10 - 0.25 * acc - 0.18 * course)
	var ih: int = _b.hanches; _mets("hanches", Transform3D(bh * _r[ih].basis, pb))
	# Dos : réparti entre le bassin et le buste, qui suit l'arme
	var buste := Basis(Vector3.UP, -0.18 * (1.0 - course)) * Basis(Vector3.RIGHT, -0.13 - 0.38 * acc - 0.22 * course + a.tangage * 0.35)
	var qh := bh.get_rotation_quaternion(); var qb := buste.get_rotation_quaternion()
	for o: Array in [["dos1", 0.3], ["dos2", 0.65], ["torse", 1.0]]: _mets(o[0], Transform3D(Basis(qh.slerp(qb, o[1])) * _r[_b[o[0]]].basis, _suite(o[0]).origin))
	var qt := (Basis(Vector3.RIGHT, a.tangage * 0.85 - 0.05)).get_rotation_quaternion()
	_mets("cou", Transform3D(Basis(qb.slerp(qt, 0.5)) * _r[_b.cou].basis, _suite("cou").origin)); _mets("tete", Transform3D(Basis(qt) * _r[_b.tete].basis, _suite("tete").origin))
	# Jambes
	for s: float in [-1.0, 1.0]:
		var c := "_L" if s < 0 else "_R"; var ph := fposmod(_phase + (0.5 if s < 0 else 0.0), 1.0); var amp := foulee * 0.25 * k; var av := 0.0; var lev := 0.0; var pied := 0.0
		if ph < 0.55: av = lerpf(1.0, -1.0, ph / 0.55); pied = clampf(-av - 0.45, 0, 1) * 0.7
		else: var q := (ph - 0.55) / 0.45; av = lerpf(-1.0, 1.0, smoothstep(0.0, 1.0, q)); lev = sin(q * PI) * lerpf(0.09, 0.26, course); pied = lerpf(0.45, -0.3, q)
		var repos := Vector3(s * (0.13 + 0.03 * acc), 0, -s * (0.12 + 0.12 * acc) * (1.0 - k)); var cheville := 0.09
		var cible := repos + _dirv * av * amp + Vector3(0, cheville + (lev + maxf(pied, 0.0) * 0.12) * k, 0.02)
		var an := _suite("cuisse" + c).origin; var l1 := _r[_b["cuisse" + c]].origin.distance_to(_r[_b["tibia" + c]].origin); var l2 := _r[_b["tibia" + c]].origin.distance_to(_r[_b["pied" + c]].origin)
		var pole := Basis(Vector3.UP, _lacet_h * 0.8) * Vector3(s * 0.18, 0, -1); var j := _deux_os(an, cible, l1, l2, pole); _membre("cuisse" + c, "tibia" + c, "pied" + c, an, j[0], j[1], pole)
		_mets("pied" + c, Transform3D(Basis(Vector3.UP, _lacet_h * 0.8 - s * 0.12) * Basis(Vector3.RIGHT, -pied * k) * _r[_b["pied" + c]].basis, j[1]))
	# Bras : les mains vont chercher l'arme
	var w := loc * arme_t; _bras("_R", w, false); _bras("_L", w, true)
	_ecrire()
	arme.global_transform = arme_t
	if culasse: culasse.position = _cul0 + Vector3(0, 0, recul * float(a.arme_def.culasse))

func _bras(c: String, w: Transform3D, gauche: bool) -> void:
	var s := -1.0 if gauche else 1.0; var av := -w.basis.z; var ht := w.basis.y; var dr := w.basis.x; var im: int = _b["main" + c]
	var d1: Vector3; var paume: Vector3; var pos: Vector3; var pi_: bool = acteur.def.arme == &"pistolet"
	if not gauche: d1 = (av - ht * 0.25 - dr * 0.12).normalized(); paume = -dr; pos = w.origin - av * 0.075 + dr * 0.022 + ht * 0.012
	else:
		var g := w * (acteur.main_g + acteur.main_g_decal)
		if pi_: d1 = (av - ht * 0.35 + dr * 0.30).normalized(); paume = dr; pos = g - av * 0.075 - dr * 0.035 - ht * 0.005
		else: d1 = (av * 0.75 + dr * 0.55 + ht * 0.10).normalized(); paume = (ht + dr * 0.25).normalized(); pos = g - av * 0.06 - dr * 0.062 - ht * 0.040
	var d0 := _r[_b["doigts1" + c]].origin - _r[im].origin; var k0 := _r[_b["index1" + c]].origin - _r[_b["doigts1" + c]].origin
	# paume = k×d à droite, d×k à gauche ; on en tire l'axe « index » voulu
	var k1 := (paume.cross(d1) if gauche else d1.cross(paume)).normalized(); var bm := _oriente(im, d0, k0, d1, k1)
	var ep := _suite("clavicule" + c); _mets("clavicule" + c, ep); var a := _suite("bras" + c).origin
	var l1 := _r[_b["bras" + c]].origin.distance_to(_r[_b["avantbras" + c]].origin); var l2 := _r[_b["avantbras" + c]].origin.distance_to(_r[im].origin)
	var manque := a.distance_to(pos) - (l1 + l2) * 0.985
	if manque > 0.0: ep.origin += (pos - a).normalized() * minf(manque, 0.09); _mets("clavicule" + c, ep); a = _suite("bras" + c).origin
	var pole := Vector3(s * (0.75 if not gauche else 0.45), -1.0, 0.25); var j := _deux_os(a, pos, l1, l2, pole)
	_membre("bras" + c, "avantbras" + c, "main" + c, a, j[0], j[1], pole)
	# le poignet partage la torsion entre l'avant-bras et la main
	var ip: int = _b["poignet" + c]; var sp := _suite("poignet" + c); var qa := sp.basis.get_rotation_quaternion(); var qm := (bm * _r[im].basis.inverse() * _r[ip].basis).get_rotation_quaternion(); var axe := (j[1] - j[0]).normalized(); var dq := qm * qa.inverse()
	var proj := axe * Vector3(dq.x, dq.y, dq.z).dot(axe); var tw := Quaternion(proj.x, proj.y, proj.z, dq.w)   # composante de torsion
	if tw.length_squared() > 1e-5: _mets("poignet" + c, Transform3D(Basis(Quaternion.IDENTITY.slerp(tw.normalized(), 0.6) * qa), sp.origin))
	_mets("main" + c, Transform3D(bm, j[1]))
	# doigts refermés
	var ax := d1.cross(paume).normalized(); var p := 1.0 if not gauche or pi_ else 0.8
	for f: Array in [["doigts1", 1.25 * p], ["doigts2", 1.35 * p], ["index1", (0.55 if not gauche else 1.15 * p)], ["index2", (0.75 if not gauche else 1.3 * p)]]:
		var t := _suite(f[0] + c); _mets(f[0] + c, Transform3D(Basis(ax, f[1]) * t.basis, t.origin))
	var tp := _suite("pouce1" + c); _mets("pouce1" + c, Transform3D(Basis(k1, (0.35 if gauche else -0.35)) * tp.basis, tp.origin))

func _ecrire() -> void:
	for i in _ordre:
		var p := _parent[i]
		if not _pose_faite.has(i): _g[i] = _g[p] * (_r[p].affine_inverse() * _r[i]) if p >= 0 else _r[i]
		var l := _g[p].affine_inverse() * _g[i] if p >= 0 else _g[i]
		_sk.set_bone_pose_position(i, l.origin); _sk.set_bone_pose_rotation(i, l.basis.get_rotation_quaternion())

func os_monde(n: String) -> Vector3: return global_transform * _g[_b[n]].origin

# --- chute ------------------------------------------------------------------
const PTS := ["hanches", "cou", "tete", "bras_L", "bras_R", "avantbras_L", "avantbras_R", "main_L", "main_R", "cuisse_L", "cuisse_R", "tibia_L", "tibia_R", "pied_L", "pied_R"]

func tomber(elan: Vector3, impact: String) -> void:
	mort = true; _t_mort = 0.0; cacher_tete(false); _pts.clear(); _prec.clear(); _liens.clear()
	for n in PTS: _pts.append(os_monde(n))
	_pts[2] += Vector3.UP * 0.12
	for i in _pts.size():
		var f := 1.0 + (1.6 if PTS[i] in ([&"tete", &"cou"] if impact == "tete" else [&"cou", &"bras_L", &"bras_R"]) else 0.0)
		_prec.append(_pts[i] - (acteur.velocity * 0.7 + elan * f * randf_range(0.8, 1.2)) / 120.0)
	for l: Array in [[0, 1], [1, 2], [1, 3], [1, 4], [3, 4], [0, 9], [0, 10], [9, 10], [3, 9], [4, 10], [3, 10], [4, 9], [3, 0], [4, 0], [1, 9], [1, 10], [2, 3], [2, 4], [3, 5], [5, 7], [4, 6], [6, 8], [9, 11], [11, 13], [10, 12], [12, 14]]:
		_liens.append([l[0], l[1], _pts[l[0]].distance_to(_pts[l[1]]), 1.0])
	for l: Array in [[9, 13, 0.45], [10, 14, 0.45], [3, 7, 0.22], [4, 8, 0.22], [11, 12, 0.16], [13, 14, 0.16], [2, 0, 0.6]]: _liens.append([l[0], l[1], l[2], 0.0])   # distances minimales

func _ragdoll(dt: float) -> void:
	_t_mort += dt
	if _t_mort > 4.0: return
	var e := get_world_3d().direct_space_state; var h := minf(dt, 1.0 / 30.0); var n := maxi(1, roundi(h * 120.0)); var hh := h / n
	for k in n:
		for i in _pts.size():
			var sol := _pts[i].y < 0.13; var v := (_pts[i] - _prec[i]) * (0.90 if sol else 0.995); var q := _pts[i] + v + Vector3(0, -9.8 * hh * hh, 0)
			if k == 0 and (q - _pts[i]).length_squared() > 1e-5:
				var r := e.intersect_ray(PhysicsRayQueryParameters3D.create(_pts[i], q + (q - _pts[i]).normalized() * 0.07, 1))
				if r and absf(r.normal.y) < 0.7: q = r.position + r.normal * 0.07
			_prec[i] = _pts[i]; _pts[i] = q
		for it in 7:
			for l: Array in _liens:
				var d := _pts[l[1]] - _pts[l[0]]; var m := d.length()
				if m < 1e-4 or (l[3] == 0.0 and m > l[2]): continue
				var c: Vector3 = d * (0.5 * (m - l[2]) / m); _pts[l[0]] += c; _pts[l[1]] -= c
			for i in _pts.size(): _pts[i].y = maxf(_pts[i].y, 0.13 if i < 5 or i == 9 or i == 10 else 0.07)
	global_transform = Transform3D.IDENTITY; _pose_faite.clear()
	var dr := (_pts[10] - _pts[9]).normalized(); var ht := (_pts[1] - _pts[0]).normalized(); var bb := Basis(dr, ht, dr.cross(ht)).orthonormalized()
	var dre := (_pts[4] - _pts[3]).normalized(); var bt := Basis(dre, ht, dre.cross(ht)).orthonormalized(); var qa := bb.get_rotation_quaternion(); var qb := bt.get_rotation_quaternion()
	_mets("hanches", Transform3D(bb * _r[_b.hanches].basis, _pts[0]))
	for o: Array in [["dos1", 0.3], ["dos2", 0.65], ["torse", 1.0], ["cou", 1.0]]: _mets(o[0], Transform3D(Basis(qa.slerp(qb, o[1])) * _r[_b[o[0]]].basis, _suite(o[0]).origin))
	var u := (_pts[2] - _pts[1]).normalized(); _mets("tete", Transform3D(Basis(Quaternion(bt.y, u) if bt.y.dot(u) > -0.95 else Quaternion.IDENTITY) * bt * _r[_b.tete].basis, _suite("tete").origin))
	for c: Array in [["_L", 3, 5, 7, 9, 11, 13], ["_R", 4, 6, 8, 10, 12, 14]]:
		var a := _suite("bras" + c[0]).origin; var pb: Vector3 = _pts[c[2]] - (_pts[c[1]] + _pts[c[3]]) / 2.0; pb = pb if pb.length() > 0.02 else bt.z
		_membre("bras" + c[0], "avantbras" + c[0], "main" + c[0], a, a + _pts[c[2]] - _pts[c[1]], a + _pts[c[3]] - _pts[c[1]], pb)
		var j := _suite("cuisse" + c[0]).origin; _membre("cuisse" + c[0], "tibia" + c[0], "pied" + c[0], j, j + _pts[c[5]] - _pts[c[4]], j + _pts[c[6]] - _pts[c[4]], -bb.z)
	_ecrire()
