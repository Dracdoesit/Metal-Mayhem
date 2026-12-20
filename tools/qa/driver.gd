extends SceneTree
## External QA driver: loads the game's main scene and plays scripted key presses.
## MODE env: pause | sting | tip | parked | neon. OUT env: screenshot folder.
var mode := ""
var out := ""
var main: Node
var t := 0.0
var M: Node
var played_at := -1.0
var step := 0
var log_t := 0.0

func _initialize() -> void:
	mode = OS.get_environment("MODE")
	out = OS.get_environment("OUT")
	var game := get_root().get_node("Game")
	game.profile.matches = 0 if mode == "tip" else 10
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	get_root().add_child(main)

func key(code: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)

func tap(code: int) -> void:
	key(code, true)
	await process_frame
	await process_frame
	key(code, false)

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_root().get_texture().get_image()
	img.save_png(out + "/" + name + ".png")
	print("QA shot ", name, " ", img.get_size())

func snap(tag: String) -> void:
	var p: Node = M.player
	var foe := ""
	for c in M.cars:
		if c != p and not c.dead:
			foe = str(Vector3i(c.global_position))
			break
	print("QA %s t=%.1f state=%s paused=%s match_time=%.2f m_time=%.2f result=%s hp=%d sel=%s weapons=%s special=%.2f proj=%d foe=%s" % [tag, t, M.state, str(paused), M.match_time, M.m_time, M.result, int(p.hp), p.sel, str(p.weapons), p.sig.n, get_nodes_in_group("proj").size(), foe])

func _process(dt: float) -> bool:
	t += dt
	if M == null:
		M = main.get("match_node")
		return false
	if not is_instance_valid(M):
		return false
	if played_at < 0.0 and M.state == "play":
		played_at = t
		_run()
	return false

func _run() -> void:
	match mode:
		"pause": await _pause()
		"sting": await _sting()
		"tip": await _tip()
		"parked": await _parked()
		"neon": await _neon()
	quit()

func wait(s: float) -> void:
	await create_timer(s, true).timeout

func _pause() -> void:
	snap("start")
	await tap(KEY_ESCAPE)
	await wait(0.5)
	snap("paused")
	for k in 19:
		await wait(5.0)
		if k == 2 or k == 6:
			await tap(KEY_E)
			await tap(KEY_F)
			await tap(KEY_Q)
			await tap(KEY_E)
			snap("pressed-fire-while-paused")
		else:
			snap("paused")
	await shot("pause_after_95s")
	await tap(KEY_ESCAPE)
	await wait(2.0)
	snap("resumed")

func _sting() -> void:
	snap("start")
	var guard := 0
	while M.player.sel != "special" and guard < 12:
		await tap(KEY_Q)
		guard += 1
	snap("selected")
	while M.player.sig.n >= 1:
		await tap(KEY_E)
		await wait(1.2)
		snap("fired special")
	for k in 3:
		await wait(1.0)
		await tap(KEY_E)
		await wait(0.3)
		snap("pressed E after empty")
	await shot("sting_after_empty")

func _tip() -> void:
	await wait(1.0)
	await shot("tip_" + str(get_root().size.x) + "x" + str(get_root().size.y))

func _parked() -> void:
	var best: Node3D = null
	var bd := 1e9
	for n in get_nodes_in_group("props") if get_nodes_in_group("props").size() > 0 else []:
		pass
	var stack: Array = [M]
	while stack.size() > 0:
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is StaticBody3D and n.get("kind") == "parked":
			var d: float = n.global_position.distance_to(M.player.global_position)
			if d < bd:
				bd = d
				best = n
	print("QA nearest parked car ", bd)
	M.process_mode = Node.PROCESS_MODE_DISABLED
	var cam := Camera3D.new()
	M.add_child(cam)
	cam.current = true
	var i := 0
	for ang in [0.6, 2.2, 3.9, 5.4]:
		cam.global_position = best.global_position + Vector3(sin(ang) * 6.0, 2.2, cos(ang) * 6.0)
		cam.look_at(best.global_position + Vector3(0, 0.6, 0))
		await wait(0.4)
		await shot("parked_" + str(i))
		i += 1

func _neon() -> void:
	await wait(6.0)
	await shot("neon_hornet")
