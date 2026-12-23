class_name Interface
extends CanvasLayer
## Affichage tête haute minimal, menu et fin de match. Le HUD ne dit que ce que le personnage sait.

const CLAIR := Color(0.93, 0.92, 0.88); const DOUX := Color(0.93, 0.92, 0.88, 0.55); const AMBRE := Color(1.0, 0.72, 0.34); const ROUGE := Color(0.86, 0.22, 0.16)
var p: Principal; var retine: ShaderMaterial; var hud: Control; var _menu: Control; var _pause: Control; var _fin: Control; var _cartes := {}; var _fiche: VBoxContainer; var _voile: ColorRect
var gras: Font = load("res://polices/BarlowCondensed-Bold.ttf"); var demi: Font = load("res://polices/BarlowCondensed-SemiBold.ttf"); var maigre: Font = load("res://polices/BarlowCondensed-Medium.ttf")
var _morts: Array[Dictionary] = []; var _marque := 0.0; var _fatal := false; var _expo := 0.0; var _coups: Array[Dictionary] = []; var _aide := 14.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var r := ColorRect.new(); r.set_anchors_preset(Control.PRESET_FULL_RECT); r.mouse_filter = Control.MOUSE_FILTER_IGNORE; retine = ShaderMaterial.new(); retine.shader = load("res://shaders/retine.gdshader"); r.material = retine; add_child(r); _voile = r
	hud = Control.new(); hud.set_anchors_preset(Control.PRESET_FULL_RECT); hud.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.draw.connect(_dessiner); add_child(hud)

func _process(dt: float) -> void:
	var a := Jeu.local; _marque = move_toward(_marque, 0.0, dt * 4.0); _aide = maxf(0.0, _aide - (dt if p.phase == Principal.Phase.JEU else 0.0))
	if a: _expo = lerpf(_expo, a.expo if a.vivant else 0.0, 1.0 - exp(-dt * 9.0))
	for m in _morts: m.t -= dt
	_morts = _morts.filter(func(m: Dictionary) -> bool: return m.t > 0.0)
	for c in _coups: c.t -= dt
	_coups = _coups.filter(func(c: Dictionary) -> bool: return c.t > 0.0); hud.queue_redraw()

func annonce_mort(v: Acteur, par: Acteur, zone: StringName) -> void: _morts.push_front({v = v.indicatif, p = par.indicatif if par else "", tete = zone == &"tete", t = 6.0, moi = v == Jeu.local or par == Jeu.local})

# --- HUD --------------------------------------------------------------------
func _txt(s: String, pos: Vector2, taille: int, c: Color, al := HORIZONTAL_ALIGNMENT_LEFT, f: Font = null) -> void:
	if f == null: f = demi
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x; var x := pos.x - (w / 2 if al == HORIZONTAL_ALIGNMENT_CENTER else w if al == HORIZONTAL_ALIGNMENT_RIGHT else 0.0)
	hud.draw_string(f, Vector2(x + 1, pos.y + 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, Color(0, 0, 0, 0.7 * c.a)); hud.draw_string(f, Vector2(x, pos.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, c)

func _dessiner() -> void:
	if p.phase == Principal.Phase.MENU or p.phase == Principal.Phase.FIN_MATCH: return
	var s := hud.size; var a := Jeu.local; var cx := s.x / 2; var C := HORIZONTAL_ALIGNMENT_CENTER; var D := HORIZONTAL_ALIGNMENT_RIGHT
	# Manche et vivants
	var vie := Jeu.vivants().size(); _txt("MANCHE %d" % p.manche, Vector2(40, 52), 22, DOUX); _txt("%d EN VIE" % vie, Vector2(40, 82), 28, CLAIR)
	var y := 108.0
	for q in p.participants:
		if p.scores[q.nom] > 0: _txt("%s  %s" % ["●".repeat(p.scores[q.nom]), q.nom], Vector2(40, y + 6), 19, AMBRE if not q.bot else DOUX); y += 24
	if p.phase == Principal.Phase.JEU:
		var reste := Principal.NUIT - p.t
		if reste > 0.0 and reste < 15.0: _txt("LE COURANT REVIENT DANS %d" % ceili(reste), Vector2(cx, 56), 24, AMBRE, C)
		elif reste <= 0.0 and p._rallumees < Carte.RALLUMAGE.size(): _txt("LE BÂTIMENT SE RALLUME · %s" % Carte.SALLES[Carte.RALLUMAGE[p._rallumees]].nom.to_upper(), Vector2(cx, 56), 24, AMBRE, C)
	y = 50.0
	for m in _morts:
		var c := Color(CLAIR if m.moi else DOUX, minf(1.0, m.t) * (1.0 if m.moi else 0.6)); _txt("%s  %s  %s" % [m.p, "▸ TÊTE ▸" if m.tete else "▸", m.v], Vector2(s.x - 40, y), 22, c, D); y += 28
	if p.phase == Principal.Phase.DECOMPTE:
		_txt(str(ceili(p.t)), Vector2(cx, s.y * 0.42), 120, CLAIR, C, gras); _txt("VOIR SANS ÊTRE VU", Vector2(cx, s.y * 0.42 + 44), 26, DOUX, C)
	if p.phase == Principal.Phase.FIN_MANCHE:
		var moi := p.gagnant == "Vous"; _txt("MANCHE GAGNÉE" if moi else "%s L'EMPORTE" % p.gagnant.to_upper() if p.gagnant != "" else "MANCHE NULLE", Vector2(cx, s.y * 0.40), 72, AMBRE if moi else CLAIR, C, gras)
	if a == null: return
	if not a.vivant:
		if p.phase == Principal.Phase.JEU: _txt("ABATTU", Vector2(cx, s.y - 96), 46, ROUGE, C, gras); _txt("ESPACE : ACCÉLÉRER LA FIN DE LA MANCHE", Vector2(cx, s.y - 62), 20, DOUX, C)
		return
	_oeil(Vector2(cx, s.y - 58)); _reticule(a, s)
	# Vie, à gauche ; munitions, à droite
	var f: float = a.pv / a.def.pv; _txt(str(ceili(a.pv)), Vector2(40, s.y - 44), 54, CLAIR if f > 0.35 else ROUGE, HORIZONTAL_ALIGNMENT_LEFT, gras); hud.draw_rect(Rect2(40, s.y - 34, 150, 3), Color(1, 1, 1, 0.16)); hud.draw_rect(Rect2(40, s.y - 34, 150 * f, 3), CLAIR if f > 0.35 else ROUGE); _txt(str(a.def.nom).to_upper(), Vector2(112, s.y - 48), 20, DOUX)
	_txt(str(a.munitions), Vector2(s.x - 92, s.y - 44), 54, CLAIR if a.munitions > a.arme_def.chargeur * 0.25 else ROUGE, D, gras); _txt("/ %d" % a.reserve, Vector2(s.x - 40, s.y - 46), 24, DOUX, D); _txt(str(a.arme_def.nom).to_upper() if a.recharge_t < 0 else "RECHARGE…", Vector2(s.x - 40, s.y - 96), 20, DOUX if a.recharge_t < 0 else AMBRE, D)
	if a.recharge_t >= 0.0: hud.draw_rect(Rect2(s.x - 190, s.y - 34, 150 * a.recharge_t / a.arme_def.recharge, 3), AMBRE)
	if _aide > 0.0 and p.manche == 1:
		var c := Color(DOUX, 0.7 * minf(1.0, _aide)); _txt("%s ou clic droit : torche    %s : changer de vue    MAJ : courir    CTRL : pas feutrés    %s : recharger" % [Jeu.touche(KEY_F), Jeu.touche(KEY_V), Jeu.touche(KEY_R)], Vector2(cx, s.y - 118), 21, c, C)

## L'œil : fermé quand personne ne peut vous voir, grand ouvert quand vous êtes éclairé.
func _oeil(o: Vector2) -> void:
	var l := 34.0; var h := lerpf(1.5, 15.0, _expo); var c := DOUX.lerp(AMBRE, smoothstep(0.1, 0.6, _expo)); var a := PackedVector2Array(); var b := PackedVector2Array()
	for i in 25: var u := i / 24.0 * 2.0 - 1.0; var k := (1.0 - u * u) * h; a.append(o + Vector2(u * l, -k)); b.append(o + Vector2(u * l, k))
	hud.draw_polyline(a, c, 2.0, true); hud.draw_polyline(b, c, 2.0, true)
	if _expo > 0.08: hud.draw_circle(o, minf(h * 0.72, 9.0), c, true, -1, true); hud.draw_circle(o, minf(h * 0.3, 3.5), Color(0, 0, 0, 0.9), true, -1, true)
	_txt("INVISIBLE" if _expo < 0.12 else "DEVINÉ" if _expo < 0.45 else "EXPOSÉ", o + Vector2(0, 36), 17, c, HORIZONTAL_ALIGNMENT_CENTER)

func _reticule(a: Acteur, s: Vector2) -> void:
	var o := s / 2; var disp := a.dispersion(); var h := s.y / 2 / tan(deg_to_rad(p.joueur.cam.fov / 2)); var r := tan(deg_to_rad(disp)) * h; var c := Color(CLAIR, 0.75)
	if p.joueur.dessus: o = hud.get_local_mouse_position() if not p.joueur._manette else p.joueur.cam.unproject_position(p.joueur.cible); r = maxf(6.0, tan(deg_to_rad(disp)) * p.joueur.cible.distance_to(a.pos_vue) * h / 14.5)
	if p.joueur.dessus or not a.course:
		r = clampf(r, 5.0, 90.0); hud.draw_circle(o, 1.6, c, true, -1, true)
		for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]: hud.draw_line(o + d * r, o + d * (r + 6), Color(CLAIR, 0.5), 1.5, true)
	if _marque > 0.0:
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]: hud.draw_line(o + d * 8, o + d * 15, Color(ROUGE if _fatal else CLAIR, _marque), 2.5, true)
	for k in _coups:   # d'où vient le coup
		var v: Vector3 = k.pos - a.pos_vue; var an := wrapf(atan2(-v.x, -v.z) - (a.lacet if not p.joueur.dessus else 0.0), -PI, PI); hud.draw_arc(s / 2, 150.0, -PI / 2 - an - 0.28, -PI / 2 - an + 0.28, 20, Color(ROUGE, minf(1.0, k.t)), 5.0, true)

func brancher(a: Acteur) -> void:
	a.a_touche.connect(func(_c: Acteur, _z: StringName, fatal: bool) -> void: _marque = 1.0; _fatal = fatal; Sons.plat("touche", -10.0 if not fatal else -4.0, 1.0 if not fatal else 0.7))
	a.touche.connect(func(par: Acteur, _d: float) -> void: if par: _coups.append({pos = par.global_position, t = 1.6}))

# --- menus ------------------------------------------------------------------
static func _plat(c: Color, bord := Color.TRANSPARENT, m := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = c; s.border_color = bord; s.set_border_width_all(1 if bord.a > 0 else 0); s.set_content_margin_all(m); s.set_corner_radius_all(2); return s

func _lab(t: String, taille: int, c := CLAIR, f: Font = null) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", taille); l.add_theme_color_override("font_color", c); l.add_theme_font_override("font", f if f else maigre); return l

func _bouton(t: String, f: Callable, fort := false, taille := 24) -> Button:
	var b := Button.new(); b.text = t; b.add_theme_font_override("font", demi); b.add_theme_font_size_override("font_size", taille); var enc := Color(0.06, 0.05, 0.03)
	b.add_theme_stylebox_override("normal", _plat(AMBRE if fort else Color(0, 0, 0, 0.45), Color.TRANSPARENT if fort else Color(1, 1, 1, 0.18))); b.add_theme_stylebox_override("hover", _plat(Color(1.0, 0.82, 0.52) if fort else Color(1, 1, 1, 0.12), Color(1, 1, 1, 0.45))); b.add_theme_stylebox_override("pressed", _plat(Color(0.85, 0.6, 0.25) if fort else Color(1, 1, 1, 0.2))); b.add_theme_stylebox_override("focus", _plat(Color.TRANSPARENT, AMBRE if not fort else CLAIR))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(k, enc if fort else CLAIR)
	b.pressed.connect(func() -> void: Sons.plat("clic", -8.0); f.call()); return b

func _choix(titre: String, vals: Array, i: int, f: Callable) -> Control:
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 4); v.add_child(_lab(titre, 18, DOUX)); var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 4); v.add_child(h); var bs: Array[Button] = []
	for k in vals.size():
		var b := _bouton(str(vals[k]), func() -> void:
			f.call(k)
			for j in bs.size(): bs[j].modulate = Color.WHITE if j == k else Color(1, 1, 1, 0.42), false, 20)
		b.modulate = Color.WHITE if k == i else Color(1, 1, 1, 0.42); bs.append(b); h.add_child(b)
	return v

func _glisse(titre: String, mini_: float, maxi_: float, val: float, f: Callable) -> Control:
	var v := VBoxContainer.new(); v.add_child(_lab(titre, 18, DOUX)); var s := HSlider.new(); s.min_value = mini_; s.max_value = maxi_; s.step = 0.01; s.value = val; s.custom_minimum_size = Vector2(190, 34); s.value_changed.connect(f); v.add_child(s); return v

func _fermer() -> void:
	for n: Control in [_menu, _pause, _fin]:
		if n: n.queue_free()
	_menu = null; _pause = null; _fin = null

func _page() -> Control: var c := Control.new(); c.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(c); return c

func _reglages() -> Control:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 36); h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(_glisse("SENSIBILITÉ", 0.2, 3.0, Jeu.sensibilite, func(x: float) -> void: Jeu.sensibilite = x)); h.add_child(_glisse("VOLUME", 0.0, 1.0, Jeu.volume, func(x: float) -> void: Jeu.volume = x; AudioServer.set_bus_volume_db(0, linear_to_db(maxf(x, 0.0001)))))
	h.add_child(_choix("IMAGE", ["RAPIDE", "HAUTE", "MAXIMALE"], Jeu.qualite, func(k: int) -> void: Jeu.qualite = k; p.qualite())); return h

func montrer_menu() -> void:
	_fermer(); hud.visible = false; _voile.visible = true
	for k in ["ebloui", "remanence", "douleur", "agonie"]: retine.set_shader_parameter(k, 0.0)
	retine.set_shader_parameter("noir", 0.3); _menu = _page()
	for sens in [1.0, 0.0]:   # un voile en bas et en haut, pour que le texte se lise devant les silhouettes
		var g := Gradient.new(); g.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0.9 if sens > 0.5 else 0.75)]); var gt := GradientTexture2D.new(); gt.gradient = g; gt.fill_from = Vector2(0, 1.0 - sens); gt.fill_to = Vector2(0, sens)
		var v := TextureRect.new(); v.texture = gt; v.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; v.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.set_anchors_preset(Control.PRESET_FULL_RECT); v.anchor_top = 0.5 if sens > 0.5 else 0.0; v.anchor_bottom = 1.0 if sens > 0.5 else 0.16; _menu.add_child(v)
	var t := HBoxContainer.new(); t.position = Vector2(64, 24); t.add_theme_constant_override("separation", 30); t.add_child(_lab("CANDELA", 84, CLAIR, gras)); t.add_child(_lab("Tout est noir. Votre torche vous montre le monde, et vous montre au monde.", 25, DOUX)); _menu.add_child(t)
	var bas := VBoxContainer.new(); bas.set_anchors_preset(Control.PRESET_BOTTOM_WIDE); bas.grow_vertical = Control.GROW_DIRECTION_BEGIN; bas.offset_left = 64; bas.offset_right = -64; bas.offset_bottom = -36; bas.add_theme_constant_override("separation", 18); _menu.add_child(bas)
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 12); bas.add_child(h); _cartes.clear()
	for id in Donnees.ORDRE.duplicate():
		var b := _bouton(str(Donnees.CLASSES[id].nom).to_upper(), func() -> void: p.choisir(id); _peindre(), false, 30); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _cartes[id] = b; h.add_child(b)
	_fiche = VBoxContainer.new(); _fiche.alignment = BoxContainer.ALIGNMENT_CENTER; bas.add_child(_fiche)
	var r := HBoxContainer.new(); r.add_theme_constant_override("separation", 40); r.alignment = BoxContainer.ALIGNMENT_CENTER; bas.add_child(r)
	r.add_child(_choix("ADVERSAIRES", [1, 3, 5, 7], maxi(0, [1, 3, 5, 7].find(Jeu.adversaires)), func(k: int) -> void: Jeu.adversaires = [1, 3, 5, 7][k])); r.add_child(_choix("NIVEAU", Donnees.DIFFICULTES.map(func(x: Dictionary) -> String: return x.nom.to_upper()), Jeu.difficulte, func(k: int) -> void: Jeu.difficulte = k)); r.add_child(_choix("VUE DE DÉPART", ["YEUX", "DESSUS"], 1 if Jeu.vue_dessus else 0, func(k: int) -> void: Jeu.vue_dessus = k == 1))
	var j := _bouton("ENTRER DANS LE NOIR", p.commencer, true, 32); j.custom_minimum_size = Vector2(330, 0); j.size_flags_vertical = Control.SIZE_SHRINK_END; r.add_child(j); bas.add_child(_reglages()); j.grab_focus()
	var q := _bouton("QUITTER", func() -> void: get_tree().quit(), false, 18); q.set_anchors_preset(Control.PRESET_TOP_RIGHT); q.grow_horizontal = Control.GROW_DIRECTION_BEGIN; q.offset_right = -40; q.offset_top = 40; _menu.add_child(q); _peindre()

func _peindre() -> void:
	for id: StringName in _cartes: _cartes[id].modulate = Color.WHITE if id == Jeu.classe else Color(1, 1, 1, 0.45)
	for c in _fiche.get_children(): c.queue_free()
	var d := Donnees.classe(Jeu.classe); var l: Array[Label] = [_lab("%s   ·   %d PV   ·   torche %d m   —   %s" % [Donnees.arme(d.arme).nom, d.pv, d.torche.portee, d.phrase], 24, AMBRE, demi), _lab("%s   ·   %s" % [d.atouts, d.faille], 21, DOUX)]
	for x in l: x.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _fiche.add_child(x)

func montrer_jeu() -> void:
	_fermer(); hud.visible = true; _morts.clear(); _coups.clear()
	if Jeu.local: brancher(Jeu.local)

func montrer_pause(oui: bool) -> void:
	_fermer()
	if not oui: return
	_pause = _page(); var f := ColorRect.new(); f.color = Color(0, 0, 0, 0.72); f.set_anchors_preset(Control.PRESET_FULL_RECT); _pause.add_child(f); var c := CenterContainer.new(); c.set_anchors_preset(Control.PRESET_FULL_RECT); _pause.add_child(c); var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 16); c.add_child(v)
	var t := _lab("PAUSE", 72, CLAIR, gras); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(t)
	var a := _lab("%s%s%s%s bouger  ·  souris viser  ·  clic gauche tirer  ·  clic droit ou %s torche\n%s ou Tab changer de vue  ·  Maj courir  ·  Ctrl ou %s pas feutrés  ·  %s recharger" % [Jeu.touche(KEY_W), Jeu.touche(KEY_A), Jeu.touche(KEY_S), Jeu.touche(KEY_D), Jeu.touche(KEY_F), Jeu.touche(KEY_V), Jeu.touche(KEY_C), Jeu.touche(KEY_R)], 22, DOUX); a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(a)
	v.add_child(_reglages()); var r := _bouton("REPRENDRE", func() -> void: Jeu.sauver(); p.pause(false), true, 28); v.add_child(r); v.add_child(_bouton("QUITTER LE MATCH", p.menu)); r.grab_focus()

func montrer_fin() -> void:
	_fermer(); _fin = _page(); var f := ColorRect.new(); f.color = Color(0, 0, 0, 0.6); f.set_anchors_preset(Control.PRESET_FULL_RECT); _fin.add_child(f); var c := CenterContainer.new(); c.set_anchors_preset(Control.PRESET_FULL_RECT); _fin.add_child(c); var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 14); c.add_child(v)
	var moi := p.gagnant == "Vous"; var t := _lab("VICTOIRE" if moi else "%s GAGNE LE MATCH" % p.gagnant.to_upper(), 92, AMBRE if moi else CLAIR, gras); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(t)
	var cl := p.participants.duplicate(); cl.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return p.scores[a.nom] > p.scores[b.nom])
	for q: Dictionary in cl: var l := _lab("%s   %s   %d" % [q.nom, Donnees.classe(q.classe).nom, p.scores[q.nom]], 26, AMBRE if not q.bot else DOUX); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)
	var r := _bouton("REJOUER", p.commencer, true, 28); v.add_child(r); v.add_child(_bouton("MENU", p.menu)); r.grab_focus()
