extends Node
## Une partie comme un joueur la vit : boutons du menu et vraies entrées, de l'accueil à l'écran de fin.
var echecs := 0
func ok(c: bool, n: String) -> void:
	print(("ok     " if c else "ÉCHEC  ") + n); if not c: echecs += 1
func att(s: float) -> void: await get_tree().create_timer(s, true, false, true).timeout
func bouton(r: Node, t: String) -> Button:
	for b: Button in r.find_children("*", "Button", true, false):
		if b.text == t and b.is_visible_in_tree(): return b
	return null
func touche(n: String, duree := 0.1) -> void:
	for appui in [true, false]:
		var e := InputEventAction.new(); e.action = n; e.pressed = appui; Input.parse_input_event(e); await att(duree)
func pad(b: JoyButton) -> void:
	for bas in [true, false]: var e := InputEventJoypadButton.new(); e.device = 0; e.button_index = b; e.pressed = bas; Input.parse_input_event(e); await att(0.05)
func ici() -> String: var f := get_viewport().gui_get_focus_owner(); return f.titre if f is Ligne else f.text if f is Button else str(f)
func _ready() -> void:
	seed(5); Jeu.carte_id = &"cloitre"; Jeu.joueurs = 1; var p: Principal = load("res://principal.tscn").instantiate(); add_child(p); await att(0.5)
	Jeu.adversaires = 1; Jeu.difficulte = 0; Jeu.vue_dessus = false
	# Tout le menu à la manette, sans souris
	ok(ici() == "SOLO", "l'accueil s'ouvre sur SOLO"); await pad(JOY_BUTTON_DPAD_DOWN); await pad(JOY_BUTTON_DPAD_DOWN); ok(ici() == "1V1 AMICAL", "la croix descend"); await pad(JOY_BUTTON_A); ok(p.ui.pile[-1] == &"amical", "Croix entre"); await pad(JOY_BUTTON_B); ok(p.ui.pile[-1] == &"accueil" and ici() == "1V1 AMICAL", "Rond revient où l'on était")
	for e in [&"solo", &"duo", &"amical", &"competitif", &"historique", &"options", &"code", &"adresse", &"profil", &"controles", &"visee", &"image", &"son", &"confort", &"cartes"]:
		p.ui.ouvrir(e); await att(0.05); if p.ui._page == null or get_viewport().gui_get_focus_owner() == null: ok(false, "l'écran %s s'ouvre" % e)
		if e == &"controles": for i in 3: await pad(JOY_BUTTON_DPAD_DOWN)
		p.ui.retour(); await att(0.05)
	ok(p.ui.pile == [&"accueil"], "tous les écrans s'ouvrent et se referment")
	p.ui.ouvrir(&"options"); p.ui.ouvrir(&"visee"); await pad(JOY_BUTTON_RIGHT_SHOULDER); ok(p.ui.pile[-1] == &"image", "R1 passe à la page suivante"); await pad(JOY_BUTTON_LEFT_SHOULDER); await pad(JOY_BUTTON_LEFT_SHOULDER); ok(p.ui.pile[-1] == &"controles", "L1 à la précédente")
	p.ui._raconter("", p.ui._touches.bind("clavier1")); await att(0.05); p.ui._entrer_touches(); for i in 6: await pad(JOY_BUTTON_DPAD_DOWN)
	ok(ici() == "Recharger", "on atteint chaque touche"); await pad(JOY_BUTTON_A); var k := InputEventKey.new(); k.physical_keycode = KEY_G; k.pressed = true; Input.parse_input_event(k); await att(0.15); ok(Jeu.liaison("recharger", "clavier1") == ["t", KEY_G], "et on la change"); Jeu.touches_par_defaut(["clavier1"]); p.ui.montrer_menu()
	await pad(JOY_BUTTON_DPAD_UP); await pad(JOY_BUTTON_DPAD_UP); await pad(JOY_BUTTON_DPAD_UP); p.ui.ouvrir(&"solo"); await att(0.05); await pad(JOY_BUTTON_DPAD_DOWN); ok(ici() == "CARTE", "la carte se choisit dans SOLO"); await pad(JOY_BUTTON_DPAD_RIGHT); ok(Jeu.carte_id == &"croisee", "◀ ▶ changent la carte"); await pad(JOY_BUTTON_A); ok(p.ui.pile[-1] == &"cartes", "Croix ouvre toutes les cartes")
	for x: Button in p.ui._page.find_children("*", "Button", true, false): if x.get_meta("carte", &"") == &"carre": x.pressed.emit(); break
	await att(0.1); ok(Jeu.carte_id == &"carre" and p.ui.pile[-1] == &"solo", "on y prend le carré")
	var b := bouton(p, "ENTRER DANS LE NOIR"); ok(b != null, "le menu propose d'entrer"); if b == null: get_tree().quit(1); return
	b.pressed.emit(); await att(3.6); ok(p.phase == Principal.Phase.JEU and p.carte.id == &"carre", "la manche commence après le décompte")
	var a := Jeu.local; var t0 := a.torche; await touche("torche"); ok(a.torche != t0, "la touche torche bascule la lampe"); await touche("torche"); ok(a.torche == t0, "et la rebascule")
	var o := a.global_position; for d in ["avancer", "reculer", "gauche", "droite"]: await touche(d, 0.4)
	ok(a.global_position.distance_to(o) < 3.0 and a.vivant, "on se déplace"); o = a.global_position; await touche("avancer", 0.8); var m := a.global_position.distance_to(o); await touche("reculer", 0.8); ok(m > 0.5 or a.global_position.distance_to(o) > 0.5, "les pas portent")
	var n := a.munitions; await touche("tir"); ok(a.munitions < n, "le tir part"); await touche("vue"); await att(0.6); ok(p.joueur.dessus, "la vue bascule")
	await touche("pause"); ok(get_tree().paused, "Échap met en pause"); await touche("pause"); ok(not get_tree().paused, "et reprend"); p.pause(true); p.ui.ouvrir(&"options"); await att(0.05); await pad(JOY_BUTTON_B); ok(p.ui.pile == [&"pause"], "les options s'ouvrent aussi en pause"); await pad(JOY_BUTTON_B); ok(not get_tree().paused, "Rond ferme la pause")
	for i in 6:
		while p.phase != Principal.Phase.JEU and bouton(p, "MENU") == null and i < 90 and p.scores.values().max() < 3: await att(0.2)
		if p.scores.values().max() >= 3: break
		for x in Jeu.acteurs: if x != Jeu.local and x.vivant: x.subir(500, Jeu.local, &"torse", Vector3.RIGHT)
		await att(1.0)
	await att(6.0); ok(p.scores["Vous"] == 3, "trois manches gagnent le match"); var fin: Array = p.ui.find_children("*", "Button", true, false).filter(func(x: Button) -> bool: return x.is_visible_in_tree()).map(func(x: Button) -> String: return x.text)
	ok(not fin.is_empty(), "l'écran de fin a ses boutons : %s" % [fin])
	if DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().is_empty(): await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	print("%d échec(s)" % echecs); get_tree().quit(1 if echecs else 0)
