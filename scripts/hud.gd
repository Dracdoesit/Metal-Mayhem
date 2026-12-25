class_name HUD
extends CanvasLayer
## In-match heads-up display: armor, turbo, energy, weapons, radar, kill feed, boss bar, pause menu.

signal resume
signal restart
signal quit

var M: MatchScene
var root: Control
var hp_bar: ProgressBar
var hp_num: Label
var boost_bar: ProgressBar
var energy_bar: ProgressBar
var en_bar: ProgressBar
var name_lbl: Label
var sig_lbl: Label
var wname: Label
var wammo: Label
var wcells := {}
var enemies_lbl: Label
var board_lbl: Label
var stage_lbl: Label
var missile_lbl: Label
var speed_lbl: Label
var feed_box: VBoxContainer
var toast_lbl: Label
var big_lbl: Label
var count_lbl: Label
var boss_box: Control
var boss_bar: ProgressBar
var boss_name: Label
var radar: Radar
var vignette: ColorRect
var reticle: Control
var pause_box: Control
var status_lbl: Label
var perks_lbl: Label
var _touch := TouchControls.wanted()
## Phone with the simple layout: a lighter HUD that leaves the middle of the screen to the game.
var _phone: bool = _touch and Game.settings.get("touch_layout", "simple") == "simple"
var combo_lbl: Label
var lives_lbl: Label
var score_lbl: Label
var sp_box: PanelContainer
var sp_lbl: Label
var sp_bar: ProgressBar
var _ready_t := 0.0
var arrows: Control
var _warn_t := 0.0
var _beep_t := 0.0
var _shown_score := 0.0
var _toast_t := 0.0
var _big_t := 0.0
var _dmg := 0.0
var _last_count := -1
var hitm: Control
var _hit_t := 0.0
var _hit_big := false

const ICONS := {"mg": "MG", "freeze": "Z", "shield": "S", "special": "★", "homing": "H", "fire": "F", "power": "P", "napalm": "N", "mines": "M", "ricochet": "R"}

func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS

func bind(m: MatchScene) -> void:
	M = m
	root = UI.full(Control.new())
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if OS.has_environment("MM_NOHUD"):
		visible = false
	add_child(root)
	# damage vignette
	vignette = ColorRect.new()
	UI.full(vignette)
	var sh := Shader.new()
	sh.code = "shader_type canvas_item; uniform float amt = 0.0; uniform vec3 col : source_color = vec3(0.8,0.05,0.02);\nvoid fragment(){ vec2 d = UV - 0.5; float r = dot(d,d)*2.2; COLOR = vec4(col, smoothstep(0.25, 1.0, r) * amt); }"
	var sm := ShaderMaterial.new()
	sm.shader = sh
	vignette.material = sm
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(vignette)
	_status_panel()
	arrows = UI.full(Control.new())
	arrows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrows.draw.connect(_draw_arrows)
	root.add_child(arrows)
	_weapon_panel()
	_special_meter()
	_top()
	radar = Radar.new()
	radar.M = m
	radar.custom_minimum_size = Vector2(230, 230)
	radar.size = Vector2(230, 230)
	radar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	radar.position = Vector2(-250, 20)
	radar.anchor_left = 1.0
	radar.anchor_right = 1.0
	radar.offset_left = -250
	radar.offset_right = -20
	radar.offset_top = 20
	radar.offset_bottom = 250
	root.add_child(radar)
	feed_box = VBoxContainer.new()
	feed_box.anchor_left = 1.0
	feed_box.anchor_right = 1.0
	feed_box.offset_left = -420
	feed_box.offset_right = -20
	feed_box.offset_top = 265
	feed_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	feed_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(feed_box)
	toast_lbl = UI.label("", 34, Color(1, 0.85, 0.4), true, 8)
	toast_lbl.anchor_left = 0.0
	toast_lbl.anchor_right = 1.0
	toast_lbl.anchor_top = 0.62
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(toast_lbl)
	big_lbl = UI.label("", 92, Color(1, 0.55, 0.12), true, 14)
	big_lbl.anchor_left = 0.0
	big_lbl.anchor_right = 1.0
	big_lbl.anchor_top = 0.3
	big_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big_lbl.pivot_offset = Vector2(800, 50)
	root.add_child(big_lbl)
	count_lbl = UI.label("", 180, Color(1, 0.9, 0.6), true, 18)
	count_lbl.anchor_left = 0.0
	count_lbl.anchor_right = 1.0
	count_lbl.anchor_top = 0.36
	count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(count_lbl)
	combo_lbl = UI.label("", 22, Color(0.6, 0.9, 1.0), true, 6)
	combo_lbl.anchor_left = 0.5
	combo_lbl.anchor_top = 0.7
	combo_lbl.offset_left = -100
	combo_lbl.offset_right = 100
	combo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(combo_lbl)
	hitm = Control.new()
	hitm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hitm.set_anchors_preset(Control.PRESET_CENTER)
	hitm.draw.connect(_draw_hitm)
	root.add_child(hitm)
	reticle = Reticle.new()
	reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(reticle)
	_pause_menu()

func _status_panel() -> void:
	var p := UI.panel()
	p.position = Vector2(24, 20)
	root.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var car: Car = M.player
	name_lbl = UI.label(car.def.car + ("" if _phone else "  ·  " + car.def.driver), 26, car.def.glow.lightened(0.2), true, 4)
	v.add_child(name_lbl)
	var h1 := HBoxContainer.new()
	v.add_child(h1)
	h1.add_child(UI.label("ARMOR", 22 if _phone else 16, Color(0.85, 0.85, 0.85), _phone))
	hp_bar = UI.bar(Color(0.2, 0.95, 0.35), 240 if _phone else 290, 30 if _phone else 22)
	h1.add_child(hp_bar)
	hp_num = UI.label("100", 30 if _phone else 20, Color.WHITE, true, 4 if _phone else 0)
	h1.add_child(hp_num)
	var h2 := HBoxContainer.new()
	v.add_child(h2)
	h2.visible = Car.TURBO
	h2.add_child(UI.label("TURBO", 22 if _phone else 16, Color(0.85, 0.85, 0.85), _phone))
	boost_bar = UI.bar(Color(0.25, 0.6, 1.0), 240 if _phone else 290, 16 if _phone else 12)
	h2.add_child(boost_bar)
	var h3 := HBoxContainer.new()
	v.add_child(h3)
	h3.add_child(UI.label("ENERGY", 16, Color(0.8, 0.8, 0.8), false))
	energy_bar = UI.bar(Color(0.75, 0.35, 1.0), 290, 12)
	h3.add_child(energy_bar)
	# the simple phone layout has no energy moves, so the meter would only be clutter
	h3.visible = not _phone
	# key hints mean nothing on a phone: the touch ENERGY wheel shows the moves instead
	if not TouchControls.wanted():
		v.add_child(UI.label("%s SHIELD 50 · %s FREEZE 35 · %s JUMP 15" % [_key_name("energy_shield"), _key_name("energy_freeze"), _key_name("energy_jump")], 14, Color(0.78, 0.65, 1.0), false))
	lives_lbl = UI.label("", 24 if _phone else 18, Color(1, 0.85, 0.5), true, 4 if _phone else 0)
	v.add_child(lives_lbl)
	status_lbl = UI.label("", 24 if _phone else 18, Color(0.6, 0.9, 1.0), true, 4 if _phone else 0)
	v.add_child(status_lbl)
	status_lbl.visible = false
	perks_lbl = UI.label("", 14, Color(1.0, 0.75, 0.35), false)
	perks_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	perks_lbl.custom_minimum_size = Vector2(360, 0)
	v.add_child(perks_lbl)
	perks_lbl.visible = false

## Special meter, just above the weapon bar: name, key, charges and a recharge bar.
func _special_meter() -> void:
	sp_box = UI.panel(Color(0.08, 0.04, 0.12, 0.85), Color(1, 0.8, 0.2, 0.9))
	sp_box.anchor_left = 0.5
	sp_box.anchor_right = 0.5
	sp_box.anchor_top = 1.0
	sp_box.anchor_bottom = 1.0
	sp_box.offset_left = -300
	sp_box.offset_right = 300
	sp_box.offset_top = -186
	sp_box.offset_bottom = -136
	root.add_child(sp_box)
	# on a phone the bolt button shows the charges and the recharge itself
	sp_box.visible = not _phone
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 10)
	sp_box.add_child(h)
	h.add_child(ItemIcon.make("special", 34))
	sp_lbl = UI.label("", 22, Color(1, 0.85, 0.3), true, 4)
	h.add_child(sp_lbl)
	sp_bar = UI.bar(Color(1, 0.75, 0.15), 140, 12)
	h.add_child(sp_bar)

func _edge_arrow(cam: Camera3D, vs: Vector2, ctr: Vector2, wp: Vector3, d: float, col: Color, sz: float, tag: String) -> void:
	var behind := cam.is_position_behind(wp)
	var sp := cam.unproject_position(wp)
	if not behind and sp.x > 40 and sp.x < vs.x - 40 and sp.y > 40 and sp.y < vs.y - 40:
		arrows.draw_string(UI.title_font(), sp - Vector2(40, 30), tag + str(int(d)) + "m", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, col)
		return
	var dir := (sp - ctr) * (-1.0 if behind else 1.0)
	if dir.length() < 1.0:
		dir = Vector2(0, 1)
	dir = dir.normalized()
	var r := Vector2(vs.x * 0.5 - 70, vs.y * 0.5 - 90)
	var pos := ctr + dir * (1.0 / sqrt(pow(dir.x / r.x, 2) + pow(dir.y / r.y, 2)))
	var perp := Vector2(-dir.y, dir.x)
	var pts := PackedVector2Array([pos + dir * sz, pos - dir * sz * 0.6 + perp * sz * 0.7, pos - dir * sz * 0.25, pos - dir * sz * 0.6 - perp * sz * 0.7])
	arrows.draw_colored_polygon(pts, col)
	arrows.draw_string(UI.title_font(), pos - dir * sz * 1.9 - Vector2(40, -6), tag + str(int(d)) + "m", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)

## A missile homing on the player: beeping alarm, red screen edge and a red arrow at it.
func _missile_warning(dt: float) -> void:
	var p: Car = M.player
	_warn_t = maxf(0.0, _warn_t - dt)
	if p == null or p.dead:
		missile_lbl.hide()
		stage_lbl.visible = not _phone
		return
	var close := 1e9
	var behind := false
	for pr in get_tree().get_nodes_in_group("proj"):
		if pr.target == p and pr.shooter != p and is_instance_valid(pr):
			var distance: float = pr.global_position.distance_to(p.global_position)
			if distance < close:
				close = distance
				behind = p.forward().dot(pr.global_position - p.global_position) < 0.0
	if close < 90.0:
		_warn_t = 0.25
		missile_lbl.text = "MISSILE BEHIND  •  TURN HARD" if behind else "MISSILE INBOUND  •  TURN HARD"
		_beep_t -= dt
		if _beep_t <= 0.0:
			_beep_t = clampf(close / 120.0, 0.12, 0.6)
			Sfx.play("click", null, 2.0, 1.8)

	missile_lbl.visible = _warn_t > 0.0
	stage_lbl.visible = not missile_lbl.visible and not _phone

func _draw_missiles(cam: Camera3D, vs: Vector2, ctr: Vector2) -> void:
	var p: Car = M.player
	var n := 0
	for pr in get_tree().get_nodes_in_group("proj"):
		if pr.target == p and pr.shooter != p and is_instance_valid(pr):
			var d: float = pr.global_position.distance_to(p.global_position)
			if d < 90.0:
				_edge_arrow(cam, vs, ctr, pr.global_position, d, Color(1, 0.1, 0.1, 1.0), 30.0, "MISSILE ")
				n += 1
	if n > 0:
		var a := 0.25 + 0.2 * sin(Time.get_ticks_msec() * 0.03)
		var c := Color(1, 0.05, 0.05, a)
		arrows.draw_rect(Rect2(0, 0, vs.x, 14), c)
		arrows.draw_rect(Rect2(0, vs.y - 14, vs.x, 14), c)
		arrows.draw_rect(Rect2(0, 0, 14, vs.y), c)
		arrows.draw_rect(Rect2(vs.x - 14, 0, 14, vs.y), c)

## Tags over cars on screen: FINISH IT on nearly-wrecked enemies, REVENGE on the one that got you.
func _draw_tags(cam: Camera3D, vs: Vector2) -> void:
	var p: Car = M.player
	for c in M.cars:
		if c == p or c.dead or c.cloak > 0.0:
			continue
		var d := c.global_position.distance_to(p.global_position)
		if d > 150.0:
			continue
		var wp := c.center() + Vector3(0, 3.2, 0)
		if cam.is_position_behind(wp):
			continue
		var sp := cam.unproject_position(wp)
		if sp.x < 0 or sp.x > vs.x or sp.y < 0 or sp.y > vs.y:
			continue
		var y := sp.y
		if c == M.nemesis:
			arrows.draw_string(UI.title_font(), Vector2(sp.x - 50, y), "REVENGE", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.3, 0.9))
			y -= 24
		if c.hp < c.max_hp * 0.25 and not c.is_boss:
			var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.02)
			arrows.draw_string(UI.title_font(), Vector2(sp.x - 46, y), "FINISH IT", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.25, 0.1, pulse))

## Arrows at the screen edge for enemies that are close but out of view, and for mission
## targets at any distance.
func _draw_arrows() -> void:
	var p: Car = M.player
	if p == null or p.dead or M.cam == null:
		return
	var cam: Camera3D = M.cam
	var vs := arrows.size
	var ctr := vs * 0.5
	var list := []
	for c in M.cars:
		if c == p or c.dead or c.cloak > 0.0:
			continue
		var d := c.global_position.distance_to(p.global_position)
		if c.marked or c.is_boss or d < 110.0:
			list.append([d, c])
	list.sort_custom(func(a, b): return a[0] < b[0])
	_draw_tags(cam, vs)
	_draw_missiles(cam, vs, ctr)
	if M.nemesis and is_instance_valid(M.nemesis) and not M.nemesis.dead and M.nemesis.cloak <= 0.0:
		var nd: float = M.nemesis.global_position.distance_to(p.global_position)
		if nd >= 110.0:
			_edge_arrow(cam, vs, ctr, M.nemesis.center(), nd, Color(1, 0.3, 0.9, 0.95), 22.0, "REVENGE ")
	if p.hp < p.max_hp * 0.35:
		var hp_pad = M.nearest_pad(p.global_position, ["health"])
		if hp_pad != null:
			_edge_arrow(cam, vs, ctr, hp_pad.pos + Vector3(0, 1, 0), p.global_position.distance_to(hp_pad.pos), Color(0.3, 1, 0.4, 0.95), 26.0, "REPAIR ")
	var shown := 0
	for e in list:
		var c: Car = e[1]
		if shown >= 5 and not c.marked:
			continue
		var wp := c.center()
		var behind := cam.is_position_behind(wp)
		var sp := cam.unproject_position(wp)
		if not behind and sp.x > 40 and sp.x < vs.x - 40 and sp.y > 40 and sp.y < vs.y - 40:
			continue
		var dir := (sp - ctr)
		if behind:
			dir = -dir
		if dir.length() < 1.0:
			dir = Vector2(0, 1)
		dir = dir.normalized()
		# push to an ellipse just inside the screen edge
		var r := Vector2(vs.x * 0.5 - 70, vs.y * 0.5 - 90)
		var t := 1.0 / sqrt(pow(dir.x / r.x, 2) + pow(dir.y / r.y, 2))
		var pos := ctr + dir * t
		var big: bool = c.marked or c.is_boss
		var col := Color(1, 0.15, 0.1, 0.95) if big else Color(1, 0.55, 0.15, 0.85)
		var sz := (26.0 if big else 18.0) * clampf(1.4 - e[0] / 140.0, 0.7, 1.3)
		var perp := Vector2(-dir.y, dir.x)
		var pts := PackedVector2Array([pos + dir * sz, pos - dir * sz * 0.6 + perp * sz * 0.7, pos - dir * sz * 0.25, pos - dir * sz * 0.6 - perp * sz * 0.7])
		arrows.draw_colored_polygon(pts, col)
		arrows.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0, 0, 0, 0.8), 2.0, true)
		arrows.draw_string(UI.title_font(), pos - dir * sz * 1.9 - Vector2(18, -6), str(int(e[0])) + "m", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)
		shown += 1

func special_ready() -> void:
	_ready_t = 2.5
	toast("SPECIAL READY!  Press " + _sp_key())
	Sfx.play("pickup", null, 2.0, 1.4)

func _sp_key() -> String:
	return Game.bind_name(Game.binds_of("use_special")[0])

## First matches: explain the driver's special and how it charges.
func special_tip() -> void:
	var p := UI.panel(Color(0.06, 0.03, 0.1, 0.92), Color(1, 0.8, 0.2, 0.95))
	p.position = Vector2(24, 198)
	root.add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	var d: Dictionary = M.player.def
	v.add_child(UI.label(d.get("sp", "SPECIAL"), 23, Color(1, 0.8, 0.2), true, 5))
	var l := UI.label(d.get("spd", ""), 19, Color(0.95, 0.93, 0.9))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(370, 0)
	v.add_child(l)
	var l2 := UI.label(("Tap the bolt button" if _touch else "[%s] Activate" % _sp_key()) + "  •  2 charges max\nRecharge over time or with a kill.", 19, Color(0.6, 1, 0.65), true)
	l2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l2.custom_minimum_size = Vector2(370, 0)
	v.add_child(l2)
	var tw := p.create_tween()
	tw.tween_interval(9.0)
	tw.tween_property(p, "modulate:a", 0.0, 0.8)
	tw.tween_callback(p.queue_free)

func _weapon_panel() -> void:
	var p := UI.panel()
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.anchor_top = 1.0
	p.anchor_bottom = 1.0
	p.offset_left = -440
	p.offset_right = 440
	p.offset_top = -128
	p.offset_bottom = -20
	# the phone layout fires items from their own buttons, so the bar is not shown at all
	p.visible = not _phone
	if _phone:
		# shrink to the weapons actually carried, centred, and leave room for both thumbs
		p.offset_left = 0
		p.offset_right = 0
		p.offset_top = -10
		p.offset_bottom = -10
		p.grow_horizontal = Control.GROW_DIRECTION_BOTH
		p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(p)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(v)
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(top)
	wname = UI.label("", 30 if _phone else 28, Color(1, 0.8, 0.3), true, 4)
	top.add_child(wname)
	wammo = UI.label("", 30 if _phone else 26, Color.WHITE, true, 4)
	top.add_child(wammo)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	for w in Data.WEAPON_ORDER:
		var cell := PanelContainer.new()
		cell.custom_minimum_size = Vector2(96, 76) if _phone else Vector2(76, 58)
		cell.add_theme_stylebox_override("panel", UI.panel_style(Color(0.1, 0.08, 0.07, 0.8), Color(0.3, 0.25, 0.2), 1))
		var hb := HBoxContainer.new()
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		cell.add_child(hb)
		var col: Color = Color(1, 0.8, 0.2) if w == "special" else (Color(1, 0.95, 0.8) if w == "mg" else Data.WEAPONS[w].color)
		hb.add_theme_constant_override("separation", 2)
		hb.add_child(ItemIcon.make(w, 60 if _phone else 48))
		var n := UI.label("", 28 if _phone else 20, Color.WHITE, true, 3)
		hb.add_child(n)
		row.add_child(cell)
		wcells[w] = {"cell": cell, "n": n, "col": col, "on": UI.panel_style(Color(0.35, 0.12, 0.03, 0.9), col, 3), "off": cell.get_theme_stylebox("panel"), "state": false}
	speed_lbl = UI.label("0", 46, Color(1, 1, 1, 0.9), true, 6)
	speed_lbl.anchor_left = 1.0
	speed_lbl.anchor_right = 1.0
	speed_lbl.anchor_top = 1.0
	speed_lbl.anchor_bottom = 1.0
	speed_lbl.offset_left = -260
	speed_lbl.offset_right = -40
	speed_lbl.offset_top = -100
	speed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(speed_lbl)
	# the FIRE button lives there on a phone
	speed_lbl.visible = not _touch

func _top() -> void:
	var p := UI.panel()
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.offset_left = -200
	p.offset_right = 200
	p.offset_top = 20
	root.add_child(p)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(v)
	stage_lbl = UI.label(M.level.name, 18, Color(0.85, 0.75, 0.6), true)
	stage_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(stage_lbl)
	stage_lbl.visible = not _phone
	# Temporarily use the arena name slot so alerts never cover the car.
	missile_lbl = UI.label("", 22, Color(1, 0.32, 0.22), true, 4)
	missile_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	missile_lbl.hide()
	v.add_child(missile_lbl)
	enemies_lbl = UI.label("", 34 if _phone else 30, Color(1, 0.45, 0.2), true, 4)
	enemies_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(enemies_lbl)
	if Net.online:
		# online scoreboard, under the radar
		var bp := UI.panel()
		bp.anchor_left = 1.0
		bp.anchor_right = 1.0
		bp.offset_left = -260
		bp.offset_right = -20
		bp.offset_top = 236
		root.add_child(bp)
		board_lbl = UI.label("", 18, Color(1, 0.9, 0.8), true)
		bp.add_child(board_lbl)
	score_lbl = UI.label("SCORE 0", 28 if _phone else 24, Color(1, 0.9, 0.5), true, 4)
	score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(score_lbl)
	boss_box = VBoxContainer.new()
	boss_box.anchor_left = 0.5
	boss_box.anchor_right = 0.5
	boss_box.offset_left = -420
	boss_box.offset_right = 420
	boss_box.offset_top = 130
	boss_box.visible = false
	root.add_child(boss_box)
	boss_name = UI.label("", 30, Color(1, 0.3, 0.15), true, 6)
	boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_box.add_child(boss_name)
	boss_bar = UI.bar(Color(0.95, 0.15, 0.1), 840, 20)
	boss_box.add_child(boss_bar)

func _pause_menu() -> void:
	pause_box = UI.full(ColorRect.new())
	(pause_box as ColorRect).color = Color(0, 0, 0, 0.6)
	pause_box.visible = false
	root.add_child(pause_box)
	var c := CenterContainer.new()
	UI.full(c)
	pause_box.add_child(c)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	c.add_child(v)
	var t := UI.label("PAUSED", 80, Color(1, 0.55, 0.12), true, 10)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var b1 := UI.button("RESUME")
	b1.pressed.connect(func(): resume.emit())
	v.add_child(b1)
	var b2 := UI.button("RESTART MATCH")
	b2.pressed.connect(func(): restart.emit())
	v.add_child(b2)
	var b3 := UI.button("QUIT TO MENU")
	b3.pressed.connect(func(): quit.emit())
	v.add_child(b3)
	var bf := UI.button("SEND FEEDBACK", 22)
	var fb_note := UI.label("", 16, Color(0.8, 0.8, 0.8))
	bf.pressed.connect(func():
		Game.open_feedback("%s match, %s" % [Game.mode, Game.battle_level if Game.mode == "battle" else "stage %d" % (Game.stage + 1)])
		fb_note.text = "Opens on GitHub in a new tab. If not: " + Game.FEEDBACK_HOME)
	v.add_child(bf)
	v.add_child(fb_note)
	# keyboard help means nothing on a phone
	if not _touch:
		var help := UI.label(Controls.text(), 16, Color(0.8, 0.8, 0.8))
		v.add_child(help)

## Endless Mayhem perk draft: the match is paused; picking a card resumes it.
var draft_box: Control

func show_draft(next_wave: int, cards: Array, cb: Callable) -> void:
	if draft_box:
		draft_box.queue_free()
	draft_box = UI.full(ColorRect.new())
	(draft_box as ColorRect).color = Color(0, 0, 0, 0.7)
	root.add_child(draft_box)
	var c := CenterContainer.new()
	UI.full(c)
	draft_box.add_child(c)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	c.add_child(v)
	var t := UI.label("CHOOSE A PERK", 64, Color(1, 0.55, 0.12), true, 10)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var sub := UI.label("WAVE %d IS COMING%s" % [next_wave, "  ·  BOSS WAVE" if next_wave % 4 == 0 else ""], 26, Color(1, 0.35, 0.25) if next_wave % 4 == 0 else Color(0.85, 0.85, 0.85), true)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	v.add_child(row)
	var first: Button
	for i in cards.size():
		var cd: Dictionary = cards[i]
		var b := UI.button("%d\n%s\n\n%s" % [i + 1, cd.name, cd.desc], 20)
		b.custom_minimum_size = Vector2(300, 220)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if cd.id == "repair":
			b.add_theme_stylebox_override("normal", UI.panel_style(Color(0.05, 0.12, 0.06, 0.95), Color(0.4, 0.9, 0.4), 2))
		var id: String = cd.id
		b.pressed.connect(func():
			Sfx.play("select")
			draft_box.queue_free()
			draft_box = null
			cb.call(id))
		row.add_child(b)
		if first == null:
			first = b
	var hint := UI.label("Click a card or press 1–%d" % cards.size(), 18, Color(0.7, 0.7, 0.7))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hint)
	first.grab_focus()
	draft_box.set_meta("buttons", row.get_children())

func _draft_key(e: InputEvent) -> bool:
	if draft_box == null or not (e is InputEventKey) or not e.pressed or e.echo:
		return false
	var k: int = (e as InputEventKey).physical_keycode - KEY_1
	var bs: Array = draft_box.get_meta("buttons")
	if k >= 0 and k < bs.size():
		get_viewport().set_input_as_handled()
		(bs[k] as Button).pressed.emit()
		return true
	return false

## Esc while paused: the match itself is frozen, so the HUD (which keeps running) resumes it.
func _unhandled_input(e: InputEvent) -> void:
	if _draft_key(e):
		return
	if draft_box != null:
		return
	if get_tree().paused and e.is_action_pressed("pause") and M and M.state != "end":
		get_viewport().set_input_as_handled()
		M._resume()

func is_paused() -> bool:
	return pause_box.visible

func show_pause(on: bool) -> void:
	pause_box.visible = on
	if on:
		(pause_box.get_child(0).get_child(0).get_child(1) as Button).grab_focus()

func show_boss(c: Car) -> void:
	boss_box.visible = true
	boss_name.text = c.def.car

func rebuild_targets() -> void:
	pass

func tick(dt: float) -> void:
	var p := M.player
	hp_bar.value = p.hp / p.max_hp * 100.0
	var r := p.hp / p.max_hp
	(hp_bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = Color(0.2, 0.95, 0.35).lerp(Color(1, 0.15, 0.05), 1.0 - r) if r > 0.25 else Color(1, 0.1, 0.05) * (0.7 + 0.3 * sin(Time.get_ticks_msec() * 0.015))
	hp_num.text = str(int(ceil(p.hp)))
	boost_bar.value = p.boost
	energy_bar.value = p.energy
	lives_lbl.text = ("KILLS: %d" % int(Net.scores.get(Net.me(), {}).get("kills", 0))) if Net.online else "LIVES: " + str(M.lives + (0 if p.dead else 1))
	var st := []
	if p.frozen > 0.0:
		st.append("FROZEN")
	if p.burn > 0.0:
		st.append("BURNING")
	if p.stun > 0.0:
		st.append("SHORTED")
	if p.cloak > 0.0:
		st.append("CLOAKED")
	if p.shield > 0.0:
		st.append("SHIELD")
	status_lbl.text = "  ".join(st)
	status_lbl.visible = status_lbl.text != ""
	# active perks and Endless upgrade levels
	var pl := []
	for pk in p.perks:
		pl.append(Data.PERKS[pk].name)
	for uk in p.upgrades:
		pl.append("%s ×%d" % [MatchScene.E_UPGRADES[uk].name, p.upgrades[uk]])
	var ptxt := " · ".join(pl)
	if perks_lbl.text != ptxt:
		perks_lbl.text = ptxt
		perks_lbl.visible = ptxt != ""
	var w := p.sel
	if w == "mg":
		wname.text = "MACHINE GUN  "
		wammo.text = "∞"
	elif w == "special":
		wname.text = p.def.sp + "  "
		wammo.text = ("x" + str(p.sig.n)) if p.sig.n > 0 else ("CHARGING " + str(int(p.sig.t / (16.0 * Game.special_mul()) * 100.0)) + "%")
	else:
		wname.text = Data.WEAPONS[w].name + "  "
		wammo.text = "x" + str(p.weapons[w])
	for k in wcells:
		var n: int = 1 if k == "mg" else (p.sig.n if k == "special" else p.weapons[k])
		var c: Dictionary = wcells[k]
		c.n.text = "" if k == "mg" else (str(n) if n > 0 else "")
		c.cell.modulate = Color(1, 1, 1, 1.0 if n > 0 else 0.35)
		if _phone:
			# only what can be fired right now; the bolt button covers the special
			var show: bool = k != "special" and (n > 0 or k == w)
			if c.cell.visible != show:
				c.cell.visible = show
		if c.state != (k == w):
			c.state = k == w
			c.cell.add_theme_stylebox_override("panel", c.on if c.state else c.off)
	var left := M.enemies_remaining()
	if Net.online:
		var tl: float = M.online_time_left()
		enemies_lbl.text = "TIME %d:%02d   ·   FIRST TO %d KILLS" % [int(tl) / 60, int(tl) % 60, Net.kill_limit]
		if board_lbl:
			var lines := []
			var rank := 1
			for e in Net.ranking():
				lines.append("%d. %s   %d" % [rank, e[1].to_upper().substr(0, 12), e[2]] + ("  ◄" if e[0] == Net.me() else ""))
				rank += 1
			board_lbl.text = "\n".join(lines)
	elif M.endless:
		var here: int = M.enemies_left()
		enemies_lbl.text = "WAVE %d  ·  %d LEFT" % [M.e_wave, here + M.e_queue] + ("  ·  BOSS" if M.boss and not M.boss.dead else "")
	elif not M.mission.is_empty():
		enemies_lbl.text = M.objective_text()
	else:
		var here: int = M.enemies_left()
		var coming: int = left - here
		if M.boss and not M.boss.dead:
			enemies_lbl.text = "BOSS"
		elif coming > 0:
			enemies_lbl.text = "%d %s  ·  %d INCOMING" % [here, "ENEMY" if here == 1 else "ENEMIES", coming]
		else:
			enemies_lbl.text = str(left) + (" ENEMY LEFT" if left == 1 else " ENEMIES LEFT")
	speed_lbl.text = str(int(absf(p.fwd_speed()) * 3.6)) + " KM/H"
	arrows.queue_redraw()
	_missile_warning(dt)
	var per: float = 16.0 * Game.special_mul()
	sp_lbl.text = "%s  %s  %s" % [p.def.get("sp", "SPECIAL"), "" if _touch else "[%s] " % _sp_key(), ("READY x%d" % p.sig.n) if p.sig.n > 0 else "CHARGING"]
	sp_bar.value = 100.0 if p.sig.n >= p.sig.max else p.sig.t / per * 100.0
	_ready_t -= dt
	sp_box.modulate = Color(1, 1, 1, 1) * (1.0 + (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.02)) * 0.6 if _ready_t > 0.0 else 1.0)
	sp_box.modulate.a = 1.0
	_shown_score = move_toward(_shown_score, M.st.score, maxf(40.0, absf(M.st.score - _shown_score) * 6.0) * dt)
	score_lbl.text = "SCORE " + str(int(_shown_score)) + ("    x" + str(M.mult).trim_suffix(".0") + " COMBO" if M.mult > 1.0 else "")
	if M.boss:
		boss_bar.value = M.boss.hp / M.boss.max_hp * 100.0
		boss_box.visible = not M.boss.dead
	# combo buffer
	# timers
	if _toast_t > 0.0:
		_toast_t -= dt
		toast_lbl.modulate.a = clampf(_toast_t * 3.0, 0.0, 1.0)
	if _big_t > 0.0:
		_big_t -= dt
		big_lbl.modulate.a = clampf(_big_t * 2.5, 0.0, 1.0)
	if count_lbl.modulate.a > 0.0:
		count_lbl.modulate.a = maxf(0.0, count_lbl.modulate.a - dt * 1.2)
	_dmg = maxf(0.0, _dmg - dt * 1.5)
	var low := (1.0 - r) * 0.35 if r < 0.35 else 0.0
	(vignette.material as ShaderMaterial).set_shader_parameter("amt", clampf(_dmg + low, 0.0, 1.0))
	# lock-on reticle
	var lk: Car = null
	var mis := w in ["homing", "fire", "power"]
	if not p.dead and mis:
		lk = M.missile_target(p, {"homing": 1.2, "fire": 0.62, "power": 0.9}[w], 140.0 if w == "fire" else 170.0)
	elif not p.dead and w == "special" and p.def.get("power", "") in ["swarm", "mortar"]:
		lk = M.forward_target(p, 0.9, 150.0)
	if lk == null and not p.dead:
		lk = M.forward_target(p, 0.22, 110.0)
	(reticle as Reticle).set_target(lk, M.cam, lk != null and mis)
	radar.queue_redraw()
	if _hit_t > 0.0:
		_hit_t -= dt
		hitm.queue_redraw()

func hit_marker(big: bool) -> void:
	_hit_t = 0.18 if not big else 0.3
	_hit_big = big
	Sfx.play("click", null, -14.0 if not big else -4.0, 2.2 if not big else 1.4)
	hitm.queue_redraw()

func _draw_hitm() -> void:
	if _hit_t <= 0.0:
		return
	var s := 14.0 if not _hit_big else 22.0
	var col := Color(1, 1, 1, clampf(_hit_t * 6.0, 0.0, 1.0)) if not _hit_big else Color(1, 0.3, 0.1, clampf(_hit_t * 5.0, 0.0, 1.0))
	var c := Vector2(0, -60)
	for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		hitm.draw_line(c + d * s * 0.5, c + d * s * 1.3, col, 3.0)

## "+200 x2" rising under the kill callout.
func score_pop(pts: int, tag: String) -> void:
	var l := UI.label("+" + str(pts) + ("  " + tag if tag != "" else ""), 54 if tag != "" else 44, Color(1, 0.85, 0.2) if tag != "" else Color(1, 1, 1), true, 10)
	l.anchor_left = 0.0
	l.anchor_right = 1.0
	l.anchor_top = 0.42
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(l)
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 70.0, 1.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.7)
	tw.chain().tween_callback(l.queue_free)

func toast(msg: String) -> void:
	toast_lbl.text = msg
	_toast_t = 1.6
	toast_lbl.modulate.a = 1.0

func big(msg: String, dur := 1.2) -> void:
	big_lbl.text = msg
	_big_t = dur
	big_lbl.modulate.a = 1.0
	big_lbl.scale = Vector2(1.3, 1.3)
	var tw := create_tween()
	tw.tween_property(big_lbl, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func countdown(n: int) -> void:
	if n == _last_count:
		return
	_last_count = n
	count_lbl.text = str(n)
	count_lbl.modulate.a = 1.0
	Sfx.play("select", null, -2.0, 0.8 + n * 0.1)

func weapon_fired(_w: String) -> void:
	pass

func damage_flash(a: float) -> void:
	_dmg = minf(1.0, _dmg + a * 0.7)

func feed(killer: String, victim: String, by_player: bool, of_player: bool) -> void:
	var p := UI.panel(Color(0.05, 0.04, 0.04, 0.75), Color(1, 0.4, 0.1, 0.8) if by_player else Color(0.4, 0.4, 0.4, 0.5))
	var hb := HBoxContainer.new()
	p.add_child(hb)
	hb.add_child(UI.label(killer, 20, Color(1, 0.8, 0.3) if by_player else Color(0.9, 0.9, 0.9), true))
	hb.add_child(UI.label("  ✖  ", 20, Color(1, 0.3, 0.1), true))
	hb.add_child(UI.label(victim, 20, Color(1, 0.3, 0.2) if of_player else Color(0.9, 0.9, 0.9), true))
	feed_box.add_child(p)
	while feed_box.get_child_count() > 5:
		feed_box.get_child(0).queue_free()
		feed_box.remove_child(feed_box.get_child(0))
	var tw := create_tween()
	tw.tween_interval(6.0)
	tw.tween_property(p, "modulate:a", 0.0, 1.0)
	tw.tween_callback(p.queue_free)


## The first keyboard key bound to an action, for on-screen hints.
func _key_name(action: String) -> String:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			return OS.get_keycode_string((e as InputEventKey).physical_keycode)
	return "?"
