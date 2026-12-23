extends Node
## État partagé : qui est en vie, où est la carte, et les réglages de l'utilisateur.

const FICHIER := "user://candela.cfg"

var acteurs: Array[Acteur] = []
var carte: Carte
var local: Acteur            ## l'acteur piloté par l'écran, ou null
var simulees: Array[int] = []  ## manettes fictives des tests
var bloque := false          ## un menu est ouvert par-dessus une partie en ligne, qui ne s'arrête pas
var en_jeu := false          ## vrai seulement pendant qu'une manche se joue

var vues: Array[Joueur] = [] ## les joueurs assis devant l'écran : un, ou deux en écran partagé

# --- réglages enregistrés (voir REGLAGES) ---
var joueurs := 1             ## 1, ou 2 en écran partagé
var classe: StringName = &"assaut"
var classe2: StringName = &"eclaireur"
var carte_id: StringName = Cartes.DEFAUT
var adversaires := 3
var bots_duo := 0            ## adversaires quand on joue à deux (0 = duel)
var difficulte := 1
var vue_dessus := false      ## dernière vue utilisée, conservée d'une manche à l'autre
var vue_dessus2 := false
var pseudo := ""
var adresse := "127.0.0.1"   ## dernière adresse rejointe en réseau local

var sensibilite := 1.0
var sens_manette := 1.0
var inverser_y := false
var vibrations := 1.0
var volume := 0.9
var vol_effets := 1.0
var vol_ambiance := 1.0
var vol_interface := 1.0
var qualite := 1             ## 0 basse, 1 haute, 2 maximale
var luminosite := 1.0
var plein_ecran := false
var vsync := true
var images_max := 0          ## 0 = sans limite
var champ := 62.0            ## champ de vision vertical, vue des yeux
var secousse := 1.0
var grain := 1.0

## Tout ce qui s'enregistre, et les bornes de ce qui est un nombre.
const REGLAGES := {
	"joueurs": [1, 2], "classe": [], "classe2": [], "carte_id": [], "adversaires": [1, 7], "bots_duo": [0, 6], "difficulte": [0, 2], "vue_dessus": [], "vue_dessus2": [], "pseudo": [], "adresse": [],
	"sensibilite": [0.1, 4.0], "sens_manette": [0.1, 4.0], "inverser_y": [], "vibrations": [0.0, 1.0], "volume": [0.0, 1.0], "vol_effets": [0.0, 1.0], "vol_ambiance": [0.0, 1.0], "vol_interface": [0.0, 1.0],
	"qualite": [0, 2], "luminosite": [0.6, 1.8], "plein_ecran": [], "vsync": [], "images_max": [0, 360], "champ": [50.0, 85.0], "secousse": [0.0, 1.0], "grain": [0.0, 1.0],
}

func _ready() -> void:
	charger(); touches(); _menus_manette(); afficher(); Input.joy_connection_changed.connect(func(_d: int, _c: bool) -> void: touches())

## Vrai pendant les tests et les photos : ils ne lisent ni n'écrivent les réglages et l'historique du joueur.
static func essai() -> bool:
	if DisplayServer.get_name() == "headless": return true
	for a in OS.get_cmdline_args():
		if a.begins_with("res://tests/"): return true
	return false

func sauver() -> void:
	if essai(): return
	var c := ConfigFile.new()
	for k: String in REGLAGES: c.set_value("jeu", k, get(k))
	for k: String in liaisons: c.set_value("touches", k, liaisons[k])
	c.save(FICHIER)

func charger() -> void:
	var c := ConfigFile.new()
	if not essai() and c.load(FICHIER) == OK:
		for k: String in REGLAGES:
			var v: Variant = c.get_value("jeu", k, get(k)); var b: Array = REGLAGES[k]; var t := typeof(get(k))
			if t in [TYPE_INT, TYPE_FLOAT] and not typeof(v) in [TYPE_INT, TYPE_FLOAT]: continue
			if not b.is_empty(): v = clampf(float(v), b[0], b[1])
			set(k, type_convert(v, t))
		if c.has_section("touches"):
			for k in c.get_section_keys("touches"):
				var v: Variant = c.get_value("touches", k)
				if v is Array and v.size() == 2: liaisons[k] = v
	if not Donnees.CLASSES.has(classe): classe = &"assaut"
	if not Donnees.CLASSES.has(classe2): classe2 = &"eclaireur"
	if not Cartes.TOUTES.has(carte_id): carte_id = Cartes.DEFAUT
	sonner()

func sonner() -> void:
	for b in [["Master", volume], ["Effets", vol_effets], ["Ambiance", vol_ambiance], ["Interface", vol_interface]]:
		var i := AudioServer.get_bus_index(b[0]); if i >= 0: AudioServer.set_bus_volume_db(i, linear_to_db(maxf(b[1], 0.0001))); AudioServer.set_bus_mute(i, b[1] <= 0.0)

## Fenêtre et cadence. Une fenêtre de test (sans tête ou imposée en ligne de commande) n'est pas touchée.
func afficher() -> void:
	if DisplayServer.get_name() == "headless": return
	Engine.max_fps = images_max; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	if OS.get_cmdline_args().has("--windowed"): return
	var m := DisplayServer.window_get_mode(); var plein := m in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
	if plein_ecran != plein: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if plein_ecran else DisplayServer.WINDOW_MODE_MAXIMIZED)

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

# --- commandes --------------------------------------------------------------
## Manette d'un joueur, ou -1. Seul : la première. À deux : la première va au joueur 2, qui n'a pas
## la souris ; avec deux manettes, la première est au joueur 1 et la seconde au joueur 2.
func manette(j: int) -> int:
	var m := simulees if not simulees.is_empty() else Input.get_connected_joypads()
	if joueurs == 1 or m.size() > 1: return m[j] if j < m.size() else -1
	return m[0] if j == 1 and not m.is_empty() else -1

func joueur_de(appareil: int) -> int:   ## à qui est cette manette ? -1 si à personne
	for j in joueurs:
		if manette(j) == appareil: return j
	return -1

## Une liaison est [genre, code] : "t" touche physique, "s" souris, "b" bouton, "g" gâchette de manette.
## action : [nom affiché, clavier-souris J1, clavier J2, manette]. Les touches sont physiques : ZQSD sur
## un clavier français, WASD ailleurs, sans réglage. La manette suit le jeu 2D : R2 tire, L2 éclaire à
## deux crans, Carré recharge, L3 accroupit en bascule, Rond passe, Options met en pause.
const ACTIONS := {
	"avancer": ["Avancer", ["t", KEY_W], ["t", KEY_UP], []], "reculer": ["Reculer", ["t", KEY_S], ["t", KEY_DOWN], []], "gauche": ["Gauche", ["t", KEY_A], ["t", KEY_LEFT], []], "droite": ["Droite", ["t", KEY_D], ["t", KEY_RIGHT], []],
	"tir": ["Tirer", ["s", MOUSE_BUTTON_LEFT], ["t", KEY_ENTER], ["g", JOY_AXIS_TRIGGER_RIGHT]],
	"torche": ["Torche", ["s", MOUSE_BUTTON_RIGHT], ["t", KEY_L], ["g", JOY_AXIS_TRIGGER_LEFT]],
	"recharger": ["Recharger", ["t", KEY_R], ["t", KEY_K], ["b", JOY_BUTTON_X]],
	"vue": ["Changer de vue", ["t", KEY_V], ["t", KEY_O], ["b", JOY_BUTTON_Y]],
	"sprint": ["Courir", ["t", KEY_SHIFT], ["t", KEY_P], ["b", JOY_BUTTON_LEFT_SHOULDER]],
	"accroupi": ["Pas feutrés", ["t", KEY_CTRL], ["t", KEY_J], ["b", JOY_BUTTON_LEFT_STICK]],
	"passer": ["Accélérer la fin", ["t", KEY_SPACE], [], ["b", JOY_BUTTON_B]],
	"pause": ["Pause", ["t", KEY_ESCAPE], [], ["b", JOY_BUTTON_START]],
}
## Touches de secours, tant qu'aucune autre action ne les prend.
const SECOURS := {"torche": ["t", KEY_F], "vue": ["t", KEY_TAB], "accroupi": ["t", KEY_C]}
var liaisons := {}           ## "action/clavier1|clavier2|manette" -> [genre, code], ce que le joueur a changé

func liaison(action: String, appareil: String) -> Array:
	var k := action + "/" + appareil
	if liaisons.has(k): return liaisons[k]
	return ACTIONS[action][{"clavier1": 1, "clavier2": 2, "manette": 3}[appareil]]

## Change une touche. Si une autre action l'avait, elles échangent : jamais deux actions sur une touche.
func lier(action: String, appareil: String, l: Array) -> void:
	var avant := liaison(action, appareil); var groupes: Array = ["manette"] if appareil == "manette" else ["clavier1", "clavier2"]
	for a: String in ACTIONS:
		for g: String in groupes:
			if [a, g] != [action, appareil] and liaison(a, g) == l: liaisons[a + "/" + g] = avant
	liaisons[action + "/" + appareil] = l; touches(); sauver()

func touches_par_defaut(appareils: Array) -> void:
	for k: String in liaisons.keys():
		if k.get_slice("/", 1) in appareils: liaisons.erase(k)
	touches(); sauver()

static func _evenement(l: Array, appareil := -1) -> InputEvent:
	match str(l[0]):
		"t": var e := InputEventKey.new(); e.physical_keycode = l[1]; e.device = -1; return e
		"s": var e := InputEventMouseButton.new(); e.button_index = l[1]; e.device = -1; return e
		"b": var e := InputEventJoypadButton.new(); e.button_index = l[1]; e.device = appareil; return e
		_: var e := InputEventJoypadMotion.new(); e.axis = l[1]; e.axis_value = 1.0; e.device = appareil; return e

## Remplit l'InputMap. Les actions du joueur 2 portent le suffixe « 2 ». Refait à chaque manette branchée.
## Le tir et la torche à la manette n'y sont pas : leur course compte, Joueur la lit avec course().
func touches() -> void:
	var duo := joueurs == 2; var prises := []
	for a: String in ACTIONS:
		prises.append(liaison(a, "clavier1"))
		if duo: prises.append(liaison(a, "clavier2"))
	for a: String in ACTIONS:
		for j in 2:
			var n := a + ("2" if j else "")
			if InputMap.has_action(n): InputMap.action_erase_events(n)
			else: InputMap.add_action(n, 0.2)
			var ls: Array = [liaison(a, "clavier2" if j else "clavier1")]
			if j == 0 and SECOURS.has(a) and not SECOURS[a] in prises: ls.append(SECOURS[a])
			if j == 0 and not duo and a in ["avancer", "reculer", "gauche", "droite"] and not ACTIONS[a][2] in prises: ls.append(ACTIONS[a][2])
			for l: Array in ls: if not l.is_empty(): InputMap.action_add_event(n, _evenement(l))
	for j in 2:
		var m := manette(j); if m < 0: continue
		var s := "2" if j else ""
		for a: String in ACTIONS:
			var l := liaison(a, "manette")
			if not l.is_empty() and not a in ["tir", "torche"]: InputMap.action_add_event(a + ("" if a in ["pause", "passer"] else s), _evenement(l, m))
		for p in [["gauche", JOY_AXIS_LEFT_X, -1.0], ["droite", JOY_AXIS_LEFT_X, 1.0], ["avancer", JOY_AXIS_LEFT_Y, -1.0], ["reculer", JOY_AXIS_LEFT_Y, 1.0]]:
			var e := InputEventJoypadMotion.new(); e.axis = p[1]; e.axis_value = p[2]; e.device = m; InputMap.action_add_event(p[0] + s, e)

## Course d'une commande de manette : 0 relâchée, 1 à fond. Un bouton n'a que les deux bouts.
func course(action: String, j: int) -> float:
	var m := manette(j); var l := liaison(action, "manette")
	if m < 0 or l.is_empty(): return 0.0
	return clampf(Input.get_joy_axis(m, l[1]), 0.0, 1.0) if l[0] == "g" else float(Input.is_joy_button_pressed(m, l[1]))

## Dans les menus, n'importe quelle manette navigue : croix directionnelle ou stick, Croix valide, Rond revient.
func _menus_manette() -> void:
	for a in ["ui_accept", "ui_cancel", "ui_up", "ui_down", "ui_left", "ui_right"]:
		for e in InputMap.action_get_events(a):
			if e is InputEventJoypadButton or e is InputEventJoypadMotion: InputMap.action_erase_event(a, e)
	for p in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B], ["ui_up", JOY_BUTTON_DPAD_UP], ["ui_down", JOY_BUTTON_DPAD_DOWN], ["ui_left", JOY_BUTTON_DPAD_LEFT], ["ui_right", JOY_BUTTON_DPAD_RIGHT]]: InputMap.action_add_event(p[0], _evenement(["b", p[1]]))
	for p in [["ui_left", JOY_AXIS_LEFT_X, -1.0], ["ui_right", JOY_AXIS_LEFT_X, 1.0], ["ui_up", JOY_AXIS_LEFT_Y, -1.0], ["ui_down", JOY_AXIS_LEFT_Y, 1.0]]:
		var e := InputEventJoypadMotion.new(); e.axis = p[1]; e.axis_value = p[2]; e.device = -1; InputMap.action_add_event(p[0], e)

func vibrer(j: int, faible: float, fort: float, duree: float) -> void:
	var m := manette(j); if m >= 0 and vibrations > 0.0: Input.start_joy_vibration(m, faible * vibrations, fort * vibrations, duree)

## Rappel des commandes d'un joueur, avec les touches de son clavier ou de sa manette.
func commandes(j: int, pad := false) -> String:
	var g := "manette" if pad else "clavier2" if j else "clavier1"; var n := func(a: String) -> String: return nom_de(liaison(a, g))
	var bouger: String = "sticks bouger et viser" if pad else "flèches avancer et tourner" if j and not liaisons.has("avancer/clavier2") else "%s%s%s%s bouger" % ["avancer", "gauche", "reculer", "droite"].map(n)
	return "  ·  ".join([bouger, n.call("tir") + " tirer", n.call("torche") + " torche", n.call("vue") + " vue", n.call("recharger") + " recharger", n.call("sprint") + " courir", n.call("accroupi") + " pas feutrés"])

## Nom d'une liaison telle qu'elle est gravée sur LE clavier ou la manette branchés.
func nom_de(l: Array) -> String:
	if l.is_empty(): return "—"
	match str(l[0]):
		"t": return {KEY_UP: "↑", KEY_DOWN: "↓", KEY_LEFT: "←", KEY_RIGHT: "→", KEY_SPACE: "Espace", KEY_ENTER: "Entrée", KEY_SHIFT: "Maj", KEY_CTRL: "Ctrl", KEY_ESCAPE: "Échap", KEY_TAB: "Tab"}.get(l[1], touche(l[1]))
		"s": return {MOUSE_BUTTON_LEFT: "Clic gauche", MOUSE_BUTTON_RIGHT: "Clic droit", MOUSE_BUTTON_MIDDLE: "Clic molette", MOUSE_BUTTON_WHEEL_UP: "Molette haut", MOUSE_BUTTON_WHEEL_DOWN: "Molette bas"}.get(l[1], "Souris %d" % l[1])
		"g": return "L2" if l[1] == JOY_AXIS_TRIGGER_LEFT else "R2"
		_: return {JOY_BUTTON_A: "Croix", JOY_BUTTON_B: "Rond", JOY_BUTTON_X: "Carré", JOY_BUTTON_Y: "Triangle", JOY_BUTTON_BACK: "Share", JOY_BUTTON_START: "Options", JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3", JOY_BUTTON_LEFT_SHOULDER: "L1", JOY_BUTTON_RIGHT_SHOULDER: "R1", JOY_BUTTON_DPAD_UP: "Croix haut", JOY_BUTTON_DPAD_DOWN: "Croix bas", JOY_BUTTON_DPAD_LEFT: "Croix gauche", JOY_BUTTON_DPAD_RIGHT: "Croix droite"}.get(l[1], "Bouton %d" % l[1])

func touche(k: int) -> String:
	if DisplayServer.get_name() == "headless": return OS.get_keycode_string(k as Key)
	return OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(k as Key))
