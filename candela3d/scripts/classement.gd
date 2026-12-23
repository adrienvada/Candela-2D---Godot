class_name Classement
extends Node
## Le classement, tenu par Supabase. L'identité vient d'Epic : sans elle, rien ne part. Mêmes fonctions
## serveur que Candela 2D (identify, link, rename, report, standing) ; elles vérifient tout, ici on
## ne fait que demander. Configuration : supabase_config.gd, à copier depuis supabase_config.example.gd.

signal change
enum Etat { ABSENT, ATTENTE, PRET, ECHEC }
const CONFIG := "res://supabase_config.gd"

var etat := Etat.ABSENT; var erreur := ""; var pseudo := ""; var code := ""   ## code : pour retrouver ce profil sur une autre machine
var classe_ := false; var cote := 0; var rang := 0; var palier := 0; var nom_palier := ""; var suivant := ""; var manque := 0; var bilan := [0, 0, 0]
var top: Array = []; var _url := ""; var _cle := ""; var _http := HTTPRequest.new(); var _file: Array[Dictionary] = []; var _encours := {}

func _ready() -> void:
	_http.timeout = 20.0; _http.request_completed.connect(_recu); add_child(_http)
	if not ResourceLoader.exists(CONFIG) or DisplayServer.get_name() == "headless": return
	var c := (load(CONFIG) as GDScript).get_script_constant_map(); _url = str(c.get("PROJECT_URL", "")); _cle = str(c.get("PUBLISHABLE_KEY", ""))
	if _url != "" and _cle != "": etat = Etat.ATTENTE

func pret() -> bool: return etat == Etat.PRET

func raison() -> String:
	if Reseau.sommeil() != "": return "Le classement a besoin d'Epic pour savoir qui vous êtes. " + Reseau.sommeil()
	return {Etat.ABSENT: "Supabase est en sommeil : supabase_config.gd est absent.", Etat.ATTENTE: "Connexion au classement…", Etat.ECHEC: "Classement injoignable : %s" % erreur}.get(etat, "")

## Appelé par epic.gd quand la session est ouverte.
func identifier() -> void:
	if etat != Etat.ABSENT: _demander("identify", {})
func rattacher(c: String) -> void:
	var propre := RecoveryCode.sanitize(c)
	if RecoveryCode.is_valid(propre): _demander("link", {recovery_code = propre})
	else: erreur = "Un code de récupération fait %d caractères." % RecoveryCode.LENGTH; change.emit()
func renommer(n: String) -> void:
	if pret(): _demander("rename", {nickname = RecoveryCode.sanitize_nickname(n)})
func relire() -> void:
	if pret(): _demander("standing", {})
func rapporter(id: String, issue: String, d: Dictionary) -> void:
	if not pret() or id == "": return
	var q := d.duplicate(); q.match_id = id; q.outcome = issue; _demander("report", q)

func _demander(quoi: String, d: Dictionary) -> void: _file.append({quoi = quoi, d = d, essais = 0}); _suivre()

func _suivre() -> void:
	if not _encours.is_empty() or _file.is_empty(): return
	var jeton: String = Reseau.epic.jeton() if Reseau.epic else ""
	if jeton == "": _file.clear(); erreur = "Epic n'a pas délivré d'identité."; etat = Etat.ECHEC; change.emit(); return
	_encours = _file.pop_front(); var d: Dictionary = _encours.d.duplicate(); d.id_token = jeton
	if _http.request("%s/functions/v1/%s" % [_url, _encours.quoi], PackedStringArray(["Content-Type: application/json", "apikey: " + _cle, "Authorization: Bearer " + _cle]), HTTPClient.METHOD_POST, JSON.stringify(d)) != OK: _recu(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray())

func _recu(res: int, http: int, _h: PackedStringArray, corps: PackedByteArray) -> void:
	var q := _encours; _encours = {}; var v: Variant = JSON.parse_string(corps.get_string_from_utf8()) if not corps.is_empty() else null; var d: Dictionary = v if v is Dictionary else {}
	var ok := res == HTTPRequest.RESULT_SUCCESS and http == 200
	if not ok:
		erreur = str(d.get("message", "")) if d.has("raison") else "le serveur ne répond pas" if http == 0 else "réponse %d" % http
		if q.quoi == "identify": etat = Etat.ECHEC
		# Un résultat de match se représente tant que le serveur n'a pas dit non
		if q.quoi == "report" and (http == 0 or http >= 500) and q.essais < 2: q.essais += 1; await get_tree().create_timer(4.0).timeout; _file.push_front(q)
	else:
		erreur = ""
		match q.quoi:
			"standing": _lire(d)
			"report": _file.append({quoi = "standing", d = {}, essais = 0})
			_:
				var f: Variant = d.get("profile")
				if f is Dictionary and str(f.get("id", "")) != "":
					pseudo = str(f.get("nickname", "")); code = str(f.get("recovery_code", "")); etat = Etat.PRET; _file.append({quoi = "standing", d = {}, essais = 0})
				else:
					erreur = "réponse illisible"
					if q.quoi == "identify": etat = Etat.ECHEC
	change.emit(); _suivre()

func _lire(d: Dictionary) -> void:
	var t: Variant = d.get("top", []); top = t if t is Array else []; var s: Variant = d.get("standing"); classe_ = s is Dictionary
	if not classe_: return
	cote = int(s.get("rating", 0)); rang = int(s.get("rank", 0)); bilan = [int(s.get("wins", 0)), int(s.get("losses", 0)), int(s.get("draws", 0))]
	var p: Variant = s.get("tier")
	if p is Dictionary: nom_palier = str(p.get("label", "")); palier = int(p.get("tierIndex", 0)); var n: Variant = p.get("nextLabel"); suivant = str(n) if n != null else ""; var m: Variant = p.get("pointsToNext"); manque = ceili(float(m)) if m != null else 0
