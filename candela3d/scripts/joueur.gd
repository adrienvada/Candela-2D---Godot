class_name Joueur
extends Node3D
## Les yeux et les mains d'un joueur : entrées, caméra unique pour les deux vues, rétine.
## En écran partagé il y en a deux, chacun dans son SubViewport, sur le même monde.

const NB := 512
var a: Acteur
var cam := Camera3D.new()
var t_vue := 0.0             ## 0 = première personne, 1 = dessus
var dessus := false
var yaw := 0.0; var pitch := 0.0
var cible := Vector3.ZERO    ## point visé en vue du dessus
var mort_t := 0.0; var suivi: Acteur; var _foc := Vector3.ZERO
var retine: ShaderMaterial; var env: Environment; var hud: Hud
var index := 0               ## 0 : clavier et souris ; 1 : manette, ou flèches du clavier
var cadre: Control           ## la part d'écran où cette vue s'affiche ; null = tout l'écran
var couche := 1 << 18        ## calque de rendu que cette caméra est seule à voir
var altitude := 14.5         ## hauteur de la caméra en vue du dessus
var _nuit := OmniLight3D.new(); var _masque := MeshInstance3D.new(); var _mm := ShaderMaterial.new(); var _tex: ImageTexture; var _dist := PackedFloat32Array()
var _poussiere: GPUParticles3D; var _douleur := 0.0; var _reman := 0.0; var _src := Vector2(0.5, 0.5); var _secousse := 0.0; var _manette := false; var _stick := Vector2(0, -1); var _rot := 0.0
var _tenu := false; var _fond := false; var _verrou := false; var _veut := false; var _bas := false; var _l3 := false   ## gâchettes et L3 de la manette

func _ready() -> void:
	cam.near = 0.04; cam.far = 90.0; add_child(cam); cam.current = true; cam.environment = env
	couche = 1 << (18 + index); altitude = 14.5 if cadre == null else 18.0; _nuit.layers = couche; _masque.layers = couche
	_nuit.omni_range = 7.5; _nuit.omni_attenuation = 1.3; _nuit.light_color = Color(0.62, 0.78, 1.0); _nuit.light_specular = 0.0; _nuit.light_volumetric_fog_energy = 0.0; _nuit.shadow_enabled = true; _nuit.shadow_caster_mask = 1; _nuit.light_energy = 0.0; add_child(_nuit)
	_dist.resize(NB); _dist.fill(30.0); _tex = ImageTexture.create_from_image(Image.create_from_data(NB, 1, false, Image.FORMAT_RF, _dist.to_byte_array()))
	_mm.shader = load("res://shaders/regard.gdshader"); _mm.render_priority = 127; _mm.set_shader_parameter("distances", _tex); var q := QuadMesh.new(); q.size = Vector2(2, 2); q.material = _mm
	_masque.mesh = q; _masque.extra_cull_margin = 16000.0; _masque.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _masque.visible = false; cam.add_child(_masque); _masque.position.z = -1.0
	_poussiere = _grains(); _poussiere.layers = couche; add_child(_poussiere)

func _grains() -> GPUParticles3D:   ## poussière en suspension : invisible, sauf dans un faisceau
	var g := GPUParticles3D.new(); g.amount = 500; g.lifetime = 9.0; g.preprocess = 9.0; g.visibility_aabb = AABB(Vector3(-12, -4, -12), Vector3(24, 8, 24))
	var p := ParticleProcessMaterial.new(); p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; p.emission_box_extents = Vector3(9, 1.8, 9); p.gravity = Vector3(0, -0.006, 0); p.initial_velocity_min = 0.0; p.initial_velocity_max = 0.05; p.spread = 180.0; p.turbulence_enabled = true; p.turbulence_noise_strength = 0.12; p.turbulence_noise_scale = 2.0; p.turbulence_influence_min = 0.02; p.turbulence_influence_max = 0.06; p.scale_min = 0.4; p.scale_max = 1.4; g.process_material = p
	var q := QuadMesh.new(); q.size = Vector2.ONE * 0.007; var m := StandardMaterial3D.new(); m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.billboard_keep_scale = true; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_texture = load("res://textures/fumee.png"); m.albedo_color = Color(1, 0.97, 0.9, 0.8); m.roughness = 1.0; m.backlight_enabled = true; m.backlight = Color.WHITE; m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA; m.distance_fade_min_distance = 0.15; m.distance_fade_max_distance = 0.6; q.material = m; g.draw_pass_1 = q; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return g

func incarner(x: Acteur) -> void:
	a = x; yaw = x.lacet; pitch = 0.0; dessus = Jeu.vue_dessus2 if index else Jeu.vue_dessus; x.corps.couche_tete = 8 if index else 4; x.spot.shadow_caster_mask = 0xFFFFF & ~(x.corps.couche | x.corps.couche_tete); t_vue = 1.0 if dessus else 0.0; mort_t = 0.0; suivi = null; _douleur = 0.0; _foc = x.position; _souris(); cible = x.position - Vector3(sin(yaw), 0, cos(yaw)) * 8.0; _stick = Vector2(-sin(yaw), -cos(yaw)); hud.brancher(x); _verrou = false; _veut = false; _bas = false; _fond = false; x.geste.connect(_sentir)
	if index == 0: Jeu.local = x
	x.touche.connect(func(_p: Acteur, d: float) -> void: _douleur = clampf(_douleur + d / 45.0, 0.0, 1.0); _secousse = Jeu.secousse; Jeu.vibrer(index, 0.5, 0.3, 0.25))
	x.a_touche.connect(func(_c: Acteur, _z: StringName, fatal: bool) -> void: if fatal: _battre(2))
	x.mort_de.connect(func(_v: Acteur, par: Acteur, _z: StringName) -> void: suivi = par)

## Ce que la main sent. Le tir claque puis traîne ; un ennemi abattu bat deux fois.
func _sentir(quoi: StringName) -> void:
	match quoi:
		&"tir":
			Jeu.vibrer(index, 0.2, 0.9, 0.07); await get_tree().create_timer(0.07).timeout; Jeu.vibrer(index, 0.0, 0.4, 0.08)
		&"vide": Jeu.vibrer(index, 0.35, 0.0, 0.05)
		&"recharge": Jeu.vibrer(index, 0.0, 0.45, 0.05)

func _battre(n_: int) -> void:
	for i in n_: Jeu.vibrer(index, 0.2, 0.9, 0.1); await get_tree().create_timer(0.17).timeout

## La manette du jeu 2D. R2 : le seuil d'appui est plus haut que celui de relâche, un doigt qui tremble
## ne tire pas deux fois. L2 à deux crans : effleurée, elle éclaire tant qu'on la tient ; à fond, elle
## verrouille la torche, qui reste allumée jusqu'au prochain appui à fond. L3 : accroupi en bascule.
const APPUI := 0.5; const RELACHE := 0.25; const CRAN := 0.9; const EFFLEURE := 0.2

func _manettes(c: Commande) -> void:
	if Jeu.manette(index) < 0: return
	var r := Jeu.course("tir", index); _tenu = r >= (RELACHE if _tenu else APPUI); c.tir = c.tir or _tenu
	var l := Jeu.course("torche", index); var fond := l >= CRAN
	if fond and not _fond: _verrou = not _verrou; Sons.plat("clic", -16.0, 1.4); Jeu.vibrer(index, 0.3, 0.3, 0.04)
	_fond = fond; var veut := _verrou or l > EFFLEURE
	if veut != _veut: _veut = veut; c.torche = a.torche != veut
	var l3: bool = Jeu.course("accroupi", index) > 0.5
	if l3 and not _l3: _bas = not _bas
	_l3 = l3
	if c.sprint: _bas = false
	c.accroupi = c.accroupi or _bas

## Nom d'une action pour ce joueur.
func n(action: String) -> String: return action + "2" if index else action

func _souris() -> void:
	if index: return   # la souris est au joueur 1
	if a == null or get_tree().paused or Jeu.bloque: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif dessus or not a.vivant: Input.mouse_mode = Input.MOUSE_MODE_CONFINED_HIDDEN
	else: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func basculer_vue() -> void:
	dessus = not dessus; _souris()
	if index: Jeu.vue_dessus2 = dessus
	else: Jeu.vue_dessus = dessus
	if dessus:
		if index == 0: var r := cadre.get_global_rect() if cadre else get_viewport().get_visible_rect(); Input.warp_mouse((r.position + r.size * Vector2(0.5, 0.33)) * get_tree().root.get_screen_transform().get_scale())
		_stick = Vector2(-sin(yaw), -cos(yaw))
	else: pitch = 0.0

## Appelé par Principal : un nœud placé dans un SubViewport ne reçoit pas les entrées de la fenêtre.
func entree(e: InputEvent) -> void:
	if a == null or Jeu.bloque: return
	if e is InputEventMouseMotion and index == 0:
		_manette = false
		if not dessus and a.vivant and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			var k := 0.0021 * Jeu.sensibilite; yaw -= e.relative.x * k; pitch = clampf(pitch - e.relative.y * k * (-1.0 if Jeu.inverser_y else 1.0), -1.4, 1.4)
	if (e is InputEventJoypadMotion and absf(e.axis_value) > 0.4 or e is InputEventJoypadButton) and e.device == Jeu.manette(index): _manette = true
	if e is InputEventKey and index and (e.is_action("gauche2") or e.is_action("droite2") or e.is_action("avancer2") or e.is_action("reculer2")): _manette = false
	if a.vivant and e.is_action_pressed(n("vue")): basculer_vue()

func _process(dt: float) -> void:
	if a == null: return
	_commander(dt); _camera(dt); _yeux(dt)

func _commander(dt: float) -> void:
	var c := a.cmd; var m := Input.get_vector(n("gauche"), n("droite"), n("avancer"), n("reculer")); var pad := Jeu.manette(index)
	var j := Vector2(Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X), Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y)) if pad >= 0 else Vector2.ZERO
	if not a.vivant or Jeu.bloque: c.dir = Vector2.ZERO; c.tir = false; c.sprint = false; return
	if index and not _manette:   # clavier sans souris : gauche et droite tournent, le canon se lève tout seul
		_rot = move_toward(_rot, m.x, dt * 9.0); yaw -= _rot * 2.7 * dt; c.dir = Vector2(0, m.y).rotated(-yaw)
		pitch = lerp_angle(pitch, _hausse(20.0), 1.0 - exp(-dt * 10.0)); _stick = Vector2(-sin(yaw), -cos(yaw)); cible = a.pos_vue + Vector3(_stick.x, 0, _stick.y) * 8.0 + Vector3.UP * 1.1
	elif dessus:
		c.dir = m
		if _manette:
			if j.length() > 0.3: _stick = _stick.slerp(j.normalized(), 1.0 - exp(-dt * 14.0)) if _stick.dot(j) > -0.9 * j.length() else j.normalized()
			cible = a.pos_vue + Vector3(_stick.x, 0, _stick.y) * 8.0 + Vector3.UP * 1.1
		else: cible = _viser_souris()
		var v := cible - a.yeux(); var h := Vector2(v.x, v.z).length()
		if h > 0.35: yaw = atan2(-v.x, -v.z)
		pitch = _hausse(h)
	else:
		if j.length() > 0.2: yaw -= j.x * absf(j.x) * 3.6 * Jeu.sens_manette * dt; pitch = clampf(pitch - j.y * absf(j.y) * 2.4 * Jeu.sens_manette * dt * (-1.0 if Jeu.inverser_y else 1.0), -1.4, 1.4)
		c.dir = m.rotated(-yaw)
	c.lacet = yaw; c.tangage = pitch; c.tir = Input.is_action_pressed(n("tir")); c.sprint = Input.is_action_pressed(n("sprint")); c.accroupi = _clavier("accroupi")
	if Input.is_action_just_pressed(n("torche")): c.torche = true
	if Input.is_action_just_pressed(n("recharger")): c.recharger = true
	_manettes(c)

## L'accroupi du clavier se tient, celui de la manette bascule : on ne lit ici que le clavier.
func _clavier(action: String) -> bool: return Input.is_action_pressed(n(action)) and not Jeu.course(action, index) > 0.5

## Position de la souris dans cette vue, qu'elle occupe tout l'écran ou la moitié.
func _pos_souris() -> Vector2: return cadre.get_local_mouse_position() if cadre else get_viewport().get_mouse_position()

## Où dessiner le réticule en vue du dessus.
func pointeur() -> Vector2: return cam.unproject_position(cible) if _manette or index else _pos_souris()

func aide() -> Array[String]:
	var l := Jeu.commandes(index, _manette).split("  ·  "); var k := l.size() if cadre == null else 4; var r: Array[String] = []
	for i in range(0, l.size(), k): r.append("   ".join(l.slice(i, i + k)))
	return r

func _viser_souris() -> Vector3:
	var s := _pos_souris(); var o := cam.project_ray_origin(s); var d := cam.project_ray_normal(s)
	return o + d * ((1.1 - o.y) / d.y) if d.y < -0.05 else cible

## Vue du dessus : la souris donne une direction, pas une hauteur. Le canon s'aligne sur la
## poitrine de l'ennemi VISIBLE qui se trouve sur la ligne de tir ; à défaut, il reste à hauteur d'homme.
func _hausse(h: float) -> float:
	var best := atan2(1.15 - a.hauteur_yeux(), maxf(h, 7.0)); var md := INF
	for e in Jeu.acteurs:
		if e == a or not e.vivant: continue
		var v := e.poitrine() - a.yeux(); var d := Vector2(v.x, v.z).length(); var ec := absf(wrapf(atan2(-v.x, -v.z) - yaw, -PI, PI))
		if d < md and ec * d < 0.6 and Lumiere.visibilite(a, e) > 0.08: md = d; best = atan2(v.y, d)
	return best

func _camera(dt: float) -> void:
	if not a.vivant: mort_t += dt
	var veut := dessus or (not a.vivant and mort_t > 1.4); t_vue = move_toward(t_vue, 1.0 if veut else 0.0, dt / 0.42); var k := smoothstep(0.0, 1.0, t_vue); _secousse = move_toward(_secousse, 0.0, dt * 5.0)
	var qs := a if a.vivant or suivi == null or not is_instance_valid(suivi) else suivi
	var foc := qs.pos_vue
	if a.vivant and dessus: var v := (cible - foc) * Vector3(1, 0, 1); foc += (v * 0.32).limit_length(4.0)
	_foc = _foc.lerp(foc, 1.0 - exp(-dt * (9.0 if a.vivant else 2.5)))
	var fps := Transform3D(a.visee(), a.pos_vue + Vector3(0, a.hauteur_yeux(), 0)); fps.origin -= fps.basis.z * 0.02
	if not a.vivant:   # l'œil tombe avec le corps
		var t := a.corps.os_monde("tete") + Vector3.UP * 0.1; fps = Transform3D(a.visee() * Basis(Vector3.BACK, minf(mort_t * 1.6, 1.1)), Vector3(t.x, maxf(t.y, 0.2), t.z))
	elif _secousse > 0.0: fps.basis = fps.basis * Basis.from_euler(Vector3(sin(_secousse * 23.0), cos(_secousse * 19.0), sin(_secousse * 31.0)) * _secousse * 0.018)
	var haut := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-77.0)), _foc + Vector3(0, altitude, altitude * 0.228))
	cam.global_transform = Transform3D(Basis(fps.basis.get_rotation_quaternion().slerp(haut.basis.get_rotation_quaternion(), k)), fps.origin.lerp(haut.origin, k)); cam.fov = lerpf(Jeu.champ + (0.0 if cadre == null else 8.0), 48.0, k); cam.near = lerpf(0.04, 0.5, k)
	var leve := cam.global_position.y > 2.6
	cam.cull_mask = 1 | Corps.COUCHES | couche | (0 if leve else 2) | (Corps.COUCHES_TETE if k > 0.04 else Corps.COUCHES_TETE & ~a.corps.couche_tete); a.corps.cacher_tete(k <= 0.04 and a.vivant)
	_masque.visible = k > 0.01 and a.vivant
	if _masque.visible: _sonder(); _mm.set_shader_parameter("force", smoothstep(0.3, 1.0, k)); _mm.set_shader_parameter("oeil", a.pos_vue); _mm.set_shader_parameter("lacet", a.lacet)

func _sonder() -> void:
	var e := get_world_3d().direct_space_state; var o := a.pos_vue + Vector3(0, a.hauteur_yeux(), 0); var q := PhysicsRayQueryParameters3D.create(o, o, 1)
	for i in NB:
		var an := (i + 0.5) / NB * TAU; q.to = o + Vector3(-sin(an), 0, -cos(an)) * 32.0; var r := e.intersect_ray(q); _dist[i] = 32.0 if r.is_empty() else o.distance_to(r.position)
	_tex.update(Image.create_from_data(NB, 1, false, Image.FORMAT_RF, _dist.to_byte_array()))

func _yeux(dt: float) -> void:
	var acc := a.accoutumance if a.vivant else 0.5; var eb := a.eblouissement if a.vivant else 0.0
	_nuit.global_position = a.pos_vue + Vector3(0, a.hauteur_yeux() + 0.1, 0) if a.vivant else Vector3(_foc.x, 2.2, _foc.z); _nuit.light_energy = 0.030 * acc * acc + 0.028 * smoothstep(0.0, 1.0, t_vue)
	_poussiere.global_position = a.pos_vue + Vector3(0, 1.6, 0)
	if env: env.ambient_light_energy = 0.0008 + 0.0035 * acc + (0.02 if not a.vivant else 0.0); env.tonemap_exposure = (1.0 + 0.35 * acc) * (1.15 + 0.35 * smoothstep(0.0, 1.0, t_vue)) * Jeu.luminosite
	_douleur = move_toward(_douleur, 0.0, dt * 1.3); _reman = maxf(move_toward(_reman, 0.0, dt * 0.28), eb)
	if eb > 0.05:
		for x in Jeu.acteurs:
			if x != a and x.torche and x.vivant and not cam.is_position_behind(x.torche_pos) and x.torche_dir.dot((a.yeux() - x.torche_pos).normalized()) > 0.8: _src = cam.unproject_position(x.torche_pos) / get_viewport().get_visible_rect().size
	Sons.acouphene(eb); var bas: float = 1.0 - a.pv / a.def.pv if a.vivant else 0.0
	if a.vivant and bas > 0.55: Sons.coeur(true, 0.9 + bas * 0.4)
	if retine:
		var s := get_viewport().get_visible_rect().size; retine.set_shader_parameter("rapport", s.x / s.y); retine.set_shader_parameter("noir", acc); retine.set_shader_parameter("grain", Jeu.grain); retine.set_shader_parameter("ebloui", eb * (1.0 if not dessus else 0.55)); retine.set_shader_parameter("source", _src); retine.set_shader_parameter("remanence", _reman); retine.set_shader_parameter("douleur", _douleur); retine.set_shader_parameter("agonie", smoothstep(0.45, 0.95, bas))
