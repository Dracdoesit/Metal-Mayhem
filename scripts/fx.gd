class_name FX
extends Node3D
## Visual effects: explosions, sparks, smoke, fire, flashes, lightning, scorch marks.

static var current: FX
static var _soft: Texture2D
static var _puff: Texture2D
static var _scorch: Texture2D
static var _pm_cache := {}
static var _dm_cache := {}

var _lights: Array[OmniLight3D] = []
var _li := 0
var quality_high := true

func _ready() -> void:
	current = self
	for i in 6:
		var l := OmniLight3D.new()
		l.visible = false
		l.shadow_enabled = false
		l.omni_attenuation = 1.2
		add_child(l)
		_lights.append(l)

static func tex_soft() -> Texture2D:
	if _soft == null:
		_soft = load("res://textures/soft.png")
	return _soft

static func tex_puff() -> Texture2D:
	if _puff == null:
		_puff = load("res://textures/puff.png")
	return _puff

## Billboard draw pass material. blend: "add" or "mix"
static func draw_mat(blend: String, tex: Texture2D, energy := 1.0) -> StandardMaterial3D:
	var key := blend + str(tex.resource_path) + str(energy)
	if _dm_cache.has(key):
		return _dm_cache[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if blend == "add" else BaseMaterial3D.SHADING_MODE_PER_VERTEX
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if blend == "add" else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = tex
	m.albedo_color = Color(energy, energy, energy, 1.0)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.proximity_fade_enabled = blend == "mix"
	m.proximity_fade_distance = 1.0
	if blend == "add":
		m.emission_enabled = false
	_dm_cache[key] = m
	return m

static func gradient(cols: Array, offs: Array = []) -> GradientTexture1D:
	var g := Gradient.new()
	var o := offs
	if o.is_empty():
		for i in cols.size():
			o.append(float(i) / float(cols.size() - 1))
	g.offsets = PackedFloat32Array(o)
	g.colors = PackedColorArray(cols)
	var t := GradientTexture1D.new()
	t.gradient = g
	return t

static func curve(points: Array) -> CurveTexture:
	var c := Curve.new()
	for p in points:
		c.add_point(p)
	var t := CurveTexture.new()
	t.curve = c
	return t

## Particle process materials, cached by kind.
static func pmat(kind: String) -> ParticleProcessMaterial:
	if _pm_cache.has(kind):
		return _pm_cache[kind]
	var m := ParticleProcessMaterial.new()
	match kind:
		"fireball":
			m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			m.emission_sphere_radius = 1.0
			m.direction = Vector3.UP
			m.spread = 180.0
			m.initial_velocity_min = 4.0
			m.initial_velocity_max = 16.0
			m.gravity = Vector3(0, 3.0, 0)
			m.damping_min = 8.0
			m.damping_max = 14.0
			m.scale_min = 2.2
			m.scale_max = 4.0
			m.scale_curve = curve([Vector2(0, 0.4), Vector2(0.2, 1.0), Vector2(1, 0.6)])
			m.color_ramp = gradient([Color(2.0, 1.7, 1.2, 1), Color(2.0, 0.8, 0.18, 1), Color(0.9, 0.2, 0.04, 0.8), Color(0.1, 0.05, 0.03, 0.0)], [0.0, 0.18, 0.5, 1.0])
			m.angle_min = -180.0
			m.angle_max = 180.0
		"smoke_big":
			m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			m.emission_sphere_radius = 1.5
			m.direction = Vector3.UP
			m.spread = 70.0
			m.initial_velocity_min = 2.0
			m.initial_velocity_max = 8.0
			m.gravity = Vector3(0, 2.5, 0)
			m.damping_min = 2.0
			m.damping_max = 4.0
			m.scale_min = 3.0
			m.scale_max = 5.5
			m.scale_curve = curve([Vector2(0, 0.5), Vector2(1, 1.6)])
			m.color_ramp = gradient([Color(0.25, 0.2, 0.17, 0.0), Color(0.16, 0.13, 0.11, 0.75), Color(0.1, 0.09, 0.08, 0.0)], [0.0, 0.15, 1.0])
			m.angle_min = -180.0
			m.angle_max = 180.0
			m.angular_velocity_min = -20.0
			m.angular_velocity_max = 20.0
		"sparks":
			m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			m.emission_sphere_radius = 0.3
			m.direction = Vector3.UP
			m.spread = 80.0
			m.initial_velocity_min = 8.0
			m.initial_velocity_max = 26.0
			m.gravity = Vector3(0, -24, 0)
			m.scale_min = 0.12
			m.scale_max = 0.3
			m.color_ramp = gradient([Color(4, 3.2, 1.6, 1), Color(3, 1.2, 0.2, 1), Color(1, 0.2, 0.0, 0)])
			m.particle_flag_align_y = true
		"debris":
			m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			m.emission_sphere_radius = 0.8
			m.direction = Vector3.UP
			m.spread = 60.0
			m.initial_velocity_min = 8.0
			m.initial_velocity_max = 20.0
			m.gravity = Vector3(0, -24, 0)
			m.scale_min = 0.3
			m.scale_max = 0.8
			m.angular_velocity_min = -400.0
			m.angular_velocity_max = 400.0
			m.collision_mode = ParticleProcessMaterial.COLLISION_RIGID
			m.collision_bounce = 0.3
			m.collision_friction = 0.6
		"smoke_trail":
			m.direction = Vector3.UP
			m.spread = 25.0
			m.initial_velocity_min = 0.5
			m.initial_velocity_max = 1.5
			m.gravity = Vector3(0, 1.0, 0)
			m.scale_min = 0.6
			m.scale_max = 1.0
			m.scale_curve = curve([Vector2(0, 0.4), Vector2(1, 2.2)])
			m.color_ramp = gradient([Color(2.5, 1.6, 0.6, 0.9), Color(0.5, 0.45, 0.42, 0.55), Color(0.3, 0.3, 0.3, 0.0)], [0.0, 0.12, 1.0])
			m.angle_min = -180.0
			m.angle_max = 180.0
		"trail_white":
			# homing missile: long bright white smoke ribbon
			m.direction = Vector3.UP
			m.spread = 10.0
			m.initial_velocity_min = 0.1
			m.initial_velocity_max = 0.5
			m.gravity = Vector3(0, 0.4, 0)
			m.scale_min = 0.5
			m.scale_max = 0.8
			m.scale_curve = curve([Vector2(0, 0.35), Vector2(0.3, 1.0), Vector2(1, 2.6)])
			m.color_ramp = gradient([Color(3.0, 2.2, 1.2, 1.0), Color(0.95, 0.95, 0.95, 0.75), Color(0.8, 0.8, 0.82, 0.0)], [0.0, 0.06, 1.0])
			m.angle_min = -180.0
			m.angle_max = 180.0
		"trail_fire":
			# fire missile: short, hot, flickering flame tail
			m.direction = Vector3.UP
			m.spread = 30.0
			m.initial_velocity_min = 0.5
			m.initial_velocity_max = 2.0
			m.gravity = Vector3(0, 2.0, 0)
			m.scale_min = 0.6
			m.scale_max = 1.1
			m.scale_curve = curve([Vector2(0, 1.0), Vector2(1, 0.1)])
			m.color_ramp = gradient([Color(3.0, 2.4, 1.0, 1.0), Color(2.6, 0.9, 0.15, 0.9), Color(0.6, 0.1, 0.02, 0.0)], [0.0, 0.3, 1.0])
			m.angle_min = -180.0
			m.angle_max = 180.0
		"trail_heavy":
			# power missile: thick dark rolling smoke
			m.direction = Vector3.UP
			m.spread = 35.0
			m.initial_velocity_min = 0.5
			m.initial_velocity_max = 2.0
			m.gravity = Vector3(0, 1.2, 0)
			m.scale_min = 0.9
			m.scale_max = 1.4
			m.scale_curve = curve([Vector2(0, 0.5), Vector2(1, 3.2)])
			m.color_ramp = gradient([Color(3.0, 2.0, 0.6, 1.0), Color(0.35, 0.32, 0.3, 0.85), Color(0.18, 0.17, 0.17, 0.0)], [0.0, 0.1, 1.0])
			m.angle_min = -180.0
			m.angle_max = 180.0
		"damage_smoke":
			m.direction = Vector3.UP
			m.spread = 15.0
			m.initial_velocity_min = 2.0
			m.initial_velocity_max = 4.0
			m.gravity = Vector3(0, 2.0, 0)
			m.scale_min = 0.8
			m.scale_max = 1.6
			m.scale_curve = curve([Vector2(0, 0.4), Vector2(1, 2.5)])
			m.color_ramp = gradient([Color(0.12, 0.11, 0.1, 0.0), Color(0.1, 0.09, 0.09, 0.6), Color(0.08, 0.08, 0.08, 0.0)], [0.0, 0.1, 1.0])
			m.angle_min = -180.0
			m.angle_max = 180.0
		"flames":
			m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			m.emission_sphere_radius = 0.6
			m.direction = Vector3.UP
			m.spread = 15.0
			m.initial_velocity_min = 2.0
			m.initial_velocity_max = 5.0
			m.gravity = Vector3(0, 3.0, 0)
			m.scale_min = 0.8
			m.scale_max = 1.6
			m.scale_curve = curve([Vector2(0, 0.6), Vector2(0.3, 1.0), Vector2(1, 0.1)])
			m.color_ramp = gradient([Color(3, 2.2, 0.8, 1), Color(2.4, 0.7, 0.1, 0.9), Color(0.6, 0.1, 0.02, 0.0)])
			m.angle_min = -180.0
			m.angle_max = 180.0
		"flamethrower":
			m.direction = Vector3(0, 0, 1)
			m.spread = 9.0
			m.initial_velocity_min = 28.0
			m.initial_velocity_max = 38.0
			m.gravity = Vector3(0, 4.0, 0)
			m.damping_min = 6.0
			m.damping_max = 10.0
			m.scale_min = 0.8
			m.scale_max = 1.4
			m.scale_curve = curve([Vector2(0, 0.3), Vector2(0.5, 1.4), Vector2(1, 2.4)])
			m.color_ramp = gradient([Color(3, 3, 2.5, 1), Color(3, 1.4, 0.3, 0.9), Color(1.5, 0.3, 0.05, 0.6), Color(0.1, 0.05, 0.05, 0.0)], [0.0, 0.15, 0.6, 1.0])
			m.angle_min = -180.0
			m.angle_max = 180.0
		"boost":
			m.direction = Vector3(0, 0, -1)
			m.spread = 6.0
			m.initial_velocity_min = 6.0
			m.initial_velocity_max = 10.0
			m.scale_min = 0.35
			m.scale_max = 0.6
			m.scale_curve = curve([Vector2(0, 1.0), Vector2(1, 0.1)])
			m.color_ramp = gradient([Color(2.5, 2.5, 3.0, 1), Color(0.6, 1.4, 3.0, 0.8), Color(0.2, 0.3, 1.0, 0.0)])
		"dust":
			m.direction = Vector3(0, 1, 0)
			m.spread = 40.0
			m.initial_velocity_min = 1.0
			m.initial_velocity_max = 3.0
			m.gravity = Vector3(0, 0.5, 0)
			m.scale_min = 0.8
			m.scale_max = 1.5
			m.scale_curve = curve([Vector2(0, 0.5), Vector2(1, 2.4)])
			m.color_ramp = gradient([Color(0.5, 0.45, 0.4, 0.0), Color(0.45, 0.4, 0.36, 0.35), Color(0.4, 0.38, 0.35, 0.0)], [0.0, 0.15, 1.0])
			m.angle_min = -180.0
			m.angle_max = 180.0
		"speed_lines":
			m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
			m.emission_ring_axis = Vector3(0, 0, 1)
			m.emission_ring_radius = 7.0
			m.emission_ring_inner_radius = 3.5
			m.emission_ring_height = 1.0
			m.direction = Vector3(0, 0, 1)
			m.spread = 0.0
			m.initial_velocity_min = 60.0
			m.initial_velocity_max = 80.0
			m.gravity = Vector3.ZERO
			m.particle_flag_align_y = true
			m.color_ramp = gradient([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.0)])
		"weather_embers":
			m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			m.emission_box_extents = Vector3(90, 20, 90)
			m.direction = Vector3.UP
			m.spread = 30.0
			m.initial_velocity_min = 1.0
			m.initial_velocity_max = 3.0
			m.gravity = Vector3(0.6, 0.6, 0)
			m.turbulence_enabled = true
			m.turbulence_noise_strength = 2.0
			m.scale_min = 0.08
			m.scale_max = 0.18
			m.color_ramp = gradient([Color(3, 1.2, 0.3, 0), Color(3, 1.0, 0.2, 1), Color(2, 0.4, 0.05, 0)])
		"weather_snow":
			m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			m.emission_box_extents = Vector3(70, 2, 70)
			m.direction = Vector3.DOWN
			m.spread = 10.0
			m.initial_velocity_min = 3.0
			m.initial_velocity_max = 5.0
			m.gravity = Vector3(1.0, -1.0, 0.4)
			m.turbulence_enabled = true
			m.turbulence_noise_strength = 1.0
			m.scale_min = 0.08
			m.scale_max = 0.16
			m.color_ramp = gradient([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.9)])
		"steam":
			m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			m.emission_sphere_radius = 0.6
			m.direction = Vector3.UP
			m.spread = 12.0
			m.initial_velocity_min = 2.0
			m.initial_velocity_max = 3.5
			m.gravity = Vector3(0.4, 0.6, 0)
			m.scale_min = 1.6
			m.scale_max = 2.6
			m.scale_curve = curve([Vector2(0, 0.4), Vector2(1, 2.2)])
			m.color_ramp = gradient([Color(0.8, 0.82, 0.9, 0.0), Color(0.8, 0.82, 0.9, 0.22), Color(0.8, 0.82, 0.9, 0.0)], [0.0, 0.2, 1.0])
			m.angle_min = -180.0
			m.angle_max = 180.0
		"chimney_smoke":
			m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			m.emission_sphere_radius = 1.0
			m.direction = Vector3.UP
			m.spread = 8.0
			m.initial_velocity_min = 3.0
			m.initial_velocity_max = 5.0
			m.gravity = Vector3(1.6, 0.3, 0.4)
			m.scale_min = 3.0
			m.scale_max = 5.0
			m.scale_curve = curve([Vector2(0, 0.5), Vector2(1, 3.0)])
			m.color_ramp = gradient([Color(0.3, 0.28, 0.26, 0.0), Color(0.28, 0.26, 0.24, 0.5), Color(0.35, 0.33, 0.32, 0.0)], [0.0, 0.1, 1.0])
			m.angle_min = -180.0
			m.angle_max = 180.0
		"spark_fountain":
			m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			m.emission_sphere_radius = 0.2
			m.direction = Vector3(1, 0.4, 0)
			m.spread = 25.0
			m.initial_velocity_min = 5.0
			m.initial_velocity_max = 10.0
			m.gravity = Vector3(0, -14, 0)
			m.scale_min = 0.1
			m.scale_max = 0.22
			m.color_ramp = gradient([Color(5, 3.5, 1.4, 1), Color(3, 1.2, 0.2, 1), Color(1, 0.2, 0.0, 0)])
			m.particle_flag_align_y = true
		"wind_dust":
			m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			m.emission_box_extents = Vector3(60, 3, 60)
			m.direction = Vector3(1, 0.05, 0.3)
			m.spread = 8.0
			m.initial_velocity_min = 14.0
			m.initial_velocity_max = 22.0
			m.gravity = Vector3(0, 0, 0)
			m.scale_min = 4.0
			m.scale_max = 9.0
			m.color_ramp = gradient([Color(0.85, 0.66, 0.45, 0.0), Color(0.85, 0.66, 0.45, 0.16), Color(0.85, 0.66, 0.45, 0.0)], [0.0, 0.3, 1.0])
			m.angle_min = -180.0
			m.angle_max = 180.0
		"wind_snow":
			m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			m.emission_box_extents = Vector3(50, 1.5, 50)
			m.direction = Vector3(1, 0.1, 0.4)
			m.spread = 10.0
			m.initial_velocity_min = 9.0
			m.initial_velocity_max = 15.0
			m.gravity = Vector3(0, -0.3, 0)
			m.scale_min = 2.0
			m.scale_max = 4.5
			m.color_ramp = gradient([Color(0.95, 0.97, 1.0, 0.0), Color(0.95, 0.97, 1.0, 0.22), Color(0.95, 0.97, 1.0, 0.0)], [0.0, 0.3, 1.0])
			m.angle_min = -180.0
			m.angle_max = 180.0
		"weather_rain":
			m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			m.emission_box_extents = Vector3(60, 2, 60)
			m.direction = Vector3.DOWN
			m.spread = 2.0
			m.initial_velocity_min = 40.0
			m.initial_velocity_max = 50.0
			m.gravity = Vector3(2.0, -10.0, 0)
			m.scale_min = 0.03
			m.scale_max = 0.05
			m.particle_flag_align_y = true
			m.color_ramp = gradient([Color(0.7, 0.8, 1.0, 0.35), Color(0.7, 0.8, 1.0, 0.35)])
	_pm_cache[kind] = m
	return m

static func particles(kind: String, amount: int, lifetime: float, blend: String, tex: Texture2D, quad := 1.0, one_shot := false, energy := 1.0) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	if OS.has_environment("MM_TRACE"):
		print("FXT f=", Engine.get_process_frames(), " ", kind)
	p.process_material = pmat(kind)
	p.set_meta("pool", "%s|%d|%.2f|%s|%.2f|%.2f" % [kind, amount, lifetime, blend, quad, energy])
	p.amount = amount
	p.lifetime = lifetime
	p.one_shot = one_shot
	p.explosiveness = 1.0 if one_shot else 0.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-40, -10, -40), Vector3(80, 50, 80))
	var q := QuadMesh.new()
	q.size = Vector2(quad, quad)
	q.material = draw_mat(blend, tex, energy)
	p.draw_pass_1 = q
	return p

var _pool := {}   # one-shot emitters kept for reuse in browsers: key -> idle emitters

func _oneshot(p: GPUParticles3D, pos: Vector3, life: float) -> void:
	if not Game.web_batch():
		add_child(p)
		p.global_position = pos
		p.emitting = true
		get_tree().create_timer(life + 0.5, false).timeout.connect(p.queue_free)
		return
	# Browsers (Safari above all) stall each time a new particle system is first drawn, so
	# finished one-shot effects go back to a pool and are restarted instead of made again.
	var key: String = p.get_meta("pool", "")
	var dp := p.draw_pass_1
	key += "|" + dp.get_class()
	if dp is QuadMesh:
		key += "|" + str((dp as QuadMesh).size)
	var idle: Array = _pool.get(key, [])
	if not idle.is_empty():
		p.free()
		p = idle.pop_back()
		p.visible = true
	else:
		add_child(p)
	p.global_position = pos
	p.restart()
	get_tree().create_timer(life + 0.5, false).timeout.connect(func():
		if is_instance_valid(p):
			p.emitting = false
			p.visible = false
			if not _pool.has(key):
				_pool[key] = []
			_pool[key].append(p))

func flash(pos: Vector3, color: Color, energy := 8.0, rng := 18.0, dur := 0.35) -> void:
	# in a browser every lit object is drawn once more per light, so flashes are skipped there
	if Game.lite():
		return
	var l := _lights[_li]
	_li = (_li + 1) % _lights.size()
	l.global_position = pos
	l.light_color = color
	l.omni_range = rng
	l.light_energy = energy
	l.visible = true
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 0.0, dur)
	tw.tween_callback(func(): l.visible = false)

func explosion(pos: Vector3, size := 1.0, color := Color(1.0, 0.55, 0.2)) -> void:
	var fb := particles("fireball", int(14 * size) + 6, 0.9, "add", tex_puff(), 1.6 * size, true)
	_oneshot(fb, pos, 0.9)
	if quality_high or size > 1.2:
		var sm := particles("smoke_big", int(8 * size) + 4, 3.2, "mix", tex_puff(), 1.5 * size, true)
		_oneshot(sm, pos + Vector3(0, 0.6, 0), 3.2)
	sparks(pos, int(40 * size))
	if size >= 1.0 and not Game.lite():
		var db := particles("debris", int(10 * size), 2.2, "mix", tex_soft(), 0.4, true)
		var bm := BoxMesh.new()
		bm.size = Vector3(0.5, 0.25, 0.4)
		bm.material = MK.metal(Color(0.12, 0.11, 0.1), 0.7)
		db.draw_pass_1 = bm
		db.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_oneshot(db, pos, 2.2)
	# the blast lights up the walls around it, then a smaller fire glow lingers
	flash(pos + Vector3(0, 2.0, 0), color, 10.0 * size, 22.0 + 18.0 * size, 0.6)
	if size >= 1.0:
		get_tree().create_timer(0.25, false).timeout.connect(func():
			flash(pos + Vector3(0, 1.0, 0), Color(1.0, 0.45, 0.12), 3.0 * size, 12.0 + 6.0 * size, 1.6))
	shockwave(pos, 6.0 * size + 4.0, color)
	scorch(pos, 3.0 + 2.5 * size)

func sparks(pos: Vector3, n := 20, color := Color(1, 0.7, 0.3)) -> void:
	var sp := particles("sparks", maxi(4, n), 0.7, "add", tex_soft(), 1.0, true, 1.5)
	var q := sp.draw_pass_1 as QuadMesh
	q.size = Vector2(0.12, 0.7)
	_oneshot(sp, pos, 0.7)


## Bullet chip: a dark pitted core with a few cracks running out of it, drawn once.
static func _chip_tex() -> Texture2D:
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var c := Vector2(n / 2.0, n / 2.0)
	for y in n:
		for x in n:
			var d := Vector2(x, y).distance_to(c) / (n / 2.0)
			# dark pit in the middle, a ring of pale chipped surface around it
			var a := clampf((0.62 - d) / 0.12, 0.0, 1.0)
			if a > 0.0:
				var g := 0.05 + rng.randf() * 0.06
				if d > 0.26:
					g = 0.55 + rng.randf() * 0.2
					a *= 0.85 if rng.randf() < 0.8 else 0.0
				img.set_pixel(x, y, Color(g, g * 0.97, g * 0.92, a))
	for k in 7:
		var ang := rng.randf() * TAU
		var len := rng.randf_range(0.35, 0.9) * n / 2.0
		for i in int(len):
			var p := c + Vector2(cos(ang), sin(ang)) * i
			ang += rng.randf_range(-0.25, 0.25)
			if p.x >= 0 and p.y >= 0 and p.x < n and p.y < n:
				img.set_pixel(int(p.x), int(p.y), Color(0.05, 0.05, 0.05, 1.0 - float(i) / len * 0.7))
	return ImageTexture.create_from_image(img)
var _mark_i := 0

## A small dark chip where a bullet struck a wall or the road: a ring of 64 reused quads in
## one MultiMesh (one draw call), laid flat on the surface just off it.
var _mm: MultiMesh

func bullet_mark(pos: Vector3, normal: Vector3) -> void:
	if _mm == null:
		var q := QuadMesh.new()
		q.size = Vector2(0.7, 0.7)
		var m := StandardMaterial3D.new()
		m.albedo_texture = _chip_tex()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		m.roughness = 1.0
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		q.material = m
		_mm = MultiMesh.new()
		_mm.transform_format = MultiMesh.TRANSFORM_3D
		_mm.mesh = q
		_mm.instance_count = 64
		for i in 64:
			_mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = _mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.top_level = true
		add_child(mmi)
		mmi.global_transform = Transform3D.IDENTITY
	var n := normal.normalized() if normal.length() > 0.1 else Vector3.UP
	# a QuadMesh faces +Z, so turn local +Z out of the surface, with a random spin
	var ref := Vector3.UP if absf(n.y) < 0.9 else Vector3.FORWARD
	var x := ref.cross(n).normalized()
	var b := Basis(x, n.cross(x), n).rotated(n, randf() * TAU).scaled(Vector3.ONE * randf_range(0.7, 1.3))
	_mm.set_instance_transform(_mark_i, Transform3D(b, pos + n * 0.015))
	_mark_i = (_mark_i + 1) % 64

func puff(pos: Vector3, size := 1.0) -> void:
	var sm := particles("dust", 6, 1.2, "mix", tex_puff(), 1.2 * size, true)
	_oneshot(sm, pos, 1.2)

func shockwave(pos: Vector3, radius: float, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.93
	t.outer_radius = 1.0
	t.rings = 40
	t.ring_segments = 6
	mi.mesh = t
	var m := MK.additive(color, 1.1)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = pos + Vector3(0, 0.3, 0)
	mi.scale = Vector3(1, 0.12, 1)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(radius, 0.2, radius), 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.45)
	tw.chain().tween_callback(mi.queue_free)

func scorch(pos: Vector3, size: float) -> void:
	if Game.lite():
		return
	if _scorch == null:
		_scorch = load("res://textures/scorch.png")
	var d := Decal.new()
	d.texture_albedo = _scorch
	d.size = Vector3(size * 2, 4.0, size * 2)
	d.albedo_mix = 0.85
	d.upper_fade = 0.3
	d.lower_fade = 0.3
	add_child(d)
	d.global_position = pos
	d.rotation.y = randf() * TAU
	var tw := create_tween()
	tw.tween_interval(25.0)
	tw.tween_property(d, "modulate:a", 0.0, 4.0)
	tw.tween_callback(d.queue_free)

func bolt(a: Vector3, b: Vector3, color := Color(0.6, 0.9, 1.0)) -> void:
	var n := 9
	var pts := []
	for i in n + 1:
		var t := float(i) / n
		var j := 0.0 if i == 0 or i == n else 1.6
		pts.append(a.lerp(b, t) + Vector3(randf_range(-j, j), randf_range(-j, j) * 0.6, randf_range(-j, j)))
	var holder := Node3D.new()
	add_child(holder)
	var m := MK.glow(color, 9.0)
	for i in n:
		var seg := CarModels.tube(holder, pts[i], pts[i + 1], 0.09, m)
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flash((a + b) / 2.0, color, 6.0, 20.0, 0.25)
	get_tree().create_timer(0.22, false).timeout.connect(holder.queue_free)

## Freeze hit: icy sparks, a cold flash and a frost ring.
func frost_burst(pos: Vector3) -> void:
	sparks(pos, 40, Color(0.7, 0.95, 1.0))
	var sm := particles("dust", 10, 1.2, "add", tex_puff(), 1.6, true, 0.8)
	_oneshot(sm, pos, 1.2)
	flash(pos + Vector3(0, 1, 0), Color(0.5, 0.8, 1.0), 7.0, 16.0, 0.5)
	shockwave(pos - Vector3(0, 0.6, 0), 7.0, Color(0.6, 0.9, 1.0))

## Thaw: the ice shell bursts into shards.
func ice_shatter(pos: Vector3) -> void:
	var db := particles("debris", 26, 1.4, "mix", tex_soft(), 0.4, true)
	var bm := PrismMesh.new()
	bm.size = Vector3(0.35, 0.5, 0.2)
	bm.material = MK.glow(Color(0.65, 0.9, 1.0), 1.6)
	db.draw_pass_1 = bm
	_oneshot(db, pos, 1.4)
	sparks(pos, 30, Color(0.85, 0.97, 1.0))
	flash(pos, Color(0.6, 0.9, 1.0), 4.0, 10.0, 0.3)

## Persistent emitters attached to cars/projectiles.
static func trail(color := Color(1, 0.6, 0.2), size := 1.0) -> GPUParticles3D:
	var p := particles("smoke_trail", 24, 1.4, "mix", tex_puff(), 0.9 * size)
	p.local_coords = false
	return p

## kind: "white" (homing), "fire" (fire missile), "heavy" (power missile)
static func missile_trail(kind: String, size := 1.0) -> GPUParticles3D:
	var p: GPUParticles3D
	match kind:
		"white":
			p = particles("trail_white", 180, 1.8, "mix", tex_puff(), 1.1 * size)
		"fire":
			p = particles("trail_fire", 90, 0.4, "add", tex_puff(), 1.2 * size)
		_:
			p = particles("trail_heavy", 140, 2.4, "mix", tex_puff(), 1.5 * size)
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-120, -20, -120), Vector3(240, 60, 240))
	return p

static func damage_smoke() -> GPUParticles3D:
	var p := particles("damage_smoke", 14, 2.2, "mix", tex_puff(), 1.0)
	p.local_coords = false
	return p

static func flames(size := 1.0) -> GPUParticles3D:
	var p := particles("flames", 16, 0.8, "add", tex_puff(), 1.2 * size)
	p.local_coords = false
	return p

static func flamethrower() -> GPUParticles3D:
	var p := particles("flamethrower", 50, 0.75, "add", tex_puff(), 1.4)
	p.local_coords = false
	return p

static func boost_flame() -> GPUParticles3D:
	var p := particles("boost", 24, 0.25, "add", tex_soft(), 0.7, false, 1.5)
	p.local_coords = true
	return p

static func dust() -> GPUParticles3D:
	var p := particles("dust", 16, 1.4, "mix", tex_puff(), 1.4)
	p.local_coords = false
	return p
