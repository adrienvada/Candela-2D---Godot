class_name Bot
extends Node
## Un adversaire qui joue avec les mêmes règles : il ne voit que ce qui est éclairé
## (Lumiere.visibilite), n'entend que ce qui porte (Sons.bruit), et choisit quand allumer.

enum Etat { RODER, AFFUT, ENQUETER, COMBAT, CHERCHER }
var a: Acteur; var d: Dictionary
var etat := Etat.RODER; var _t := 0.0
var certitude := {}          ## Acteur -> 0..1
var cible: Acteur; var vue_le := -99.0; var derniere := Vector3.ZERO; var _vis := 0.0
var _route := PackedVector3Array(); var _but := Vector3.ZERO; var _i := 0
var _temps := 0.0; var _sens := randf() * 0.2; var _reaction := 0.0; var _erreur := Vector2.ZERO; var _err_t := 0.0
var _torche_t := randf_range(2.0, 6.0); var _veut_torche := false; var _regard := 0.0; var _tangage := 0.0; var _balaye := randf() * TAU; var _rafale := 0.0; var _pause := 0.0; var _pas := 1.0; var _pas_t := 0.0; var _coince := 0.0; var _nerf := randf_range(0.7, 1.3)

func _init(x: Acteur, diff: Dictionary) -> void: a = x; d = diff

func _ready() -> void:
	a.bot = true; _regard = a.lacet; Sons.bruit.connect(_entendre); a.touche.connect(_touche); _aller(Jeu.carte.point_au_hasard())

func _touche(par: Acteur, _x: float) -> void:   # une balle donne une direction, pas une position exacte
	if par and par != a: _soupcon(par.global_position + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), true); _tenir_torche(false)

func _entendre(pos: Vector3, portee: float, auteur: Acteur) -> void:
	if auteur == a or not a.vivant or not Jeu.en_jeu: return
	var dist := a.global_position.distance_to(pos)
	if dist > portee: return
	if dist > portee * 0.55 and not Lumiere.libre(a.yeux(), pos + Vector3.UP): return
	if etat == Etat.COMBAT and _temps - vue_le < 1.0: return
	var flou := clampf(dist * 0.18, 0.2, 5.0); _soupcon(pos + Vector3(randf_range(-flou, flou), 0, randf_range(-flou, flou)), portee > 20.0 and dist < 14.0)

func _soupcon(p: Vector3, vif: bool) -> void:
	derniere = p
	if etat != Etat.COMBAT: etat = Etat.ENQUETER; _t = randf_range(5.0, 9.0) * _nerf; _regarder(p, 0.0); _aller(p)
	if vif: _reaction = minf(_reaction, d.reaction * 0.5)

func _aller(p: Vector3) -> void: _but = p; _route = Jeu.carte.chemin(a.global_position, p); _i = 0

func _regarder(p: Vector3, dy: float) -> void:
	var v := p - a.yeux(); _regard = atan2(-v.x, -v.z); _tangage = atan2(dy, Vector2(v.x, v.z).length())

func _tenir_torche(oui: bool) -> void: _veut_torche = oui

func _physics_process(dt: float) -> void:
	if not a.vivant: queue_free(); return
	if not Jeu.en_jeu: a.cmd.dir = Vector2.ZERO; a.cmd.tir = false; return
	_temps += dt; _t -= dt; _sens -= dt
	if _sens <= 0.0: _percevoir(0.1 - _sens); _sens = 0.1
	var c := a.cmd; c.sprint = false; c.accroupi = false; c.tir = false; var allure := 1.0; var vit := 5.0
	match etat:
		Etat.RODER:
			allure = 0.75; _torche_t -= dt; c.accroupi = _nerf < 0.8 and fmod(_temps, 14.0) < 5.0
			if _torche_t <= 0.0:   # un coup d'œil de lumière, puis le noir
				_tenir_torche(not _veut_torche); _torche_t = randf_range(0.5, 1.7) if _veut_torche else randf_range(3.0, 8.0) * lerpf(0.8, 1.4, d.sang_froid)
			_balaye += dt * 1.3; vit = 3.2
			if _fini():
				if randf() < 0.4 * d.sang_froid: etat = Etat.AFFUT; _t = randf_range(3.0, 8.0); _tenir_torche(false)
				else: _aller(_destination())
		Etat.AFFUT:
			allure = 0.0; c.accroupi = true; _tenir_torche(false); _balaye += dt * 0.7; vit = 2.0
			if _t <= 0.0: etat = Etat.RODER; _aller(_destination())
		Etat.ENQUETER:
			var pres := a.global_position.distance_to(derniere); c.accroupi = pres < 7.0 and d.sang_froid > 0.6; allure = 0.9; _balaye += dt * 2.0; vit = 5.0
			_tenir_torche(pres < float(a.def.torche.portee) * 0.45 and Lumiere.libre(a.yeux(), derniere + Vector3.UP) and fmod(_temps * _nerf, 1.6) < 0.8)
			if _fini(): etat = Etat.CHERCHER; _t = randf_range(2.5, 5.0)
			elif _t <= 0.0: etat = Etat.RODER
		Etat.CHERCHER:
			allure = 0.6; _balaye += dt * 2.6; vit = 4.5; _tenir_torche(fmod(_temps * _nerf, 2.4) < 1.3)
			if _fini(): _aller(derniere + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5)))
			if _t <= 0.0: etat = Etat.RODER; _tenir_torche(false); _aller(_destination())
		Etat.COMBAT: vit = 9.0; allure = _combattre(dt, c)
	_marcher(dt, c, allure, vit)
	if a.torche != _veut_torche and not c.torche: c.torche = true
	if a.munitions < a.arme_def.chargeur * 0.35 and etat in [Etat.RODER, Etat.AFFUT]: c.recharger = true

func _percevoir(dt: float) -> void:
	var best: Acteur = null; var bv := 0.0
	for x in Jeu.acteurs:
		if x == a or not x.vivant: continue
		var v := Lumiere.visibilite(a, x); var q: float = certitude.get(x, 0.0)
		q = clampf(q + (v * 4.2 * d.vue - 0.12) * dt if v > 0.07 else q - 0.5 * dt, 0.0, 1.0); certitude[x] = q
		if v > 0.07 and q >= 0.5 and v * q > bv: bv = v * q; best = x
	_vis = 0.0
	if best:
		if best != cible or etat != Etat.COMBAT: _reaction = d.reaction * randf_range(0.7, 1.3) / clampf(bv + 0.35, 0.6, 1.4); _erreur = Vector2(randf_range(-1, 1), randf_range(-0.5, 0.5)) * d.erreur
		cible = best; etat = Etat.COMBAT; vue_le = _temps; derniere = best.global_position; _vis = bv
	elif etat != Etat.COMBAT:
		for x in Jeu.acteurs:   # une tache de lumière sur un mur trahit celui qui la tient
			if x == a or not x.vivant or not x.torche or x.rebond_force <= 0.0: continue
			var v := x.rebond_pos - a.yeux()
			if v.length() < 24.0 and rad_to_deg(v.angle_to(a.regard())) < 70.0 and randf() < 0.25 * d.vue and Lumiere.libre(a.yeux(), x.rebond_pos): _soupcon(x.rebond_pos - x.torche_dir * minf(x.torche_pos.distance_to(x.rebond_pos) * 0.6, 7.0), false); break

func _combattre(dt: float, c: Commande) -> float:
	if cible == null or not is_instance_valid(cible) or not cible.vivant: etat = Etat.CHERCHER; _t = 2.0; cible = null; return 0.3
	var depuis := _temps - vue_le; var visible_ := depuis < 0.25; _reaction -= dt; _err_t -= dt
	var p := cible.poitrine() if visible_ else derniere + Vector3.UP * 1.1; var dist := a.global_position.distance_to(p)
	if _err_t <= 0.0:   # la visée se resserre tant que la cible reste en vue, et se dégrade ébloui
		_err_t = randf_range(0.18, 0.35); var v := Vector2(cible.velocity.x, cible.velocity.z).length(); _erreur = _erreur * 0.55 + Vector2(randfn(0, 1), randfn(0, 0.6)) * d.erreur * 0.42 * (1.0 + v * 0.18 + a.eblouissement * 2.5)
	_regarder(p, p.y - a.yeux().y); _regard += deg_to_rad(_erreur.x); _tangage += deg_to_rad(_erreur.y)
	var angle := rad_to_deg(absf(wrapf(_regard - a.lacet, -PI, PI))); _rafale -= dt; _pause -= dt
	if _reaction <= 0.0 and angle < 5.0 and depuis < 0.45 and _pause <= 0.0 and dist < float(a.arme_def.portee) * 1.1 and Lumiere.libre(a.yeux(), p):
		if a.arme_def.auto:
			if _rafale <= -0.05: _rafale = randf_range(0.25, 0.6)
			c.tir = true
			if _rafale < dt: _pause = randf_range(0.2, 0.55); _rafale = -1.0
		else: c.tir = not a._gachette; _pause = 0.0 if a.arme_def.cadence < 3 else (randf_range(0.02, 0.16) if c.tir else 0.0)
	# Allumer seulement si la cible n'est plus lisible autrement ; éteindre sinon, et bouger
	var autre := Lumiere.en(p, a); var utile := dist < float(a.def.torche.portee) * 0.85
	if visible_ or depuis < 1.2: _tenir_torche(utile and autre < 0.22 and dist > 2.0 and (a.expo < 0.5 or a.torche or d.sang_froid < 0.6))
	else: _tenir_torche(fmod(_temps * _nerf, 1.5) < 0.6)
	_pas_t -= dt
	if _pas_t <= 0.0: _pas_t = randf_range(0.5, 1.4); _pas = [-1.0, 1.0, 1.0, -1.0, 0.0].pick_random()
	if depuis > 1.4: etat = Etat.ENQUETER; _t = 6.0; _aller(derniere); return 0.8
	var ideal := clampf(float(a.arme_def.portee) * 0.28, 3.5, 18.0); var av := clampf((dist - ideal) / 4.0, -0.7, 1.0); var f := Vector2(-sin(a.lacet), -cos(a.lacet)); var dir := (f * av + f.orthogonal() * _pas * 0.8).limit_length(1.0)
	var q := a.global_position + Vector3(dir.x, 0, dir.y) * 0.9; _route.clear()
	if Jeu.carte.grille.is_point_solid(Vector2i(clampi(floori(q.x / Carte.PAS), 0, Jeu.carte.grille.region.size.x - 1), clampi(floori(q.z / Carte.PAS), 0, Jeu.carte.grille.region.size.y - 1))): _pas = -_pas; dir = Vector2.ZERO; if av > 0.3: _aller(derniere)
	c.dir = dir; c.accroupi = dist > 9.0 and _nerf > 1.0 and absf(av) < 0.4; return -1.0

## Tant qu'il fait noir, n'importe où ; ensuite vers ce qui reste d'ombre ; à la fin, vers les autres.
func _destination() -> Vector3:
	var noires: Array[int] = []
	for i in Jeu.carte.zones.size():
		if not Jeu.carte.lampes.any(func(l: Dictionary) -> bool: return l.zone == i and l.actif): noires.append(i)
	if noires.size() == Jeu.carte.zones.size(): return Jeu.carte.point_au_hasard()
	if not noires.is_empty(): return Jeu.carte.point_au_hasard(noires.pick_random())
	var autres := Jeu.vivants().filter(func(x: Acteur) -> bool: return x != a)
	return autres.pick_random().global_position + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6)) if not autres.is_empty() else a.global_position

func _fini() -> bool: return _i >= _route.size()

func _marcher(dt: float, c: Commande, allure: float, vit: float) -> void:
	if allure >= 0.0:
		c.dir = Vector2.ZERO
		if not _fini() and allure > 0.0:
			var v := _route[_i] - a.global_position; var h := Vector2(v.x, v.z)
			if h.length() < 0.35: _i += 1
			else:
				c.dir = h.normalized() * allure
				if etat != Etat.COMBAT: _regard = atan2(-h.x, -h.y) + sin(_balaye) * (0.75 if etat != Etat.CHERCHER else 1.1); _tangage = -0.06
			_coince = _coince + dt if Vector2(a.velocity.x, a.velocity.z).length() < 0.35 else 0.0
			if _coince > 1.0: _coince = 0.0; _aller(Jeu.carte.point_au_hasard() if etat == Etat.RODER else a.global_position + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)))
		elif etat != Etat.COMBAT: _regard += sin(_balaye) * dt * 1.2
	# Tourner la tête prend du temps : c'est ce qui rend le contournement payant
	var e := wrapf(_regard - c.lacet, -PI, PI); c.lacet = wrapf(c.lacet + clampf(e * (1.0 - exp(-dt * vit)), -dt * 6.5, dt * 6.5), -PI, PI); c.tangage = lerpf(c.tangage, _tangage, 1.0 - exp(-dt * vit))
