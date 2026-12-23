extends Node
## Le duel en ligne. Un joueur héberge et décide de tout ; l'autre envoie ses commandes, prédit son
## propre corps et regarde l'adversaire avec un dixième de seconde de retard. Le transport est
## interchangeable : réseau local (ENet) ou Epic (epic.gd). Rien d'autre dans le jeu ne le sait.
## Toutes les RPC partent de ce nœud, dont le chemin est le même partout : /root/Reseau.

signal change                    ## l'état, le salon ou le ping a bougé : l'écran se redessine

const PROTOCOLE := 1             ## à augmenter dès qu'une RPC ou une règle change : deux versions ne se parlent pas
const PORT := 7777
const DELAI := 8.0               ## secondes pour se présenter après la connexion
const RETARD := 0.1              ## l'adversaire est montré avec ce retard, pour lisser les pertes
const EXTRAPOLE := 0.05
const RECUL_MAX := 0.25          ## on ne juge jamais un tir sur une image plus vieille que ça
const REDITE := 3                ## chaque paquet répète les dernières commandes

enum Etat { HORS, CONNEXION, SALON }
var etat := Etat.HORS; var hote := false; var en_match := false; var officiel := false   ## officiel : compte au classement
var voie := &""                  ## &"local" ou &"epic"
var code := ""; var avis := ""   ## avis : la dernière chose à dire au joueur
var ping := 0; var auto := false ## auto : apparié par la recherche, on part sans salon
var gens := {}                   ## identifiant réseau -> {nom, classe, pret, charge}
var carte_id: StringName = Cartes.DEFAUT
var match_id := ""; var _pair_nom := ""; var _pair_classe := ""
var p: Principal; var epic: Node; var recherche: Matchmaking; var classement: Classement
const SILENCE := 6.0             ## sans nouvelles depuis tant de secondes, l'autre est parti : son adieu a pu se perdre
var _attente := 0.0; var _ping_t := 0.0; var _silence := 0.0; var _bonjour_recu := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_arrive); multiplayer.peer_disconnected.connect(_parti)
	multiplayer.connection_failed.connect(func() -> void: _perdre("Personne ne répond à cette adresse.")); multiplayer.server_disconnected.connect(func() -> void: _perdre("L'hôte a quitté la partie."))
	if ClassDB.class_exists(&"EOSGMultiplayerPeer") and has_node(^"/root/HLobbies"):
		epic = (load("res://scripts/epic.gd") as GDScript).new(); epic.name = "Epic"; add_child(epic); epic.change.connect(func() -> void: change.emit()); epic.code_pret.connect(func(c: String) -> void: code = c; change.emit()); epic.perdu.connect(_perdre)
	recherche = Matchmaking.new(); recherche.name = "Recherche"; recherche.backend = epic; recherche.auto_accept = true; add_child(recherche)
	recherche.state_changed.connect(func(_s: int) -> void: change.emit()); recherche.search_failed.connect(func(r: String) -> void: avis = r; change.emit()); recherche.match_ready.connect(_apparie)
	classement = Classement.new(); classement.name = "Classement"; add_child(classement); classement.change.connect(func() -> void: change.emit())

func brancher(principal: Principal) -> void: p = principal

## Ce qui manque pour jouer par Internet ; vide si tout est prêt.
func sommeil() -> String: return "Epic est en sommeil : le module n'est pas installé dans cette version." if epic == null else epic.raison()

func pseudo() -> String:
	var n := RecoveryCode.sanitize_nickname(Jeu.pseudo if Jeu.pseudo != "" else classement.pseudo); return n if n != "" else "Joueur"

# --- ouvrir, rejoindre, quitter ---------------------------------------------
static func _port() -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--port=") and OS.is_debug_build(): return int(a.trim_prefix("--port="))
	return PORT

func adresses() -> Array[String]:   ## où l'autre peut nous joindre sur le réseau local
	var r: Array[String] = []
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and (a.begins_with("192.168.") or a.begins_with("10.") or (a.begins_with("172.") and int(a.get_slice(".", 1)) in range(16, 32))): r.append(a)
	return r

func heberger_local() -> bool:
	fermer(); var e := ENetMultiplayerPeer.new()
	if e.create_server(_port(), 1) != OK: return _non("Le port %d est déjà pris sur cette machine." % _port())
	_ouvrir(e, true, &"local"); return true

func rejoindre_local(adresse: String) -> bool:
	fermer(); var a := adresse.strip_edges(); var port := _port()
	if a.get_slice_count(":") == 2: port = int(a.get_slice(":", 1)); a = a.get_slice(":", 0)
	if a.is_empty(): return _non("Entrez l'adresse affichée chez l'hôte.")
	var e := ENetMultiplayerPeer.new()
	if e.create_client(a, port) != OK: return _non("Cette adresse n'est pas valable.")
	_ouvrir(e, false, &"local"); return true

func heberger_epic() -> bool:
	fermer();
	if sommeil() != "": return _non(sommeil())
	var e: MultiplayerPeer = epic.heberger(true); if e == null: return _non(epic.erreur)
	_ouvrir(e, true, &"epic"); return true

func rejoindre_epic(c: String) -> bool:
	fermer();
	if sommeil() != "": return _non(sommeil())
	var propre := LobbyCode.sanitize(c); if not LobbyCode.is_valid(propre): return _non("Un code fait %d caractères." % LobbyCode.LENGTH)
	etat = Etat.CONNEXION; hote = false; voie = &"epic"; code = propre; _attente = 20.0; change.emit()
	var e: MultiplayerPeer = await epic.rejoindre(propre)
	if etat != Etat.CONNEXION or code != propre:   # annulé pendant la recherche
		if e: epic.retirer(e)
		return false
	if e == null: return _non(epic.erreur)
	_ouvrir(e, false, &"epic"); code = propre; return true

func chercher(classe: bool) -> bool:
	fermer();
	if sommeil() != "": return _non(sommeil())
	if classe and not classement.pret(): return _non(classement.raison())
	officiel = classe; return recherche.start_search(Matchmaking.Mode.RANKED if classe else Matchmaking.Mode.CASUAL, classement.cote if classe and classement.classe_ else -1, false, classement.palier)

func _apparie(q: Dictionary) -> void:
	match_id = q.match_id; officiel = q.ranked; var o := officiel; var id := match_id
	var e: MultiplayerPeer = epic.heberger(false) if q.local_hosts else epic.rejoindre_hote(q.opponent_key)
	if e == null: _non(epic.erreur); return
	auto = true; _ouvrir(e, q.local_hosts, &"epic"); officiel = o; match_id = id; _attente = 20.0
	var simples := Cartes.ORDRE.filter(func(c: StringName) -> bool: return c != &"depot"); carte_id = simples[absi(hash(id)) % simples.size()]; change.emit()

func _non(raison: String) -> bool: fermer(); avis = raison; change.emit(); return false

func _ouvrir(e: MultiplayerPeer, chez_moi: bool, par: StringName) -> void:
	multiplayer.multiplayer_peer = e; hote = chez_moi; voie = par; avis = ""; etat = Etat.SALON if chez_moi else Etat.CONNEXION; _attente = DELAI; carte_id = Jeu.carte_id
	if chez_moi: gens[1] = _moi()
	change.emit()

func _moi() -> Dictionary: return {nom = pseudo(), classe = str(Jeu.classe), pret = auto, charge = false}

func fermer() -> void:
	if recherche.state != Matchmaking.State.IDLE: recherche.cancel()
	if epic: epic.quitter_salon()
	var e := multiplayer.multiplayer_peer
	if e and not e is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		if epic: epic.retirer(e)
		else: e.close()
	etat = Etat.HORS; hote = false; en_match = false; officiel = false; auto = false; voie = &""; code = ""; ping = 0; match_id = ""; gens.clear(); nouvelle_manche()

## Quitter de soi-même. En classé, partir pendant un match, c'est le perdre.
func quitter() -> void:
	if en_match and officiel and p.phase != Principal.Phase.FIN_MATCH: _rapporter("loss", true)
	fermer(); avis = ""; change.emit()

func _perdre(raison: String) -> void:
	if etat == Etat.HORS: return
	var jouait := en_match
	if jouait and officiel and p.phase != Principal.Phase.FIN_MATCH: _rapporter("win", true)
	fermer(); avis = raison
	if jouait and p: p.menu(&"amical")
	change.emit()

func quitter_le_jeu() -> void:
	quitter()
	if epic: await epic.eteindre()
	get_tree().quit()

# --- se présenter -----------------------------------------------------------
func autre() -> int:
	for i: int in gens:
		if i != multiplayer.get_unique_id(): return i
	return 0

func _arrive(id: int) -> void:
	_attente = DELAI
	if not hote and id == 1 or hote: _bonjour.rpc_id(id, JSON.stringify({protocole = PROTOCOLE, nom = pseudo(), classe = str(Jeu.classe)}))

func _parti(id: int) -> void:
	if not hote or not gens.has(id): return
	if en_match: _perdre("%s a quitté la partie." % gens[id].nom); return
	avis = "%s est parti." % gens[id].nom; gens.erase(id); _attente = 0.0; gens[1].pret = false
	if auto: _perdre(avis); return
	if epic and voie == &"epic": epic.republier()
	change.emit()

@rpc("any_peer", "reliable") func _bonjour(texte: String) -> void:
	var id := multiplayer.get_remote_sender_id(); var j := JSON.new(); var d: Dictionary = j.data if j.parse(texte.left(2000)) == OK and j.data is Dictionary else {}
	if int(d.get("protocole", 0)) != PROTOCOLE:
		var v := int(d.get("protocole", 0)); 
		if hote: avis = "Un joueur d'une autre version a voulu entrer."; multiplayer.multiplayer_peer.disconnect_peer(id); change.emit(); return
		_perdre("Vos deux jeux n'ont pas la même version : %s doit mettre à jour." % ("l'autre joueur" if v < PROTOCOLE else "vous")); return
	_attente = 0.0
	if not hote: return   # le salon complet arrive juste après
	var n := RecoveryCode.sanitize_nickname(str(d.get("nom", ""))); var c := StringName(str(d.get("classe", "")))
	if n == "": n = "Joueur"
	if n == gens[1].nom: n += " 2"
	gens[id] = {nom = n, classe = str(c) if Donnees.CLASSES.has(c) else "assaut", pret = auto, charge = false}; avis = ""; _diffuser(); _partir_si_prets()

func _diffuser() -> void: _salon.rpc(gens, str(carte_id)); change.emit()

@rpc("authority", "reliable") func _salon(tous: Dictionary, c: String) -> void:
	gens = tous; etat = Etat.SALON; _attente = 0.0; carte_id = StringName(c) if Cartes.TOUTES.has(StringName(c)) else Cartes.DEFAUT; change.emit()

# --- le salon ---------------------------------------------------------------
func pret() -> bool: return gens.has(multiplayer.get_unique_id()) and gens[multiplayer.get_unique_id()].pret
func complet() -> bool: return gens.size() == 2

## Mes choix : l'hôte les applique, l'autre les demande.
func choisir(classe: StringName, pret_: bool) -> void:
	if hote: _appliquer(1, str(classe), pret_)
	elif etat == Etat.SALON: _mes_choix.rpc_id(1, str(classe), pret_)

@rpc("any_peer", "reliable") func _mes_choix(classe: String, pret_: bool) -> void:
	if hote: _appliquer(multiplayer.get_remote_sender_id(), classe, pret_)

func _appliquer(id: int, classe: String, pret_: bool) -> void:
	if not gens.has(id) or not Donnees.CLASSES.has(StringName(classe)): return
	gens[id].classe = classe; gens[id].pret = pret_; _diffuser(); _partir_si_prets()

func choisir_carte(c: StringName) -> void:
	if not hote: return
	carte_id = c
	for i: int in gens: gens[i].pret = false   # on ne part pas sur une carte que l'autre n'a pas vue
	_diffuser()

func _partir_si_prets() -> void:
	if not hote or not complet() or gens.values().any(func(g: Dictionary) -> bool: return not g.pret) or (en_match and p.phase != Principal.Phase.FIN_MATCH): return
	var eux: Array = []
	for i: int in gens: gens[i].pret = false; gens[i].charge = false; eux.append({nom = gens[i].nom, classe = gens[i].classe, pair = i})
	if match_id == "": match_id = Crypto.new().generate_random_bytes(16).hex_encode()
	_partir.rpc(eux, str(carte_id), officiel, match_id); _partir(eux, str(carte_id), officiel, match_id)

@rpc("authority", "reliable") func _partir(eux: Array, c: String, off: bool, id: String) -> void:
	en_match = true; officiel = off; match_id = id; carte_id = StringName(c); avis = ""; _pair_nom = ""; _attente = 0.0
	for q: Dictionary in eux:
		if q.pair != multiplayer.get_unique_id(): _pair_nom = q.nom; _pair_classe = q.classe
	for i: int in gens: gens[i].pret = false
	p.commencer_en_ligne(eux, carte_id); await get_tree().process_frame
	if not en_match: return
	if hote: _charge()
	else: _charge.rpc_id(1)

@rpc("any_peer", "reliable") func _charge() -> void:   ## les deux ont monté la carte : on peut ouvrir
	var id := multiplayer.get_remote_sender_id(); if id == 0: id = 1
	if not hote or not gens.has(id) or not en_match: return
	gens[id].charge = true
	if complet() and gens.values().all(func(g: Dictionary) -> bool: return g.charge) and p.phase == Principal.Phase.ATTENTE: p.nouvelle_manche()

## Après le match : retourner au salon sans se quitter.
func revenir_au_salon() -> void: en_match = false; p.menu(&"salon"); change.emit()

func match_fini(gagnant: String) -> void:
	if en_match and officiel: _rapporter("draw" if gagnant == "" else "loss" if gagnant == _pair_nom else "win", false)
	match_id = "" if hote else match_id; change.emit()

func _rapporter(issue: String, abandon: bool) -> void:
	classement.rapporter(match_id, issue, {forfeit = abandon, duration = int(p.duree), map = "3d-" + str(carte_id), weapon_self = str(Donnees.classe(Jeu.classe).arme), weapon_opponent = str(Donnees.classe(StringName(_pair_classe)).arme), format = "BO5", ranked = officiel})

# --- manches : l'hôte annonce, l'autre exécute --------------------------------
func role_de(q: Dictionary) -> Acteur.Role:
	if not en_match: return Acteur.Role.PLEIN
	if q.ici: return Acteur.Role.PLEIN if hote else Acteur.Role.PREDIT
	return Acteur.Role.DISTANT if hote else Acteur.Role.PANTIN

func dire_manche(n: int, places: Array[Vector3]) -> void: _manche.rpc(n, PackedVector3Array(places))
func dire_depart() -> void: if en_match: _depart.rpc()
func dire_lampe() -> void: if en_match: _lampe.rpc()
func dire_fin_manche(qui: String) -> void: if en_match: _fin_manche.rpc(qui)

@rpc("authority", "reliable") func _manche(n: int, places: PackedVector3Array) -> void:
	var l: Array[Vector3] = []; l.assign(places); if en_match: p.ouvrir_manche(n, l)
@rpc("authority", "reliable") func _depart() -> void: if en_match: p.lancer_manche()
@rpc("authority", "reliable") func _lampe() -> void: if en_match: p.rallumer_suivante()
@rpc("authority", "reliable") func _fin_manche(qui: String) -> void: if en_match: p.clore_manche(qui)

## Un coup au but, jugé par l'hôte. k = [dégâts, zone, point, direction]
func dire_touche(tireur: Acteur, cible: Acteur, k: Array) -> void:
	if en_match and hote: _touche.rpc(Jeu.acteurs.find(tireur), Jeu.acteurs.find(cible), k[0], k[1], k[2], k[3], not cible.vivant)

@rpc("authority", "reliable") func _touche(i: int, j: int, degats: float, zone: StringName, ou: Vector3, dir: Vector3, fatal: bool) -> void:
	if not en_match or i < 0 or j < 0 or i >= Jeu.acteurs.size() or j >= Jeu.acteurs.size(): return
	var t := Jeu.acteurs[i]; var c := Jeu.acteurs[j]; if not c.vivant: return
	Effets.sang(ou, dir); c.pv = maxf(c.pv - degats, 0.0 if fatal else 1.0); c.touche.emit(t, degats); Sons.jouer("souffle", c.yeux(), -2.0, 12.0, 3)
	if fatal: c._mourir(t, zone, dir)
	t.a_touche.emit(c, zone, fatal)

# --- simulation partagée ------------------------------------------------------
var _seq := 0; var _faites := {}; var _file: Array = []; var _nt := 0; var _nr := 0          # client : commandes parties et leur résultat
var _recues: Array = []; var _vue_seq := 0; var _vt := 0; var _vr := 0; var _credit := 0.0; var _vide := 0   # hôte : commandes à jouer
var _passe: Array = []; var _garde: Array = []                                               # hôte : où était chacun, et ce qu'on remettra en place
var _images: Array = []; var _decal := -INF; var _montre := 0.0                               # client : états de l'adversaire, écart d'horloge, instant affiché

static func temps() -> float: return Time.get_ticks_usec() * 1e-6

func nouvelle_manche() -> void:
	_faites.clear(); _file.clear(); _nt = 0; _nr = 0; _recues.clear(); _vt = 0; _vr = 0; _credit = 0.0; _vide = 0; _passe.clear(); _garde.clear(); _images.clear(); _montre = 0.0

## Client : je joue ma commande tout de suite, et je l'envoie.
func predire(a: Acteur, dt: float) -> void:
	var c := a.cmd; var actif := Jeu.en_jeu; _seq += 1
	if actif and c.torche: _nt += 1
	if actif and c.recharger: _nr += 1
	c.dir = c.dir.limit_length(1.0)
	_file.append([float(_seq), c.dir.x, c.dir.y, c.lacet, c.tangage, float(int(c.tir) | int(c.accroupi) << 1 | int(c.sprint) << 2 | int(actif) << 3), float(_nt), float(_nr), _montre]); if _file.size() > REDITE: _file.pop_front()
	a.simuler(dt, actif); _faites[_seq] = {pos = a.global_position, mun = a.munitions, res = a.reserve, rech = a.recharge_t, torche = a.torche}; _faites.erase(_seq - 180)
	var paquet := PackedFloat64Array(); for l: Array in _file: paquet.append_array(PackedFloat64Array(l))
	_commandes.rpc_id(1, p.manche, paquet)

@rpc("any_peer", "unreliable") func _commandes(n: int, paquet: PackedFloat64Array) -> void:
	if not hote or not en_match or n != p.manche or paquet.size() > 9 * 8 or multiplayer.get_remote_sender_id() != autre(): return
	for i in range(0, paquet.size() - 8, 9):
		var l := paquet.slice(i, i + 9); var s := int(l[0])
		if Array(l).any(func(x: float) -> bool: return not is_finite(x)) or s <= _vue_seq or _recues.any(func(r: PackedFloat64Array) -> bool: return int(r[0]) == s): continue
		_recues.append(l)
	_recues.sort_custom(func(x: PackedFloat64Array, y: PackedFloat64Array) -> bool: return x[0] < y[0]); while _recues.size() > 60: _recues.pop_front()

## Hôte : je rejoue les commandes de l'autre, une par pas, exactement comme il les a jouées. Sans
## commande, son corps attend ; quand elles arrivent en retard, il rattrape. Le crédit borne le
## rattrapage : envoyer plus de commandes que le temps écoulé ne fait pas courir plus vite.
func rejouer(a: Acteur, dt: float) -> void:
	_credit = minf(_credit + 1.0, 14.0); var n := 1 if _recues.size() <= 3 else 2 if _recues.size() <= 8 else 4
	if _recues.is_empty():
		_vide += 1
		if _vide > 12: a.velocity = Vector3.ZERO
	while n > 0 and _credit >= 1.0 and not _recues.is_empty() and a.vivant:
		var l: PackedFloat64Array = _recues.pop_front(); var c := a.cmd; var b := int(l[5]); n -= 1; _credit -= 1.0; _vide = 0; _vue_seq = int(l[0])
		c.dir = Vector2(l[1], l[2]).limit_length(1.0); c.lacet = wrapf(l[3], -PI, PI); c.tangage = l[4]; c.tir = b & 1 != 0; c.accroupi = b & 2 != 0; c.sprint = b & 4 != 0; c.torche = (int(l[6]) - _vt) % 2 != 0; c.recharger = int(l[7]) > _vr; _vt = int(l[6]); _vr = int(l[7]); a.vu = l[8]
		a.simuler(dt, b & 8 != 0 and Jeu.en_jeu)

## Hôte : ce que tout le monde fait à cet instant. L'autre reçoit son propre état, pour se corriger,
## et le mien, pour me dessiner.
func _physics_process(_dt: float) -> void:
	if not en_match or not hote or Jeu.acteurs.size() != 2 or not p.phase in [Principal.Phase.DECOMPTE, Principal.Phase.JEU, Principal.Phase.FIN_MANCHE] or autre() == 0: return
	var moi: Acteur = Jeu.local; var lui: Acteur = Jeu.acteurs[1] if Jeu.acteurs[0] == moi else Jeu.acteurs[0]; var t := temps(); if moi == null: return
	_passe.append([t, moi.global_position, moi.accroupi_f, moi.lacet]); while _passe.size() > 60: _passe.pop_front()
	var q := moi.global_position; var v := moi.velocity; var r := lui.global_position
	_etat.rpc_id(autre(), p.manche, t, _vue_seq, PackedFloat32Array([q.x, q.y, q.z, v.x, v.y, v.z, moi.lacet, moi.tangage, moi.accroupi_f, float(moi.torche), float(moi.course), moi.recharge_t, moi.tirs]), PackedFloat32Array([r.x, r.y, r.z, lui.munitions, lui.reserve, lui.recharge_t, float(lui.torche), lui.pv]))

@rpc("authority", "unreliable") func _etat(n: int, t: float, vue: int, eux: PackedFloat32Array, moi: PackedFloat32Array) -> void:
	if not en_match or n != p.manche or (not _images.is_empty() and t <= _images[-1][0]): return
	_decal = maxf(t - temps(), _decal - 0.0002)   # l'image arrivée le plus vite donne l'heure de l'hôte
	_images.append([t, eux]); while _images.size() > 60: _images.pop_front()
	var a: Acteur = Jeu.local; if a == null or not a.vivant or not _faites.has(vue): return
	var f: Dictionary = _faites[vue]; var e := Vector3(moi[0], moi[1], moi[2]) - (f.pos as Vector3); var dm := int(moi[3]) - int(f.mun); var dr := int(moi[4]) - int(f.res); var rech: bool = (moi[5] >= 0.0) != (f.rech >= 0.0); var to: bool = (moi[6] > 0.5) != f.torche
	a.pv = moi[7]; if e.length() < 0.004: e = Vector3.ZERO
	if e == Vector3.ZERO and dm == 0 and dr == 0 and not rech and not to: return
	a.corriger(e); a.munitions = clampi(a.munitions + dm, 0, a.arme_def.chargeur); a.reserve = maxi(a.reserve + dr, 0)
	if rech: a.recharge_t = moi[5]
	if to: a.torche = moi[6] > 0.5
	for s: int in _faites:
		if s < vue: continue
		var g: Dictionary = _faites[s]; g.pos += e; g.mun += dm; g.res += dr
		if rech: g.rech = moi[5]
		if to: g.torche = moi[6] > 0.5

## Client : l'adversaire, tel qu'il était il y a un dixième de seconde, entre deux images reçues.
func animer(a: Acteur) -> void:
	if _images.is_empty(): return
	_montre = maxf(_montre, temps() + _decal - RETARD); var i := _images.size() - 1
	while i > 0 and _images[i][0] > _montre: i -= 1
	var x: Array = _images[i]; var y: Array = _images[mini(i + 1, _images.size() - 1)]; var u: PackedFloat32Array = x[1]; var w: PackedFloat32Array = y[1]; var k: float = clampf((_montre - x[0]) / maxf(y[0] - x[0], 0.001), 0.0, 1.0)
	var pos := Vector3(u[0], u[1], u[2]).lerp(Vector3(w[0], w[1], w[2]), k); if x == y: pos += Vector3(u[3], 0, u[5]) * clampf(_montre - x[0], 0.0, EXTRAPOLE)
	a.poser(pos, Vector3(w[3], w[4], w[5])); a.lacet = lerp_angle(u[6], w[6], k); a.tangage = lerpf(u[7], w[7], k); a.accroupi_f = lerpf(u[8], w[8], k); a.course = u[10] > 0.5; a.cmd.lacet = a.lacet; a.cmd.tangage = a.tangage
	if (u[9] > 0.5) != a.torche: a.basculer()
	if u[11] >= 0.0 and a.recharge_t < 0.0: Sons.jouer("recharge_" + str(a.def.arme), a.poitrine(), -4.0, 14.0)
	a.recharge_t = u[11]; var n := int(u[12]); if n - a.tirs > 4: a.tirs = n - 4
	while a.tirs < n: a._tirer()

## Hôte : le temps d'un tir, chacun reprend la place où le tireur le voyait.
func reculer(tireur: Acteur) -> void:
	_garde.clear(); if _passe.is_empty(): return
	var t := clampf(tireur.vu, temps() - RECUL_MAX, temps()); var i := _passe.size() - 1
	while i > 0 and _passe[i][0] > t: i -= 1
	var x: Array = _passe[i]; var y: Array = _passe[mini(i + 1, _passe.size() - 1)]; var k: float = clampf((t - x[0]) / maxf(y[0] - x[0], 0.001), 0.0, 1.0)
	for a in Jeu.acteurs:
		if a == tireur or not a.vivant: continue
		_garde.append([a, a._p1, a.accroupi_f, a.lacet]); a.cible_en((x[1] as Vector3).lerp(y[1], k), lerpf(x[2], y[2], k), lerp_angle(x[3], y[3], k))

func revenir() -> void:
	for g: Array in _garde: (g[0] as Acteur).cible_en(g[1], g[2], g[3])
	_garde.clear()

# --- horloge et liaison -------------------------------------------------------
func _process(dt: float) -> void:
	if _attente > 0.0:
		_attente -= dt
		if _attente <= 0.0 and etat != Etat.HORS and not (hote and not auto and gens.size() == 1 and multiplayer.get_peers().is_empty()): _perdre("Pas de réponse. Vérifiez le code ou l'adresse, puis réessayez.")
	if etat != Etat.SALON or not complet(): _silence = 0.0; return
	_silence += minf(dt, 0.1)   # un à-coup de cette machine n'est pas un silence de l'autre
	if _silence > SILENCE:
		_silence = 0.0; var id := autre()
		if hote: multiplayer.multiplayer_peer.disconnect_peer(id, true); _parti(id)
		else: _perdre("L'hôte ne répond plus.")
		return
	_ping_t -= dt
	if _ping_t <= 0.0: _ping_t = 1.0; _ping.rpc_id(autre(), Time.get_ticks_msec())

@rpc("any_peer", "unreliable") func _ping(t: int) -> void: _silence = 0.0; _pong.rpc_id(multiplayer.get_remote_sender_id(), t)
@rpc("any_peer", "unreliable") func _pong(t: int) -> void: _silence = 0.0; var r := Time.get_ticks_msec() - t; ping = r if ping == 0 else roundi(lerpf(ping, r, 0.3))
