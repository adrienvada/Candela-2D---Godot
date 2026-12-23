extends Node
## Prend des vues mises en scène : godot --path candela3d res://tests/photo.tscn -- <dossier> [noms…]
var p: Principal; var d := ""; var voulu: PackedStringArray
func im(n: int) -> void:
	for i in n: await get_tree().process_frame
func cliche(nom: String) -> void:
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s/%s.png" % [d, nom]); print(nom)
func act(cl: StringName, x: float, z: float, vx: float, vz: float, torche := false, acc := false) -> Acteur:
	var a := p._acteur("P%d" % Jeu.acteurs.size(), cl, Vector3(x, 0, z), atan2(-(vx - x), -(vz - z))); a.cmd.accroupi = acc; a.accroupi_f = 1.0 if acc else 0.0; a.torche = torche; return a
func scene(carte := &"depot") -> void: p._vider(); p.batir(carte); p._vider(); p.phase = Principal.Phase.JEU; p.t = 12.0; p.manche = 2; p.ui.montrer_jeu(); await im(2); Jeu.en_jeu = true; p.joueur.cam.current = true
func moi(a: Acteur, haut := false) -> void:
	Jeu.vue_dessus = haut; p.joueur.incarner(a); p.joueur._manette = true; p.joueur._stick = Vector2(-sin(a.lacet), -cos(a.lacet)); a.accoutumance = 0.1 if a.torche else 0.9
func veut(n: String) -> bool: return voulu.is_empty() or n in voulu
func _ready() -> void:
	var args := OS.get_cmdline_user_args(); d = args[0]; voulu = args.slice(1); seed(3); Jeu.joueurs = 2 if "menu_duo" in voulu else 1
	p = load("res://principal.tscn").instantiate(); add_child(p); p.set_process(voulu.is_empty() or "menu" in voulu or "menu_duo" in voulu); p.participants = [{nom = "Vous", classe = &"assaut", bot = false}, {nom = "Lynx", classe = &"tireur", bot = true}]; p.scores = {"Vous": 1, "Lynx": 1}
	if veut("menu"): await im(24); await cliche("menu"); p.set_process(false)
	if "menu_duo" in voulu: await im(24); await cliche("menu_duo"); p.set_process(false)
	if veut("duo") or "duo_mort" in voulu:
		p.batir(&"depot"); p._installer(2); p.participants = [{nom = "Joueur 1", classe = &"assaut", bot = false, j = 0}, {nom = "Joueur 2", classe = &"eclaireur", bot = false, j = 1}]; p.scores = {"Joueur 1": 1, "Joueur 2": 1}; await scene()
		var x := act(&"assaut", 5.0, 21.6, 16, 21.6, true); var y := act(&"eclaireur", 11.5, 21.9, 4, 21.4); act(&"breche", 24, 21.5, 14, 21.6); Jeu.vue_dessus = false; Jeu.vue_dessus2 = true
		for j in 2: var q: Joueur = p.joueurs[j]; q.incarner([x, y][j]); q._manette = true; q._stick = Vector2(-sin(q.a.lacet), -cos(q.a.lacet)); q.cam.current = true
		p._cam_menu.current = false; get_viewport().disable_3d = true
		if "duo_mort" in voulu: y.subir(500, x, &"torse", Vector3.RIGHT)
		await im(18 if not "duo_mort" in voulu else 50); await cliche("duo" if not "duo_mort" in voulu else "duo_mort"); p._installer(1)
	if veut("fps_entrepot"):
		await scene(); moi(act(&"assaut", 11.8, 17.9, 11.9, 2, true)); act(&"tireur", 12.6, 9.2, 11.8, 17); await im(20); await cliche("fps_entrepot")
	if veut("fps_couloir"):
		await scene(); moi(act(&"eclaireur", 2.0, 21.6, 16, 21.6)); act(&"assaut", 11, 21.8, 4, 21.2, true); await im(24); await cliche("fps_couloir")
	if veut("fps_garage"):
		await scene(); moi(act(&"breche", 34.8, 11.2, 40, 4, true)); act(&"assaut", 38.2, 9.4, 44, 6); await im(20); await cliche("fps_garage")
	if veut("fps_noir"):
		await scene(); moi(act(&"tireur", 8.6, 17.6, 4.0, 14)); await im(20); await cliche("fps_noir")
	if veut("dessus"):
		await scene(); moi(act(&"assaut", 24.5, 11.6, 32, 11.4, true), true); act(&"breche", 30.2, 11.3, 24, 11.5); act(&"eclaireur", 23, 15.5, 26, 13); await im(30); await cliche("dessus")
	if veut("dessus_noir"):
		await scene(); moi(act(&"eclaireur", 11.8, 16, 11.8, 4), true); act(&"assaut", 12.5, 5.6, 6, 11, true); await im(30); await cliche("dessus_noir")
	if veut("tir"):
		await scene(); var a := act(&"assaut", 9, 21.6, 15, 21.6); moi(a); act(&"breche", 14.6, 21.9, 8, 21.4); await im(14); a._tirer(); await cliche("tir")
	if veut("mort"):
		await scene(); moi(act(&"breche", 30.0, 28.6, 36, 28.6, true)); var v := act(&"assaut", 33.4, 28.8, 30, 28.6, true); await im(6); v.subir(500, Jeu.local, &"torse", Vector3(1, 0, 0)); await im(26); await cliche("mort")
	if veut("rallume"):
		await scene(); moi(act(&"assaut", 9.0, 17.0, 11, 4)); p.t = 90.0; p._rallumees = 4; for s in [2, 8, 10, 0]: p.carte.rallumer(s)
		act(&"tireur", 13.0, 9.0, 9, 16); await im(26); await cliche("rallume")
	if veut("fin"):
		await scene(); moi(act(&"assaut", 24.5, 11.6, 32, 11.4, true)); await im(12); p.scores = {"Vous": 3, "Lynx": 1}; Jeu.en_jeu = false; p.ui.montrer_fin(); await im(12); await cliche("fin")
	if veut("pause"):
		await scene(); moi(act(&"assaut", 24.5, 11.6, 32, 11.4, true)); await im(12); p.ui.montrer_pause(true); await im(4); await cliche("pause")
	# --- la première carte, et les menus
	if veut("carre_noir"): await scene(&"carre"); moi(act(&"assaut", 4, 18, 14, 9)); await im(24); await cliche("carre_noir")
	if veut("carre_torche"): await scene(&"carre"); moi(act(&"assaut", 4, 18, 14, 9, true)); act(&"tireur", 12.5, 10.5, 4, 18); await im(24); await cliche("carre_torche")
	if veut("carre_vu"): await scene(&"carre"); moi(act(&"assaut", 4, 18, 18, 4)); act(&"breche", 16, 6.5, 5, 17, true); await im(24); await cliche("carre_vu")
	if veut("carre_dessus"): await scene(&"carre"); moi(act(&"assaut", 5, 16, 14, 9, true), true); act(&"tireur", 12.5, 10.5, 4, 18); await im(30); await cliche("carre_dessus")
	for e: StringName in [&"accueil", &"solo", &"duo", &"cartes", &"amical", &"code", &"adresse", &"salon", &"competitif", &"options", &"controles", &"image", &"son"]:
		if not veut("m_" + e): continue
		p.menu(); p.set_process(true)
		if e == &"salon": Reseau.heberger_local()
		elif e != &"accueil": p.ui.montrer_menu(&"solo" if e == &"cartes" else e)
		if e == &"cartes": p.ui.ouvrir(&"cartes")
		await im(12); await cliche("m_" + e)
		if e == &"salon": Reseau.quitter()
	get_tree().quit()
