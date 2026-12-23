extends Node
## Un vrai duel en réseau entre deux jeux sur cette machine, liaison dégradée comprise. À lancer deux
## fois en même temps (tests/reseau.sh s'en charge, avec ou sans mauvaise liaison), SANS --fixed-fps (les deux doivent vivre à la même vitesse) :
##   … res://tests/reseau.tscn -- hote --port=7791        … res://tests/reseau.tscn -- client --port=7791
var p: Principal; var ko := 0; var moi := ""
func ok(c: bool, n: String) -> void:
	print(("ok     " if c else "ÉCHEC  ") + moi + " : " + n); if not c: ko += 1
func att(s: float) -> void: await get_tree().create_timer(s, true, false, true).timeout
func jusqua(f: Callable, s := 12.0) -> bool:
	var t := 0.0
	while t < s and not f.call(): await get_tree().process_frame; t += get_process_delta_time()
	return f.call()
func adverse() -> Acteur: return Jeu.acteurs[0] if Jeu.acteurs[1] == Jeu.local else Jeu.acteurs[1]
func fin() -> void: print("%s : %d échec(s)" % [moi, ko]); get_tree().quit(1 if ko else 0)

func _ready() -> void:
	moi = OS.get_cmdline_user_args()[0]; var hote := moi == "hote"; seed(4); Jeu.joueurs = 1; Jeu.pseudo = "Ada" if hote else "Ada"; Jeu.classe = &"assaut" if hote else &"tireur"; Jeu.vue_dessus = false; Jeu.carte_id = &"croisee" if not hote else &"carre"
	p = load("res://principal.tscn").instantiate(); add_child(p); await att(0.3); p.ui._preparer(&"amical")
	if hote: ok(Reseau.heberger_local(), "le salon s'ouvre")
	else: await att(1.0); Reseau.rejoindre_local(OS.get_cmdline_user_args()[2] if OS.get_cmdline_user_args().size() > 2 else "127.0.0.1"); ok(p.ui.pile[-1] == &"salon", "l'écran de connexion s'affiche")
	ok(await jusqua(func() -> bool: return Reseau.complet()), "les deux sont au salon"); await att(0.4); ok(p.ui.pile[-1] == &"salon" and Reseau.carte_id == &"carre", "la carte est celle de l'hôte"); ok(Reseau.gens.values()[0].nom != Reseau.gens.values()[1].nom, "deux noms différents : %s" % [Reseau.gens.values().map(func(g: Dictionary) -> String: return g.nom)])
	Reseau.choisir(Jeu.classe, true); ok(await jusqua(func() -> bool: return p.phase == Principal.Phase.JEU, 25.0), "la manche part quand les deux sont prêts"); ok(Jeu.acteurs.size() == 2 and p.carte.id == &"carre" and adverse().classe == (&"tireur" if hote else &"assaut"), "chacun a sa classe")
	# On les met face à face ; l'hôte place, la prédiction du client doit suivre
	if hote: Jeu.local._p1 = Vector3(8, 0, 11); Jeu.local.global_position = Vector3(8, 0, 11); adverse().poser(Vector3(14, 0, 11), Vector3.ZERO)
	await att(1.0); ok(Jeu.local.global_position.distance_to(Vector3(8 if hote else 14, 0, 11)) < 0.15, "l'hôte fait autorité sur les positions (%s)" % Jeu.local.global_position); p.joueur.yaw = -PI / 2 if hote else PI / 2; p.joueur.pitch = 0.0
	for bas in [true, false]:
		var e := InputEventAction.new(); e.action = "torche"; e.pressed = bas; Input.parse_input_event(e); await att(0.06)
	await att(0.6); ok(Jeu.local.torche and adverse().torche, "chaque torche s'allume chez les deux"); ok(adverse().global_position.distance_to(Vector3(14 if hote else 8, 0, 11)) < 0.2, "chacun voit l'autre où il est")
	# Le client court de côté : pas de correction visible, et l'hôte le voit au même endroit
	if not hote:
		var pire := 0.0; Input.action_press("droite"); var d := Jeu.local.global_position
		for i in 60: await get_tree().physics_frame; pire = maxf(pire, Jeu.local._ecart.length())
		Input.action_release("droite"); await att(0.7); ok(Jeu.local.global_position.distance_to(d) > 1.0, "le client avance de %.1f m" % Jeu.local.global_position.distance_to(d)); ok(pire < 0.12, "sans être rappelé en arrière (pire écart %.3f m)" % pire); Input.action_press("gauche"); await jusqua(func() -> bool: return Jeu.local.global_position.z >= 10.95 and absf(Jeu.local.global_position.z - 11.0) < 0.12, 3.0); Input.action_release("gauche"); await att(0.4)
	else: await att(3.6)
	# Le client tire : c'est l'hôte qui juge
	var pv := adverse().pv; var mien: float = Jeu.local.def.pv
	if not hote:
		var v := adverse().poitrine() - Jeu.local.yeux(); p.joueur.yaw = atan2(-v.x, -v.z); p.joueur.pitch = atan2(v.y, Vector2(v.x, v.z).length()); await att(0.2); var touche := [0]; Jeu.local.a_touche.connect(func(_c: Acteur, _z: StringName, _f: bool) -> void: touche[0] += 1); Input.action_press("tir"); await att(0.1); Input.action_release("tir"); var quand := Time.get_ticks_msec(); await jusqua(func() -> bool: return touche[0] > 0, 1.4); quand = Time.get_ticks_msec() - quand; await att(maxf(0.0, 0.6 - quand / 1000.0)); ok(touche[0] == 1 and adverse().pv < pv, "son tir touche (%d -> %d), su en %d ms" % [pv, adverse().pv, quand]); ok(Jeu.local.munitions == 4, "une balle de moins")
	else: await att(1.4); ok(Jeu.local.pv < mien, "l'hôte encaisse (%d -> %d)" % [mien, Jeu.local.pv]); ok(adverse().munitions == 4, "et compte la balle")
	await att(0.5)
	# L'hôte gagne trois manches
	if hote:
		for i in 3: await jusqua(func() -> bool: return p.phase == Principal.Phase.JEU, 15.0); await att(0.3); var c := adverse(); c.subir(500, Jeu.local, &"torse", Vector3.RIGHT); Reseau.dire_touche(Jeu.local, c, [500.0, &"torse", c.poitrine(), Vector3.RIGHT]); await att(0.3)
	ok(await jusqua(func() -> bool: return p.phase == Principal.Phase.FIN_MATCH, 25.0), "le match se termine"); await att(0.3); ok(p.scores[p.gagnant] == 3 and (p.gagnant == Jeu.local.indicatif) == hote, "même vainqueur des deux côtés : %s" % p.gagnant)
	ok(Reseau.ping >= 0 and p.ui.mode == &"fin", "l'écran de fin s'affiche"); Reseau.choisir(Jeu.classe, true); ok(await jusqua(func() -> bool: return p.phase == Principal.Phase.JEU, 15.0) and p.scores.values().max() == 0, "la revanche repart de zéro (phase %d, scores %s)" % [p.phase, p.scores])
	if not hote and OS.has_environment("BRUTAL"): await att(1.0); print("client : 0 échec(s), disparaît"); OS.kill(OS.get_process_id())   # plantage, câble arraché
	if not hote: await att(1.0); p.ui._partir(); await att(0.3); ok(p.phase == Principal.Phase.MENU and Reseau.etat == Reseau.Etat.HORS, "partir ramène au menu")
	else: ok(await jusqua(func() -> bool: return p.phase == Principal.Phase.MENU, 15.0) and Reseau.avis.contains("quitté"), "l'autre l'apprend : « %s »" % Reseau.avis)
	fin()
