class_name Ligne
extends Control
## Une ligne de réglage : son nom, sa valeur entre deux flèches. Gauche et droite changent la valeur,
## à la croix directionnelle, au stick, au clavier ou en cliquant une flèche. Un curseur se glisse aussi.

signal validee               ## Entrée ou Croix, pour les lignes qui ouvrent quelque chose
var titre := ""; var valeurs: Array = []; var i := 0; var f: Callable
var curseur := false; var bas := 0.0; var haut := 1.0; var pas := 0.05; var v := 0.0; var format := "%d %%"; var facteur := 100.0
var ouvre := false           ## la valeur s'ouvre en grand au lieu de tourner à la validation
var ui: Interface; var _glisse := false
const LARGE := 0.44          ## part de la ligne laissée au nom

func _init(u: Interface, t: String) -> void: ui = u; titre = t; focus_mode = Control.FOCUS_ALL; custom_minimum_size = Vector2(0, 46); size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _ready() -> void:
	mouse_entered.connect(grab_focus); focus_entered.connect(queue_redraw); focus_exited.connect(queue_redraw)

func texte() -> String: return format % (v * facteur) if curseur else str(valeurs[i]) if i >= 0 and i < valeurs.size() else ""

func bouger(sens: int) -> void:
	if curseur: poser(v + pas * sens); return
	var n := posmod(i + sens, valeurs.size()); if n == i: return
	i = n; Sons.plat("clic", -14.0); f.call(i); queue_redraw()

func poser(x: float) -> void:
	var n := clampf(snappedf(x, pas), bas, haut); if is_equal_approx(n, v): return
	v = n; Sons.plat("clic", -18.0); f.call(v); queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_left", true): bouger(-1); accept_event()
	elif e.is_action_pressed("ui_right", true): bouger(1); accept_event()
	elif e.is_action_pressed("ui_accept"):
		if ouvre: Sons.plat("clic", -8.0); validee.emit()
		elif not curseur: bouger(1)
		accept_event()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_glisse = e.pressed and curseur; var g := size.x * LARGE
		if e.pressed and not curseur:
			if e.position.x > size.x - 46: bouger(1)
			elif e.position.x > g and e.position.x < g + 46: bouger(-1)
			elif ouvre: Sons.plat("clic", -8.0); validee.emit()
			elif e.position.x > g: bouger(1)
		elif _glisse: _suivre(e.position.x)
		accept_event()
	elif e is InputEventMouseMotion and _glisse: _suivre(e.position.x); accept_event()

func _suivre(x: float) -> void: var g := size.x * LARGE + 12; poser(lerpf(bas, haut, clampf((x - g) / (size.x - 80 - g), 0.0, 1.0)))

func _draw() -> void:
	var ici := has_focus(); var c := Interface.CLAIR if ici else Color(Interface.CLAIR, 0.72); var h := size.y; var g := size.x * LARGE; var b := h / 2 + 8
	draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.09 if ici else 0.03)); if ici: draw_rect(Rect2(0, 0, 3, h), Interface.AMBRE)
	draw_string(ui.demi, Vector2(16, b), titre, HORIZONTAL_ALIGNMENT_LEFT, g - 20, 21, c)
	if curseur:
		var x0 := g + 12; var x1 := size.x - 80; var k := (v - bas) / (haut - bas); draw_rect(Rect2(x0, h / 2 - 1, x1 - x0, 2), Color(1, 1, 1, 0.22)); draw_rect(Rect2(x0, h / 2 - 1, (x1 - x0) * k, 2), Interface.AMBRE); draw_circle(Vector2(lerpf(x0, x1, k), h / 2), 6.0 if ici else 4.5, Interface.AMBRE if ici else c, true, -1, true)
		draw_string(ui.demi, Vector2(x1 + 8, b), texte(), HORIZONTAL_ALIGNMENT_RIGHT, 60, 20, c); return
	draw_string(ui.demi, Vector2(g + 40, b), texte().to_upper(), HORIZONTAL_ALIGNMENT_CENTER, size.x - g - 80, 21, Interface.AMBRE if ici else c)
	for s: float in [-1.0, 1.0]:
		var o := Vector2(g + 22 if s < 0 else size.x - 22, h / 2); draw_polyline(PackedVector2Array([o + Vector2(-4 * s, -7), o + Vector2(4 * s, 0), o + Vector2(-4 * s, 7)]), Color(c, 0.9 if ici else 0.35), 2.0, true)
