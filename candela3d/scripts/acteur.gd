class_name Acteur
extends CharacterBody3D
## Un combattant. Il ne sait pas qui le pilote : il lit une Commande.

signal mort_de(victime: Acteur, tueur: Acteur, zone: StringName)
signal touche(par: Acteur, degats: float)
signal a_touche(cible: Acteur, zone: StringName, fatal: bool)
signal geste(quoi: StringName)   ## &"tir", &"vide", &"recharge" (finie) : ce que les mains sentent

## Qui décide pour ce corps. Hors ligne et chez l'hôte : ici. Chez le client : lui-même, corrigé par
## l'hôte (PREDIT), et l'adversaire n'est qu'une image retardée (PANTIN). DISTANT : chez l'hôte, le
## joueur d'en face, simulé avec ses commandes reçues.
enum Role { PLEIN, PREDIT, PANTIN, DISTANT }
var role := Role.PLEIN
var tirs := 0                ## numéro du tir : avec la graine, il fixe la dispersion, la même chez les deux
var graine := randi(); var _alea := RandomNumberGenerator.new()
var vu := -1.0               ## DISTANT : l'instant que le tireur voyait à l'écran

var indicatif := ""; var classe: StringName = &"assaut"; var def: Dictionary; var arme_def: Dictionary
var pv := 100.0; var vivant := true; var cmd := Commande.new(); var bot := false
var lacet := 0.0; var tangage := 0.0; var accroupi_f := 0.0
var pos_vue := Vector3.ZERO; var _p0 := Vector3.ZERO; var _p1 := Vector3.ZERO
var munitions := 0; var reserve := 0; var _cadence := 0.0; var _gachette := false; var recharge_t := -1.0
var torche := false; var torche_pos := Vector3.ZERO; var torche_dir := Vector3.FORWARD
var rebond_pos := Vector3.ZERO; var rebond_force := 0.0
var accoutumance := 0.6      ## 0 = ébloui par sa propre lumière, 1 = l'œil est fait au noir
var eblouissement := 0.0     ## torche adverse dans les yeux
var expo := 0.0              ## ce que l'œil du HUD affiche
var kick := Vector2.ZERO     ## recul de visée (rad)
var chaleur := 0.0           ## dispersion accumulée
var course := false
var corps: Corps; var lentilles: Array[StandardMaterial3D] = []; var main_g := Vector3.ZERO; var main_g_decal := Vector3.ZERO
var spot: SpotLight3D; var _fuite: OmniLight3D; var _rebond: OmniLight3D; var _halos: Array[MeshInstance3D] = []
var _canon: Node3D; var _mtorche: Node3D; var _mdouille: Node3D
var _forme: CapsuleShape3D; var _col: CollisionShape3D; var _hit := {}; var _rids: Array[RID] = []
var _pas_d := 0.0; var _recul_v := 0.0; var _retrait := 0.0; var _balance := Vector2.ZERO; var _l0 := 0.0; var _t := randf() * 10.0; var _descente := 0.0
var _chute: RigidBody3D; var _tick := randi() % 6

func preparer(nom: String, id: StringName, pos: Vector3, angle: float) -> Acteur:
	indicatif = nom; classe = id; def = Donnees.classe(id); arme_def = Donnees.arme(def.arme); pv = def.pv; munitions = arme_def.chargeur; reserve = arme_def.reserve
	position = pos; pos_vue = pos; _p0 = pos; _p1 = pos; lacet = angle; _l0 = angle; cmd.lacet = angle; return self

func _ready() -> void:
	collision_layer = 2; collision_mask = 4 | 2; floor_snap_length = 0.2; wall_min_slide_angle = 0.05
	_forme = CapsuleShape3D.new(); _forme.radius = 0.30; _forme.height = 1.75; _col = CollisionShape3D.new(); _col.shape = _forme; _col.position.y = 0.885; add_child(_col)
	corps = Corps.new(self); add_child(corps); _canon = corps.marque("canon"); _mtorche = corps.marque("torche"); _mdouille = corps.marque("douille"); main_g = _local(corps.marque("main_g"))
	for z: Array in [[&"tete", 0.135, 0.30], [&"torse", 0.21, 0.72], [&"jambes", 0.20, 0.95]]:
		var a := Area3D.new(); a.collision_layer = 8; a.collision_mask = 0; a.monitoring = false; a.set_meta("acteur", self); a.set_meta("zone", z[0]); var c := CollisionShape3D.new(); var f := CapsuleShape3D.new(); f.radius = z[1]; f.height = z[2]; c.shape = f; a.add_child(c); add_child(a); a.top_level = true; _hit[z[0]] = a; _rids.append(a.get_rid())
	var t: Dictionary = def.torche
	spot = SpotLight3D.new(); spot.top_level = true; spot.spot_angle = Lumiere.nappe(t.angle); spot.spot_range = t.portee * 1.15; spot.light_energy = t.energie; spot.light_color = t.teinte; spot.spot_attenuation = 0.5; spot.spot_angle_attenuation = 0.3; spot.shadow_enabled = true; spot.shadow_bias = 0.03; spot.shadow_normal_bias = 1.0; spot.light_size = 0.025; spot.light_projector = load("res://textures/faisceau.png"); spot.light_volumetric_fog_energy = 0.16; spot.shadow_caster_mask = 0xFFFFF & ~corps.couche; spot.visible = false; add_child(spot)
	_rebond = OmniLight3D.new(); _rebond.top_level = true; _rebond.omni_range = 6.5; _rebond.light_specular = 0.0; _rebond.light_volumetric_fog_energy = 0.05; _rebond.shadow_enabled = true; _rebond.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID; _rebond.visible = false; add_child(_rebond)
	_fuite = OmniLight3D.new(); _fuite.top_level = true; _fuite.omni_range = 2.4; _fuite.light_energy = 0.12; _fuite.light_color = t.teinte; _fuite.light_volumetric_fog_energy = 0.0; _fuite.visible = false; add_child(_fuite)   # ce que la tête de lampe laisse fuir sur les mains
	_placer_arme(0.0); corps.animer(0.0); _placer_zones()

func _local(n: Node3D) -> Vector3: return n.position if n else Vector3(0, 0, -0.25)

## L'éclat d'une torche dépend de l'œil qui la regarde : un par joueur devant l'écran.
func _nouvel_halo() -> MeshInstance3D:
	var h := MeshInstance3D.new(); h.top_level = true; var q := QuadMesh.new(); q.size = Vector2.ONE; h.mesh = q; h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; m.billboard_keep_scale = true; m.albedo_texture = _lueur(); q.material = m; h.visible = false; add_child(h); _halos.append(h); return h

static var _tex_lueur: GradientTexture2D
static func _lueur() -> GradientTexture2D:
	if _tex_lueur == null:
		var g := Gradient.new(); g.offsets = PackedFloat32Array([0.0, 0.06, 0.16, 0.38, 1.0]); g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.6), Color(1, 1, 1, 0.12), Color(1, 1, 1, 0.02), Color(1, 1, 1, 0)])
		g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC; _tex_lueur = GradientTexture2D.new(); _tex_lueur.gradient = g; _tex_lueur.use_hdr = true; _tex_lueur.width = 256; _tex_lueur.height = 256; _tex_lueur.fill = GradientTexture2D.FILL_RADIAL; _tex_lueur.fill_from = Vector2(0.5, 0.5); _tex_lueur.fill_to = Vector2(1.0, 0.5)
	return _tex_lueur

# --- repères ----------------------------------------------------------------
func hauteur_yeux() -> float: return lerpf(1.63, 1.08, accroupi_f)
func yeux() -> Vector3: return (_p1 if vivant else global_position) + Vector3(0, hauteur_yeux(), 0)
func poitrine() -> Vector3: return _p1 + Vector3(0, lerpf(1.25, 0.78, accroupi_f), 0)
func visee() -> Basis: return Basis.from_euler(Vector3(tangage + kick.y, lacet + kick.x, 0))
func regard() -> Vector3: return -Basis.from_euler(Vector3(tangage, lacet, 0)).z
func dispersion() -> float:   ## degrés
	var v := Vector2(velocity.x, velocity.z).length()
	return arme_def.dispersion + chaleur + v * 0.55 * (0.5 if def.arme == &"pistolet" else 1.0) - (0.25 * arme_def.dispersion * accroupi_f)

# --- simulation -------------------------------------------------------------
func _physics_process(dt: float) -> void:
	_p0 = _p1
	if not vivant: return
	_tick += 1
	match role:
		Role.PLEIN: simuler(dt, Jeu.en_jeu)
		Role.PREDIT: Reseau.predire(self, dt)
		Role.DISTANT: Reseau.rejouer(self, dt)
		Role.PANTIN: Reseau.animer(self); _marcher(dt); kick = kick.lerp(Vector2.ZERO, 1.0 - exp(-dt * 7.0)); if recharge_t >= 0.0: recharge_t = minf(recharge_t + dt, arme_def.recharge)
	_regarder(dt); _placer_zones()

## Un pas de jeu à partir de `cmd`. Mêmes commandes, même résultat : la prédiction en ligne en dépend.
func simuler(dt: float, actif: bool) -> void:
	lacet = cmd.lacet; tangage = clampf(cmd.tangage, -1.45, 1.45)
	accroupi_f = move_toward(accroupi_f, 1.0 if cmd.accroupi else 0.0, dt * 5.0); _forme.height = lerpf(1.75, 1.2, accroupi_f); _col.position.y = _forme.height / 2.0 + 0.01
	var devant := Vector2(-sin(lacet), -cos(lacet)); var m := cmd.dir.limit_length(1.0)
	course = actif and cmd.sprint and not cmd.accroupi and m.length() > 0.5 and m.normalized().dot(devant) > 0.35 and recharge_t < 0.0 and not cmd.tir
	var vmax: float = def.vitesse * (5.3 if course else lerpf(3.3, 1.5, accroupi_f)); var but := m * vmax if actif else Vector2.ZERO
	var h := Vector2(velocity.x, velocity.z).move_toward(but, dt * (26.0 if but.length() > 0.1 else 34.0)); velocity = Vector3(h.x, velocity.y - 12.0 * dt if not is_on_floor() else -0.5, h.y)
	move_and_slide(); _p1 = global_position
	_marcher(dt)
	if actif: _armer(dt)
	chaleur = move_toward(chaleur, 0.0, dt * 7.0); kick = kick.lerp(Vector2.ZERO, 1.0 - exp(-dt * 7.0))

func _regarder(dt: float) -> void:
	eblouissement = move_toward(eblouissement, Lumiere.aveuglement(self), dt * 6.0) if _tick % 3 == 0 else eblouissement
	if _tick % 6 == 0:
		expo = Lumiere.exposition(self)
		var clarte := maxf(expo if not torche else 1.0, eblouissement)
		accoutumance = move_toward(accoutumance, 1.0 - clampf(clarte * 1.6, 0.0, 1.0), dt * 6.0 * (3.0 if clarte > 0.3 else 0.22 * float(def.yeux)))

func _marcher(dt: float) -> void:
	var v := Vector2(velocity.x, velocity.z).length()
	if v < 0.4: _pas_d = minf(_pas_d, 0.5); return
	_pas_d += v * dt; var pas := 1.05 if course else 0.68
	if _pas_d < pas: return
	_pas_d = 0.0; var f: float = def.pas; var portee := (17.0 if course else 8.0 if accroupi_f < 0.5 else 1.6) * f
	var s := Jeu.carte.salle_de(_p1.x, _p1.z) if Jeu.carte else -1; var acier: bool = s >= 0 and Jeu.carte.salles[s].sol == &"acier"
	Sons.jouer("pas", _p1 + Vector3.UP * 0.1, (5.0 if course else -1.0 if accroupi_f < 0.5 else -15.0) + linear_to_db(f) * 0.7 + (3.0 if acier else 0.0), 8.0 + portee * 1.5, 8, 1.35 if acier else 0.92); Sons.signaler(_p1, portee * (1.35 if acier else 1.0), self)

func _armer(dt: float) -> void:
	if cmd.torche: cmd.torche = false; basculer()
	_cadence -= dt
	if recharge_t >= 0.0:
		recharge_t += dt
		if recharge_t >= arme_def.recharge: var n := mini(arme_def.chargeur - munitions, reserve); munitions += n; reserve -= n; recharge_t = -1.0; geste.emit(&"recharge")
	elif (cmd.recharger or (munitions == 0 and _cadence < -0.25)) and munitions < arme_def.chargeur and reserve > 0:
		recharge_t = 0.0; Sons.jouer("recharge_" + str(def.arme), poitrine(), -4.0, 14.0); Sons.signaler(_p1, 6.0, self)
	cmd.recharger = false
	var front := cmd.tir and not _gachette; _gachette = cmd.tir
	if cmd.tir and recharge_t < 0.0 and _cadence <= 0.0 and (arme_def.auto or front):
		if munitions > 0: _tirer()
		elif front: Sons.jouer("vide", poitrine(), -6.0, 6.0); geste.emit(&"vide")

func basculer() -> void:
	torche = not torche; Sons.jouer("torche_on" if torche else "torche_off", poitrine(), -9.0, 6.0); Sons.signaler(_p1, 2.5, self)

func _tirer() -> void:
	munitions -= 1; _cadence = 1.0 / float(arme_def.cadence); var oeil := yeux(); var e := get_world_3d().direct_space_state; var bouche := _canon.global_position if _canon else oeil; var axe := visee(); var touches := {}
	tirs += 1; _alea.seed = hash([graine, tirs]); var fait_foi := role in [Role.PLEIN, Role.DISTANT]
	if role == Role.DISTANT: Reseau.reculer(self)   # on juge le tir sur ce que le tireur voyait
	for i in int(arme_def.plombs):
		var ang := deg_to_rad(dispersion()) * sqrt(_alea.randf()); var r := _alea.randf() * TAU; var d := (axe * Vector3(cos(r) * tan(ang), sin(r) * tan(ang), -1.0)).normalized()
		var q := PhysicsRayQueryParameters3D.create(oeil, oeil + d * 80.0, 1 | 8); q.collide_with_areas = true; q.exclude = _rids; var h := e.intersect_ray(q)
		if h.is_empty(): continue
		if h.collider.has_meta("acteur"):
			if not fait_foi: continue   # l'hôte dira si ça touche
			var c: Acteur = h.collider.get_meta("acteur"); var z: StringName = h.collider.get_meta("zone"); var dist := oeil.distance_to(h.position)
			var chute := clampf(1.25 - dist / float(arme_def.portee), 0.25, 1.0); var k: Array = touches.get(c, [0.0, z, h.position, d]); k[0] += arme_def.degats * chute * Donnees.ZONES[z]
			if z == &"tete": k[1] = z
			touches[c] = k
		else: Effets.impact(h.position, h.normal)
		if i % 3 == 0 and arme_def.flash > 0.3: Effets.tracante(bouche, h.position)
	if role == Role.DISTANT: Reseau.revenir()
	for c: Acteur in touches:
		var k: Array = touches[c]; Effets.sang(k[2], k[3]); c.subir(k[0], self, k[1], k[3]); a_touche.emit(c, k[1], not c.vivant); Reseau.dire_touche(self, c, k)
	Effets.eclair(bouche, -axe.z, arme_def.flash); Lumiere.eclair(bouche, arme_def.flash); Sons.jouer("tir_" + str(def.arme), bouche, -2.0 if arme_def.bruit < 15.0 else 8.0, arme_def.bruit * 2.2, 4); Sons.signaler(_p1, arme_def.bruit, self)
	if _mdouille and def.arme != &"verrou": Effets.douille(_mdouille.global_position, axe, def.arme == &"pompe")
	if def.arme in [&"verrou", &"pompe"]:
		get_tree().create_timer(0.38).timeout.connect(func() -> void:
			if vivant: Sons.jouer("culasse", poitrine(), -3.0, 10.0); _recul_v = 0.8; if def.arme == &"verrou" and _mdouille: Effets.douille(_mdouille.global_position, visee(), true))
	_recul_v = 1.0; chaleur = minf(chaleur + float(arme_def.recul) * 0.55, 5.0); var rk := deg_to_rad(float(arme_def.recul)); kick += Vector2(_alea.randf_range(-0.5, 0.5) * rk, rk); geste.emit(&"tir")

func subir(degats: float, par: Acteur, zone: StringName, dir: Vector3) -> void:
	if not vivant: return
	pv -= degats; touche.emit(par, degats); Sons.jouer("souffle", yeux(), -2.0, 12.0, 3)
	if pv <= 0.0: _mourir(par, zone, dir)

func _mourir(par: Acteur, zone: StringName, dir: Vector3) -> void:
	vivant = false; pv = 0.0; collision_layer = 0; collision_mask = 0
	for z: StringName in _hit: _hit[z].collision_layer = 0
	corps.tomber((dir * Vector3(1, 0.2, 1)).normalized() * (3.2 if arme_def.plombs == 1 else 2.6), str(zone))
	get_tree().create_timer(1.3).timeout.connect(func() -> void:
		if is_inside_tree(): var p := corps.os_monde("dos2"); Effets.mare(Vector3(p.x, 0.01, p.z)))
	# L'arme tombe ; si la torche était allumée, elle continue d'éclairer par terre.
	_chute = RigidBody3D.new(); _chute.collision_layer = 0; _chute.collision_mask = 1; _chute.mass = 3.0; _chute.top_level = true; var c := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = Vector3(0.06, 0.16, 0.55); c.shape = b; c.position.z = -0.12; _chute.add_child(c); add_child(_chute)
	_chute.global_transform = corps.arme.global_transform.orthonormalized(); _chute.linear_velocity = velocity * 0.6 + dir * 0.8; _chute.angular_velocity = Vector3(randf_range(-3, 3), randf_range(-4, 4), randf_range(-3, 3))
	mort_de.emit(self, par, zone)

func _placer_zones() -> void:
	var b := Basis(Vector3.UP, lacet); var t := b * Vector3(0, 0, -0.06 - 0.12 * accroupi_f)
	_hit[&"tete"].global_position = _p1 + t + Vector3(0, hauteur_yeux() + 0.03, 0)
	_hit[&"torse"].global_position = _p1 + t * 0.6 + Vector3(0, lerpf(1.18, 0.74, accroupi_f), 0)
	_hit[&"jambes"].global_position = _p1 + Vector3(0, lerpf(0.5, 0.38, accroupi_f), 0)
	(_hit[&"jambes"].get_child(0).shape as CapsuleShape3D).height = lerpf(0.95, 0.72, accroupi_f)

## En ligne : décalage demandé par l'hôte. Le corps se corrige d'un coup, l'œil en douceur.
var _ecart := Vector3.ZERO
func corriger(e: Vector3) -> void:
	global_position += e; _p0 += e; _p1 += e; _ecart = _ecart - e if e.length() < 1.5 else Vector3.ZERO

func poser(pos: Vector3, v: Vector3) -> void: global_position = pos; velocity = v; _p1 = pos

## Déplace seulement ce que les balles touchent, et tout de suite : la physique n'attend pas l'image suivante.
func cible_en(pos: Vector3, acc: float, angle: float) -> void:
	var sauve := [_p1, accroupi_f, lacet]; _p1 = pos; accroupi_f = acc; lacet = angle; _placer_zones(); _p1 = sauve[0]; accroupi_f = sauve[1]; lacet = sauve[2]
	for z: StringName in _hit: (_hit[z] as Area3D).force_update_transform()

# --- rendu ------------------------------------------------------------------
func _process(dt: float) -> void:
	pos_vue = _p0.lerp(_p1, Engine.get_physics_interpolation_fraction()) if vivant else _p1
	_ecart = _ecart.lerp(Vector3.ZERO, 1.0 - exp(-dt * 12.0)); pos_vue += _ecart
	_t += dt; _placer_arme(dt); corps.animer(dt)
	if _chute: corps.arme.global_transform = _chute.global_transform
	_placer_torche(dt)

func _placer_arme(dt: float) -> void:
	if not vivant: return
	_recul_v = move_toward(_recul_v, 0.0, dt * 9.0); corps.recul = _recul_v
	var axe := visee(); var oeil := pos_vue + Vector3(0, hauteur_yeux(), 0); var pi_: bool = def.arme == &"pistolet"
	# L'arme se retire devant un mur, se baisse à la course, traîne derrière un regard rapide
	var bout := 0.95 if not pi_ else 0.80; var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(oeil, oeil - axe.z * bout, 1)) if is_inside_tree() else {}
	_retrait = lerpf(_retrait, 0.0 if r.is_empty() else 1.0 - oeil.distance_to(r.position) / bout, 1.0 - exp(-dt * 14.0)); _descente = lerpf(_descente, 1.0 if course else 0.0, 1.0 - exp(-dt * 9.0))
	var dl := wrapf(lacet - _l0, -PI, PI); _l0 = lacet; _balance = _balance.lerp(Vector2(clampf(dl / maxf(dt, 0.001) * 0.012, -0.09, 0.09), 0), 1.0 - exp(-dt * 10.0))
	var v := Vector2(velocity.x, velocity.z).length(); var ph := corps._phase * TAU; var o := Vector3(0.105, -0.155, -0.50) if pi_ else Vector3(0.10, -0.165, -0.30)
	o += Vector3(sin(ph) * 0.006 * v / 3.0, -absf(cos(ph)) * 0.007 * v / 3.0 + sin(_t * 1.7) * 0.0018, 0) + Vector3(0, 0.008, 0.055) * _recul_v * (0.5 + arme_def.recul * 0.18) + Vector3(-0.02, -0.02, 0.20) * _retrait + Vector3(-0.05, -0.11, 0.06) * _descente
	var rot := Basis.from_euler(Vector3(_recul_v * 0.03 * (1.0 + arme_def.recul * 0.4) + _retrait * 0.75 - _descente * 0.42, _balance.x + 0.012 + _descente * 0.75, 0.02 + _balance.x * 0.6))
	main_g_decal = Vector3.ZERO
	if recharge_t >= 0.0:
		var p: float = recharge_t / arme_def.recharge; var s := smoothstep(0.0, 0.18, p) * smoothstep(1.0, 0.85, p); rot = rot * Basis.from_euler(Vector3(0.42 * s, 0.25 * s, -0.45 * s)); o += Vector3(-0.03, 0.02, 0.05) * s; var g := smoothstep(0.15, 0.35, p) * smoothstep(0.75, 0.55, p); main_g_decal = Vector3(-0.08, -0.26, 0.20) * g
		if corps.chargeur: corps.chargeur.position = Vector3(0, -0.25 * g, 0.03 * g)
	elif def.arme == &"pompe": main_g_decal = Vector3(0, 0, _recul_v * 0.07)
	corps.arme_t = Transform3D(axe * rot, oeil + axe * o)

func _placer_torche(_dt: float) -> void:
	spot.visible = torche; _fuite.visible = torche; _rebond.visible = false; rebond_force = 0.0
	for l in lentilles: l.emission_energy_multiplier = 14.0 if torche else 0.0
	torche_pos = _mtorche.global_position if _mtorche else yeux()
	if vivant:   # le faisceau vise ce que l'œil vise
		var axe := visee(); var w := corps.arme_t.basis; var cible := yeux() - axe.z * 14.0; torche_dir = ((cible - torche_pos).normalized()).slerp(-w.z.normalized(), clampf(_descente * 0.8 + (0.6 if recharge_t >= 0.0 else 0.0) + _retrait * 0.4, 0, 1)).normalized()
	else: torche_dir = -corps.arme.global_basis.z.normalized()
	for h in _halos: h.visible = false
	if not torche: return
	spot.look_at_from_position(torche_pos, torche_pos + torche_dir, Vector3.UP if absf(torche_dir.y) < 0.98 else Vector3.RIGHT)
	_fuite.global_position = torche_pos + torche_dir * 0.10 + Vector3(-0.06, 0.12, 0)
	# Lumière renvoyée par ce que le faisceau touche : c'est elle qui trahit une pièce entière
	var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(torche_pos, torche_pos + torche_dir * float(def.torche.portee), 1))
	if r:
		var d: float = torche_pos.distance_to(r.position); rebond_force = clampf(1.15 - d / float(def.torche.portee), 0.1, 1.0); rebond_pos = r.position + r.normal * 0.35
		_rebond.global_position = rebond_pos; _rebond.light_energy = Lumiere.REBOND * rebond_force; _rebond.light_color = def.torche.teinte; _rebond.visible = true
	var yeux_: Array = Jeu.vues.filter(func(j: Joueur) -> bool: return j.a != null).map(func(j: Joueur) -> Array: return [j.cam, j.couche, j.a])
	if yeux_.is_empty(): yeux_ = [[get_viewport().get_camera_3d(), 1, null]]
	for i in yeux_.size():
		var cam: Camera3D = yeux_[i][0]
		if cam == null or (yeux_[i][2] == self and vivant): continue
		var h := _halos[i] if i < _halos.size() else _nouvel_halo(); var v := cam.global_position - torche_pos; var f := maxf(0.0, torche_dir.dot(v.normalized())); h.layers = yeux_[i][1]; h.visible = true; h.global_position = torche_pos + torche_dir * 0.12; h.scale = Vector3.ONE * (0.16 + 0.9 * pow(f, 6.0) + v.length() * 0.012); (h.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color = Color(def.torche.teinte, 1.0) * (0.35 + 1.7 * pow(f, 5.0))
