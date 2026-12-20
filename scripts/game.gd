extends Node
## Global state: settings, save data, tournament progress and input bindings.

const SAVE_PATH := "user://metal_mayhem.save"

var settings := {"diff": "normal", "gfx": "medium", "music": 0.7, "sfx": 0.9, "muted": false}
var unlocked_endings: Array = []
# tournament run
var mode := "tour"      # "tour" or "battle"
var driver := "hornet"
var stage := 0
var lives := 3
var battle_level := "downtown"
var battle_foes := 5

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	load_save()
	apply_binds()

func _setup_input() -> void:
	var map := {
		"accelerate": [KEY_W, KEY_UP, "j:7", "b:" + str(JOY_BUTTON_A)],
		"brake": [KEY_S, KEY_DOWN, "j:6", "b:" + str(JOY_BUTTON_X)],
		"steer_left": [KEY_A, KEY_LEFT, "a:-0"],
		"steer_right": [KEY_D, KEY_RIGHT, "a:+0"],
		"handbrake": [KEY_SPACE, "b:" + str(JOY_BUTTON_LEFT_SHOULDER)],
		"turbo": [KEY_SHIFT, "b:" + str(JOY_BUTTON_LEFT_STICK), "b:" + str(JOY_BUTTON_Y)],
		"fire_gun": ["m:1", KEY_E, KEY_ENTER, "b:" + str(JOY_BUTTON_RIGHT_SHOULDER)],
		"weapon_next": ["m:2", KEY_Q, KEY_TAB, "m:5", "b:" + str(JOY_BUTTON_B), "b:" + str(JOY_BUTTON_DPAD_RIGHT)],
		"weapon_prev": ["m:4", "b:" + str(JOY_BUTTON_DPAD_LEFT)],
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

# ---------------------------------------------------------------- key remapping
## Actions the player can rebind, in menu order, with their names on the controls screen.
const REMAP := [["accelerate", "DRIVE"], ["brake", "BRAKE / REVERSE"], ["steer_left", "STEER LEFT"], ["steer_right", "STEER RIGHT"],
	["fire_gun", "FIRE"], ["weapon_next", "NEXT ITEM"], ["turbo", "TURBO"], ["handbrake", "DRIFT"], ["look_back", "LOOK BACK"], ["pause", "PAUSE"]]
var _default_binds := {}

## The two keyboard/mouse slots of an action, as "k:<physical keycode>" or "m:<button>".
func binds_of(action: String) -> Array:
	var out := []
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			out.append("k:" + str(e.physical_keycode))
		elif e is InputEventMouseButton:
			out.append("m:" + str(e.button_index))
		if out.size() == 2:
			break
	while out.size() < 2:
		out.append("")
	return out

static func bind_name(code: String) -> String:
	if code == "":
		return "-"
	var n := int(code.substr(2))
	if code.begins_with("m:"):
		return {1: "LEFT CLICK", 2: "RIGHT CLICK", 3: "MIDDLE CLICK", 4: "WHEEL UP", 5: "WHEEL DOWN"}.get(n, "MOUSE " + str(n))
	return OS.get_keycode_string(n).to_upper()

func _ev(code: String) -> InputEvent:
	if code.begins_with("m:"):
		var m := InputEventMouseButton.new()
		m.button_index = int(code.substr(2))
		return m
	var k := InputEventKey.new()
	k.physical_keycode = int(code.substr(2))
	return k

## Replace the keyboard/mouse events of every remappable action with the saved ones; joypad
## buttons stay as they are.
func apply_binds() -> void:
	if _default_binds.is_empty():
		for r in REMAP:
			_default_binds[r[0]] = binds_of(r[0])
	var saved: Dictionary = settings.get("binds", {})
	for r in REMAP:
		var a: String = r[0]
		var slots: Array = saved.get(a, _default_binds[a])
		for e in InputMap.action_get_events(a):
			if e is InputEventKey or e is InputEventMouseButton:
				InputMap.action_erase_event(a, e)
		for code in slots:
			if code != "":
				InputMap.action_add_event(a, _ev(code))
	# the second mouse wheel direction stays on "previous item" unless the player took it
	for e in InputMap.action_get_events("weapon_prev"):
		if e is InputEventMouseButton:
			InputMap.action_erase_event("weapon_prev", e)
	if not _code_used("m:4"):
		InputMap.action_add_event("weapon_prev", _ev("m:4"))

func _code_used(code: String) -> bool:
	for r in REMAP:
		if code in binds_of(r[0]):
			return true
	return false

## Put code in slot of action; whichever action had it before loses it.
func set_bind(action: String, slot: int, code: String) -> void:
	var b: Dictionary = settings.get("binds", {})
	for r in REMAP:
		var a: String = r[0]
		var cur: Array = b.get(a, binds_of(a)).duplicate()
		for i in 2:
			if cur[i] == code and not (a == action and i == slot):
				cur[i] = ""
		b[a] = cur
	b[action][slot] = code
	settings.binds = b
	apply_binds()
	save()

func reset_binds() -> void:
	settings.erase("binds")
	apply_binds()
	save()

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
