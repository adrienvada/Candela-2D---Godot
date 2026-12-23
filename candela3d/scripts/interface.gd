class_name Interface
extends CanvasLayer
## Menu, pause et fin de match. Ce qui s'affiche pendant le jeu est dans hud.gd.

const CLAIR := Color(0.93, 0.92, 0.88); const DOUX := Color(0.93, 0.92, 0.88, 0.55); const AMBRE := Color(1.0, 0.72, 0.34); const BLEU := Color(0.56, 0.78, 1.0); const ROUGE := Color(0.86, 0.22, 0.16)
var p: Principal; var retine: ShaderMaterial; var _menu: Control; var _pause: Control; var _fin: Control; var _cartes: Array[Dictionary] = []; var _fiche: VBoxContainer; var _voile: ColorRect
var gras: Font = load("res://polices/BarlowCondensed-Bold.ttf"); var demi: Font = load("res://polices/BarlowCondensed-SemiBold.ttf"); var maigre: Font = load("res://polices/BarlowCondensed-Medium.ttf")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; layer = 10
	var r := ColorRect.new(); r.set_anchors_preset(Control.PRESET_FULL_RECT); r.mouse_filter = Control.MOUSE_FILTER_IGNORE; retine = ShaderMaterial.new(); retine.shader = load("res://shaders/retine.gdshader"); r.material = retine; add_child(r); _voile = r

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
	_fermer(); _voile.visible = true
	for j in p.joueurs: j.hud.visible = false
	for k in ["ebloui", "remanence", "douleur", "agonie"]: retine.set_shader_parameter(k, 0.0)
	retine.set_shader_parameter("noir", 0.3); _menu = _page()
	for sens in [1.0, 0.0]:   # un voile en bas et en haut, pour que le texte se lise devant les silhouettes
		var g := Gradient.new(); g.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0.9 if sens > 0.5 else 0.75)]); var gt := GradientTexture2D.new(); gt.gradient = g; gt.fill_from = Vector2(0, 1.0 - sens); gt.fill_to = Vector2(0, sens)
		var v := TextureRect.new(); v.texture = gt; v.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; v.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.set_anchors_preset(Control.PRESET_FULL_RECT); v.anchor_top = 0.5 if sens > 0.5 else 0.0; v.anchor_bottom = 1.0 if sens > 0.5 else 0.16; _menu.add_child(v)
	var t := HBoxContainer.new(); t.position = Vector2(64, 24); t.add_theme_constant_override("separation", 30); t.add_child(_lab("CANDELA", 84, CLAIR, gras)); t.add_child(_lab("Tout est noir. Votre torche vous montre le monde, et vous montre au monde.", 25, DOUX)); _menu.add_child(t)
	var bas := VBoxContainer.new(); bas.set_anchors_preset(Control.PRESET_BOTTOM_WIDE); bas.grow_vertical = Control.GROW_DIRECTION_BEGIN; bas.offset_left = 64; bas.offset_right = -64; bas.offset_bottom = -36; bas.add_theme_constant_override("separation", 18); _menu.add_child(bas)
	_cartes.clear(); var duo := Jeu.joueurs == 2
	for j in Jeu.joueurs:
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 12); bas.add_child(h); _cartes.append({})
		if duo: var e := _lab("J%d" % (j + 1), 34, BLEU if j else AMBRE, gras); e.custom_minimum_size.x = 44; h.add_child(e)
		for id in Donnees.ORDRE.duplicate():
			var b := _bouton(str(Donnees.CLASSES[id].nom).to_upper(), func() -> void: p.choisir(id, j); _peindre(), false, 30 if not duo else 24); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _cartes[j][id] = b; h.add_child(b)
	_fiche = VBoxContainer.new(); _fiche.alignment = BoxContainer.ALIGNMENT_CENTER; bas.add_child(_fiche)
	var r := HBoxContainer.new(); r.add_theme_constant_override("separation", 40); r.alignment = BoxContainer.ALIGNMENT_CENTER; bas.add_child(r)
	r.add_child(_choix("JOUEURS", ["SEUL", "À DEUX"], Jeu.joueurs - 1, func(k: int) -> void: Jeu.joueurs = k + 1; Jeu.touches(); p.choisir(Jeu.classe); montrer_menu.call_deferred()))
	var nb: Array = [0, 2, 4, 6] if duo else [1, 3, 5, 7]
	r.add_child(_choix("ADVERSAIRES", nb, maxi(0, nb.find(Jeu.bots_duo if duo else Jeu.adversaires)), func(k: int) -> void:
		if duo: Jeu.bots_duo = nb[k]
		else: Jeu.adversaires = nb[k]))
	r.add_child(_choix("NIVEAU", Donnees.DIFFICULTES.map(func(x: Dictionary) -> String: return x.nom.to_upper()), Jeu.difficulte, func(k: int) -> void: Jeu.difficulte = k)); r.add_child(_choix("VUE DE DÉPART", ["YEUX", "DESSUS"], 1 if Jeu.vue_dessus else 0, func(k: int) -> void: Jeu.vue_dessus = k == 1; Jeu.vue_dessus2 = k == 1))
	var j := _bouton("ENTRER DANS LE NOIR", p.commencer, true, 32); j.custom_minimum_size = Vector2(330, 0); j.size_flags_vertical = Control.SIZE_SHRINK_END; r.add_child(j); bas.add_child(_reglages()); j.grab_focus()
	var q := _bouton("QUITTER", func() -> void: get_tree().quit(), false, 18); q.set_anchors_preset(Control.PRESET_TOP_RIGHT); q.grow_horizontal = Control.GROW_DIRECTION_BEGIN; q.offset_right = -40; q.offset_top = 40; _menu.add_child(q); _peindre()

func _peindre() -> void:
	for j in _cartes.size():
		for id: StringName in _cartes[j]: _cartes[j][id].modulate = Color.WHITE if id == Jeu.classe_de(j) else Color(1, 1, 1, 0.45)
	for c in _fiche.get_children(): c.queue_free()
	var l: Array[Label] = []
	for j in Jeu.joueurs:
		var d := Donnees.classe(Jeu.classe_de(j)); l.append(_lab("%s   ·   %d PV   ·   torche %d m   —   %s" % [Donnees.arme(d.arme).nom, d.pv, d.torche.portee, d.phrase], 24, BLEU if j else AMBRE, demi))
		l.append(_lab("%s   ·   %s" % [d.atouts, d.faille] if Jeu.joueurs == 1 else Jeu.commandes(j), 21, DOUX))
	for x in l: x.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _fiche.add_child(x)

func montrer_jeu() -> void:
	_fermer(); _voile.visible = false
	for j in p.joueurs: j.hud.ouvrir()

func montrer_pause(oui: bool) -> void:
	_fermer()
	if not oui: return
	_pause = _page(); var f := ColorRect.new(); f.color = Color(0, 0, 0, 0.72); f.set_anchors_preset(Control.PRESET_FULL_RECT); _pause.add_child(f); var c := CenterContainer.new(); c.set_anchors_preset(Control.PRESET_FULL_RECT); _pause.add_child(c); var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 16); c.add_child(v)
	var t := _lab("PAUSE", 72, CLAIR, gras); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(t)
	for j in p.joueurs.size(): var a := _lab(("J%d   " % (j + 1) if p.joueurs.size() > 1 else "") + Jeu.commandes(j), 22, DOUX); a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(a)
	v.add_child(_reglages()); var r := _bouton("REPRENDRE", func() -> void: Jeu.sauver(); p.pause(false), true, 28); v.add_child(r); v.add_child(_bouton("QUITTER LE MATCH", p.menu)); r.grab_focus()

func montrer_fin() -> void:
	_fermer(); _fin = _page(); var f := ColorRect.new(); f.color = Color(0, 0, 0, 0.6); f.set_anchors_preset(Control.PRESET_FULL_RECT); _fin.add_child(f); var c := CenterContainer.new(); c.set_anchors_preset(Control.PRESET_FULL_RECT); _fin.add_child(c); var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 14); c.add_child(v)
	var moi := p.gagnant == "Vous"; var t := _lab("VICTOIRE" if moi else "%s GAGNE LE MATCH" % p.gagnant.to_upper(), 92, AMBRE if moi else CLAIR, gras); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(t)
	var cl := p.participants.duplicate(); cl.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return p.scores[a.nom] > p.scores[b.nom])
	for q: Dictionary in cl: var l := _lab("%s   %s   %d" % [q.nom, Donnees.classe(q.classe).nom, p.scores[q.nom]], 26, p.couleur(q)); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)
	var r := _bouton("REJOUER", p.commencer, true, 28); v.add_child(r); v.add_child(_bouton("MENU", p.menu)); r.grab_focus()
