class_name Hud
extends CanvasLayer
## Ce qu'un joueur voit par-dessus son image : sa rétine, puis le strict nécessaire. Un par joueur.

const CLAIR := Interface.CLAIR; const DOUX := Interface.DOUX; const AMBRE := Interface.AMBRE; const ROUGE := Interface.ROUGE
var p: Principal; var j: Joueur; var retine: ShaderMaterial; var hud: Control
var gras: Font = load("res://polices/BarlowCondensed-Bold.ttf"); var demi: Font = load("res://polices/BarlowCondensed-SemiBold.ttf")
var _morts: Array[Dictionary] = []; var _marque := 0.0; var _fatal := false; var _expo := 0.0; var _coups: Array[Dictionary] = []; var _aide := 14.0

func _init(principal: Principal, joueur: Joueur) -> void: p = principal; j = joueur

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; visible = false
	var r := ColorRect.new(); r.set_anchors_preset(Control.PRESET_FULL_RECT); r.mouse_filter = Control.MOUSE_FILTER_IGNORE; retine = ShaderMaterial.new(); retine.shader = load("res://shaders/retine.gdshader"); r.material = retine; add_child(r)
	hud = Control.new(); hud.set_anchors_preset(Control.PRESET_FULL_RECT); hud.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.draw.connect(_dessiner); add_child(hud)

func _process(dt: float) -> void:
	var a := j.a; _marque = move_toward(_marque, 0.0, dt * 4.0); _aide = maxf(0.0, _aide - (dt if p.phase == Principal.Phase.JEU else 0.0))
	if a: _expo = lerpf(_expo, a.expo if a.vivant else 0.0, 1.0 - exp(-dt * 9.0))
	for m in _morts: m.t -= dt
	_morts = _morts.filter(func(m: Dictionary) -> bool: return m.t > 0.0)
	for c in _coups: c.t -= dt
	_coups = _coups.filter(func(c: Dictionary) -> bool: return c.t > 0.0); hud.queue_redraw()

func annonce_mort(v: Acteur, par: Acteur, zone: StringName) -> void: _morts.push_front({v = v.indicatif, p = par.indicatif if par else "", tete = zone == &"tete", t = 6.0, moi = v == j.a or par == j.a})

func ouvrir() -> void: visible = true; _morts.clear(); _coups.clear()

func _txt(s: String, pos: Vector2, taille: int, c: Color, al := HORIZONTAL_ALIGNMENT_LEFT, f: Font = null) -> void:
	if f == null: f = demi
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x; var x := pos.x - (w / 2 if al == HORIZONTAL_ALIGNMENT_CENTER else w if al == HORIZONTAL_ALIGNMENT_RIGHT else 0.0)
	hud.draw_string(f, Vector2(x + 1, pos.y + 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, Color(0, 0, 0, 0.7 * c.a)); hud.draw_string(f, Vector2(x, pos.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, c)

func _dessiner() -> void:
	if p.phase == Principal.Phase.MENU or p.phase == Principal.Phase.FIN_MATCH: return
	var s := hud.size; var a := j.a; var duo := p.joueurs.size() > 1; var haut := 56.0 if not duo else 150.0; var cx := s.x / 2; var C := HORIZONTAL_ALIGNMENT_CENTER; var D := HORIZONTAL_ALIGNMENT_RIGHT
	# En écran partagé, l'écran d'un mort renseignerait le vivant assis à côté : il reste noir.
	if duo and a and not a.vivant and not Jeu.locaux().is_empty() and p.phase == Principal.Phase.JEU: hud.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, smoothstep(0.5, 1.3, j.mort_t)))
	# Manche et vivants
	var vie := Jeu.vivants().size(); _txt("MANCHE %d" % p.manche, Vector2(40, 52), 22, DOUX); _txt("%d EN VIE" % vie, Vector2(40, 82), 28, CLAIR)
	if Reseau.en_match and Reseau.ping > 0: _txt("%d ms" % Reseau.ping, Vector2(40, s.y - 118), 17, DOUX)
	var y := 108.0
	for q in p.participants:
		if p.scores[q.nom] > 0: _txt("%s  %s" % ["●".repeat(p.scores[q.nom]), q.nom], Vector2(40, y + 6), 19, p.couleur(q)); y += 24
	if p.phase == Principal.Phase.JEU:
		var reste := Principal.NUIT - p.t
		if reste > 0.0 and reste < 15.0: _txt("LE COURANT REVIENT DANS %d" % ceili(reste), Vector2(cx, haut), 24, AMBRE, C)
		elif reste <= 0.0 and p._rallumees < p.carte.rallumage.size(): _txt("LE COURANT REVIENT · %s" % p.carte.zones[p.carte.rallumage[p._rallumees]].nom.to_upper(), Vector2(cx, haut), 24, AMBRE, C)
	y = 50.0
	for m in _morts:
		var c := Color(CLAIR if m.moi else DOUX, minf(1.0, m.t) * (1.0 if m.moi else 0.6)); _txt("%s  %s  %s" % [m.p, "▸ TÊTE ▸" if m.tete else "▸", m.v], Vector2(s.x - 40, y), 22, c, D); y += 28
	if p.phase == Principal.Phase.DECOMPTE:
		_txt(str(ceili(p.t)), Vector2(cx, s.y * 0.42), 120, CLAIR, C, gras); _txt("VOIR SANS ÊTRE VU", Vector2(cx, s.y * 0.42 + 44), 26, DOUX, C)
	if p.phase == Principal.Phase.ATTENTE: _txt("EN ATTENTE DE L'ADVERSAIRE", Vector2(cx, s.y * 0.42), 40, DOUX, C)
	if p.phase == Principal.Phase.FIN_MANCHE:
		var moi := a != null and p.gagnant == a.indicatif; _txt("MANCHE GAGNÉE" if moi else "%s L'EMPORTE" % p.gagnant.to_upper() if p.gagnant != "" else "MANCHE NULLE", Vector2(cx, s.y * 0.40), 72, AMBRE if moi else CLAIR, C, gras)
	if a == null: return
	if not a.vivant:
		if p.phase == Principal.Phase.JEU: _txt("ABATTU", Vector2(cx, s.y - 96), 46, ROUGE, C, gras); _txt("%s : ACCÉLÉRER LA FIN DE LA MANCHE" % Jeu.nom_de(Jeu.liaison("passer", "manette" if j._manette else "clavier1")).to_upper() if Jeu.locaux().is_empty() else "ATTENDEZ LA MANCHE SUIVANTE", Vector2(cx, s.y - 62), 20, DOUX, C)
		return
	_oeil(Vector2(cx, s.y - 58)); _reticule(a, s)
	# Vie, à gauche ; munitions, à droite
	var f: float = a.pv / a.def.pv; _txt(str(ceili(a.pv)), Vector2(40, s.y - 44), 54, CLAIR if f > 0.35 else ROUGE, HORIZONTAL_ALIGNMENT_LEFT, gras); hud.draw_rect(Rect2(40, s.y - 34, 150, 3), Color(1, 1, 1, 0.16)); hud.draw_rect(Rect2(40, s.y - 34, 150 * f, 3), CLAIR if f > 0.35 else ROUGE); _txt(str(a.def.nom).to_upper(), Vector2(112, s.y - 48), 20, DOUX)
	_txt(str(a.munitions), Vector2(s.x - 92, s.y - 44), 54, CLAIR if a.munitions > a.arme_def.chargeur * 0.25 else ROUGE, D, gras); _txt("/ %d" % a.reserve, Vector2(s.x - 40, s.y - 46), 24, DOUX, D); _txt(str(a.arme_def.nom).to_upper() if a.recharge_t < 0 else "RECHARGE…", Vector2(s.x - 40, s.y - 96), 20, DOUX if a.recharge_t < 0 else AMBRE, D)
	if a.recharge_t >= 0.0: hud.draw_rect(Rect2(s.x - 190, s.y - 34, 150 * a.recharge_t / a.arme_def.recharge, 3), AMBRE)
	if _aide > 0.0 and p.manche == 1:
		var c := Color(DOUX, 0.7 * minf(1.0, _aide)); var l := j.aide()
		for i in l.size(): _txt(l[i], Vector2(cx, s.y - 118 - 26 * (l.size() - 1 - i)), 21, c, C)

## L'œil : fermé quand personne ne peut vous voir, grand ouvert quand vous êtes éclairé.
func _oeil(o: Vector2) -> void:
	var l := 34.0; var h := lerpf(1.5, 15.0, _expo); var c := DOUX.lerp(AMBRE, smoothstep(0.1, 0.6, _expo)); var a := PackedVector2Array(); var b := PackedVector2Array()
	for i in 25: var u := i / 24.0 * 2.0 - 1.0; var k := (1.0 - u * u) * h; a.append(o + Vector2(u * l, -k)); b.append(o + Vector2(u * l, k))
	hud.draw_polyline(a, c, 2.0, true); hud.draw_polyline(b, c, 2.0, true)
	if _expo > 0.08: hud.draw_circle(o, minf(h * 0.72, 9.0), c, true, -1, true); hud.draw_circle(o, minf(h * 0.3, 3.5), Color(0, 0, 0, 0.9), true, -1, true)
	_txt("INVISIBLE" if _expo < 0.12 else "DEVINÉ" if _expo < 0.45 else "EXPOSÉ", o + Vector2(0, 36), 17, c, HORIZONTAL_ALIGNMENT_CENTER)

func _reticule(a: Acteur, s: Vector2) -> void:
	var o := s / 2; var disp := a.dispersion(); var h := s.y / 2 / tan(deg_to_rad(j.cam.fov / 2)); var r := tan(deg_to_rad(disp)) * h; var c := Color(CLAIR, 0.75)
	if j.dessus: o = j.pointeur(); r = maxf(6.0, tan(deg_to_rad(disp)) * j.cible.distance_to(a.pos_vue) * h / j.altitude)
	if j.dessus or not a.course:
		r = clampf(r, 5.0, 90.0); hud.draw_circle(o, 1.6, c, true, -1, true)
		for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]: hud.draw_line(o + d * r, o + d * (r + 6), Color(CLAIR, 0.5), 1.5, true)
	if _marque > 0.0:
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]: hud.draw_line(o + d * 8, o + d * 15, Color(ROUGE if _fatal else CLAIR, _marque), 2.5, true)
	for k in _coups:   # d'où vient le coup
		var v: Vector3 = k.pos - a.pos_vue; var an := wrapf(atan2(-v.x, -v.z) - (a.lacet if not j.dessus else 0.0), -PI, PI); hud.draw_arc(s / 2, 150.0, -PI / 2 - an - 0.28, -PI / 2 - an + 0.28, 20, Color(ROUGE, minf(1.0, k.t)), 5.0, true)

func brancher(a: Acteur) -> void:
	a.a_touche.connect(func(_c: Acteur, _z: StringName, fatal: bool) -> void: _marque = 1.0; _fatal = fatal; Sons.plat("touche", -10.0 if not fatal else -4.0, 1.0 if not fatal else 0.7))
	a.touche.connect(func(par: Acteur, _d: float) -> void: if par: _coups.append({pos = par.global_position, t = 1.6}))
