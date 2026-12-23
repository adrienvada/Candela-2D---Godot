extends Node
## Vérifie les règles, sans fenêtre : godot --headless --path candela3d --fixed-fps 60 res://tests/tests.tscn
## Par morceaux, à lancer en même temps : … tests.tscn -- regles   ou   … tests.tscn -- match <carte>
var p: Principal; var ko := 0; var n := 0

func ok(c: bool, quoi: String) -> void:
	n += 1
	if not c: ko += 1; printerr("ÉCHEC  ", quoi)
	else: print("ok     ", quoi)

func pas(k := 2) -> void:
	for i in k: await get_tree().physics_frame

func acteur(cl: StringName, pos: Vector3, vers: Vector3) -> Acteur:
	var v := vers - pos; var a := p._acteur("T%d" % Jeu.acteurs.size(), cl, pos, atan2(-v.x, -v.z)); return a

func _ready() -> void:
	seed(5); Jeu.joueurs = 1; p = (load("res://principal.tscn") as PackedScene).instantiate(); add_child(p); await pas(5); var args := OS.get_cmdline_user_args()
	if args.is_empty() or args[0] == "regles": await regles()
	if args.is_empty() or args[0] == "match": await match_de_bots(StringName(args[1]) if args.size() > 1 else Cartes.DEFAUT)
	print("%d vérifications, %d échec(s)" % [n, ko]); get_tree().quit(1 if ko else 0)

func regles() -> void:
	# --- cartes
	for id in Cartes.ORDRE:
		p.batir(id); var k := p.carte; var ici := k.point_au_hasard(0); var bon := k.zones.size() == k.rallumage.size() and k.lampes.size() >= k.zones.size()
		for i in k.zones.size():
			for _e in 6: var v := k.point_au_hasard(i); if ici.distance_to(v) > 1.0 and k.chemin(ici, v).is_empty(): bon = false
		var pl := k.apparitions(8); var ecart := INF
		for i in 8:
			for j in i: ecart = minf(ecart, pl[i].distance_to(pl[j]))
		ok(bon and ecart > 2.0, "%s : tout s'atteint, huit départs à %.1f m au moins" % [k.nom, ecart])
	ok(Cartes.DEFAUT == &"carre" and Cartes.def(&"carre").decor.size() <= 6, "la première carte est un carré presque nu"); p.batir(&"carre"); await pas(); ok(is_equal_approx(p.carte.L, p.carte.P) and Lumiere.libre(Vector3(2, 1.6, 11), Vector3(20, 1.6, 11)), "la vue la traverse")
	p.batir(&"depot"); await pas(); var c := p.carte
	var ref := c.point_au_hasard(7); var tout := true
	for i in c.salles.size():
		for k in 6:
			if c.chemin(ref, c.point_au_hasard(i)).is_empty() and c.salle_de(ref.x, ref.z) != i: tout = false; printerr("  inaccessible : ", c.salles[i].nom)
	ok(tout, "toutes les pièces communiquent")
	ok(c.apparitions(8).size() == 8, "huit départs possibles")
	ok(Lumiere.libre(Vector3(21, 1.6, 11.5), Vector3(32, 1.6, 11.5)), "la vue porte dans le couloir nord")
	ok(not Lumiere.libre(Vector3(5, 1.6, 19), Vector3(12, 1.6, 21.5)), "un mur plein arrête la vue")
	ok(Lumiere.libre(Vector3(25, 1.6, 12), Vector3(25, 1.6, 14)), "une baie intérieure laisse passer la vue")
	# --- voir / être vu
	p._vider(); await pas(); Jeu.en_jeu = true
	var a := acteur(&"assaut", Vector3(3, 0, 21.5), Vector3(12, 0, 21.5)); var b := acteur(&"tireur", Vector3(12, 0, 21.5), Vector3(3, 0, 21.5)); await pas(10)
	ok(Lumiere.visibilite(b, a) < 0.05, "torche éteinte, à 9 m : invisible"); ok(a.expo < 0.12, "l'œil du HUD est fermé dans le noir")
	a.cmd.torche = true; await pas(20)
	ok(a.torche, "la torche s'allume"); ok(Lumiere.visibilite(a, b) > 0.4, "je vois ce que ma torche éclaire"); ok(Lumiere.visibilite(b, a) > 0.6, "ma torche me rend visible"); ok(a.expo > 0.9, "l'œil du HUD s'ouvre"); ok(b.eblouissement > 0.3, "une torche de face éblouit")
	ok(a.accoutumance < 0.2, "ma propre lumière me fait perdre l'accoutumance au noir")
	a.cmd.torche = true; await pas(20); ok(Lumiere.visibilite(b, a) < 0.05, "torche éteinte : de nouveau invisible")
	var acc := a.accoutumance; await pas(120); ok(a.accoutumance > acc + 0.15, "les yeux se refont au noir")
	# --- tir
	var pv := b.pv; a.cmd.tangage = -0.05; a.cmd.tir = true; await pas(9); a.cmd.tir = false
	ok(b.pv < pv, "une rafale touche à 9 m (%d -> %d PV)" % [pv, b.pv]); ok(a.munitions < 30, "les munitions baissent")
	a.cmd.recharger = true; await pas(150); ok(a.munitions == 30, "le rechargement remplit l'arme")
	b.cmd.tir = true; await pas(3); b.cmd.tir = false; ok(a.pv < 20.0, "le fusil à verrou est quasi mortel (%d PV)" % a.pv)
	b.subir(500, a, &"torse", Vector3.RIGHT); await pas(90); ok(not b.vivant and b.corps.mort, "un mort tombe")
	ok(b.corps.os_monde("tete").y < 0.7, "le corps est au sol (tête à %.2f m)" % b.corps.os_monde("tete").y)
	var murs := Vector3(20.6, 0, 11.5); var d := acteur(&"breche", murs, Vector3(26, 0, 11.5)); d.cmd.dir = Vector2(0, -1); await pas(90); ok(d.global_position.z > 10.4, "on ne traverse pas les murs"); d.cmd.dir = Vector2.ZERO
	# --- courant
	c.rallumer(3); await pas(60); ok(d.expo > 0.4, "sous une lampe rallumée, on est exposé (%.2f)" % d.expo)
	# --- vue du dessus
	p._vider(); await pas(); Jeu.vue_dessus = false; var j := acteur(&"assaut", Vector3(5, 0, 21.5), Vector3(20, 0, 21.5)); p.joueur.incarner(j); await pas(5)
	ok(p.joueur.cam.global_position.y < 2.0, "caméra à hauteur d'yeux"); p.joueur.basculer_vue(); await pas(45); ok(p.joueur.cam.global_position.y > 12.0, "bascule en vue du dessus"); ok(p.joueur._masque.visible, "le masque du regard est actif")
	await manette(j)

func match_de_bots(id: StringName) -> void:
	Jeu.carte_id = id
	p.sans_joueur = true; Jeu.adversaires = 5 if id == &"depot" else 3; Jeu.difficulte = 2; p.commencer(); var t := 0; var tirs := {n = 0}; Sons.bruit.connect(func(_q: Vector3, r: float, _x: Acteur) -> void: if r == 40.0 or r == 45.0 or r == 55.0 or r == 8.0: tirs.n += 1)
	var m := 0
	while p.phase != Principal.Phase.FIN_MATCH and t < 60 * 60 * 14:
		await get_tree().physics_frame; t += 1
		if p.phase == Principal.Phase.FIN_MANCHE and p.manche != m: m = p.manche; print("       manche %d : %s en %d s" % [m, p.gagnant, _dur])
		_dur = int(p.t) if p.phase == Principal.Phase.JEU else _dur
	ok(p.phase == Principal.Phase.FIN_MATCH, "un match de bots va jusqu'au bout (%d manches, %s)" % [p.manche, p.gagnant]); ok(tirs.n > 10, "les bots se battent (%d tirs)" % tirs.n)
var _dur := 0

func bouton(b: JoyButton, bas: bool) -> void: var e := InputEventJoypadButton.new(); e.device = 0; e.button_index = b; e.pressed = bas; Input.parse_input_event(e); await pas(3)
func axe(a: JoyAxis, v: float) -> void: var e := InputEventJoypadMotion.new(); e.device = 0; e.axis = a; e.axis_value = v; Input.parse_input_event(e); await pas(3)

## La manette de Candela 2D, bouton par bouton.
func manette(a: Acteur) -> void:
	Jeu.en_jeu = true; Jeu.simulees = [0]; Jeu.touches(); if p.joueur.dessus: p.joueur.basculer_vue()
	await axe(JOY_AXIS_TRIGGER_LEFT, 0.4); ok(a.torche, "L2 effleurée : la torche éclaire"); await axe(JOY_AXIS_TRIGGER_LEFT, 0.0); ok(not a.torche, "relâchée : elle s'éteint")
	await axe(JOY_AXIS_TRIGGER_LEFT, 1.0); await axe(JOY_AXIS_TRIGGER_LEFT, 0.0); ok(a.torche, "L2 à fond : la torche reste allumée"); await axe(JOY_AXIS_TRIGGER_LEFT, 1.0); ok(a.torche, "encore à fond : elle tient tant qu'on appuie"); await axe(JOY_AXIS_TRIGGER_LEFT, 0.0); ok(not a.torche, "puis s'éteint")
	var m := a.munitions; await axe(JOY_AXIS_TRIGGER_RIGHT, 0.4); ok(a.munitions == m, "R2 effleurée ne tire pas"); await axe(JOY_AXIS_TRIGGER_RIGHT, 0.8); ok(a.munitions < m, "R2 tire"); await axe(JOY_AXIS_TRIGGER_RIGHT, 0.3); ok(p.joueur._tenu, "un doigt qui tremble ne lâche pas la détente"); await axe(JOY_AXIS_TRIGGER_RIGHT, 0.0); ok(not p.joueur._tenu, "relâchée")
	await bouton(JOY_BUTTON_X, true); await bouton(JOY_BUTTON_X, false); ok(a.recharge_t >= 0.0, "Carré recharge")
	await bouton(JOY_BUTTON_LEFT_STICK, true); await bouton(JOY_BUTTON_LEFT_STICK, false); await pas(15); ok(a.accroupi_f > 0.9, "L3 accroupit"); await bouton(JOY_BUTTON_LEFT_STICK, true); await bouton(JOY_BUTTON_LEFT_STICK, false); await pas(15); ok(a.accroupi_f < 0.1, "L3 relève")
	await bouton(JOY_BUTTON_Y, true); await bouton(JOY_BUTTON_Y, false); ok(p.joueur.dessus, "Triangle change de vue"); await bouton(JOY_BUTTON_Y, true); await bouton(JOY_BUTTON_Y, false)
	var y := p.joueur.yaw; await axe(JOY_AXIS_RIGHT_X, 1.0); await pas(20); await axe(JOY_AXIS_RIGHT_X, 0.0); ok(p.joueur.yaw < y - 0.4, "le stick droit vise")
	var o := a.global_position; await axe(JOY_AXIS_LEFT_Y, -1.0); await pas(30); await axe(JOY_AXIS_LEFT_Y, 0.0); ok(a.global_position.distance_to(o) > 0.8, "le stick gauche déplace")
	Jeu.lier("recharger", "manette", ["b", JOY_BUTTON_Y]); ok(Jeu.liaison("vue", "manette") == ["b", JOY_BUTTON_X], "réassigner un bouton pris échange les deux"); Jeu.touches_par_defaut(["manette"]); ok(Jeu.liaison("vue", "manette") == ["b", JOY_BUTTON_Y], "et se remet d'origine")
	Jeu.simulees = []; Jeu.touches()
