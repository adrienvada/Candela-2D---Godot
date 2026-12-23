extends Node
## La règle centrale du jeu, et la seule : on est vu quand on est éclairé.
## Le HUD (l'œil) et les bots interrogent les mêmes fonctions ; aucun bot ne sait
## quelque chose que cette règle ne lui dit pas.

const MONDE := 1
const REBOND := 1.6            ## énergie renvoyée par ce que frappe une torche
const PORTEE_NOIR := 2.8     ## distance où un œil accoutumé devine une silhouette dans le noir

## Lampes fixes : {pos, dir, cos, portee, force, actif, noeud}
var fixes: Array[Dictionary] = []
## Éclairs de tir : {pos, portee, force, fin}
var eclairs: Array[Dictionary] = []

func vider() -> void:
	fixes.clear(); eclairs.clear()

func _physics_process(d: float) -> void:   # temps de jeu, pas d'horloge : une image lente ou une pause ne raccourcit pas l'éclair
	for e in eclairs: e.reste -= d
	if not eclairs.is_empty(): eclairs = eclairs.filter(func(e: Dictionary) -> bool: return e.reste > 0.0)

func eclair(pos: Vector3, force: float) -> void:
	eclairs.append({pos = pos, portee = 4.0 + 5.0 * force, force = force, reste = 0.13})

func libre(a: Vector3, b: Vector3) -> bool:
	var m := get_viewport().world_3d
	if m == null: return true
	return m.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, MONDE)).is_empty()

static func cone(d: Vector3, axe: Vector3, demi_angle: float) -> float:
	return smoothstep(demi_angle, demi_angle * 0.55, rad_to_deg(d.angle_to(axe)))

## Autour du faisceau utile, la torche répand une nappe plus faible : même angle que le projecteur.
static func nappe(demi_angle: float) -> float: return rad_to_deg(atan(1.9 * tan(deg_to_rad(demi_angle))))

## Lumière reçue en un point (0 = noir, 1 = plein faisceau), sans tenir compte des murs
## tant qu'elle est négligeable : on ne lance un rayon que si la réponse peut changer.
func en(point: Vector3, sauf: Acteur = null) -> float:
	var s := 0.0
	for a in Jeu.acteurs:
		if not a.torche or a == sauf: continue
		var v := point - a.torche_pos; var d := v.length(); var t: Dictionary = a.def.torche
		if d < t.portee and d > 0.05:
			var f: float = maxf(cone(v, a.torche_dir, t.angle), 0.3 * cone(v, a.torche_dir, nappe(t.angle))) * (1.0 - pow(d / t.portee, 2.0))
			if f > 0.03 and libre(a.torche_pos, point): s += f
		if a.rebond_force > 0.0:
			var r := point.distance_to(a.rebond_pos)
			if r < 4.0:
				var f := 0.22 * a.rebond_force * (1.0 - r / 4.0)
				if f > 0.03 and libre(a.rebond_pos, point): s += f
	for l in fixes:
		if not l.actif: continue
		var v: Vector3 = point - l.pos; var d := v.length()
		if d >= l.portee: continue
		var f: float = l.force * (1.0 - pow(d / l.portee, 2.0)) * cone(v, l.dir, l.angle)
		if f > 0.03 and libre(l.pos, point): s += f
	for e in eclairs:
		var d := point.distance_to(e.pos)
		if d < e.portee and libre(e.pos, point): s += e.force * (1.0 - d / e.portee)
	return minf(s, 1.5)

## Ce que l'on montre de soi : la lumière reçue, plus sa propre torche.
func exposition(a: Acteur) -> float:
	var s := maxf(en(a.poitrine(), a), en(a.yeux(), a))
	if a.torche: s = maxf(s, 1.0)
	return clampf(s, 0.0, 1.0)

## À quel point `o` distingue `c` : 0 = invisible. Un mur, le dos tourné ou le noir suffisent.
func visibilite(o: Acteur, c: Acteur) -> float:
	var oeil := o.yeux(); var p := c.poitrine(); var v := p - oeil; var d := v.length()
	var ecart := rad_to_deg(v.angle_to(o.regard()))
	if ecart > 88.0: return 0.0
	var vu := libre(oeil, p) or libre(oeil, c.yeux())
	if not vu: return 0.0
	var champ := smoothstep(88.0, 45.0, ecart)
	var s := en(p, c)
	if c.torche:   # une torche allumée se voit de partout ; de face, elle crève les yeux
		s += 0.55 + 0.9 * maxf(0.0, c.torche_dir.dot(-v.normalized()))
	s += o.accoutumance * 0.55 * clampf(1.0 - d / PORTEE_NOIR, 0.0, 1.0)
	if d < 1.3: s += 0.6   # à bout portant, on se heurte
	s *= champ * lerpf(1.0, 0.35, o.eblouissement)
	return s / (1.0 + d * 0.035)

## Lumière que les torches adverses envoient dans les yeux de `a` (0..1).
func aveuglement(a: Acteur) -> float:
	var s := 0.0; var o := a.yeux()
	for t in Jeu.acteurs:
		if t == a or not t.torche or not t.vivant: continue
		var v := o - t.torche_pos; var d := v.length()
		if d > t.def.torche.portee: continue
		var f: float = cone(v, t.torche_dir, t.def.torche.angle * 1.1) * smoothstep(75.0, 15.0, rad_to_deg((-v).angle_to(a.regard()))) * (1.0 - d / t.def.torche.portee)
		if f > 0.05 and libre(t.torche_pos, o): s += f
	return minf(s, 1.0)
