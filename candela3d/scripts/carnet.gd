class_name Carnet
## L'historique des matchs terminés, gardé sur cette machine.

const FICHIER := "user://historique.json"; const MAX := 200

static func lire() -> Array:
	if Jeu.essai() or not FileAccess.file_exists(FICHIER): return []
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(FICHIER)); return v if v is Array else []

static func noter(p: Principal) -> void:
	if Jeu.essai() or p.sans_joueur: return
	var moi: Array = p.participants.filter(func(q: Dictionary) -> bool: return not q.bot and q.get("j", 0) == 0)
	if moi.is_empty(): return
	var autres: Array = p.participants.filter(func(q: Dictionary) -> bool: return q.nom != moi[0].nom); var duel := autres.size() == 1
	var l := lire(); l.push_front({date = Time.get_datetime_string_from_system(false, true).left(16), carte = str(p.carte.id), classe = str(moi[0].classe), mode = "Classé" if Reseau.en_match and Reseau.officiel else "En ligne" if Reseau.en_match else "À deux" if p.joueurs.size() == 2 else "Solo",
		gagne = p.gagnant == moi[0].nom, moi = p.scores[moi[0].nom], eux = autres.map(func(q: Dictionary) -> int: return p.scores[q.nom]).max(), contre = autres[0].nom if duel else "%d adversaires" % autres.size(), duree = roundi(p.duree)})
	var f := FileAccess.open(FICHIER, FileAccess.WRITE); if f: f.store_string(JSON.stringify(l.slice(0, MAX), "\t"))
