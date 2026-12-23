class_name Plan
extends Control
## Une carte vue de haut, dessinée d'après ses données. Sert au choix de la carte et au salon.

static var _cache := {}
var id: StringName; var d: Dictionary

func _init(quelle: StringName) -> void: montrer(quelle); mouse_filter = Control.MOUSE_FILTER_IGNORE; resized.connect(queue_redraw)

func montrer(quelle: StringName) -> void:
	if not _cache.has(quelle): _cache[quelle] = Cartes.complete(quelle)
	id = quelle; d = _cache[quelle]; queue_redraw()

func _draw() -> void:
	var k := minf(size.x / d.L, size.y / d.P); var o := (size - Vector2(d.L, d.P) * k) / 2.0; var mur := Color(Interface.CLAIR, 0.8)
	draw_rect(Rect2(o, Vector2(d.L, d.P) * k), Color(0, 0, 0, 0.55))
	for s: Dictionary in d.salles: draw_rect(Rect2(o + s.r.position * k, s.r.size * k), Color(1, 1, 1, 0.055)); draw_rect(Rect2(o + s.r.position * k, s.r.size * k), mur, false, 1.5)
	for q: Array in d.ouvertures:   # on efface le mur là où il s'ouvre
		var a := Vector2(q[1], q[2]) if q[0] == "x" else Vector2(q[2], q[1]); var b := Vector2(q[1], q[3]) if q[0] == "x" else Vector2(q[3], q[1]); draw_line(o + a * k, o + b * k, Color(0.07, 0.07, 0.07), 3.0)
	for q: Array in d.decor: draw_rect(Rect2(o + Vector2(q[1], q[2]) * k - Vector2.ONE * 0.35 * k, Vector2.ONE * 0.7 * k), Color(Interface.CLAIR, 0.22))
	for m: Array in d.massifs:
		var c := o + Vector2(m[1], m[2]) * k; var bas: bool = m[5] < 1.5
		if m[0] == "cuve": draw_circle(c, m[3] / 2.0 * k, Color(mur, 0.5), true, -1, true)
		else:
			var t := Vector2(m[3], m[4]) * k; draw_rect(Rect2(c - t / 2.0, t.max(Vector2(2, 2))), Color(mur, 0.35 if bas else 0.8))
	for z: Dictionary in d.zones:
		for l: Vector2 in z.lampes: draw_circle(o + l * k, 2.5, Interface.AMBRE, true, -1, true)
