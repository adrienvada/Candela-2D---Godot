class_name Saisie
extends Control
## Un code à recopier, case par case : au clavier, ou à la manette (haut et bas changent la lettre).

signal finie(code: String)
var code := ""; var n := 6; var ici := 0; var ui: Interface; var _l: Array[String] = []

func _init(u: Interface, longueur: int) -> void: ui = u; n = longueur; focus_mode = Control.FOCUS_ALL; custom_minimum_size = Vector2(0, 76); _l.resize(n)

func _ready() -> void: focus_entered.connect(queue_redraw); focus_exited.connect(queue_redraw)
func lire() -> String: return "".join(_l)
func ecrire(s: String) -> void:
	var p := ""
	for c in s.to_upper():
		if LobbyCode.ALPHABET.contains(c) and p.length() < n: p += c
	for i in n: _l[i] = p[i] if i < p.length() else ""
	ici = mini(p.length(), n - 1); queue_redraw()

func _gui_input(e: InputEvent) -> void:
	var A := LobbyCode.ALPHABET; var pris := true
	if e.is_action_pressed("ui_left", true) and ici > 0: ici -= 1
	elif e.is_action_pressed("ui_right", true) and ici < n - 1: ici += 1
	elif e is InputEventKey and e.pressed and e.keycode == KEY_BACKSPACE:
		if _l[ici] == "" and ici > 0: ici -= 1
		_l[ici] = ""
	elif e is InputEventKey and e.pressed and e.keycode == KEY_V and e.is_command_or_control_pressed(): ecrire(DisplayServer.clipboard_get())
	elif e is InputEventKey and e.pressed and e.unicode > 32 and A.contains(char(e.unicode).to_upper()): _l[ici] = char(e.unicode).to_upper(); ici = mini(ici + 1, n - 1)
	elif e is InputEventJoypadButton and e.pressed and e.button_index in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]:
		var k := A.find(_l[ici]) if _l[ici] != "" else -1; _l[ici] = A[posmod(k + (1 if e.button_index == JOY_BUTTON_DPAD_UP else -1), A.length())]
	elif e.is_action_pressed("ui_accept"): finie.emit(lire())
	elif e is InputEventMouseButton and e.pressed: grab_focus(); ici = clampi(int(e.position.x / (size.x / n)), 0, n - 1)
	else: pris = false
	if pris: accept_event(); queue_redraw()

func _draw() -> void:
	var w := (size.x - 8.0 * (n - 1)) / n
	for i in n:
		var r := Rect2(i * (w + 8), 0, w, size.y); var moi := has_focus() and i == ici; draw_rect(r, Color(1, 1, 1, 0.12 if moi else 0.05)); draw_rect(Rect2(r.position.x, size.y - 3, w, 3), Interface.AMBRE if moi else Color(1, 1, 1, 0.25))
		if _l[i] != "": draw_string(ui.gras, Vector2(r.position.x, size.y / 2 + 16), _l[i], HORIZONTAL_ALIGNMENT_CENTER, w, 46, Interface.CLAIR)
