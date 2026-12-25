class_name TouchControls
extends Control
## On-screen controls for phones and tablets. They press the same input actions as the keyboard,
## so the rest of the game does not know the difference.
##   left half:   a floating stick. Push up to drive, down to brake and reverse, sideways to steer.
##   right thumb: a big FIRE button, SPECIAL beside it, TURBO and DRIFT above, and one ENERGY
##                button that opens a small wheel (shield, freeze, jump, quick 180). Slide onto a
##                choice and let go, or tap ENERGY and then tap a choice.
##   weapons:     tap an icon on the HUD weapon bar to pick it.
## Buttons are drawn as icons. Size and opacity come from Settings.
##
## PHONE layout (the default, "simple" in the save file), designed for a phone held sideways:
##   left thumb:  the car drives itself. Slide on the steering bar to turn (relative to where the
##                thumb lands), BRAKE slows down and reverses, TURBO boosts.
##   right thumb: hold GUN for the machine gun (it locks on), tap an item button to fire that
##                item straight away (no selecting), the bolt is the special.
## Nothing sits in the middle of the screen. The full layout above is "advanced" in Settings.

const STICK_R := 90.0
const SIZES := {"small": 0.8, "medium": 1.0, "large": 1.22}
const SIZE_ORDER := ["small", "medium", "large"]
const OPACITY_ORDER := [0.35, 0.55, 0.75, 1.0]

## The wheel behind the ENERGY button: action, icon, colour, energy cost (0 = no energy).
const WHEEL := [
	{"action": "energy_shield", "icon": "shield", "col": Color(0.3, 0.9, 1.0), "cost": 50.0},
	{"action": "energy_freeze", "icon": "freeze", "col": Color(0.65, 0.85, 1.0), "cost": 35.0},
	{"action": "energy_jump", "icon": "jump", "col": Color(0.5, 1.0, 0.5), "cost": 15.0},
	{"action": "quick_turn", "icon": "turn", "col": Color(1.0, 0.85, 0.4), "cost": 0.0},
]
## Directions of the wheel's slots around the ENERGY button (screen space, y down): a fan from
## up-right round to left, clear of the screen edge and of the DRIFT button below.
const WHEEL_DIRS := [-60.0, -110.0, -160.0, 160.0]

var M: Node = null          # the match, for the HUD weapon bar and the player's meters
var simple := true
var _edge_t := 0.0          # how long the stick has been held at its forward edge
var _turbo_on := false

## First-match guide (simple layout): one hint at a time, each cleared by doing it or after a
## while, so it never holds anyone up. Shown until finished once.
const GUIDE := [
	{"id": "drive", "text": "The car drives itself.\nSlide here to steer", "max": 14.0},
	{"id": "fire", "text": "Hold GUN to shoot", "max": 12.0},
	{"id": "items", "text": "Tap an item to fire it", "max": 12.0},
	{"id": "turbo", "text": "TURBO for a burst of speed", "max": 9.0},
	{"id": "special", "text": "Your special power. Tap when it's charged", "max": 9.0},
]
var _guide := -1            # step index, -1 when no guide is showing
var _guide_t := 0.0
var _drive_t := 0.0
var _did := {}              # guide ids the player has done

## Phone layout state, read by the match each frame.
var steer := 0.0            # -1 full left .. 1 full right
var gun_held := false
var brake_held := false
var turbo_held := false
var fire_item := ""         # an item tapped this frame, cleared by the match once fired
var _steer_id := -1
var _steer_x0 := 0.0
var _items: Array = []      # item buttons: {w, centre, r, id}
var _bar := Rect2()         # the steering bar

var _stick_id := -1
var _stick_origin := Vector2.ZERO
var _stick_pos := Vector2.ZERO
var _buttons := []          # {action, icon, centre, r, col, id}
var _u := 64.0
var _alpha := 0.55
var _wheel_open := false
var _wheel_id := -1         # finger that opened the wheel, -1 once it is open in tap mode
var _wheel_sel := -1
var _wheel_t := 0.0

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
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	var s := size
	var mul: float = SIZES.get(Game.settings.get("touch_size", "medium"), 1.0)
	_alpha = float(Game.settings.get("touch_alpha", 0.55))
	simple = Game.settings.get("touch_layout", "simple") == "simple"
	_u = clampf(minf(s.x, s.y) / 11.0, 50.0, 80.0) * mul
	var u := _u
	if simple:
		var g := _gun_centre()
		_bar = Rect2(u * 0.5, s.y - u * 1.95, u * 4.8, u * 1.3)
		_buttons = [
			{"action": "gun", "icon": "fire", "label": "GUN", "centre": g, "r": u * 1.25, "col": Color(1.0, 0.5, 0.2)},
			{"action": "use_special", "icon": "special", "label": "SPECIAL", "centre": g + Vector2(u * 0.85, -u * 2.5), "r": u * 0.65, "col": Color(1.0, 0.82, 0.2)},
			{"action": "brake", "icon": "brake", "label": "BRAKE", "centre": Vector2(u * 1.2, s.y - u * 3.25), "r": u * 0.7, "col": Color(1.0, 0.42, 0.35)},
			{"action": "turbo", "icon": "turbo", "label": "TURBO", "centre": Vector2(u * 4.4, s.y - u * 3.25), "r": u * 0.7, "col": Color(0.35, 0.65, 1.0)},
			{"action": "pause", "icon": "pause", "centre": Vector2(s.x * 0.66, u * 0.5), "r": u * 0.34, "col": Color(0.9, 0.9, 0.9)},
		]
		for b in _buttons:
			b["id"] = -1
		queue_redraw()
		return
	_buttons = [
		{"action": "fire_gun", "icon": "fire", "centre": Vector2(s.x - u * 1.45, s.y - u * 1.45), "r": u * 0.95, "col": Color(1.0, 0.4, 0.2)},
		{"action": "use_special", "icon": "special", "centre": Vector2(s.x - u * 3.35, s.y - u * 0.95), "r": u * 0.6, "col": Color(1.0, 0.82, 0.2)},
		{"action": "turbo", "icon": "turbo", "centre": Vector2(s.x - u * 0.95, s.y - u * 3.45), "r": u * 0.5, "col": Color(0.35, 0.65, 1.0)},
		{"action": "handbrake", "icon": "drift", "centre": Vector2(s.x - u * 2.85, s.y - u * 2.85), "r": u * 0.5, "col": Color(1.0, 0.9, 0.45)},
		{"action": "energy", "icon": "energy", "centre": Vector2(s.x - u * 2.2, s.y - u * 4.55), "r": u * 0.48, "col": Color(0.8, 0.45, 1.0)},
		{"action": "pause", "icon": "pause", "centre": Vector2(s.x * 0.73, u * 0.5), "r": u * 0.34, "col": Color(0.9, 0.9, 0.9)},
	]
	for b in _buttons:
		b["id"] = -1
	queue_redraw()

func _gun_centre() -> Vector2:
	return Vector2(size.x - _u * 1.7, size.y - _u * 1.6)

## Where the item buttons sit: an arc round the GUN button, left to top.
const ITEM_SLOTS := [Vector2(-2.5, 0.25), Vector2(-2.15, -1.6), Vector2(-0.75, -2.45)]

func _refresh_items() -> void:
	var p := _player()
	var want: Array = []
	if p:
		for w in Data.WEAPON_ORDER:
			if w in ["mg", "special"] or not p.has_ammo(w):
				continue
			want.append(w)
			if want.size() == ITEM_SLOTS.size():
				break
	var held := {}
	for it in _items:
		if it.id != -1:
			held[it.w] = it.id
	_items = []
	var g := _gun_centre()
	for k in want.size():
		var sl: Vector2 = ITEM_SLOTS[k]
		_items.append({"w": want[k], "centre": g + sl * _u, "r": _u * 0.75, "id": held.get(want[k], -1)})

func _guide_tick(dt: float) -> void:
	if not simple or M == null or M.get("state") != "play" or get_tree().paused:
		return
	if _guide == -1:
		if Game.settings.get("touch_guide_done", false) or _guide_t < 0.0:
			return
		_guide = 0
		_guide_t = 0.0
	if _stick_id != -1 or _steer_id != -1:
		_drive_t += dt
	if _drive_t > 1.5:
		_did["drive"] = true
	if _turbo_on or turbo_held:
		_did["turbo"] = true
	_guide_t += dt
	var step: Dictionary = GUIDE[_guide]
	# a step stays at least 2 s so it can be read, and ends once done or after its time
	if (_did.get(step.id, false) and _guide_t > 2.0) or _guide_t > float(step.max):
		_guide += 1
		_guide_t = 0.0
		if _guide >= GUIDE.size():
			_guide = -1
			_guide_t = -1.0
			Game.settings.touch_guide_done = true
			Game.save()

## Where the current guide step points, in this control's coordinates.
func _guide_target() -> Array:
	var id: String = GUIDE[_guide].id
	match id:
		"drive" when simple:
			return [_bar.get_center(), _bar.size.x * 0.55]
		"items":
			if not _items.is_empty():
				return [_items[0].centre, _items[0].r]
			return [_gun_centre() + ITEM_SLOTS[0] * _u, _u * 0.75]
		"fire" when simple:
			return [_gun_centre(), _u * 1.25]
		"turbo" when simple:
			for b in _buttons:
				if b.action == "turbo":
					return [b.centre, b.r]
		"drive", "turbo":
			var c := _stick_origin if _stick_id != -1 else Vector2(size.x * 0.13, size.y * 0.62)
			if id == "turbo":
				c += Vector2(0, -STICK_R - 18.0) if _stick_id != -1 else Vector2(0, -STICK_R * 0.8 - 16.0)
			return [c, STICK_R * (0.45 if id == "turbo" else 1.0)]
		"fire", "special":
			for b in _buttons:
				if b.action == ("fire_gun" if id == "fire" else "use_special"):
					return [b.centre, b.r]
		"weapons":
			if M.hud and M.hud.wcells.has("homing"):
				var r: Rect2 = (M.hud.wcells["homing"].cell as Control).get_global_rect()
				return [r.get_center(), r.size.x * 0.75]
	return [size * 0.5, 40.0]

func _draw_guide() -> void:
	if _guide == -1 or get_tree().paused:
		return
	var tg := _guide_target()
	var c: Vector2 = tg[0]
	var r: float = tg[1]
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 160.0)
	var col := Color(1.0, 0.8, 0.2, 0.55 + 0.45 * pulse)
	draw_arc(c, r + 6.0 + 6.0 * pulse, 0, TAU, 56, col, 4.0, true)
	var font := ThemeDB.fallback_font
	var fs := int(clampf(_u * 0.36, 16.0, 26.0))
	var lines: PackedStringArray = String(GUIDE[_guide].text).split("\n")
	var w := 0.0
	for ln in lines:
		w = maxf(w, font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	var h := lines.size() * (fs + 6.0)
	# the label sits beside the target, towards the middle of the screen, kept on screen
	# the weapon bar has the special meter just above it, so that hint sits higher
	var pos := c + Vector2(0, -r - (_u * 1.3 if GUIDE[_guide].id == "weapons" else 22.0) - h)
	if c.x < size.x * 0.3:
		pos = c + Vector2(r + 24.0, -h * 0.5)
	elif c.x > size.x * 0.7:
		pos = c + Vector2(-r - 24.0 - w, -h * 0.5)
	else:
		pos.x -= w * 0.5
	pos.x = clampf(pos.x, 8.0, size.x - w - 8.0)
	pos.y = clampf(pos.y, 8.0, size.y - h - 8.0)
	draw_rect(Rect2(pos - Vector2(12, 10), Vector2(w + 24, h + 14)), Color(0.05, 0.03, 0.08, 0.85))
	draw_rect(Rect2(pos - Vector2(12, 10), Vector2(w + 24, h + 14)), Color(1.0, 0.8, 0.2, 0.9), false, 2.0)
	for i in lines.size():
		draw_string_outline(font, pos + Vector2(0, fs + i * (fs + 6.0)), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.8))
		draw_string(font, pos + Vector2(0, fs + i * (fs + 6.0)), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.95, 0.85))

func _energy_button() -> Dictionary:
	for b in _buttons:
		if b.action == "energy":
			return b
	return {}

func _wheel_pos(i: int) -> Vector2:
	var e := _energy_button()
	var a := deg_to_rad(WHEEL_DIRS[i])
	return e.centre + Vector2(cos(a), sin(a)) * _u * 1.35

func _process(dt: float) -> void:
	if simple:
		_refresh_items()
	# (old simple layout) the stick held at its forward edge for a moment lit the turbo
	if false:
		var v := (_stick_pos - _stick_origin) / STICK_R if _stick_id != -1 else Vector2.ZERO
		var at_edge := v.y < -0.85 and absf(v.x) < 0.6
		_edge_t = _edge_t + dt if at_edge else 0.0
		var want := _edge_t > 0.35
		if want != _turbo_on:
			_turbo_on = want
			if want:
				Input.action_press("turbo")
			else:
				Input.action_release("turbo")
	_guide_tick(dt)
	if _wheel_open and _wheel_id == -1:
		_wheel_t -= dt
		if _wheel_t <= 0.0:
			_wheel_open = false
	queue_redraw()

func _input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		if t.pressed:
			_touch_down(t)
		else:
			_touch_up(t)
	elif e is InputEventScreenDrag:
		var d := e as InputEventScreenDrag
		if simple and d.index == _steer_id:
			_steer_to(d.position.x)
		elif d.index == _stick_id:
			_stick_pos = d.position
			_apply_stick()
		elif _wheel_open and d.index == _wheel_id:
			_wheel_sel = _wheel_pick(d.position)

func _touch_down(t: InputEventScreenTouch) -> void:
	# a wheel left open by a tap: the next touch picks a choice or closes it
	if _wheel_open and _wheel_id == -1:
		var k := _wheel_pick(t.position)
		_wheel_open = false
		if k >= 0:
			_trigger_wheel(k)
		get_viewport().set_input_as_handled()
		return
	for b in _buttons:
		if b.id == -1 and t.position.distance_to(b.centre) < b.r * 1.2:
			b.id = t.index
			if b.action == "energy":
				_wheel_open = true
				_wheel_id = t.index
				_wheel_sel = -1
			else:
				_press(b.action, true)
			get_viewport().set_input_as_handled()
			return
	if simple:
		for it in _items:
			if it.id == -1 and t.position.distance_to(it.centre) < it.r * 1.2:
				it.id = t.index
				fire_item = it.w
				_did["items"] = true
				get_viewport().set_input_as_handled()
				return
		# anywhere else low on the left half steers, measured from where the thumb lands
		if t.position.x < size.x * 0.5 and t.position.y > size.y * 0.3 and _steer_id == -1:
			_steer_id = t.index
			_steer_x0 = t.position.x
			_steer_to(t.position.x)
		return
	# the HUD weapon bar: tap an icon to pick that weapon
	var w := _weapon_at(t.position)
	if w >= 0:
		_tap_action("slot_%d" % (w + 1))
		_did["weapons"] = true
		get_viewport().set_input_as_handled()
		return
	if t.position.x < size.x * 0.5 and _stick_id == -1:
		_stick_id = t.index
		_stick_origin = t.position
		_stick_pos = t.position
		_apply_stick()

func _touch_up(t: InputEventScreenTouch) -> void:
	for b in _buttons:
		if b.id == t.index:
			b.id = -1
			if b.action == "energy":
				if _wheel_sel >= 0:
					_trigger_wheel(_wheel_sel)
					_wheel_open = false
				else:
					# a plain tap leaves the wheel open for a few seconds
					_wheel_id = -1
					_wheel_t = 3.0
			else:
				_press(b.action, false)
	for it in _items:
		if it.id == t.index:
			it.id = -1
	if t.index == _steer_id:
		_steer_id = -1
		steer = 0.0
	if t.index == _stick_id:
		_stick_id = -1
		_apply_stick()

func _wheel_pick(p: Vector2) -> int:
	var best := -1
	var bd := _u * 0.75
	for i in WHEEL.size():
		var d := p.distance_to(_wheel_pos(i))
		if d < bd:
			bd = d
			best = i
	return best

func _trigger_wheel(i: int) -> void:
	var a: String = WHEEL[i].action
	if a == "quick_turn":
		# read as "just pressed" by the match, so hold it for a moment
		Input.action_press(a)
		get_tree().create_timer(0.12, true).timeout.connect(func(): Input.action_release(a))
	else:
		_tap_action(a)

func _weapon_at(p: Vector2) -> int:
	if M == null or M.hud == null:
		return -1
	var cells: Dictionary = M.hud.wcells
	var i := 0
	for w in Data.WEAPON_ORDER:
		if cells.has(w) and (cells[w].cell as Control).is_visible_in_tree() and (cells[w].cell as Control).get_global_rect().grow(4.0).has_point(p):
			return i
		i += 1
	return -1

func _tap_action(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)

func _steer_to(x: float) -> void:
	# a full lock is a thumb's width and a half from where it landed; a small dead zone,
	# then eased so small moves are gentle
	var v := clampf((x - _steer_x0) / (_u * 1.5), -1.0, 1.0)
	steer = 0.0 if absf(v) < 0.08 else signf(v) * pow((absf(v) - 0.08) / 0.92, 1.25)

func _press(action: String, on: bool) -> void:
	if action == "gun":
		gun_held = on
		if on:
			_did["fire"] = true
		return
	if action == "brake" and simple:
		brake_held = on
		return
	if action == "turbo" and simple:
		turbo_held = on
		return
	if on and action == "fire_gun":
		_did["fire"] = true
	if on and action == "use_special":
		_did["special"] = true
	if action == "pause":
		if on:
			_tap_action(action)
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

func _act(action: String, v: float) -> void:
	if v > 0.0:
		Input.action_press(action, v)
	else:
		Input.action_release(action)

# ---------------------------------------------------------------- drawing

func _player() -> Node:
	return M.player if M and is_instance_valid(M.player) else null

func _draw() -> void:
	_draw_controls()
	_draw_guide()

func _draw_controls() -> void:
	if simple:
		_draw_phone()
		return
	var p := _player()
	for b in _buttons:
		var on: bool = b.id != -1
		var c: Color = b.col
		var ready := true
		if p and b.action == "use_special":
			ready = p.sig.n >= 1
		draw_circle(b.centre, b.r, Color(0.05, 0.05, 0.06, (0.5 if on else 0.3) * _alpha))
		draw_arc(b.centre, b.r, 0, TAU, 48, Color(c.r, c.g, c.b, (1.0 if on else 0.75) * _alpha * (1.0 if ready else 0.45)), 2.5, true)
		# turbo shows its tank as a ring
		if p and b.action == "turbo":
			draw_arc(b.centre, b.r - 4.0, -PI / 2, -PI / 2 + TAU * clampf(p.boost / 100.0, 0.0, 1.0), 40, Color(c.r, c.g, c.b, 0.9 * _alpha), 3.0, true)
		_icon(b.icon, b.centre, b.r * 0.55, Color(1, 1, 1, (0.95 if on else 0.8) * _alpha * (1.0 if ready else 0.45)))
		# special: a ring fills while the next charge recharges, pips show charges held
		if p and b.action == "use_special" and p.sig.n < p.sig.max:
			var per: float = 16.0 * Game.special_mul() * pow(0.8, int(p.upgrades.get("capacitor", 0)))
			draw_arc(b.centre, b.r - 4.0, -PI / 2, -PI / 2 + TAU * clampf(p.sig.t / per, 0.0, 1.0), 40, Color(c.r, c.g, c.b, 0.9 * _alpha), 3.0, true)
		if p and b.action == "use_special":
			for k in int(p.sig.max):
				var pc: Vector2 = b.centre + Vector2((k - (p.sig.max - 1) * 0.5) * b.r * 0.32, b.r * 0.62)
				draw_circle(pc, b.r * 0.09, Color(1, 0.85, 0.3, _alpha) if k < p.sig.n else Color(1, 1, 1, 0.25 * _alpha))
	if _wheel_open:
		var eb := _energy_button()
		draw_circle(eb.centre, _u * 1.95, Color(0.05, 0.03, 0.08, 0.35 * _alpha))
		for i in WHEEL.size():
			var wd: Dictionary = WHEEL[i]
			var wp := _wheel_pos(i)
			var can: bool = p == null or wd.cost <= 0.0 or p.energy >= wd.cost
			var sel := i == _wheel_sel
			var r := _u * (0.5 if sel else 0.42)
			var wc: Color = wd.col
			draw_circle(wp, r, Color(0.05, 0.05, 0.06, 0.7 * _alpha))
			draw_arc(wp, r, 0, TAU, 40, Color(wc.r, wc.g, wc.b, (1.0 if can else 0.35) * maxf(_alpha, 0.6)), 3.0 if sel else 2.0, true)
			_icon(wd.icon, wp, r * 0.55, Color(1, 1, 1, (0.95 if can else 0.35) * maxf(_alpha, 0.6)))
	if _stick_id != -1:
		draw_circle(_stick_origin, STICK_R, Color(1, 1, 1, 0.1 * _alpha))
		draw_arc(_stick_origin, STICK_R, 0, TAU, 48, Color(1, 1, 1, 0.5 * _alpha), 2.0, true)
		if simple:
			# turbo marker at the top of the ring: blue while boosting
			var tc := Color(0.35, 0.65, 1.0, 0.95) if _turbo_on else Color(1, 1, 1, 0.35 * _alpha)
			_icon("turbo", _stick_origin + Vector2(0, -STICK_R - 18.0), 14.0, tc)
		draw_circle(_stick_pos, STICK_R * 0.42, Color(1, 1, 1, 0.4 * _alpha))
	else:
		# a faint ring shows where the stick lives until the first touch
		var hint := Vector2(size.x * 0.13, size.y * 0.62)
		draw_arc(hint, STICK_R * 0.8, 0, TAU, 48, Color(1, 1, 1, 0.18 * _alpha), 2.0, true)
		draw_circle(hint, STICK_R * 0.3, Color(1, 1, 1, 0.1 * _alpha))
		if simple:
			_icon("turbo", hint + Vector2(0, -STICK_R * 0.8 - 16.0), 12.0, Color(1, 1, 1, 0.25 * _alpha))

func _label(text: String, c: Vector2, fs: int, col: Color) -> void:
	var font: Font = UI.title_font()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string_outline(font, c - Vector2(w * 0.5, -fs * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.75 * maxf(_alpha, 0.6)))
	draw_string(font, c - Vector2(w * 0.5, -fs * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

func _draw_phone() -> void:
	var p := _player()
	var a := maxf(_alpha, 0.85)
	# steering bar: a track with arrows and a knob that follows the thumb
	var r := _bar.size.y * 0.5
	var ends := [_bar.position + Vector2(r, r), _bar.end - Vector2(r, r)]
	var on := _steer_id != -1
	draw_rect(Rect2(ends[0].x, _bar.position.y, ends[1].x - ends[0].x, _bar.size.y), Color(0.05, 0.05, 0.06, (0.5 if on else 0.35) * a))
	draw_circle(ends[0], r, Color(0.05, 0.05, 0.06, (0.5 if on else 0.35) * a))
	draw_circle(ends[1], r, Color(0.05, 0.05, 0.06, (0.5 if on else 0.35) * a))
	var oc := Color(1, 1, 1, 0.75 * a)
	draw_arc(ends[0], r, PI / 2, PI * 1.5, 24, oc, 2.5, true)
	draw_arc(ends[1], r, -PI / 2, PI / 2, 24, oc, 2.5, true)
	draw_line(Vector2(ends[0].x, _bar.position.y), Vector2(ends[1].x, _bar.position.y), oc, 2.5, true)
	draw_line(Vector2(ends[0].x, _bar.end.y), Vector2(ends[1].x, _bar.end.y), oc, 2.5, true)
	for k in 2:
		var sx := -1.0 if k == 0 else 1.0
		var ac: Vector2 = ends[k] + Vector2(sx * r * 0.1, 0)
		var lit := (steer < -0.1 and k == 0) or (steer > 0.1 and k == 1)
		draw_colored_polygon(PackedVector2Array([ac + Vector2(sx * r * 0.45, 0), ac + Vector2(-sx * r * 0.25, -r * 0.42), ac + Vector2(-sx * r * 0.25, r * 0.42)]),
			Color(1, 0.8, 0.3, 0.95) if lit else Color(1, 1, 1, 0.8 * a))
	var knob := _bar.get_center() + Vector2(steer * (ends[1].x - ends[0].x) * 0.5, 0)
	draw_circle(knob, r * 0.82, Color(1, 1, 1, (0.9 if on else 0.6) * a))
	# round buttons with an icon and a word
	for b in _buttons:
		var held: bool = b.id != -1
		var c: Color = b.col
		var ready := true
		if p and b.action == "use_special":
			ready = p.sig.n >= 1
		var fill := Color(0.05, 0.05, 0.06, (0.55 if held else 0.38) * a)
		if b.action == "gun":
			fill = Color(0.3, 0.09, 0.03, (0.7 if held else 0.5) * a)
		draw_circle(b.centre, b.r * (0.94 if held else 1.0), fill)
		draw_arc(b.centre, b.r, 0, TAU, 48, Color(c.r, c.g, c.b, a * (1.0 if ready else 0.45)), 3.0 if b.action == "gun" else 2.5, true)
		if p and b.action == "turbo":
			draw_arc(b.centre, b.r - 5.0, -PI / 2, -PI / 2 + TAU * clampf(p.boost / 100.0, 0.0, 1.0), 40, Color(c.r, c.g, c.b, 0.95 * a), 3.5, true)
		if p and b.action == "use_special":
			if p.sig.n < p.sig.max:
				var per: float = 16.0 * Game.special_mul() * pow(0.8, int(p.upgrades.get("capacitor", 0)))
				draw_arc(b.centre, b.r - 5.0, -PI / 2, -PI / 2 + TAU * clampf(p.sig.t / per, 0.0, 1.0), 40, Color(c.r, c.g, c.b, 0.95 * a), 3.5, true)
			for k in int(p.sig.max):
				var pc: Vector2 = b.centre + Vector2((k - (p.sig.max - 1) * 0.5) * b.r * 0.32, -b.r * 0.62)
				draw_circle(pc, b.r * 0.09, Color(1, 0.85, 0.3, a) if k < p.sig.n else Color(1, 1, 1, 0.25 * a))
		var label: String = b.get("label", "")
		var iy: float = -b.r * 0.12 if label != "" else 0.0
		_icon(b.icon, b.centre + Vector2(0, iy), b.r * (0.42 if b.action == "gun" else 0.45), Color(1, 1, 1, (0.95 if held else 0.85) * a * (1.0 if ready else 0.5)))
		if label != "":
			_label(label, b.centre + Vector2(0, b.r * 0.52), int(clampf(b.r * (0.3 if b.action == "gun" else 0.3), 13.0, 32.0)), Color(1, 1, 1, 0.95 * a))
	# one button per carried item: icon, name and ammo; a tap fires it
	for it in _items:
		var held: bool = it.id != -1
		var col: Color = Data.WEAPONS[it.w].color
		draw_circle(it.centre, it.r * (0.94 if held else 1.0), Color(0.05, 0.05, 0.06, (0.55 if held else 0.4) * a))
		draw_arc(it.centre, it.r, 0, TAU, 40, Color(col.r, col.g, col.b, a), 2.5, true)
		var tex := ItemIcon.texture(it.w, self)
		var isz: float = it.r * 1.0
		draw_texture_rect(tex, Rect2(it.centre - Vector2(isz, isz) * 0.5 - Vector2(0, it.r * 0.12), Vector2(isz, isz)), false, Color(1, 1, 1, a))
		var nm: String = str(Data.WEAPONS[it.w].name).to_upper().get_slice(" ", 0)
		_label(nm.substr(0, 9), it.centre + Vector2(0, it.r * 0.56), int(clampf(it.r * 0.3, 13.0, 24.0)), Color(1, 1, 1, 0.95 * a))
		if p:
			var badge: Vector2 = it.centre + Vector2(it.r * 0.72, -it.r * 0.72)
			draw_circle(badge, it.r * 0.3, Color(1, 1, 1, 0.95))
			draw_arc(badge, it.r * 0.3, 0, TAU, 20, Color(0.07, 0.07, 0.07), 2.0, true)
			_label(str(p.weapons[it.w]), badge, int(clampf(it.r * 0.32, 11.0, 22.0)), Color(0.07, 0.07, 0.07))

## Simple line icons, sized by r (about half the button radius).
func _icon(kind: String, c: Vector2, r: float, col: Color) -> void:
	var w := maxf(2.0, r * 0.16)
	match kind:
		"fire":
			draw_arc(c, r * 0.75, 0, TAU, 32, col, w, true)
			for a in [0.0, PI / 2, PI, PI * 1.5]:
				var d := Vector2(cos(a), sin(a))
				draw_line(c + d * r * 0.45, c + d * r * 1.1, col, w, true)
			draw_circle(c, r * 0.14, col)
		"special":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0.15, -1.0) * r, c + Vector2(-0.55, 0.12) * r, c + Vector2(-0.05, 0.12) * r,
				c + Vector2(-0.2, 1.0) * r, c + Vector2(0.55, -0.15) * r, c + Vector2(0.05, -0.15) * r]), col)
		"turbo":
			for k in 2:
				var o := Vector2(0, (0.35 - k * 0.6) * r)
				draw_polyline(PackedVector2Array([c + o + Vector2(-0.6, 0.3) * r, c + o + Vector2(0, -0.3) * r, c + o + Vector2(0.6, 0.3) * r]), col, w, true)
		"drift":
			var ac := c + Vector2(0.1, 0.1) * r
			draw_arc(ac, r * 0.65, PI * 0.95, PI * 2.1, 24, col, w, true)
			var tip := ac + Vector2(cos(PI * 2.1), sin(PI * 2.1)) * r * 0.65
			draw_colored_polygon(PackedVector2Array([tip + Vector2(0.35, -0.05) * r, tip + Vector2(-0.25, -0.3) * r, tip + Vector2(-0.1, 0.35) * r]), col)
			draw_line(c + Vector2(-0.8, 0.8) * r, c + Vector2(-0.3, 0.8) * r, col, w * 0.7, true)
			draw_line(c + Vector2(-0.6, 0.55) * r, c + Vector2(-0.15, 0.55) * r, col, w * 0.7, true)
		"energy":
			var pts := PackedVector2Array()
			for k in 8:
				var a := TAU * k / 8.0 - PI / 2
				pts.append(c + Vector2(cos(a), sin(a)) * r * (1.0 if k % 2 == 0 else 0.4))
			draw_colored_polygon(pts, col)
		"shield":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -0.95) * r, c + Vector2(0.75, -0.6) * r, c + Vector2(0.6, 0.35) * r,
				c + Vector2(0, 0.95) * r, c + Vector2(-0.6, 0.35) * r, c + Vector2(-0.75, -0.6) * r]), col)
		"freeze":
			for k in 3:
				var a := PI * k / 3.0
				var d := Vector2(cos(a), sin(a)) * r * 0.95
				draw_line(c - d, c + d, col, w, true)
			draw_circle(c, r * 0.16, col)
		"jump":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -0.95) * r, c + Vector2(0.65, -0.2) * r, c + Vector2(-0.65, -0.2) * r]), col)
			draw_line(c + Vector2(0, -0.25) * r, c + Vector2(0, 0.45) * r, col, w * 1.4, true)
			draw_line(c + Vector2(-0.7, 0.85) * r, c + Vector2(0.7, 0.85) * r, col, w, true)
		"turn":
			draw_arc(c + Vector2(0, -0.1) * r, r * 0.5, PI, TAU, 20, col, w, true)
			draw_line(c + Vector2(0.5, -0.1) * r, c + Vector2(0.5, 0.75) * r, col, w, true)
			draw_line(c + Vector2(-0.5, -0.1) * r, c + Vector2(-0.5, 0.45) * r, col, w, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-0.85, 0.35) * r, c + Vector2(-0.15, 0.35) * r, c + Vector2(-0.5, 0.95) * r]), col)
		"brake":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-0.7, -0.35) * r, c + Vector2(0.7, -0.35) * r, c + Vector2(0, 0.6) * r]), col)
			draw_line(c + Vector2(-0.7, -0.75) * r, c + Vector2(0.7, -0.75) * r, col, w * 1.2, true)
		"pause":
			draw_rect(Rect2(c + Vector2(-0.5, -0.6) * r, Vector2(0.32, 1.2) * r), col)
			draw_rect(Rect2(c + Vector2(0.18, -0.6) * r, Vector2(0.32, 1.2) * r), col)
