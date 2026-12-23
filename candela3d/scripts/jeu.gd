extends Node
## État partagé : qui est en vie, où est la carte, et les réglages de l'utilisateur.

const FICHIER := "user://candela.cfg"

var acteurs: Array[Acteur] = []
var carte: Carte
var local: Acteur            ## l'acteur piloté par l'écran, ou null
var en_jeu := false          ## vrai seulement pendant qu'une manche se joue

var classe: StringName = &"assaut"
var adversaires := 5
var difficulte := 1
var sensibilite := 1.0
var volume := 0.9
var qualite := 1             ## 0 basse, 1 haute, 2 maximale
var vue_dessus := false      ## dernière vue utilisée, conservée d'une manche à l'autre

func _ready() -> void:
	charger(); _touches()

func sauver() -> void:
	var c := ConfigFile.new()
	for k in ["classe", "adversaires", "difficulte", "sensibilite", "volume", "qualite", "vue_dessus"]: c.set_value("jeu", k, get(k))
	c.save(FICHIER)

func charger() -> void:
	var c := ConfigFile.new()
	if c.load(FICHIER) == OK:
		classe = StringName(str(c.get_value("jeu", "classe", classe)))
		if not Donnees.CLASSES.has(classe): classe = &"assaut"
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

## Touches physiques : ZQSD sur un clavier français, WASD ailleurs, sans réglage.
func _touches() -> void:
	var t := {
		avancer = [KEY_W, KEY_UP], reculer = [KEY_S, KEY_DOWN], gauche = [KEY_A, KEY_LEFT], droite = [KEY_D, KEY_RIGHT],
		sprint = [KEY_SHIFT], accroupi = [KEY_CTRL, KEY_C], recharger = [KEY_R], torche = [KEY_F], vue = [KEY_V, KEY_TAB], pause = [KEY_ESCAPE], passer = [KEY_SPACE], tir = [],
	}
	for n: String in t:
		if not InputMap.has_action(n): InputMap.add_action(n, 0.3)
		for k: Key in t[n]:
			var e := InputEventKey.new(); e.physical_keycode = k; InputMap.action_add_event(n, e)
	for p in [["tir", MOUSE_BUTTON_LEFT], ["torche", MOUSE_BUTTON_RIGHT], ["vue", MOUSE_BUTTON_MIDDLE]]:
		var e := InputEventMouseButton.new(); e.button_index = p[1]; InputMap.action_add_event(p[0], e)
	for p in [["torche", JOY_BUTTON_LEFT_SHOULDER], ["recharger", JOY_BUTTON_X], ["vue", JOY_BUTTON_Y], ["accroupi", JOY_BUTTON_B], ["sprint", JOY_BUTTON_LEFT_STICK], ["pause", JOY_BUTTON_START], ["passer", JOY_BUTTON_A], ["tir", JOY_BUTTON_RIGHT_SHOULDER]]:
		var e := InputEventJoypadButton.new(); e.button_index = p[1]; InputMap.action_add_event(p[0], e)
	for p in [["gauche", JOY_AXIS_LEFT_X, -1.0], ["droite", JOY_AXIS_LEFT_X, 1.0], ["avancer", JOY_AXIS_LEFT_Y, -1.0], ["reculer", JOY_AXIS_LEFT_Y, 1.0], ["tir", JOY_AXIS_TRIGGER_RIGHT, 1.0], ["torche", JOY_AXIS_TRIGGER_LEFT, 1.0]]:
		var e := InputEventJoypadMotion.new(); e.axis = p[1]; e.axis_value = p[2]; InputMap.action_add_event(p[0], e)

## Nom de la touche telle qu'elle est gravée sur LE clavier branché.
func touche(k: Key) -> String:
	if DisplayServer.get_name() == "headless": return OS.get_keycode_string(k)
	return OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(k))
