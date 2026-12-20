class_name ArenaLook
## Per-arena set dressing that gives each city map its own identity:
## Downtown LED screens, Neon holographic ads and steam vents, Docks moving harbour water,
## Frostpeak snow on the roofs and blowing snow, Dustwater dust storm and boulders,
## Ironworks and Smelter molten pools, spark showers and smoking chimneys.
## Everything here is decoration: no collision, so driving lines are unchanged.

static var _holo_shader: Shader
static var _water_shader: Shader
static var _lava_shader: Shader

static func decorate(A: Node3D, key: String, city) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key + "look")
	var lowq: bool = Game.settings.get("gfx", "medium") == "low"
	match key:
		"downtown":
			_screens(A, city, rng, 6, false)
		"neon":
			_screens(A, city, rng, 18 if not lowq else 10, true)
			_steam(A, city, rng, 10 if not lowq else 5)
		"docks":
			_water(A)
		"frostpeak":
			_snow_caps(A, city)
			_wind(A, "wind_snow", 160 if not lowq else 60, 3.0, "mix")
		"dustwater":
			_wind(A, "wind_dust", 140 if not lowq else 50, 3.5, "mix")
			_boulders(A, city, rng)
		"ironworks", "furnace":
			_molten(A, city, rng, 3 if key == "ironworks" else 2)
			_sparks(A, city, rng, 6 if not lowq else 3)
			_chimneys(A, city, rng, 4 if key == "ironworks" else 2)

# ---------------------------------------------------------------- helpers

## Remember a spot worth looking at (used by the screenshot test hook).
static func _mark(A: Node3D, p: Vector3, n := Vector3.ZERO) -> void:
	var pts: Array = A.get_meta("look_pts", [])
	pts.append([p, n])
	A.set_meta("look_pts", pts)

static func _deco(A: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	A.add_child(mi)
	return mi

static func _blocks(city, type: String) -> Array:
	var out := []
	for b in city.blocks:
		if b.type == type:
			out.append(b)
	return out

static func _emitter(A: Node3D, kind: String, amount: int, life: float, blend: String, pos: Vector3, quad := 1.0, energy := 1.0) -> GPUParticles3D:
	var p := FX.particles(kind, amount, life, blend, FX.tex_soft(), quad, false, energy)
	p.position = pos
	p.visibility_aabb = AABB(Vector3(-20, -5, -20), Vector3(40, 60, 40))
	p.emitting = true
	A.add_child(p)
	return p

# ---------------------------------------------------------------- screens and holograms

const HOLO_COLS := [[Color(0.1, 0.9, 1.0), Color(1.0, 0.2, 0.8)], [Color(1.0, 0.6, 0.1), Color(1.0, 0.1, 0.3)],
	[Color(0.3, 1.0, 0.4), Color(0.1, 0.5, 1.0)], [Color(0.9, 0.3, 1.0), Color(0.2, 0.9, 0.9)]]

## Big emissive panels on the faces of the tallest towers, facing the streets.
static func _screens(A: Node3D, city, rng: RandomNumberGenerator, count: int, holo: bool) -> void:
	if _holo_shader == null:
		_holo_shader = load("res://shaders/holo.gdshader")
	var towers := _blocks(city, "tower")
	towers.sort_custom(func(a, b): return a.h > b.h)
	var mats := []
	for i in HOLO_COLS.size():
		var m := ShaderMaterial.new()
		m.shader = _holo_shader
		m.set_shader_parameter("col_a", HOLO_COLS[i][0])
		m.set_shader_parameter("col_b", HOLO_COLS[i][1])
		m.set_shader_parameter("seed", float(i) * 1.7 + 0.3)
		m.set_shader_parameter("energy", 2.4 if holo else 1.1)
		mats.append(m)
	for i in mini(count, towers.size()):
		var b: Dictionary = towers[i]
		var hx: float = b.size.x / 2.0
		var hz: float = b.size.y / 2.0
		var side := rng.randi_range(0, 3)
		var n: Vector3 = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)][side]
		var face_w: float = (hz if side < 2 else hx) * 2.0
		var w := minf(face_w * 0.7, 14.0)
		var hgt := minf(w * 1.4, b.h * 0.45)
		if w < 5.0 or hgt < 5.0:
			continue
		var y := rng.randf_range(maxf(6.0, hgt / 2.0 + 4.0), maxf(hgt / 2.0 + 6.0, b.h - hgt / 2.0 - 2.0))
		var off := Vector3(n.x * (hx + 0.75), y, n.z * (hz + 0.75))
		var q := QuadMesh.new()
		q.size = Vector2(w, hgt)
		var rot := Vector3(0, atan2(n.x, n.z), 0)
		_deco(A, q, mats[i % mats.size()], b.pos + off, rot)
		_mark(A, b.pos + off, n)
		if holo:
			# light spill onto the street below
			var l := OmniLight3D.new()
			l.light_color = HOLO_COLS[i % HOLO_COLS.size()][0]
			l.light_energy = 1.6
			l.omni_range = 16.0
			l.shadow_enabled = false
			l.position = b.pos + off + n * 4.0 - Vector3(0, hgt * 0.3, 0)
			A.add_child(l)

## Steam drifting out of manholes at street crossings.
static func _steam(A: Node3D, city, rng: RandomNumberGenerator, count: int) -> void:
	var crossings := []
	for x in city.xs:
		for z in city.zs:
			crossings.append(Vector3(x, 0, z))
	crossings.shuffle()
	for i in mini(count, crossings.size()):
		var p: Vector3 = crossings[i] + Vector3(rng.randf_range(-5, 5), 0.2, rng.randf_range(-5, 5))
		_deco(A, MK.cyl(0.7, 0.7, 0.06, 16), MK.metal(Color(0.12, 0.12, 0.13), 0.5), p)
		_emitter(A, "steam", 18, 4.0, "mix", p + Vector3(0, 0.3, 0), 1.0)
		_mark(A, p, Vector3(1, 0, 0))

# ---------------------------------------------------------------- water

## Replace the flat harbour colour with moving, reflective water.
static func _water(A: Node3D) -> void:
	if _water_shader == null:
		_water_shader = load("res://shaders/water.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _water_shader
	m.set_shader_parameter("noise_tex", MK.noise_tex())
	_mark(A, Vector3(0, 0, float(A.get("S")) + 40.0), Vector3(0, 0, -1))
	for mi in _meshes(A):
		var cur: Material = mi.material_override if mi.material_override else mi.get_surface_override_material(0)
		if cur is StandardMaterial3D and (cur as StandardMaterial3D).albedo_color.is_equal_approx(Color(0.08, 0.3, 0.42)):
			mi.material_override = m

static func _meshes(n: Node) -> Array:
	var out := []
	for c in n.get_children():
		if c is MeshInstance3D:
			out.append(c)
		if c.get_child_count() > 0 and not (c is GPUParticles3D):
			out.append_array(_meshes(c))
	return out

# ---------------------------------------------------------------- snow and dust

## A layer of snow on every roof.
static func _snow_caps(A: Node3D, city) -> void:
	var snow := MK.surf(Color(0.93, 0.95, 1.0), {"roughness": 0.75, "variation": 0.15})
	for b in city.blocks:
		if b.type in ["tower", "hall", "vault", "rooftop"] and b.h > 2.0:
			var w: float = b.size.x + 0.9
			var d: float = b.size.y + 0.9
			_deco(A, MK.bevel_box(Vector3(w, 0.45, d), 0.2), snow, b.pos + Vector3(0, b.h + 0.55, 0))

## Gusts of snow or dust that follow the camera.
static func _wind(A: Node3D, kind: String, amount: int, life: float, blend: String) -> void:
	var p := FX.particles(kind, amount, life, blend, FX.tex_soft(), 1.0)
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-80, -10, -80), Vector3(160, 30, 160))
	p.emitting = true
	A.add_child(p)
	A.follow.append({"node": p, "y": 1.5})

## Weathered red boulders strewn around the edge of the map.
static func _boulders(A: Node3D, city, rng: RandomNumberGenerator) -> void:
	var rock := MK.surf(Color(0.55, 0.3, 0.2), {"roughness": 0.95, "variation": 0.5})
	var s: float = city.S
	for i in 40:
		var a := rng.randf() * TAU
		var r := s + rng.randf_range(8.0, 30.0)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		var sz := rng.randf_range(2.5, 7.0)
		var m := MK.sphere(1.0, 8)
		_deco(A, m, rock, p + Vector3(0, sz * 0.3, 0), Vector3(rng.randf() * PI, rng.randf() * PI, 0)).scale = Vector3(sz, sz * rng.randf_range(0.5, 0.8), sz * rng.randf_range(0.7, 1.1))

# ---------------------------------------------------------------- industry

## Glowing molten pools set into the empty lots.
static func _molten(A: Node3D, city, rng: RandomNumberGenerator, count: int) -> void:
	if _lava_shader == null:
		_lava_shader = load("res://shaders/lava.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _lava_shader
	m.set_shader_parameter("noise_tex", MK.noise_tex())
	m.set_shader_parameter("energy", 4.0)
	var lots := _blocks(city, "lot")
	lots.shuffle()
	for i in mini(count, lots.size()):
		var b: Dictionary = lots[i]
		var r := minf(b.size.x, b.size.y) * 0.18
		var p: Vector3 = b.pos + Vector3(b.size.x * 0.25, 0.05, -b.size.y * 0.25)
		_deco(A, MK.cyl(r + 0.8, r + 0.8, 0.12, 24), MK.metal(Color(0.1, 0.09, 0.08), 0.8), p)
		_deco(A, MK.cyl(r, r, 0.14, 24), m, p + Vector3(0, 0.02, 0))
		_mark(A, p, Vector3(1, 0, 0))
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.45, 0.1)
		l.light_energy = 2.5
		l.omni_range = r * 3.0 + 6.0
		l.position = p + Vector3(0, 1.5, 0)
		A.add_child(l)
		_emitter(A, "steam", 10, 4.0, "mix", p + Vector3(0, 0.4, 0))

## Grinder spark showers on the corners of the halls.
static func _sparks(A: Node3D, city, rng: RandomNumberGenerator, count: int) -> void:
	var halls := _blocks(city, "hall")
	halls.append_array(_blocks(city, "tower"))
	halls.shuffle()
	for i in mini(count, halls.size()):
		var b: Dictionary = halls[i]
		var p: Vector3 = b.pos + Vector3(b.size.x / 2.0 + 0.3, minf(b.h * 0.5, 7.0), rng.randf_range(-b.size.y / 3.0, b.size.y / 3.0))
		var e := _emitter(A, "spark_fountain", 90, 1.2, "add", p, 1.6, 3.0)
		_mark(A, p, Vector3(1, 0, 0))
		e.rotation.y = 0.0
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.6, 0.2)
		l.light_energy = 1.4
		l.omni_range = 9.0
		l.position = p
		A.add_child(l)

## Tall brick chimneys on the halls, trailing smoke.
static func _chimneys(A: Node3D, city, rng: RandomNumberGenerator, count: int) -> void:
	var brick := MK.surf(Color(0.45, 0.2, 0.14), {"roughness": 0.9, "variation": 0.4})
	var halls := _blocks(city, "hall")
	halls.shuffle()
	for i in mini(count, halls.size()):
		var b: Dictionary = halls[i]
		var hgt := rng.randf_range(14.0, 22.0)
		var p: Vector3 = b.pos + Vector3(rng.randf_range(-b.size.x / 4, b.size.x / 4), b.h, rng.randf_range(-b.size.y / 4, b.size.y / 4))
		_deco(A, MK.cyl(1.1, 1.6, hgt, 14), brick, p + Vector3(0, hgt / 2.0, 0))
		_deco(A, MK.cyl(1.3, 1.3, 0.8, 14), MK.metal(Color(0.15, 0.14, 0.13)), p + Vector3(0, hgt, 0))
		_mark(A, p + Vector3(0, hgt * 0.6, 0), Vector3(0, 0, 1))
		_emitter(A, "chimney_smoke", 24, 7.0, "mix", p + Vector3(0, hgt + 1.0, 0), 1.0)
