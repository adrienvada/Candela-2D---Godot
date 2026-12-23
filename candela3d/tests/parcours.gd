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
func _ready() -> void:
	seed(5); Jeu.joueurs = 1; var p: Principal = load("res://principal.tscn").instantiate(); add_child(p); await att(0.5)
	Jeu.adversaires = 1; Jeu.difficulte = 0; Jeu.vue_dessus = false
	var b := bouton(p, "ENTRER DANS LE NOIR"); ok(b != null, "le menu propose d'entrer"); if b == null: get_tree().quit(1); return
	b.pressed.emit(); await att(3.6); ok(p.phase == Principal.Phase.JEU, "la manche commence après le décompte")
	var a := Jeu.local; var t0 := a.torche; await touche("torche"); ok(a.torche != t0, "la touche torche bascule la lampe"); await touche("torche"); ok(a.torche == t0, "et la rebascule")
	var o := a.global_position; for d in ["avancer", "reculer", "gauche", "droite"]: await touche(d, 0.4)
	ok(a.global_position.distance_to(o) < 3.0 and a.vivant, "on se déplace"); o = a.global_position; await touche("avancer", 0.8); var m := a.global_position.distance_to(o); await touche("reculer", 0.8); ok(m > 0.5 or a.global_position.distance_to(o) > 0.5, "les pas portent")
	var n := a.munitions; await touche("tir"); ok(a.munitions < n, "le tir part"); await touche("vue"); await att(0.6); ok(p.joueur.dessus, "la vue bascule")
	await touche("pause"); ok(get_tree().paused, "Échap met en pause"); await touche("pause"); ok(not get_tree().paused, "et reprend")
	for i in 6:
		while p.phase != Principal.Phase.JEU and bouton(p, "MENU") == null and i < 90 and p.scores.values().max() < 3: await att(0.2)
		if p.scores.values().max() >= 3: break
		for x in Jeu.acteurs: if x != Jeu.local and x.vivant: x.subir(500, Jeu.local, &"torse", Vector3.RIGHT)
		await att(1.0)
	await att(6.0); ok(p.scores["Vous"] == 3, "trois manches gagnent le match"); var fin: Array = p.ui.find_children("*", "Button", true, false).filter(func(x: Button) -> bool: return x.is_visible_in_tree()).map(func(x: Button) -> String: return x.text)
	ok(not fin.is_empty(), "l'écran de fin a ses boutons : %s" % [fin])
	if DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().is_empty(): await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	print("%d échec(s)" % echecs); get_tree().quit(1 if echecs else 0)
