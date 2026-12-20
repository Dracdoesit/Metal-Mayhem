class_name Showroom
extends Node3D
## 3D garage backdrop for the menus: car on a turntable under spotlights.

var cam: Camera3D
var turntable: Node3D
var car_node: Node3D
var _t := 0.0
var _key := ""
var glow_ring: MeshInstance3D

func _ready() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.015, 0.012, 0.012)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.25, 0.22)
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.ssao_enabled = Game.settings.gfx != "low"
	env.ssr_enabled = Game.settings.gfx == "high"
	env.volumetric_fog_enabled = Game.settings.gfx != "low"
	env.volumetric_fog_density = 0.03
	env.volumetric_fog_albedo = Color(0.6, 0.55, 0.5)
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.1
	we.environment = env
	add_child(we)
	# floor
	var floor_m := MK.surf(Color(0.12, 0.11, 0.11), {"roughness": 0.25, "rough_var": 0.5, "grime": 0.4, "cracks": 0.4, "variation": 0.5, "panel": 4.0, "world": true, "tex_scale": 0.15, "wet": 0.8})
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	MK.add(self, pm, floor_m)
	# back wall with hazard stripes and sign
	var wall := MK.surf(Color(0.2, 0.19, 0.18), {"roughness": 0.8, "panel": 3.0, "grime": 0.6, "cracks": 0.5, "world": true, "tex_scale": 0.15})
	MK.add(self, MK.box(Vector3(60, 20, 1)), wall, Vector3(0, 10, -14))
	MK.add(self, MK.box(Vector3(60, 1.2, 0.1)), MK.surf(Color(0.85, 0.65, 0.05), {"stripes": 1.4, "stripe_color": Color(0.05, 0.05, 0.05), "world": true}), Vector3(0, 1.0, -13.45))
	for x in [-14, -7, 7, 14]:
		MK.add(self, MK.cyl(0.4, 0.4, 20, 10), MK.metal(Color(0.18, 0.18, 0.2), 0.5), Vector3(x, 10, -13))
	MK.add(self, MK.box(Vector3(18, 0.25, 0.2)), MK.glow(Color(1, 0.4, 0.08), 6.0), Vector3(0, 9.0, -13.4))
	# turntable
	turntable = Node3D.new()
	add_child(turntable)
	MK.add(turntable, MK.cyl(6.0, 6.3, 0.4, 48), MK.metal(Color(0.16, 0.16, 0.17), 0.35), Vector3(0, 0.2, 0))
	for i in 24:
		var a := TAU * i / 24.0
		MK.add(turntable, MK.box(Vector3(0.1, 0.02, 5.5)), MK.metal(Color(0.3, 0.3, 0.3), 0.3), Vector3(sin(a) * 2.9, 0.41, cos(a) * 2.9), Vector3(0, a, 0))
	glow_ring = MK.add(self, MK.torus(6.2, 6.5), MK.glow(Color(1, 0.5, 0.1), 5.0), Vector3(0, 0.25, 0), Vector3.ZERO, Vector3(1, 0.3, 1), false)
	# spotlights
	for s in [[Vector3(-8, 12, 6), Color(1, 0.92, 0.85), 26.0], [Vector3(9, 10, 4), Color(1, 0.6, 0.3), 18.0], [Vector3(0, 14, -8), Color(0.6, 0.7, 1.0), 16.0]]:
		var sl := SpotLight3D.new()
		add_child(sl)
		sl.position = s[0]
		sl.look_at(Vector3(0, 0.5, 0), Vector3.UP)
		sl.light_color = s[1]
		sl.light_energy = s[2]
		sl.spot_range = 40.0
		sl.spot_angle = 28.0
		sl.shadow_enabled = true
		sl.light_volumetric_fog_energy = 1.5
	var fill := OmniLight3D.new()
	fill.position = Vector3(0, 3, 10)
	fill.light_energy = 1.4
	fill.omni_range = 25
	add_child(fill)
	# smoke haze
	var haze := FX.particles("dust", 24, 8.0, "mix", FX.tex_puff(), 6.0)
	haze.position = Vector3(0, 0.5, -3)
	haze.emitting = true
	haze.preprocess = 6.0
	add_child(haze)
	cam = Camera3D.new()
	cam.fov = 45.0
	add_child(cam)
	cam.current = true

func show_car(key: String) -> void:
	if key == _key:
		return
	_key = key
	if car_node:
		car_node.queue_free()
	var d := Data.car_def(key)
	var b := CarModels.build(d.style, d)
	car_node = b.root
	turntable.add_child(car_node)
	for w in b.wheels:
		if w.style == "hidden":
			continue
		var wm := CarModels.wheel_mesh(w.r, w.w, w.style)
		wm.position = w.pos + Vector3(0, 0.0, 0)
		if w.pos.x < 0:
			wm.rotation.y = PI
		car_node.add_child(wm)
	# rest wheels on the turntable
	var lowest := 0.0
	for w in b.wheels:
		lowest = minf(lowest, w.pos.y - w.r)
	var sc := 1.0 if not d.get("boss", false) else 0.55
	car_node.scale = Vector3.ONE * sc
	car_node.position.y = 0.4 - lowest * sc
	(glow_ring.material_override as StandardMaterial3D)
	glow_ring.material_override = MK.glow(d.glow, 5.0)

func _process(dt: float) -> void:
	_t += dt
	turntable.rotation.y += dt * 0.35
	var a := 0.6 + sin(_t * 0.15) * 0.25
	cam.position = Vector3(sin(a) * 15.0, 3.8, cos(a) * 15.0)
	cam.look_at(Vector3(0, 1.2, 0), Vector3.UP)
	cam.h_offset = -4.2
