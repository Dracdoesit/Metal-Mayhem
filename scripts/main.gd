extends Node
## Front end and flow: title, menus, driver select, tournament ladder, results, endings.

var showroom: Showroom
var match_node: MatchScene
var ui: CanvasLayer
var screen: Control
var sel_idx := 1
var b_level := 0
var b_foes := 5
var args := {}

func _ready() -> void:
	UI.body_font()
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.has_feature("web"):
		get_tree().node_added.connect(_note_added)
	ui = CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			args[a.substr(2, a.find("=") - 2)] = a.substr(a.find("=") + 1)
		elif a.begins_with("--"):
			args[a.substr(2)] = true
	# first run of v15: choose the preset this GPU can hold at 60 fps (measured on an M2:
	# Low 720p holds 60, Medium 1080p about 30, High 1440p about 20)
	if not Game.settings.get("gfx_picked", false):
		var gpu := RenderingServer.get_video_adapter_name()
		var base_apple := gpu.begins_with("Apple M") and not (gpu.contains("Pro") or gpu.contains("Max") or gpu.contains("Ultra"))
		Game.settings.gfx = "low" if base_apple or OS.has_feature("web") else "medium"
		Game.settings.gfx_picked = true
		print("GFX auto-picked ", Game.settings.gfx, " for ", gpu)
	# browsers that saved Medium before v32: move them to Low once (phones struggled at Medium)
	if OS.has_feature("web") and not Game.settings.get("web_gfx_v32", false):
		Game.settings.gfx = "low"
		Game.settings.web_gfx_v32 = true
	if args.has("gfx"):
		Game.settings.gfx = args.gfx
	if args.has("fixed-resolution"):
		Game.settings.dynres = false
	apply_render_scale()
	get_viewport().size_changed.connect(apply_render_scale)
	if args.has("auto"):
		var parts: PackedStringArray = str(args.auto).split(":")
		var lvl := parts[0]
		var car := parts[1] if parts.size() > 1 else "hornet"
		var boss := parts[2] if parts.size() > 2 else ""
		Game.start_battle(car, lvl, 5)
		if args.has("endless"):
			Game.mode = "endless"
		_start_match(lvl, car, [] if boss != "" else _pick_foes(int(args.get("foes", 3 if args.has("endless") else 5)), car), boss)
	elif args.has("mission"):
		var mp: PackedStringArray = str(args.mission).split(":")
		Game.mission = Missions.by_id(mp[0]) if mp[0] != "weekly" else Missions.weekly()[0]
		Game.driver = mp[1] if mp.size() > 1 else "hornet"
		_start_mission()
	elif args.has("nethost"):
		# test hook: --nethost=level:car:players[:seconds]
		var hp: PackedStringArray = str(args.nethost).split(":")
		_wire_net()
		Net.my_name = "Host"
		Net.my_car = hp[1] if hp.size() > 1 else "hornet"
		Net.level = hp[0]
		Net.auto_start = int(hp[2]) if hp.size() > 2 else 2
		if hp.size() > 3:
			Net.time_limit = float(hp[3])
		print("NET host ", Net.host())
		_ensure_showroom()
		_lobby()
	elif args.has("netjoin"):
		var jp: PackedStringArray = str(args.netjoin).split(":")
		_wire_net()
		Net.my_name = "Guest" + str(randi() % 100)
		Net.my_car = jp[1] if jp.size() > 1 else "bulwark"
		print("NET join ", Net.join(jp[0]))
	elif args.has("carviews"):
		_car_views(str(args.carviews))
	elif args.has("menu"):
		_title()
		if str(args.menu) == "select":
			_select("tour")
		elif str(args.menu) == "missions":
			_missions()
		elif str(args.menu) == "settings":
			_settings()
		elif str(args.menu) == "garage":
			_garage()
		elif str(args.menu) == "results":
			_last_setup = ["downtown", "hornet", [], ""]
			_on_match_finished("win", {"kills": 7, "best_streak": 3, "doubles": 2, "dmg": 2400.0, "missiles": 9, "specials": 3, "pickups": 12, "score": 1650, "lives_lost": 0, "time": 200.0, "hp": 0.5})
		elif str(args.menu) == "keys":
			_ensure_showroom()
			_remap()
	else:
		_title()
	if args.has("shot"):
		_auto_shots()
	if args.has("sim"):
		_sim_log()
	if args.has("hittest"):
		get_tree().create_timer(6.0, true, false, true).timeout.connect(func():
			match_node.hit_test(str(args.hittest).split("+") if str(args.hittest) != "true" else ["homing", "fire", "power"]))

## Render the 3D view at the preset's internal resolution (Low 720p, Medium 1080p,
## High 1440p, Ultra 2160p) and scale it to the window: FSR upscaling below the screen's
## own resolution, supersampling above it. The HUD always draws at full sharpness.
func apply_render_scale() -> void:
	var vp := get_viewport()
	var win := get_window()
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	var win_h := float(DisplayServer.window_get_size().y)
	var target: float = float(Game.GFX_TARGET.get(Game.settings.gfx, 1080))
	# phones in a browser: a small screen held close, so 540p looks fine and saves the GPU
	if Game.settings.gfx == "low" and OS.has_feature("web") and TouchControls.wanted():
		target = 540.0
	# Godot allows at most 2x supersampling
	var sc := clampf(target / maxf(win_h, 1.0), 0.25, 2.0)
	if absf(sc - 1.0) < 0.04:
		sc = 1.0
	vp.scaling_3d_scale = sc
	vp.scaling_3d_mode = _upscale_mode(sc < 1.0)
	_dyn_max = sc
	vp.fsr_sharpness = 0.4
	vp.msaa_3d = Viewport.MSAA_DISABLED
	# FXAA and FSR exist only on Forward+; the web build (Compatibility) gets bilinear and no FXAA
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if _forward_plus() else Viewport.SCREEN_SPACE_AA_DISABLED
	if match_node == null and not (OS.has_feature("web") and TouchControls.wanted()):
		# menus: the showroom is a small scene, so draw it at full screen resolution
		# with proper edge smoothing (not on phones in a browser: an iPhone screen is
		# over 2,000 pixels wide, which is far too much for the browser's GPU budget)
		vp.scaling_3d_scale = 1.0
		vp.msaa_3d = Viewport.MSAA_4X if Game.settings.gfx != "low" else Viewport.MSAA_2X
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	if OS.has_environment("MM_NOAA"):
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	if OS.has_environment("MM_SCALE"):
		vp.scaling_3d_scale = float(OS.get_environment("MM_SCALE"))
	print("RENDER preset=", Game.settings.gfx, " win=", DisplayServer.window_get_size(), " scale=%.2f internal=%s dynamic=%s" % [vp.scaling_3d_scale, str(internal_size()), str(Game.settings.dynres)])
	if OS.has_environment("MM_BILIN"):
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR

func _forward_plus() -> bool:
	return RenderingServer.get_current_rendering_method() == "forward_plus"

func _upscale_mode(downscaled: bool) -> Viewport.Scaling3DMode:
	return Viewport.SCALING_3D_MODE_FSR if downscaled and _forward_plus() else Viewport.SCALING_3D_MODE_BILINEAR

## The size the 3D view is actually rendered at right now, in pixels.
func internal_size() -> Vector2i:
	return Vector2i((Vector2(DisplayServer.window_get_size()) * get_viewport().scaling_3d_scale).round())

var _dyn_avg := 10.0
var _dyn_t := 0.0
var _dyn_max := 1.0
var _slow_at_floor := 0.0

## Drop the 3D resolution a little while the frame rate sags (big fights, lots of fire)
## and bring it back once things calm down, so the game holds 60 fps.
func _dynamic_resolution(dt: float) -> void:
	if match_node == null or OS.has_environment("MM_SCALE") or not Game.settings.get("dynres", true):
		return
	var vp := get_viewport()
	var rid := vp.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	# GPU time in ms; frame time alone can't tell headroom apart under vsync
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(rid)
	_dyn_avg = lerpf(_dyn_avg, maxf(gpu, dt * 1000.0 - 2.0 if dt > 0.02 else 0.0), 0.15)
	_dyn_t -= dt
	if _dyn_t > 0.0:
		return
	_dyn_t = 0.25
	var sc := vp.scaling_3d_scale
	# phones in a browser may drop to 360p; everything else never goes below 540p
	var phone := OS.has_feature("web") and TouchControls.wanted()
	var floor_sc := minf(_dyn_max, (360.0 if phone else 540.0) / maxf(float(DisplayServer.window_get_size().y), 1.0))
	if phone and _dyn_avg > 24.0 and sc <= floor_sc + 0.01:
		# still under ~40 fps at the lowest resolution: drop the sun's shadows, once per match
		_slow_at_floor += 0.25
		if _slow_at_floor > 4.0 and match_node.arena.sun.shadow_enabled:
			match_node.arena.sun.shadow_enabled = false
			print("ADAPT phone shadows off")
	else:
		_slow_at_floor = 0.0
	if _dyn_avg > 15.0:
		sc = maxf(floor_sc, sc - 0.06)
	elif _dyn_avg < 12.5:
		sc = minf(_dyn_max, sc + 0.03)
	if not is_equal_approx(sc, vp.scaling_3d_scale):
		vp.scaling_3d_scale = sc
		vp.scaling_3d_mode = _upscale_mode(sc < 0.99)

# ------------------------------------------------------------------ test hooks

func _auto_shots() -> void:
	if args.has("top"):
		await get_tree().create_timer(2.0, true, false, true).timeout
	if args.has("top") and match_node:
		# test hook: orthographic map view of the whole arena
		var tc := Camera3D.new()
		tc.projection = Camera3D.PROJECTION_ORTHOGONAL
		tc.size = match_node.level.S * 2.1
		tc.far = 1200.0
		match_node.add_child(tc)
		tc.global_transform = Transform3D(Basis.from_euler(Vector3(-PI / 2, 0, 0)), Vector3(0, 400, 0))
		if str(args.top) == "iso":
			tc.projection = Camera3D.PROJECTION_PERSPECTIVE
			tc.fov = 50.0
			tc.global_transform = Transform3D.IDENTITY.translated(Vector3(0, 230, 330)).looking_at(Vector3(0, 0, 40))
		tc.current = true
	if args.has("freezetest"):
		# test hook: freeze every car shortly after the fight starts
		get_tree().create_timer(5.5, true, false, true).timeout.connect(func():
			if match_node:
				for c in match_node.cars:
					c.freeze(6.0))
	if args.has("missiletest"):
		# test hook: the player fires one of each missile family in quick succession
		var seq: Array = str(args.missiletest).split("+") if str(args.missiletest) not in ["", "true"] else ["homing", "fire", "power"]
		for k in seq.size():
			get_tree().create_timer(8.0 + k * 0.3, true, false, true).timeout.connect(func():
				if match_node and match_node.player:
					var pl = match_node.player
					var w: String = seq[k]
					pl.weapons[w] = 3
					pl.sel = w
					match_node.use_selected(pl))
	if args.has("incoming"):
		# test hook: an enemy behind the player launches a homing missile at it
		get_tree().create_timer(7.0, true, false, true).timeout.connect(func():
			var m := match_node
			var pl: Car = m.player
			var from := pl.global_position - pl.forward() * 60.0 + Vector3(0, 3, 0)
			var e: Car = m.cars[1]
			var pr := m.launch(e, "homing", from, pl.forward(), pl)
			pr.los = true)
	var spec: PackedStringArray = str(args.shot).split(",")
	var t0 := 0.0
	for s in spec:
		var kv := s.split("@")
		var path := kv[0]
		var t := float(kv[1]) if kv.size() > 1 else 6.0
		await get_tree().create_timer(t - t0, true, false, true).timeout
		t0 = t
		var img := get_viewport().get_texture().get_image()
		img.save_png(path)
		print("SHOT ", path)
	if args.has("stats") and match_node:
		print("STATS cars=", match_node.cars.size(), " alive=", match_node.enemies_left(), " player_hp=", match_node.player.hp, " pos=", match_node.player.global_position, " fps=", Engine.get_frames_per_second())
	Game.quit_clean()

func _sim_log() -> void:
	var t := 0.0
	var end_t := float(args.sim) if str(args.sim) != "true" else 180.0
	while t < end_t:
		var step := 1.0 if args.has("drive") else 5.0
		await get_tree().create_timer(step, true, false, false).timeout
		t += step
		if match_node == null:
			if args.has("nethost") or args.has("netjoin"):
				continue
			print("SIM match over at ", t)
			break
		var m := match_node
		if Net.online:
			print("NET t=%d players=%d hp=%d pos=%s dead=%s scores=%s" % [t, m.cars.size(), int(m.player.hp), str(m.player.global_position.round()), str(m.player.dead), str(Net.ranking())])
			for c in m.cars:
				if c.puppet and not c.dead:
					print("   puppet ", c.net_name, " at ", c.global_position.round(), " hp=", int(c.hp), " dist=", int(c.global_position.distance_to(m.player.global_position)))
		var d := 0.0
		var n := 0
		var spd := 0.0
		for c in m.cars:
			if not c.dead and c != m.player:
				d += c.global_position.distance_to(m.player.global_position)
				n += 1
			if not c.dead:
				spd += c.speed()
		if args.has("air"):
			print("AIR t=%d flights_over_1.2s=%d longest=%.1fs max_up=%.1f" % [t, m.air.flights, m.air.longest, m.air.vy])
		if args.has("drive"):
			print("DRIVE t=%d radius=%.1f kmh=%.0f fwd=%.1f up=%.2f contacts=%d ef=%.0f pos=%s" % [t, m.player.fwd_speed() / maxf(absf(m.player.angular_velocity.y), 0.01), m.player.speed() * 3.6, m.player.fwd_speed(), m.player.global_basis.y.y, m.player.wheel_nodes.filter(func(w): return w.is_in_contact()).size(), m.player.engine_force, m.player.global_position])
		if m.boss and OS.has_environment("MM_DEBUG"):
			print("BOSSDBG ts=", Engine.time_scale, " bpos=", m.boss.global_position.snappedf(0.1), " bup=", snappedf(m.boss.global_basis.y.y, 0.01), " bspd=", snappedf(m.boss.fwd_speed(), 0.1), " thr=", m.boss.inp.throttle, " st=", snappedf(m.boss.inp.steer, 0.1), " ppos=", m.player.global_position.snappedf(0.1), " pai=", m.player.ai.state if m.player.ai else "")
		if args.has("census") and (t == 5.0 or t == 15.0):
			var cnt := {}
			var stack: Array[Node] = [m]
			while stack.size() > 0:
				var nd: Node = stack.pop_back()
				stack.append_array(nd.get_children())
				var k := nd.get_class()
				if args.get("census") == "view":
					if not (nd is GeometryInstance3D) or not (nd as Node3D).is_visible_in_tree():
						continue
					var cam: Camera3D = m.get("cam")
					var dv: Vector3 = (nd as Node3D).global_position - cam.global_position
					if dv.length() > cam.far or dv.normalized().dot(-cam.global_basis.z) < 0.3:
						continue
					var top: Node = nd
					var sub: Node = nd
					while top.get_parent() != m and top.get_parent() != null:
						sub = top
						top = top.get_parent()
					k += "<" + sub.get_class() + ":" + str(sub.name).left(14) + (":scr" if sub.get_script() else "")
					var vr: float = (nd as GeometryInstance3D).visibility_range_end
					if vr > 0.0 and dv.length() > vr:
						continue
					cnt[top.get_class() + ":" + str(top.name).left(10) + ">" + k] = cnt.get(top.get_class() + ":" + str(top.name).left(10) + ">" + k, 0) + 1
					continue
				if nd is MeshInstance3D:
					k += ":" + str(nd.get_parent().name).left(12) + (":sh" if nd.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else "")
				if nd is Light3D:
					k += (":sh" if nd.shadow_enabled else "")
				cnt[k] = cnt.get(k, 0) + 1
			var ks := cnt.keys()
			ks.sort_custom(func(x, y): return cnt[x] > cnt[y])
			for k in ks.slice(0, 25):
				print("CENSUS ", cnt[k], " ", k)
		if args.has("perf"):
			print("PERF worst=%dms slow=%d scale=%.2f internal=%dx%d gpu=%.1f " % [int(_worst_dt * 1000.0), _slow_frames, get_viewport().scaling_3d_scale, internal_size().x, internal_size().y, _dyn_avg], "fps=%d proc=%.1fms phys=%.1fms draws=%d prims=%dk objs=%d nodes=%d bodies=%d" % [Engine.get_frames_per_second(), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000, Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)])
			_worst_dt = 0.0
			_slow_frames = 0
		print("SIM boss=%s " % (str(int(m.boss.hp)) if m.boss else "-"), "t=%d alive=%d player_hp=%d kills=%d avg_dist=%.0f avg_speed_kmh=%.0f state=%s" % [t, m.enemies_left(), m.player.hp, m.player.kills, d / maxf(1, n), spd / maxf(1, m.cars.size()) * 3.6, m.state])
	Game.quit_clean()

func _menu_shots() -> void:
	pass

var _worst_dt := 0.0
var _slow_frames := 0

var _trace_t := 0
var _added := {}

func _note_added(n: Node) -> void:
	if _added.size() < 400 and (n is VisualInstance3D):
		var k := n.get_class() + ":" + str(n.name).left(14)
		_added[k] = int(_added.get(k, 0)) + 1

func _added_desc() -> String:
	var ks := _added.keys()
	ks.sort_custom(func(a, b): return _added[a] > _added[b])
	var out := []
	for k in ks.slice(0, 14):
		out.append("%s x%d" % [k, _added[k]])
	return ", ".join(out)

func _process(_dt: float) -> void:
	if OS.has_feature("web"):
		# browser stalls show up in the console with the frame they happened on
		var now := Time.get_ticks_msec()
		if now - _trace_t > 500:
			print("STALL frame=%d gap=%dms t=%.1fs objs=%d draws=%d new=%s" % [Engine.get_process_frames(), now - _trace_t, now / 1000.0, Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), _added_desc()])
		_added.clear()
		_trace_t = now
	_worst_dt = maxf(_worst_dt, _dt)
	_dynamic_resolution(_dt)
	if _dt > 1.0 / 40.0:
		_slow_frames += 1
	if _dt > 0.06 and OS.has_environment("MM_TRACE"):
		print("HITCH f=", Engine.get_process_frames(), " ms=", int(_dt * 1000.0))
	if args.has("drive") and match_node and match_node.state == "play":
		Input.action_press("accelerate")
		if str(args.drive) == "turn":
			Input.action_press("steer_left")
		if str(args.drive) == "boost":
			Input.action_press("turbo")
		if str(args.drive) == "wiggle":
			# test: a thumb jittering a little left and right while driving straight
			var pl: Car = match_node.player
			var t: float = match_node.state_t
			if t > 4.0 and t < 9.0:
				var sgn := 1.0 if sin(t * 9.0) > 0.0 else -1.0
				Input.action_release("steer_left")
				Input.action_release("steer_right")
				Input.action_press("steer_left" if sgn > 0.0 else "steer_right", 0.12)
				_wig_yaw = maxf(_wig_yaw, absf(pl.angular_velocity.y))
				var hd := atan2(pl.forward().x, pl.forward().z)
				if _wig_h0 > 90.0:
					_wig_h0 = hd
				var rel := angle_difference(_wig_h0, hd)
				_wig_lo = minf(_wig_lo, rel)
				_wig_hi = maxf(_wig_hi, rel)
			elif t >= 9.0 and _wig_yaw >= 0.0:
				print("WIGGLE kmh=%.0f max_yaw=%.2f heading_swing=%.1fdeg" % [pl.speed() * 3.6, _wig_yaw, rad_to_deg(_wig_hi - _wig_lo)])
				_wig_yaw = -1.0
	if args.has("autoplay") and match_node and match_node.player and match_node.player.ai == null:
		var a := AIDriver.new(match_node.player)
		match_node.player.ai = a
		match_node.ais.append(a)

# ------------------------------------------------------------------ screens

var _wig_yaw := 0.0
var _wig_h0 := 99.0
var _wig_lo := 99.0
var _wig_hi := -99.0

func _clear() -> void:
	if screen:
		screen.queue_free()
	screen = UI.full(Control.new())
	ui.add_child(screen)

func _late_showroom() -> void:
	for k in 3:
		await get_tree().process_frame
	if showroom == null:
		_ensure_showroom()
		showroom.show_car(Data.DRIVER_KEYS[sel_idx])
	for k in 3:
		await get_tree().process_frame
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.mmReady&&mmReady()")

func _ensure_showroom() -> void:
	if showroom == null:
		showroom = Showroom.new()
		add_child(showroom)
		apply_render_scale()
	showroom.cam.current = true
	Sfx.play_music("music_menu")

func _title() -> void:
	# web: the menu appears first and the 3D garage behind it a moment later, so the
	# screen isn't black while the browser prepares the garage's graphics
	var late := OS.has_feature("web") and showroom == null
	if not late:
		_ensure_showroom()
		showroom.show_car(Data.DRIVER_KEYS[sel_idx])
	else:
		_late_showroom.call_deferred()
	_clear()
	var shade := ColorRect.new()
	UI.full(shade)
	shade.color = Color(0, 0, 0, 0.0)
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0, 0, 0, 0.85), Color(0, 0, 0, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0.75, 0)
	var tr := TextureRect.new()
	tr.texture = gt
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	UI.full(tr)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(tr)
	var v := VBoxContainer.new()
	v.position = Vector2(90, 24)
	v.add_theme_constant_override("separation", 6)
	screen.add_child(v)
	var t := UI.label("METAL", 92, Color(1, 0.5, 0.1), true, 16)
	v.add_child(t)
	var t2 := UI.label("MAYHEM", 92, Color(0.95, 0.92, 0.88), true, 16)
	t2.position.y -= 40
	v.add_child(t2)
	v.add_child(UI.label("THE SCRAP CROWN TOURNAMENT", 30, Color(1, 0.75, 0.4), true, 6))
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 6)
	v.add_child(sp)
	var b1 := UI.button("TOURNAMENT", 28)
	b1.pressed.connect(func(): Sfx.play("select"); _select("tour"))
	v.add_child(b1)
	var bm := UI.button("MISSIONS", 28)
	bm.pressed.connect(func(): Sfx.play("select"); _missions())
	v.add_child(bm)
	var b2 := UI.button("BATTLE", 28)
	b2.pressed.connect(func(): Sfx.play("select"); _select("battle"))
	v.add_child(b2)
	var be := UI.button("ENDLESS MAYHEM", 28)
	be.pressed.connect(func(): Sfx.play("select"); _select("endless"))
	v.add_child(be)
	var bo := UI.button("ONLINE", 28)
	bo.pressed.connect(func(): Sfx.play("select"); _online())
	v.add_child(bo)
	var bg := UI.button("GARAGE", 28)
	bg.pressed.connect(func(): Sfx.play("select"); _garage())
	v.add_child(bg)
	var b3 := UI.button("SETTINGS", 28)
	b3.pressed.connect(func(): Sfx.play("select"); _settings())
	v.add_child(b3)
	var b4 := UI.button("CONTROLS", 28)
	b4.pressed.connect(func(): Sfx.play("select"); _controls())
	v.add_child(b4)
	var bf := UI.button("SEND FEEDBACK", 22)
	bf.pressed.connect(func():
		Sfx.play("select")
		Game.open_feedback("main menu")
		_popup("THANKS!", "Feedback opens on GitHub in a new tab.\nIf nothing opened, go to\n" + Game.FEEDBACK_HOME))
	v.add_child(bf)
	var b5 := UI.button("QUIT", 28)
	b5.pressed.connect(func(): Game.quit_clean())
	# a browser tab can't be quit from inside the game
	if not OS.has_feature("web"):
		v.add_child(b5)
	b1.grab_focus()
	var bonus := Game.claim_daily_bonus()
	_profile_strip()
	_daily_panel()
	if bonus > 0:
		_popup("DAILY BONUS", "Day %d in a row: +%d coins\nCome back tomorrow for more." % [Game.profile.bonus_streak, bonus])
	var foot := UI.label(("Endings unlocked: %d / 8      Stars: %d / %d" % [Game.unlocked_endings.size(), Game.total_stars(), Data.ARENA_ORDER.size() * 3]) + ("" if TouchControls.wanted() else "      M: mute"), 18, Color(0.7, 0.65, 0.6))
	foot.anchor_top = 1.0
	foot.anchor_bottom = 1.0
	foot.offset_top = -40
	foot.offset_left = 520
	screen.add_child(foot)

# ---------------------------------------------------------------- progression screens
## Level, XP bar and coins, top right of menu screens.
func _profile_strip() -> void:
	var p := UI.panel(Color(0.04, 0.03, 0.03, 0.85))
	p.anchor_left = 1.0
	p.anchor_right = 1.0
	p.offset_left = -470
	p.offset_right = -30
	p.offset_top = 30
	screen.add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 24)
	v.add_child(h)
	h.add_child(UI.label("LEVEL %d" % Game.profile.level, 30, Color(1, 0.6, 0.15), true, 4))
	h.add_child(UI.label("● %d COINS" % Game.profile.coins, 30, Color(1, 0.85, 0.2), true, 4))
	var bar := UI.bar(Color(0.3, 0.7, 1.0), 400, 14)
	bar.value = float(Game.profile.xp) / Game.xp_for(Game.profile.level) * 100.0
	v.add_child(bar)
	v.add_child(UI.label("XP %d / %d" % [Game.profile.xp, Game.xp_for(Game.profile.level)], 16, Color(0.75, 0.75, 0.75)))

func _daily_panel() -> void:
	var p := UI.panel(Color(0.04, 0.03, 0.03, 0.85))
	p.anchor_left = 1.0
	p.anchor_right = 1.0
	p.offset_left = -470
	p.offset_right = -30
	p.offset_top = 175
	screen.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	v.add_child(UI.label("TODAY'S CHALLENGES", 26, Color(1, 0.55, 0.12), true, 4))
	for c in Game.daily():
		var h := HBoxContainer.new()
		var t := UI.label(("✔ " if c.done else "") + c.text, 19, Color(0.5, 1, 0.55) if c.done else Color(0.92, 0.9, 0.88), true)
		t.custom_minimum_size = Vector2(270, 0)
		h.add_child(t)
		h.add_child(UI.label("%d/%d" % [c.n, c.goal], 18, Color(0.8, 0.8, 0.8), true))
		h.add_child(UI.label("   +%d ●" % c.reward, 18, Color(1, 0.85, 0.2), true))
		v.add_child(h)
	v.add_child(UI.label("New challenges every day.", 15, Color(0.6, 0.6, 0.6)))

## A small centred message box over the current screen.
func _popup(title: String, body: String) -> void:
	var dim := ColorRect.new()
	UI.full(dim)
	dim.color = Color(0, 0, 0, 0.55)
	screen.add_child(dim)
	var c := CenterContainer.new()
	UI.full(c)
	dim.add_child(c)
	var p := UI.panel(Color(0.06, 0.04, 0.03, 0.96))
	c.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	var t := UI.label(title, 48, Color(1, 0.75, 0.2), true, 8)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var b := UI.label(body, 24, Color(0.95, 0.92, 0.88), true)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(b)
	var ok := UI.button("NICE!", 28)
	ok.pressed.connect(func(): Sfx.play("click"); dim.queue_free())
	v.add_child(ok)
	ok.grab_focus.call_deferred()
	Sfx.play("pickup")

var garage_tab := "upgrades"

func _garage() -> void:
	_ensure_showroom()
	showroom.show_car(Data.DRIVER_KEYS[sel_idx])
	_clear()
	_profile_strip()
	# panel on the left so the painted car on the turntable stays in view
	var c := MarginContainer.new()
	UI.full(c)
	c.add_theme_constant_override("margin_left", 40)
	screen.add_child(c)
	var p := UI.panel(Color(0.04, 0.03, 0.03, 0.92))
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	v.add_child(UI.label("GARAGE", 56, Color(1, 0.55, 0.12), true, 8))
	var first: Button = null
	var tr := HBoxContainer.new()
	tr.add_theme_constant_override("separation", 8)
	v.add_child(tr)
	for t in [["upgrades", "UPGRADES"], ["paint", "PAINT"], ["perks", "PERKS"]]:
		var tb := UI.button(t[1], 22)
		tb.custom_minimum_size = Vector2(200, 46)
		tb.disabled = garage_tab == t[0]
		tb.pressed.connect(func(): garage_tab = t[0]; Sfx.play("click"); _garage())
		tr.add_child(tb)
		if first == null and not tb.disabled:
			first = tb
	first = null
	if garage_tab == "upgrades":
		var intro := UI.label("Upgrades work on every car. Earn coins by winning, wrecking cars, chaining kills, earning stars and finishing challenges.", 18, Color(0.75, 0.75, 0.75))
		intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		intro.custom_minimum_size = Vector2(760, 0)
		v.add_child(intro)
		for u in Game.UPGRADES:
			var k: String = u[0]
			var l := Game.upg(k)
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 16)
			var vv := VBoxContainer.new()
			vv.custom_minimum_size = Vector2(300, 0)
			vv.add_child(UI.label(u[1], 26, Color(0.95, 0.92, 0.88), true, 3))
			vv.add_child(UI.label(u[2], 16, Color(0.7, 0.7, 0.7)))
			h.add_child(vv)
			var pips := UI.label("■".repeat(l) + "□".repeat(Game.UPG_MAX - l), 30, Color(1, 0.6, 0.15), true)
			pips.custom_minimum_size = Vector2(190, 0)
			h.add_child(pips)
			var b: Button
			if l >= Game.UPG_MAX:
				b = UI.button("MAXED", 24)
				b.disabled = true
			else:
				var cost: int = Game.UPG_COST[l]
				b = UI.button("UPGRADE  %d ●" % cost, 24)
				b.disabled = Game.profile.coins < cost
				b.pressed.connect(func():
					if Game.buy_upgrade(k):
						Sfx.play("pickup")
						_garage())
			b.custom_minimum_size = Vector2(250, 0)
			h.add_child(b)
			v.add_child(h)
			if first == null and not b.disabled:
				first = b
		v.add_child(UI.label("DRIVERS", 26, Color(1, 0.55, 0.12), true, 4))
		var dr := HBoxContainer.new()
		dr.add_theme_constant_override("separation", 10)
		v.add_child(dr)
		for k in Game.DRIVER_PRICE:
			var owned := Game.owns(k)
			var price: int = Game.DRIVER_PRICE[k]
			var b := UI.button(Data.DRIVERS[k].car + ("\nOWNED" if owned else "\n%d ●" % price), 20)
			b.custom_minimum_size = Vector2(184, 64)
			b.disabled = owned or Game.profile.coins < price
			b.pressed.connect(func():
				if Game.buy_driver(k):
					Sfx.play("select")
					_garage())
			dr.add_child(b)
	elif garage_tab == "paint":
		# paint for the car on the turntable
		var pk: String = Data.DRIVER_KEYS[sel_idx]
		var ph := HBoxContainer.new()
		ph.add_theme_constant_override("separation", 10)
		ph.add_child(UI.label("PAINT: " + Data.DRIVERS[pk].car, 26, Color(1, 0.55, 0.12), true, 4))
		var prev := UI.button("◀", 22)
		prev.pressed.connect(func(): sel_idx = (sel_idx - 1 + Data.DRIVER_KEYS.size()) % Data.DRIVER_KEYS.size(); Sfx.play("click"); _garage())
		prev.custom_minimum_size = Vector2(70, 0)
		prev.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		ph.add_child(prev)
		var nxt := UI.button("▶", 22)
		nxt.pressed.connect(func(): sel_idx = (sel_idx + 1) % Data.DRIVER_KEYS.size(); Sfx.play("click"); _garage())
		nxt.custom_minimum_size = Vector2(70, 0)
		nxt.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		ph.add_child(nxt)
		v.add_child(ph)
		var pr := GridContainer.new()
		pr.columns = 4
		pr.add_theme_constant_override("h_separation", 8)
		pr.add_theme_constant_override("v_separation", 8)
		v.add_child(pr)
		var cur := Game.paint_of(pk)
		for pn in Game.PAINTS:
			var ok := Game.paint_unlocked(pk, pn)
			var pb := UI.button(pn if ok else pn + "\nLOCKED", 17)
			pb.custom_minimum_size = Vector2(184, 46)
			var pc = Game.PAINTS[pn].color
			var sw: Color = pc if pc != null else Data.DRIVERS[pk].color
			pb.add_theme_stylebox_override("normal", UI.panel_style(Color(sw.r, sw.g, sw.b, 0.85), Color(1, 0.85, 0.3) if pn == cur else Color(0.3, 0.3, 0.3), 4 if pn == cur else 1))
			pb.add_theme_color_override("font_color", Color.BLACK if sw.get_luminance() > 0.5 else Color.WHITE)
			pb.disabled = not ok
			pb.pressed.connect(func():
				Game.set_paint(pk, pn)
				Sfx.play("select")
				showroom.refresh()
				_garage())
			pr.add_child(pb)
		var locked: Array = Game.PAINTS.keys().filter(func(q): return not Game.paint_unlocked(pk, q))
		if not locked.is_empty():
			var notes := []
			for q in locked:
				notes.append("%s: %s" % [q, Game.PAINTS[q].how])
			var ln := UI.label("Locked  ·  " + "   ·   ".join(notes), 15, Color(0.7, 0.7, 0.7))
			ln.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			ln.custom_minimum_size = Vector2(760, 0)
			v.add_child(ln)
	else:
		var eq := Game.equipped_perk()
		var pi := UI.label("One perk rides with you in Tournament, Missions and Battle. Each costs %d ● once; Endless Mayhem drafts its own." % Game.PERK_PRICE, 18, Color(0.75, 0.75, 0.75))
		pi.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pi.custom_minimum_size = Vector2(760, 0)
		v.add_child(pi)
		var pg := GridContainer.new()
		pg.columns = 2
		pg.add_theme_constant_override("h_separation", 10)
		pg.add_theme_constant_override("v_separation", 8)
		v.add_child(pg)
		for pk in Data.PERKS:
			var owned: bool = Game.owns_perk(pk)
			var on: bool = pk == eq
			var pb := UI.button(Data.PERKS[pk].name + ("  ✔ EQUIPPED" if on else ("   EQUIP" if owned else "   %d ●" % Game.PERK_PRICE)), 18)
			pb.custom_minimum_size = Vector2(375, 44)
			pb.tooltip_text = Data.PERKS[pk].desc
			pb.disabled = not owned and Game.profile.coins < Game.PERK_PRICE
			pb.pressed.connect(func():
				if owned:
					Game.equip_perk("" if on else pk)
					Sfx.play("select")
				elif Game.buy_perk(pk):
					Sfx.play("pickup")
				_garage())
			pg.add_child(pb)
			if first == null and not pb.disabled:
				first = pb
		var desc := UI.label((Data.PERKS[eq].name + ": " + Data.PERKS[eq].desc) if eq != "" else "No perk equipped. Tap an owned perk to equip it, tap it again to take it off.", 17, Color(1.0, 0.75, 0.35))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size = Vector2(760, 0)
		v.add_child(desc)
	var back := _back_button(_title)
	v.add_child(back)
	(first if first else back).grab_focus()

# ---------------------------------------------------------------- missions
var m_sel := 0          # index into the campaign list, or 100+ for the weekly missions

func _mission_at(i: int) -> Dictionary:
	return Missions.weekly()[i - 100] if i >= 100 else Missions.LIST[i]

func _missions() -> void:
	_ensure_showroom()
	_clear()
	_profile_strip()
	var head := UI.label("MISSIONS", 56, Color(1, 0.55, 0.12), true, 8)
	head.position = Vector2(60, 30)
	screen.add_child(head)
	# campaign list
	var p := UI.panel(Color(0.04, 0.03, 0.03, 0.88))
	p.position = Vector2(60, 110)
	screen.add_child(p)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	p.add_child(grid)
	var focus: Button = null
	for i in Missions.LIST.size():
		var m: Dictionary = Missions.LIST[i]
		var open := Missions.unlocked(i)
		var ns := Missions.stars(m.id)
		var b := UI.button(("%d. %s\n%s  ·  %s" % [i + 1, m.name, Missions.TYPE_NAME[m.type], "★".repeat(ns) + "☆".repeat(3 - ns)]) if open else ("%d. LOCKED\nclear mission %d first" % [i + 1, i]), 18)
		b.custom_minimum_size = Vector2(330, 62)
		b.disabled = not open
		if i == m_sel:
			b.add_theme_stylebox_override("normal", UI.panel_style(Color(0.5, 0.15, 0.03, 0.95), Color(1, 0.7, 0.2), 3))
			focus = b
		b.pressed.connect(func(): m_sel = i; Sfx.play("click"); _missions())
		grid.add_child(b)
	# weekly
	var wp := UI.panel(Color(0.08, 0.03, 0.1, 0.9), Color(0.9, 0.5, 1.0))
	wp.anchor_left = 1.0
	wp.anchor_right = 1.0
	wp.offset_left = -470
	wp.offset_right = -30
	wp.offset_top = 150
	screen.add_child(wp)
	var wv := VBoxContainer.new()
	wv.add_theme_constant_override("separation", 6)
	wp.add_child(wv)
	wv.add_child(UI.label("THIS WEEK'S SPECIALS", 26, Color(0.9, 0.6, 1.0), true, 4))
	var wk := Missions.weekly()
	for i in wk.size():
		var m: Dictionary = wk[i]
		var ns := Missions.stars(m.id)
		var b := UI.button("%s\n%s  ·  %s  ·  +%d ●" % [m.name, Data.LEVELS[m.level].name, "★".repeat(ns) + "☆".repeat(3 - ns), m.reward], 17)
		b.custom_minimum_size = Vector2(420, 60)
		if m_sel == 100 + i:
			b.add_theme_stylebox_override("normal", UI.panel_style(Color(0.35, 0.1, 0.45, 0.95), Color(0.9, 0.5, 1.0), 3))
			focus = b
		b.pressed.connect(func(): m_sel = 100 + i; Sfx.play("click"); _missions())
		wv.add_child(b)
	wv.add_child(UI.label("New specials every Monday.", 15, Color(0.65, 0.6, 0.7)))
	# details of the selected mission
	var m: Dictionary = _mission_at(m_sel)
	var dp := UI.panel(Color(0.04, 0.03, 0.03, 0.92))
	dp.anchor_left = 1.0
	dp.anchor_right = 1.0
	dp.offset_left = -700
	dp.offset_right = -30
	dp.offset_top = 380
	screen.add_child(dp)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 6)
	dp.add_child(dv)
	dv.add_child(UI.label(m.name, 34, Color(1, 0.75, 0.3), true, 5))
	dv.add_child(UI.label(Data.LEVELS[m.level].name + "   ·   " + Missions.TYPE_NAME[m.type], 20, Color(0.85, 0.8, 0.75), true))
	var br := UI.label(m.brief, 19, Color(0.92, 0.9, 0.88))
	br.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	br.custom_minimum_size = Vector2(640, 0)
	dv.add_child(br)
	dv.add_child(UI.label("OBJECTIVE: " + Missions.objective(m), 21, Color(0.6, 1, 0.65), true))
	dv.add_child(UI.label(Missions.star_text(m), 17, Color(1, 0.85, 0.4), true))
	dv.add_child(UI.label("First clear: +%d coins" % m.reward + ("   (cleared)" if Missions.stars(m.id) > 0 else ""), 19, Color(1, 0.85, 0.2), true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	dv.add_child(row)
	row.add_child(_back_button(_title))
	var go := UI.button("START  ▶", 30)
	go.custom_minimum_size = Vector2(260, 0)
	go.pressed.connect(func():
		Sfx.play("select")
		Game.mission = m
		_select("mission"))
	row.add_child(go)
	go.grab_focus()

func _start_mission() -> void:
	var m: Dictionary = Game.mission
	Game.mode = "mission"
	var foes: Array = [] if m.type == "boss" else _pick_foes(int(m.foes), Game.driver)
	if m.type == "hunt":
		foes.erase(m.target)
	_start_match(m.level, Game.driver, foes, m.get("boss", ""))

func _back_button(cb: Callable) -> Button:
	var b := UI.button("BACK", 26)
	b.custom_minimum_size = Vector2(200, 0)
	b.pressed.connect(func(): Sfx.play("click"); cb.call())
	return b

func _select(mode: String) -> void:
	Game.mode = mode
	_ensure_showroom()
	_clear()
	var key: String = Data.DRIVER_KEYS[sel_idx]
	var d: Dictionary = Data.DRIVERS[key]
	showroom.show_car(key)
	var head := UI.label({"tour": "CHOOSE YOUR DRIVER", "mission": "MISSION: CHOOSE YOUR CAR", "endless": "ENDLESS MAYHEM: CHOOSE YOUR CAR"}.get(mode, "BATTLE: CHOOSE YOUR CAR"), 44, Color(1, 0.55, 0.12), true, 8)
	head.position = Vector2(60, 40)
	screen.add_child(head)
	# info panel
	var p := UI.panel(Color(0.04, 0.03, 0.03, 0.85))
	p.position = Vector2(60, 120)
	p.custom_minimum_size = Vector2(560, 0)
	screen.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	v.add_child(UI.label(d.car, 72, d.glow.lightened(0.15), true, 8))
	v.add_child(UI.label(d.driver + "   ·   " + d.cls, 24, Color(0.9, 0.85, 0.8), false))
	var names := ["SPEED", "ARMOR", "HANDLING", "SPECIAL"]
	var cols := [Color(1, 0.6, 0.1), Color(0.3, 0.9, 0.4), Color(0.3, 0.7, 1.0), Color(0.9, 0.3, 1.0)]
	for i in 4:
		var h := HBoxContainer.new()
		var lb := UI.label(names[i], 20, Color(0.8, 0.8, 0.8), true)
		lb.custom_minimum_size = Vector2(130, 0)
		h.add_child(lb)
		var bar := UI.bar(cols[i], 340, 16)
		bar.value = d.stats[i] * 100.0
		h.add_child(bar)
		v.add_child(h)
	v.add_child(UI.label("SPECIAL: " + d.sp, 28, Color(1, 0.8, 0.3), true, 4))
	var how := "Tap the bolt button" if TouchControls.wanted() else "Press %s" % Game.bind_name(Game.binds_of("use_special")[0])
	v.add_child(UI.label(how + " in a match to use it. Holds 2 charges, recharges over time and on every kill.", 17, Color(0.6, 1, 0.65), true))
	var spd := UI.label(d.spd, 19, Color(0.9, 0.9, 0.9))
	spd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	spd.custom_minimum_size = Vector2(520, 0)
	v.add_child(spd)
	var bio := UI.label(d.bio, 18, Color(0.75, 0.72, 0.68))
	bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bio.custom_minimum_size = Vector2(520, 0)
	v.add_child(bio)
	if d.car in Game.unlocked_endings:
		v.add_child(UI.label("ENDING UNLOCKED", 18, Color(0.4, 1, 0.5), true))
	var ms := Game.mastery(key)
	var nd: int = ms.done.size()
	var nxt := "ALL FEATS DONE"
	for f in Game.FEATS:
		if not (f.id in ms.done):
			nxt = "NEXT: %s (%d/%d)" % [f.text, int(ms.n.get(f.id, 0)), int(f.goal)]
			break
	v.add_child(UI.label("MASTERY " + "★".repeat(nd) + "☆".repeat(Game.FEATS.size() - nd) + "   " + nxt, 19, Color(0.85, 0.5, 1.0), true, 4))
	if not Game.owns(key):
		v.add_child(UI.label("LOCKED: unlock for %d coins (you have %d). Earn coins by playing." % [Game.DRIVER_PRICE[key], Game.profile.coins], 20, Color(1, 0.75, 0.3), true))
	# roster strip
	var strip := HBoxContainer.new()
	strip.anchor_top = 1.0
	strip.anchor_bottom = 1.0
	strip.anchor_left = 0.5
	strip.anchor_right = 0.5
	strip.offset_top = -120
	strip.offset_left = -820
	strip.offset_right = 820
	strip.alignment = BoxContainer.ALIGNMENT_CENTER
	strip.add_theme_constant_override("separation", 8)
	screen.add_child(strip)
	var confirm: Button
	for i in Data.DRIVER_KEYS.size():
		var k: String = Data.DRIVER_KEYS[i]
		var b := UI.button(Data.DRIVERS[k].car + ("" if Game.owns(k) else "  ■"), 22)
		b.custom_minimum_size = Vector2(185, 56)
		if not Game.owns(k):
			b.modulate = Color(0.7, 0.7, 0.7)
		if i == sel_idx:
			b.add_theme_stylebox_override("normal", UI.panel_style(Color(0.5, 0.15, 0.03, 0.95), Data.DRIVERS[k].glow, 3))
		b.pressed.connect(func():
			if sel_idx == i and Game.owns(k):
				_confirm_driver()
			else:
				sel_idx = i
				Sfx.play("click")
				_select(mode))
		strip.add_child(b)
	var bar2 := HBoxContainer.new()
	bar2.anchor_left = 1.0
	bar2.anchor_right = 1.0
	bar2.anchor_top = 1.0
	bar2.anchor_bottom = 1.0
	bar2.offset_left = -560
	bar2.offset_top = -215
	bar2.offset_bottom = -145
	bar2.offset_right = -60
	bar2.add_theme_constant_override("separation", 12)
	screen.add_child(bar2)
	bar2.add_child(_back_button(_missions if mode == "mission" else _title))
	if Game.owns(key):
		confirm = UI.button("SELECT  ▶", 30)
		confirm.pressed.connect(_confirm_driver)
	else:
		var price: int = Game.DRIVER_PRICE[key]
		confirm = UI.button("UNLOCK  %d COINS" % price, 26)
		confirm.disabled = Game.profile.coins < price
		confirm.pressed.connect(func():
			if Game.buy_driver(key):
				Sfx.play("select")
				_select(mode))
	confirm.custom_minimum_size = Vector2(300, 0)
	bar2.add_child(confirm)
	confirm.grab_focus()
	var hint := UI.label("Tap a car to look at it" if TouchControls.wanted() else "◀ ▶  or  A / D  to browse", 18, Color(0.7, 0.7, 0.7))
	hint.anchor_top = 1.0
	hint.offset_top = -40
	hint.anchor_left = 0.5
	hint.offset_left = -120
	screen.add_child(hint)
	screen.set_meta("browse", true)

# ---------------------------------------------------------------- controls screen
var _cap_action := ""
var _cap_slot := 0

func _remap() -> void:
	_clear()
	var c := CenterContainer.new()
	UI.full(c)
	screen.add_child(c)
	var p := UI.panel(Color(0.04, 0.03, 0.03, 0.92))
	c.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	v.add_child(UI.label("CONTROLS", 52, Color(1, 0.55, 0.12), true, 8))
	v.add_child(UI.label("Click a box, then press the key or mouse button you want. Esc cancels.", 18, Color(0.75, 0.75, 0.75)))
	var first: Button = null
	for r in Game.REMAP:
		var a: String = r[0]
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		var lb := UI.label(r[1], 22, Color(0.9, 0.9, 0.9), true)
		lb.custom_minimum_size = Vector2(250, 0)
		h.add_child(lb)
		var cur := Game.binds_of(a)
		for i in 2:
			var waiting := _cap_action == a and _cap_slot == i
			var b := UI.button("PRESS A KEY..." if waiting else Game.bind_name(cur[i]), 22)
			b.custom_minimum_size = Vector2(230, 0)
			var slot := i
			b.pressed.connect(func():
				Sfx.play("click")
				_cap_action = a
				_cap_slot = slot
				_remap())
			h.add_child(b)
			if first == null:
				first = b
		v.add_child(h)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var rs := UI.button("RESET TO DEFAULTS", 24)
	rs.pressed.connect(func(): Sfx.play("click"); Game.reset_binds(); _cap_action = ""; _remap())
	row.add_child(rs)
	row.add_child(_back_button(func(): _cap_action = ""; _settings()))
	v.add_child(row)
	if first and _cap_action == "":
		first.grab_focus()

func _input(e: InputEvent) -> void:
	if _cap_action == "" or match_node != null:
		return
	var code := ""
	if e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode == KEY_ESCAPE:
			_cap_action = ""
			get_viewport().set_input_as_handled()
			_remap.call_deferred()
			return
		code = "k:" + str(e.physical_keycode)
	elif e is InputEventMouseButton and e.pressed:
		code = "m:" + str(e.button_index)
	if code == "":
		return
	get_viewport().set_input_as_handled()
	Game.set_bind(_cap_action, _cap_slot, code)
	_cap_action = ""
	Sfx.play("select")
	_remap.call_deferred()

func _unhandled_input(e: InputEvent) -> void:
	if screen and screen.has_meta("browse") and match_node == null:
		if e.is_action_pressed("steer_left"):
			sel_idx = (sel_idx + Data.DRIVER_KEYS.size() - 1) % Data.DRIVER_KEYS.size()
			Sfx.play("click")
			_select(Game.mode)
		elif e.is_action_pressed("steer_right"):
			sel_idx = (sel_idx + 1) % Data.DRIVER_KEYS.size()
			Sfx.play("click")
			_select(Game.mode)
	if e.is_action_pressed("mute") and match_node == null:
		Sfx.toggle_mute()

func _confirm_driver() -> void:
	Sfx.play("select")
	var key: String = Data.DRIVER_KEYS[sel_idx]
	if Game.mode == "tour":
		Game.start_tournament(key)
		_stage_intro()
	elif Game.mode == "mission":
		Game.driver = key
		_start_mission()
	elif Game.mode == "endless":
		Game.driver = key
		_endless_setup()
	else:
		Game.driver = key
		_battle_setup()

var e_level := 0

## Endless Mayhem: pick an arena; waves never stop until you are wrecked.
func _endless_setup() -> void:
	_ensure_showroom()
	_clear()
	var c := CenterContainer.new()
	UI.full(c)
	screen.add_child(c)
	var p := UI.panel(Color(0.04, 0.03, 0.03, 0.9))
	c.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	v.add_child(UI.label("ENDLESS MAYHEM", 56, Color(1, 0.55, 0.12), true, 8))
	var bw: Dictionary = Game.profile.get("best_wave", {})
	v.add_child(UI.label("Survive wave after wave. Pick a perk between waves. A boss every 4th wave.", 20, Color(0.85, 0.85, 0.85)))
	v.add_child(UI.label("BEST WAVE WITH %s: %d        Paint unlocks at waves 5 and 10" % [Data.DRIVERS[Game.driver].car.to_upper(), int(bw.get(Game.driver, 0))], 20, Color(1, 0.85, 0.4), true))
	v.add_child(UI.label("ARENA", 22, Color(0.8, 0.8, 0.8), true))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	var arenas: Array = Data.ARENA_ORDER.filter(func(k): return k != "furnace" and k != "throne")
	e_level = clampi(e_level, 0, arenas.size() - 1)
	for i in arenas.size():
		var b := UI.button(Data.LEVELS[arenas[i]].name, 20)
		b.custom_minimum_size = Vector2(300, 60)
		if i == e_level:
			b.add_theme_stylebox_override("normal", UI.panel_style(Color(0.5, 0.15, 0.03, 0.95), Color(1, 0.7, 0.2), 3))
		b.pressed.connect(func(): e_level = i; Sfx.play("click"); _endless_setup())
		grid.add_child(b)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	row.add_child(_back_button(func(): _select("endless")))
	var go := UI.button("FIGHT  ▶", 32)
	go.pressed.connect(func():
		Sfx.play("select")
		Game.mode = "endless"
		_start_match(arenas[e_level], Game.driver, _pick_foes(3, Game.driver), ""))
	row.add_child(go)
	go.grab_focus()

func _battle_setup() -> void:
	_ensure_showroom()
	_clear()
	var c := CenterContainer.new()
	UI.full(c)
	screen.add_child(c)
	var p := UI.panel(Color(0.04, 0.03, 0.03, 0.9))
	c.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	v.add_child(UI.label("BATTLE SETUP", 56, Color(1, 0.55, 0.12), true, 8))
	v.add_child(UI.label("ARENA", 22, Color(0.8, 0.8, 0.8), true))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	var first: Button
	for i in Data.ARENA_ORDER.size():
		var k: String = Data.ARENA_ORDER[i]
		var ns := int(Game.profile.stars.get(k, 0))
		var b := UI.button(Data.LEVELS[k].name + "\n" + "★".repeat(ns) + "☆".repeat(3 - ns), 20)
		b.custom_minimum_size = Vector2(300, 70)
		if i == b_level:
			b.add_theme_stylebox_override("normal", UI.panel_style(Color(0.5, 0.15, 0.03, 0.95), Color(1, 0.7, 0.2), 3))
			first = b
		b.pressed.connect(func(): b_level = i; Sfx.play("click"); _battle_setup())
		grid.add_child(b)
	var bk: String = Data.ARENA_ORDER[b_level]
	v.add_child(UI.label("★ Win    ★ Don't lose a life    ★ Get a triple kill or wreck 6 cars        BEST SCORE: %d" % int(Game.profile.best.get(bk, 0)), 19, Color(1, 0.85, 0.4), true))
	var fl := UI.label(Data.LEVELS[Data.ARENA_ORDER[b_level]].flavor, 18, Color(0.8, 0.75, 0.7))
	fl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fl.custom_minimum_size = Vector2(900, 0)
	v.add_child(fl)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	h.add_child(UI.label("OPPONENTS", 22, Color(0.8, 0.8, 0.8), true))
	var minus := UI.button("–", 26)
	minus.custom_minimum_size = Vector2(60, 0)
	minus.pressed.connect(func(): b_foes = maxi(1, b_foes - 1); _battle_setup())
	h.add_child(minus)
	h.add_child(UI.label(str(b_foes), 34, Color.WHITE, true))
	var plus := UI.button("+", 26)
	plus.custom_minimum_size = Vector2(60, 0)
	plus.pressed.connect(func(): b_foes = mini(7, b_foes + 1); _battle_setup())
	h.add_child(plus)
	h.add_child(UI.label("   DIFFICULTY: " + Game.settings.diff.to_upper(), 22, Color(0.8, 0.8, 0.8), true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	row.add_child(_back_button(func(): _select("battle")))
	var go := UI.button("FIGHT  ▶", 32)
	go.pressed.connect(func():
		Sfx.play("select")
		var lvl: String = Data.ARENA_ORDER[b_level]
		var boss := ""
		if lvl == "furnace":
			boss = "dreadnought"
		elif lvl == "throne":
			boss = "warden"
		Game.start_battle(Game.driver, lvl, b_foes)
		_start_match(lvl, Game.driver, _pick_foes(b_foes if boss == "" else 0, Game.driver), boss))
	row.add_child(go)
	go.grab_focus()

func _settings() -> void:
	_ensure_showroom()
	_clear()
	var c := CenterContainer.new()
	UI.full(c)
	screen.add_child(c)
	var p := UI.panel(Color(0.04, 0.03, 0.03, 0.9))
	c.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	v.add_child(UI.label("SETTINGS", 56, Color(1, 0.55, 0.12), true, 8))
	var s: Dictionary = Game.settings
	var bd := UI.button("DIFFICULTY: " + s.diff.to_upper(), 26)
	bd.pressed.connect(func():
		var o := ["easy", "normal", "hard"]
		s.diff = o[(o.find(s.diff) + 1) % 3]
		Game.save()
		_settings())
	v.add_child(bd)
	var bg := UI.button("GRAPHICS: %s (%dp)" % [s.gfx.to_upper(), Game.GFX_TARGET.get(s.gfx, 1080)], 26)
	bg.pressed.connect(func():
		var o: Array = Game.GFX_ORDER
		s.gfx = o[(o.find(s.gfx) + 1) % o.size()]
		Game.save()
		_settings())
	v.add_child(bg)
	var dr := UI.button("RESOLUTION: " + ("AUTO (drops in big fights to hold 60 fps)" if s.get("dynres", true) else "FIXED"), 22)
	dr.pressed.connect(func():
		s.dynres = not s.get("dynres", true)
		Game.save()
		_settings())
	v.add_child(dr)
	var fs := UI.button("FULLSCREEN: " + ("ON" if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN else "OFF"), 26)
	fs.pressed.connect(func():
		if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_settings())
	v.add_child(fs)
	var hp: Dictionary = Game.HANDLING[s.get("handling", "arcade")]
	var bh := UI.button("HANDLING: %s (%s)" % [str(s.get("handling", "arcade")).to_upper(), hp.hint], 22)
	bh.pressed.connect(func():
		var o: Array = Game.HANDLING_ORDER
		s.handling = o[(o.find(s.get("handling", "arcade")) + 1) % o.size()]
		Game.save()
		_settings())
	v.add_child(bh)
	# touch controls: button size and how see-through they are
	if TouchControls.wanted() or OS.has_feature("web"):
		var tsz := UI.button("TOUCH BUTTONS: " + str(s.get("touch_size", "medium")).to_upper(), 22)
		tsz.pressed.connect(func():
			var o: Array = TouchControls.SIZE_ORDER
			s.touch_size = o[(o.find(s.get("touch_size", "medium")) + 1) % o.size()]
			Game.save()
			_settings())
		var tly := UI.button("TOUCH LAYOUT: " + ("PHONE (joystick, GUN, tap items)" if s.get("touch_layout", "simple") == "simple" else "ADVANCED (every control on screen)"), 22)
		tly.pressed.connect(func():
			s.touch_layout = "advanced" if s.get("touch_layout", "simple") == "simple" else "simple"
			Game.save()
			_settings())
		v.add_child(tly)
		var trow := HBoxContainer.new()
		trow.add_theme_constant_override("separation", 10)
		tsz.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		trow.add_child(tsz)
		v.add_child(trow)
		var tal := UI.button("TOUCH OPACITY: %d%%" % int(round(float(s.get("touch_alpha", 0.55)) * 100.0)), 22)
		tal.pressed.connect(func():
			var o: Array = TouchControls.OPACITY_ORDER
			var i := 0
			for k in o.size():
				if absf(o[k] - float(s.get("touch_alpha", 0.55))) < 0.01:
					i = k
			s.touch_alpha = o[(i + 1) % o.size()]
			Game.save()
			_settings())
		tal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		trow.add_child(tal)
		# joystick: size, floating or fixed, steering strength, auto-drive
		var srow := HBoxContainer.new()
		srow.add_theme_constant_override("separation", 10)
		v.add_child(srow)
		var ssz := UI.button("JOYSTICK SIZE: " + str(s.get("stick_size", "large")).to_upper(), 22)
		ssz.pressed.connect(func():
			var o: Array = TouchControls.STICK_SIZE_ORDER
			s.stick_size = o[(o.find(s.get("stick_size", "large")) + 1) % o.size()]
			Game.save()
			_settings())
		var smd := UI.button("JOYSTICK: " + ("FIXED" if s.get("stick_mode", "floating") == "fixed" else "FOLLOWS THUMB"), 22)
		smd.pressed.connect(func():
			s.stick_mode = "floating" if s.get("stick_mode", "floating") == "fixed" else "fixed"
			Game.save()
			_settings())
		for b in [ssz, smd]:
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			srow.add_child(b)
		var drow := HBoxContainer.new()
		drow.add_theme_constant_override("separation", 10)
		v.add_child(drow)
		var sad := UI.button("AUTO-DRIVE: " + ("ON" if s.get("auto_drive", false) else "OFF"), 22)
		sad.pressed.connect(func():
			s.auto_drive = not s.get("auto_drive", false)
			Game.save()
			_settings())
		for b in [sad]:
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			drow.add_child(b)
	var ba := UI.button("AIM ASSIST: " + str(s.get("aim_assist", "normal")).to_upper(), 22)
	ba.pressed.connect(func():
		var o: Array = Game.AIM_ORDER
		s.aim_assist = o[(o.find(s.get("aim_assist", "normal")) + 1) % o.size()]
		Game.save()
		_settings())
	v.add_child(ba)
	for k in [["steer_sens", "STEERING", 0.6, 1.5], ["cam_dist", "CAMERA DISTANCE", 0.75, 1.5]]:
		var h := HBoxContainer.new()
		var lb := UI.label(k[1], 22, Color(0.85, 0.85, 0.85), true)
		lb.custom_minimum_size = Vector2(230, 0)
		h.add_child(lb)
		var sl := HSlider.new()
		sl.min_value = k[2]
		sl.max_value = k[3]
		sl.step = 0.05
		sl.value = float(s.get(k[0], 1.0))
		sl.custom_minimum_size = Vector2(300, 30)
		var key: String = k[0]
		sl.value_changed.connect(func(val):
			s[key] = val
			Game.save())
		h.add_child(sl)
		v.add_child(h)
	for k in ["music", "sfx"]:
		var h := HBoxContainer.new()
		var lb := UI.label(k.to_upper() + " VOLUME", 22, Color(0.85, 0.85, 0.85), true)
		lb.custom_minimum_size = Vector2(230, 0)
		h.add_child(lb)
		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.05
		sl.value = s[k]
		sl.custom_minimum_size = Vector2(300, 30)
		sl.value_changed.connect(func(val):
			s[k] = val
			Sfx.apply_volumes()
			Game.save())
		h.add_child(sl)
		v.add_child(h)
	var bk := UI.button("CONTROLS: CHANGE KEYS", 26)
	bk.pressed.connect(func(): Sfx.play("click"); _remap())
	v.add_child(bk)
	v.add_child(UI.label("Graphics: LOW suits a base M1/M2 MacBook, HIGH or ULTRA a Pro/Max chip or a gaming PC.", 17, Color(0.7, 0.7, 0.7)))
	var back := _back_button(_title)
	v.add_child(back)
	bd.grab_focus()

func _controls() -> void:
	_clear()
	var c := CenterContainer.new()
	UI.full(c)
	screen.add_child(c)
	var p := UI.panel(Color(0.04, 0.03, 0.03, 0.92))
	c.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	v.add_child(UI.label("CONTROLS", 56, Color(1, 0.55, 0.12), true, 8))
	v.add_child(UI.label(Controls.text(), 21, Color(0.9, 0.88, 0.85)))
	v.add_child(UI.label("Pick-ups glow on pads around each arena: missiles, napalm, mines, ricochet bombs,\nand health wrenches. Your driver's special recharges over time and on every kill.", 19, Color(0.75, 0.72, 0.68)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var ck := UI.button("CHANGE KEYS", 26)
	ck.pressed.connect(func(): Sfx.play("click"); _remap())
	row.add_child(ck)
	var b := _back_button(_title)
	row.add_child(b)
	v.add_child(row)
	b.grab_focus()

# ------------------------------------------------------------------ tournament

func _stage_intro() -> void:
	_ensure_showroom()
	showroom.show_car(Game.driver)
	_clear()
	var st: Dictionary = Data.TOURNAMENT[Game.stage]
	var L: Dictionary = Data.LEVELS[st.level]
	var bg := ColorRect.new()
	UI.full(bg)
	bg.color = Color(0, 0, 0, 0.55)
	screen.add_child(bg)
	var c := CenterContainer.new()
	UI.full(c)
	screen.add_child(c)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_child(v)
	var s1 := UI.label("STAGE %d OF %d" % [Game.stage + 1, Data.TOURNAMENT.size()], 30, Color(1, 0.75, 0.4), true, 6)
	s1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(s1)
	var n := UI.label(L.name, 96, Color(1, 0.5, 0.1), true, 12)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(n)
	var f := UI.label(L.flavor, 22, Color(0.9, 0.86, 0.8))
	f.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	f.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	f.custom_minimum_size = Vector2(1000, 0)
	v.add_child(f)
	var foes: Array = []
	if st.has("boss"):
		var B: Dictionary = Data.BOSSES[st.boss]
		var bl := UI.label("BOSS: " + B.car, 46, Color(1, 0.25, 0.15), true, 8)
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(bl)
		var bi := UI.label(B.intro, 20, Color(0.85, 0.8, 0.75))
		bi.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(bi)
	else:
		foes = _pick_foes(st.foes, Game.driver)
		var names := []
		for k in foes:
			names.append(Data.DRIVERS[k].car)
		var ol := UI.label("OPPONENTS:  " + "  ·  ".join(names), 26, Color(1, 0.4, 0.25), true, 4)
		ol.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(ol)
	var ns := int(Game.profile.stars.get(st.level, 0))
	var sl := UI.label("YOUR STARS HERE: " + "★".repeat(ns) + "☆".repeat(3 - ns) + "      BEST SCORE: %d" % int(Game.profile.best.get(st.level, 0)), 22, Color(1, 0.85, 0.3), true)
	sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sl)
	var lv := UI.label("LIVES: " + "♥ ".repeat(Game.lives), 24, Color(1, 0.3, 0.3), true)
	lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(lv)
	var go := UI.button("FIGHT  ▶", 34)
	go.pressed.connect(func():
		Sfx.play("select")
		_start_match(st.level, Game.driver, foes, st.get("boss", "")))
	var hc := HBoxContainer.new()
	hc.alignment = BoxContainer.ALIGNMENT_CENTER
	hc.add_child(go)
	v.add_child(hc)
	go.grab_focus()
	if st.has("boss"):
		Sfx.play("horn", null, -4.0)

func _pick_foes(n: int, exclude: String) -> Array:
	var pool := Data.DRIVER_KEYS.duplicate()
	pool.erase(exclude)
	pool.shuffle()
	var out := []
	for i in n:
		out.append(pool[i % pool.size()])
	return out

var _last_setup := []

func _start_match(lvl: String, car: String, foes: Array, boss: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.mmReady&&mmReady()")
	_last_setup = [lvl, car, foes, boss]
	_clear()
	if showroom:
		showroom.queue_free()
		showroom = null
	# loading card while the arena builds
	var bg := ColorRect.new()
	UI.full(bg)
	bg.color = Color(0.02, 0.015, 0.015)
	screen.add_child(bg)
	var l := UI.label("LOADING  " + Data.LEVELS[lvl].name, 40, Color(1, 0.55, 0.12), true, 6)
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	screen.add_child(l)
	await get_tree().process_frame
	await get_tree().process_frame
	match_node = MatchScene.new()
	# main always runs (menus), but the match must stop when the game is paused
	match_node.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(match_node)
	match_node.setup(lvl, car, foes, boss)
	apply_render_scale()
	match_node.finished.connect(_on_match_finished)
	match_node.quit_requested.connect(_quit_match)
	match_node.restart_requested.connect(func():
		var s := _last_setup
		_free_match()
		_start_match(s[0], s[1], s[2], s[3]))
	screen.queue_free()
	screen = null

func _free_match() -> void:
	if match_node:
		match_node.queue_free()
		match_node = null
	apply_render_scale()
	Engine.time_scale = 1.0
	get_tree().paused = false

func _quit_match() -> void:
	_free_match()
	_title()

func _on_match_finished(result: String, stats: Dictionary) -> void:
	if args.has("sim"):
		print("SIM RESULT ", result, " ", stats)
		Game.quit_clean()
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_free_match()
	_ensure_showroom()
	showroom.show_car(Game.driver)
	_clear()
	var bg := ColorRect.new()
	UI.full(bg)
	bg.color = Color(0, 0, 0, 0.6)
	screen.add_child(bg)
	var c := CenterContainer.new()
	UI.full(c)
	screen.add_child(c)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	c.add_child(v)
	var win := result == "win"
	var head := UI.label("VICTORY" if win else "WRECKED", 120, Color(1, 0.6, 0.1) if win else Color(0.9, 0.15, 0.1), true, 14)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	var st := UI.label("KILLS: %d      BEST STREAK: %d      TIME: %d:%02d      DAMAGE: %d" % [stats.kills, stats.best_streak, int(stats.time) / 60, int(stats.time) % 60, int(stats.dmg)], 26, Color(0.9, 0.88, 0.85), true)
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(st)
	if Game.mode == "endless":
		var w: int = int(stats.get("wave", 0))
		head.text = "WAVE %d CLEARED" % w if w > 0 else "WRECKED IN WAVE 1"
		head.add_theme_font_size_override("font_size", 90)
		var bwl := UI.label("BEST WAVE: %d" % int(Game.profile.get("best_wave", {}).get(Game.driver, 0)), 30, Color(1, 0.85, 0.3), true)
		bwl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(bwl)
	if Game.mode == "mission":
		head.text = "MISSION COMPLETE" if win else "MISSION FAILED"
		head.add_theme_font_size_override("font_size", 90)
	_results_rewards(v, Game.record_match(("m:" + Game.mission.id) if Game.mode == "mission" else (("e:" + _last_setup[0]) if Game.mode == "endless" else _last_setup[0]), win, stats), win)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	if Game.mode == "mission":
		var mi := Missions.index_of(Game.mission.id)
		if win and mi >= 0 and mi + 1 < Missions.LIST.size():
			var nb := UI.button("NEXT MISSION  ▶", 30)
			nb.pressed.connect(func(): m_sel = mi + 1; _missions())
			row.add_child(nb)
			nb.grab_focus()
		var rb := UI.button("RETRY", 30)
		rb.pressed.connect(_start_mission)
		row.add_child(rb)
		var mb := UI.button("MISSIONS", 30)
		mb.pressed.connect(_missions)
		row.add_child(mb)
		if row.get_child_count() == 2:
			rb.grab_focus()
	elif Game.mode == "tour":
		if win:
			Game.stage += 1
			if Game.stage >= Data.TOURNAMENT.size():
				var b := UI.button("SEE YOUR ENDING  ▶", 30)
				b.pressed.connect(_ending)
				row.add_child(b)
				b.grab_focus()
			else:
				var b := UI.button("NEXT STAGE  ▶", 30)
				b.pressed.connect(_stage_intro)
				row.add_child(b)
				b.grab_focus()
		else:
			Game.lives -= 1
			if Game.lives > 0:
				v.add_child(UI.label("LIVES LEFT: %d" % Game.lives, 28, Color(1, 0.4, 0.3), true))
				var b := UI.button("RETRY STAGE", 30)
				b.pressed.connect(_stage_intro)
				row.add_child(b)
				b.grab_focus()
			else:
				v.add_child(UI.label("TOURNAMENT OVER", 36, Color(1, 0.4, 0.3), true))
			var q := UI.button("QUIT TO MENU", 30)
			q.pressed.connect(_title)
			row.add_child(q)
			if Game.lives <= 0:
				q.grab_focus()
	else:
		var b := UI.button("PLAY AGAIN", 30)
		b.pressed.connect(func():
			var s := _last_setup
			_start_match(s[0], s[1], _pick_foes(3 if Game.mode == "endless" else Game.battle_foes, s[1]) if s[3] == "" else [], s[3]))
		row.add_child(b)
		var q := UI.button("MENU", 30)
		q.pressed.connect(_title)
		row.add_child(q)
		b.grab_focus()

func _results_rewards(v: VBoxContainer, r: Dictionary, win: bool) -> void:
	var stars := UI.label("★".repeat(r.stars) + "☆".repeat(3 - r.stars), 90, Color(1, 0.8, 0.15), true, 10)
	stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stars.pivot_offset = Vector2(800, 50)
	v.add_child(stars)
	stars.scale = Vector2(0.3, 0.3)
	stars.create_tween().tween_property(stars, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var why := UI.label("★ Win    ★ Don't lose a life    ★ Triple kill or wreck 6 cars" + ("    NEW STARS!" if r.stars > r.old_stars else ""), 19, Color(1, 0.85, 0.5))
	why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(why)
	var sc := UI.label("SCORE %d%s" % [r.score, "   NEW BEST!" if r.best else ""], 44, Color(1, 1, 1), true, 6)
	sc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sc)
	var coins := UI.label("+%d COINS%s      +%d XP" % [r.coins, ("  (incl. %d star bonus)" % r.star_bonus) if r.star_bonus > 0 else "", r.xp], 30, Color(1, 0.85, 0.2), true, 4)
	coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(coins)
	var bar := UI.bar(Color(0.3, 0.7, 1.0), 600, 16)
	bar.value = 0.0
	var bc := CenterContainer.new()
	bc.add_child(bar)
	v.add_child(bc)
	bar.create_tween().tween_property(bar, "value", float(Game.profile.xp) / Game.xp_for(Game.profile.level) * 100.0, 1.0).set_delay(0.4)
	var lv := UI.label("LEVEL %d" % Game.profile.level + ("   LEVEL UP!  +250 COINS" if r.levels > 0 else ""), 26, Color(0.5, 0.8, 1.0) if r.levels == 0 else Color(0.4, 1, 0.5), true, 4)
	lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(lv)
	for c in r.done:
		var l := UI.label("CHALLENGE DONE: %s   +%d COINS" % [c.text, c.reward], 24, Color(0.5, 1, 0.55), true, 4)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	for f in r.get("feats", []):
		var fl := UI.label("MASTERY FEAT: %s (%s)   +%d COINS" % [f.name, f.text, Game.FEAT_REWARD], 24, Color(0.85, 0.5, 1.0), true, 4)
		fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(fl)
	var tip := _next_goal_tip()
	if tip != "":
		var t := UI.label(tip, 20, Color(0.8, 0.78, 0.75))
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(t)
	Sfx.play("pickup")

## One line pointing at the nearest thing the player can buy or chase next.
func _next_goal_tip() -> String:
	var coins: int = Game.profile.coins
	var best := ""
	var gap := 1 << 30
	for u in Game.UPGRADES:
		var l := Game.upg(u[0])
		if l < Game.UPG_MAX:
			var need: int = Game.UPG_COST[l] - coins
			if need <= 0:
				return "You can afford %s level %d in the GARAGE now!" % [u[1], l + 1]
			if need < gap:
				gap = need
				best = "%d more coins for %s level %d." % [need, u[1], l + 1]
	for k in Game.DRIVER_PRICE:
		if not Game.owns(k):
			var need: int = Game.DRIVER_PRICE[k] - coins
			if need <= 0:
				return "You can unlock %s in the GARAGE now!" % Data.DRIVERS[k].car
			if need < gap:
				gap = need
				best = "%d more coins to unlock %s." % [need, Data.DRIVERS[k].car]
	return best

func _ending() -> void:
	var d: Dictionary = Data.DRIVERS[Game.driver]
	if not (d.car in Game.unlocked_endings):
		Game.unlocked_endings.append(d.car)
		Game.save()
	_ensure_showroom()
	showroom.show_car(Game.driver)
	_clear()
	var bg := ColorRect.new()
	UI.full(bg)
	bg.color = Color(0, 0, 0, 0.7)
	screen.add_child(bg)
	var c := CenterContainer.new()
	UI.full(c)
	screen.add_child(c)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	c.add_child(v)
	var t := UI.label(d.driver.to_upper() + " WINS THE SCRAP CROWN", 34, Color(1, 0.75, 0.4), true, 6)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var e := UI.label(d.end[0], 96, Color(1, 0.5, 0.1), true, 12)
	e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(e)
	for i in [1, 2]:
		var p := UI.label(d.end[i], 24, Color(0.92, 0.9, 0.86))
		p.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		p.custom_minimum_size = Vector2(1000, 0)
		p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(p)
	var b := UI.button("BACK TO THE GARAGE", 30)
	b.pressed.connect(_title)
	var hc := HBoxContainer.new()
	hc.alignment = BoxContainer.ALIGNMENT_CENTER
	hc.add_child(b)
	v.add_child(hc)
	b.grab_focus()
	Sfx.play("horn", null, -6.0, 1.2)

# ---------------------------------------------------------------- online

var _net_wired := false
var _addr := ""
var _net_err := ""

func _wire_net() -> void:
	if _net_wired:
		return
	_net_wired = true
	Net.lobby_changed.connect(func(): if screen and screen.has_meta("lobby"): _lobby())
	Net.failed.connect(func(msg: String):
		_net_err = msg
		if match_node:
			_free_match()
		_online())
	Net.match_start.connect(_start_online)
	Net.match_over.connect(func(s: Dictionary): if match_node: match_node.online_over(s))

func _owned_cars() -> Array:
	return Data.DRIVER_KEYS.filter(func(k): return Game.owns(k))

## Online menu: your name and car, then host a game or join a friend's.
func _online() -> void:
	_wire_net()
	_ensure_showroom()
	showroom.show_car(Net.my_car)
	_clear()
	var p := UI.panel()
	p.position = Vector2(80, 60)
	p.custom_minimum_size = Vector2(720, 0)
	screen.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	v.add_child(UI.label("PLAY ONLINE", 56, Color(1, 0.55, 0.12), true, 6))
	v.add_child(UI.label("One player hosts, friends join with the host's address.\nOn the same Wi-Fi it just works. Over the internet the host\nneeds port %d (UDP) forwarded on their router." % Net.PORT, 20, Color(0.85, 0.82, 0.78)))
	if _net_err != "":
		v.add_child(UI.label(_net_err, 20, Color(1, 0.4, 0.3), true))
		_net_err = ""
	var nr := HBoxContainer.new()
	nr.add_child(UI.label("YOUR NAME  ", 24, Color.WHITE, true))
	var name_in := LineEdit.new()
	name_in.text = Net.my_name
	name_in.max_length = 16
	name_in.custom_minimum_size = Vector2(320, 44)
	name_in.add_theme_font_size_override("font_size", 24)
	name_in.text_changed.connect(func(t): Net.my_name = t if t.strip_edges() != "" else "Player")
	nr.add_child(name_in)
	v.add_child(nr)
	v.add_child(_car_picker())
	var bh := UI.button("HOST A GAME", 30)
	bh.pressed.connect(func():
		Sfx.play("select")
		var err := Net.host()
		if err != "":
			_net_err = err
			_online()
		else:
			_lobby())
	v.add_child(bh)
	var jr := HBoxContainer.new()
	jr.add_theme_constant_override("separation", 10)
	var addr := LineEdit.new()
	addr.placeholder_text = "host address, e.g. 192.168.1.20"
	addr.text = _addr
	addr.custom_minimum_size = Vector2(400, 48)
	addr.add_theme_font_size_override("font_size", 22)
	addr.text_changed.connect(func(t): _addr = t)
	jr.add_child(addr)
	var bj := UI.button("JOIN", 30)
	bj.pressed.connect(func():
		Sfx.play("select")
		if _addr.strip_edges() == "":
			_net_err = "Type the host's address first."
			_online()
			return
		var err := Net.join(_addr)
		if err != "":
			_net_err = err
			_online()
		else:
			_lobby())
	jr.add_child(bj)
	v.add_child(jr)
	v.add_child(_back_button(func(): Net.leave(); _title()))
	bh.grab_focus()

func _car_picker() -> HBoxContainer:
	var cr := HBoxContainer.new()
	cr.add_theme_constant_override("separation", 10)
	cr.add_child(UI.label("YOUR CAR  ", 24, Color.WHITE, true))
	var cars := _owned_cars()
	var lbl := UI.label(Data.DRIVERS[Net.my_car].car, 28, Color(1, 0.75, 0.3), true)
	lbl.custom_minimum_size = Vector2(220, 0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var step := func(d: int):
		var i := cars.find(Net.my_car)
		Net.set_car(cars[(i + d + cars.size()) % cars.size()])
		lbl.text = Data.DRIVERS[Net.my_car].car
		showroom.show_car(Net.my_car)
		Sfx.play("click")
	var bl := UI.button("<", 26)
	bl.pressed.connect(step.bind(-1))
	var br := UI.button(">", 26)
	br.pressed.connect(step.bind(1))
	cr.add_child(bl)
	cr.add_child(lbl)
	cr.add_child(br)
	return cr

## Waiting room: who's in, the map, and (for the host) the start button.
func _lobby() -> void:
	_clear()
	screen.set_meta("lobby", true)
	var p := UI.panel()
	p.position = Vector2(80, 60)
	p.custom_minimum_size = Vector2(720, 0)
	screen.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	v.add_child(UI.label("LOBBY", 56, Color(1, 0.55, 0.12), true, 6))
	if Net.is_host:
		var ads := Net.local_addresses()
		v.add_child(UI.label("Friends join with:  " + ("   or   ".join(ads) if ads.size() > 0 else "this computer's address"), 24, Color(0.5, 1, 0.6), true))
	elif Net.players.is_empty():
		v.add_child(UI.label("Connecting to " + _addr + " ...", 24, Color(1, 0.85, 0.4), true))
	v.add_child(UI.label("PLAYERS (%d / %d)" % [Net.players.size(), Net.MAX_PLAYERS], 26, Color.WHITE, true))
	var ids := Net.players.keys()
	ids.sort()
	for id in ids:
		var pl: Dictionary = Net.players[id]
		var tag := "  (host)" if id == 1 else ""
		var you := "  ◄ you" if Net.online and id == Net.me() else ""
		v.add_child(UI.label("   %s   ·   %s%s%s" % [pl.name, Data.DRIVERS[pl.car].car if Data.DRIVERS.has(pl.car) else pl.car, tag, you], 24, Color(1, 0.9, 0.8)))
	v.add_child(_car_picker())
	v.add_child(UI.label("MAP:  " + Data.LEVELS[Net.level].name + "      %d MINUTES · FIRST TO %d KILLS" % [int(Net.time_limit / 60.0), Net.kill_limit], 24, Color(1, 0.75, 0.3), true))
	if Net.is_host:
		var mr := HBoxContainer.new()
		mr.add_theme_constant_override("separation", 10)
		var maps: Array = Data.ARENA_ORDER.filter(func(k): return k != "throne")
		var bm := UI.button("CHANGE MAP", 24)
		bm.pressed.connect(func():
			Net.set_level(maps[(maps.find(Net.level) + 1) % maps.size()])
			Sfx.play("click"))
		mr.add_child(bm)
		var bs := UI.button("START MATCH", 30)
		bs.disabled = Net.players.size() < 2
		bs.pressed.connect(func(): Sfx.play("select"); Net.start_match())
		mr.add_child(bs)
		v.add_child(mr)
		if Net.players.size() < 2:
			v.add_child(UI.label("Waiting for at least one more player...", 20, Color(0.8, 0.78, 0.75)))
	else:
		v.add_child(UI.label("Waiting for the host to start...", 22, Color(0.8, 0.78, 0.75)))
	v.add_child(_back_button(func(): Net.leave(); _online()))

func _start_online(lvl: String, roster: Dictionary, spawns: Dictionary) -> void:
	Game.mode = "online"
	_clear()
	if showroom:
		showroom.queue_free()
		showroom = null
	var bg := ColorRect.new()
	UI.full(bg)
	bg.color = Color(0.02, 0.015, 0.015)
	screen.add_child(bg)
	var l := UI.label("LOADING  " + Data.LEVELS[lvl].name, 40, Color(1, 0.55, 0.12), true, 6)
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	screen.add_child(l)
	await get_tree().process_frame
	await get_tree().process_frame
	match_node = MatchScene.new()
	add_child(match_node)
	match_node.setup_online(lvl, roster, spawns)
	apply_render_scale()
	match_node.finished.connect(func(_r, _s): _online_results())
	match_node.quit_requested.connect(func(): _free_match(); Net.leave(); _online())
	match_node.restart_requested.connect(func(): pass)
	screen.queue_free()
	screen = null

func _online_results() -> void:
	if args.has("sim"):
		print("NET RESULT ", Net.ranking())
		Game.quit_clean()
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_free_match()
	_ensure_showroom()
	showroom.show_car(Net.my_car)
	_clear()
	var p := UI.panel()
	p.position = Vector2(80, 60)
	p.custom_minimum_size = Vector2(720, 0)
	screen.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	var rk := Net.ranking()
	var win: bool = rk.size() > 0 and rk[0][0] == Net.me()
	v.add_child(UI.label("YOU WIN!" if win else "MATCH OVER", 72, Color(1, 0.6, 0.1) if win else Color(0.95, 0.9, 0.85), true, 8))
	var i := 1
	for e in rk:
		v.add_child(UI.label("%d.  %s      %d kills   %d wrecked" % [i, e[1], e[2], e[3]], 28, Color(1, 0.85, 0.3) if e[0] == Net.me() else Color.WHITE, true))
		i += 1
	var bl := UI.button("BACK TO LOBBY", 28)
	bl.pressed.connect(func(): Sfx.play("select"); _lobby() if Net.online else _online())
	v.add_child(bl)
	v.add_child(_back_button(func(): Net.leave(); _title()))
	bl.grab_focus()


## Test hook: render every car from four angles (front, rear, side, top) into png files.
func _car_views(out_dir: String) -> void:
	var root := Node3D.new()
	add_child(root)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.5, 0.6, 0.7)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.6, 0.6, 0.6)
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	root.add_child(sun)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	cam.fov = 30.0
	var keys: Array = Data.DRIVER_KEYS.duplicate()
	keys.append_array(["dreadnought", "warden"])
	for k in keys:
		var d := Data.car_def(k)
		var b := CarModels.build(d.style, d)
		root.add_child(b.root)
		if OS.has_environment("MM_DENT"):
			# test hook: show the body fully dented
			var copies := {}
			for mi in b.root.find_children("*", "MeshInstance3D", true, false):
				MK.damage_material(mi, copies)
			for m in copies.values():
				m.set_shader_parameter("dent", float(OS.get_environment("MM_DENT")))
		for w in b.wheels:
			var wm := CarModels.wheel_mesh(w.r, w.w, w.style)
			wm.position = w.pos
			if w.pos.x < 0:
				wm.rotation.y = PI
			b.root.add_child(wm)
		var dist: float = 8.5 if not d.get("boss", false) else 16.0
		var i := 0
		for ang in [[0.5, 0.25], [2.7, 0.3], [-1.57, 0.05], [3.7, 1.1]]:
			cam.position = Vector3(sin(ang[0]) * cos(ang[1]), sin(ang[1]), cos(ang[0]) * cos(ang[1])) * dist + Vector3(0, 1, 0)
			cam.look_at(Vector3(0, 1, 0))
			for f in 3:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out_dir + "/" + k + "_" + str(i) + ".png")
			i += 1
		b.root.queue_free()
		await get_tree().process_frame
	Game.quit_clean()
