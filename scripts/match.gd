class_name MatchScene
extends Node3D
## One fight: builds the arena, spawns cars, runs weapons, pickups, hazards, camera and rules.

signal finished(result: String, stats: Dictionary)
signal quit_requested
signal restart_requested

static var current: MatchScene

var level_key := ""
var level: Dictionary
var arena: Arena
var fx: FX
var hud: HUD
var cam: Camera3D
var cars: Array[Car] = []
var player: Car
var boss: Car
var ais: Array[AIDriver] = []
var state := "intro"
var state_t := 0.0
var match_time := 0.0
var bullets: Array = []
var bullet_pool: Array[MeshInstance3D] = []
var touch: TouchControls
var charges: Array = []
var mines: Array = []
var fires: Array = []
var drops: Array = []
var shake_amt := 0.0
var combo_buf := ""
var combo_t := 0.0
var result := ""
var ball_cd := {}
var _cam_yaw := 0.0
var _cam_pos := Vector3.ZERO
var _look_back := false
var _intro_len := 3.6
var _warm_done := false
var _smooth_frames := 0
var _warm_ms := 0
var _item_sent := false
var _warm_start_ms := 0
var _warm_lbl: Label
var mflash := {}
var streak := 0
var streak_t := 0.0
var _dmg_acc := {}
var _land_bump := 0.0
var _was_air := 0.0
var _roll := 0.0
var speed_lines: GPUParticles3D
var muzzle_light: OmniLight3D
var reinforce: Array = []      # sizes of the reinforcement waves still to come
var wave_t := -1.0
var _model_cache: Array = []
var lives := 2               # extra lives: a wrecked player respawns while any remain
var _respawn_t := -1.0
## Player's match stats, scored on the results screen and fed into challenges.
var st := {"kills": 0, "best_streak": 0, "doubles": 0, "dmg": 0.0, "missiles": 0, "specials": 0, "pickups": 0, "score": 0, "lives_lost": 0, "revenges": 0}
var mult := 1.0
var nemesis: Car             # the car that last wrecked the player
var _sig_last := 1
## Mission mode: the mission's definition, the clock and the objective cars.
var mission := {}
var m_time := 0.0
var marked: Array[Car] = []
var air := {"flights": 0, "longest": 0.0, "vy": 0.0}   # test stats: how often cars leave the ground
var _air_t := {}
# tire marks: a ring buffer of dark strips laid behind sliding wheels
const SKID_N := 900
var _skid: MultiMesh
var _skid_i := 0
var _skid_t := 0.0
var _skid_last := {}

func setup(lvl: String, player_key: String, foe_keys: Array, boss_key := "") -> void:
	current = self
	level_key = lvl
	level = Data.level(lvl)
	fx = FX.new()
	fx.quality_high = Game.hq()
	add_child(fx)
	var t_b := Time.get_ticks_msec()
	arena = Arena.new()
	add_child(arena)
	arena.build(lvl)
	var t_l := Time.get_ticks_msec()
	if Game.lite():
		_lighten_arena()
	print("LOADTIME build=%dms lighten=%dms" % [t_l - t_b, Time.get_ticks_msec() - t_l])
	# bullets
	var bm := MK.glow(Color(1.0, 0.8, 0.35), 9.0)
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(0.09, 0.09, 3.2)
	for i in 220:
		var mi := MeshInstance3D.new()
		mi.mesh = bmesh
		mi.material_override = bm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		bullet_pool.append(mi)
	# player
	var sp := arena.spawn_points
	var n := sp.size()
	var order: Array = []
	# spread cars evenly over the valid spawn points
	var count := foe_keys.size() + 1
	for i in count:
		order.append(int(float(i) * n / count) % n)
	# city maps: enemies start within a few blocks of the player, not across the whole city,
	# so the first fight comes within seconds
	if arena.district and n > count + 2:
		var p0: Vector3 = sp[order[0]]
		var near := range(n).filter(func(k): return sp[k].distance_to(p0) > 70.0)
		near.sort_custom(func(a, b): return sp[a].distance_to(p0) < sp[b].distance_to(p0))
		for i in range(1, count):
			order[i] = near[mini(i - 1, near.size() - 1)] if near.size() > 0 else order[i]
	player = _spawn(player_key, true, sp[order[0]], 1.25, arena.spawn_heads[order[0]])
	# the garage perk rides along in offline modes; Endless drafts its own
	if Game.mode in ["tour", "mission", "battle"] and not Net.online and Game.equipped_perk() != "":
		_add_perk(player, Game.equipped_perk())
	var D: Dictionary = Game.diff()
	var idx := 1
	for k in foe_keys:
		var oi: int = order[idx]
		idx += 1
		_spawn(k, false, sp[oi], D.hp, arena.spawn_heads[oi])
	if Game.mode == "endless":
		endless = true
	elif Game.mode == "mission":
		_mission_setup(player_key, D)
	# district arenas: extra waves roll in from the streets as the field thins out
	elif arena.district and boss_key == "" and Game.mode != "online":
		var waves := 2 if foe_keys.size() <= 5 else 3
		for i in waves:
			reinforce.append(3)
	if boss_key != "":
		var bi: int = (order[0] + n / 2) % n
		boss = _spawn(boss_key, false, sp[bi] * 0.85, D.boss, arena.spawn_heads[bi])
	_skid_setup()
	cam = Camera3D.new()
	cam.fov = 70.0
	cam.far = 900.0
	if Game.lite() and TouchControls.wanted():
		# phones in a browser: draw out to 300 m and fade the distance into haze, which
		# about halves what each frame has to draw in the big city maps
		cam.far = 300.0
		var env: Environment = arena.env
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_depth_begin = 150.0
		env.fog_depth_end = 295.0
		env.fog_density = 1.0
		env.fog_sky_affect = 0.0
		env.fog_aerial_perspective = 0.0
		env.fog_light_color = arena.theme.fog
	cam.near = 0.1
	add_child(cam)
	cam.current = true
	speed_lines = FX.particles("speed_lines", 60, 0.35, "add", FX.tex_soft(), 1.0, false, 0.6)
	(speed_lines.draw_pass_1 as QuadMesh).size = Vector2(0.03, 2.2)
	speed_lines.local_coords = true
	speed_lines.position = Vector3(0, 0, -14)
	speed_lines.emitting = false
	cam.add_child(speed_lines)
	muzzle_light = OmniLight3D.new()
	muzzle_light.visible = not Game.lite()
	muzzle_light.light_color = Color(1, 0.75, 0.35)
	muzzle_light.omni_range = 9.0
	muzzle_light.light_energy = 0.0
	player.add_child(muzzle_light)
	muzzle_light.position = Vector3(0, 1.5, 3.0)
	_cam_yaw = player.heading()
	_cam_pos = player.global_position + Vector3(0, 30, -40)
	hud = HUD.new()
	add_child(hud)
	# speed blur sits between the 3D view and the HUD
	var bl := CanvasLayer.new()
	bl.layer = -1
	add_child(bl)
	_blur = ColorRect.new()
	_blur.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var blur_mat := ShaderMaterial.new()
	blur_mat.shader = load("res://shaders/speed_blur.gdshader")
	blur_mat.set_shader_parameter("amount", 0.0)
	_blur.material = blur_mat
	_blur.visible = false
	bl.add_child(_blur)
	if TouchControls.wanted():
		TouchControls.strip_mouse_bindings()
		var tl := CanvasLayer.new()
		tl.layer = 5
		tl.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(tl)
		touch = TouchControls.new()
		touch.M = self
		tl.add_child(touch)
	hud.bind(self)
	if touch and hud.speed_lbl:
		# the FIRE button sits where the speed readout is
		hud.speed_lbl.visible = false
	hud.resume.connect(_resume)
	hud.restart.connect(func(): _unpause(); restart_requested.emit())
	hud.quit.connect(func(): _unpause(); quit_requested.emit())
	state = "intro"
	state_t = 0.0
	Sfx.play_music("music_boss" if boss_key != "" else "music_battle")
	if boss_key != "":
		hud.show_boss(boss)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	get_tree().create_timer(0.4, false).timeout.connect(_prewarm)

## Draw every effect and projectile once, hidden under the ground in front of the
## camera, while the intro plays. Their shaders compile now instead of mid-fight.
func _prewarm() -> void:
	if player == null or not is_instance_valid(player):
		return
	var p := player.global_position + player.forward() * 14.0 + Vector3(0, -30, 0)
	fx.explosion(p, 1.4)
	fx.sparks(p, 8)
	fx.puff(p)
	fx.bolt(p, p + Vector3(4, 0, 0))
	for k in ["homing", "fire", "power", "napalm", "ricochet", "ice", "drone", "shell", "hell", "bossmis"]:
		if not Data.PROJ.has(k):
			continue
		var pr := launch(player, k, p, Vector3.DOWN, null)
		get_tree().create_timer(0.3, false).timeout.connect(func(): if is_instance_valid(pr): pr.queue_free())
	for e in [FX.trail(), FX.damage_smoke(), FX.flames(), FX.flamethrower(), FX.boost_flame(), FX.dust()]:
		e.emitting = true
		add_child(e)
		e.global_position = p
		get_tree().create_timer(0.5, false).timeout.connect(e.queue_free)
	make_fire(p, 3.0, 0.5, player)
	# keep every car body loaded so reinforcements appear without a hitch (in a browser this
	# happens behind GET READY)
	for f in DirAccess.get_files_at(CarModels.MODEL_DIR):
		if f.ends_with(".glb") or f.ends_with(".glb.remap"):
			_model_cache.append(load(CarModels.MODEL_DIR + f.trim_suffix(".remap")))

func _spawn(k: String, is_player: bool, pos: Vector3, hp_mul: float, head = null, net_id := 0) -> Car:
	var c := Car.new()
	c.setup(k, is_player, hp_mul * (Game.armor_mul() if is_player else 1.0))
	if is_player:
		c.spd_up = Game.engine_mul()
	var h: float = atan2(-pos.x, -pos.z) if head == null else head
	add_child(c)
	c.global_transform = Transform3D(Basis(Vector3.UP, h), pos + Vector3(0, 1.6 if not c.is_boss else 2.5, 0))
	cars.append(c)
	if net_id > 0:
		c.make_puppet(net_id, str(Net.players.get(net_id, {}).get("name", "PLAYER")))
		Net.cars[net_id] = c
	elif not is_player:
		var a := AIDriver.new(c)
		c.ai = a
		ais.append(a)
	if is_player:
		c.engine_snd.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	else:
		# a bright marker over every enemy, shown only when far, so cars stand out at 100 m
		var mk := Label3D.new()
		mk.font = UI.title_font()
		mk.text = "▼"
		mk.font_size = 56
		mk.outline_size = 10
		mk.modulate = Color(1.0, 0.25, 0.15) if not c.is_boss else Color(1.0, 0.1, 0.6)
		mk.outline_modulate = Color(0, 0, 0, 0.8)
		mk.fixed_size = true
		mk.pixel_size = 0.0018
		mk.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		mk.position = Vector3(0, 4.2 if not c.is_boss else 7.0, 0)
		mk.visible = false
		c.add_child(mk)
		c.set_meta("far_marker", mk)
	return c

func _exit_tree() -> void:
	if current == self:
		current = null
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

# ------------------------------------------------------------------ main loop

var _blur: ColorRect

func _process(dt: float) -> void:
	state_t += dt
	# a phone turned upright mid-match: the page covers the game with "turn sideways",
	# so pause behind it instead of driving blind
	if state == "play" and not get_tree().paused and not Net.online and OS.has_feature("web") and TouchControls.wanted():
		var ws := DisplayServer.window_get_size()
		if ws.y > ws.x:
			_toggle_pause()
	if _blur and player and not OS.has_environment("MM_NOBLUR"):
		# starts at about 110 km/h, full by 220 km/h or while boosting
		var kmh: float = player.speed() * 3.6
		var amt := clampf((kmh - 110.0) / 110.0, 0.0, 1.0)
		if player.inp.get("boost", false) and kmh > 60.0:
			amt = maxf(amt, 0.6)
		var cur: float = _blur.material.get_shader_parameter("amount")
		cur = lerpf(cur, amt, clampf(dt * 4.0, 0.0, 1.0))
		_blur.material.set_shader_parameter("amount", cur)
		_blur.visible = cur > 0.02
	# browsers (Safari above all) stall for seconds the first time each effect is drawn.
	# The intro holds before its countdown until frames come back smooth, so the stalls
	# happen behind "GET READY" instead of in the fight (at most 12 s of real time).
	if state == "intro" and Game.web_batch() and not _warm_done:
		# measured on the wall clock: the engine caps a frame's delta, so a 10 s stall
		# would otherwise look like a smooth frame
		var now_ms := Time.get_ticks_msec()
		if _warm_start_ms == 0:
			_warm_start_ms = now_ms
		_smooth_frames = _smooth_frames + 1 if now_ms - _warm_ms < 120 else 0
		_warm_ms = now_ms
		if state_t > 1.2 and (_smooth_frames >= 20 or now_ms - _warm_start_ms > 12000):
			_warm_done = true
			_intro_len = state_t + 3.0
			print("WARM done at %.1fs" % state_t)
			if _warm_lbl:
				_warm_lbl.queue_free()
		elif state_t > 0.6 and _warm_lbl == null:
			_warm_lbl = UI.label("GET READY", 44, Color(1, 0.8, 0.3), true, 8)
			_warm_lbl.set_anchors_preset(Control.PRESET_CENTER)
			_warm_lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH
			_warm_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			hud.add_child(_warm_lbl)
		_intro_len = maxf(_intro_len, state_t + 3.0)
	if state == "intro" and state_t > _intro_len:
		state = "play"
		hud.big("FIGHT!", 1.0)
		Sfx.play("horn", null, -2.0, 1.3)
		if Game.profile.matches < 3 and touch == null:
			hud.special_tip()
	elif state == "intro":
		var n := int(ceil(_intro_len - state_t))
		if n <= 3 and n >= 1:
			hud.countdown(n)
	if state == "end":
		if state_t > 1.6:
			Engine.time_scale = 1.0
		if state_t > 3.2 and result != "":
			var r := result
			result = ""
			var out := st.duplicate()
			out.merge({"time": match_time, "hp": player.hp / player.max_hp})
			finished.emit(r, out)
	arena.tick(dt, cam.global_position)
	_update_camera(dt)
	hud.tick(dt)
	for c in cars:
		if c.has_meta("far_marker"):
			var mk: Label3D = c.get_meta("far_marker")
			mk.visible = not c.dead and state == "play" and c.global_position.distance_to(cam.global_position) > 40.0

## Browser builds: merge the static scenery, turn the lamps off and drop sun shadows on phones.
## Measured in Chrome at phone size on v35: 2,300 draw calls and 98 lamps held Sunvale at 6 to 8 fps.
func _lighten_arena() -> void:
	var keep: Array = [arena.weather]
	for f in arena.follow:
		keep.append(f.node)
	for p in arena.pads:
		keep.append_array([p.node, p.item, p.light])
	for b in arena.balls:
		keep.append_array([b.body, b.chain])
	if Game.lite():
		_phone_trim()
	print("LITE merged=%d groups=%d" % [Batch.merge(arena, keep, arena.sun == null or arena.sun.shadow_enabled), Batch.groups_made])

## Phones only: street lamps off, no bloom, fixed ambient light, small things drawn near only.
func _phone_trim() -> void:
	var lamps := 0
	for l in arena.find_children("*", "Light3D", true, false):
		if l is OmniLight3D or l is SpotLight3D:
			# out of range of everything rather than hidden, so code that shows them again is harmless
			(l as Light3D).light_cull_mask = 0
			(l as Light3D).light_energy = 0.0
			if l is OmniLight3D:
				(l as OmniLight3D).omni_range = 0.01
			lamps += 1
	if TouchControls.wanted() and arena.sun:
		arena.sun.shadow_enabled = false
	# full-screen passes: no bloom, and light from a fixed colour instead of re-rendering the
	# animated sky into a lighting map every frame
	var env: Environment = arena.env
	env.glow_enabled = false
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = (arena.theme.ambient as Color).lerp(arena.theme.sky_hor, 0.35)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	# small things are only drawn near the camera: pickup pads (88 on Sunvale, each a few meshes,
	# a name tag and an icon) and breakable props (500+ meshes)
	var near := 0
	for p in arena.pads:
		for g in (p.node as Node).find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).visibility_range_end = 75.0
			near += 1
	for body in arena.get_children():
		if body is StaticBody3D and body.get_script() != null:
			for g in body.find_children("*", "GeometryInstance3D", true, false):
				(g as GeometryInstance3D).visibility_range_end = 90.0
				near += 1
	print("PHONE lamps_off=%d near_only=%d" % [lamps, near])

## Power crates: every 50 s (first at 30 s) a crate lands at the pad nearest the arena
## centre: full special, 2 power missiles and half armor back. A light beacon marks it.
var _crate_t := 30.0

func _crate_tick(dt: float) -> void:
	if Net.online or arena.pads.is_empty():
		return
	_crate_t -= dt
	if _crate_t > 0.0:
		return
	_crate_t = 50.0
	var best: Vector3 = arena.pads[0].pos
	for p in arena.pads:
		if Vector2(p.pos.x, p.pos.z).length() < Vector2(best.x, best.z).length():
			best = p.pos
	var pos := best + Vector3(4.0, 0.0, 0.0)
	pos.y = arena.ground_height(pos.x, pos.z)
	var n := Node3D.new()
	add_child(n)
	n.global_position = pos + Vector3(0, 1.4, 0)
	var gold := Color(1.0, 0.78, 0.15)
	MK.add(n, MK.box(Vector3(1.6, 1.6, 1.6)), MK.glow(gold, 2.5))
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.9
	cm.bottom_radius = 0.9
	cm.height = 80.0
	beam.mesh = cm
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.albedo_color = Color(1.0, 0.8, 0.2, 0.35)
	bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam.material_override = bm
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position = Vector3(0, 40.0, 0)
	n.add_child(beam)
	var tag := Arena.pickup_label("crate", gold)
	tag.text = "POWER CRATE"
	tag.position = Vector3(0, 2.2, 0)
	n.add_child(tag)
	var l := OmniLight3D.new()
	l.light_cull_mask = 0 if Game.lite() else 0xFFFFF
	l.light_color = gold
	l.light_energy = 3.0
	l.omni_range = 10.0
	n.add_child(l)
	drops.append({"pos": pos, "type": "crate", "node": n, "life": 45.0, "taken": false})
	hud.big("POWER CRATE AT THE CENTRE", 1.6)
	Sfx.play("horn", null, -6.0, 1.3)

func _physics_process(dt: float) -> void:
	if state == "play":
		match_time += dt
		_crate_tick(dt)
	if state != "intro" or true:
		_player_input()
	for a in ais:
		if state == "play":
			a.think(dt, self)
		else:
			a.car.inp.throttle = 0.0
			a.car.inp.fire = false
			a.car.inp.special = false
	for c in cars:
		if c.dead:
			continue
		_car_weapons(c, dt)
		_car_env(c, dt)
	_update_bullets(dt)
	_update_mines(dt)
	_update_charges(dt)
	_update_fires(dt)
	_update_pickups()
	streak_t -= dt
	_skid_tick(dt)
	for c in cars:
		if c.dead:
			continue
		air.vy = maxf(air.vy, c.linear_velocity.y)
		if not c.grounded:
			if _air_t.get(c, 0.0) == 0.0:
				_air_t[str(c.get_instance_id())] = [c.global_position.y, c.global_position.y]
			_air_t[c] = _air_t.get(c, 0.0) + dt
			var rec: Array = _air_t[str(c.get_instance_id())]
			rec[1] = maxf(rec[1], c.global_position.y)
		elif _air_t.get(c, 0.0) > 0.0:
			if _air_t[c] > 1.2:
				air.flights += 1
				var rec: Array = _air_t[str(c.get_instance_id())]
				if OS.get_cmdline_user_args().has("--air"):
					print("FLIGHT ", c.key, " t=%.1f start_y=%.1f peak_y=%.1f land_y=%.1f up=%.2f" % [_air_t[c], rec[0], rec[1], c.global_position.y, c.global_basis.y.y])
			air.longest = maxf(air.longest, _air_t[c])
			_air_t[c] = 0.0
	if not mission.is_empty():
		_mission_tick(dt)
	if streak_t <= 0.0 and mult > 1.0:
		mult = 1.0
	combo_t -= dt
	if combo_t <= 0.0:
		combo_buf = ""
	if Net.online and player:
		Net.tick(player)
	if state == "play":
		if endless:
			_endless_tick(dt)
		else:
			_reinforcements(dt)
		_check_end()

func _player_input() -> void:
	if player.dead:
		return
	var i := player.inp
	var playing := state == "play"
	# an empty item never stays selected: fall back to the machine gun
	if not player.has_ammo(player.sel):
		player.sel = "mg"
	var special_was: bool = i.special
	i.throttle = Input.get_action_strength("accelerate") - Input.get_action_strength("brake")
	i.steer = Input.get_action_strength("steer_left") - Input.get_action_strength("steer_right")
	i.handbrake = Input.is_action_pressed("handbrake")
	i.boost = Input.is_action_pressed("turbo")
	# one fire button: it fires whatever is selected in the backpack
	var held := Input.is_action_pressed("fire_gun")
	i.fire = playing and held and player.sel == "mg"
	i.special = playing and Input.is_action_just_pressed("fire_gun") and player.sel != "mg"
	if touch and touch.simple:
		# phone layout: the joystick drives (throttle and steer come through the input
		# actions above). AUTO-DRIVE in Settings keeps the car rolling when the stick is let go.
		# GUN fires the machine gun while held, an item button fires that item.
		if Game.settings.get("auto_drive", false) and i.throttle == 0.0:
			i.throttle = 1.0
		i.boost = false
		i.handbrake = false
		i.fire = playing and touch.gun_held
		i.special = false
		# a tapped item waits until it has actually fired (the launcher may be cooling down,
		# or the car briefly stunned), instead of being lost
		if touch.fire_item != "":
			if _item_sent and not special_was:
				touch.next_item()
				_item_sent = false
			if touch.fire_item != "":
				if playing and player.has_ammo(touch.fire_item) and touch.fire_item_age < 1.5:
					player.sel = touch.fire_item
					i.special = true
					_item_sent = true
				else:
					touch.next_item()
					_item_sent = false
	# dedicated special key: fires the driver's power whatever is selected
	if playing and Input.is_action_just_pressed("use_special") and player.sig.n >= 1 and player.sp_cd <= 0.0 and player.frozen <= 0.0:
		var keep := player.sel
		player.sel = "special"
		use_selected(player)
		player.sel = keep
	if player.sig.n >= 1 and _sig_last < 1:
		hud.special_ready()
	_sig_last = player.sig.n
	_look_back = Input.is_action_pressed("look_back")
	if playing and Input.is_action_just_pressed("quick_turn") and player.qturn == 0.0 and player.qturn_cd <= 0.0 and player.grounded and player.frozen <= 0.0:
		player.qturn = PI * (1.0 if i.steer >= 0.0 else -1.0)
		player.qturn_cd = 1.2
		player.linear_velocity *= 0.7
		Sfx.play("thump", player.global_position, -4.0, 0.8)

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("pause"):
		if state != "end":
			_toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if get_tree().paused:
		return
	# energy moves are typed on I, J, K and L
	if e is InputEventKey and e.pressed and not e.echo:
		var ch: String = {KEY_I: "I", KEY_J: "J", KEY_K: "K", KEY_L: "L"}.get((e as InputEventKey).physical_keycode, "")
		if ch != "":
			_combo_key(ch)
			return
	for si in Data.WEAPON_ORDER.size():
		if e.is_action_pressed("slot_%d" % (si + 1)):
			var w: String = Data.WEAPON_ORDER[si]
			if player.has_ammo(w):
				player.sel = w
				Sfx.play("click", null, -6.0)
			else:
				hud.toast(Data.WEAPONS[w].name + ": EMPTY" if Data.WEAPONS.has(w) and Data.WEAPONS[w].has("name") else "EMPTY")
			get_viewport().set_input_as_handled()
			return
	for em in [["energy_shield", "shield"], ["energy_freeze", "freeze"], ["energy_jump", "jump"]]:
		if e.is_action_pressed(em[0]):
			_energy_move(em[1])
			get_viewport().set_input_as_handled()
			return
	if e.is_action_pressed("weapon_next"):
		player.cycle_weapon(1)
		Sfx.play("click", null, -6.0)
	elif e.is_action_pressed("weapon_prev"):
		player.cycle_weapon(-1)
		Sfx.play("click", null, -6.0)
	elif e.is_action_pressed("mute"):
		Sfx.toggle_mute()

## Leaving the app or the browser tab (a call, a notification) pauses the match.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and state == "play" and not get_tree().paused and not Net.online and TouchControls.wanted():
		_toggle_pause()

func _toggle_pause() -> void:
	if get_tree().paused or (Net.online and hud.is_paused()):
		_resume()
	else:
		# online the game keeps running behind the menu: the others are still playing
		get_tree().paused = not Net.online
		hud.show_pause(true)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _resume() -> void:
	_unpause()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

func _unpause() -> void:
	get_tree().paused = false
	hud.show_pause(false)

## An energy move by id, from its single key: same cost and effect as typing its combo.
func _energy_move(id: String) -> void:
	if state != "play" or player.dead:
		return
	for cb in Data.COMBOS:
		if cb.id == id:
			if player.energy >= cb.cost and player.frozen <= 0.0:
				player.energy -= cb.cost
				combo(player, cb.id, false)
				if Net.online:
					Net.send_combo(cb.id)
				hud.toast(cb.name)
			else:
				hud.toast("NOT ENOUGH ENERGY")
			return

func _combo_key(k: String) -> void:
	combo_buf = (combo_buf + k).right(4)
	combo_t = 0.8
	for cb in Data.COMBOS:
		if combo_buf.ends_with(cb.seq):
			combo_buf = ""
			if state != "play" or player.dead:
				return
			if player.energy >= cb.cost and player.frozen <= 0.0:
				player.energy -= cb.cost
				combo(player, cb.id, false)
				if Net.online:
					Net.send_combo(cb.id)
				hud.toast(cb.name)
			else:
				hud.toast("NOT ENOUGH ENERGY")
			return

# ------------------------------------------------------------------ camera

func _update_camera(dt: float) -> void:
	var t: Car = player
	if state == "intro":
		# sweep down from above onto the player
		var k := clampf(state_t / _intro_len, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - k, 3.0)
		var a := t.heading() + PI + (1.0 - e) * 2.6
		var dist := lerpf(70.0, t.def.get("cam_dist", 10.0), e)
		var h := lerpf(45.0, t.def.get("cam_h", 4.0), e)
		var want := t.global_position + Vector3(sin(a) * dist, h, cos(a) * dist)
		# the sweep passes over the city, so keep it out of buildings on the way down
		var q := PhysicsRayQueryParameters3D.create(t.global_position + Vector3(0, 2.0, 0), want, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit:
			want = hit.position + (t.global_position - want).normalized() * 0.6 + Vector3(0, 0.6, 0)
		cam.global_position = want
		cam.look_at(t.global_position + Vector3(0, 1.5, 0), Vector3.UP)
		_cam_yaw = t.heading()
		_cam_pos = cam.global_position
		return
	if player.dead and is_instance_valid(_killer_cam_target()):
		t = _killer_cam_target()
	var cmul := float(Game.settings.get("cam_dist", 1.0))
	var dist: float = t.def.get("cam_dist", 14.0 if t.is_boss else 10.0) * cmul
	var h: float = t.def.get("cam_h", 6.0 if t.is_boss else 4.0) * lerpf(1.0, cmul, 0.7)
	var target_yaw := t.heading()
	var v := t.linear_velocity
	if v.length() > 6.0 and t.fwd_speed() < -3.0:
		target_yaw = t.heading()
	_cam_yaw = lerp_angle(_cam_yaw, target_yaw, clampf(dt * 4.5, 0.0, 1.0))
	var yaw := _cam_yaw + (PI if _look_back else 0.0)
	var back := Vector3(sin(yaw), 0, cos(yaw))
	var spd := clampf(t.speed() / 40.0, 0.0, 1.0)
	var want := t.global_position - back * (dist + spd * 2.0) + Vector3(0, h, 0)
	# keep the camera out of walls
	var q := PhysicsRayQueryParameters3D.create(t.global_position + Vector3(0, 2.0, 0), want, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		want = hit.position + (t.global_position - want).normalized() * 0.6 + Vector3(0, 0.6, 0)
	_cam_pos = _cam_pos.lerp(want, clampf(dt * 8.0, 0.0, 1.0))
	if _look_back:
		_cam_pos = want
	var shake_off := Vector3.ZERO
	if shake_amt > 0.0:
		var s := shake_amt * shake_amt
		shake_off = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * s * 0.9
		shake_amt = maxf(0.0, shake_amt - dt * 1.8)
	# landing thump
	if t.air_t > 0.35:
		_was_air = t.air_t
	elif _was_air > 0.0 and t.grounded:
		_land_bump = clampf(_was_air * 0.9, 0.3, 1.2)
		if t == player:
			shake(clampf(_was_air * 0.4, 0.15, 0.5))
			Sfx.play("thump", t.global_position, -4.0)
		_was_air = 0.0
	_land_bump = move_toward(_land_bump, 0.0, dt * 3.0)
	cam.global_position = _cam_pos + shake_off - Vector3(0, _land_bump * 0.8, 0)
	var look := t.global_position + back * 6.0 + Vector3(0, 1.4, 0)
	cam.look_at(look, Vector3.UP)
	_roll = lerpf(_roll, -t.inp.steer * 0.045 * spd, clampf(dt * 5.0, 0.0, 1.0))
	cam.rotate_object_local(Vector3(0, 0, 1), _roll)
	if muzzle_light:
		muzzle_light.light_energy = move_toward(muzzle_light.light_energy, 0.0, dt * 60.0)
	speed_lines.emitting = t == player and (t.boosting or t.speed() > 34.0)
	var want_fov := 70.0 + spd * 6.0 + (10.0 if t.boosting else 0.0)
	cam.fov = lerpf(cam.fov, want_fov, clampf(dt * 4.0, 0.0, 1.0))

func _killer_cam_target() -> Car:
	if is_instance_valid(player.last_attacker) and not player.last_attacker.dead:
		return player.last_attacker
	return player

func shake(a: float) -> void:
	shake_amt = clampf(maxf(shake_amt, a), 0.0, 1.2)

func shake_at(pos: Vector3, a: float, radius := 60.0) -> void:
	var d := pos.distance_to(cam.global_position)
	if d < radius:
		shake(a * (1.0 - d / radius))

# ------------------------------------------------------------------ weapons

func _car_weapons(c: Car, dt: float) -> void:
	if c.frozen > 0.0 or state != "play":
		return
	if c.inp.fire and c.mg_cd <= 0.0 and c.stun <= 0.0:
		c.mg_cd = 0.075 if not c.is_boss else 0.11
		_fire_mg(c)
	if c.inp.special and c.sp_cd <= 0.0 and c.stun <= 0.0:
		use_selected(c)
		c.inp.special = false
	if c.flame_t > 0.0:
		c.flame_t -= dt
		_flame(c, dt)

func _fire_mg(c: Car) -> void:
	c.mg_side = 1 - c.mg_side
	var from := c.muzzle(c.mg_side)
	var dir := c.forward()
	# the player's gun locks on a little more generously than the bots'
	var tgt: Car = null
	if not c.is_player:
		tgt = forward_target(c, 0.22, 110.0)
	elif Game.settings.get("aim_assist", "normal") != "off":
		# aim assist Off: the gun fires straight down the barrel, no lock at all
		var cone := float(Game.AIM_CONE.get(Game.settings.get("aim_assist", "normal"), 0.3))
		if touch and touch.simple and cone > 0.0:
			cone = maxf(cone, 0.42)   # thumbs steer less precisely than keys
		tgt = forward_target(c, cone, 130.0)
	if tgt:
		var aim := (tgt.center() + tgt.linear_velocity * (from.distance_to(tgt.center()) / 260.0) - from).normalized()
		if c.ai:
			aim = (aim + Vector3(randf_range(-1, 1), randf_range(-0.3, 0.3), randf_range(-1, 1)) * Game.diff().aim * 0.6).normalized()
		dir = aim
	else:
		dir.y = clampf(dir.y, -0.1, 0.1)
		dir = dir.normalized()
	var dmg := 4.2 if not c.is_boss else 2.4
	if c.is_player:
		dmg *= Game.gun_mul()
	if c.is_player and muzzle_light:
		muzzle_light.light_energy = 4.0
		shake(0.08)
	_spawn_bullet(c, from, dir, dmg)
	_muzzle_flash(c, c.mg_side)
	if c.is_player or randf() < 0.5:
		Sfx.play("mg", from, -9.0 if not c.is_player else -6.0)

func _muzzle_flash(c: Car, side: int) -> void:
	if not mflash.has(c):
		var arr := []
		for i in c.build.guns.size():
			var mi := MeshInstance3D.new()
			mi.mesh = MK.sphere(0.32, 8)
			mi.material_override = MK.glow(Color(1.0, 0.75, 0.3), 10.0)
			mi.scale = Vector3(1, 1, 2.2)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = c.build.guns[i] + Vector3(0, 0.03, 1.0)
			mi.visible = false
			c.add_child(mi)
			arr.append(mi)
		mflash[c] = arr
	var a: Array = mflash[c]
	var m: MeshInstance3D = a[side % a.size()]
	m.visible = true
	m.rotation.z = randf() * TAU
	get_tree().create_timer(0.035, false).timeout.connect(func(): if is_instance_valid(m): m.visible = false)

func _spawn_bullet(c: Car, from: Vector3, dir: Vector3, dmg: float, spd := 260.0) -> void:
	var mi: MeshInstance3D = null
	for b in bullet_pool:
		if not b.visible:
			mi = b
			break
	if mi == null:
		return
	mi.visible = true
	mi.global_position = from
	mi.look_at(from + dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)
	bullets.append({"pos": from, "vel": dir * spd + c.linear_velocity * 0.5, "life": 0.55, "owner": c, "mesh": mi, "dmg": dmg})

func _update_bullets(dt: float) -> void:
	var space := get_world_3d().direct_space_state
	var keep := []
	for b in bullets:
		b.life -= dt
		var from: Vector3 = b.pos
		var to: Vector3 = from + b.vel * dt
		var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 2 | 4)
		if is_instance_valid(b.owner):
			q.exclude = [b.owner.get_rid()]
		var hit := space.intersect_ray(q)
		if hit:
			var col = hit.collider
			if col is Car:
				col.take_damage(b.dmg, b.owner, "mg")
				if b.owner == player or randf() < 0.4:
					fx.sparks(hit.position, 5)
				if randf() < 0.25:
					Sfx.play("ricochet", hit.position, -10.0)
			elif col is Prop:
				col.take_hit(b.dmg, b.owner)
				fx.sparks(hit.position, 3)
			else:
				if b.owner == player or randf() < 0.3:
					fx.sparks(hit.position, 4)
				if b.owner == player or randf() < 0.08:
					fx.bullet_mark(hit.position, hit.normal)
				if b.owner == player and randf() < 0.3:
					fx.puff(hit.position, 0.35)
				if randf() < 0.12:
					Sfx.play("ricochet", hit.position, -12.0)
			b.mesh.visible = false
			continue
		if b.life <= 0.0:
			b.mesh.visible = false
			continue
		b.pos = to
		b.mesh.global_position = to
		keep.append(b)
	bullets = keep

func forward_target(c: Car, cone: float, rng: float) -> Car:
	var best: Car = null
	var best_s := 1e9
	var f := c.forward()
	for o in cars:
		if o == c or o.dead or o.cloak > 0.0:
			continue
		if c.minion and o.is_boss:
			continue
		if c.is_boss and o.minion:
			continue
		var d := o.center() - c.center()
		var dist := d.length()
		if dist > rng:
			continue
		var a := f.angle_to(d)
		if a > cone:
			continue
		var s := dist * (1.0 + a * 3.0)
		if s < best_s:
			best_s = s
			best = o
	return best

## Lock-on for missiles: the best enemy in the cone ahead; the player's homing missiles
## also fall back to the nearest enemy anywhere in range.
func missile_target(c: Car, cone: float, rng: float) -> Car:
	var t := forward_target(c, cone, rng)
	if t == null and c.is_player and cone >= 0.9:
		t = nearest_enemy(c, rng * 0.6)
	return t

## True when nothing solid (buildings, walls, terrain) is between a point and a car.
func clear_line(from: Vector3, t: Car) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, t.center(), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or hit.collider is Car

## Launch direction: straight at the target's lead point when there is one, else ahead.
func _aim_dir(from: Vector3, t: Car, f: Vector3) -> Vector3:
	if t == null:
		var d := f
		d.y = clampf(d.y, -0.05, 0.08)
		return d.normalized()
	var tc := t.center()
	var eta := tc.distance_to(from) / 70.0
	return (tc + t.linear_velocity * eta - from).normalized()

## Test hook (--hittest): place an enemy at set spots in front of the player and fire each
## missile type at it, printing the hit rate.
func hit_test(kinds: Array) -> void:
	var cases := [[25.0, 0.0, false], [50.0, 0.0, false], [90.0, 0.0, false], [120.0, 0.0, false], [35.0, 0.0, true], [65.0, 0.0, true], [40.0, 0.35, false], [60.0, -0.5, false], [55.0, 0.9, false], [70.0, -1.1, false], [80.0, 0.7, true]]
	var foe: Car = null
	for c in cars:
		if c != player and not c.is_boss:
			foe = c
			break
	for a in ais:
		a.car.inp.throttle = 0.0
		a.car.inp.fire = false
		a.car.inp.special = false
	ais.clear()
	reinforce.clear()
	for o in cars:
		if o != player and o != foe:
			o.global_position += Vector3(0, -200, 0)
			o.freeze(999.0)
	var total := {}
	for k in kinds:
		for cs in cases:
			player.linear_velocity = Vector3.ZERO
			player.angular_velocity = Vector3.ZERO
			var f := player.forward()
			f.y = 0
			f = f.normalized().rotated(Vector3.UP, cs[1])
			var pos: Vector3 = player.global_position + f * cs[0]
			pos.y = arena.ground_height(pos.x, pos.z) + 1.2
			foe.hp = foe.max_hp
			foe.dead = false
			foe.wreck_out = false
			for n in foe.get_children():
				if n.is_in_group("wreck_fx"):
					n.queue_free()
			foe.global_transform = Transform3D(Basis(Vector3.UP, player.rotation.y + PI / 2 if cs[2] else player.rotation.y), pos)
			foe.linear_velocity = (player.global_basis.x * 14.0) if cs[2] else Vector3.ZERO
			await get_tree().create_timer(0.3).timeout
			var hp0 := foe.hp
			var seen := clear_line(player.center() + Vector3(0, 1, 0), foe)
			player.weapons[k] = 5
			player.sel = k
			player.sp_cd = 0.0
			use_selected(player)
			for i in 30:
				if cs[2]:
					foe.linear_velocity = foe.linear_velocity.normalized() * 14.0 if foe.linear_velocity.length() > 1.0 else player.global_basis.x * 14.0
				await get_tree().create_timer(0.1).timeout
			var hit := foe.hp < hp0 - 5.0
			var tag := "clear" if seen else "blocked"
			var key: String = k + "_" + tag
			if not total.has(key):
				total[key] = [0, 0]
			total[key][1] += 1
			if hit:
				total[key][0] += 1
			print("HITTEST ", k, " dist=", cs[0], " ang=", cs[1], " moving=", cs[2], " ", tag, " -> ", "HIT" if hit else "MISS")
	print("HITTEST RESULT ", total)
	Game.quit_clean()

func nearest_enemy(c: Car, rng := 9999.0) -> Car:
	var best: Car = null
	var bd := rng
	for o in cars:
		if o == c or o.dead or o.cloak > 0.0:
			continue
		var d := o.global_position.distance_to(c.global_position)
		if d < bd:
			bd = d
			best = o
	return best

func use_selected(c: Car) -> void:
	var w := c.sel
	if w == "mg":
		return
	if Net.online and c == player and (w == "special" and c.sig.n >= 1 or c.weapons.get(w, 0) > 0):
		Net.send_use(w)
	if w == "special":
		if c.sig.n >= 1:
			if c.is_player:
				st.specials += 1
			c.sig.n -= 1
			signature(c)
			c.sp_cd = 0.8
		if c.is_player and c.sig.n < 1:
			c.sel = "mg"
		return
	if c.weapons.get(w, 0) <= 0:
		c.cycle_weapon(1)
		return
	c.weapons[w] -= 1
	if c.is_player and w in ["homing", "fire", "power"]:
		st.missiles += 1
	c.sp_cd = 0.35
	var f := c.forward()
	var sp := c.special_point() if w != "mines" else c.global_position
	var top := c.to_global(Vector3(0, c.build.guns[0].y + 0.4, c.build.guns[0].z))
	match w:
		"homing":
			# kicks out up and to one side, then curves in on the target
			var side := c.global_basis.x * (1.0 if randf() < 0.5 else -1.0)
			var ht := missile_target(c, 1.2, 170.0)
			var hl := ht != null and clear_line(top, ht)
			# same road: launch almost straight at it; other road: kick up and out and let it hunt
			var kick := (Vector3(0, 0.08, 0) + side * 0.08) if hl else (Vector3(0, 0.18, 0) + side * 0.22)
			var hp := launch(c, "homing", top, (_aim_dir(top, ht, f) + kick).normalized(), ht)
			hp.los = hl
			Sfx.play("missile", top)
		"fire":
			var ft := missile_target(c, 0.62, 140.0)
			if ft and not clear_line(top, ft):
				ft = null     # only homing missiles chase cars on other roads
			launch(c, "fire", top, _aim_dir(top, ft, f), ft)
			Sfx.play("missile", top, 0.0, 1.2)
		"power":
			var pt := missile_target(c, 0.9, 170.0)
			if pt and not clear_line(top, pt):
				pt = null
			launch(c, "power", top, _aim_dir(top, pt, f), pt)
			Sfx.play("missile", top, 3.0, 0.7)
		"napalm":
			launch(c, "napalm", top + Vector3(0, 0.5, 0), f, null, "lob", f * 30.0 + Vector3(0, 13.0, 0) + c.linear_velocity * 0.8)
			Sfx.play("missile", top, -3.0, 0.6)
		"ricochet":
			launch(c, "ricochet", top + f * 1.5, f, null, "bounce", f * 42.0 + Vector3(0, 4.0, 0) + c.linear_velocity * 0.6)
			Sfx.play("clink", top)
		"mines":
			drop_mine(c)
		"freeze":
			combo(c, "freeze", false)
			c.sp_cd = 0.6
		"shield":
			combo(c, "shield", false)
			c.shield = 6.0
	if c.weapons[w] <= 0:
		c.sel = "mg" if c.is_player else c.sel
		if not c.is_player:
			c.cycle_weapon(1)
	if c.is_player:
		hud.weapon_fired(w)

func launch(c: Car, kind: String, pos: Vector3, dir: Vector3, tgt: Car, mode := "fly", v0 := Vector3.ZERO) -> Projectile:
	var p := Projectile.new()
	add_child(p)
	p.setup(c, kind, pos, dir, tgt, mode, v0)
	return p

func drop_mine(c: Car) -> void:
	var f := c.forward()
	var pos = c.global_position - f * (c.body_len * 0.5 + 2.5)
	pos.y = arena.ground_height(pos.x, pos.z) + 0.05
	var n := Node3D.new()
	add_child(n)
	var body := Node3D.new()
	n.add_child(body)
	MK.add(body, MK.cyl(0.75, 0.85, 0.32, 16), MK.metal(Color(0.15, 0.15, 0.15), 0.5), Vector3(0, 0.16, 0))
	MK.add(body, MK.cyl(0.78, 0.78, 0.08, 16), MK.surf(Color(0.9, 0.7, 0.05), {"stripes": 0.2, "stripe_color": Color(0.05, 0.05, 0.05)}), Vector3(0, 0.2, 0))
	var spikes := Node3D.new()
	body.add_child(spikes)
	for i in 6:
		var a := TAU * i / 6.0
		MK.add(spikes, MK.cyl(0.04, 0.06, 0.25, 6), MK.metal(Color(0.5, 0.5, 0.5)), Vector3(sin(a) * 0.55, 0.42, cos(a) * 0.55))
	spikes.scale = Vector3(1, 0.05, 1)
	var led := MK.add(body, MK.sphere(0.16, 8), MK.glow(Color(1, 0.1, 0.15), 10.0), Vector3(0, 0.38, 0))
	# tossed out of the back: arcs over, tumbling, lands with a thump, then the spikes pop up
	var start: Vector3 = c.global_position - f * (c.body_len * 0.5) + Vector3(0, 1.4, 0)
	n.global_position = start
	body.rotation = Vector3(randf() * TAU, 0, randf() * TAU)
	var tw := create_tween()
	tw.tween_method(func(t: float):
		if is_instance_valid(n):
			n.global_position = start.lerp(pos, t) + Vector3(0, sin(t * PI) * 2.2, 0)
			body.rotation = body.rotation.lerp(Vector3.ZERO, t * 0.35), 0.0, 1.0, 0.45)
	tw.tween_callback(func():
		if is_instance_valid(n):
			body.rotation = Vector3.ZERO
			fx.puff(pos, 0.6)
			Sfx.play("thump", pos, -6.0)
	)
	tw.tween_property(spikes, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	mines.append({"node": n, "pos": pos, "owner": c, "arm": 0.9, "life": 45.0, "led": led, "t": 0.0})
	Sfx.play("clink", start)

func _update_mines(dt: float) -> void:
	var keep := []
	for m in mines:
		m.arm -= dt
		m.life -= dt
		m.t += dt
		m.led.visible = fmod(m.t, 0.5) < 0.25 or m.arm > 0.0
		var boom = m.life <= 0.0
		if m.arm <= 0.0 and not boom:
			for c in cars:
				if c.dead or c == m.owner:
					continue
				if c.global_position.distance_to(m.pos) < (4.5 if not c.is_boss else 7.0):
					boom = true
					break
		if boom:
			explode(m.pos + Vector3(0, 0.5, 0), 9.0, 42.0, m.owner, {"size": 1.4, "lift": 12.0})
			m.node.queue_free()
		else:
			keep.append(m)
	mines = keep

func _update_fires(dt: float) -> void:
	var keep := []
	for f in fires:
		f.t -= dt
		if f.t <= 0.0:
			f.node.queue_free()
			continue
		for c in cars:
			if c.dead or (f.get("safe", false) and is_instance_valid(f.owner) and c == f.owner):
				continue
			if Vector2(c.global_position.x - f.pos.x, c.global_position.z - f.pos.z).length() < f.r:
				var fo = f.owner if is_instance_valid(f.owner) else null
				c.take_damage(16.0 * dt, fo, "fire", false)
				c.burn = maxf(c.burn, 1.5)
				c.burn_by = fo
		keep.append(f)
	fires = keep

func make_fire(pos: Vector3, r: float, life: float, owner: Car, safe_owner := false, lite := false) -> void:
	var n := Node3D.new()
	add_child(n)
	n.global_position = pos
	for i in (1 if lite else 3):
		var fl := FX.flames(1.6)
		fl.amount = 22
		fl.position = Vector3(randf_range(-r, r) * 0.5, 0.3, randf_range(-r, r) * 0.5)
		fl.emitting = true
		n.add_child(fl)
	if not lite:
		var l := OmniLight3D.new()
		l.light_cull_mask = 0 if Game.lite() else 0xFFFFF
		l.light_color = Color(1, 0.45, 0.1)
		l.light_energy = 5.0
		l.omni_range = r * 2.5
		l.position = Vector3(0, 2, 0)
		n.add_child(l)
	fires.append({"pos": pos, "r": r, "t": life, "owner": owner, "node": n, "safe": safe_owner})

func _flame(c: Car, dt: float) -> void:
	var rng := 26.0 if not c.is_boss else 30.0
	for o in cars:
		if o == c or o.dead:
			continue
		if c.is_boss and o.minion:
			continue
		var d := o.global_position - c.global_position
		if d.length() > rng:
			continue
		if c.forward().angle_to(Vector3(d.x, 0, d.z)) > 0.4:
			continue
		o.take_damage((48.0 if not c.is_boss else 20.0) * dt, c, "flame", false)
		o.burn = maxf(o.burn, 2.0)
		o.burn_by = c
	if randf() < dt * 8.0:
		Sfx.play("flame", c.special_point(), -2.0)
	for p in arena.props:
		if p.alive and p.global_position.distance_to(c.global_position + c.forward() * 10.0) < 10.0:
			p.take_hit(30.0 * dt, c)

func projectile_hit(p: Projectile, pos: Vector3, direct: Car, collider) -> void:
	var P := p.P
	var src := p.shooter if is_instance_valid(p.shooter) else null
	match p.kind:
		"napalm":
			var gp := Vector3(pos.x, arena.ground_height(pos.x, pos.z) + 0.1, pos.z)
			# the canister bursts and splashes burning fuel around
			fx.explosion(gp, 1.1, Color(1, 0.5, 0.1))
			fx.flash(gp + Vector3(0, 2, 0), Color(1, 0.5, 0.1), 10.0, 22.0, 0.5)
			Sfx.play("explode_small", gp)
			Sfx.play("flame", gp, 2.0)
			make_fire(gp, 7.0, 6.0, src)
			for k in 3:
				var a := TAU * k / 3.0 + randf() * 0.8
				var sp := gp + Vector3(sin(a), 0, cos(a)) * randf_range(4.0, 6.5)
				sp.y = arena.ground_height(sp.x, sp.z) + 0.1
				make_fire(sp, 3.5, 4.5, src)
			if direct:
				direct.take_damage(20.0, src, "napalm")
			return
		"ice":
			if direct:
				_freeze_hit(direct, 1.2 if direct.is_boss else P.freeze, src)
				direct.take_damage(P.dmg, src, "ice")
			fx.sparks(pos, 30, Color(0.6, 0.9, 1.0))
			fx.flash(pos, Color(0.5, 0.8, 1.0), 6.0, 14.0)
			Sfx.play("freeze", pos)
			return
	if direct:
		direct.take_damage(P.dmg, src, p.kind)
		if P.has("burn"):
			direct.burn = maxf(direct.burn, P.burn)
			direct.burn_by = src
	elif collider is Prop:
		collider.take_hit(P.dmg, src)
	var size := 1.0
	if p.kind == "power":
		size = 2.4
	elif p.kind == "drone":
		size = 0.5
	elif p.kind == "shell" or p.kind == "mortar":
		size = 1.4
	explode(pos, P.splash, P.dmg * 0.5, src, {"size": size, "exclude": direct, "kind": p.kind})

## Splash damage, push, effects.
func explode(pos: Vector3, radius: float, dmg: float, src, opts := {}) -> void:
	if src is Car and src.sig_boost_t > 0.0:
		radius *= 1.5
	var size: float = opts.get("size", 1.0)
	fx.explosion(pos, size)
	Sfx.play("explode_big" if size >= 1.4 else "explode_small", pos, 2.0 if size >= 1.4 else 0.0)
	shake_at(pos, 0.5 + size * 0.35, 40.0 + size * 25.0)
	if radius <= 0.0:
		return
	var lift: float = minf(opts.get("lift", 6.0), 6.0) * 0.3
	for c in cars:
		if c.dead or c == opts.get("exclude", null):
			continue
		var d := c.center().distance_to(pos)
		if d > radius:
			continue
		var f := 1.0 - d / radius
		var amt := dmg * (0.35 + 0.65 * f)
		if c == src:
			amt *= 0.3
		c.take_damage(amt, src, opts.get("kind", "boom"))
		if not c.is_boss:
			var dir := (c.global_position - pos)
			dir.y = 0.0
			dir = dir.normalized() if dir.length() > 0.01 else Vector3.UP
			# a shove and a small hop, not a launch
			c.apply_central_impulse((dir * 5.0 + Vector3(0, lift * 1.4, 0)) * f * c.mass)
			c.apply_torque_impulse(Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * c.mass * f * 0.6)
	for pr in arena.props:
		if pr.alive and pr.global_position.distance_to(pos) < radius + 2.0:
			pr.take_hit(dmg * 0.8, src)

func quake_blast(c: Car) -> void:
	var pos := c.global_position
	fx.shockwave(pos, 22.0, Color(1, 0.75, 0.35))
	fx.shockwave(pos, 14.0, Color(1, 0.5, 0.2))
	fx.flash(pos + Vector3(0, 2, 0), Color(1, 0.7, 0.4), 14.0, 30.0, 0.4)
	fx.sparks(pos, 70)
	for i in 6:
		fx.puff(pos + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6)), 2.5)
	Sfx.play("explode_big", pos, 3.0, 0.7)
	Sfx.play("thump", pos, 4.0)
	shake_at(pos, 1.1, 70.0)
	for o in cars:
		if o == c or o.dead:
			continue
		var d := o.global_position.distance_to(pos)
		if d > 19.0:
			continue
		var f := 1.0 - d / 19.0
		o.take_damage(48.0 * (0.4 + 0.6 * f), c, "quake")
		if not o.is_boss:
			var dir := (o.global_position - pos)
			dir.y = 0
			o.apply_central_impulse((dir.normalized() * 8.0 * f + Vector3(0, 3.0 * f + 1.0, 0)) * o.mass)
	for pr in arena.props:
		if pr.alive and pr.global_position.distance_to(pos) < 20.0:
			pr.take_hit(60.0, c)

func signature(c: Car) -> void:
	if c.has_perk("overcharged"):
		c.sig_boost_t = 3.0
	var f := c.forward()
	match c.def.get("power", c.key):
		"plow":
			c.apply_central_impulse(f * 18.0 * c.mass)
			c.shield = maxf(c.shield, 2.0)
			charges.append({"car": c, "t": 2.0, "hit": []})
			fx.shockwave(c.global_position + f * 3.0, 6.0, Color(1.0, 0.8, 0.2))
			Sfx.play("thump", c.global_position, 3.0)
		"swarm":
			var targets := []
			for o in cars:
				if o != c and not o.dead and o.cloak <= 0.0:
					targets.append(o)
			targets.sort_custom(func(a, b): return a.global_position.distance_to(c.global_position) < b.global_position.distance_to(c.global_position))
			for i in 6:
				var a := c.heading() + PI + (i - 2.5) * 0.35
				var t: Car = targets[i % targets.size()] if not targets.is_empty() else null
				launch(c, "drone", c.to_global(c.build.muzzle_special), Vector3(sin(a), 0.6, cos(a)).normalized(), t)
			Sfx.play("missile", c.global_position, 0.0, 1.6)
		"arc":
			_arc_lightning(c)
		"cryo":
			_cryo_pulse(c)
		"flame":
			c.flame_t = 3.0
			Sfx.play("flame", c.special_point(), 2.0)
		"cyclone":
			_cyclone(c)
		"mortar":
			var t := forward_target(c, 0.8, 95.0)
			var tp := c.global_position + f * 45.0
			if t:
				tp = t.global_position + t.linear_velocity * 1.4
			for i in 5:
				var aim := tp + Vector3(randf_range(-7, 7), 0, randf_range(-7, 7))
				var T0 := 1.4 + i * 0.12
				var from := c.to_global(c.build.muzzle_special)
				var y0 := from.y
				var v := Vector3((aim.x - from.x) / T0, (0.0 - y0) / T0 + 0.5 * 26.0 * T0, (aim.z - from.z) / T0)
				launch(c, "mortar", from, v, null, "lob", v)
			Sfx.play("thump", c.global_position, 3.0)
			Sfx.play("explode_small", c.global_position, -2.0, 1.4)
		"cloak":
			c.cloak = 5.0
			c.apply_central_impulse(f * 24.0 * c.mass)
			fx.sparks(c.center(), 40, c.def.glow)
			Sfx.play("shield", c.global_position)
			_decoy(c, 1)
			_decoy(c, -1)
			for n in get_children():
				if n is Projectile and n.target == c:
					n.target = null
	if c.is_player:
		hud.big(c.def.sp + "!", 0.9)

## Blade charge: anything in front of a charging car is shovelled aside, once per charge.
func _update_charges(dt: float) -> void:
	var keep := []
	for ch in charges:
		var c: Car = ch.car
		ch.t -= dt
		if c.dead or ch.t <= 0.0:
			continue
		var f := c.forward()
		for o in cars:
			if o == c or o.dead or ch.hit.has(o):
				continue
			var d := o.global_position - c.global_position
			var along := d.dot(f)
			if along > 0.0 and along < c.body_len * 0.5 + 4.0 and absf(d.dot(c.global_basis.x)) < 3.2:
				ch.hit.append(o)
				o.take_damage(55.0 if not o.is_boss else 30.0, c, "ram")
				var side := signf(d.dot(c.global_basis.x))
				if side == 0.0:
					side = 1.0
				o.apply_central_impulse((c.global_basis.x * side * 12.0 + f * 6.0 + Vector3(0, 1.5, 0)) * o.mass * (0.4 if o.is_boss else 1.0))
				fx.sparks(o.center(), 40, Color(1.0, 0.8, 0.3))
				Sfx.play("thump", o.global_position, 3.0)
		keep.append(ch)
	charges = keep

## Cyclone: a cone of wind that throws every car in front away and up.
func _cyclone(c: Car) -> void:
	var f := c.forward()
	for i in 4:
		fx.shockwave(c.global_position + f * (5.0 + i * 7.0), 5.0 + i * 3.0, Color(0.7, 1.0, 0.95))
	fx.sparks(c.center() + f * 4.0, 50, Color(0.8, 1.0, 0.95))
	Sfx.play("shield", c.global_position, 3.0, 0.6)
	for o in cars:
		if o == c or o.dead:
			continue
		var d := o.global_position - c.global_position
		var dist := d.length()
		if dist > 40.0 or dist < 0.1:
			continue
		if d.normalized().dot(f) < 0.55:
			continue
		var k := 1.0 - dist / 45.0
		var flat := d.normalized()
		flat.y = 0.0
		var push := (flat.normalized() * 22.0 + Vector3(0, 4.0, 0)) * k * (0.35 if o.is_boss else 1.0)
		o.apply_central_impulse(push * o.mass)
		o.apply_torque_impulse(Vector3(0, randf_range(-2, 2), 0) * o.mass * 1.0)
		o.take_damage(18.0 * k + 6.0, c, "wind")

## A hologram copy of the car that speeds off sideways and fades.
func _decoy(c: Car, side: int) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	n.global_transform = c.global_transform
	var body := CarModels.build(c.def.style, c.def).root as Node3D
	n.add_child(body)
	var holo := MK.additive(c.def.glow, 1.4)
	for mi in CarModels._meshes_in(body):
		(mi as MeshInstance3D).material_override = holo
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var dir := (c.forward().rotated(Vector3.UP, side * 0.6)) * 34.0
	var tw := create_tween()
	tw.tween_property(n, "global_position", n.global_position + dir * 3.0, 3.0)
	tw.parallel().tween_property(n, "scale", Vector3(1, 1, 1) * 0.98, 3.0)
	tw.tween_callback(n.queue_free)
	return n

func _arc_lightning(c: Car) -> void:
	var from: Car = c
	var hit: Array = []
	var a0 := c.special_point()
	for i in 3:
		var best: Car = null
		var bd := 48.0 if i == 0 else 32.0
		for o in cars:
			if o == c or o.dead or o.cloak > 0.0 or o in hit:
				continue
			var d := o.global_position.distance_to(from.global_position)
			if d > bd:
				continue
			if i == 0 and c.forward().angle_to(o.global_position - c.global_position) > 1.1:
				continue
			bd = d
			best = o
		if best == null:
			break
		fx.bolt(a0 if i == 0 else from.center(), best.center(), Color(0.5, 0.9, 1.0))
		hit.append(best)
		best.take_damage(24.0, c, "zap")
		best.stun = maxf(best.stun, 0.3 if best.is_boss else 1.2)
		fx.sparks(best.center(), 24, Color(0.5, 0.9, 1.0))
		from = best
	if hit.is_empty():
		fx.bolt(a0, c.global_position + c.forward() * 30.0 + Vector3(0, 1, 0))
	Sfx.play("zap", c.global_position, 3.0)

func _cryo_pulse(c: Car) -> void:
	var f := c.forward()
	for i in 3:
		fx.shockwave(c.global_position + f * (6.0 + i * 8.0), 6.0 + i * 3.0, Color(0.5, 0.85, 1.0))
	fx.sparks(c.center() + f * 4.0, 60, Color(0.7, 0.95, 1.0))
	fx.flash(c.center() + f * 8.0, Color(0.5, 0.8, 1.0), 10.0, 30.0)
	for o in cars:
		if o == c or o.dead:
			continue
		var d := o.global_position - c.global_position
		if d.length() > 38.0 or f.angle_to(Vector3(d.x, 0, d.z)) > 0.6:
			continue
		_freeze_hit(o, 1.0 if o.is_boss else 1.8, c)
		o.take_damage(12.0, c, "ice")
	c.heal(25.0)
	Sfx.play("freeze", c.global_position, 3.0)

## Online, freezes are decided by the shooter's machine like damage is.
func _freeze_hit(o: Car, t: float, src) -> void:
	if Net.online:
		if o.puppet and src == player:
			Net.send_freeze(o, t)
		return
	o.freeze(t)

func combo(c: Car, id: String, ai_cost := true) -> void:
	if ai_cost and c.ai:
		var cost := 0
		for cb in Data.COMBOS:
			if cb.id == id:
				cost = cb.cost
		if c.energy < cost:
			return
		c.energy -= cost
	match id:
		"freeze":
			var t := forward_target(c, 0.6, 120.0)
			launch(c, "ice", c.muzzle(0) + Vector3(0, 0.3, 0), c.forward(), t)
			Sfx.play("freeze", c.global_position, -3.0)
		"shield":
			c.shield = 4.0
			Sfx.play("shield", c.global_position)
		"rear":
			for i in 2:
				var back := -c.forward()
				var p := c.to_global(Vector3((i - 0.5) * 1.2, 1.0, -3.0))
				for k in 8:
					get_tree().create_timer(k * 0.06, false).timeout.connect(func(): if is_instance_valid(c) and not c.dead: _spawn_bullet(c, c.to_global(Vector3((i - 0.5) * 1.2, 1.0, -3.0)), -c.forward(), 5.0))
			Sfx.play("mg", c.global_position)
		"mine":
			drop_mine(c)
		"jump":
			if c.grounded:
				c.apply_central_impulse(Vector3(0, 9.0, 0) * c.mass)
				Sfx.play("thump", c.global_position)

# ------------------------------------------------------------------ environment

func _car_env(c: Car, dt: float) -> void:
	var p := c.global_position
	var z := arena.in_zone(p) if p.y < 3.0 else ""
	# deep water only below the waterline: piers and anything raised over it stay dry
	if z == "water" and p.y > 1.1:
		z = ""
	c.zone_t = z
	if z != "water":
		c.water_t = 0.0
	if z == "lava":
		c.take_damage(30.0 * dt, null, "lava", false)
		c.burn = maxf(c.burn, 2.0)
		if c.zone_hit_cd <= 0.0:
			c.zone_hit_cd = 0.6
			if not c.is_boss:
				c.apply_central_impulse(Vector3(0, 4.0, 0) * c.mass)
			fx.sparks(p, 20, Color(1, 0.5, 0.1))
	elif z == "water":
		# deep harbour water: the car wallows, slows and takes on water; after a few
		# seconds the harbour tug drags it back to the nearest quay, at a cost
		var hv := Vector3(c.linear_velocity.x, 0, c.linear_velocity.z)
		c.linear_velocity -= hv * minf(1.0, 0.8 * dt)
		c.take_damage(12.0 * dt, null, "water", false)
		c.water_t += dt
		if c.zone_hit_cd <= 0.0:
			c.zone_hit_cd = 0.5
			fx.sparks(p + Vector3(0, 0.6, 0), 10, Color(0.75, 0.9, 1.0))
			if c == player:
				hud.toast("SINKING! GET OUT OF THE WATER")
		if c.water_t > 4.0 and not c.dead:
			c.water_t = 0.0
			var best := p
			var bd := 1e9
			for q in arena.district.nav:
				var d := Vector2(q.x - p.x, q.z - p.z).length()
				if d < bd:
					bd = d
					best = q
			c.take_damage(c.max_hp * 0.15, null, "water", false)
			c.global_position = best + Vector3(0, 1.2, 0)
			c.linear_velocity = Vector3.ZERO
			c.angular_velocity = Vector3.ZERO
			fx.flash(best + Vector3(0, 2, 0), Color(0.6, 0.85, 1.0), 6.0, 14.0)
			if c == player:
				hud.toast("HAULED OUT OF THE HARBOUR  -15% ARMOR")
	elif z == "shock":
		c.take_damage(12.0 * dt, null, "shock", false)
		if c.zone_hit_cd <= 0.0:
			c.zone_hit_cd = 0.8
			c.stun = maxf(c.stun, 0.6)
			fx.bolt(p + Vector3(randf_range(-3, 3), 0.2, randf_range(-3, 3)), c.center(), Color(0.3, 0.9, 1.0))
			Sfx.play("zap", p, -4.0)
	for b in arena.balls:
		var bp: Vector3 = b.pos
		if c.center().distance_to(bp) < 3.0 + 2.6:
			var cd: float = ball_cd.get(c, 0.0)
			if Time.get_ticks_msec() / 1000.0 > cd:
				ball_cd[c] = Time.get_ticks_msec() / 1000.0 + 1.0
				c.take_damage(30.0, null, "ball")
				var dir := (c.global_position - bp)
				dir.y = 0
				c.apply_central_impulse((dir.normalized() * 16.0 + Vector3(0, 3.0, 0)) * c.mass * (0.3 if c.is_boss else 1.0))
				fx.sparks(c.center(), 40)
				Sfx.play("crunch", c.global_position, 4.0)
				if c.is_player:
					shake(0.8)

# ------------------------------------------------------------------ pickups

func nearest_pad(pos: Vector3, types: Array):
	var best = null
	var bd := 1e9
	for p in arena.pads:
		if p.t > 0.0 or not (p.type in types):
			continue
		var d: float = p.pos.distance_to(pos)
		if d < bd:
			bd = d
			best = p
	return best

func _update_pickups() -> void:
	for c in cars:
		if c.dead or c.minion or c.is_boss:
			continue
		for p in arena.pads:
			if p.t > 0.0:
				continue
			if Vector2(c.global_position.x - p.pos.x, c.global_position.z - p.pos.z).length() > 3.4 or absf(c.global_position.y - p.pos.y) > 3.0:
				continue
			if c.puppet:
				continue
			if _give(c, p.type):
				p.t = 14.0 if p.type == "health" else 8.0
				p.item.visible = false
				p.light.visible = false
				if Net.online:
					Net.send_pad(arena.pads.find(p))
		for d in drops:
			if d.taken or c.puppet:
				continue
			if c.global_position.distance_to(d.pos) < 3.0 and _give(c, d.type):
				d.taken = true
				d.node.queue_free()
	var keep := []
	for d in drops:
		if d.taken:
			continue
		d.life -= get_physics_process_delta_time()
		d.node.rotation.y += 0.05
		if d.life <= 0.0:
			d.node.queue_free()
			continue
		keep.append(d)
	drops = keep

func _give(c: Car, type: String) -> bool:
	var took := false
	match type:
		"crate":
			c.sig.n = c.sig.max
			c.weapons["power"] = c.weapons.get("power", 0) + 2
			c.hp = minf(c.max_hp, c.hp + c.max_hp * 0.5)
			if c == player:
				hud.big("POWER CRATE!", 1.2)
				Sfx.play("pickup", c.global_position, 2.0)
			took = true
		"health":
			if c.hp < c.max_hp:
				c.heal(c.max_hp * 0.4)
				took = true
				if c.is_player:
					hud.toast("ARMOR REPAIRED")
		"turbo":
			if c.boost < 99.0:
				c.boost = 100.0
				c.energy = 100.0
				took = true
				if c.is_player:
					hud.toast("TURBO REFILLED")
		_:
			var w: Dictionary = Data.WEAPONS[type]
			if c.weapons[type] < Data.BACKPACK_MAX:
				c.weapons[type] = mini(c.weapons[type] + w.ammo, Data.BACKPACK_MAX)
				took = true
				if c.is_player:
					hud.toast(w.name.to_lower().capitalize() + " loaded  (" + str(c.weapons[type]) + ")")
	if took and c.is_player:
		st.pickups += 1
	if took:
		Sfx.play("pickup", c.global_position, 0.0 if c.is_player else -8.0)
		fx.flash(c.center(), Color(0.6, 1.0, 0.6), 4.0, 10.0)
	return took

func spawn_drop(pos: Vector3, kind: String) -> void:
	var type := kind
	if kind == "weapon":
		type = ["homing", "homing", "fire", "napalm", "mines", "ricochet", "power"].pick_random()
	var n := Node3D.new()
	add_child(n)
	n.global_position = pos + Vector3(0, 1.4, 0)
	var col: Color = Data.WEAPONS[type].color if Data.WEAPONS.has(type) else Color(0.2, 1.0, 0.4)
	arena._pickup_icon(n, type, col)
	var tag := Arena.pickup_label(type, col)
	tag.position = Vector3(0, 1.8, 0)
	n.add_child(tag)
	var spr := Arena.pickup_sprite(type, arena)
	spr.position = Vector3(0, 3.0, 0)
	n.add_child(spr)
	var l := OmniLight3D.new()
	l.light_cull_mask = 0 if Game.lite() else 0xFFFFF
	l.light_color = col
	l.light_energy = 1.5
	l.omni_range = 6.0
	n.add_child(l)
	drops.append({"pos": pos, "type": type, "node": n, "life": 25.0, "taken": false})

# ------------------------------------------------------------------ rules

func on_player_hit(amount: float) -> void:
	hud.damage_flash(clampf(amount / 25.0, 0.15, 1.0))
	shake(clampf(amount / 30.0, 0.1, 0.6))

## A wreck keeps burning for a while and its fuel tank goes up a moment later.
func _burning_wreck(c: Car) -> void:
	var fl := FX.particles("flames", 26, 0.8, "add", FX.tex_puff(), 1.4)
	fl.emitting = true
	fl.add_to_group("wreck_fx")
	c.add_child(fl)
	fl.position = Vector3(0, 1.2, 0)
	var sm := FX.particles("damage_smoke", 20, 3.0, "mix", FX.tex_puff(), 2.2)
	sm.emitting = true
	sm.add_to_group("wreck_fx")
	c.add_child(sm)
	sm.position = Vector3(0, 1.8, 0)
	var glow := OmniLight3D.new()
	glow.light_cull_mask = 0 if Game.lite() else 0xFFFFF
	glow.light_color = Color(1.0, 0.5, 0.15)
	glow.light_energy = 2.2
	glow.omni_range = 9.0
	glow.position = Vector3(0, 1.5, 0)
	glow.add_to_group("wreck_fx")
	c.add_child(glow)
	var wcb: WeakRef = weakref(c)
	get_tree().create_timer(randf_range(1.6, 2.6), false).timeout.connect(func():
		var cb: Variant = wcb.get_ref()
		if cb:
			fx.explosion(cb.center() + Vector3(0, 0.8, 0), 1.3, Color(1.0, 0.6, 0.2))
			Sfx.play("explode_small", cb.global_position, 2.0)
			shake_at(cb.global_position, 0.5, 45.0))
	if endless and not c.is_player:
		_wrecks.append(c)
		var wr: WeakRef = weakref(c)
		get_tree().create_timer(14.0, false).timeout.connect(func(): _clear_wreck(wr.get_ref()))
		while _wrecks.size() > E_WRECK_CAP:
			_clear_wreck(_wrecks[0])
	var wc: WeakRef = weakref(c)
	var wfl: WeakRef = weakref(fl)
	var wsm: WeakRef = weakref(sm)
	var wgl: WeakRef = weakref(glow)
	get_tree().create_timer(9.0, false).timeout.connect(func():
		var c2: Variant = wc.get_ref()
		var fl2: Variant = wfl.get_ref()
		var sm2: Variant = wsm.get_ref()
		var gl2: Variant = wgl.get_ref()
		if c2:
			c2.wreck_out = true
		if fl2:
			fl2.emitting = false
		if sm2:
			sm2.emitting = false
		if gl2:
			create_tween().tween_property(gl2, "light_energy", 0.0, 2.0))

func on_car_died(c: Car, killer) -> void:
	c.burst()
	_burning_wreck(c)
	fx.explosion(c.center(), 2.6 if not c.is_boss else 4.5)
	fx.explosion(c.center() + Vector3(0, 1.5, 0), 1.2)
	Sfx.play("explode_big", c.global_position, 6.0)
	shake_at(c.global_position, 1.0, 80.0)
	var kname := ""
	if killer is Car and killer != c:
		killer.kills += 1
		killer.sig.n = mini(killer.sig.n + 1, killer.sig.max) if killer.is_player else killer.sig.n
		kname = killer.display_name()
	else:
		kname = "THE ARENA"
	hud.feed(kname, c.display_name(), killer == player, c == player)
	# wrecks spill what they were carrying
	if not c.is_player and not c.puppet and not c.minion and not Net.online:
		var loot := "health" if randf() < 0.35 else "weapon"
		var lp := c.global_position
		get_tree().create_timer(0.6, false).timeout.connect(func(): spawn_drop(lp, loot))
	if killer is Car and killer == player and not c.is_player:
		if player.has_perk("salvage") and not Net.online:
			var wp := c.global_position
			get_tree().create_timer(0.7, false).timeout.connect(func():
				spawn_drop(wp + Vector3(2, 0, 0), "health")
				spawn_drop(wp - Vector3(2, 0, 0), "homing"))
		if player.has_perk("grudge"):
			player.boost = 100.0
	if c == player and killer is Car and killer != c and not killer.is_boss:
		_set_nemesis(killer)
	if c == nemesis and killer != player and c != player:
		_set_nemesis(null)
		bounty = 0
	if killer == player and c == nemesis:
		var pay := bounty
		_set_nemesis(null)
		bounty = 0
		st.revenges += 1
		hud.big("REVENGE!  BOUNTY +%d" % pay, 2.0)
		add_score(pay, "BOUNTY")
	if killer == player and not c.is_player:
		if streak_t > 0.0:
			streak += 1
		else:
			streak = 1
		streak_t = 5.0
		var words := ["", "WRECKED " + c.display_name(), "DOUBLE KILL!", "TRIPLE KILL!", "RAMPAGE!", "UNSTOPPABLE!"]
		hud.big(words[mini(streak, words.size() - 1)], 1.4)
		# score: every kill in a streak counts for more
		st.kills += 1
		st.best_streak = maxi(st.best_streak, streak)
		if streak == 2:
			st.doubles += 1
		mult = minf(1.0 + 0.5 * (streak - 1), 3.0)
		var pts := int((300 if c.is_boss else 100) * mult)
		add_score(pts, "x%s" % str(mult).trim_suffix(".0") if mult > 1.0 else "")
		hitstop(0.12)
		shake(1.0)
		player.sig.n = mini(player.sig.n + 1, player.sig.max)
		player.heal(15.0)
		hud.toast("+15 ARMOR")
	if c == boss:
		# minions flee the field
		for o in cars:
			if o.minion and not o.dead:
				o.take_damage(9999.0, null, "boss")

func boss_phase(c: Car) -> void:
	hitstop(0.2)
	hud.big(c.display_name() + " IS ENRAGED", 1.6)
	Sfx.play("horn", null, 0.0, 0.8)
	shake(0.7)
	for m in c.meshes:
		pass

func summon_minions(c: Car, n: int) -> void:
	hud.big("THE WARDEN CALLS FOR HELP", 1.6)
	Sfx.play("horn", null, 0.0, 1.1)
	var pool := Data.DRIVER_KEYS.duplicate()
	pool.erase(player.key)
	pool.shuffle()
	for i in n:
		var a := randf() * TAU
		var p = Vector3(sin(a), 0, cos(a)) * level.S * 0.75
		var m := _spawn(pool[i % pool.size()], false, p, 0.5)
		m.minion = true
		m.max_hp *= 0.5
		m.hp = m.max_hp
		fx.flash(p + Vector3(0, 3, 0), Color(1, 0.7, 0.2), 10.0, 20.0)
	hud.rebuild_targets()

func toast_world(msg: String) -> void:
	hud.toast(msg)

func enemies_left() -> int:
	var n := 0
	for c in cars:
		if not c.is_player and not c.dead and not c.minion:
			n += 1
	return n

## Enemies still to beat, counting the waves not yet on the field.
func enemies_remaining() -> int:
	var n := enemies_left()
	for w in reinforce:
		n += w
	return n

# ------------------------------------------------------------ nemesis and bounty
## The car that wrecks the player becomes the nemesis: a marker hangs over it, visible
## through walls, and a bounty that grows each time it wrecks the player again.
var bounty := 0
var _nemesis_mark: Node3D

func _set_nemesis(c) -> void:
	if _nemesis_mark and is_instance_valid(_nemesis_mark):
		_nemesis_mark.queue_free()
	_nemesis_mark = null
	if nemesis and is_instance_valid(nemesis) and nemesis.has_meta("far_marker"):
		(nemesis.get_meta("far_marker") as Label3D).modulate = Color(1.0, 0.25, 0.15) if not nemesis.is_boss else Color(1.0, 0.1, 0.6)
	if c == null:
		nemesis = null
		return
	bounty = (bounty + 250) if c == nemesis else 300
	nemesis = c
	var n := Node3D.new()
	n.position = Vector3(0, 7.2 if not c.is_boss else 9.5, 0)
	c.add_child(n)
	var l := Label3D.new()
	l.font = UI.title_font()
	l.text = "NEMESIS\nBOUNTY %d" % bounty
	l.font_size = 44
	l.outline_size = 12
	l.modulate = Color(0.85, 0.3, 1.0)
	l.outline_modulate = Color(0.05, 0, 0.08, 0.9)
	l.fixed_size = true
	l.pixel_size = 0.0011
	l.no_depth_test = true
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	n.add_child(l)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 2.6
	tm.outer_radius = 2.9
	ring.mesh = tm
	ring.material_override = MK.glow(Color(0.8, 0.25, 1.0), 3.0)
	ring.position = Vector3(0, -6.8 if not c.is_boss else -9.1, 0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(ring)
	_nemesis_mark = n
	if c.has_meta("far_marker"):
		(c.get_meta("far_marker") as Label3D).modulate = Color(0.85, 0.3, 1.0)
	hud.toast("NEW NEMESIS: %s  ·  BOUNTY %d" % [c.display_name(), bounty])

# ------------------------------------------------------------ Endless Mayhem
## Waves without end: wave N brings 2+N cars (at most 6 on the field at once), each wave
## 12% tougher, a boss with two escorts every 4th wave, and a perk draft between waves.
var endless := false
var e_wave := 1
var e_queue := 0
var e_spawn_t := 0.0
var e_drafting := false
var e_boss_key := ""
var e_escort := false
const E_FIELD_CAP := 6
const E_WRECK_CAP := 6
var _wrecks: Array = []
## Endless Mayhem stacking upgrades, offered once the unique perks run low.
const E_UPGRADES := {
	"plating": {"name": "ARMOR PLATING", "desc": "+20% max armor, and repairs that much."},
	"rounds": {"name": "HEAVY ROUNDS", "desc": "+12% damage with every weapon."},
	"capacitor": {"name": "QUICK CAPACITOR", "desc": "Special recharges 20% faster."},
}

## Endless Mayhem: a wreck sinks into the ground and leaves the match, so waves never pile them up.
func _clear_wreck(c) -> void:
	_wrecks.erase(c)
	if not is_instance_valid(c) or not c.dead or c.is_queued_for_deletion() or c.has_meta("sinking"):
		return
	c.set_meta("sinking", true)
	if c == nemesis:
		_set_nemesis(null)
		bounty = 0
	if c == boss:
		boss = null
	c.set("freeze", true)
	c.collision_layer = 0
	c.collision_mask = 0
	for ch in c.get_children():
		if ch.is_in_group("wreck_fx"):
			ch.queue_free()
	var tw := create_tween()
	tw.tween_property(c, "global_position", c.global_position - Vector3(0, 2.5, 0), 2.0)
	var wk: WeakRef = weakref(c)
	tw.tween_callback(func():
		var ck: Variant = wk.get_ref()
		if ck == null:
			return
		cars.erase(ck)
		if ck.ai:
			ais.erase(ck.ai)
		ck.queue_free()
		hud.rebuild_targets())

func _endless_tick(dt: float) -> void:
	if e_drafting:
		return
	if e_queue > 0:
		if enemies_left() < E_FIELD_CAP:
			e_spawn_t -= dt
			if e_spawn_t <= 0.0:
				e_spawn_t = 1.2
				e_queue -= 1
				_endless_spawn()
		return
	if enemies_left() == 0:
		_endless_cleared()

func _endless_spawn() -> void:
	var D: Dictionary = Game.diff()
	var hp: float = D.hp * (1.0 + 0.12 * (e_wave - 1))
	var pos := _endless_spawn_pos()
	if e_boss_key != "":
		# the first boss is a lighter version; later bosses grow slower than the field
		var bmul: float = 0.6 if e_wave == 4 else 0.8 * (1.0 + 0.08 * (e_wave - 1))
		var b := _spawn(e_boss_key, false, pos, D.boss * bmul)
		boss = b
		hud.show_boss(b)
		hud.big("%s ENTERS THE ARENA" % b.def.car.to_upper(), 2.0)
		Sfx.play("horn", null, 0.0, 0.8)
		e_boss_key = ""
	else:
		var pool := Data.DRIVER_KEYS.duplicate()
		pool.erase(player.key)
		_spawn(pool.pick_random(), false, pos, hp)
	fx.flash(pos + Vector3(0, 3, 0), Color(1, 0.6, 0.2), 8.0, 20.0)
	hud.rebuild_targets()

func _endless_spawn_pos() -> Vector3:
	if arena.district:
		var pts: Array = arena.district.nav.filter(func(q): return q.distance_to(player.global_position) > 70.0)
		if pts.size() > 0:
			return pts.pick_random()
	var sp: Array = arena.spawn_points.filter(func(q): return q.distance_to(player.global_position) > 40.0)
	return sp.pick_random() if sp.size() > 0 else arena.spawn_points.pick_random()

func _endless_cleared() -> void:
	e_drafting = true
	var cleared := e_wave
	st["wave"] = cleared
	var unlock := Game.record_wave(player.key, cleared)
	hud.big("WAVE %d CLEARED" % cleared, 1.6)
	Sfx.play("pickup", null, 0.0, 0.8)
	if unlock != "":
		hud.toast("NEW PAINT UNLOCKED: " + unlock)
	add_score(150 * cleared, "WAVE")
	get_tree().create_timer(1.6, false).timeout.connect(func():
		if state != "play" or player.dead:
			e_drafting = false
			return
		var owned: Array = player.perks
		var pool: Array = Data.PERKS.keys().filter(func(k): return not (k in owned))
		pool.shuffle()
		var cards := []
		for k in pool.slice(0, 3):
			cards.append({"id": k, "name": Data.PERKS[k].name, "desc": Data.PERKS[k].desc})
		# unique perks running out: stacking upgrades fill the empty slots
		var ups: Array = E_UPGRADES.keys()
		ups.shuffle()
		for u in ups:
			if cards.size() >= 3:
				break
			var lvl: int = int(player.upgrades.get(u, 0))
			cards.append({"id": u, "name": E_UPGRADES[u].name + ("  (LEVEL %d)" % (lvl + 1) if lvl > 0 else ""), "desc": E_UPGRADES[u].desc})
		cards.append({"id": "repair", "name": "FIELD REPAIR", "desc": "+35% armor and a full missile rack."})
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		hud.show_draft(e_wave + 1, cards, _endless_pick))

func _add_perk(c: Car, id: String) -> void:
	if id in c.perks or not Data.PERKS.has(id):
		return
	c.perks.append(id)
	if id == "overcharged":
		c.sig.max = 1
		c.sig.n = mini(c.sig.n, 1)

func _endless_pick(id: String) -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	if id == "repair":
		player.hp = minf(player.max_hp, player.hp + player.max_hp * 0.35)
		for w in ["homing", "fire", "power"]:
			player.weapons[w] = maxi(int(player.weapons.get(w, 0)), int(Data.WEAPONS[w].ammo))
	elif E_UPGRADES.has(id):
		player.upgrades[id] = int(player.upgrades.get(id, 0)) + 1
		match id:
			"plating":
				var extra: float = player.max_hp * 0.2
				player.max_hp += extra
				player.hp = minf(player.max_hp, player.hp + extra)
			"rounds":
				player.dmg_mul *= 1.12
		hud.toast(E_UPGRADES[id].name)
	else:
		_add_perk(player, id)
		hud.toast(Data.PERKS[id].name)
	e_wave += 1
	if e_wave % 4 == 0:
		e_boss_key = "dreadnought" if e_wave == 4 else "warden"
		# boss plus one escort at wave 4, two later; the pit crew patches you up first
		e_queue = 2 if e_wave == 4 else 3
		player.hp = minf(player.max_hp, player.hp + player.max_hp * 0.4)
		player.weapons["power"] = int(player.weapons.get("power", 0)) + 1
		hud.toast("BOSS WAVE: ARMOR PATCHED  +1 POWER MISSILE")
	else:
		e_queue = 2 + e_wave
	e_spawn_t = 2.0
	hud.big("WAVE %d" % e_wave, 2.0)
	Sfx.play("horn", null, -2.0, 1.0)
	e_drafting = false

func _reinforcements(dt: float) -> void:
	if reinforce.is_empty():
		return
	if wave_t < 0.0:
		if enemies_left() <= 2:
			wave_t = 3.0
			hud.big("REINFORCEMENTS INBOUND", 2.0)
			Sfx.play("horn", null, 0.0, 0.9)
		return
	wave_t -= dt
	if wave_t > 0.0:
		return
	wave_t = -1.0
	var n: int = reinforce.pop_front()
	var pool := Data.DRIVER_KEYS.duplicate()
	pool.erase(player.key)
	pool.shuffle()
	# enter from the district streets, away from the player
	var pts: Array = arena.district.nav.filter(func(q): return q.distance_to(player.global_position) > 90.0 and (absf(q.x) > arena.S_in + 5.0 or absf(q.z) > arena.S_in + 5.0))
	pts.shuffle()
	var D: Dictionary = Game.diff()
	for i in n:
		var pos: Vector3 = pts[i % pts.size()] if pts.size() > 0 else Vector3(0, 0, arena.S * 0.8)
		var c := _spawn(pool[i % pool.size()], false, pos, D.hp)
		fx.flash(pos + Vector3(0, 3, 0), Color(1, 0.6, 0.2), 8.0, 20.0)
	hud.rebuild_targets()

# ---------------------------------------------------------------- tire marks
func _skid_setup() -> void:
	_skid = MultiMesh.new()
	_skid.transform_format = MultiMesh.TRANSFORM_3D
	_skid.use_colors = true
	var q := QuadMesh.new()
	q.size = Vector2(0.32, 1.0)
	q.orientation = PlaneMesh.FACE_Y
	_skid.mesh = q
	_skid.instance_count = SKID_N
	for i in SKID_N:
		_skid.set_instance_transform(i, Transform3D(Basis(), Vector3(0, -500, 0)))
		_skid.set_instance_color(i, Color(0, 0, 0, 0))
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(1, 1, 1)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _skid
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _skid_tick(dt: float) -> void:
	_skid_t -= dt
	if _skid_t > 0.0:
		return
	_skid_t = 0.05
	for c in cars:
		if c.dead or not c.grounded or c.speed() < 6.0:
			continue
		if c != player and c.global_position.distance_to(player.global_position) > 70.0:
			continue
		var slide := absf(c.linear_velocity.dot(c.global_basis.x))
		var hard: bool = c.drifting or slide > 5.0 or (c.inp.handbrake and c.speed() > 10.0)
		for w in c.wheel_nodes:
			if c.to_local(w.global_position).z > 0.0 or not w.is_in_contact():
				_skid_last.erase(w)
				continue
			if not hard:
				_skid_last.erase(w)
				continue
			var p: Vector3 = w.hit_point + w.ground_normal * 0.03
			if _skid_last.has(w):
				var a: Vector3 = _skid_last[w]
				var seg := p - a
				var len := seg.length()
				if len > 0.15 and len < 4.0:
					var z := seg / len
					var y: Vector3 = w.ground_normal
					var x := y.cross(z).normalized()
					var b := Basis(x, y, x.cross(y)) * Basis.from_scale(Vector3(1, 1, len))
					_skid.set_instance_transform(_skid_i, Transform3D(b, (a + p) * 0.5))
					_skid.set_instance_color(_skid_i, Color(0.02, 0.02, 0.02, clampf(slide / 10.0, 0.35, 0.7)))
					_skid_i = (_skid_i + 1) % SKID_N
			_skid_last[w] = p

# ---------------------------------------------------------------- missions
func _mission_setup(player_key: String, D: Dictionary) -> void:
	mission = Game.mission
	m_time = float(mission.time)
	st.mreward = int(mission.reward)
	var mod: String = mission.get("mod", "")
	if mod == "glass":
		player.max_hp *= 0.6
		player.hp = player.max_hp
	elif mod == "arsenal":
		for w in ["homing", "fire", "power"]:
			player.weapons[w] = 5
	match mission.type:
		"wreck":
			var have := enemies_left()
			while have < int(mission.goal) + 1:
				reinforce.append(3)
				have += 3
		"hunt":
			var t := _spawn(mission.target, false, _far_point(90.0), D.hp * 2.6)
			_mark(t, "TARGET")
		"convoy":
			for k in mission.trucks:
				var t := _spawn(k, false, _far_point(70.0), D.hp * 1.7)
				t.ai.passive = true
				t.spd_up = 0.8
				_mark(t, "CONVOY")
		"survive":
			pass
	if mod == "double":
		for i in int(ceil(mission.foes * 0.5)):
			_spawn(Data.DRIVER_KEYS.pick_random(), false, _far_point(80.0), D.hp)

## A street point at least `min_d` from the player.
func _far_point(min_d: float) -> Vector3:
	if arena.district:
		for i in 40:
			var q: Vector3 = arena.random_nav_point()
			if q.distance_to(player.global_position) > min_d:
				q.y = arena.ground_height(q.x, q.z) + 1.5
				return q
	var sp: Array = arena.spawn_points
	return sp[randi() % sp.size()]

## Tag an objective car: a tall red beam and a name tag that show through walls.
func _mark(c: Car, tag: String) -> void:
	c.marked = true
	marked.append(c)
	var l := Label3D.new()
	l.text = tag
	l.font = UI.title_font()
	l.font_size = 72
	l.outline_size = 16
	l.modulate = Color(1, 0.25, 0.15)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0009
	l.position = Vector3(0, 4.5, 0)
	c.add_child(l)
	var beam := MK.add(c, MK.cyl(0.5, 0.5, 40.0, 8), MK.additive(Color(1, 0.2, 0.1), 1.4, FX.tex_soft()), Vector3(0, 20, 0), Vector3.ZERO, Vector3.ONE, false)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func marked_left() -> int:
	var n := 0
	for c in marked:
		if is_instance_valid(c) and not c.dead:
			n += 1
	return n

## The line under the map name while a mission runs.
func objective_text() -> String:
	var t := Missions.clock(maxf(m_time, 0.0))
	match mission.type:
		"wreck":
			return "WRECKED %d / %d   %s" % [mini(st.kills, mission.goal), mission.goal, t]
		"hunt":
			return "TARGET: %s   %s" % ["DOWN" if marked_left() == 0 else "ACTIVE", t]
		"convoy":
			return "CONVOY LEFT: %d   %s" % [marked_left(), t]
		"survive":
			return "SURVIVE   %s" % t
		"boss":
			return "DEFEAT THE BOSS   %s" % t
	return t

func _mission_tick(dt: float) -> void:
	if state != "play":
		return
	m_time -= dt
	# survive and wreck missions keep the field full
	if mission.type == "survive" and enemies_left() < int(mission.foes) and wave_t < 0.0 and reinforce.is_empty():
		reinforce.append(mini(3, int(mission.foes) - enemies_left() + 1))
		wave_t = 2.0
	if mission.type == "wreck" and reinforce.is_empty() and enemies_left() <= 2 and st.kills < int(mission.goal):
		reinforce.append(3)
	if m_time <= 10.0 and m_time + dt > 10.0:
		hud.big("10 SECONDS!", 1.2)

func _mission_check() -> bool:
	var won := false
	match mission.type:
		"wreck":
			won = st.kills >= int(mission.goal)
		"hunt", "convoy":
			won = marked_left() == 0
		"survive":
			won = m_time <= 0.0 and not player.dead
		"boss":
			won = boss != null and boss.dead
	if won:
		var third := false
		match mission.type:
			"survive":
				third = st.kills >= int(mission.k3)
			"boss":
				third = match_time <= mission.time * 0.6
			_:
				third = m_time >= mission.time / 3.0
		st.mstars = 1 + (1 if st.lives_lost == 0 else 0) + (1 if third else 0)
		_end("win")
		return true
	if m_time <= 0.0:
		st.mstars = 0
		hud.big("TIME'S UP", 2.5)
		_end("lose")
		return true
	return false

func _check_end() -> void:
	if Game.mode == "online":
		_online_check()
		return
	if player.dead and lives > 0:
		if _respawn_t < 0.0:
			_respawn_t = 3.0
			hud.big("WRECKED  ·  %d %s LEFT" % [lives, "LIFE" if lives == 1 else "LIVES"], 2.5)
		_respawn_t -= get_physics_process_delta_time()
		if _respawn_t <= 0.0:
			_respawn_t = -1.0
			lives -= 1
			_respawn_player()
		return
	if player.dead:
		_end("lose")
	elif endless:
		return
	elif not mission.is_empty():
		_mission_check()
	elif enemies_left() == 0 and reinforce.is_empty() and wave_t < 0.0:
		_end("win")

func _end(r: String) -> void:
	state = "end"
	state_t = 0.0
	result = r
	Engine.time_scale = 0.4
	if r == "win" and not Net.online:
		# the final kill plays in slow motion, then eases back to the results pace
		Engine.time_scale = 0.2
		var tw := create_tween().set_ignore_time_scale(true)
		tw.tween_interval(1.2)
		tw.tween_method(func(v): if state == "end": Engine.time_scale = v, 0.2, 0.4, 0.8)
	if not mission.is_empty():
		hud.big("MISSION COMPLETE" if r == "win" else ("TIME'S UP" if m_time <= 0.0 else "MISSION FAILED"), 3.0)
	elif r == "win":
		hud.big("VICTORY" if boss == null else "BOSS DESTROYED", 3.0)
	else:
		hud.big("WRECKED", 3.0)


## Bring the player back in a fresh car at the spawn point furthest from every enemy.
## The backpack carries over.
func _respawn_player() -> void:
	var old := player
	var best: Vector3 = arena.spawn_points[0]
	var best_h: float = arena.spawn_heads[0]
	var best_d := -1.0
	for i in arena.spawn_points.size():
		var sp: Vector3 = arena.spawn_points[i]
		var dmin := 1e9
		for c in cars:
			if not c.dead and c != old:
				dmin = minf(dmin, c.global_position.distance_to(sp))
		if dmin > best_d:
			best_d = dmin
			best = sp
			best_h = arena.spawn_heads[i]
	st.lives_lost += 1
	player = _spawn(old.key, true, best, 1.25, best_h)
	player.weapons = old.weapons.duplicate()
	# perks and Endless upgrades survive a respawn
	for pk in old.perks:
		_add_perk(player, pk)
	player.upgrades = old.upgrades.duplicate()
	if endless:
		player.max_hp = old.max_hp
		player.hp = player.max_hp
	player.dmg_mul = old.dmg_mul
	player.sig.n = mini(old.sig.n, player.sig.max)
	player.shield = 3.0
	muzzle_light.reparent(player, false)
	muzzle_light.position = Vector3(0, 1.5, 3.0)
	_cam_yaw = player.heading()
	fx.flash(player.center(), Color(0.4, 0.8, 1.0), 8.0, 16.0)
	Sfx.play("pickup", player.global_position, 0.0, 0.7)
	hud.rebuild_targets()

# ------------------------------------------------------------------ online

## Spawn everyone: our car at our spawn point, the other players' cars as puppets.
func setup_online(lvl: String, roster: Dictionary, spawns: Dictionary) -> void:
	var me := Net.me()
	setup(lvl, str(roster[me].car), [])
	player.net_name = str(roster[me].name)
	var sp := arena.spawn_points
	var n := sp.size()
	var count := roster.size()
	var idx_of := func(id) -> int: return int(float(int(spawns[id])) * n / maxi(count, 1)) % n
	var mi: int = idx_of.call(me)
	player.global_transform = Transform3D(Basis(Vector3.UP, arena.spawn_heads[mi]), sp[mi] + Vector3(0, 1.6, 0))
	_cam_yaw = player.heading()
	for id in roster:
		if id == me:
			continue
		var k: int = idx_of.call(id)
		_spawn(str(roster[id].car), false, sp[k], 1.25, arena.spawn_heads[k], id)
	hud.rebuild_targets()
	lives = 0

func _online_check() -> void:
	if player.dead:
		if _respawn_t < 0.0:
			_respawn_t = 3.0
			hud.big("WRECKED  ·  BACK IN 3", 2.5)
		_respawn_t -= get_physics_process_delta_time()
		if _respawn_t <= 0.0:
			_respawn_t = -1.0
			_respawn_player()
			Net.send_respawn(player.key, player.global_position, player.heading())
	if Net.is_host and match_time >= Net.time_limit:
		Net.end_match()

func online_time_left() -> float:
	return maxf(0.0, Net.time_limit - match_time)

func net_use(c: Car, w: String) -> void:
	var keep := c.sel
	c.sel = w
	if w == "special":
		c.sig.n = maxi(c.sig.n, 1)
	elif w in c.weapons:
		c.weapons[w] = maxi(c.weapons[w], 1)
	else:
		return
	c.sp_cd = 0.0
	use_selected(c)
	c.sel = keep

func net_kill(c: Car, killer) -> void:
	c._die(killer)

func net_respawn(id: int, key: String, pos: Vector3, head: float) -> void:
	var c := _spawn(key, false, pos - Vector3(0, 1.6, 0), 1.25, head, id)
	c.shield = 3.0
	hud.rebuild_targets()

func net_remove(c: Car, _id: int) -> void:
	if is_instance_valid(c):
		cars.erase(c)
		c.queue_free()
	hud.rebuild_targets()
	hud.toast("A PLAYER LEFT")

func net_pad_taken(i: int) -> void:
	if i < 0 or i >= arena.pads.size():
		return
	var p = arena.pads[i]
	p.t = 14.0 if p.type == "health" else 8.0
	p.item.visible = false
	p.light.visible = false

func online_over(scores: Dictionary) -> void:
	if state == "end":
		return
	var top: Array = Net.ranking()
	var win: bool = top.size() > 0 and top[0][0] == Net.me()
	state = "end"
	state_t = 0.0
	result = "win" if win else "lose"
	Engine.time_scale = 0.6
	hud.big("YOU WIN!" if win else ("%s WINS" % top[0][1] if top.size() > 0 else "MATCH OVER"), 3.0)

## Freeze-frame for the big moments only (kills, power missile hits, turbo rams, boss
## phases). A cooldown stops them stacking, and each new one replaces the last timer.
var _hitstop_next := 0
var _hitstop_id := 0
const HITSTOP_SCALE := 0.15

func hitstop(dur: float) -> void:
	if Net.online or state != "play":
		return
	var now := Time.get_ticks_msec()
	if now < _hitstop_next:
		return
	_hitstop_next = now + 400 + int(dur * 1000.0)
	_hitstop_id += 1
	var id := _hitstop_id
	Engine.time_scale = HITSTOP_SCALE
	get_tree().create_timer(dur, true, false, true).timeout.connect(func():
		if id == _hitstop_id and state == "play" and Engine.time_scale == HITSTOP_SCALE:
			Engine.time_scale = 1.0)

func drift_reward(c: Car, t: float) -> void:
	hud.toast(("DRIFT  +TURBO" if t < 2.5 else "MEGA DRIFT  +TURBO") if Car.TURBO else ("DRIFT" if t < 2.5 else "MEGA DRIFT"))

func ram_callout(pl: Car, dealt: float, turbo: bool) -> void:
	if turbo:
		hitstop(0.12)
	hud.big("TURBO RAM!" if turbo else "RAM!", 0.7)
	add_score(int(dealt * (3.0 if turbo else 2.0)), "RAM")
	st["rams"] = int(st.get("rams", 0)) + 1

func add_score(pts: int, tag := "") -> void:
	st.score += pts
	hud.score_pop(pts, tag)

func player_hit_enemy(target: Car, amount: float, kind: String) -> void:
	st.dmg += amount
	st.score += int(amount)
	hud.hit_marker(kind != "mg" and kind != "burn" and kind != "fire")
	_dmg_acc[target] = _dmg_acc.get(target, 0.0) + amount
	if amount >= 8.0 or _dmg_acc[target] >= 12.0:
		_damage_number(target, _dmg_acc[target], amount >= 8.0)
		_dmg_acc[target] = 0.0
	if kind == "power":
		hitstop(0.14)

func _damage_number(target: Car, amt: float, big: bool) -> void:
	var l := Label3D.new()
	l.text = str(int(round(amt)))
	l.font = UI.title_font()
	l.font_size = 96 if big else 64
	l.outline_size = 18
	l.modulate = Color(1, 0.85, 0.2) if big else Color(1, 1, 1)
	l.outline_modulate = Color(0.2, 0.05, 0.0)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.pixel_size = 0.012
	add_child(l)
	l.global_position = target.center() + Vector3(randf_range(-1, 1), 2.0, randf_range(-1, 1))
	var tw := create_tween().set_parallel(true)
	tw.tween_property(l, "global_position", l.global_position + Vector3(0, 3.0, 0), 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.3)
	tw.chain().tween_callback(l.queue_free)
