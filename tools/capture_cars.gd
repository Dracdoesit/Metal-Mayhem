extends SceneTree
## Renders every driver car to PNG for checking models. Run:
## Godot --path . --script tools/capture_cars.gd -- <out_dir>

func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://shots"
	var drivers: Dictionary = load("res://scripts/data.gd").DRIVERS
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 800)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	root.add_child(vp)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.25, 0.27, 0.3)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.57, 0.62)
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	sun.light_energy = 2.2
	sun.shadow_enabled = true
	vp.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.2, 0.19, 0.18)
	ground.material_override = gmat
	vp.add_child(ground)
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.current = true
	cam.fov = 34.0
	await process_frame
	for key in drivers.keys():
		var d: Dictionary = drivers[key]
		var b: Dictionary = CarModels.build(d.style, d)
		var car: Node3D = b.root
		for w in b.wheels:
			if w.style == "hidden":
				continue
			var wm := CarModels.wheel_mesh(w.r, w.w, w.style)
			wm.position = w.pos
			if w.pos.x < 0:
				wm.rotation.y = PI
			car.add_child(wm)
		var lowest := 0.0
		for w in b.wheels:
			lowest = minf(lowest, w.pos.y - w.r)
		car.position.y = -lowest
		vp.add_child(car)
		for view in [["front", Vector3(-7.5, 4.0, 8.5)], ["rear", Vector3(7.0, 4.5, -9.0)]]:
			cam.position = view[1] * (1.15 if d.style in ["hauler", "tanker", "monster"] else 1.0)
			cam.look_at(Vector3(0, 1.0, 0), Vector3.UP)
			for i in 4:
				await process_frame
			await RenderingServer.frame_post_draw
			vp.get_texture().get_image().save_png("%s/%s_%s.png" % [out, key, view[0]])
		car.queue_free()
		await process_frame
	quit()
