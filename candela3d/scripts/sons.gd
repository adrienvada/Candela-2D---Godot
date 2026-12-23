extends Node
## Sons positionnels (étouffés par les murs) et diffusion du bruit aux bots.

signal bruit(pos: Vector3, portee: float, auteur: Acteur)

var _pool: Array[AudioStreamPlayer3D] = []
var _plats: Array[AudioStreamPlayer] = []
var _i := 0
var _flux := {}
var _ambiance: AudioStreamPlayer
var _coeur: AudioStreamPlayer
var _acouphene: AudioStreamPlayer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for d in [["Effets", 0.0, "Master"], ["Ambiance", 0.0, "Master"], ["Interface", 0.0, "Master"], ["Salle", 0.0, "Effets"], ["Etouffe", -4.0, "Effets"]]:
		var i := AudioServer.bus_count; AudioServer.add_bus(); AudioServer.set_bus_name(i, d[0]); AudioServer.set_bus_volume_db(i, d[1]); AudioServer.set_bus_send(i, d[2])
	Jeu.sonner()
	var r := AudioEffectReverb.new(); r.room_size = 0.72; r.damping = 0.55; r.wet = 0.22; r.dry = 0.9; r.hipass = 0.12; r.predelay_msec = 28.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Salle"), r)
	var f := AudioEffectLowPassFilter.new(); f.cutoff_hz = 750.0; AudioServer.add_bus_effect(AudioServer.get_bus_index("Etouffe"), f)
	var r2 := AudioEffectReverb.new(); r2.room_size = 0.85; r2.wet = 0.35; r2.dry = 0.7; AudioServer.add_bus_effect(AudioServer.get_bus_index("Etouffe"), r2)
	var lim := AudioEffectHardLimiter.new(); lim.ceiling_db = -0.6; AudioServer.add_bus_effect(0, lim)
	for n in 28:
		var p := AudioStreamPlayer3D.new(); p.attenuation_filter_cutoff_hz = 9000.0; p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE; p.panning_strength = 1.6
		add_child(p); _pool.append(p)
	for n in 6:
		var p := AudioStreamPlayer.new(); p.bus = &"Interface"; add_child(p); _plats.append(p)
	_ambiance = _boucle("ambiance", -15.0); _coeur = AudioStreamPlayer.new(); _coeur.bus = &"Effets"; add_child(_coeur); _coeur.stream = flux("coeur"); _acouphene = AudioStreamPlayer.new(); _acouphene.bus = &"Effets"; add_child(_acouphene); _acouphene.stream = flux("acouphene")

func _boucle(n: String, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new(); add_child(p); p.stream = flux(n); p.volume_db = db; p.bus = &"Ambiance"; p.finished.connect(p.play); p.play(); return p

func flux(n: String) -> AudioStream:
	if not _flux.has(n):
		var c := "res://sons/%s.wav" % n; _flux[n] = load(c) if ResourceLoader.exists(c) else null
	return _flux[n]

## Joue `nom` (ou une variante nom_1..nom_n) en un point. `portee` : distance où il s'éteint.
func jouer(nom: String, pos: Vector3, db := 0.0, portee := 30.0, variantes := 0, hauteur := 1.0) -> void:
	var s := flux(nom if variantes == 0 else "%s_%d" % [nom, randi_range(1, variantes)])
	if s == null: return
	var p := _pool[_i]; _i = (_i + 1) % _pool.size()
	p.stream = s; p.volume_db = db; p.max_distance = portee; p.unit_size = clampf(portee * 0.16, 1.0, 9.0); p.pitch_scale = hauteur * randf_range(0.95, 1.05); p.global_position = pos
	var oreilles: Array = Jeu.locaux().map(func(a: Acteur) -> Vector3: return a.yeux()); var cam := get_viewport().get_camera_3d()
	if oreilles.is_empty() and cam: oreilles = [cam.global_position]
	# Étouffé seulement si un mur le sépare de tous ceux qui écoutent
	p.bus = &"Etouffe" if not oreilles.is_empty() and oreilles.all(func(o: Vector3) -> bool: return o.distance_to(pos) > 0.8 and not Lumiere.libre(o, pos + Vector3.UP * 0.15)) else &"Salle"
	p.play()

func plat(nom: String, db := 0.0, hauteur := 1.0) -> void:
	for p in _plats:
		if not p.playing:
			p.stream = flux(nom); p.volume_db = db; p.pitch_scale = hauteur; p.play(); return

## Un bruit que les autres peuvent entendre. Les murs le divisent par deux environ.
func signaler(pos: Vector3, portee: float, auteur: Acteur) -> void:
	if portee > 0.5: bruit.emit(pos, portee, auteur)

func coeur(actif: bool, rythme := 1.0) -> void:
	if actif and not _coeur.playing: _coeur.volume_db = -5.0; _coeur.pitch_scale = rythme; _coeur.play()

func acouphene(force: float) -> void:
	if force > 0.55 and not _acouphene.playing: _acouphene.volume_db = lerpf(-26.0, -14.0, force); _acouphene.play()
