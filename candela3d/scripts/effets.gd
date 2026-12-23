extends Node3D
## Impacts, sang, fumée, douilles, éclairs. Tout est en réserve fixe : rien n'est créé en plein combat.

const NB_DECALS := 90
var _decals: Array[Decal] = []
var _id := 0
var _eclats: Array[GPUParticles3D] = []
var _ie := 0
var _sangs: Array[GPUParticles3D] = []
var _is := 0
var _flashs: Array[Dictionary] = []
var _if := 0
var _douilles: Array[RigidBody3D] = []
var _idd := 0
var _traces: Array[MeshInstance3D] = []
var _it := 0
var _trou: Texture2D; var _trou_n: Texture2D; var _sang_t: Array[Texture2D] = []

func _ready() -> void:
	_trou = load("res://textures/trou.png"); _trou_n = load("res://textures/trou_n.png")
	for k in [1, 2, 3, 5]: _sang_t.append(load("res://textures/sang_%d.png" % k))
	for i in NB_DECALS:
		var d := Decal.new(); d.visible = false; d.cull_mask = 1 | 2; add_child(d); _decals.append(d)
	for i in 10: _eclats.append(_poussiere(Color(0.62, 0.6, 0.56, 0.5), 14, 1.1, 2.2, 0.30, 1.2)); _sangs.append(_poussiere(Color(0.22, 0.008, 0.008, 0.85), 16, 0.55, 2.6, 0.10, 6.0))
	for i in 8:
		var o := OmniLight3D.new(); o.light_color = Color(1.0, 0.72, 0.38); o.shadow_enabled = true; o.omni_range = 10.0; o.visible = false; o.light_volumetric_fog_energy = 2.0; add_child(o)
		var m := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2.ONE * 0.5; m.mesh = q; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.visible = false
		var s := StandardMaterial3D.new(); s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; s.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; s.billboard_keep_scale = true; s.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.albedo_texture = load("res://textures/eclair.png"); s.albedo_color = Color(6, 5, 4); q.material = s; add_child(m)
		_flashs.append({l = o, m = m, t = 0.0, e = 0.0})
	var cm := CylinderMesh.new(); cm.top_radius = 0.0045; cm.bottom_radius = 0.005; cm.height = 0.02; cm.radial_segments = 8; cm.rings = 1
	var lm := StandardMaterial3D.new(); lm.albedo_color = Color(0.78, 0.56, 0.22); lm.metallic = 1.0; lm.roughness = 0.28; cm.material = lm
	var cs := CylinderShape3D.new(); cs.radius = 0.006; cs.height = 0.022
	for i in 40:
		var b := RigidBody3D.new(); b.collision_layer = 0; b.collision_mask = 1; b.mass = 0.02; b.freeze = true; b.visible = false; b.continuous_cd = true
		var c := CollisionShape3D.new(); c.shape = cs; b.add_child(c); var mi := MeshInstance3D.new(); mi.mesh = cm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; b.add_child(mi); add_child(b); _douilles.append(b)
	var tm := StandardMaterial3D.new(); tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; tm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; tm.albedo_color = Color(1.6, 1.0, 0.45, 0.5); tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in 24:
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.008, 0.008, 1.0); bm.material = tm; mi.mesh = bm; mi.visible = false; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi); _traces.append(mi)

func _poussiere(c: Color, nb: int, vie: float, v: float, taille: float, grav: float) -> GPUParticles3D:
	var g := GPUParticles3D.new(); g.amount = nb; g.lifetime = vie; g.one_shot = true; g.explosiveness = 0.95; g.emitting = false
	var p := ParticleProcessMaterial.new(); p.direction = Vector3(0, 0, -1); p.spread = 38.0; p.initial_velocity_min = v * 0.2; p.initial_velocity_max = v; p.damping_min = 1.5; p.damping_max = 3.0; p.gravity = Vector3(0, -grav * 0.6, 0); p.angle_min = -180; p.angle_max = 180
	p.scale_min = 0.35; p.scale_max = 1.0; var cv := Curve.new(); cv.add_point(Vector2(0, 0.35)); cv.add_point(Vector2(1, 1)); var ct := CurveTexture.new(); ct.curve = cv; p.scale_curve = ct
	var gr := Gradient.new(); gr.set_color(0, c); gr.set_color(1, Color(c, 0.0)); var gt := GradientTexture1D.new(); gt.gradient = gr; p.color_ramp = gt; g.process_material = p
	var q := QuadMesh.new(); q.size = Vector2.ONE * taille; var m := StandardMaterial3D.new(); m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.billboard_keep_scale = true; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.vertex_color_use_as_albedo = true; m.albedo_texture = load("res://textures/fumee.png"); m.roughness = 1.0; m.backlight_enabled = true; m.backlight = Color(0.5, 0.5, 0.5); q.material = m
	g.draw_pass_1 = q; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(g); return g

func nettoyer() -> void:
	for d in _decals: d.visible = false
	for b in _douilles: b.visible = false; b.freeze = true

static func _base(n: Vector3) -> Basis:   ## Y le long de la normale (axe de projection d'un Decal)
	var u := Vector3.RIGHT if absf(n.y) > 0.9 else Vector3.UP; var x := u.cross(n).normalized(); return Basis(x, n, x.cross(n)).rotated(n, randf() * TAU)

func _decal(pos: Vector3, n: Vector3, t: Texture2D, nrm: Texture2D, taille: float, c: Color) -> void:
	var d := _decals[_id]; _id = (_id + 1) % NB_DECALS
	d.texture_albedo = t; d.texture_normal = nrm; d.modulate = c; d.size = Vector3(taille, 0.16, taille); d.global_transform = Transform3D(_base(n), pos); d.visible = true

func impact(pos: Vector3, n: Vector3) -> void:
	_decal(pos, n, _trou, _trou_n, randf_range(0.07, 0.11), Color.WHITE)
	var g := _eclats[_ie]; _ie = (_ie + 1) % _eclats.size(); g.global_transform = Transform3D(Basis.looking_at(n, Vector3.RIGHT if absf(n.y) > 0.9 else Vector3.UP), pos + n * 0.03); g.restart(); g.emitting = true
	Sons.jouer("mur", pos, -3.0, 24.0)
	if randf() < 0.3: Sons.jouer("ricochet", pos, -10.0, 26.0, 3)

func sang(pos: Vector3, dir: Vector3) -> void:
	var g := _sangs[_is]; _is = (_is + 1) % _sangs.size(); g.global_transform = Transform3D(Basis.looking_at(dir, Vector3.RIGHT if absf(dir.y) > 0.9 else Vector3.UP), pos); g.restart(); g.emitting = true
	var e := get_world_3d().direct_space_state
	for v: Vector3 in [dir * 2.6 + Vector3.DOWN * 0.5, Vector3.DOWN * 2.2 + dir * 0.5]:
		var r := e.intersect_ray(PhysicsRayQueryParameters3D.create(pos, pos + v, 1))
		if r: _decal(r.position, r.normal, _sang_t.pick_random(), null, randf_range(0.35, 0.8), Color(0.16, 0.006, 0.006, 0.95))
	Sons.jouer("chair", pos, -4.0, 14.0)

func mare(pos: Vector3) -> void: _decal(pos, Vector3.UP, _sang_t[0], null, 1.5, Color(0.12, 0.004, 0.004, 0.97))

func eclair(pos: Vector3, dir: Vector3, force: float) -> void:
	var f := _flashs[_if]; _if = (_if + 1) % _flashs.size(); f.l.global_position = pos + dir * 0.12; f.l.visible = true; f.m.visible = force > 0.3; f.m.global_position = pos + dir * 0.08; f.m.scale = Vector3.ONE * (0.35 + 0.45 * force) * randf_range(0.8, 1.2); f.t = 0.0; f.e = 24.0 * force; f.l.omni_range = 4.0 + 7.0 * force; f.l.light_energy = f.e

func tracante(a: Vector3, b: Vector3) -> void:
	var d := a.distance_to(b)
	if d < 2.0: return
	var m := _traces[_it]; _it = (_it + 1) % _traces.size(); m.global_transform = Transform3D(Basis.looking_at((b - a) / d, Vector3.UP if absf((b - a).y / d) < 0.95 else Vector3.RIGHT), a.lerp(b, 0.5)); m.scale = Vector3(1, 1, d * 0.9); m.visible = true
	get_tree().create_timer(0.045).timeout.connect(func() -> void: m.visible = false)

func douille(pos: Vector3, base: Basis, grosse: bool) -> void:
	var b := _douilles[_idd]; _idd = (_idd + 1) % _douilles.size(); b.freeze = false; b.visible = true; b.global_transform = Transform3D(base * Basis(Vector3.RIGHT, PI / 2), pos); b.get_child(1).scale = Vector3.ONE * (2.4 if grosse else 1.0)
	b.linear_velocity = base * Vector3(randf_range(1.6, 2.6), randf_range(1.2, 2.2), randf_range(-0.2, 0.7)); b.angular_velocity = Vector3(randf(), randf(), randf()) * 30.0
	get_tree().create_timer(0.55).timeout.connect(func() -> void: Sons.jouer("douille", b.global_position, -14.0, 9.0, 4))

func _process(d: float) -> void:
	for f in _flashs:
		if f.l.visible:
			f.t += d; var k: float = 1.0 - f.t / 0.07
			if k <= 0.0: f.l.visible = false; f.m.visible = false
			else: f.l.light_energy = f.e * k * k; f.m.visible = f.m.visible and f.t < 0.035
