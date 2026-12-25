class_name MK
## Mesh kit: procedural low-poly geometry and the shared PBR materials.

static var _shader: Shader
static var _noise: Texture2D
static var _normal: Texture2D
static var _mat_cache := {}

# Keep scenery shared. Only moving cars and wrecks need writable damage uniforms.
# Imported bodies and wheel meshes use surfaces, procedural parts use overrides.
static func _damage_copy(source: Material, copies: Dictionary) -> ShaderMaterial:
	if not source is ShaderMaterial or source.shader == null:
		return null
	if source.shader != _shader and source.shader != _photo_shader:
		return null
	if not copies.has(source):
		copies[source] = source.duplicate()
	return copies[source]

static func damage_material(mi: MeshInstance3D, copies: Dictionary) -> void:
	if mi.material_override:
		var mat := _damage_copy(mi.material_override, copies)
		if mat:
			mi.material_override = mat
	elif mi.mesh:
		for i in mi.mesh.get_surface_count():
			var mat := _damage_copy(mi.get_active_material(i), copies)
			if mat:
				mi.set_surface_override_material(i, mat)

static func scorch(mi: MeshInstance3D, amount: float) -> void:
	var copies := {}
	damage_material(mi, copies)
	for mat in copies.values():
		if mat.shader == _shader:
			mat.set_shader_parameter("char_amount", amount)

static func noise_tex() -> Texture2D:
	if _noise == null:
		_noise = load("res://textures/noise_rgba.png")
	return _noise

static func normal_tex() -> Texture2D:
	if _normal == null:
		_normal = load("res://textures/noise_normal.png")
	return _normal

## Surface material. opts: albedo2, albedo3, grime, variation, cracks, metallic, roughness, rough_var,
## tex_scale, normal_strength, panel, stripes, stripe_color, edge_wear, emission, emission_energy, clearcoat, world, wet
static func surf(color: Color, opts := {}) -> ShaderMaterial:
	if _shader == null:
		_shader = load("res://shaders/surface.gdshader")
	var key := str(color) + str(opts)
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("noise_tex", noise_tex())
	m.set_shader_parameter("normal_tex", normal_tex())
	m.set_shader_parameter("albedo", color)
	m.set_shader_parameter("albedo2", opts.get("albedo2", Color(0.09, 0.075, 0.06)))
	m.set_shader_parameter("albedo3", opts.get("albedo3", color.darkened(0.3)))
	m.set_shader_parameter("grime", opts.get("grime", 0.35))
	m.set_shader_parameter("variation", opts.get("variation", 0.25))
	m.set_shader_parameter("cracks", opts.get("cracks", 0.0))
	m.set_shader_parameter("metallic", opts.get("metallic", 0.0))
	m.set_shader_parameter("roughness", opts.get("roughness", 0.7))
	m.set_shader_parameter("rough_var", opts.get("rough_var", 0.25))
	m.set_shader_parameter("tex_scale", opts.get("tex_scale", 0.35))
	m.set_shader_parameter("normal_strength", opts.get("normal_strength", 0.5))
	m.set_shader_parameter("panel", opts.get("panel", 0.0))
	m.set_shader_parameter("stripes", opts.get("stripes", 0.0))
	m.set_shader_parameter("stripe_color", opts.get("stripe_color", Color(0.9, 0.7, 0.05)))
	m.set_shader_parameter("edge_wear", opts.get("edge_wear", 0.0))
	m.set_shader_parameter("emission_color", opts.get("emission", Color.BLACK))
	m.set_shader_parameter("emission_energy", opts.get("emission_energy", 0.0))
	m.set_shader_parameter("clearcoat_amt", opts.get("clearcoat", 0.0))
	m.set_shader_parameter("world_space", opts.get("world", false))
	m.set_shader_parameter("wet", opts.get("wet", 0.0))
	_mat_cache[key] = m
	return m

static var _photo_shader: Shader

## Photo-scanned material from assets/textures/<name>_{diff,nor,arm}.jpg (Poly Haven, CC0).
## scale is repeats per metre; tint multiplies the photo colour.
static func photo(name: String, tint := Color.WHITE, scale := 0.25, opts := {}) -> ShaderMaterial:
	if _photo_shader == null:
		_photo_shader = load("res://shaders/photo.gdshader")
	var key := "photo" + name + str(tint) + str(scale) + str(opts)
	if _mat_cache.has(key):
		return _mat_cache[key]
	var base := "res://assets/textures/" + name
	# the desktop app uses full-size photos; browser builds ship the small ones (fast download)
	var diff := base + "_diff.jpg"
	var hd := "res://assets/textures_hd/" + name + "_diff.jpg"
	if not OS.has_feature("web") and ResourceLoader.exists(hd):
		diff = hd
	var m := ShaderMaterial.new()
	m.shader = _photo_shader
	m.set_shader_parameter("albedo_tex", load(diff))
	m.set_shader_parameter("normal_tex", load(base + "_nor.jpg"))
	m.set_shader_parameter("arm_tex", load(base + "_arm.jpg"))
	m.set_shader_parameter("noise_tex", noise_tex())
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("tex_scale", scale)
	m.set_shader_parameter("normal_strength", opts.get("normal_strength", 1.0))
	m.set_shader_parameter("rough_mul", opts.get("rough_mul", 1.0))
	m.set_shader_parameter("metal_mul", opts.get("metal_mul", 1.0))
	m.set_shader_parameter("macro", opts.get("macro", 0.25))
	m.set_shader_parameter("wet", opts.get("wet", 0.0))
	_mat_cache[key] = m
	return m

static func paint(color: Color) -> ShaderMaterial:
	return surf(color, {"metallic": 0.25, "roughness": 0.38, "rough_var": 0.2, "grime": 0.3, "clearcoat": 0.7, "edge_wear": 0.5, "variation": 0.12, "tex_scale": 0.5, "normal_strength": 0.25})

# Automotive topcoat and tinted, opaque cabin glass. Keep scenery materials separate.
static func auto_paint(color: Color) -> ShaderMaterial:
	return surf(color, {"metallic": 0.42, "roughness": 0.265, "rough_var": 0.08,
		"grime": 0.09, "clearcoat": 0.88, "edge_wear": 0.08, "variation": 0.04,
		"tex_scale": 0.5, "normal_strength": 0.045})

static func cabin_glass() -> StandardMaterial3D:
	if not _mat_cache.has("cabin_glass"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("152a3b")
		m.metallic = 0.28
		m.metallic_specular = 0.65
		m.roughness = 0.16
		m.clearcoat_enabled = true
		m.clearcoat = 0.62
		m.clearcoat_roughness = 0.14
		_mat_cache["cabin_glass"] = m
	return _mat_cache["cabin_glass"]

static func metal(color := Color(0.32, 0.31, 0.3), rough := 0.45) -> ShaderMaterial:
	return surf(color, {"metallic": 0.9, "roughness": rough, "grime": 0.4, "edge_wear": 0.35, "variation": 0.2, "tex_scale": 0.6, "normal_strength": 0.4})

static func chrome() -> ShaderMaterial:
	return surf(Color(0.85, 0.85, 0.88), {"metallic": 1.0, "roughness": 0.12, "grime": 0.15, "rough_var": 0.1, "variation": 0.05, "normal_strength": 0.1})

static func rubber() -> ShaderMaterial:
	return surf(Color(0.05, 0.05, 0.05), {"metallic": 0.0, "roughness": 0.92, "grime": 0.45, "albedo2": Color(0.12, 0.1, 0.08), "tex_scale": 1.2, "normal_strength": 1.0})

static func glass() -> StandardMaterial3D:
	if _mat_cache.has("glass"):
		return _mat_cache["glass"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.03, 0.04, 0.05)
	m.metallic = 0.9
	m.roughness = 0.06
	m.clearcoat_enabled = true
	m.clearcoat = 1.0
	_mat_cache["glass"] = m
	return m

static func glow(color: Color, energy := 4.0) -> StandardMaterial3D:
	var key := "glow" + str(color) + str(energy)
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_cache[key] = m
	return m

static func additive(color: Color, energy := 3.0, tex: Texture2D = null) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(color.r * energy, color.g * energy, color.b * energy, color.a)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	if tex:
		m.albedo_texture = tex
	return m

# ---------------------------------------------------------------- geometry

## Convex hull through 8 corners. order: bottom (-x-z, +x-z, +x+z, -x+z), then top in the same order.
static func hull8(c: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector3.ZERO
	for v in c:
		center += v
	center /= 8.0
	var faces := [[0, 1, 2, 3], [4, 7, 6, 5], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]]
	for f in faces:
		_quad(st, c[f[0]], c[f[1]], c[f[2]], c[f[3]], center)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, center: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-10:
		return
	if n.dot((a + b + c) / 3.0 - center) < 0.0:
		var t := b
		b = c
		c = t
		n = -n
	n = n.normalized()
	# Godot's front faces wind clockwise seen from outside, so emit a, c, b: the
	# outward side is then the visible side and generated normals point outward
	for v in [a, c, b]:
		st.set_smooth_group(-1)
		var uv: Vector2
		if absf(n.y) > 0.6:
			uv = Vector2(v.x, v.z)
		elif absf(n.x) > 0.6:
			uv = Vector2(v.z, v.y)
		else:
			uv = Vector2(v.x, v.y)
		st.set_uv(uv * 0.5)
		st.add_vertex(v)

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, center: Vector3) -> void:
	_tri(st, a, b, c, center)
	_tri(st, a, c, d, center)

## Tapered box: bottom size (w,d), top size (tw,td), height h, top offset along z (oz) for slanted cabins.
static func taper(w: float, d: float, tw: float, td: float, h: float, oz := 0.0, ox := 0.0) -> ArrayMesh:
	var hw := w / 2.0
	var hd := d / 2.0
	var tw2 := tw / 2.0
	var td2 := td / 2.0
	var y0 := -h / 2.0
	var y1 := h / 2.0
	return hull8([Vector3(-hw, y0, -hd), Vector3(hw, y0, -hd), Vector3(hw, y0, hd), Vector3(-hw, y0, hd),
		Vector3(-tw2 + ox, y1, -td2 + oz), Vector3(tw2 + ox, y1, -td2 + oz), Vector3(tw2 + ox, y1, td2 + oz), Vector3(-tw2 + ox, y1, td2 + oz)])

## Box with chamfered edges.
static func bevel_box(size: Vector3, r := 0.08) -> ArrayMesh:
	var key := "bb" + str(size) + str(r)
	if _mat_cache.has(key):
		return _mat_cache[key]
	r = minf(r, minf(size.x, minf(size.y, size.z)) * 0.45)
	var a := size / 2.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var C := Vector3.ZERO
	var i := a - Vector3(r, r, r)
	# 6 faces
	for ax in 3:
		for s in [-1.0, 1.0]:
			var pts := []
			for u in [-1.0, 1.0]:
				for v in [-1.0, 1.0]:
					var p := Vector3()
					p[ax] = a[ax] * s
					p[(ax + 1) % 3] = i[(ax + 1) % 3] * u
					p[(ax + 2) % 3] = i[(ax + 2) % 3] * v
					pts.append(p)
			_quad(st, pts[0], pts[1], pts[3], pts[2], C)
	# 12 edges
	for ax in 3:
		var b1 := (ax + 1) % 3
		var b2 := (ax + 2) % 3
		for s1 in [-1.0, 1.0]:
			for s2 in [-1.0, 1.0]:
				var q := []
				for e in [-1.0, 1.0]:
					var p1 := Vector3()
					p1[ax] = i[ax] * e
					p1[b1] = a[b1] * s1
					p1[b2] = i[b2] * s2
					var p2 := Vector3()
					p2[ax] = i[ax] * e
					p2[b1] = i[b1] * s1
					p2[b2] = a[b2] * s2
					q.append(p1)
					q.append(p2)
				_quad(st, q[0], q[2], q[3], q[1], C)
	# 8 corners
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				_tri(st, Vector3(a.x * sx, i.y * sy, i.z * sz), Vector3(i.x * sx, a.y * sy, i.z * sz), Vector3(i.x * sx, i.y * sy, a.z * sz), C)
	st.generate_normals()
	st.generate_tangents()
	var m := st.commit()
	_mat_cache[key] = m
	return m

static func cyl(rt: float, rb: float, h: float, seg := 16) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = rt
	c.bottom_radius = rb
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c

static func sphere(r: float, seg := 16) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = seg / 2
	return s

static func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b

## Add a mesh instance to parent.
static func add(parent: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE, shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func bb(parent: Node3D, size: Vector3, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, r := 0.08) -> MeshInstance3D:
	return add(parent, bevel_box(size, r), mat, pos, rot)

## Horizontal cylinder along X (for wheels, tanks along x) -> rot z 90
static func hcyl(parent: Node3D, r: float, len: float, mat: Material, pos: Vector3, along := "x", seg := 18) -> MeshInstance3D:
	var rot := Vector3(0, 0, PI / 2) if along == "x" else Vector3(PI / 2, 0, 0)
	return add(parent, cyl(r, r, len, seg), mat, pos, rot)

static func torus(inner: float, outer: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 24
	t.ring_segments = 8
	return t
