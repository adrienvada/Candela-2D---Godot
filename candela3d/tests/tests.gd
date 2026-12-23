extends Node
## Vérifie les règles, sans fenêtre : godot --headless --path candela3d --fixed-fps 60 res://tests/tests.tscn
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
	seed(5); Jeu.joueurs = 1; p = (load("res://principal.tscn") as PackedScene).instantiate(); add_child(p); await pas(5)
	var c := p.carte
	# --- carte
	var ref := c.point_au_hasard(7); var tout := true
	for i in Carte.SALLES.size():
		for k in 6:
			if c.chemin(ref, c.point_au_hasard(i)).is_empty() and Carte.salle_de(ref.x, ref.z) != i: tout = false; printerr("  inaccessible : ", Carte.SALLES[i].nom)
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
	# --- match complet entre bots
	p.sans_joueur = true; Jeu.adversaires = 5; Jeu.difficulte = 2; p.commencer(); var t := 0; var tirs := {n = 0}; Sons.bruit.connect(func(_q: Vector3, r: float, _x: Acteur) -> void: if r == 40.0 or r == 45.0 or r == 55.0 or r == 8.0: tirs.n += 1)
	var m := 0
	while p.phase != Principal.Phase.FIN_MATCH and t < 60 * 60 * 14:
		await get_tree().physics_frame; t += 1
		if p.phase == Principal.Phase.FIN_MANCHE and p.manche != m: m = p.manche; print("       manche %d : %s en %d s" % [m, p.gagnant, _dur])
		_dur = int(p.t) if p.phase == Principal.Phase.JEU else _dur
	ok(p.phase == Principal.Phase.FIN_MATCH, "un match de bots va jusqu'au bout (%d manches, %s)" % [p.manche, p.gagnant]); ok(tirs.n > 10, "les bots se battent (%d tirs)" % tirs.n)
	print("%d vérifications, %d échec(s)" % [n, ko]); get_tree().quit(1 if ko else 0)
var _dur := 0
