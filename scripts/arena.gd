class_name Arena
extends Node3D
## Builds an arena from Data.LEVELS: lighting, sky, fog, ground, walls, stands, ramps, hazards, props, pickups.

var L: Dictionary
var S := 110.0
var theme: Dictionary
var env: Environment
var sun: DirectionalLight3D
var sky_mat: ShaderMaterial
var props: Array[Prop] = []
var pads: Array = []          # {pos, type, node, t (respawn), item}
var zones: Array = []         # {t, x, z, r | hw, hd}
var balls: Array = []         # {body, x, z, ax, amp, w, ph}
var weather: GPUParticles3D
var spawn_points: Array[Vector3] = []
var spawn_heads: Array[float] = []
var flood_lights: Array[SpotLight3D] = []
var district                  # District (ring around a coliseum) or City (whole-city map)
var S_in := 110.0             # half-size of the central coliseum (equals S on boss arenas)
var secret_found := false
var _nav_edges: Array = []
var _storm_t := 4.0
var _time := 0.0
var follow: Array = []        # {node, y}: effects that stay around the camera (blowing snow, dust)

## Colour grade per arena: [shadow tint, highlight tint, saturation, contrast].
const GRADE := {
	"downtown": [Color(0.0, 0.01, 0.03), Color(1.0, 0.98, 0.93), 1.08, 1.06],
	"docks": [Color(0.0, 0.03, 0.05), Color(1.0, 0.99, 0.95), 1.05, 1.06],
	"frostpeak": [Color(0.01, 0.03, 0.07), Color(0.96, 0.99, 1.0), 0.95, 1.04],
	"dustwater": [Color(0.05, 0.02, 0.0), Color(1.0, 0.95, 0.84), 1.05, 1.08],
	"neon": [Color(0.03, 0.0, 0.06), Color(0.95, 0.98, 1.0), 1.2, 1.12],
	"ironworks": [Color(0.06, 0.02, 0.0), Color(1.0, 0.93, 0.82), 1.08, 1.1],
	"furnace": [Color(0.07, 0.02, 0.0), Color(1.0, 0.92, 0.8), 1.1, 1.12],
	"throne": [Color(0.03, 0.0, 0.05), Color(0.98, 0.95, 1.0), 1.0, 1.15],
}
var level_key := ""

func build(level_key: String) -> void:
	self.level_key = level_key
	L = Data.level(level_key)
	S = L.S
	S_in = L.get("S_in", S)
	theme = L.theme
	if L.has("city"):
		_environment()
		_ground()
		district = City.new()
		district.build(self, S, level_key, L.city)
		_weather()
		ArenaLook.decorate(self, level_key, district)
		spawn_points = district.spawns
		spawn_heads = district.spawn_heads
		S_in = 0.0
		_batch_statics()
		return
	_environment()
	_ground()
	_walls()
	_stands()
	for p in L.plateaus:
		_plateau(p)
	for k in L.kickers:
		_kicker(k)
	for p in L.pillars:
		_pillar(p[0], p[1], p[2])
	for z in L.zones:
		_zone(z)
	for b in L.barrels:
		_prop("barrel", Vector3(b[0], 0, b[1]))
	for d in L.dest:
		var pr := _prop(d.t, Vector3(d.x, 0, d.z))
		if d.get("rot", 0):
			pr.rotation.y = PI / 2
		elif d.t == "container" or d.t == "billboard":
			pr.rotation.y = 0.0 if absf(d.x) > absf(d.z) else PI / 2
	for p in L.pads:
		_pad(Vector3(p[0], 0, p[1]), p[2])
	for l in L.lights:
		var o := OmniLight3D.new()
		o.position = Vector3(l[0], l[1], l[2])
		o.light_color = l[3]
		o.light_energy = l[4]
		o.omni_range = l[5]
		o.omni_attenuation = 1.4
		o.light_volumetric_fog_energy = 1.5
		add_child(o)
	if L.has("balls"):
		for b in L.balls:
			_wrecking_ball(b)
	_weather()
	if L.has("S_in"):
		district = District.new()
		district.build(self, S_in, S, level_key)
	# spawn ring: keep only points with clear space around them and a clear run ahead
	var obstacles: Array = []
	for p in L.pillars:
		obstacles.append([Vector2(p[0], p[1]), p[2] + 4.5])
	for b in L.barrels:
		obstacles.append([Vector2(b[0], b[1]), 4.0])
	for d in L.dest:
		obstacles.append([Vector2(d.x, d.z), 7.0])
	for k in L.kickers:
		obstacles.append([Vector2(k.x, k.z), 7.0])
	for z in L.zones:
		obstacles.append([Vector2(z.x, z.z), (z.r if z.has("r") else maxf(z.hw, 3.0)) + 3.0])
	var cands: Array = []
	for ring in [0.62, 0.48, 0.75]:
		for i in 24:
			var a := TAU * i / 24.0 + 0.13
			cands.append(Vector2(sin(a), cos(a)) * S_in * ring)
	for c in cands:
		var ok := true
		for o in obstacles:
			if c.distance_to(o[0]) < o[1]:
				ok = false
				break
		for pl in L.plateaus:
			if absf(c.x - pl.x) < pl.hw + pl.m + 3.0 and absf(c.y - pl.z) < pl.hd + pl.m + 3.0:
				ok = false
		if L.has("balls"):
			for b in L.balls:
				if absf(c.x - b.x) < (b.amp + 8.0 if b.ax == "x" else 8.0) and absf(c.y - b.z) < (b.amp + 8.0 if b.ax == "z" else 8.0):
					ok = false
		if not ok:
			continue
		# heading: toward the centre, nudged away from anything in the way
		var h := atan2(-c.x, -c.y)
		for tries in 6:
			var fwd := Vector2(sin(h), cos(h))
			var blocked := false
			for o in obstacles:
				var rel: Vector2 = o[0] - c
				var along := rel.dot(fwd)
				if along > 0.0 and along < 30.0 and absf(rel.cross(fwd)) < o[1] - 1.5:
					blocked = true
			if not blocked:
				break
			h += 0.45 * (1 if tries % 2 == 0 else -2)
		spawn_points.append(Vector3(c.x, 0, c.y))
		spawn_heads.append(h)
	if spawn_points.size() < 8:
		for i in 8:
			var a := TAU * i / 8.0
			spawn_points.append(Vector3(sin(a), 0, cos(a)) * S_in * 0.6)
			spawn_heads.append(a + PI)
	_batch_statics()
	if OS.has_environment("MM_NOLIGHTS"):
		for o in find_children("*", "OmniLight3D", true, false):
			o.queue_free()
	if OS.has_environment("MM_NOGLOW"):
		env.glow_enabled = false
		env.adjustment_enabled = false
	if OS.has_environment("MM_NOFOG"):
		env.fog_enabled = false
		env.volumetric_fog_enabled = false

## Merge every static, script-free mesh in the arena into one mesh per material and
## 64 m grid cell. Cuts thousands of draw calls to a few hundred; collision is untouched.
func _batch_statics() -> void:
	var groups := {}
	var stack: Array[Node] = get_children()
	var inv := global_transform.affine_inverse()
	while stack.size() > 0:
		var nd: Node = stack.pop_back()
		if nd.get_script() != null or nd.has_meta("dyn"):
			continue
		var cls := nd.get_class()
		if cls == "Node3D" or cls == "StaticBody3D":
			stack.append_array(nd.get_children())
			continue
		if cls != "MeshInstance3D":
			continue
		var mi := nd as MeshInstance3D
		if mi.mesh == null or not mi.visible or mi.get_child_count() > 0 or mi.transparency > 0.0:
			continue
		var xf := inv * mi.global_transform
		var cell := Vector2i(floori(xf.origin.x / 64.0), floori(xf.origin.z / 64.0))
		for si in mi.mesh.get_surface_count():
			var mat: Material = mi.material_override
			if mat == null:
				mat = mi.get_surface_override_material(si)
			if mat == null:
				mat = mi.mesh.surface_get_material(si)
			if mat == null or (mat is BaseMaterial3D and (mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED):
				continue
			var key := "%d|%d|%d|%d" % [mat.get_instance_id(), mi.cast_shadow, cell.x, cell.y]
			if not groups.has(key):
				groups[key] = {"mat": mat, "shadow": mi.cast_shadow, "parts": []}
			groups[key].parts.append([mi.mesh, si, xf])
		if mi.mesh.get_surface_count() > 0:
			mi.queue_free()
	for key in groups:
		var g: Dictionary = groups[key]
		var st := SurfaceTool.new()
		for part in g.parts:
			st.append_from(part[0], part[1], part[2])
		var out := MeshInstance3D.new()
		out.mesh = st.commit()
		out.material_override = g.mat
		out.cast_shadow = g.shadow
		add_child(out)

func ground_height(x: float, z: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 40, z), Vector3(x, -5, z), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else 0.0

# ---------------------------------------------------------------- lighting

var compat := RenderingServer.get_current_rendering_method() == "gl_compatibility"

func _environment() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	sky_mat.set_shader_parameter("top", theme.sky_top)
	sky_mat.set_shader_parameter("horizon", theme.sky_hor)
	sky_mat.set_shader_parameter("ground", theme.ground_hor)
	sky_mat.set_shader_parameter("sun_color", theme.sun)
	sky_mat.set_shader_parameter("clouds", theme.clouds)
	sky_mat.set_shader_parameter("noise_tex", MK.noise_tex())
	sky.sky_material = sky_mat
	# browsers light from a fixed colour (match.gd _lighten_arena), so the sky only needs a token map
	sky.radiance_size = Sky.RADIANCE_SIZE_32 if Game.lite() else Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = theme.ambient
	env.ambient_light_sky_contribution = 0.45
	env.ambient_light_energy = 1.5
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = theme.exposure * 1.25
	env.tonemap_white = 6.0
	if compat:
		# the Compatibility renderer (web, phones) lights in low dynamic range: tone it down
		env.tonemap_exposure *= float(OS.get_environment("MM_CEXP")) if OS.get_environment("MM_CEXP") != "" else 0.55
		env.ambient_light_energy = 0.9
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_strength = 1.0
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.set_glow_level(0, 0.0)
	env.set_glow_level(1, 1.0)
	env.set_glow_level(2, 1.0)
	env.set_glow_level(3, 0.8)
	env.set_glow_level(4, 0.6)
	env.set_glow_level(5, 0.4)
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = theme.fog
	env.fog_density = theme.fog_d * 0.6
	env.fog_sky_affect = 0.35
	env.fog_aerial_perspective = 0.3
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.1
	if GRADE.has(level_key):
		# split-tone: tinted shadows and highlights give each arena its own mood
		var g: Array = GRADE[level_key]
		var gr := Gradient.new()
		gr.set_color(0, g[0])
		gr.set_color(1, g[1])
		var gt := GradientTexture1D.new()
		gt.gradient = gr
		gt.width = 256
		env.adjustment_color_correction = gt
		env.adjustment_saturation = g[2]
		env.adjustment_contrast = g[3]
	_apply_quality()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_color = theme.sun
	sun.light_energy = theme.sun_e * 1.35
	var r: Vector3 = theme.sun_rot
	sun.rotation_degrees = r
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 150.0
	if OS.has_feature("web") and Game.settings.gfx == "low":
		# browsers: one shadow split over a shorter range
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 80.0
	sun.shadow_blur = 1.5
	sun.shadow_bias = 0.04
	sun.light_volumetric_fog_energy = 0.6
	add_child(sun)
	# floodlight towers in the corners
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			if not L.has("city"):
				_flood_tower(Vector3(sx * (S + 10), 0, sz * (S + 10)))

func _apply_quality() -> void:
	var q: String = Game.settings.gfx
	env.ssao_enabled = q != "low"
	env.ssao_radius = 1.5
	env.ssao_intensity = 2.2
	env.ssao_power = 1.6
	env.ssil_enabled = false
	# screen-space reflections: cars and lights mirrored in wet streets and glass
	env.ssr_enabled = q != "low"
	env.ssr_max_steps = 48 if Game.hq() else 24
	env.ssr_fade_in = 0.15
	env.ssr_fade_out = 2.0
	env.ssr_depth_tolerance = 0.3
	env.volumetric_fog_enabled = Game.hq()
	env.volumetric_fog_density = 0.005 if Game.hq() else 0.0035
	env.volumetric_fog_albedo = theme.fog.lightened(0.4)
	env.volumetric_fog_emission = theme.fog * 0.02
	env.volumetric_fog_anisotropy = 0.5
	env.volumetric_fog_length = 120.0
	env.volumetric_fog_detail_spread = 2.0
	env.volumetric_fog_sky_affect = 0.0
	env.volumetric_fog_ambient_inject = 0.1
	env.sdfgi_enabled = false
	RenderingServer.directional_shadow_atlas_set_size(4096 if Game.hq() else (1024 if OS.has_feature("web") and q == "low" else 2048), true)
	# test hook: MM_OFF=ssr,ssao,fog,glow,shadow turns single effects off to measure their cost
	var off := OS.get_environment("MM_OFF").split(",")
	if "ssr" in off: env.ssr_enabled = false
	if "ssao" in off: env.ssao_enabled = false
	if "fog" in off: env.volumetric_fog_enabled = false
	if "glow" in off: env.glow_enabled = false
	if OS.has_environment("MM_NOGLOW"):
		env.glow_enabled = false
		env.adjustment_enabled = false
	if OS.has_environment("MM_NOFOG"):
		env.volumetric_fog_enabled = false
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_LOW, true, 0.5, 2, 50, 300)

func _flood_tower(p: Vector3) -> void:
	var t := Node3D.new()
	t.position = p
	add_child(t)
	var mm := MK.metal(Color(0.2, 0.2, 0.22), 0.6)
	MK.add(t, MK.cyl(0.6, 0.9, 30.0, 10), mm, Vector3(0, 15, 0))
	MK.bb(t, Vector3(7, 3.5, 1.0), mm, Vector3(0, 31, 0))
	for i in 3:
		for j in 2:
			MK.add(t, MK.cyl(0.5, 0.5, 0.2, 12), MK.glow(Color(1, 0.95, 0.85), 12.0), Vector3(-2.2 + i * 2.2, 30.2 + j * 1.6, 0.55), Vector3(PI / 2, 0, 0))
	t.look_at(Vector3(0, 0, 0) * 1.0 + Vector3(0, 0, 0), Vector3.UP)
	t.rotation.x = 0.0
	t.rotate_y(PI)
	var sl := SpotLight3D.new()
	sl.position = Vector3(0, 31, 1.5)
	add_child(sl)
	sl.global_position = p + Vector3(0, 31, 0)
	sl.look_at(Vector3(p.x * 0.15, 0, p.z * 0.15), Vector3.UP)
	sl.light_color = Color(1, 0.94, 0.85).lerp(theme.sun, 0.25)
	sl.light_energy = 9.0
	sl.spot_range = S * 2.4
	sl.spot_angle = 30.0
	sl.spot_attenuation = 0.6
	sl.light_volumetric_fog_energy = 2.5
	sl.shadow_enabled = Game.hq()
	flood_lights.append(sl)

# ---------------------------------------------------------------- terrain

func _ground_mat() -> Material:
	if L.has("city") and L.city.has("ground_tex"):
		return MK.photo(L.city.ground_tex, L.city.get("ground_tint", Color.WHITE), L.city.get("ground_scale", 0.12), {"macro": 0.35, "wet": 0.8 if theme.weather == "rain" else 0.0})
	var g: String = theme.ground
	match g:
		"dirt":
			return MK.surf(Color(0.3, 0.24, 0.18), {"albedo2": Color(0.1, 0.07, 0.05), "albedo3": Color(0.38, 0.26, 0.16), "grime": 0.55, "variation": 0.6, "cracks": 0.7, "roughness": 0.92, "tex_scale": 0.06, "normal_strength": 1.2, "world": true})
		"snow":
			return MK.surf(Color(0.82, 0.86, 0.92), {"albedo2": Color(0.3, 0.34, 0.4), "albedo3": Color(0.55, 0.62, 0.7), "grime": 0.45, "variation": 0.6, "cracks": 0.3, "roughness": 0.55, "rough_var": 0.5, "tex_scale": 0.06, "normal_strength": 0.8, "world": true})
		"scorch":
			return MK.surf(Color(0.17, 0.11, 0.08), {"albedo2": Color(0.04, 0.03, 0.02), "albedo3": Color(0.35, 0.12, 0.04), "grime": 0.6, "variation": 0.7, "cracks": 1.0, "roughness": 0.85, "tex_scale": 0.06, "normal_strength": 1.4, "world": true})
		"asphalt_dry":
			return MK.surf(Color(0.2, 0.2, 0.21), {"albedo2": Color(0.08, 0.08, 0.085), "albedo3": Color(0.27, 0.27, 0.28), "grime": 0.35, "variation": 0.3, "cracks": 0.35, "roughness": 0.85, "rough_var": 0.2, "tex_scale": 0.08, "normal_strength": 0.6, "world": true})
		"asphalt":
			return MK.surf(Color(0.11, 0.11, 0.13), {"albedo2": Color(0.03, 0.03, 0.04), "albedo3": Color(0.18, 0.18, 0.2), "grime": 0.5, "variation": 0.4, "cracks": 0.6, "roughness": 0.6, "rough_var": 0.6, "wet": 1.0, "tex_scale": 0.07, "normal_strength": 0.9, "world": true})
		"steel":
			return MK.surf(Color(0.28, 0.27, 0.26), {"albedo2": Color(0.12, 0.06, 0.03), "albedo3": Color(0.36, 0.22, 0.12), "grime": 0.55, "variation": 0.45, "metallic": 0.7, "roughness": 0.55, "panel": 4.0, "tex_scale": 0.08, "normal_strength": 0.9, "world": true, "edge_wear": 0.3})
		"marble":
			return MK.surf(Color(0.16, 0.13, 0.18), {"albedo2": Color(0.05, 0.04, 0.06), "albedo3": Color(0.26, 0.22, 0.3), "grime": 0.3, "variation": 0.35, "cracks": 0.5, "roughness": 0.2, "rough_var": 0.3, "panel": 6.0, "tex_scale": 0.05, "normal_strength": 0.4, "world": true, "wet": 0.7})
	return MK.surf(Color(0.3, 0.3, 0.3), {"world": true})

func _ground() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	add_child(body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(S * 2 + 120, 2, S * 2 + 120)
	cs.shape = bs
	cs.position = Vector3(0, -1, 0)
	body.add_child(cs)
	var pm := PlaneMesh.new()
	pm.size = Vector2(S * 2 + 100, S * 2 + 100)
	pm.subdivide_depth = 8
	pm.subdivide_width = 8
	var mi := MK.add(body, pm, _ground_mat())
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if L.has("city"):
		return
	# painted arena markings
	var lm := MK.surf(Color(0.75, 0.6, 0.1) if not theme.neon else Color(0.9, 0.9, 0.95), {"grime": 0.8, "variation": 0.5, "roughness": 0.8, "tex_scale": 0.1, "world": true, "albedo2": Color(0.2, 0.18, 0.15)})
	var Sm: float = L.get("S_in", S)
	var ring := MK.add(self, MK.torus(Sm * 0.42, Sm * 0.43), lm, Vector3(0, 0.02, 0), Vector3.ZERO, Vector3(1, 0.002, 1), false)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 4:
		var a := i * PI / 2
		MK.add(self, MK.box(Vector3(1.0, 0.02, Sm * 0.35)), lm, Vector3(sin(a) * Sm * 0.62, 0.02, cos(a) * Sm * 0.62), Vector3(0, a, 0), Vector3.ONE, false)

func _static_mesh(mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO, convex := true) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.position = pos
	b.rotation = rot
	add_child(b)
	MK.add(b, mesh, mat)
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_convex_shape() if convex else mesh.create_trimesh_shape()
	b.add_child(cs)
	return b

func _deck_mat() -> Material:
	match theme.ground:
		"snow":
			return MK.surf(Color(0.4, 0.42, 0.45), {"metallic": 0.5, "roughness": 0.6, "panel": 2.0, "grime": 0.4, "edge_wear": 0.4, "world": true, "tex_scale": 0.15})
		"asphalt":
			return MK.surf(Color(0.2, 0.2, 0.24), {"roughness": 0.5, "panel": 3.0, "grime": 0.5, "world": true, "wet": 0.8, "tex_scale": 0.15})
		"marble":
			return MK.surf(Color(0.22, 0.17, 0.25), {"roughness": 0.25, "panel": 3.0, "variation": 0.7, "world": true, "tex_scale": 0.1})
	return MK.surf(Color(0.36, 0.33, 0.3), {"roughness": 0.8, "panel": 2.5, "grime": 0.6, "cracks": 0.5, "variation": 0.4, "world": true, "tex_scale": 0.12, "edge_wear": 0.2})

func _plateau(p: Dictionary) -> void:
	var hw: float = p.hw
	var hd: float = p.hd
	var h: float = p.h
	var m: float = p.m
	var x: float = p.x
	var z: float = p.z
	var mat := _deck_mat()
	_static_mesh(MK.bevel_box(Vector3(hw * 2, h, hd * 2), 0.15), mat, Vector3(x, h / 2, z), Vector3.ZERO)
	var stripe := MK.surf(Color(0.85, 0.65, 0.05), {"stripes": 1.2, "stripe_color": Color(0.05, 0.05, 0.05), "grime": 0.6, "roughness": 0.6, "world": true})
	# ramps on the four sides (wedges), slightly narrower than the deck
	var sides := [[Vector3(0, 0, hd + m / 2), 0.0, hw * 2 * 0.7], [Vector3(0, 0, -hd - m / 2), PI, hw * 2 * 0.7],
		[Vector3(hw + m / 2, 0, 0), PI / 2, hd * 2 * 0.7], [Vector3(-hw - m / 2, 0, 0), -PI / 2, hd * 2 * 0.7]]
	for s in sides:
		var w: float = minf(s[2], 16.0)
		var wedge := MK.hull8([Vector3(-w / 2, 0, -m / 2), Vector3(w / 2, 0, -m / 2), Vector3(w / 2, 0, m / 2), Vector3(-w / 2, 0, m / 2),
			Vector3(-w / 2, h, -m / 2), Vector3(w / 2, h, -m / 2), Vector3(w / 2, 0.02, m / 2), Vector3(-w / 2, 0.02, m / 2)])
		_static_mesh(wedge, mat, Vector3(x, 0, z) + s[0], Vector3(0, s[1], 0))
		for side in [-1, 1]:
			var rail := MK.add(self, MK.box(Vector3(0.3, 0.3, m)), stripe, Vector3(x, 0, z) + s[0] + Vector3(0, h / 2, 0).rotated(Vector3.UP, s[1]) + Vector3(side * (w / 2 + 0.15), 0, 0).rotated(Vector3.UP, s[1]), Vector3(atan2(h, m), s[1], 0))
	# deck edge lights
	for c in [Vector3(-hw, h + 0.05, -hd), Vector3(hw, h + 0.05, -hd), Vector3(hw, h + 0.05, hd), Vector3(-hw, h + 0.05, hd)]:
		MK.add(self, MK.cyl(0.25, 0.3, 0.3, 8), MK.glow(Color(1, 0.6, 0.2), 6.0), Vector3(x, 0, z) + c, Vector3.ZERO, Vector3.ONE, false)

func _kicker(k: Dictionary) -> void:
	var w := 7.0
	var len := 9.0
	var h := 2.4
	var wedge := MK.hull8([Vector3(-w / 2, 0, -len / 2), Vector3(w / 2, 0, -len / 2), Vector3(w / 2, 0, len / 2), Vector3(-w / 2, 0, len / 2),
		Vector3(-w / 2, 0.02, -len / 2), Vector3(w / 2, 0.02, -len / 2), Vector3(w / 2, h, len / 2), Vector3(-w / 2, h, len / 2)])
	var mat := MK.surf(Color(0.4, 0.38, 0.35), {"metallic": 0.8, "roughness": 0.45, "panel": 1.0, "grime": 0.5, "edge_wear": 0.6, "tex_scale": 0.3})
	var b := _static_mesh(wedge, mat, Vector3(k.x, 0, k.z), Vector3(0, k.a, 0))
	MK.add(b, MK.box(Vector3(w, 0.06, 0.5)), MK.glow(Color(1, 0.55, 0.1), 5.0), Vector3(0, h + 0.02, len / 2 - 0.25), Vector3.ZERO, Vector3.ONE, false)
	MK.add(b, MK.box(Vector3(0.12, 0.04, len * 0.9)), MK.glow(Color(1, 0.55, 0.1), 3.0), Vector3(-w / 2 + 0.3, h / 2 + 0.1, 0), Vector3(-atan2(h, len), 0, 0), Vector3.ONE, false)
	MK.add(b, MK.box(Vector3(0.12, 0.04, len * 0.9)), MK.glow(Color(1, 0.55, 0.1), 3.0), Vector3(w / 2 - 0.3, h / 2 + 0.1, 0), Vector3(-atan2(h, len), 0, 0), Vector3.ONE, false)

func _pillar(x: float, z: float, r: float) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.position = Vector3(x, 0, z)
	add_child(b)
	var h := 11.0
	var mat := MK.surf(Color(0.42, 0.4, 0.38), {"roughness": 0.85, "cracks": 0.6, "grime": 0.55, "variation": 0.4, "world": true, "tex_scale": 0.15, "normal_strength": 1.0})
	if theme.ground == "marble":
		mat = MK.surf(Color(0.2, 0.15, 0.24), {"roughness": 0.25, "variation": 0.8, "cracks": 0.3, "world": true, "tex_scale": 0.12})
	elif theme.ground == "steel" or theme.ground == "asphalt":
		mat = MK.metal(Color(0.3, 0.3, 0.32), 0.5)
	MK.add(b, MK.cyl(r, r * 1.08, h, 20), mat, Vector3(0, h / 2, 0))
	MK.add(b, MK.cyl(r * 1.15, r * 1.25, 1.2, 20), MK.metal(Color(0.25, 0.24, 0.22), 0.5), Vector3(0, 0.6, 0))
	MK.add(b, MK.cyl(r * 1.12, r * 1.12, 0.5, 20), MK.surf(Color(0.85, 0.65, 0.05), {"stripes": 0.8, "stripe_color": Color(0.05, 0.05, 0.05), "roughness": 0.6, "grime": 0.5}), Vector3(0, 2.4, 0))
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = r * 1.05
	c.height = h
	cs.shape = c
	cs.position = Vector3(0, h / 2, 0)
	b.add_child(cs)
	if theme.neon:
		MK.add(b, MK.cyl(r * 1.02, r * 1.02, 0.25, 20), MK.glow([Color(1, 0.15, 0.8), Color(0.1, 0.9, 1.0)].pick_random(), 6.0), Vector3(0, 6.0, 0), Vector3.ZERO, Vector3.ONE, false)

func _zone(z: Dictionary) -> void:
	zones.append(z)
	var pos := Vector3(z.x, 0.04, z.z)
	var circle: bool = z.has("r")
	var mesh: Mesh
	if circle:
		mesh = MK.cyl(z.r, z.r, 0.06, 40)
	else:
		mesh = MK.box(Vector3(z.hw * 2, 0.06, z.hd * 2))
	match z.t:
		"lava":
			var lm := ShaderMaterial.new()
			lm.shader = load("res://shaders/lava.gdshader")
			lm.set_shader_parameter("noise_tex", MK.noise_tex())
			var mi := MK.add(self, mesh, lm, pos)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# rim
			var rim := MK.surf(Color(0.12, 0.08, 0.06), {"roughness": 0.9, "cracks": 1.0, "grime": 0.7, "world": true, "tex_scale": 0.2, "emission": Color(1, 0.3, 0.05), "emission_energy": 0.15})
			if circle:
				MK.add(self, MK.torus(z.r - 0.4, z.r + 1.2), rim, Vector3(z.x, 0.05, z.z), Vector3.ZERO, Vector3(1, 0.5, 1))
			else:
				for s in [-1, 1]:
					MK.add(self, MK.box(Vector3(z.hw * 2 + 1.5, 0.5, 0.8)), rim, Vector3(z.x, 0.2, z.z + s * (z.hd + 0.3)))
			var l := OmniLight3D.new()
			l.position = Vector3(z.x, 2.5, z.z)
			l.light_color = Color(1, 0.4, 0.08)
			l.light_energy = 4.0
			l.omni_range = (z.r if circle else maxf(z.hw, z.hd)) * 1.6 + 6
			l.light_volumetric_fog_energy = 2.0
			add_child(l)
			var fl := FX.flames(1.4)
			fl.amount = 20
			(fl.process_material as ParticleProcessMaterial)
			fl.position = Vector3(z.x, 0.5, z.z)
			fl.emitting = true
			add_child(fl)
		"ice":
			var im := MK.surf(Color(0.55, 0.72, 0.85), {"roughness": 0.06, "rough_var": 0.1, "metallic": 0.1, "cracks": 0.8, "variation": 0.5, "grime": 0.1, "world": true, "tex_scale": 0.05, "albedo3": Color(0.85, 0.95, 1.0), "normal_strength": 0.3})
			var mi := MK.add(self, mesh, im, pos)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		"cold":
			var cm := MK.surf(Color(0.85, 0.95, 1.0), {"roughness": 0.3, "grime": 0.0, "variation": 0.6, "emission": Color(0.3, 0.6, 1.0), "emission_energy": 0.4, "world": true, "tex_scale": 0.2})
			MK.add(self, mesh, cm, pos)
			var fv := FogVolume.new()
			fv.size = Vector3(z.r * 2.2, 5, z.r * 2.2)
			fv.position = Vector3(z.x, 2.0, z.z)
			fv.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
			var fm := FogMaterial.new()
			fm.density = 0.6
			fm.albedo = Color(0.7, 0.85, 1.0)
			fm.emission = Color(0.1, 0.25, 0.4)
			fv.material = fm
			add_child(fv)
		"shock":
			var sm := MK.surf(Color(0.15, 0.15, 0.18), {"metallic": 0.9, "roughness": 0.3, "panel": 1.0})
			MK.add(self, mesh, sm, pos)
			var gl := MK.glow(Color(0.1, 0.9, 1.0), 6.0)
			if circle:
				MK.add(self, MK.torus(z.r - 0.3, z.r), gl, Vector3(z.x, 0.1, z.z), Vector3.ZERO, Vector3(1, 0.3, 1), false)
			else:
				for s in [-1, 1]:
					MK.add(self, MK.box(Vector3(0.25, 0.2, z.hd * 2)), gl, Vector3(z.x + s * (z.hw - 0.4), 0.12, z.z), Vector3.ZERO, Vector3.ONE, false)
			var l := OmniLight3D.new()
			l.position = Vector3(z.x, 2.0, z.z)
			l.light_color = Color(0.2, 0.85, 1.0)
			l.light_energy = 3.0
			l.omni_range = 14.0
			add_child(l)

func in_zone(p: Vector3) -> String:
	for z in zones:
		if z.has("r"):
			if Vector2(p.x - z.x, p.z - z.z).length() < z.r:
				return z.t
		elif absf(p.x - z.x) < z.hw and absf(p.z - z.z) < z.hd:
			return z.t
	return ""

func _prop(k: String, pos: Vector3) -> Prop:
	var pr := Prop.new()
	pr.position = pos
	add_child(pr)
	pr.setup(k, theme)
	props.append(pr)
	return pr

# ---------------------------------------------------------------- pickups

func _pad(pos: Vector3, type: String) -> void:
	if type == "turbo":
		# turbo pickups were removed (turbo refills from driving and drifting); the spot
		# holds a weapon instead, picked from the position so every match lays out the same
		var alt := ["homing", "fire", "napalm", "ricochet", "health"]
		type = alt[absi(int(pos.x * 7.0 + pos.z * 13.0)) % alt.size()]
	var n := Node3D.new()
	n.position = pos
	add_child(n)
	var col: Color = Data.WEAPONS[type].color if Data.WEAPONS.has(type) else (Color(0.2, 1.0, 0.4) if type == "health" else Color(0.3, 0.6, 1.0))
	MK.add(n, MK.cyl(2.2, 2.5, 0.25, 32), MK.metal(Color(0.15, 0.15, 0.17), 0.4), Vector3(0, 0.12, 0))
	MK.add(n, MK.torus(1.8, 2.05), MK.glow(col, 5.0), Vector3(0, 0.26, 0), Vector3.ZERO, Vector3(1, 0.4, 1), false)
	var item := Node3D.new()
	item.set_meta("dyn", true)
	item.position = Vector3(0, 1.6, 0)
	n.add_child(item)
	_pickup_icon(item, type, col)
	item.scale = Vector3.ONE * 1.5
	# what it is, readable from down the street, and a light beam to spot it from afar
	var tag := pickup_label(type, col)
	tag.position = Vector3(0, 1.9, 0)
	item.add_child(tag)
	var spr := pickup_sprite(type, self)
	spr.position = Vector3(0, 3.1, 0)
	item.add_child(spr)
	var beam := MeshInstance3D.new()
	beam.mesh = MK.cyl(0.35, 0.9, 16.0, 10)
	beam.material_override = MK.additive(col, 0.35)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position = Vector3(0, 6.5, 0)
	item.add_child(beam)
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = 1.6
	l.omni_range = 7.0
	l.position = Vector3(0, 1.4, 0)
	n.add_child(l)
	pads.append({"pos": pos, "type": type, "node": n, "item": item, "light": l, "t": 0.0, "col": col})

const PICKUP_NAMES := {"health": "HEALTH", "turbo": "TURBO"}

static func pickup_name(type: String) -> String:
	if PICKUP_NAMES.has(type):
		return PICKUP_NAMES[type]
	return Data.WEAPONS[type].name if Data.WEAPONS.has(type) else type.to_upper()

## The item's picture, floating over the pickup and always facing the camera.
static func pickup_sprite(type: String, host: Node) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = ItemIcon.texture(type, host)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.pixel_size = 0.012
	s.shaded = false
	s.no_depth_test = false
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	return s

## Floating name over a pickup: always faces the camera, readable at about 60 m.
static func pickup_label(type: String, col: Color) -> Label3D:
	var t := Label3D.new()
	t.font = UI.title_font()
	t.text = pickup_name(type)
	t.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	t.font_size = 64
	t.outline_size = 16
	t.pixel_size = 0.011
	t.modulate = col.lightened(0.35)
	t.outline_modulate = Color(0, 0, 0, 0.85)
	t.fixed_size = false
	return t

func _pickup_icon(item: Node3D, type: String, col: Color) -> void:
	var gm := MK.glow(col, 3.0)
	match type:
		"health":
			MK.bb(item, Vector3(1.4, 0.45, 0.45), MK.glow(Color(0.2, 1.0, 0.4), 3.5), Vector3.ZERO, Vector3.ZERO, 0.08)
			MK.bb(item, Vector3(0.45, 1.4, 0.45), MK.glow(Color(0.2, 1.0, 0.4), 3.5), Vector3.ZERO, Vector3.ZERO, 0.08)
		"turbo":
			MK.add(item, MK.cyl(0.0, 0.6, 1.0, 3), MK.glow(Color(0.3, 0.6, 1.0), 4.0), Vector3(0, 0.3, 0))
			MK.add(item, MK.cyl(0.0, 0.6, 1.0, 3), MK.glow(Color(0.3, 0.6, 1.0), 4.0), Vector3(0, -0.4, 0))
		"mines":
			MK.add(item, MK.cyl(0.7, 0.8, 0.3, 14), MK.metal(Color(0.2, 0.2, 0.2)))
			MK.add(item, MK.sphere(0.2, 8), gm, Vector3(0, 0.25, 0))
		"napalm":
			MK.add(item, MK.cyl(0.45, 0.45, 1.1, 14), MK.paint(Color(0.6, 0.3, 0.05)))
			MK.add(item, MK.sphere(0.35, 10), gm, Vector3(0, 0.7, 0))
		"ricochet":
			MK.add(item, MK.sphere(0.6, 14), MK.metal(Color(0.15, 0.35, 0.2)))
			MK.add(item, MK.torus(0.58, 0.66), gm)
		"freeze":
			MK.add(item, MK.cyl(0.0, 0.55, 1.2, 6), gm, Vector3(0, 0.3, 0))
			MK.add(item, MK.cyl(0.55, 0.0, 0.6, 6), gm, Vector3(0, -0.6, 0))
		"shield":
			MK.add(item, MK.torus(0.7, 0.85), gm, Vector3.ZERO, Vector3(PI / 2, 0, 0))
			MK.add(item, MK.sphere(0.35, 10), gm)
		_:
			var s := 1.5 if type == "power" else 1.0
			MK.add(item, MK.cyl(0.2 * s, 0.2 * s, 1.3 * s, 10), MK.metal(Color(0.8, 0.8, 0.8), 0.3), Vector3.ZERO, Vector3(0, 0, PI / 4))
			MK.add(item, MK.cyl(0.0, 0.2 * s, 0.4 * s, 10), gm, Vector3(-0.6 * s, 0.6 * s, 0), Vector3(0, 0, PI / 4))

# ---------------------------------------------------------------- walls & surroundings

func _walls() -> void:
	var h := 9.0
	var thick := 3.0
	var style: String = theme.wall
	for i in 4:
		var a := i * PI / 2
		var b := StaticBody3D.new()
		b.collision_layer = 1
		b.position = Vector3(sin(a) * (S + thick / 2), 0, cos(a) * (S + thick / 2))
		b.rotation.y = a
		add_child(b)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(S * 2 + thick * 2, h * 3, thick)
		cs.shape = bs
		cs.position = Vector3(0, h * 1.5, 0)
		b.add_child(cs)
		_wall_visual(b, style, S * 2 + thick * 2, h, thick)

func _wall_visual(b: Node3D, style: String, length: float, h: float, thick: float) -> void:
	var hazard := MK.surf(Color(0.85, 0.65, 0.05), {"stripes": 1.6, "stripe_color": Color(0.06, 0.05, 0.04), "roughness": 0.6, "grime": 0.6, "world": true, "edge_wear": 0.5})
	match style:
		"concrete":
			var cm := MK.surf(Color(0.45, 0.42, 0.38), {"roughness": 0.9, "cracks": 0.8, "grime": 0.65, "variation": 0.5, "panel": 4.5, "world": true, "tex_scale": 0.12, "normal_strength": 1.1})
			MK.bb(b, Vector3(length, h, thick), cm, Vector3(0, h / 2, 0), Vector3.ZERO, 0.3)
			MK.add(b, MK.box(Vector3(length, 1.0, 0.1)), hazard, Vector3(0, 1.2, -thick / 2 - 0.02))
			for x in range(int(-length / 2) + 10, int(length / 2) - 5, 20):
				MK.bb(b, Vector3(1.4, h + 1.5, thick + 1.0), MK.metal(Color(0.25, 0.22, 0.2), 0.6), Vector3(x, (h + 1.5) / 2, 0), Vector3.ZERO, 0.1)
				MK.add(b, MK.cyl(0.3, 0.3, 0.2, 10), MK.glow(Color(1, 0.4, 0.1), 6.0), Vector3(x, h + 1.3, -thick / 2 - 0.55), Vector3(PI / 2, 0, 0), Vector3.ONE, false)
		"containers":
			var cols := [Color(0.6, 0.12, 0.08), Color(0.1, 0.28, 0.5), Color(0.15, 0.4, 0.22), Color(0.7, 0.42, 0.05), Color(0.35, 0.35, 0.38)]
			var x := -length / 2 + 3.0
			var k := 0
			while x < length / 2 - 3.0:
				for lvl in 3:
					var c: Color = cols[(k * 3 + lvl * 2) % cols.size()]
					var m := MK.surf(c, {"metallic": 0.6, "roughness": 0.55, "grime": 0.55, "panel": 0.35, "edge_wear": 0.6, "tex_scale": 0.3})
					MK.bb(b, Vector3(6.0, 2.9, thick + 0.5), m, Vector3(x + randf_range(-0.2, 0.2), 1.45 + lvl * 2.95, randf_range(-0.2, 0.2)), Vector3.ZERO, 0.05)
				x += 6.2
				k += 1
		"steel":
			var sm := MK.surf(Color(0.3, 0.28, 0.26), {"metallic": 0.85, "roughness": 0.5, "grime": 0.6, "panel": 3.0, "edge_wear": 0.5, "world": true, "tex_scale": 0.15, "albedo2": Color(0.2, 0.08, 0.03)})
			MK.bb(b, Vector3(length, h, thick), sm, Vector3(0, h / 2, 0), Vector3.ZERO, 0.2)
			MK.add(b, MK.box(Vector3(length, 0.8, 0.1)), hazard, Vector3(0, 0.8, -thick / 2 - 0.02))
			for x in range(int(-length / 2) + 8, int(length / 2) - 4, 16):
				MK.add(b, MK.cyl(0.5, 0.5, h + 4, 12), MK.metal(Color(0.2, 0.18, 0.17), 0.5), Vector3(x, (h + 4) / 2, -0.8))
				MK.add(b, MK.box(Vector3(2.0, 0.4, 0.1)), MK.glow(Color(1, 0.45, 0.1), 4.0), Vector3(x + 4, h - 1.0, -thick / 2 - 0.05), Vector3.ZERO, Vector3.ONE, false)
		"facade":
			var bm := MK.surf(Color(0.13, 0.12, 0.16), {"roughness": 0.6, "grime": 0.6, "variation": 0.4, "panel": 3.5, "world": true, "tex_scale": 0.12})
			var x := -length / 2
			var neon := [Color(1, 0.15, 0.8), Color(0.1, 0.9, 1.0), Color(1, 0.7, 0.1), Color(0.5, 0.2, 1.0)]
			while x < length / 2:
				var w := randf_range(12, 22)
				var hh := randf_range(16, 38)
				MK.bb(b, Vector3(w, hh, thick + 6), bm, Vector3(x + w / 2, hh / 2, 3), Vector3.ZERO, 0.2)
				# lit windows
				var wm := MK.glow(Color(1.0, 0.8, 0.5), 1.6)
				for wy in range(4, int(hh) - 2, 4):
					for wx in range(int(-w / 2) + 2, int(w / 2) - 1, 3):
						if randf() < 0.45:
							MK.add(b, MK.box(Vector3(1.4, 1.8, 0.05)), wm if randf() < 0.7 else MK.glow(Color(0.5, 0.7, 1.0), 1.4), Vector3(x + w / 2 + wx, wy, -thick / 2 - 0.05), Vector3.ZERO, Vector3.ONE, false)
				if randf() < 0.7:
					var nc: Color = neon.pick_random()
					MK.add(b, MK.box(Vector3(w * 0.6, 1.6, 0.15)), MK.glow(nc, 7.0), Vector3(x + w / 2, randf_range(9, 14), -thick / 2 - 0.2), Vector3.ZERO, Vector3.ONE, false)
				x += w + 0.5
			MK.add(b, MK.box(Vector3(length, 1.2, 0.6)), MK.metal(Color(0.2, 0.2, 0.22), 0.4), Vector3(0, 0.6, -thick / 2 - 0.3))
			MK.add(b, MK.box(Vector3(length, 0.12, 0.1)), MK.glow(Color(1, 0.15, 0.8), 6.0), Vector3(0, 1.25, -thick / 2 - 0.62), Vector3.ZERO, Vector3.ONE, false)
		"dark":
			var dm := MK.surf(Color(0.1, 0.08, 0.12), {"roughness": 0.3, "variation": 0.7, "cracks": 0.3, "panel": 5.0, "world": true, "tex_scale": 0.1})
			var gold := MK.surf(Color(0.85, 0.6, 0.18), {"metallic": 1.0, "roughness": 0.25, "grime": 0.3})
			MK.bb(b, Vector3(length, h + 2, thick), dm, Vector3(0, (h + 2) / 2, 0), Vector3.ZERO, 0.3)
			MK.add(b, MK.box(Vector3(length, 0.4, 0.3)), gold, Vector3(0, h + 1.6, -thick / 2 - 0.1))
			MK.add(b, MK.box(Vector3(length, 0.3, 0.3)), gold, Vector3(0, 1.0, -thick / 2 - 0.1))
			for x in range(int(-length / 2) + 10, int(length / 2) - 5, 20):
				MK.add(b, MK.cyl(0.0, 0.8, 3.0, 4), gold, Vector3(x, h + 3.5, 0))
				MK.add(b, MK.box(Vector3(3.0, 5.0, 0.1)), MK.glow(Color(1, 0.7, 0.2), 1.5), Vector3(x, h / 2, -thick / 2 - 0.05), Vector3.ZERO, Vector3.ONE, false)

func _stands() -> void:
	# tiered seating with crowd silhouettes and glowing rails, outside the walls
	var sm := MK.surf(theme.stands, {"roughness": 0.85, "grime": 0.6, "variation": 0.5, "world": true, "tex_scale": 0.12, "panel": 2.0})
	var crowd_mat := MK.surf(Color(0.08, 0.07, 0.07), {"roughness": 0.95, "variation": 0.8, "albedo3": theme.stands.lightened(0.3), "tex_scale": 2.0, "world": true})
	if theme.wall == "facade":
		return
	for i in 4:
		var a := i * PI / 2
		var n := Node3D.new()
		n.rotation.y = a
		add_child(n)
		for t in 6:
			var y := 9.0 + t * 2.2
			var z := S + 4.0 + t * 3.0
			MK.add(n, MK.box(Vector3(S * 2 + 20, 2.2, 3.0)), sm, Vector3(0, y - 1.1, z))
			# crowd: rows of boxes with noise variation
			var cm := MK.add(n, MK.box(Vector3(S * 2 + 16, 1.4, 1.2)), crowd_mat, Vector3(0, y + 0.7, z - 0.3))
			cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		MK.add(n, MK.box(Vector3(S * 2 + 20, 0.15, 0.15)), MK.glow(theme.sun.lerp(Color(1, 0.4, 0.1), 0.5), 4.0), Vector3(0, 9.3, S + 2.6), Vector3.ZERO, Vector3.ONE, false)
		# roof canopy
		MK.add(n, MK.box(Vector3(S * 2 + 24, 0.6, 22.0)), MK.metal(Color(0.15, 0.15, 0.16), 0.6), Vector3(0, 26.0, S + 14.0), Vector3(-0.12, 0, 0))
	# distant skyline / industry for depth
	var far := MK.surf(theme.ground_hor.lightened(0.08), {"roughness": 0.9, "grime": 0.3, "world": true, "tex_scale": 0.05})
	for i in 40:
		var a := TAU * i / 40.0 + randf() * 0.1
		var r := S * 2.2 + randf_range(0, 60)
		var hh := randf_range(15, 60)
		var bx := MK.add(self, MK.box(Vector3(randf_range(12, 30), hh, randf_range(12, 30))), far, Vector3(sin(a) * r, hh / 2, cos(a) * r), Vector3(0, a, 0))
		bx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if randf() < 0.35:
			MK.add(self, MK.cyl(1.5, 2.2, hh * 1.6, 10), far, Vector3(sin(a) * r + 8, hh * 0.8, cos(a) * r), Vector3.ZERO, Vector3.ONE, false)
			MK.add(self, MK.sphere(0.6, 6), MK.glow(Color(1, 0.1, 0.05), 8.0), Vector3(sin(a) * r + 8, hh * 1.6 + 0.3, cos(a) * r), Vector3.ZERO, Vector3.ONE, false)

func _wrecking_ball(b: Dictionary) -> void:
	var gantry_h := 22.0
	var gm := MK.surf(Color(0.85, 0.5, 0.08), {"metallic": 0.7, "roughness": 0.5, "grime": 0.6, "edge_wear": 0.6})
	var axis := Vector3(1, 0, 0) if b.ax == "x" else Vector3(0, 0, 1)
	var span: float = b.amp * 2.0 + 10.0
	var perp := Vector3(axis.z, 0, axis.x)
	for s in [-1, 1]:
		var base = Vector3(b.x, 0, b.z) + axis * s * span / 2.0
		for side in [-1, 1]:
			var bp = base + perp * side * 3.0
			var leg := StaticBody3D.new()
			leg.collision_layer = 1
			leg.position = bp
			add_child(leg)
			MK.bb(leg, Vector3(1.0, gantry_h, 1.0), gm, Vector3(0, gantry_h / 2, 0), Vector3.ZERO, 0.1)
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(1.0, gantry_h, 1.0)
			cs.shape = bs
			cs.position = Vector3(0, gantry_h / 2, 0)
			leg.add_child(cs)
	MK.bb(self, Vector3(span + 1.0, 1.2, 1.2) if b.ax == "x" else Vector3(1.2, 1.2, span + 1.0), gm, Vector3(b.x, gantry_h, b.z))
	var ball := AnimatableBody3D.new()
	ball.collision_layer = 1
	ball.sync_to_physics = true
	ball.position = Vector3(b.x, 3.0, b.z)
	add_child(ball)
	MK.add(ball, MK.sphere(2.6, 24), MK.metal(Color(0.15, 0.14, 0.14), 0.5))
	MK.add(ball, MK.torus(2.5, 2.75), MK.glow(Color(1, 0.4, 0.05), 3.0), Vector3.ZERO, Vector3(PI / 2, 0, 0))
	var chain := MK.add(ball, MK.cyl(0.15, 0.15, gantry_h - 3.0, 6), MK.metal(Color(0.3, 0.3, 0.3)), Vector3(0, (gantry_h - 3.0) / 2, 0))
	var cs2 := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 2.6
	cs2.shape = sp
	ball.add_child(cs2)
	balls.append({"body": ball, "x": b.x, "z": b.z, "ax": b.ax, "amp": b.amp, "w": b.w, "ph": b.ph, "chain": chain, "pos": ball.position})

func _weather() -> void:
	var w: String = theme.weather
	match w:
		"embers":
			weather = FX.particles("weather_embers", 300, 6.0, "add", FX.tex_soft(), 1.0, false, 2.0)
		"snow_light":
			weather = FX.particles("weather_snow", 500, 8.0, "mix", FX.tex_soft(), 1.0)
			(weather.draw_pass_1.material as StandardMaterial3D).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		"snow":
			weather = FX.particles("weather_snow", 1200, 8.0, "mix", FX.tex_soft(), 1.0)
			(weather.draw_pass_1.material as StandardMaterial3D).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		"rain":
			weather = FX.particles("weather_rain", 1400, 1.6, "add", FX.tex_soft(), 1.0)
			(weather.draw_pass_1 as QuadMesh).size = Vector2(0.05, 1.6)
	if weather:
		if Game.settings.gfx == "low":
			weather.amount = weather.amount / 3
		weather.local_coords = false
		weather.visibility_aabb = AABB(Vector3(-100, -40, -100), Vector3(200, 80, 200))
		weather.emitting = true
		weather.preprocess = 4.0
		add_child(weather)

func tick(dt: float, cam_pos: Vector3) -> void:
	_time += dt
	if district and not secret_found and MatchScene.current and MatchScene.current.player:
		var pp: Vector3 = MatchScene.current.player.global_position
		if district.secret_rect.has_point(Vector2(pp.x, pp.z)):
			secret_found = true
			MatchScene.current.hud.big("SECRET FOUND", 2.0)
			Sfx.play("pickup", null, 0.0, 0.8)
	for f in follow:
		f.node.global_position = Vector3(cam_pos.x, f.y, cam_pos.z)
	if weather:
		weather.global_position = Vector3(cam_pos.x, 25.0 if theme.weather != "embers" else 8.0, cam_pos.z)
	for p in pads:
		p.item.rotation.y += dt * 1.8
		p.item.position.y = 1.6 + sin(_time * 2.0 + p.pos.x) * 0.25
		if p.t > 0.0:
			p.t -= dt
			if p.t <= 0.0:
				p.item.visible = true
				p.light.visible = true
	for b in balls:
		var off: float = sin(_time * b.w + b.ph) * b.amp
		var np := Vector3(b.x + (off if b.ax == "x" else 0.0), 3.0 + absf(cos(_time * b.w + b.ph)) * 0.0, b.z + (off if b.ax == "z" else 0.0))
		b.body.global_position = np
		b.pos = np
	if theme.storm:
		_storm_t -= dt
		if _storm_t <= 0.0:
			_storm_t = randf_range(5.0, 11.0)
			var tw := create_tween()
			tw.tween_method(func(v): sky_mat.set_shader_parameter("lightning", v), 1.0, 0.0, 0.5)
			var e := sun.light_energy
			sun.light_energy = e * 3.0
			create_tween().tween_property(sun, "light_energy", e, 0.4)
			Sfx.play("explode_big", null, -12.0, 0.45)

# ---------------------------------------------------------------- navigation for the AI

## Waypoints: the district's street graph plus points inside the coliseum.
func nav_points() -> Array:
	var pts: Array = []
	if district:
		pts.append_array(district.nav)
	if district is City:
		return pts
	for i in 12:
		var a := TAU * i / 12.0
		pts.append(Vector3(sin(a), 0, cos(a)) * S_in * 0.55)
	return pts

func _clear(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a + Vector3(0, 1.2, 0), b + Vector3(0, 1.2, 0), 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _build_nav() -> void:
	var pts := nav_points()
	_nav_edges = []
	for i in pts.size():
		_nav_edges.append([])
	for i in pts.size():
		for j in range(i + 1, pts.size()):
			var d: float = pts[i].distance_to(pts[j])
			if d < 75.0 and _clear(pts[i], pts[j]):
				_nav_edges[i].append(j)
				_nav_edges[j].append(i)

## Next point to drive toward to get from 'from' to 'to' around buildings. Returns 'to' if
## there is a clear line, or no route.
func route(from: Vector3, to: Vector3) -> Vector3:
	if district == null or _clear(from, to):
		return to
	if _nav_edges.is_empty():
		_build_nav()
	var pts := nav_points()
	var start := _nearest_visible(pts, from)
	var goal := _nearest_visible(pts, to)
	if start < 0 or goal < 0:
		return to
	if start == goal:
		return pts[start]
	# A* over the street graph
	var open := [start]
	var came := {}
	var g := {start: 0.0}
	var f := {start: pts[start].distance_to(pts[goal])}
	while not open.is_empty():
		var cur: int = open[0]
		for o in open:
			if f.get(o, INF) < f.get(cur, INF):
				cur = o
		if cur == goal:
			break
		open.erase(cur)
		for nb in _nav_edges[cur]:
			var ng: float = g[cur] + pts[cur].distance_to(pts[nb])
			if ng < g.get(nb, INF):
				came[nb] = cur
				g[nb] = ng
				f[nb] = ng + pts[nb].distance_to(pts[goal])
				if not open.has(nb):
					open.append(nb)
	if not came.has(goal):
		return pts[start]
	# walk back to the first step after start, skipping steps we can already see past
	var path := [goal]
	while path[0] != start:
		path.push_front(came[path[0]])
	for i in range(path.size() - 1, 0, -1):
		if _clear(from, pts[path[i]]):
			return pts[path[i]]
	return pts[path[1]] if path.size() > 1 else pts[start]

func _nearest_visible(pts: Array, p: Vector3) -> int:
	var order := range(pts.size())
	order.sort_custom(func(a, b): return pts[a].distance_squared_to(p) < pts[b].distance_squared_to(p))
	for k in mini(8, order.size()):
		if _clear(p, pts[order[k]]):
			return order[k]
	return order[0] if order.size() > 0 else -1

## A random street point, for patrols.
func random_nav_point() -> Vector3:
	var pts := nav_points()
	return pts[randi() % pts.size()]
