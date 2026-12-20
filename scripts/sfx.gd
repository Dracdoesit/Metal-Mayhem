extends Node
## Sound effects and music. All effects are synthesized offline by tools/gen_audio.py;
## the engine/skid/impact loops are CC0 from Kenney.

const NAMES := ["mg", "explode_big", "explode_small", "missile", "crunch", "pickup", "zap", "freeze", "flame",
	"shield", "thump", "clink", "click", "select", "horn", "ricochet"]
var streams := {}
var pool3d: Array[AudioStreamPlayer3D] = []
var pool2d: Array[AudioStreamPlayer] = []
var music: AudioStreamPlayer
var _music_name := ""
var _i3 := 0
var _i2 := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b in ["Music", "SFX"]:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	var comp := AudioEffectCompressor.new()
	comp.threshold = -10.0
	comp.ratio = 4.0
	AudioServer.add_bus_effect(0, comp)
	for n in NAMES:
		streams[n] = load("res://audio/%s.wav" % n)
	for n in ["engine", "skid", "impact"]:
		streams[n] = load("res://audio/%s.ogg" % n)
	for i in 28:
		var p := AudioStreamPlayer3D.new()
		p.bus = "SFX"
		p.unit_size = 18.0
		p.max_distance = 260.0
		p.attenuation_filter_cutoff_hz = 9000.0
		add_child(p)
		pool3d.append(p)
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		pool2d.append(p)
	music = AudioStreamPlayer.new()
	music.bus = "Music"
	add_child(music)
	apply_volumes()

func apply_volumes() -> void:
	var s: Dictionary = Game.settings
	AudioServer.set_bus_mute(0, s.muted)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(maxf(0.001, s.music)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(maxf(0.001, s.sfx)))

func toggle_mute() -> void:
	Game.settings.muted = not Game.settings.muted
	apply_volumes()
	Game.save()

func play(name: String, pos = null, vol_db := 0.0, pitch := 1.0) -> void:
	if not streams.has(name):
		return
	if pos == null:
		var p := pool2d[_i2]
		_i2 = (_i2 + 1) % pool2d.size()
		p.stream = streams[name]
		p.volume_db = vol_db
		p.pitch_scale = pitch
		p.play()
	else:
		var p := pool3d[_i3]
		_i3 = (_i3 + 1) % pool3d.size()
		p.stream = streams[name]
		p.global_position = pos
		p.volume_db = vol_db
		p.pitch_scale = pitch * randf_range(0.94, 1.06)
		p.play()

func play_music(name: String) -> void:
	if _music_name == name and music.playing:
		return
	_music_name = name
	var st: AudioStreamOggVorbis = load("res://audio/%s.ogg" % name)
	st.loop = true
	music.stream = st
	music.volume_db = -4.0
	music.play()

func stop_music() -> void:
	music.stop()
	_music_name = ""
