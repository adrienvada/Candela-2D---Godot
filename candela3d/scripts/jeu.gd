extends Node
## État partagé : qui est en vie, où est la carte, et les réglages de l'utilisateur.

const FICHIER := "user://candela.cfg"

var acteurs: Array[Acteur] = []
var carte: Carte
var local: Acteur            ## l'acteur piloté par l'écran, ou null
var en_jeu := false          ## vrai seulement pendant qu'une manche se joue

var vues: Array[Joueur] = [] ## les joueurs assis devant l'écran : un, ou deux en écran partagé

var joueurs := 1             ## 1, ou 2 en écran partagé
var classe: StringName = &"assaut"
var classe2: StringName = &"eclaireur"
var adversaires := 5
var bots_duo := 2            ## adversaires quand on joue à deux (0 = duel)
var difficulte := 1
var sensibilite := 1.0
var volume := 0.9
var qualite := 1             ## 0 basse, 1 haute, 2 maximale
var vue_dessus := false      ## dernière vue utilisée, conservée d'une manche à l'autre
var vue_dessus2 := false

func _ready() -> void:
	charger(); touches(); Input.joy_connection_changed.connect(func(_d: int, _c: bool) -> void: touches())

func sauver() -> void:
	if DisplayServer.get_name() == "headless": return   # les tests ne touchent pas aux réglages du joueur
	var c := ConfigFile.new()
	for k in ["joueurs", "classe", "classe2", "adversaires", "bots_duo", "difficulte", "sensibilite", "volume", "qualite", "vue_dessus", "vue_dessus2"]: c.set_value("jeu", k, get(k))
	c.save(FICHIER)

func charger() -> void:
	var c := ConfigFile.new()
	if c.load(FICHIER) == OK:
		classe = StringName(str(c.get_value("jeu", "classe", classe)))
		if not Donnees.CLASSES.has(classe): classe = &"assaut"
		classe2 = StringName(str(c.get_value("jeu", "classe2", classe2)))
		if not Donnees.CLASSES.has(classe2): classe2 = &"eclaireur"
		joueurs = clampi(int(c.get_value("jeu", "joueurs", joueurs)), 1, 2)
		bots_duo = clampi(int(c.get_value("jeu", "bots_duo", bots_duo)), 0, 6)
		vue_dessus2 = bool(c.get_value("jeu", "vue_dessus2", vue_dessus2))
		adversaires = clampi(int(c.get_value("jeu", "adversaires", adversaires)), 1, 7)
		difficulte = clampi(int(c.get_value("jeu", "difficulte", difficulte)), 0, 2)
		sensibilite = clampf(float(c.get_value("jeu", "sensibilite", sensibilite)), 0.1, 4.0)
		volume = clampf(float(c.get_value("jeu", "volume", volume)), 0.0, 1.0)
		qualite = clampi(int(c.get_value("jeu", "qualite", qualite)), 0, 2)
		vue_dessus = bool(c.get_value("jeu", "vue_dessus", vue_dessus))
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))

func vivants() -> Array[Acteur]:
	var r: Array[Acteur] = []
	for a in acteurs:
		if a.vivant: r.append(a)
	return r

func classe_de(j: int) -> StringName: return classe2 if j else classe

## Les acteurs encore en vie que pilote quelqu'un devant l'écran.
func locaux() -> Array[Acteur]:
	var r: Array[Acteur] = []
	for v in vues:
		if v.a and v.a.vivant: r.append(v.a)
	return r

## Manette d'un joueur, ou -1. Seul : la première. À deux : la première va au joueur 2,
## qui n'a pas la souris ; une seconde manette rend la première au joueur 1.
func manette(j: int) -> int:
	var m := Input.get_connected_joypads()
	if joueurs == 1 or m.size() > 1: return m[j] if j < m.size() else -1
	return m[0] if j == 1 and not m.is_empty() else -1

## Touches physiques : ZQSD sur un clavier français, WASD ailleurs, sans réglage.
## Les actions du joueur 2 portent le suffixe « 2 ». Refait à chaque manette branchée.
func touches() -> void:
	var duo := joueurs == 2
	var t := {
		avancer = [KEY_W], reculer = [KEY_S], gauche = [KEY_A], droite = [KEY_D],
		sprint = [KEY_SHIFT], accroupi = [KEY_CTRL, KEY_C], recharger = [KEY_R], torche = [KEY_F], vue = [KEY_V, KEY_TAB], pause = [KEY_ESCAPE], passer = [KEY_SPACE], tir = [],
		avancer2 = [KEY_UP], reculer2 = [KEY_DOWN], gauche2 = [KEY_LEFT], droite2 = [KEY_RIGHT], tir2 = [KEY_ENTER, KEY_KP_ENTER], torche2 = [KEY_L], vue2 = [KEY_O], recharger2 = [KEY_K], sprint2 = [KEY_P], accroupi2 = [KEY_J],
	}
	if not duo:
		for d in [["avancer", KEY_UP], ["reculer", KEY_DOWN], ["gauche", KEY_LEFT], ["droite", KEY_RIGHT]]: t[d[0]].append(d[1])
	for n: String in t:
		if InputMap.has_action(n): InputMap.action_erase_events(n)
		else: InputMap.add_action(n, 0.3)
		for k: Key in t[n]:
			var e := InputEventKey.new(); e.physical_keycode = k; e.device = -1; InputMap.action_add_event(n, e)
	for p in [["tir", MOUSE_BUTTON_LEFT], ["torche", MOUSE_BUTTON_RIGHT], ["vue", MOUSE_BUTTON_MIDDLE]]:
		var e := InputEventMouseButton.new(); e.button_index = p[1]; e.device = -1; InputMap.action_add_event(p[0], e)
	for j in 2:
		var m := manette(j)
		if m < 0: continue
		var s := "2" if j else ""
		for p in [["torche", JOY_BUTTON_LEFT_SHOULDER], ["recharger", JOY_BUTTON_X], ["vue", JOY_BUTTON_Y], ["accroupi", JOY_BUTTON_B], ["sprint", JOY_BUTTON_LEFT_STICK], ["pause", JOY_BUTTON_START], ["passer", JOY_BUTTON_A], ["tir", JOY_BUTTON_RIGHT_SHOULDER]]:
			var e := InputEventJoypadButton.new(); e.button_index = p[1]; e.device = m; InputMap.action_add_event(p[0] + ("" if p[0] in ["pause", "passer"] else s), e)
		for p in [["gauche", JOY_AXIS_LEFT_X, -1.0], ["droite", JOY_AXIS_LEFT_X, 1.0], ["avancer", JOY_AXIS_LEFT_Y, -1.0], ["reculer", JOY_AXIS_LEFT_Y, 1.0], ["tir", JOY_AXIS_TRIGGER_RIGHT, 1.0], ["torche", JOY_AXIS_TRIGGER_LEFT, 1.0]]:
			var e := InputEventJoypadMotion.new(); e.axis = p[1]; e.axis_value = p[2]; e.device = m; InputMap.action_add_event(p[0] + s, e)

## Rappel des commandes d'un joueur, avec les touches de son clavier ou sa manette.
func commandes(j: int) -> String:
	if j == 1:
		if manette(1) >= 0: return "Manette : sticks bouger et viser  ·  R2 tirer  ·  L2 torche  ·  Y vue  ·  X recharger"
		return "Flèches avancer et tourner  ·  Entrée tirer  ·  %s torche  ·  %s vue  ·  %s recharger  ·  %s courir  ·  %s pas feutrés" % [touche(KEY_L), touche(KEY_O), touche(KEY_K), touche(KEY_P), touche(KEY_J)]
	return "%s%s%s%s bouger  ·  clic gauche tirer  ·  clic droit ou %s torche  ·  %s vue  ·  %s recharger  ·  Maj courir  ·  Ctrl pas feutrés" % [touche(KEY_W), touche(KEY_A), touche(KEY_S), touche(KEY_D), touche(KEY_F), touche(KEY_V), touche(KEY_R)]

## Nom de la touche telle qu'elle est gravée sur LE clavier branché.
func touche(k: Key) -> String:
	if DisplayServer.get_name() == "headless": return OS.get_keycode_string(k)
	return OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(k))
