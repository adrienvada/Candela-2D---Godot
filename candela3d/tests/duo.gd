extends Node
## L'écran partagé, joué avec de vraies touches (pas de manette sous --headless) : chacun ses commandes,
## ses yeux et son écran. godot --headless --path candela3d --fixed-fps 60 res://tests/duo.tscn
var p: Principal; var ko := 0
func ok(c: bool, n: String) -> void:
	print(("ok     " if c else "ÉCHEC  ") + n); if not c: ko += 1
func att(s: float) -> void: await get_tree().create_timer(s, true, false, true).timeout
func envoyer(k: Key, bas: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.pressed = bas; Input.parse_input_event(e)
func touche(k: Key, duree := 0.1) -> void: envoyer(k, true); await att(duree); envoyer(k, false); await att(0.08)
func bouton(t: String) -> Button:
	for b: Button in p.find_children("*", "Button", true, false):
		if b.text == t and b.is_visible_in_tree() and not b.is_queued_for_deletion(): return b
	return null
func _ready() -> void:
	seed(7); Jeu.carte_id = &"depot"; Jeu.joueurs = 1; Jeu.vue_dessus = false; Jeu.vue_dessus2 = false; p = load("res://principal.tscn").instantiate(); add_child(p); await att(0.4)
	bouton("À DEUX SUR CET ÉCRAN").pressed.emit(); await att(0.3); ok(Jeu.joueurs == 2 and p.ui._g.find_children("*", "Ligne", true, false).filter(func(l: Ligne) -> bool: return l.titre.begins_with("CLASSE")).size() == 2, "le menu propose une classe à chacun")
	p.choisir(&"breche", 1); ok(Jeu.classe != Jeu.classe2, "les classes sont indépendantes")
	Jeu.bots_duo = 0; bouton("ENTRER DANS LE NOIR").pressed.emit(); await att(3.6)
	ok(p.joueurs.size() == 2 and Jeu.acteurs.size() == 2, "deux joueurs, sans adversaire : un duel")
	var j1 := p.joueurs[0]; var j2 := p.joueurs[1]; var a := j1.a; var b := j2.a; ok(a != b and b.classe == &"breche", "chacun pilote son personnage")
	ok(j1.get_viewport() != j2.get_viewport() and j1.get_world_3d() == j2.get_world_3d(), "deux vues sur un seul monde"); ok(j1.env != j2.env, "chacun a son exposition")
	ok(get_viewport().disable_3d, "la fenêtre ne dessine pas une troisième vue")
	await touche(KEY_F); ok(a.torche and not b.torche, "F n'allume que la torche du joueur 1"); await att(0.2); ok(a.accoutumance < b.accoutumance, "et n'éblouit que ses yeux")
	await touche(KEY_L); ok(b.torche and a.torche, "L n'allume que celle du joueur 2")
	var pa := a.global_position; var pb := b.global_position; await touche(KEY_UP, 0.6); await touche(KEY_DOWN, 0.3); ok(a.global_position.distance_to(pa) < 0.05 and b.global_position.distance_to(pb) > 0.3, "les flèches ne déplacent que le joueur 2")
	pb = b.global_position; await touche(KEY_W, 0.6); await touche(KEY_S, 0.3); ok(b.global_position.distance_to(pb) < 0.05 and a.global_position.distance_to(pa) > 0.3, "ZQSD que le joueur 1")
	var l := j2.yaw; var l1 := j1.yaw; await touche(KEY_LEFT, 0.4); ok(j2.yaw > l + 0.4 and is_equal_approx(l1, j1.yaw), "gauche tourne le joueur 2")
	var ma := a.munitions; var mb := b.munitions; await touche(KEY_ENTER); ok(b.munitions == mb - 1 and a.munitions == ma, "Entrée tire pour le joueur 2")
	await touche(KEY_O); await att(0.6); ok(j2.dessus and not j1.dessus and j2.cam.global_position.y > 12.0 and j1.cam.global_position.y < 2.0, "l'un voit du dessus pendant que l'autre voit par ses yeux")
	ok(j1.cam.cull_mask & j2.couche == 0 and j2.cam.cull_mask & j1.couche == 0, "le masque de l'un n'apparaît pas chez l'autre"); ok(a._halos.size() > 0 or b._halos.size() > 0, "chaque torche brille dans l'œil de l'autre")
	await touche(KEY_ESCAPE); ok(get_tree().paused, "pause"); await touche(KEY_L); ok(b.torche, "rien ne bouge en pause"); await touche(KEY_ESCAPE); ok(not get_tree().paused, "reprise")
	b.subir(500, a, &"torse", Vector3.RIGHT); await att(0.4); ok(p.scores["Joueur 1"] == 1, "la manche va au survivant")
	for i in 400:
		if p.phase == Principal.Phase.FIN_MATCH: break
		if p.phase == Principal.Phase.JEU: for x in Jeu.acteurs: if x != j1.a: x.subir(500, j1.a, &"torse", Vector3.RIGHT)
		await att(0.1)
	ok(p.phase == Principal.Phase.FIN_MATCH and p.gagnant == "Joueur 1", "le match a un vainqueur"); bouton("MENU").pressed.emit(); await att(0.3)
	ok(p.joueurs.size() == 1 and not get_viewport().disable_3d, "retour au menu en vue unique")
	bouton("SOLO").pressed.emit(); await att(0.3); bouton("ENTRER DANS LE NOIR").pressed.emit(); await att(3.5); ok(p.joueurs.size() == 1 and Jeu.local != null and p.joueur.cadre == null, "le jeu seul fonctionne toujours")
	pa = Jeu.local.global_position; await touche(KEY_UP, 0.5); await touche(KEY_DOWN, 0.2); ok(Jeu.local.global_position.distance_to(pa) > 0.2, "et y retrouve les flèches")
	print("%d échec(s)" % ko); get_tree().quit(1 if ko else 0)
