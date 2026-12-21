class_name TouchControls
extends Control
## On-screen controls for phones and tablets. They press the same input actions as the keyboard,
## so the rest of the game does not know the difference.
##   left half:  a floating stick. Push up to drive, down to brake and reverse, sideways to steer.
##   right side: FIRE (hold), NEXT item, TURBO, DRIFT. Pause at the top.

const STICK_R := 90.0

var _stick_id := -1
var _stick_origin := Vector2.ZERO
var _stick_pos := Vector2.ZERO
var _buttons := []          # {name, action, centre, r, label, col, id}
var _font: Font

static func wanted() -> bool:
	if "--touch" in OS.get_cmdline_user_args():
		return true
	if OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("android") or OS.has_feature("ios"):
		return true
	return DisplayServer.is_touchscreen_available() and OS.has_feature("web")

## Taps are also turned into mouse clicks for the menus; in a match the mouse buttons must not
## also fire or switch items, so they come off those actions while touch controls are on.
static func strip_mouse_bindings() -> void:
	for a in ["fire_gun", "weapon_next", "weapon_prev"]:
		if not InputMap.has_action(a):
			continue
		for e in InputMap.action_get_events(a):
			if e is InputEventMouseButton:
				InputMap.action_erase_event(a, e)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	var s := size
	var u := clampf(minf(s.x, s.y) / 6.0, 56.0, 110.0)
	_buttons = [
		{"action": "fire_gun", "centre": Vector2(s.x - u * 1.35, s.y - u * 1.45), "r": u * 0.95, "label": "FIRE", "col": Color(1.0, 0.35, 0.15), "id": -1},
		{"action": "weapon_next", "centre": Vector2(s.x - u * 3.1, s.y - u * 0.85), "r": u * 0.6, "label": "NEXT", "col": Color(0.4, 0.8, 1.0), "id": -1},
		{"action": "turbo", "centre": Vector2(s.x - u * 1.0, s.y - u * 3.35), "r": u * 0.6, "label": "TURBO", "col": Color(0.3, 0.6, 1.0), "id": -1},
		{"action": "handbrake", "centre": Vector2(s.x - u * 2.75, s.y - u * 2.45), "r": u * 0.6, "label": "DRIFT", "col": Color(1.0, 0.85, 0.3), "id": -1},
		{"action": "use_special", "centre": Vector2(s.x - u * 2.65, s.y - u * 4.0), "r": u * 0.62, "label": "SPECIAL", "col": Color(0.9, 0.5, 1.0), "id": -1},
		{"action": "quick_turn", "centre": Vector2(s.x - u * 4.4, s.y - u * 2.0), "r": u * 0.5, "label": "180", "col": Color(0.6, 1.0, 0.6), "id": -1},
		{"action": "energy_shield", "centre": Vector2(s.x - u * 4.55, s.y - u * 3.55), "r": u * 0.42, "label": "SHIELD", "col": Color(0.3, 0.9, 1.0), "id": -1},
		{"action": "energy_freeze", "centre": Vector2(s.x - u * 3.85, s.y - u * 4.6), "r": u * 0.42, "label": "FREEZE", "col": Color(0.6, 0.85, 1.0), "id": -1},
		{"action": "energy_jump", "centre": Vector2(s.x - u * 5.45, s.y - u * 2.75), "r": u * 0.42, "label": "JUMP", "col": Color(0.5, 1.0, 0.5), "id": -1},
		{"action": "pause", "centre": Vector2(s.x * 0.73, u * 0.55), "r": u * 0.38, "label": "II", "col": Color(0.9, 0.9, 0.9), "id": -1},
	]
	queue_redraw()

func _input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		if t.pressed:
			for b in _buttons:
				if b.id == -1 and t.position.distance_to(b.centre) < b.r * 1.15:
					b.id = t.index
					_press(b.action, true)
					queue_redraw()
					return
			if t.position.x < size.x * 0.5 and _stick_id == -1:
				_stick_id = t.index
				_stick_origin = t.position
				_stick_pos = t.position
				_apply_stick()
		else:
			for b in _buttons:
				if b.id == t.index:
					b.id = -1
					_press(b.action, false)
					queue_redraw()
			if t.index == _stick_id:
				_stick_id = -1
				_apply_stick()
	elif e is InputEventScreenDrag:
		var d := e as InputEventScreenDrag
		if d.index == _stick_id:
			_stick_pos = d.position
			_apply_stick()

func _press(action: String, on: bool) -> void:
	if action in ["pause", "weapon_next", "energy_shield", "energy_freeze", "energy_jump"]:
		if on:
			var ev := InputEventAction.new()
			ev.action = action
			ev.pressed = true
			Input.parse_input_event(ev)
			var up := InputEventAction.new()
			up.action = action
			up.pressed = false
			Input.parse_input_event(up)
		return
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)

func _apply_stick() -> void:
	var v := Vector2.ZERO
	if _stick_id != -1:
		v = (_stick_pos - _stick_origin) / STICK_R
		if v.length() > 1.0:
			v = v.normalized()
			_stick_origin = _stick_pos - v * STICK_R
	# small dead zone; steering is eased so small thumb moves are gentle
	var sx := 0.0 if absf(v.x) < 0.12 else signf(v.x) * pow((absf(v.x) - 0.12) / 0.88, 1.3)
	var sy := 0.0 if absf(v.y) < 0.15 else v.y
	_act("steer_left", maxf(0.0, -sx))
	_act("steer_right", maxf(0.0, sx))
	_act("accelerate", clampf(-sy * 1.4, 0.0, 1.0) if _stick_id != -1 and sy <= 0.0 else 0.0)
	_act("brake", clampf(sy * 1.4, 0.0, 1.0))
	# the stick held still near its centre still drives forward gently
	if _stick_id != -1 and sy > -0.15 and sy <= 0.15:
		_act("accelerate", 0.6)
	queue_redraw()

func _act(action: String, v: float) -> void:
	if v > 0.0:
		Input.action_press(action, v)
	else:
		Input.action_release(action)

func _draw() -> void:
	for b in _buttons:
		var on: bool = b.id != -1
		var c: Color = b.col
		draw_circle(b.centre, b.r, Color(c.r, c.g, c.b, 0.42 if on else 0.2))
		draw_arc(b.centre, b.r, 0, TAU, 48, Color(c.r, c.g, c.b, 0.85), 3.0, true)
		var fs := int(b.r * 0.42)
		var w := _font.get_string_size(b.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(_font, b.centre + Vector2(-w / 2.0, fs * 0.35), b.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.9))
	if _stick_id != -1:
		draw_circle(_stick_origin, STICK_R, Color(1, 1, 1, 0.12))
		draw_arc(_stick_origin, STICK_R, 0, TAU, 48, Color(1, 1, 1, 0.5), 2.0, true)
		draw_circle(_stick_pos, STICK_R * 0.42, Color(1, 1, 1, 0.45))
	else:
		var hint := Vector2(size.x * 0.18, size.y * 0.72)
		draw_arc(hint, STICK_R, 0, TAU, 48, Color(1, 1, 1, 0.22), 2.0, true)
		var fs := 18
		var t := "DRAG TO DRIVE"
		var w := _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(_font, hint + Vector2(-w / 2.0, 6), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.4))
