class_name Showroom
extends Node3D
## 3D studio backdrop for the menus: the car on a turntable in a photo studio, lit by
## big softbox panels that show up as clean reflections in the paint.

var cam: Camera3D
var turntable: Node3D
var car_node: Node3D
var _t := 0.0
var _key := ""
var glow_ring: MeshInstance3D
var probe: ReflectionProbe

func _ready() -> void:
	var hq: bool = Game.settings.gfx != "low" and RenderingServer.get_current_rendering_method() == "forward_plus"
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.018, 0.02)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.33, 0.33)
	env.ambient_light_energy = 0.35
	# A static studio sky gives the canopy broad reflected strips even without probes.
	var sky := Sky.new()
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	var studio := ShaderMaterial.new()
	studio.shader = preload("res://shaders/studio.gdshader")
	sky.sky_material = studio
	env.sky = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.15
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.2
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.ssao_enabled = hq
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.6
	env.ssr_enabled = hq
	env.ssr_max_steps = 64
	env.ssr_fade_out = 1.5
	env.volumetric_fog_enabled = hq
	env.volumetric_fog_density = 0.012
	env.volumetric_fog_albedo = Color(0.7, 0.68, 0.66)
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.08
	we.environment = env
	add_child(we)
	# polished studio floor: dark, smooth and reflective
	var floor_m := StandardMaterial3D.new()
	floor_m.albedo_color = Color(0.05, 0.05, 0.055)
	floor_m.roughness = 0.12
	floor_m.metallic = 0.0
	floor_m.metallic_specular = 0.6
	var pm := PlaneMesh.new()
	pm.size = Vector2(120, 120)
	MK.add(self, pm, floor_m)
	# curved backdrop (cyclorama) so there's no hard corner behind the car
	var cyc := StandardMaterial3D.new()
	cyc.albedo_color = Color(0.09, 0.085, 0.09)
	cyc.roughness = 0.7
	var tube := CylinderMesh.new()
	tube.top_radius = 34.0
	tube.bottom_radius = 34.0
	tube.height = 60.0
	tube.radial_segments = 64
	tube.cap_top = false
	tube.cap_bottom = false
	cyc.cull_mode = BaseMaterial3D.CULL_FRONT
	MK.add(self, tube, cyc, Vector3(0, 14, 6))
	# softbox panels: big soft light sources that read as long highlights on the paint
	var soft := MK.glow(Color(1.0, 0.97, 0.93), 3.2)
	MK.add(self, MK.box(Vector3(16, 0.1, 5)), soft, Vector3(0, 11, 0))
	for x in [-16.0, 16.0]:
		var p := MK.add(self, MK.box(Vector3(0.1, 8, 4)), soft, Vector3(x, 5.5, -4))
		p.rotation.y = 0.35 * signf(x)
		# seen only in reflections, not by the camera
		p.layers = 2
	for x in [-9.0, -3.0, 3.0, 9.0]:
		MK.add(self, MK.box(Vector3(0.35, 12, 0.1)), MK.glow(Color(1, 0.55, 0.15), 4.0), Vector3(x, 7, -24))
	# turntable: brushed metal with an LED rim
	turntable = Node3D.new()
	add_child(turntable)
	var tt_side := StandardMaterial3D.new()
	tt_side.albedo_color = Color(0.3, 0.3, 0.32)
	tt_side.metallic = 0.9
	tt_side.roughness = 0.3
	var tt_top := StandardMaterial3D.new()
	tt_top.albedo_color = Color(0.06, 0.06, 0.065)
	tt_top.metallic = 0.2
	tt_top.roughness = 0.2
	MK.add(turntable, MK.cyl(6.0, 6.2, 0.35, 96), tt_side, Vector3(0, 0.17, 0))
	MK.add(turntable, MK.cyl(5.7, 5.7, 0.02, 96), tt_top, Vector3(0, 0.36, 0))
	glow_ring = MK.add(self, MK.torus(6.15, 6.35), MK.glow(Color(1, 0.5, 0.1), 5.0), Vector3(0, 0.2, 0), Vector3.ZERO, Vector3(1, 0.25, 1), false)
	# key, rim and fill lights with soft shadows
	for s in [[Vector3(-7, 13, 7), Color(1, 0.96, 0.9), 34.0, 30.0], [Vector3(10, 8, -6), Color(1, 0.62, 0.3), 26.0, 26.0], [Vector3(-10, 7, -8), Color(0.55, 0.7, 1.0), 20.0, 26.0]]:
		var sl := SpotLight3D.new()
		add_child(sl)
		sl.position = s[0]
		sl.look_at(Vector3(0, 0.8, 0), Vector3.UP)
		sl.light_color = s[1]
		sl.light_energy = s[2] * 0.67
		sl.spot_range = 45.0
		sl.spot_angle = s[3]
		sl.spot_angle_attenuation = 0.6
		sl.shadow_enabled = true
		sl.shadow_bias = 0.12
		sl.shadow_normal_bias = 2.0
		sl.shadow_blur = 1.25
		sl.light_size = 0.6
		sl.light_volumetric_fog_energy = 0.8
	var fill := OmniLight3D.new()
	fill.position = Vector3(0, 4, 12)
	fill.light_energy = 1.2
	fill.omni_range = 30
	add_child(fill)
	# the softboxes, captured once, give the paint and glass something real to reflect
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		probe = ReflectionProbe.new()
		probe.size = Vector3(70, 30, 70)
		probe.position = Vector3(0, 3, 0)
		probe.update_mode = ReflectionProbe.UPDATE_ONCE
		probe.intensity = 0.72
		probe.box_projection = true
		probe.cull_mask = 1 | 2
		add_child(probe)
	# light haze in the beams
	var haze := FX.particles("dust", 16, 8.0, "mix", FX.tex_puff(), 6.0)
	haze.position = Vector3(0, 0.5, -3)
	haze.emitting = true
	haze.preprocess = 6.0
	add_child(haze)
	cam = Camera3D.new()
	cam.fov = 40.0
	cam.cull_mask = 1
	if hq:
		# soft focus on the backdrop, sharp on the car
		var ca := CameraAttributesPractical.new()
		ca.dof_blur_far_enabled = true
		ca.dof_blur_far_distance = 24.0
		ca.dof_blur_far_transition = 12.0
		ca.dof_blur_amount = 0.06
		cam.attributes = ca
	add_child(cam)
	cam.current = true

## Rebuild the car on the turntable (after a paint change).
func refresh() -> void:
	var k := _key
	_key = ""
	show_car(k)

func show_car(key: String) -> void:
	if key == _key:
		return
	_key = key
	if car_node:
		car_node.queue_free()
	var d := Data.car_def(key)
	var b := CarModels.build(d.style, Game.painted_def(key) if Data.DRIVERS.has(key) else d)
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
	car_node.position.y = 0.36 - lowest * sc
	glow_ring.material_override = MK.glow(d.glow, 5.0)

func _process(dt: float) -> void:
	_t += dt
	turntable.rotation.y += dt * 0.3
	var a := 0.6 + sin(_t * 0.15) * 0.25
	cam.position = Vector3(sin(a) * 15.5, 3.4, cos(a) * 15.5)
	cam.look_at(Vector3(0, 1.3, 0), Vector3.UP)
	cam.h_offset = -4.2
