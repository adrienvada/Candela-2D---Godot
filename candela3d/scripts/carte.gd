class_name Carte
extends Node3D
## Construit une carte du catalogue (cartes.gd) : murs, sols, décor, lampes, collisions, navigation.
## Les murs se déduisent des pièces ; portes et baies se posent sur les arêtes. x va vers l'est,
## z vers le sud, en mètres.

const H := 3.6
const EP := 0.15             ## demi-épaisseur des murs
const PAS := 0.5             ## maille des murs et de la navigation

var id: StringName; var nom := ""; var L := 0.0; var P := 0.0
var salles: Array; var ouvertures: Array; var def: Dictionary
var zones: Array             ## ce qui se rallume d'un coup : une pièce, ou un quartier d'une carte simple
var rallumage: Array         ## ordre du retour du courant
var grille := AStarGrid2D.new()
var lampes: Array[Dictionary] = []
var _obst: Array[Rect2] = []
static var _mats := {}
static var _bruit: Texture2D
var _rng := RandomNumberGenerator.new()
var _monde: StaticBody3D
var _passage: StaticBody3D

func construire(quelle: StringName) -> Carte:
	def = Cartes.complete(quelle); id = def.id; nom = def.nom; L = def.L; P = def.P; salles = def.salles; ouvertures = def.ouvertures; zones = def.zones; rallumage = def.rallumage
	name = "Carte"; _rng.seed = 11; Lumiere.vider(); _preparer_bruit()
	_monde = StaticBody3D.new(); _monde.collision_layer = 1; _monde.collision_mask = 0; add_child(_monde)
	_passage = StaticBody3D.new(); _passage.collision_layer = 4; _passage.collision_mask = 0; add_child(_passage)
	_murs(); _sols(); _massifs(); _decor(); _plafonds(); _lumieres(); _navigation(); return self

static func _preparer_bruit() -> void:
	if _bruit: return
	var fb := FastNoiseLite.new(); fb.frequency = 0.011; fb.fractal_octaves = 5; fb.seed = 3
	var img := fb.get_seamless_image(512, 512); img.convert(Image.FORMAT_RGB8); img.generate_mipmaps(); _bruit = ImageTexture.create_from_image(img)

# --- matières ---------------------------------------------------------------
static func matiere(n: StringName) -> Material:
	_preparer_bruit()
	if _mats.has(n): return _mats[n]
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/surface.gdshader")
	var d: Dictionary = {
		&"mur_usine": ["mur_usine", 2.2, Color(0.62, 0.55, 0.52), 0.35, Color(0, 0, 0, 0), 0.0], &"mur_beton": ["mur_beton", 3.2, Color(0.72, 0.74, 0.78), 0.6, Color(0, 0, 0, 0), 0.0],
		&"mur_brique": ["mur_brique", 2.4, Color(0.75, 0.78, 0.78), 0.45, Color(0.10, 0.13, 0.12, 0.0), 0.0], &"mur_platre": ["mur_platre", 2.8, Color(0.85, 0.86, 0.80), 0.2, Color(0.12, 0.19, 0.16, 1.0), 0.0],
		&"mur_carreaux": ["mur_carreaux", 1.3, Color(0.78, 0.82, 0.80), 0.2, Color(0, 0, 0, 0), 0.0], &"mur_rouille": ["rouille", 1.6, Color(0.55, 0.55, 0.55), 0.5, Color(0, 0, 0, 0), 0.0],
		&"sol_beton": ["sol_beton", 3.0, Color(1.7, 1.65, 1.6), 0.2, Color(0, 0, 0, 0), 1.0], &"sol_use": ["sol_use", 2.6, Color(0.85, 0.85, 0.82), 0.0, Color(0, 0, 0, 0), 0.75],
		&"sol_carreaux": ["sol_carreaux", 2.0, Color(1.0, 1.0, 0.96), 0.2, Color(0, 0, 0, 0), 0.6], &"sol_acier": ["sol_acier", 1.4, Color(1.1, 1.1, 1.1), 0.75, Color(0, 0, 0, 0), 0.5],
		&"plafond": ["plafond", 2.4, Color(0.6, 0.62, 0.65), 0.95, Color(0, 0, 0, 0), 0.0], &"chant": ["mur_beton", 2.4, Color(0.42, 0.43, 0.45), 0.8, Color(0, 0, 0, 0), 0.0],
	}
	var a: Array = d[n]
	m.set_shader_parameter("t_c", load("res://textures/%s_c.jpg" % a[0])); m.set_shader_parameter("t_n", load("res://textures/%s_n.jpg" % a[0])); m.set_shader_parameter("t_arm", load("res://textures/%s_arm.jpg" % a[0]))
	m.set_shader_parameter("bruit", _bruit); m.set_shader_parameter("echelle", a[1]); m.set_shader_parameter("teinte", a[2]); m.set_shader_parameter("gris", a[3]); m.set_shader_parameter("bande", a[4]); m.set_shader_parameter("humide", a[5])
	_mats[n] = m; return m

func salle_de(x: float, z: float) -> int:
	for i in salles.size():
		if (salles[i].r as Rect2).has_point(Vector2(x, z)): return i
	return -1

func _type(axe: String, c: float, t: float) -> String:
	for o: Array in ouvertures:
		if o[0] == axe and is_equal_approx(o[1], c) and t > o[2] and t < o[3]: return o[4]
	return "plein"

# --- murs -------------------------------------------------------------------
var _st := {}   ## matière -> SurfaceTool

func _outil(n: StringName) -> SurfaceTool:
	if not _st.has(n): var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); _st[n] = s
	return _st[n]

func _quad(n: StringName, a: Vector3, b: Vector3, c: Vector3, d: Vector3, nor: Vector3) -> void:
	var s := _outil(n); var h := absf(nor.y) > 0.5
	for p: Vector3 in [a, b, c, a, c, d]:
		s.set_normal(nor); s.set_uv(Vector2(p.x, p.z) if h else Vector2(p.z if absf(nor.x) > 0.5 else p.x, -p.y)); s.add_vertex(p)

func _face(f: Array[StringName], a: Vector3, b: Vector3) -> void:
	_quad(f[0], Vector3(a.x, b.y, a.z), Vector3(a.x, b.y, b.z), Vector3(a.x, a.y, b.z), Vector3(a.x, a.y, a.z), Vector3.LEFT)
	_quad(f[1], Vector3(b.x, b.y, b.z), Vector3(b.x, b.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3.RIGHT)
	_quad(f[2], Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z), Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3.FORWARD)
	_quad(f[3], Vector3(a.x, b.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z), Vector3.BACK)
	_quad(f[4], Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z), Vector3.UP)
	_quad(f[5], Vector3(a.x, a.y, b.z), Vector3(b.x, a.y, b.z), Vector3(b.x, a.y, a.z), Vector3(a.x, a.y, a.z), Vector3.DOWN)

func _collision(a: Vector3, b: Vector3, nav := true) -> void:
	for s in [_monde, _passage]:
		var c := CollisionShape3D.new(); var f := BoxShape3D.new(); f.size = b - a; c.shape = f; c.position = (a + b) / 2.0; s.add_child(c)
	if nav and a.y < 1.0: _obst.append(Rect2(a.x, a.z, b.x - a.x, b.z - a.z))

func _mur_mat(i: int) -> StringName: return StringName("mur_" + str(salles[i].mur)) if i >= 0 else &"chant"

func _murs() -> void:
	for axe: String in ["x", "z"]:
		var n_c := int((L if axe == "x" else P) / PAS); var n_t := int((P if axe == "x" else L) / PAS)
		for i in n_c + 1:
			var c := i * PAS; var debut := 0; var cle := []
			for j in n_t + 1:
				var t := (j + 0.5) * PAS; var k := []
				if j < n_t:
					var g := salle_de(c - 0.1, t) if axe == "x" else salle_de(t, c - 0.1); var d := salle_de(c + 0.1, t) if axe == "x" else salle_de(t, c + 0.1)
					if g != d: k = [g, d, _type(axe, c, t)]
				if k != cle:
					if not cle.is_empty(): _troncon(axe, c, debut * PAS, j * PAS, cle)
					cle = k; debut = j
	var mesh := ArrayMesh.new()
	for n: StringName in _st: _st[n].generate_tangents(); _st[n].set_material(matiere(n)); mesh = _st[n].commit(mesh)
	_st.clear(); var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC; add_child(mi)

## Vrai si le mur continue tout droit au-delà de l'extrémité ; sinon l'angle est à fermer.
func _angle(axe: String, c: float, t: float, sens: float) -> float:
	var u := t + sens * 0.2; var a := salle_de(c - 0.1, u) if axe == "x" else salle_de(u, c - 0.1); var b := salle_de(c + 0.1, u) if axe == "x" else salle_de(u, c + 0.1)
	return 0.0 if a != b or a != -1 else sens * (EP if axe == "x" else EP - 0.002)

func _troncon(axe: String, c: float, t0: float, t1: float, cle: Array) -> void:
	t0 += _angle(axe, c, t0, -1.0); t1 += _angle(axe, c, t1, 1.0)
	var morceaux := [[0.0, H]]
	if cle[2] == "porte": morceaux = [[2.25, H]]
	elif cle[2] == "baie": morceaux = [[0.0, 1.05], [2.15, H]]
	for m: Array in morceaux:
		var a := Vector3(c - EP, m[0], t0) if axe == "x" else Vector3(t0, m[0], c - EP); var b := Vector3(c + EP, m[1], t1) if axe == "x" else Vector3(t1, m[1], c + EP)
		var f: Array[StringName] = [&"chant", &"chant", &"chant", &"chant", &"chant", &"chant"]
		if axe == "x": f[0] = _mur_mat(cle[0]); f[1] = _mur_mat(cle[1])
		else: f[2] = _mur_mat(cle[0]); f[3] = _mur_mat(cle[1])
		_face(f, a, b); _collision(a, b)
	if cle[2] != "plein":   # huisserie d'acier
		var y0 := 0.0 if cle[2] == "porte" else 1.05; var y1 := 2.25 if cle[2] == "porte" else 2.15; var e := 0.06; var r := EP + 0.025; var g: Array[StringName] = []; g.resize(6); g.fill(&"mur_rouille")
		for q: Array in [[t0, t0 + e, y0, y1], [t1 - e, t1, y0, y1], [t0, t1, y1 - e, y1]] + ([] if cle[2] == "porte" else [[t0, t1, y0, y0 + e]]):
			_face(g, Vector3(c - r, q[2], q[0]) if axe == "x" else Vector3(q[0], q[2], c - r), Vector3(c + r, q[3], q[1]) if axe == "x" else Vector3(q[1], q[3], c + r))

func _sols() -> void:
	for s: Dictionary in salles:
		var r: Rect2 = s.r; _quad(StringName("sol_" + str(s.sol)), Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.position.y), Vector3(r.end.x, 0, r.end.y), Vector3(r.position.x, 0, r.end.y), Vector3.UP)
	var mesh := ArrayMesh.new()
	for n: StringName in _st: _st[n].generate_tangents(); _st[n].set_material(matiere(n)); mesh = _st[n].commit(mesh)
	_st.clear(); var mi := MeshInstance3D.new(); mi.mesh = mesh; add_child(mi); _collision(Vector3(-1, -1, -1), Vector3(L + 1, 0, P + 1), false)

func _plafonds() -> void:
	for s: Dictionary in salles:
		var r: Rect2 = s.r; _quad(&"plafond", Vector3(r.position.x, H - 0.02, r.end.y), Vector3(r.end.x, H - 0.02, r.end.y), Vector3(r.end.x, H - 0.02, r.position.y), Vector3(r.position.x, H - 0.02, r.position.y), Vector3.DOWN)
		var f: Array[StringName] = []; f.resize(6); f.fill(&"mur_rouille")
		var x := r.position.x + 2.0
		while x < r.end.x - 0.5: _face(f, Vector3(x, H - 0.24, r.position.y), Vector3(x + 0.12, H - 0.02, r.end.y)); x += 3.0
	var mesh := ArrayMesh.new()
	for n: StringName in _st: _st[n].generate_tangents(); _st[n].set_material(matiere(n)); mesh = _st[n].commit(mesh)
	_st.clear(); var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.layers = 2; add_child(mi); _collision(Vector3(-1, H, -1), Vector3(L + 1, H + 1, P + 1), false)
	# Gaines et conduites sous plafond
	for g: Array in def.gaines:
		var a := Vector3(g[0], H - 0.5, g[1]); var b := Vector3(g[2], H - 0.5, g[3]); var m := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = g[4] / 2; c.bottom_radius = c.top_radius; c.height = a.distance_to(b); c.radial_segments = 20; m.mesh = c
		var mt := StandardMaterial3D.new(); mt.albedo_color = Color(0.4, 0.42, 0.44); mt.metallic = 0.8; mt.roughness = 0.5; mt.uv1_triplanar = true; mt.uv1_scale = Vector3.ONE * 0.7; mt.normal_enabled = true; mt.normal_texture = load("res://textures/plafond_n.jpg"); mt.roughness_texture = load("res://textures/rouille_arm.jpg"); c.material = mt
		m.layers = 2; m.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized())); m.position = (a + b) / 2; add_child(m)

func _massifs() -> void:
	for m: Array in def.massifs:
		var mi := MeshInstance3D.new(); var a := Vector3(m[1], 0, m[2])
		if m[0] == "boite":
			var d := Vector3(m[3], 0, m[4]) / 2.0; var f: Array[StringName] = []; f.resize(6); f.fill(StringName("mur_" + str(m[6]))); f[4] = &"chant"; _face(f, a - d, a + d + Vector3(0, m[5], 0)); _collision(a - d, a + d + Vector3(0, m[5], 0))
			var mesh := ArrayMesh.new()
			for n: StringName in _st: _st[n].generate_tangents(); _st[n].set_material(matiere(n)); mesh = _st[n].commit(mesh)
			_st.clear(); mi.mesh = mesh
		else:
			var c := CylinderMesh.new(); c.top_radius = m[3] / 2.0; c.bottom_radius = c.top_radius; c.height = m[5]; c.radial_segments = 40
			var mt := StandardMaterial3D.new(); mt.albedo_texture = load("res://textures/rouille_c.jpg"); mt.albedo_color = Color(0.5, 0.52, 0.5); mt.normal_enabled = true; mt.normal_texture = load("res://textures/rouille_n.jpg"); mt.roughness_texture = load("res://textures/rouille_arm.jpg"); mt.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN; mt.metallic = 0.35; mt.uv1_scale = Vector3(4, 2, 1); c.material = mt
			mi.mesh = c; mi.position = a + Vector3(0, m[5] / 2.0, 0)
			var bm := mt.duplicate() as StandardMaterial3D; bm.uv1_scale = Vector3(6, 0.2, 1)
			for y: float in [0.12, m[5] * 0.5, m[5] - 0.1]:
				var t := MeshInstance3D.new(); var cc := CylinderMesh.new(); cc.top_radius = c.top_radius + 0.03; cc.bottom_radius = cc.top_radius; cc.height = 0.09; cc.radial_segments = 40; cc.material = bm; t.mesh = cc; t.position = a + Vector3(0, y, 0); add_child(t)
			for s in [_monde, _passage]:
				var k := CollisionShape3D.new(); var cy := CylinderShape3D.new(); cy.radius = c.top_radius; cy.height = m[5]; k.shape = cy; k.position = mi.position; s.add_child(k)
			_obst.append(Rect2(a.x - c.top_radius, a.z - c.top_radius, c.top_radius * 2, c.top_radius * 2))
		add_child(mi)

# --- décor ------------------------------------------------------------------
static var _modeles := {}

func _modele(n: String) -> Dictionary:
	if _modeles.has(n): return _modeles[n]
	var s: Node = (load("res://modeles/decor/%s.gltf" % n) as PackedScene).instantiate()
	var mi := _premier(s); var mesh := mi.mesh; var d := {mesh = mesh, forme = mesh.create_trimesh_shape(), aabb = mesh.get_aabb(), niveaux = []}
	if n.contains("shelves") or n.contains("rack"): d.niveaux = _niveaux(mesh)
	s.free(); _modeles[n] = d; return d

static func _premier(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D: return n
	for c in n.get_children():
		var r := _premier(c)
		if r: return r
	return null

## Repère les plateaux d'une étagère dans son maillage, pour y poser des cartons.
static func _niveaux(mesh: Mesh) -> Array:
	var bacs := {}
	for i in mesh.get_surface_count():
		var ar := mesh.surface_get_arrays(i); var v: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]; var ix: PackedInt32Array = ar[Mesh.ARRAY_INDEX]
		for t in range(0, ix.size(), 3):
			var a := v[ix[t]]; var b := v[ix[t + 1]]; var c := v[ix[t + 2]]; var n := (c - a).cross(b - a); var aire := n.length() / 2.0
			if aire < 0.002 or n.y / (aire * 2.0) < 0.95: continue
			var k := Vector2i(roundi(a.y * 25.0), 0); var r := Rect2(a.x, a.z, 0, 0).expand(Vector2(b.x, b.z)).expand(Vector2(c.x, c.z))
			if bacs.has(k): bacs[k] = [(bacs[k][0] as Rect2).merge(r), bacs[k][1] + aire, maxf(bacs[k][2], a.y)]
			else: bacs[k] = [r, aire, a.y]
	var out := []
	for k: Vector2i in bacs:
		var r: Rect2 = bacs[k][0]
		if bacs[k][1] > 0.18 and r.size.x > 0.4 and r.size.y > 0.25: out.append([bacs[k][2], r])
	return out

func poser(n: String, x: float, z: float, rot: float, y := 0.0, solide := true) -> void:
	var m := _modele(n); var mi := MeshInstance3D.new(); mi.mesh = m.mesh; mi.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(rot)), Vector3(x, y, z)); add_child(mi)
	if not solide:
		mi.visibility_range_end = 26.0; return
	var c := CollisionShape3D.new(); c.shape = m.forme; c.transform = mi.transform; _monde.add_child(c)
	var bb: AABB = m.aabb
	if y < 1.0:
		var k := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = bb.size; k.shape = b; k.transform = mi.transform * Transform3D(Basis.IDENTITY, bb.get_center()); _passage.add_child(k)
		var g := mi.transform * bb; _obst.append(Rect2(g.position.x, g.position.z, g.size.x, g.size.z))
	for niv: Array in m.niveaux:
		var r: Rect2 = niv[1]; var px := r.position.x + 0.28
		while px < r.end.x - 0.22:
			if _rng.randf() < 0.62:
				var o: String = ["cardboard_box_01", "cardboard_box_01", "plastic_crate_01", "metal_jerrycan", "wooden_crate_01"][_rng.randi() % 5]
				if o == "wooden_crate_01" and px > r.end.x - 0.5: o = "cardboard_box_01"
				var w := mi.transform * Vector3(px, niv[0], r.get_center().y); poser(o, w.x, w.z, rot + _rng.randf_range(-14, 14) + (90.0 if o == "metal_jerrycan" else 0.0), w.y, false)
			px += _rng.randf_range(0.5, 0.8)

func _decor() -> void:
	for d: Array in def.decor: poser(d[0], d[1], d[2], d[3], d[4] if d.size() > 4 else 0.0)

# --- lumières ---------------------------------------------------------------
func _spot(pos: Vector3, dir: Vector3, angle: float, portee: float, e: float, c: Color, brume: float) -> SpotLight3D:
	var s := SpotLight3D.new(); s.spot_angle = angle; s.spot_range = portee; s.light_energy = e; s.light_color = c; s.shadow_enabled = true; s.light_volumetric_fog_energy = brume; s.spot_attenuation = 0.8; s.spot_angle_attenuation = 0.9; s.shadow_bias = 0.04; s.light_size = 0.06
	add_child(s); s.look_at_from_position(pos, pos + dir, Vector3.RIGHT if absf(dir.y) > 0.9 else Vector3.UP); return s

func _lumieres() -> void:
	for i in zones.size():
		for p: Vector2 in zones[i].lampes:
			var susp: bool = zones[i].get("mur", salles[0].mur) in [&"usine", &"beton", &"brique"]; var mi := MeshInstance3D.new(); var m := _modele("suspension" if susp else "neon"); mi.mesh = m.mesh; mi.layers = 2; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = Vector3(p.x, H - 0.03, p.y); add_child(mi)
			var y := H - 1.36 if susp else H - 0.1; y = H - 0.75 if susp else y
			if susp: mi.position.y = H + 0.55   # chaîne raccourcie dans le plafond
			var s := _spot(Vector3(p.x, y, p.y), Vector3.DOWN, 74.0, 11.0, 2.6, Color(1.0, 0.86, 0.66) if susp else Color(0.80, 0.93, 1.0), 0.6); s.visible = false
			var b := OmniLight3D.new(); b.omni_range = 7.0; b.light_energy = 0.14; b.light_color = s.light_color; b.position = Vector3(p.x, 1.6, p.y); b.visible = false; b.shadow_enabled = true; b.light_specular = 0.0; add_child(b)
			var f := {pos = s.position, dir = Vector3.DOWN, angle = 80.0, portee = 12.0, force = 1.0, actif = false, noeud = s, rebond = b, zone = i}; Lumiere.fixes.append(f); lampes.append(f); f.diffus = {pos = b.position, dir = Vector3.DOWN, angle = 400.0, portee = 8.0, force = 0.75, actif = false}; Lumiere.fixes.append(f.diffus)
	for p: Vector2 in def.lunes:
		var q := Vector3(p.x, H - 0.05, p.y); _spot(q, Vector3(0.12, -1, 0.07), 17.0, 7.0, 0.55, Color(0.50, 0.64, 1.0), 2.5)
		Lumiere.fixes.append({pos = q, dir = Vector3(0.12, -1, 0.07).normalized(), angle = 17.0, portee = 7.0, force = 0.3, actif = true, noeud = null, zone = -1})
		var v := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(1.3, 1.3); var mt := StandardMaterial3D.new(); mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.albedo_color = Color(0.02, 0.03, 0.055); mt.cull_mode = BaseMaterial3D.CULL_DISABLED; pm.material = mt; v.mesh = pm; v.position = q + Vector3.UP * 0.02; v.layers = 2; v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(v)
	for e: Array in def.secours:
		var pos := Vector3(e[0], 2.45, e[1]); var n := Vector3(0, 0, -1).rotated(Vector3.UP, deg_to_rad(e[2])); poser("industrial_wall_lamp", e[0], e[1], e[2], 2.35, false)
		var o := OmniLight3D.new(); o.position = pos + n * 0.35; o.omni_range = 5.0; o.light_energy = 0.2; o.light_color = Color(1.0, 0.12, 0.05); o.shadow_enabled = true; o.light_volumetric_fog_energy = 1.4; add_child(o)
		Lumiere.fixes.append({pos = o.position, dir = Vector3.DOWN, angle = 400.0, portee = 5.0, force = 0.2, actif = true, noeud = null, zone = -1})

func eteindre() -> void:
	for l in lampes: l.actif = false; l.diffus.actif = false; l.noeud.visible = false; l.rebond.visible = false

func rallumer(zone: int) -> void:
	for l in lampes:
		if l.zone != zone or l.actif: continue
		l.actif = true; l.diffus.actif = true; Sons.jouer("lampe", l.pos, 2.0, 40.0); Sons.signaler(l.pos, 3.0, null)
		var t := create_tween()   # l'arc hésite avant de tenir
		for k: Array in [[true, 0.05], [false, 0.12], [true, 0.04], [false, 0.25], [true, 0.0]]:
			t.tween_callback(func() -> void: l.noeud.visible = k[0]; l.rebond.visible = k[0])
			if k[1] > 0.0: t.tween_interval(k[1])

# --- navigation -------------------------------------------------------------
func _navigation() -> void:
	grille.region = Rect2i(0, 0, int(L / PAS), int(P / PAS)); grille.cell_size = Vector2(PAS, PAS); grille.offset = Vector2(PAS, PAS) / 2.0; grille.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES; grille.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE; grille.update()
	for r in _obst:
		var g := r.grow(0.34)
		for i in range(maxi(0, floori(g.position.x / PAS)), mini(grille.region.size.x, ceili(g.end.x / PAS))):
			for j in range(maxi(0, floori(g.position.y / PAS)), mini(grille.region.size.y, ceili(g.end.y / PAS))):
				if g.has_point(grille.get_point_position(Vector2i(i, j))): grille.set_point_solid(Vector2i(i, j))
	# Les recoins enclavés (entre deux étagères…) sont condamnés : tout point libre est atteignable
	var vus := {}; var file: Array[Vector2i] = [case_libre(Vector3(def.ancre.x, 0, def.ancre.y) if def.has("ancre") else Vector3(L / 2 + 2.0, 0, 1.5))]; vus[file[0]] = true
	while not file.is_empty():
		var q: Vector2i = file.pop_back()
		for v: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var w := q + v
			if grille.is_in_boundsv(w) and not grille.is_point_solid(w) and not vus.has(w): vus[w] = true; file.append(w)
	for i in grille.region.size.x:
		for j in grille.region.size.y:
			if not vus.has(Vector2i(i, j)): grille.set_point_solid(Vector2i(i, j))

func case_libre(p: Vector3) -> Vector2i:
	var c := Vector2i(clampi(floori(p.x / PAS), 0, grille.region.size.x - 1), clampi(floori(p.z / PAS), 0, grille.region.size.y - 1))
	if not grille.is_point_solid(c): return c
	for r in range(1, 9):
		var m := Vector2i(-1, -1); var md := INF
		for i in range(-r, r + 1):
			for j in range(-r, r + 1):
				var q := c + Vector2i(i, j)
				if maxi(absi(i), absi(j)) != r or not grille.is_in_boundsv(q) or grille.is_point_solid(q): continue
				var d := grille.get_point_position(q).distance_squared_to(Vector2(p.x, p.z))
				if d < md: md = d; m = q
		if m.x >= 0: return m
	return c

func chemin(a: Vector3, b: Vector3) -> PackedVector3Array:
	var pts := grille.get_point_path(case_libre(a), case_libre(b)); var out := PackedVector3Array()
	if pts.is_empty(): return out
	var i := 0   # on tire les coins : seuls restent les points où il faut tourner
	while i < pts.size() - 1:
		var j := mini(pts.size() - 1, i + 24)
		while j > i + 1 and not _droit(pts[i], pts[j]): j -= 1
		out.append(Vector3(pts[j].x, 0, pts[j].y)); i = j
	return out

func _droit(a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / 0.2)
	for k in n + 1:
		var p := a.lerp(b, float(k) / n)
		if grille.is_point_solid(Vector2i(floori(p.x / PAS), floori(p.y / PAS))): return false
	return true

func point_au_hasard(zone := -1) -> Vector3:
	if zone < 0: zone = randi() % zones.size()
	var r: Rect2 = zones[zone].r
	var c := case_libre(Vector3(randf_range(r.position.x + 0.8, r.end.x - 0.8), 0, randf_range(r.position.y + 0.8, r.end.y - 0.8))); var p := grille.get_point_position(c); return Vector3(p.x, 0, p.y)

## Des départs bien répartis : chacun le plus loin possible des précédents, et toujours dans le noir.
func apparitions(n: int) -> Array[Vector3]:
	var out: Array[Vector3] = [point_au_hasard()]
	while out.size() < n:
		var m := Vector3.ZERO; var md := -1.0
		for k in 40:
			var p := point_au_hasard(); var d := INF
			for q in out: d = minf(d, p.distance_to(q))
			for l in def.lunes:
				if Vector2(p.x, p.z).distance_to(l) < 3.0: d = 0.0
			if d > md: md = d; m = p
		out.append(m)
	return out
