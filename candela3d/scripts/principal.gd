class_name Principal
extends Node3D
## Racine : monte le bâtiment, le menu, puis enchaîne les manches.
## Règle : chacun pour soi, une seule vie par manche, premier à trois manches.
## Quand ça traîne, le courant revient pièce par pièce : l'obscurité se réduit, pas la carte.

enum Phase { MENU, DECOMPTE, JEU, FIN_MANCHE, FIN_MATCH }
const MANCHES := 3
const NUIT := 70.0           ## secondes de noir complet
const ECART := 7.0           ## puis une pièce rallumée toutes les N secondes

var phase := Phase.MENU; var t := 0.0; var manche := 0; var scores := {}; var participants: Array[Dictionary] = []; var gagnant := ""; var _rallumees := 0
var carte: Carte; var joueur: Joueur; var joueurs: Array[Joueur] = []; var _cadres: CanvasLayer; var ui: Interface; var env: Environment; var _vitrine: Array[Acteur] = []; var _cam_menu: Camera3D; var _projos: Array[SpotLight3D] = []; var _decompte := 0
var sans_joueur := false     ## bancs d'essai : uniquement des bots

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_environnement(); carte = Carte.new(); carte.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(carte); carte.construire(); Jeu.carte = carte
	ui = Interface.new(); ui.p = self; add_child(ui); _installer(1); get_viewport().size_changed.connect(_cadrer)
	_cam_menu = Camera3D.new(); _cam_menu.fov = 38.0; _cam_menu.cull_mask = 1 | 2 | Corps.COUCHES_TETE | Corps.COUCHES; add_child(_cam_menu)
	for k: Array in [[Vector3(3.2, 3.1, 15.2), Vector3(7.0, 1.2, 18.4), Color(1.0, 0.70, 0.42), 11.0], [Vector3(11.5, 3.2, 19.8), Vector3(7.0, 1.3, 18.4), Color(0.45, 0.62, 1.0), 16.0], [Vector3(2.8, 3.2, 19.8), Vector3(7.0, 1.3, 18.4), Color(0.45, 0.62, 1.0), 12.0]]:
		var l := SpotLight3D.new(); l.spot_range = 12.0; l.spot_angle = 34.0; l.light_energy = k[3]; l.light_color = k[2]; l.shadow_enabled = true; l.light_volumetric_fog_energy = 0.12; l.visible = false; add_child(l); l.look_at_from_position(k[0], k[1]); _projos.append(l)
	qualite(); menu()

func _environnement() -> void:
	env = Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color.BLACK; env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.45, 0.6, 1.0); env.ambient_light_energy = 0.02; env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.glow_enabled = true; env.glow_intensity = 0.55; env.glow_bloom = 0.03; env.glow_hdr_threshold = 1.1
	env.volumetric_fog_enabled = true; env.volumetric_fog_density = 0.003; env.volumetric_fog_albedo = Color(0.82, 0.85, 0.9); env.volumetric_fog_anisotropy = 0.2; env.volumetric_fog_length = 34.0; env.volumetric_fog_ambient_inject = 0.0; env.volumetric_fog_temporal_reprojection_amount = 0.82
	var w := WorldEnvironment.new(); w.environment = env; add_child(w)

## Une vue par joueur. Seul, on dessine droit dans la fenêtre ; à deux, chacun a son SubViewport,
## sa caméra, son environnement (l'exposition est celle de SES yeux) et son HUD, sur le même monde.
func _installer(n: int) -> void:
	if joueurs.size() == n: return
	for j in joueurs: j.hud.queue_free(); j.queue_free()
	if _cadres: _cadres.queue_free(); _cadres = null
	joueurs.clear(); var racine := get_viewport(); racine.disable_3d = false; racine.audio_listener_enable_3d = true
	if n > 1: _cadres = CanvasLayer.new(); _cadres.layer = 0; add_child(_cadres); var f := ColorRect.new(); f.color = Color.BLACK; f.mouse_filter = Control.MOUSE_FILTER_IGNORE; f.set_anchors_preset(Control.PRESET_FULL_RECT); _cadres.add_child(f)
	for i in n:
		var j := Joueur.new(); j.index = i; j.env = env.duplicate(); j.env.volumetric_fog_density = 0.016; j.process_mode = Node.PROCESS_MODE_PAUSABLE; j.name = "Joueur%d" % (i + 1); var parent: Node = self
		if n > 1:
			var s := SubViewport.new(); s.audio_listener_enable_3d = true; s.gui_disable_input = true; s.size_2d_override_stretch = true; s.render_target_update_mode = SubViewport.UPDATE_ALWAYS; _cadres.add_child(s); parent = s
			var c := TextureRect.new(); c.texture = s.get_texture(); c.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.set_anchors_preset(Control.PRESET_FULL_RECT); c.anchor_left = float(i) / n; c.anchor_right = float(i + 1) / n
			c.offset_left = 1.5 * i; c.offset_right = -1.5 * (1 - i); _cadres.add_child(c); j.cadre = c
		j.hud = Hud.new(self, j); parent.add_child(j.hud); j.retine = j.hud.retine; parent.add_child(j); joueurs.append(j)
	joueur = joueurs[0]; Jeu.vues = joueurs; _cadrer(); qualite()

## Les vues partagées sont rendues aux pixels réels de l'écran, pas à la taille logique de l'interface.
func _cadrer() -> void:
	for j in joueurs:
		if j.cadre: var s: SubViewport = j.get_parent(); s.size = Vector2i((j.cadre.size * get_tree().root.get_screen_transform().get_scale()).max(Vector2(2, 2))); s.size_2d_override = Vector2i(j.cadre.size)

func qualite() -> void:
	_qualite_vue(get_viewport(), env)
	for j in joueurs: _qualite_vue(j.get_viewport(), j.env)

func _qualite_vue(v: Viewport, e: Environment) -> void:
	var q := Jeu.qualite; v.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR; v.scaling_3d_scale = [0.6, 0.85, 1.0][q]; e.ssao_enabled = q > 0; e.ssao_radius = 0.6; e.ssao_intensity = 2.2; e.ssao_light_affect = 0.25
	v.msaa_3d = Viewport.MSAA_2X if q == 2 else Viewport.MSAA_DISABLED; RenderingServer.environment_set_volumetric_fog_volume_size([64, 96, 160][q], [64, 96, 128][q]); v.positional_shadow_atlas_size = [2048, 4096, 8192][q]
	RenderingServer.positional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][q])

func _vider() -> void:
	for l in _projos: l.visible = false
	Jeu.en_jeu = false; Jeu.local = null; Jeu.acteurs.clear(); _vitrine.clear(); Engine.time_scale = 1.0
	for j in joueurs: j.a = null
	for n in get_tree().get_nodes_in_group("combattants"): n.remove_from_group("combattants"); n.queue_free()
	Effets.nettoyer(); Lumiere.eclairs.clear(); carte.eteindre()

func _acteur(nom: String, cl: StringName, pos: Vector3, ang: float) -> Acteur:
	var a := Acteur.new().preparer(nom, cl, pos, ang); a.name = nom.validate_node_name(); a.add_to_group("combattants"); a.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(a); Jeu.acteurs.append(a); return a

# --- menu : les quatre classes, dans le noir, celle qu'on choisit allume sa torche ------------
func menu() -> void:
	get_tree().paused = false; phase = Phase.MENU; _vider(); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; t = 0.0; _installer(1)
	for i in 4: _vitrine.append(_acteur("vitrine%d" % i, Donnees.ORDRE[i], Vector3(9.04 - i * 1.24, 0, 18.4), PI))
	_cam_menu.look_at_from_position(Vector3(7.18, 1.25, 14.0), Vector3(7.18, 0.72, 18.4)); _cam_menu.current = true; for l in _projos: l.visible = true
	for a in _vitrine: a.cmd.lacet = 0.0; a.lacet = 0.0
	env.ambient_light_energy = 0.02; env.tonemap_exposure = 1.2; ui.montrer_menu(); choisir(Jeu.classe)

func choisie(id: StringName) -> bool: return id == Jeu.classe or (Jeu.joueurs == 2 and id == Jeu.classe2)

func choisir(id: StringName, j := 0) -> void:
	if j: Jeu.classe2 = id
	else: Jeu.classe = id
	Jeu.sauver()
	for a in _vitrine:
		if a.torche != choisie(a.classe): a.basculer()

func couleur(q: Dictionary) -> Color: return Interface.DOUX if q.bot else Interface.BLEU if q.get("j", 0) else Interface.AMBRE

func commencer() -> void:
	Jeu.sauver(); participants.clear(); scores.clear(); manche = 0
	var humains := 0 if sans_joueur else Jeu.joueurs; _installer(maxi(humains, 1)); Jeu.touches()
	for j in humains: participants.append({nom = "Vous" if humains == 1 else "Joueur %d" % (j + 1), classe = Jeu.classe_de(j), bot = false, j = j})
	var noms := Donnees.INDICATIFS.duplicate(); noms.shuffle()
	for i in (Jeu.bots_duo if humains == 2 else Jeu.adversaires) + (1 if sans_joueur else 0): participants.append({nom = noms[i], classe = Donnees.ORDRE[(i + randi() % 2) % 4], bot = true})
	for q in participants: scores[q.nom] = 0
	nouvelle_manche()

func nouvelle_manche() -> void:
	_vider(); manche += 1; _rallumees = 0; gagnant = ""; var places := carte.apparitions(participants.size()); places.shuffle()
	for i in participants.size():
		var q := participants[i]; var v := Vector3(Carte.L / 2, 0, Carte.P / 2) - places[i]; var a := _acteur(q.nom, q.classe, places[i], atan2(-v.x, -v.z)); a.mort_de.connect(_mort)
		if q.bot: a.add_child(Bot.new(a, Donnees.DIFFICULTES[Jeu.difficulte]))
		else: joueurs[q.get("j", 0)].incarner(a)
	for j in joueurs: j.cam.current = true
	if joueurs.size() > 1: _cam_menu.current = false; get_viewport().disable_3d = true; get_viewport().audio_listener_enable_3d = false
	phase = Phase.DECOMPTE; t = 3.0; _decompte = 4; ui.montrer_jeu()

func _mort(v: Acteur, par: Acteur, zone: StringName) -> void:
	for j in joueurs: j.hud.annonce_mort(v, par, zone)

func _process(dt: float) -> void:
	if phase == Phase.MENU:
		t += dt / maxf(Engine.time_scale, 0.01)
		for a in _vitrine: a.cmd.lacet = 0.06 * sin(t * 0.5 + a.position.x) + (0.0 if not choisie(a.classe) else -0.12); a.cmd.tangage = -0.40 if choisie(a.classe) else -0.12; a.lacet = a.cmd.lacet; a.tangage = a.cmd.tangage
		return
	if get_tree().paused: return
	match phase:
		Phase.DECOMPTE:
			t -= dt
			if ceili(t) < _decompte and t > 0.0: _decompte = ceili(t); Sons.plat("compte", -12.0)
			if t <= 0.0: phase = Phase.JEU; t = 0.0; Jeu.en_jeu = true
		Phase.JEU:
			t += dt; var n := int((t - NUIT) / ECART) + 1 if t > NUIT else 0
			while _rallumees < mini(n, Carte.RALLUMAGE.size()): carte.rallumer(Carte.RALLUMAGE[_rallumees]); _rallumees += 1
			var v := Jeu.vivants()
			if v.size() <= 1 or t > NUIT + ECART * 11 + 60.0:
				gagnant = v[0].indicatif if v.size() == 1 else ""; Jeu.en_jeu = false; Engine.time_scale = 1.0
				if gagnant != "": scores[gagnant] += 1
				phase = Phase.FIN_MATCH if gagnant != "" and scores[gagnant] >= MANCHES else Phase.FIN_MANCHE; t = 5.0
				if phase == Phase.FIN_MATCH: ui.montrer_fin(); joueur._souris(); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			elif Jeu.local and Jeu.locaux().is_empty(): Engine.time_scale = 4.0 if Input.is_action_pressed("passer") else 1.0
		Phase.FIN_MANCHE:
			t -= dt
			if t <= 0.0: nouvelle_manche()

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("pause") and phase in [Phase.DECOMPTE, Phase.JEU, Phase.FIN_MANCHE]: pause(not get_tree().paused); return
	if not get_tree().paused:
		for j in joueurs: j.entree(e)

func pause(oui: bool) -> void:
	get_tree().paused = oui; ui.montrer_pause(oui); joueur._souris()

func _notification(n: int) -> void:
	if n == NOTIFICATION_APPLICATION_FOCUS_OUT and phase == Phase.JEU and not Jeu.locaux().is_empty() and not get_tree().paused and DisplayServer.get_name() != "headless" and not OS.has_feature("movie"): pause(true)
