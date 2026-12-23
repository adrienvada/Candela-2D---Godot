extends Node
## Epic Online Services : salons à code, file d'attente, traversée des box Internet. C'est le code de
## Candela 2D (network_manager.gd), réduit à son rôle : fournir un pair réseau à Reseau, qui fait le reste.
##
## Ce fichier ne se charge QUE si le module d'Epic est installé (addons/epic-online-services-godot et ses
## autoloads) : Reseau._ready() s'en assure. Pour le réveiller, voir le README.
##
## Pièges déjà payés une fois : ne jamais détruire l'identifiant d'appareil (le joueur changerait
## d'identité à chaque lancement) ; ne jamais libérer un pair pendant son propre rappel ; éteindre dans
## l'ordre de eteindre(), sinon le jeu se ferme sur un plantage.

signal change
signal code_pret(code: String)
signal perdu(raison: String)
signal queue_peer_state_changed(state: Dictionary)
signal queue_ticket_lost

enum Etat { ABSENT, DEMARRAGE, PRET, ECHEC }
const IDENTIFIANTS := "res://eos_credentials.gd"
const CASIER := "candela3d-1v1-v1"; const PRISE := "candela3d"
const A_CODE := "CODE"; const A_PROTO := "PROTO"; const A_FILE := "MMQUEUE"; const A_COTE := "MMELO"; const A_ENGAGE := "MMCOMMIT"; const A_PALIER := "MMTIER"
const M_NONCE := "MMNONCE"; const M_COTE := "MMMELO"; const M_PALIER := "MMMTIER"; const M_ACCORD := "MMACCEPT"

var etat := Etat.ABSENT; var erreur := ""; var puid := ""; var relaye := false
var _plateforme := false; var _fin := false; var _heberge := false; var _salon = null; var _ticket = null; var _trouves := {}; var _retraites: Array = []; var _code := ""

func _ready() -> void: _demarrer.call_deferred()

func raison() -> String: return {Etat.ABSENT: "Epic est en sommeil : eos_credentials.gd est absent ou incomplet.", Etat.DEMARRAGE: "Connexion à Epic en cours, réessayez dans un instant.", Etat.ECHEC: "Epic est injoignable. Le réseau local, lui, fonctionne."}.get(etat, "")

func _dire(e: Etat) -> void: etat = e; change.emit()

func _demarrer() -> void:
	await get_tree().process_frame
	if DisplayServer.get_name() == "headless" or not ResourceLoader.exists(IDENTIFIANTS): return
	var v := (load(IDENTIFIANTS) as GDScript).get_script_constant_map(); var c := HCredentials.new()
	for k: String in ["PRODUCT_NAME", "PRODUCT_VERSION", "PRODUCT_ID", "SANDBOX_ID", "DEPLOYMENT_ID", "CLIENT_ID", "CLIENT_SECRET", "ENCRYPTION_KEY"]:
		if str(v.get(k, "")) == "": push_warning("Epic : %s manque dans %s" % [k, IDENTIFIANTS]); return
		c.set(k.to_lower(), v[k])
	_dire(Etat.DEMARRAGE); HLog.log_level = HLog.LogLevel.WARN
	if not await HPlatform.setup_eos_async(c): _dire(Etat.ECHEC); return
	_plateforme = true; get_tree().auto_accept_quit = false
	if not await _connecter(): _dire(Etat.ECHEC); return
	puid = HAuth.product_user_id; _dire(Etat.PRET); Reseau.classement.identifier()

func _connecter() -> bool:
	var o := EOS.Connect.CreateDeviceIdOptions.new(); o.device_model = "%s %s" % [OS.get_name(), OS.get_model_name()]; EOS.Connect.ConnectInterface.create_device_id(o)
	var r: Dictionary = await IEOS.connect_interface_create_device_id_callback   # « déjà créé » est le cas normal dès la deuxième fois
	if not EOS.is_success(r) and r.result_code != EOS.Result.DuplicateNotAllowed: return false
	var l := EOS.Connect.LoginOptions.new(); l.credentials = EOS.Connect.Credentials.new(); l.credentials.type = EOS.ExternalCredentialType.DeviceidAccessToken; l.credentials.token = null; l.user_login_info = EOS.Connect.UserLoginInfo.new(); l.user_login_info.display_name = "Candela"
	return await HAuth.login_game_services_async(l)

## Jeton d'identité, pour le classement. Vide si Epic n'en donne pas.
func jeton() -> String:
	if etat != Etat.PRET: return ""
	var o := EOS.Connect.CopyIdTokenOptions.new(); o.local_user_id = puid; var r: Variant = EOS.Connect.ConnectInterface.copy_id_token(o)
	if not r is Dictionary or not r.has("result_code") or not EOS.is_success(r): return ""
	var t: Variant = r.get("id_token"); return str(t.get("json_web_token", "")) if t is Dictionary else str(r.get("json_web_token", ""))

# --- pairs ------------------------------------------------------------------
func _pair() -> EOSGMultiplayerPeer:
	var q := EOSGMultiplayerPeer.new()
	q.peer_connection_established.connect(func(d: Variant) -> void: if d is Dictionary and d.has("network_type"): relaye = d.network_type == EOS.P2P.NetworkType.RelayedConnection)
	q.peer_connection_closed.connect(func(_d: Variant) -> void: if not _heberge: perdu.emit.call_deferred("L'hôte a quitté la partie."))
	return q

func heberger(publier: bool) -> MultiplayerPeer:
	var q := _pair(); q.set_auto_accept_connection_requests(true)
	if q.create_server(PRISE) != OK: erreur = "Epic n'a pas ouvert de liaison."; return null
	_heberge = true; if publier: _publier()
	return q

func rejoindre_hote(cle: String) -> MultiplayerPeer:
	_heberge = false; var q := _pair()
	if cle == "" or q.create_client(PRISE, cle) != OK: erreur = "Connexion à l'adversaire refusée."; return null
	return q

func rejoindre(code: String) -> MultiplayerPeer:
	var l: Variant = null
	for i in 3:   # l'index d'Epic met parfois quelques secondes à montrer un salon tout neuf
		l = await _chercher_code(code); if l != null and not l.is_empty(): break
		await get_tree().create_timer(1.5).timeout
	if l == null: erreur = "Epic ne répond pas."; return null
	if l.is_empty(): erreur = "Aucun salon au code %s." % code; return null
	if int(_attribut(l[0], A_PROTO, 0)) != Reseau.PROTOCOLE: erreur = "Vos deux jeux n'ont pas la même version."; return null
	var s: Variant = await HLobbies.join_async(l[0])
	if not s: erreur = "Le salon %s est complet ou vient de fermer." % code; return null
	_salon = s; return rejoindre_hote(s.owner_product_user_id)

## Un pair retiré reste référencé deux images : le SDK peut encore le rappeler.
func retirer(q: MultiplayerPeer) -> void:
	q.close(); _retraites.append(q); await get_tree().process_frame; await get_tree().process_frame; _retraites.erase(q)

# --- salon à code -----------------------------------------------------------
func _options(invites: bool) -> Variant:
	var o := EOS.Lobby.CreateLobbyOptions.new(); o.bucket_id = CASIER; o.max_lobby_members = 2; o.presence_enabled = false; o.permission_level = EOS.Lobby.LobbyPermissionLevel.PublicAdvertised; o.allow_invites = invites; return o

func _publier(voulu := "") -> void:
	var s: Variant = await HLobbies.create_lobby_async(_options(true))
	if s == null: perdu.emit("Epic a refusé de créer le salon."); return
	if not _heberge: s.destroy_async(); return   # reparti entre-temps
	_salon = s
	for i in 3:
		_code = voulu if i == 0 and voulu != "" else LobbyCode.generate(); s.add_attribute(A_CODE, _code); s.add_attribute(A_PROTO, Reseau.PROTOCOLE); await s.update_async()
		if not _heberge or _salon != s: s.destroy_async(); return
		var pris := false
		for k in 4:   # on n'annonce le code qu'une fois visible, et à nous
			var l: Variant = await _chercher_code(_code)
			if l != null and not l.is_empty(): pris = l.any(func(x: Variant) -> bool: return x.lobby_id != s.lobby_id); break
			await get_tree().create_timer(1.0).timeout
		if not pris: break
	if _heberge and _salon == s: code_pret.emit(_code)

## L'invité parti occupe encore sa place chez Epic : on refait le salon, avec le même code.
func republier() -> void:
	if not _heberge or _salon == null: return
	var s: Variant = _salon; _salon = null; await s.destroy_async(); if _heberge: _publier(_code)

func _chercher_code(code: String) -> Variant: return await HLobbies.search_by_attribute_async([{key = EOS.Lobby.SEARCH_BUCKET_ID, value = CASIER, comparison = EOS.ComparisonOp.Equal}, {key = A_CODE, value = code, comparison = EOS.ComparisonOp.Equal}])

func quitter_salon() -> void:
	_heberge = false; var s: Variant = _salon; _salon = null
	if s == null or _fin: return
	if s.is_owner(): await s.destroy_async()
	else: await s.leave_async()

static func _attribut(s: Variant, k: String, defaut: Variant) -> Variant: var a: Dictionary = s.get_attribute(k); return a.get("value", defaut) if not a.is_empty() else defaut
static func _du_membre(m: Variant, k: String, defaut: Variant) -> Variant:
	for a: Variant in m.attributes:
		if a.key == k: return a.value
	return defaut

# --- file d'attente : ce que matchmaking.gd attend de son transport ------------
func matchmaking_supported() -> bool: return etat == Etat.PRET
func local_identity_key() -> String: return puid

func queue_publish_async(mode: String, cote: int, engagement: String, palier := 0) -> bool:
	if etat != Etat.PRET or _fin: return false
	await queue_close_async(); var s: Variant = await HLobbies.create_lobby_async(_options(false)); if s == null: return false
	for k: Array in [[A_FILE, mode], [A_PROTO, Reseau.PROTOCOLE], [A_COTE, cote], [A_ENGAGE, engagement], [A_PALIER, palier]]: s.add_attribute(k[0], k[1])
	if not await s.update_async(): s.destroy_async(); return false
	_suivre(s); return true

func queue_search_async(mode: String, bas: int, haut: int) -> Array:
	_trouves.clear(); if etat != Etat.PRET or _fin: return []
	var eg := EOS.ComparisonOp.Equal; var f := [{key = EOS.Lobby.SEARCH_BUCKET_ID, value = CASIER, comparison = eg}, {key = A_FILE, value = mode, comparison = eg}, {key = A_PROTO, value = Reseau.PROTOCOLE, comparison = eg}]
	if bas >= 0: f.append({key = A_COTE, value = bas, comparison = EOS.ComparisonOp.GreaterThanOrEqual})
	if haut >= 0: f.append({key = A_COTE, value = haut, comparison = EOS.ComparisonOp.LessThanOrEqual})
	var l: Variant = await HLobbies.search_by_attribute_async(f); var out := []; if l == null: return out
	for s: Variant in l:
		if not s.is_valid() or (s.max_members > 0 and s.members.size() >= s.max_members): continue
		_trouves[s.lobby_id] = s; out.append({id = s.lobby_id, key = s.owner_product_user_id, rating = int(_attribut(s, A_COTE, 0)), commitment = str(_attribut(s, A_ENGAGE, "")), tier = int(_attribut(s, A_PALIER, 0))})
	return out

func queue_join_async(id: String) -> bool:
	var s: Variant = _trouves.get(id); if s == null or _fin: return false
	await queue_close_async(); var j: Variant = await HLobbies.join_async(s); if j == null: return false
	_suivre(j); return true

func queue_declare_async(d: Dictionary) -> bool:
	if _ticket == null or _fin: return false
	_ticket.add_current_member_attribute(M_NONCE, str(d.get("nonce", ""))); _ticket.add_current_member_attribute(M_COTE, int(d.get("rating", 0))); _ticket.add_current_member_attribute(M_PALIER, int(d.get("tier", 0))); _ticket.add_current_member_attribute(M_ACCORD, int(bool(d.get("accepted", false))))
	return await _ticket.update_async()

func queue_close_async() -> void:
	var s: Variant = _ticket; _ticket = null; _trouves.clear()
	if s == null or _fin: return
	if s.is_owner(): await s.destroy_async()
	else: await s.leave_async()

## Le jeu ouvre lui-même la liaison en recevant match_ready (Reseau._apparie).
func host_matched_game() -> bool: return true
func join_matched_game(_cle: String) -> bool: return true

func _suivre(s: Variant) -> void:
	_ticket = s
	if not s.lobby_updated.is_connected(_maj): s.lobby_updated.connect(_maj)
	if not s.kicked_from_lobby.is_connected(_exclu): s.kicked_from_lobby.connect(_exclu)

func _exclu() -> void:
	_ticket = null
	if not _fin: queue_ticket_lost.emit()

func _maj() -> void:
	if _ticket == null or _fin: return
	for m: Variant in _ticket.members:
		if m.product_user_id != puid: queue_peer_state_changed.emit({key = m.product_user_id, nonce = str(_du_membre(m, M_NONCE, "")), rating = int(_du_membre(m, M_COTE, 0)), tier = int(_du_membre(m, M_PALIER, 0)), accepted = int(_du_membre(m, M_ACCORD, 0)) == 1}); return
	queue_peer_state_changed.emit({})

# --- extinction ---------------------------------------------------------------
func eteindre() -> void:
	if _fin: return
	_fin = true; if not _plateforme: return
	_salon = null; _ticket = null; _trouves.clear(); EOSGRuntime.set_process(false); await get_tree().process_frame   # jamais depuis l'intérieur de son propre battement
	EOS.Platform.PlatformInterface.release(); EOS.Platform.PlatformInterface.shutdown()
