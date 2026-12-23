class_name Interface
extends CanvasLayer
## Menu, pause et fin de match. Des écrans empilés : à gauche ce qu'on peut faire, à droite ce que ça
## veut dire. Tout se parcourt à la souris, au clavier ou à la manette : croix ou stick, Croix valide,
## Rond revient, L1 et R1 passent d'une page d'options à l'autre. Ce qui s'affiche en jeu est dans hud.gd.

const CLAIR := Color(0.93, 0.92, 0.88); const DOUX := Color(0.93, 0.92, 0.88, 0.55); const AMBRE := Color(1.0, 0.72, 0.34); const BLEU := Color(0.56, 0.78, 1.0); const ROUGE := Color(0.86, 0.22, 0.16)
const PARENT := {&"solo": &"accueil", &"duo": &"accueil", &"amical": &"accueil", &"competitif": &"accueil", &"historique": &"accueil", &"options": &"accueil", &"code": &"amical", &"adresse": &"amical", &"salon": &"amical", &"recherche": &"amical", &"profil": &"competitif", &"controles": &"options", &"visee": &"options", &"image": &"options", &"son": &"options", &"confort": &"options"}
const TITRES := {&"solo": "SOLO", &"duo": "À DEUX SUR CET ÉCRAN", &"amical": "1V1 AMICAL", &"competitif": "1V1 CLASSÉ", &"historique": "HISTORIQUE", &"options": "OPTIONS", &"code": "REJOINDRE UN SALON", &"adresse": "RÉSEAU LOCAL", &"salon": "SALON", &"recherche": "RECHERCHE", &"profil": "PROFIL", &"controles": "TOUCHES", &"visee": "VISÉE", &"image": "IMAGE", &"son": "SON", &"confort": "CONFORT", &"cartes": "CHOISIR LA CARTE", &"pause": "PAUSE"}
const ONGLETS: Array[StringName] = [&"controles", &"visee", &"image", &"son", &"confort"]
const NIVEAUX := ["NUL", "FAIBLE", "MOYEN", "ÉLEVÉ"]; const FORCES := [0.0, 0.35, 0.7, 1.0]
const CADENCES := [0, 60, 120, 144, 240]

var p: Principal; var retine: ShaderMaterial; var _voile: ColorRect; var _page: Control; var _g: VBoxContainer; var _d: VBoxContainer; var _note: Label
var pile: Array[StringName] = []; var mode := &""   ## &"menu", &"pause", &"fin", ou vide pendant le jeu
var _places := {}            ## écran -> dernier choix, pour le retrouver au retour
var _capture := {}           ## la touche qu'on est en train de changer
var _appareil := "clavier1"; var _temps_l: Label
var gras: Font = load("res://polices/BarlowCondensed-Bold.ttf"); var demi: Font = load("res://polices/BarlowCondensed-SemiBold.ttf"); var maigre: Font = load("res://polices/BarlowCondensed-Medium.ttf")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; layer = 10
	var r := ColorRect.new(); r.set_anchors_preset(Control.PRESET_FULL_RECT); r.mouse_filter = Control.MOUSE_FILTER_IGNORE; retine = ShaderMaterial.new(); retine.shader = load("res://shaders/retine.gdshader"); r.material = retine; add_child(r); _voile = r
	Reseau.change.connect(_reseau_change); get_viewport().size_changed.connect(func() -> void: if _page: dessiner())

# --- pièces -----------------------------------------------------------------
static func _plat(c: Color, bord := 0, m := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = c; s.border_color = AMBRE; s.border_width_left = bord; s.set_content_margin_all(m); s.content_margin_left = 16; s.content_margin_top = 7; s.content_margin_bottom = 7; return s

func _lab(t: String, taille: int, c := CLAIR, f: Font = null) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", taille); l.add_theme_color_override("font_color", c); l.add_theme_font_override("font", f if f else maigre); return l

func _para(t: String, taille: int, c := DOUX, f: Font = null) -> Label: var l := _lab(t, taille, c, f); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; return l

func _bouton(t: String, f: Callable, fort := false, taille := 27) -> Button:
	var b := Button.new(); b.text = t; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.add_theme_font_override("font", demi); b.add_theme_font_size_override("font_size", taille); var enc := Color(0.06, 0.05, 0.03)
	b.add_theme_stylebox_override("normal", _plat(Color(AMBRE, 0.82) if fort else Color(1, 1, 1, 0.03))); b.add_theme_stylebox_override("hover", _plat(AMBRE if fort else Color(1, 1, 1, 0.09))); b.add_theme_stylebox_override("pressed", _plat(Color(0.85, 0.6, 0.25) if fort else Color(1, 1, 1, 0.16)))
	b.add_theme_stylebox_override("focus", _plat(AMBRE if fort else Color(1, 1, 1, 0.09), 3) if not fort else _plat(Color(1, 1, 1, 0.25), 6))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(k, enc if fort else Color(CLAIR, 0.78) if k == "font_color" else CLAIR)
	b.mouse_entered.connect(b.grab_focus); b.pressed.connect(func() -> void: Sons.plat("clic", -8.0); f.call()); return b

## Une entrée de la liste de gauche. `dit` : ce que la droite raconte quand on s'y arrête.
func _entree(t: String, dit: Variant, f: Callable, fort := false) -> Button:
	var b := _bouton(t, f, fort); _g.add_child(b); b.focus_entered.connect(_raconter.bind(t, dit)); return b

func _ligne(t: String, vals: Array, i: int, f: Callable, dit: Variant = null, ou: Node = null) -> Ligne:
	var l := Ligne.new(self, t); l.valeurs = vals; l.i = clampi(i, 0, vals.size() - 1); l.f = f; (ou if ou else _g).add_child(l)
	if dit != null: l.focus_entered.connect(_raconter.bind(t, dit))
	return l

func _curseur(t: String, cle: String, bas: float, haut: float, dit := "", suite := Callable()) -> Ligne:
	var l := Ligne.new(self, t); l.curseur = true; l.bas = bas; l.haut = haut; l.v = Jeu.get(cle); l.f = func(x: float) -> void:
		Jeu.set(cle, x)
		if suite.is_valid(): suite.call()
	_g.add_child(l); l.focus_entered.connect(_raconter.bind(t, dit)); return l

func _espace(h: float) -> void: var c := Control.new(); c.custom_minimum_size.y = h; _g.add_child(c)

func _champ(t: String, aide: String, f: Callable) -> LineEdit:
	var e := LineEdit.new(); e.text = t; e.placeholder_text = aide; e.max_length = 40; e.add_theme_font_override("font", demi); e.add_theme_font_size_override("font_size", 24); e.add_theme_stylebox_override("normal", _plat(Color(1, 1, 1, 0.05))); e.add_theme_stylebox_override("focus", _plat(Color(1, 1, 1, 0.09), 3)); e.text_submitted.connect(f); _g.add_child(e); return e

func _raconter(titre: String, dit: Variant) -> void:
	if _d == null or dit == null: return
	for c in _d.get_children(): c.queue_free()
	if dit is Callable: dit.call(); return
	if dit == "": return
	_d.add_child(_lab(titre, 34, AMBRE, gras)); _d.add_child(_para(dit, 25, CLAIR))

# --- pile d'écrans ----------------------------------------------------------
func _fermer() -> void:
	_capture = {}
	if _page: _page.queue_free(); _page = null
	_g = null; _d = null; _note = null; _temps_l = null

func ouvrir(e: StringName) -> void: _retenir(); pile.append(e); dessiner()

func retour() -> void:
	match pile[-1]:
		&"salon": Reseau.quitter()
		&"recherche": Reseau.quitter()
		&"pause": Jeu.sauver(); p.pause(false); return
		&"fin", &"accueil": return
	if pile[-1] in ONGLETS or pile[-1] == &"adresse": Jeu.sauver()
	pile.pop_back(); dessiner()

func _retenir() -> void:
	var f := get_viewport().gui_get_focus_owner()
	if _g and f and f.get_parent() == _g and not pile.is_empty(): _places[pile[-1]] = f.get_index()

func montrer_menu(e: StringName = &"accueil") -> void:
	mode = &"menu"; _voile.visible = true; pile = [e]
	while PARENT.has(pile[0]): pile.push_front(PARENT[pile[0]])
	for j in p.joueurs: j.hud.visible = false
	for k in ["ebloui", "remanence", "douleur", "agonie"]: retine.set_shader_parameter(k, 0.0)
	retine.set_shader_parameter("noir", 0.3); dessiner()

func montrer_jeu() -> void:
	mode = &""; pile.clear(); _fermer(); _voile.visible = false
	for j in p.joueurs: j.hud.ouvrir()

func montrer_pause(oui: bool) -> void:
	if not oui: mode = &""; pile.clear(); _fermer(); return
	mode = &"pause"; pile = [&"pause"]; dessiner()

func montrer_fin() -> void: mode = &"fin"; pile = [&"fin"]; dessiner()

## (Re)construit l'écran du dessus de la pile. Aucun état ici : tout se relit dans Jeu et Reseau.
func dessiner() -> void:
	if pile.is_empty(): return
	var e := pile[-1]; if e == &"cartes": _dessiner_cartes(); return
	_cadre(e); call("_e_" + e)
	if not e in [&"accueil", &"pause", &"fin"]: _espace(10); _bouton_retour()
	_viser(e)

func _bouton_retour() -> void: _entree("‹  " + {&"salon": "QUITTER LE SALON", &"recherche": "ANNULER"}.get(pile[-1], "RETOUR"), null, retour)

func _viser(e: StringName) -> void:
	var l := _g.get_children().filter(func(c: Node) -> bool: return c is Control and c.focus_mode == Control.FOCUS_ALL); if l.is_empty(): return
	var i: int = _places.get(e, -1); var c: Control = _g.get_child(i) if i >= 0 and i < _g.get_child_count() and _g.get_child(i).focus_mode == Control.FOCUS_ALL else l[0]; c.grab_focus()

func _cadre(e: StringName) -> void:
	_fermer(); _page = Control.new(); _page.set_anchors_preset(Control.PRESET_FULL_RECT); _page.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_page); var plein: bool = mode != &"menu" or e in ONGLETS or e in [&"cartes", &"salon", &"historique", &"competitif"]
	if plein: var f := ColorRect.new(); f.color = Color(0, 0, 0, 0.78); f.set_anchors_preset(Control.PRESET_FULL_RECT); _page.add_child(f)
	for v: Array in [[Vector2(1, 0), Vector2(0, 0), 0.0, 0.62, 0.94], [Vector2(0, 0), Vector2(0, 1), 0.45, 1.0, 0.88]]:   # à gauche et en bas, du noir sous le texte
		var g := Gradient.new(); g.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, v[4])]); g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC; var gt := GradientTexture2D.new(); gt.gradient = g; gt.fill_from = v[0]; gt.fill_to = v[1]
		var t := TextureRect.new(); t.texture = gt; t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.mouse_filter = Control.MOUSE_FILTER_IGNORE; t.set_anchors_preset(Control.PRESET_FULL_RECT)
		if v[0].x > 0: t.anchor_right = v[3]
		else: t.anchor_top = v[2]
		_page.add_child(t)
	var acc := e == &"accueil"; var titre := _lab("CANDELA" if acc else "" if e == &"fin" else TITRES[e], 104 if acc else 60, CLAIR, gras); titre.position = Vector2(72, 54 if acc else 64); _page.add_child(titre)
	if acc: var s := _lab("Tout est noir. Votre torche vous montre le monde, et vous montre au monde.", 23, DOUX); s.position = Vector2(76, 176); _page.add_child(s)
	_g = VBoxContainer.new(); _g.add_theme_constant_override("separation", 5); _g.position = Vector2(72, 250 if acc else 170); _g.custom_minimum_size.x = 470; _page.add_child(_g)
	_d = VBoxContainer.new(); _d.add_theme_constant_override("separation", 10); _d.set_anchors_preset(Control.PRESET_FULL_RECT); _d.offset_left = 640; _d.offset_right = -72; _d.offset_top = 176; _d.offset_bottom = -84; _d.alignment = BoxContainer.ALIGNMENT_BEGIN if plein else BoxContainer.ALIGNMENT_END; _d.mouse_filter = Control.MOUSE_FILTER_IGNORE; _page.add_child(_d)
	_note = _para(Reseau.avis if mode == &"menu" else "", 22, AMBRE, demi); _note.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); _note.position = Vector2(76, -112); _note.custom_minimum_size.x = 470; _note.grow_vertical = Control.GROW_DIRECTION_BEGIN; _page.add_child(_note)
	var pad := not Input.get_connected_joypads().is_empty(); var aide := _lab("Croix valider    Rond revenir    ◀ ▶ changer" + ("    L1 R1 page" if e in ONGLETS else "") if pad else "Entrée valider    Échap revenir    ← → changer", 17, Color(DOUX, 0.4)); aide.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); aide.position = Vector2(76, -44); _page.add_child(aide)

func _reseau_change() -> void:
	if mode == &"menu" and not pile.is_empty():
		var e := pile[-1]
		if Reseau.etat != Reseau.Etat.HORS and e != &"salon" and not &"salon" in pile:
			while pile[-1] in [&"recherche", &"code", &"adresse", &"cartes"]: pile.pop_back()
			pile.append(&"salon"); dessiner()
		elif e in [&"salon", &"cartes"] and Reseau.etat == Reseau.Etat.HORS and (e == &"salon" or &"salon" in pile):
			while pile[-1] in [&"salon", &"cartes"]: pile.pop_back()
			dessiner()
		elif e == &"recherche" and Reseau.recherche.state in [Matchmaking.State.FAILED]: pile.pop_back(); dessiner()
		elif e in [&"salon", &"recherche", &"competitif", &"profil", &"amical"] and not get_viewport().gui_get_focus_owner() is LineEdit: _retenir(); dessiner()
		elif _note: _note.text = Reseau.avis
	elif mode == &"fin": _retenir(); dessiner()

func _process(_dt: float) -> void:
	if _temps_l: _temps_l.text = "%d:%02d" % [int(Reseau.recherche.elapsed()) / 60, int(Reseau.recherche.elapsed()) % 60]

# --- accueil et préparation -------------------------------------------------
func _e_accueil() -> void:
	_entree("SOLO", "Vous contre un à sept adversaires, dans le noir. Une vie par manche, trois manches pour gagner.", _preparer.bind(&"solo"))
	_entree("À DEUX SUR CET ÉCRAN", "Chacun sa moitié d'écran. L'un au clavier, l'autre à la manette, ou deux manettes. En duel, ou contre des adversaires.", _preparer.bind(&"duo"))
	_entree("1V1 AMICAL", "Un duel contre quelqu'un d'autre : par Internet ou sur le même réseau. Rien ne compte.", _preparer.bind(&"amical"))
	_entree("1V1 CLASSÉ", "Un duel contre un inconnu de votre niveau. Chaque match déplace votre rang.", _preparer.bind(&"competitif"))
	_entree("HISTORIQUE", _dit_historique, ouvrir.bind(&"historique")); _entree("OPTIONS", "Touches, visée, image, son, confort.", ouvrir.bind(&"options")); _espace(10); _entree("QUITTER", "", p.quitter)

func _preparer(e: StringName) -> void: Jeu.joueurs = 2 if e == &"duo" else 1; Reseau.avis = ""; Jeu.touches(); p.choisir(Jeu.classe); ouvrir(e)

func _noms() -> Array: return Donnees.ORDRE.map(func(c: StringName) -> String: return Donnees.CLASSES[c].nom)

## `fiche` : raconter la classe à droite. Au salon, la droite est prise par l'adresse et les joueurs.
func _l_classe(j := 0, t := "CLASSE", fiche := true) -> Ligne:
	return _ligne(t, _noms(), Donnees.ORDRE.find(Jeu.classe_de(j)), func(k: int) -> void: p.choisir(Donnees.ORDRE[k], j); _raconter("", _fiche.bind(j)), _fiche.bind(j) if fiche else null)

func _l_carte() -> Ligne:
	var l := _ligne("CARTE", Cartes.ORDRE.map(func(c: StringName) -> String: return Cartes.def(c).nom), Cartes.ORDRE.find(Jeu.carte_id), func(k: int) -> void: Jeu.carte_id = Cartes.ORDRE[k]; _raconter("", _fiche_carte), _fiche_carte)
	l.ouvre = true; l.validee.connect(ouvrir.bind(&"cartes")); return l

func _l_vue(j: int, t: String) -> void:
	_ligne(t, ["Par les yeux", "De dessus"], int(Jeu.vue_dessus2 if j else Jeu.vue_dessus), func(k: int) -> void: Jeu.set("vue_dessus2" if j else "vue_dessus", k == 1), "Vous changez de vue à tout moment pendant la partie (%s). Vue de dessus, vous ne voyez que ce que les yeux du personnage voient." % Jeu.nom_de(Jeu.liaison("vue", "clavier2" if j else "clavier1")))

func _e_solo() -> void:
	_l_classe(); _l_carte(); _ligne("ADVERSAIRES", range(1, 8), Jeu.adversaires - 1, func(k: int) -> void: Jeu.adversaires = k + 1, _fiche_carte); _l_niveau(); _l_vue(0, "VUE DE DÉPART"); _espace(12); _entree("ENTRER DANS LE NOIR", _fiche.bind(0), p.commencer, true)

func _l_niveau() -> void: _ligne("NIVEAU", Donnees.DIFFICULTES.map(func(x: Dictionary) -> String: return x.nom), Jeu.difficulte, func(k: int) -> void: Jeu.difficulte = k, "Recrue hésite et tire à côté. Vétéran entend tout, éteint sa torche et attend. Aucun ne triche : ils ne voient que ce qui est éclairé.")

func _e_duo() -> void:
	_l_classe(0, "CLASSE, JOUEUR 1"); _l_classe(1, "CLASSE, JOUEUR 2"); _l_carte(); _ligne("ADVERSAIRES", ["Aucun : duel"] + range(1, 7), Jeu.bots_duo, func(k: int) -> void: Jeu.bots_duo = k, "Sans adversaire, vous jouez l'un contre l'autre. Avec, c'est chacun pour soi."); _l_niveau(); _l_vue(0, "VUE, JOUEUR 1"); _l_vue(1, "VUE, JOUEUR 2"); _espace(12)
	_entree("ENTRER DANS LE NOIR", _commandes_duo, p.commencer, true)

func _commandes_duo() -> void:
	for j in 2:
		var pad := Jeu.manette(j) >= 0; _d.add_child(_lab("JOUEUR %d" % (j + 1), 26, BLEU if j else AMBRE, gras)); _d.add_child(_para(Jeu.commandes(j, pad and (j == 1 or Input.get_connected_joypads().size() > 1)), 21))

func _fiche(j: int) -> void:
	var d := Donnees.classe(Jeu.classe_de(j)); _d.add_child(_lab(str(d.nom).to_upper(), 46, BLEU if j else AMBRE, gras)); _d.add_child(_para(d.phrase, 26, CLAIR)); _d.add_child(_para("%s   ·   %d points de vie   ·   torche %d m" % [Donnees.arme(d.arme).nom, d.pv, d.torche.portee], 22)); _d.add_child(_para("%s.   Faiblesse : %s." % [d.atouts, str(d.faille).left(1).to_lower() + str(d.faille).substr(1)], 22))

func _fiche_carte(quelle: Variant = null) -> void:
	var id: StringName = quelle if quelle is StringName else Jeu.carte_id; var c := Cartes.def(id); var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 28); _d.add_child(h); var pl := Plan.new(id); pl.custom_minimum_size = Vector2(250, 220); h.add_child(pl)
	var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.alignment = BoxContainer.ALIGNMENT_END; h.add_child(v); v.add_child(_lab(str(c.nom).to_upper(), 46, AMBRE, gras)); v.add_child(_para(c.phrase, 25, CLAIR)); v.add_child(_para("%s   ·   %s" % [c.taille, c.conseil], 22))

## La galerie : toutes les cartes, vues de haut.
func _dessiner_cartes() -> void:
	_cadre(&"cartes"); var en_salon := &"salon" in pile; var ici: StringName = Reseau.carte_id if en_salon else Jeu.carte_id; _g.queue_free(); _d.queue_free(); _g = null
	var gr := GridContainer.new(); gr.columns = 4; gr.add_theme_constant_override("h_separation", 14); gr.add_theme_constant_override("v_separation", 14); gr.position = Vector2(72, 168); _page.add_child(gr); var large := (get_viewport().get_visible_rect().size.x - 144 - 42) / 4.0
	_d = VBoxContainer.new(); _d.position = Vector2(76, 740); _d.custom_minimum_size.x = 1100; _page.add_child(_d)
	for id in Cartes.ORDRE:
		var c := Cartes.def(id); var b := _bouton("", _prendre_carte.bind(id)); b.custom_minimum_size = Vector2(large, 268); gr.add_child(b); var pl := Plan.new(id); pl.set_anchors_preset(Control.PRESET_FULL_RECT); pl.offset_left = 18; pl.offset_right = -18; pl.offset_top = 16; pl.offset_bottom = -52; b.add_child(pl)
		var n := _lab(str(c.nom).to_upper() + ("   ●" if id == ici else ""), 26, AMBRE if id == ici else CLAIR, demi); n.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); n.position = Vector2(18, -44); b.add_child(n); b.set_meta("carte", id)
		b.focus_entered.connect(func() -> void:
			for x in _d.get_children(): x.queue_free()
			_d.add_child(_para(c.phrase, 26, CLAIR)); _d.add_child(_para("%s   ·   %s" % [c.taille, c.conseil], 21)))
		if id == ici: b.grab_focus()
	var r := _bouton("‹  RETOUR", retour); r.custom_minimum_size = Vector2(large, 268); gr.add_child(r)

func _prendre_carte(id: StringName) -> void:
	Jeu.carte_id = id; Jeu.sauver(); if &"salon" in pile: Reseau.choisir_carte(id)
	retour()

# --- en ligne ---------------------------------------------------------------
func _e_amical() -> void:
	var s := Reseau.sommeil(); var plus := "\n\n" + s if s != "" else ""
	_entree("CHERCHER UN ADVERSAIRE", "Le premier joueur disponible, n'importe où." + plus, _chercher.bind(false)); _entree("CRÉER UN SALON", "Vous recevez un code de six caractères à donner à votre adversaire." + plus, func() -> void: Reseau.heberger_epic())
	_entree("REJOINDRE AVEC UN CODE", "Le code affiché chez celui qui a créé le salon." + plus, ouvrir.bind(&"code")); _espace(8)
	_entree("HÉBERGER EN RÉSEAU LOCAL", "Pour deux machines sur la même box. Aucun compte, aucun serveur.", func() -> void: Reseau.heberger_local()); _entree("REJOINDRE EN RÉSEAU LOCAL", "L'adresse affichée chez l'hôte.", ouvrir.bind(&"adresse")); _espace(8)
	_g.add_child(_lab("VOTRE NOM EN LIGNE", 18, DOUX)); var c := _champ(Jeu.pseudo, Reseau.pseudo(), func(_t: String) -> void: Jeu.sauver()); c.max_length = RecoveryCode.NICKNAME_MAX; c.text_changed.connect(func(t: String) -> void: Jeu.pseudo = RecoveryCode.sanitize_nickname(t)); c.focus_exited.connect(Jeu.sauver)

func _chercher(classe: bool) -> void:
	if Reseau.chercher(classe): ouvrir(&"recherche")

func _e_recherche() -> void:
	var r := Reseau.recherche; _l_classe(); _espace(8); _g.add_child(_lab(r.state_label(), 26, AMBRE, demi)); _temps_l = _lab("0:00", 60, CLAIR, gras); _g.add_child(_temps_l); if Reseau.officiel: _g.add_child(_lab("Niveau cherché : %s" % r.range_label(), 20, DOUX))

func _e_code() -> void:
	var s := Saisie.new(self, LobbyCode.LENGTH); s.finie.connect(func(c: String) -> void: Reseau.rejoindre_epic(c)); _g.add_child(s); _espace(6); _entree("COLLER", "", func() -> void: s.ecrire(DisplayServer.clipboard_get())); _entree("REJOINDRE", Reseau.sommeil(), func() -> void: Reseau.rejoindre_epic(s.lire()), true)

func _e_adresse() -> void:
	var dit := "L'hôte choisit « Héberger en réseau local » et vous donne l'adresse affichée sur son écran."; var c := _champ(Jeu.adresse, "192.168.1.20", func(t: String) -> void: Reseau.rejoindre_local(t)); c.text_changed.connect(func(t: String) -> void: Jeu.adresse = t); _espace(6); _entree("REJOINDRE", dit, func() -> void: Jeu.sauver(); Reseau.rejoindre_local(c.text), true); _raconter("RÉSEAU LOCAL", dit)

func _e_salon() -> void:
	var r := Reseau
	if r.etat == r.Etat.CONNEXION: _g.add_child(_lab("Connexion…", 30, AMBRE, demi)); return
	var c := _l_classe(0, "CLASSE", false); c.f = func(k: int) -> void: p.choisir(Donnees.ORDRE[k]); r.choisir(Jeu.classe, r.pret())
	if r.hote: _entree("CARTE   :   " + str(Cartes.def(r.carte_id).nom).to_upper(), null, ouvrir.bind(&"cartes"))
	_espace(8); if r.complet(): _entree("ATTENDEZ, PAS PRÊT" if r.pret() else "PRÊT", null, func() -> void: r.choisir(Jeu.classe, not r.pret()), not r.pret())
	if r.voie == &"epic" and r.hote and r.code != "": _entree("COPIER LE CODE", null, func() -> void: DisplayServer.clipboard_set(r.code); _note.text = "Code copié.")
	# À droite : qui est là, où l'on joue, comment venir. Reste affiché quel que soit le choix à gauche.
	if r.hote and not r.complet():
		if r.voie == &"epic": _d.add_child(_lab("CODE DU SALON", 20, DOUX)); _d.add_child(_lab(r.code if r.code != "" else "Création…", 84, AMBRE, gras))
		else:
			var a := r.adresses(); _d.add_child(_lab("L'AUTRE JOUEUR REJOINT CETTE ADRESSE", 20, DOUX)); _d.add_child(_lab("\n".join(a) if not a.is_empty() else "Pas de réseau trouvé", 60, AMBRE, gras))
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 20); _d.add_child(h); var ids: Array = r.gens.keys(); ids.sort()
	for i in 2:
		var b := PanelContainer.new(); b.add_theme_stylebox_override("panel", _plat(Color(1, 1, 1, 0.06), 3 if i < ids.size() and r.gens[ids[i]].pret else 0, 18)); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(b); var v := VBoxContainer.new(); b.add_child(v)
		if i < ids.size():
			var g: Dictionary = r.gens[ids[i]]; v.add_child(_lab(g.nom, 34, AMBRE if ids[i] == multiplayer.get_unique_id() else BLEU, gras)); v.add_child(_lab(Donnees.classe(StringName(g.classe)).nom, 24)); v.add_child(_lab("PRÊT" if g.pret else "se prépare", 20, AMBRE if g.pret else DOUX, demi))
		else: v.add_child(_lab("En attente…", 34, DOUX, gras)); v.add_child(_lab(" ", 24)); v.add_child(_lab(" ", 20))
	if r.ping > 0: _d.add_child(_lab("Liaison : %d ms" % r.ping, 20, DOUX))
	_fiche_carte(r.carte_id)

func _e_competitif() -> void:
	var c := Reseau.classement
	_entree("CHERCHER UN MATCH", "Un adversaire de votre niveau. La recherche s'élargit avec le temps.\n\n" + (c.raison() if not c.pret() else ""), _chercher.bind(true), true); _entree("MON RANG", _dit_rang, func() -> void: c.relire()); _entree("LES DIX PREMIERS", _dit_top, func() -> void: c.relire()); _entree("PROFIL", "Votre nom, et le code qui permet de retrouver votre classement sur une autre machine.", ouvrir.bind(&"profil")); _entree("HISTORIQUE DES MATCHS", _dit_historique, ouvrir.bind(&"historique"))

func _dit_rang() -> void:
	var c := Reseau.classement; _d.add_child(_lab("MON RANG", 34, AMBRE, gras)); if not c.pret(): _d.add_child(_para(c.raison(), 25, CLAIR)); return
	if not c.classe_: _d.add_child(_para("Pas encore classé : jouez un premier match.", 25, CLAIR)); return
	_d.add_child(_lab(c.nom_palier if c.nom_palier != "" else "Classé", 64, CLAIR, gras)); _d.add_child(_lab("%d points   ·   %de" % [c.cote, c.rang], 28)); _d.add_child(_lab("%d victoires   ·   %d défaites   ·   %d nuls" % c.bilan, 24, DOUX)); if c.suivant != "": _d.add_child(_lab("Encore %d points avant %s" % [c.manque, c.suivant], 24, DOUX))

func _dit_top() -> void:
	var c := Reseau.classement; _d.add_child(_lab("LES DIX PREMIERS", 34, AMBRE, gras)); if not c.pret(): _d.add_child(_para(c.raison(), 25, CLAIR)); return
	if c.top.is_empty(): _d.add_child(_para("Personne n'est encore classé.", 25, CLAIR))
	for i in mini(10, c.top.size()):
		var q: Dictionary = c.top[i]; var t: Variant = q.get("tier"); _rangee([str(i + 1), str(q.get("nickname", "")), str(t.get("label", "")) if t is Dictionary else "", "%d" % int(q.get("rating", 0))], [50, 420, 220, 110], AMBRE if str(q.get("nickname", "")) == c.pseudo else CLAIR)

func _rangee(cases: Array, larges: Array, c: Color) -> void:
	var h := HBoxContainer.new(); _d.add_child(h)
	for i in cases.size():
		var l := _lab(cases[i], 23, c if i < 2 else Color(c, 0.6)); l.custom_minimum_size.x = larges[i]; l.clip_text = true; h.add_child(l)

func _e_profil() -> void:
	var c := Reseau.classement; if not c.pret(): _g.add_child(_para(c.raison(), 23, CLAIR)); return
	_g.add_child(_lab("NOM", 18, DOUX)); var n := _champ(c.pseudo, "", func(t: String) -> void: c.renommer(t)); n.max_length = RecoveryCode.NICKNAME_MAX; _entree("ENREGISTRER LE NOM", null, func() -> void: c.renommer(n.text)); _espace(12); _g.add_child(_lab("RETROUVER UN PROFIL", 18, DOUX)); var k := _champ("", "Code de récupération", func(t: String) -> void: c.rattacher(t)); _entree("RATTACHER CE PROFIL", null, func() -> void: c.rattacher(k.text))
	_d.add_child(_lab("VOTRE CODE DE RÉCUPÉRATION", 20, DOUX)); _d.add_child(_lab(RecoveryCode.format(c.code), 64, AMBRE, gras)); _d.add_child(_para("Gardez-le : il rend votre classement si vous changez de machine.", 23)); _entree("COPIER LE CODE", null, func() -> void: DisplayServer.clipboard_set(RecoveryCode.format(c.code)); _note.text = "Code copié."); if c.erreur != "": _note.text = c.erreur

func _e_historique() -> void: _dit_historique(); _g.add_child(_para("Les matchs joués sur cette machine, du plus récent au plus ancien.", 22))

func _dit_historique() -> void:
	var l := Carnet.lire(); if l.is_empty(): _d.add_child(_para("Aucun match terminé pour l'instant.", 25, CLAIR)); return
	var g := l.filter(func(m: Dictionary) -> bool: return m.gagne).size(); _d.add_child(_lab("%d match%s   ·   %d gagné%s" % [l.size(), "s" if l.size() > 1 else "", g, "s" if g > 1 else ""], 30, AMBRE, gras))
	for m: Dictionary in l.slice(0, 14 if pile[-1] == &"historique" else 7): _rangee(["%s  %d – %d" % ["Gagné" if m.gagne else "Perdu", int(m.moi), int(m.eux)], str(m.contre), "%s, %s" % [m.mode, Cartes.def(StringName(m.carte)).nom], str(m.date)], [160, 230, 260, 200], CLAIR if m.gagne else DOUX)

# --- options ----------------------------------------------------------------
func _e_options() -> void:
	_entree("TOUCHES", "Clavier, souris et manette. Chaque commande se change.", ouvrir.bind(&"controles")); _entree("VISÉE", "Vitesse de la souris et du stick, axe vertical.", ouvrir.bind(&"visee")); _entree("IMAGE", "Qualité, luminosité, plein écran, cadence.", ouvrir.bind(&"image")); _entree("SON", "Volumes.", ouvrir.bind(&"son")); _entree("CONFORT", "Vibrations, secousses, grain.", ouvrir.bind(&"confort"))

func _onglet(sens: int) -> void: Jeu.sauver(); pile[-1] = ONGLETS[posmod(ONGLETS.find(pile[-1]) + sens, ONGLETS.size())]; Sons.plat("clic", -10.0); dessiner()

func _e_controles() -> void:
	for a: Array in [["CLAVIER ET SOURIS", "clavier1"], ["CLAVIER DU JOUEUR 2", "clavier2"], ["MANETTE", "manette"]]:
		var b := _entree(a[0], _touches.bind(a[1]), _entrer_touches)
		if a[1] == _appareil: b.ready.connect(b.grab_focus)
	_espace(10); _entree("REMETTRE CES TOUCHES D'ORIGINE", null, func() -> void: Jeu.touches_par_defaut([_appareil]); dessiner())

func _entrer_touches() -> void:
	for x in _d.get_children():
		if x is Button and x.focus_mode == Control.FOCUS_ALL and not x.is_queued_for_deletion(): x.grab_focus(); return

func _touches(ap: String) -> void:
	_appareil = ap
	if ap == "manette":
		for f: Array in [["Se déplacer", "Stick gauche"], ["Viser", "Stick droit"]]: _d.add_child(_rang_touche(f[0], f[1], Callable()))
	for a: String in Jeu.ACTIONS:
		if Jeu.liaison(a, ap).is_empty(): continue
		_d.add_child(_rang_touche(Jeu.ACTIONS[a][0], Jeu.nom_de(Jeu.liaison(a, ap)), _attraper.bind(a, ap)))
	if ap == "manette": _d.add_child(_para("La torche a deux crans : effleurez la gâchette pour éclairer tant que vous la tenez, enfoncez-la pour la verrouiller. Le bouton des pas feutrés bascule.", 20))

func _rang_touche(nom: String, val: String, f: Callable) -> Control:
	var b := _bouton(nom, f if f.is_valid() else func() -> void: pass, false, 21); b.custom_minimum_size = Vector2(620, 0); b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; if not f.is_valid(): b.focus_mode = Control.FOCUS_NONE; b.modulate.a = 0.5
	var v := _lab(val.to_upper(), 21, AMBRE, demi); v.name = "Valeur"; v.set_anchors_preset(Control.PRESET_FULL_RECT); v.offset_right = -18; v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; v.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; b.add_child(v); return b

func _attraper(action: String, ap: String) -> void:
	var b := get_viewport().gui_get_focus_owner(); _capture = {action = action, ap = ap, rang = b.get_index(), depuis = Engine.get_process_frames()}; (b.get_node("Valeur") as Label).text = "APPUYEZ SUR UN BOUTON…" if ap == "manette" else "APPUYEZ SUR UNE TOUCHE…"

## La prochaine touche pressée devient la commande. Échap annule.
func _capter(e: InputEvent) -> void:
	var l: Array = []; var pad: bool = _capture.ap == "manette"
	if e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode == KEY_ESCAPE and _capture.action != "pause": l = ["non"]
		elif not pad: l = ["t", e.physical_keycode]
	elif e is InputEventMouseButton and e.pressed and _capture.ap == "clavier1": l = ["s", e.button_index]
	elif pad and e is InputEventJoypadButton and e.pressed: l = ["b", e.button_index]
	elif pad and e is InputEventJoypadMotion and e.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT] and e.axis_value > 0.6: l = ["g", e.axis]
	elif not (e is InputEventMouseButton or e is InputEventJoypadButton or e is InputEventKey): return
	get_viewport().set_input_as_handled(); if l.is_empty() or Engine.get_process_frames() - int(_capture.depuis) < 2: return
	var c := _capture; _capture = {}; if l[0] is String and l.size() == 2: Jeu.lier(c.action, c.ap, l)
	_raconter("", _touches.bind(c.ap)); await get_tree().process_frame; if _d and c.rang < _d.get_child_count() and _d.get_child(c.rang) is Button: _d.get_child(c.rang).grab_focus()

func _e_visee() -> void:
	_curseur("SOURIS", "sensibilite", 0.1, 3.0, "Vitesse de la visée à la souris, par les yeux."); _curseur("STICK DROIT", "sens_manette", 0.1, 3.0, "Vitesse de la visée à la manette, par les yeux."); _ligne("AXE VERTICAL", ["Normal", "Inversé"], int(Jeu.inverser_y), func(k: int) -> void: Jeu.inverser_y = k == 1, "Inversé : pousser vers le haut fait baisser les yeux.")

func _e_image() -> void:
	_ligne("QUALITÉ", ["Rapide", "Haute", "Maximale"], Jeu.qualite, func(k: int) -> void: Jeu.qualite = k; p.qualite(), "Rapide calcule moins de points et des ombres plus simples. Haute convient à la plupart des machines.")
	_curseur("LUMINOSITÉ", "luminosite", 0.6, 1.8, "Le jeu est fait pour être très noir. Montez seulement si, torche allumée, vous ne distinguez pas les murs.", func() -> void: p.env.tonemap_exposure = Jeu.luminosite)
	_ligne("AFFICHAGE", ["Fenêtre", "Plein écran"], int(Jeu.plein_ecran), func(k: int) -> void: Jeu.plein_ecran = k == 1; Jeu.afficher(), ""); _ligne("SYNCHRO VERTICALE", ["Non", "Oui"], int(Jeu.vsync), func(k: int) -> void: Jeu.vsync = k == 1; Jeu.afficher(), "Oui : l'image ne se déchire pas. Non : la visée répond un peu plus vite.")
	_ligne("IMAGES PAR SECONDE", CADENCES.map(func(x: int) -> String: return "Sans limite" if x == 0 else str(x)), CADENCES.find(Jeu.images_max), func(k: int) -> void: Jeu.images_max = CADENCES[k]; Jeu.afficher(), "Une limite fait moins chauffer la machine."); var c := _curseur("CHAMP DE VISION", "champ", 50.0, 85.0, "Par les yeux. Plus large : on voit plus de côtés, et tout paraît plus loin."); c.pas = 1.0; c.format = "%d°"; c.facteur = 1.0

func _e_son() -> void:
	for a: Array in [["GÉNÉRAL", "volume", ""], ["EFFETS", "vol_effets", "Pas, tirs, torches. C'est par eux que vous repérez les autres."], ["AMBIANCE", "vol_ambiance", "Le bâtiment, le vent."], ["INTERFACE", "vol_interface", "Menus, décompte, marque d'un coup au but."]]: _curseur(a[0], a[1], 0.0, 1.0, a[2], Jeu.sonner)

func _e_confort() -> void:
	for a: Array in [["VIBRATIONS", "vibrations", "Tirs, coups reçus, verrou de la torche."], ["SECOUSSE DE CAMÉRA", "secousse", "Quand une balle vous touche."], ["GRAIN DU NOIR", "grain", "Le bruit de l'œil quand il n'y a rien à voir."]]:
		var i := 0
		for k in 4:
			if absf(FORCES[k] - Jeu.get(a[1])) < 0.18: i = k
		_ligne(a[0], NIVEAUX, i, _forcer.bind(a[1]), a[2])

func _forcer(k: int, cle: String) -> void:
	Jeu.set(cle, FORCES[k]); if cle == "vibrations": Jeu.vibrer(0, 0.3, 0.7, 0.15)

# --- pause et fin -----------------------------------------------------------
func _e_pause() -> void:
	_entree("REPRENDRE", _dit_commandes, retour, true); _entree("OPTIONS", _dit_commandes, ouvrir.bind(&"options")); _entree("QUITTER LE MATCH", "En ligne, partir donne le match à l'autre." if Reseau.en_match else "Retour au menu. Le match est perdu.", _partir)
	if Reseau.en_match: _espace(8); _g.add_child(_para("La partie continue pendant que ce menu est ouvert.", 21, AMBRE))

func _dit_commandes() -> void:
	for j in p.joueurs.size():
		var pad := p.joueurs[j]._manette; if p.joueurs.size() > 1: _d.add_child(_lab("JOUEUR %d" % (j + 1), 26, BLEU if j else AMBRE, gras))
		for x in Jeu.commandes(j, pad).split("  ·  "): _d.add_child(_lab(x.left(1).to_upper() + x.substr(1), 23, DOUX))

func _partir() -> void: var ligne: bool = Reseau.en_match; Reseau.quitter(); p.menu(&"amical" if ligne else &"duo" if p.joueurs.size() == 2 else &"solo")

func _e_fin() -> void:
	var moi: Array = p.participants.filter(func(q: Dictionary) -> bool: return not q.bot and q.get("j", 0) == 0); var duo := p.joueurs.size() == 2; var gagne: bool = not duo and not moi.is_empty() and p.gagnant == moi[0].nom
	var t := _lab("VICTOIRE" if gagne else "DÉFAITE" if not duo else "%s GAGNE" % p.gagnant.to_upper(), 104, AMBRE if gagne or duo else CLAIR, gras); t.position = Vector2(72, 54); _page.add_child(t); _espace(30)
	if Reseau.en_match and not Reseau.officiel:
		var votes := Reseau.gens.values().filter(func(g: Dictionary) -> bool: return g.pret).size(); _entree("REVANCHE ACCEPTÉE, ON ATTEND L'AUTRE" if Reseau.pret() else "ACCEPTER LA REVANCHE" if votes else "REVANCHE", null, func() -> void: Reseau.choisir(Jeu.classe, not Reseau.pret()), not Reseau.pret()); _entree("RETOUR AU SALON", null, Reseau.revenir_au_salon); _entree("QUITTER", null, _partir)
	elif Reseau.en_match: _entree("CHERCHER UN AUTRE MATCH", null, func() -> void: Reseau.quitter(); p.menu(&"competitif"); _chercher(true), true); _entree("MENU", null, func() -> void: Reseau.quitter(); p.menu(&"competitif"))
	else: _entree("REJOUER", null, p.commencer, true); _entree("CHANGER LA PARTIE", null, func() -> void: p.menu(&"duo" if duo else &"solo")); _entree("MENU", null, p.menu)
	_d.add_child(_lab("%s   ·   %d MANCHES" % [str(p.carte.nom).to_upper(), p.manche], 22, DOUX)); var cl := p.participants.duplicate(); cl.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return p.scores[a.nom] > p.scores[b.nom])
	for q: Dictionary in cl: _rangee(["●".repeat(p.scores[q.nom]), q.nom, Donnees.classe(q.classe).nom], [90, 330, 220], p.couleur(q))

# --- entrées communes -------------------------------------------------------
func _input(e: InputEvent) -> void:
	if _page == null: return
	if not _capture.is_empty(): _capter(e); return
	if e is InputEventJoypadButton and e.pressed and pile[-1] in ONGLETS and e.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]: get_viewport().set_input_as_handled(); _onglet(1 if e.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1); return
	if e.is_action_pressed("ui_cancel") or (mode == &"pause" and e.is_action_pressed("pause")):
		var f := get_viewport().gui_get_focus_owner(); if e is InputEventJoypadButton and e.button_index == JOY_BUTTON_START:
			while pile.size() > 1: pile.pop_back()
		get_viewport().set_input_as_handled(); Sons.plat("clic", -12.0)
		if pile[-1] == &"controles" and f and f.get_parent() == _d: _viser_appareil()   # de la touche à la liste, puis de la liste au menu
		else: retour()

func _viser_appareil() -> void: _g.get_child(["clavier1", "clavier2", "manette"].find(_appareil)).grab_focus()
