extends Node
## Global state: settings, save data, tournament progress and input bindings.

const SAVE_PATH := "user://metal_mayhem.save"

var settings := {"diff": "normal", "gfx": "high", "music": 0.7, "sfx": 0.9, "muted": false}
var unlocked_endings: Array = []
# tournament run
var mode := "tour"      # "tour" or "battle"
var driver := "viper"
var stage := 0
var lives := 3
var battle_level := "scrapyard"
var battle_foes := 5

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	load_save()

func _setup_input() -> void:
	var map := {
		"accelerate": [KEY_W, KEY_UP, "j:7", "b:" + str(JOY_BUTTON_A)],
		"brake": [KEY_S, KEY_DOWN, "j:6", "b:" + str(JOY_BUTTON_X)],
		"steer_left": [KEY_A, KEY_LEFT, "a:-0"],
		"steer_right": [KEY_D, KEY_RIGHT, "a:+0"],
		"handbrake": [KEY_SPACE, "b:" + str(JOY_BUTTON_LEFT_SHOULDER)],
		"turbo": [KEY_SHIFT, "b:" + str(JOY_BUTTON_LEFT_STICK), "b:" + str(JOY_BUTTON_Y)],
		"fire_gun": [KEY_E, KEY_F, "m:1", "b:" + str(JOY_BUTTON_RIGHT_SHOULDER)],
		"fire_special": [KEY_Q, KEY_ENTER, KEY_KP_ENTER, "m:2", "b:" + str(JOY_BUTTON_B)],
		"weapon_next": [KEY_TAB, KEY_BRACKETRIGHT, "m:5", "b:" + str(JOY_BUTTON_DPAD_RIGHT)],
		"weapon_prev": [KEY_BRACKETLEFT, "m:4", "b:" + str(JOY_BUTTON_DPAD_LEFT)],
		"combo_i": [KEY_I, "b:" + str(JOY_BUTTON_DPAD_UP)],
		"combo_j": [KEY_J],
		"combo_k": [KEY_K, "b:" + str(JOY_BUTTON_DPAD_DOWN)],
		"combo_l": [KEY_L],
		"look_back": [KEY_C, KEY_V, "b:" + str(JOY_BUTTON_RIGHT_STICK)],
		"pause": [KEY_ESCAPE, KEY_P, "b:" + str(JOY_BUTTON_START)],
		"mute": [KEY_M],
	}
	for action in map:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.25)
		for e in map[action]:
			var ev: InputEvent
			if e is int:
				ev = InputEventKey.new()
				ev.physical_keycode = e
			elif e.begins_with("m:"):
				ev = InputEventMouseButton.new()
				ev.button_index = int(e.substr(2))
			elif e.begins_with("b:"):
				ev = InputEventJoypadButton.new()
				ev.button_index = int(e.substr(2))
			elif e.begins_with("j:"):
				ev = InputEventJoypadMotion.new()
				ev.axis = int(e.substr(2))
				ev.axis_value = 1.0
			elif e.begins_with("a:"):
				ev = InputEventJoypadMotion.new()
				ev.axis = int(e.substr(3))
				ev.axis_value = -1.0 if e[2] == "-" else 1.0
			InputMap.action_add_event(action, ev)

func load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if d is Dictionary:
		if d.has("settings"):
			for k in d.settings:
				settings[k] = d.settings[k]
		unlocked_endings = d.get("endings", [])

func save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"settings": settings, "endings": unlocked_endings}))

func diff() -> Dictionary:
	return Data.DIFF[settings.diff]

func start_tournament(key: String) -> void:
	mode = "tour"
	driver = key
	stage = 0
	lives = 3

func start_battle(key: String, level: String, foes: int) -> void:
	mode = "battle"
	driver = key
	battle_level = level
	battle_foes = foes
