class_name Car
extends RigidBody3D
## A combat vehicle on raycast wheels (scripts/ray_wheel.gd): spring-damper suspension and a
## per-tire grip budget, with arcade assists layered on top: yaw response, handbrake drifting,
## turbo, air control, self-righting, ramming damage.

signal died(car: Car, killer)

var key := ""
var def: Dictionary
var is_player := false
var is_boss := false
var minion := false
var hp := 100.0
var max_hp := 100.0
var boost := 100.0
var energy := 100.0
var sig := {"n": 1, "max": 2, "t": 0.0}
var weapons := {"homing": 2, "fire": 2, "power": 0, "napalm": 0, "mines": 0, "ricochet": 0, "freeze": 0, "shield": 0}
var sel := "mg"
var body_len := 4.5
var inp := {"throttle": 0.0, "steer": 0.0, "handbrake": false, "boost": false, "fire": false, "special": false}
var dead := false
var kills := 0
# status
var frozen := 0.0
var burn := 0.0
var burn_by = null
var stun := 0.0
var cloak := 0.0
var shield := 0.0
var flame_t := 0.0
var slam := false
var hit_flash := 0.0
var last_dmg_t := 9.0
var last_attacker = null
var mg_cd := 0.0
var sp_cd := 0.0
var mg_side := 1
var zone_t := ""
var zone_hit_cd := 0.0
var water_t := 0.0      # seconds spent in deep water this dip
var air_t := 0.0
var flip_t := 0.0
var stuck_t := 0.0
var prev_vel := Vector3.ZERO
var boosting := false
## Turbo is switched off: the arenas are full of corners and the cars are already fast.
## The code stays so it can come back as an option.
const TURBO := false
var _steer_f := 0.0          # smoothed steering for touch players
var _touch := false
var qturn := 0.0          # yaw left to turn in a quick 180
# online: a puppet is another player's car, moved by their updates
var puppet := false
var net_id := 0
var net_name := ""
var net_pos := Vector3.ZERO
var net_rot := Quaternion.IDENTITY
var net_vel := Vector3.ZERO
var net_age := 0.0
var qturn_cd := 0.0
var drift_t := 0.0
var _ram_cd := {}
const SPEED_MUL := 1.1
const ACCEL_MUL := 1.4
const GRIP_MUL := 0.5     # car grip stat to tire friction coefficient
const LAT_ASSIST := 1.2
var drifting := false
var grounded := true
var ai = null
var boss_state := {}

var build: Dictionary
var body_node: Node3D
var wheel_nodes: Array[RayWheel] = []
var front_wheels: Array[RayWheel] = []
var rear_wheels: Array[RayWheel] = []
# driver inputs as the wheels see them (kept under the old VehicleBody3D names)
var engine_force := 0.0
var steering := 0.0
var brake := 0.0
var meshes: Array[GeometryInstance3D] = []
var damage_materials: Array[ShaderMaterial] = []
var smoke_fx: GPUParticles3D
var fire_fx: GPUParticles3D
var flame_fx: GPUParticles3D
var boost_fx: Array[GPUParticles3D] = []
var dust_fx: GPUParticles3D
var shield_mesh: MeshInstance3D
var ice_mesh: MeshInstance3D
var ice_node: Node3D           # shell plus crystal shards, shown while frozen
var ice_label: Label3D         # seconds left, floating over a frozen car
var ice_ring: MeshInstance3D
var frozen_max := 1.0
var _was_frozen := false
var _wiggle_sign := 0.0
var engine_snd: AudioStreamPlayer3D
var skid_snd: AudioStreamPlayer3D
var head_lights: Array[SpotLight3D] = []
var _engine_n := 1
var _base_grip := 3.5
var spd_up := 1.0
var marked := false      # mission objective car (hunt target, convoy truck)        # garage engine upgrade (player only)

func setup(k: String, player: bool, hp_mul := 1.0) -> void:
	key = k
	def = Data.car_def(k)
	is_player = player
	is_boss = def.get("boss", false)
	max_hp = def.hp * hp_mul
	hp = max_hp
	mass = def.mass
	_base_grip = def.grip
	collision_layer = 2
	collision_mask = 1 | 2 | 4
	contact_monitor = true
	max_contacts_reported = 6
	continuous_cd = true
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	angular_damp = 1.2
	linear_damp = 0.05
	can_sleep = false
	add_to_group("cars")
	build = CarModels.build(def.style, Game.painted_def(key) if is_player and Data.DRIVERS.has(key) else def)
	body_node = build.root
	add_child(body_node)
	# collision shape fitted to the visual body
	var aabb := AABB()
	var first := true
	for mi in _all_meshes(body_node):
		var a: AABB = mi.get_aabb()
		var t: Transform3D = body_node.transform.affine_inverse() * mi.global_transform if mi.is_inside_tree() else _rel_xform(mi)
		var ta := t * a
		if first:
			aabb = ta
			first = false
		else:
			aabb = aabb.merge(ta)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	var sz := aabb.size
	body_len = sz.z
	var bottom := aabb.position.y + 0.1
	if def.style == "monster":
		bottom = 0.9
	if def.style == "buggy":
		sz.y = minf(sz.y, 1.6)
	bs.size = Vector3(sz.x * 0.94, maxf(0.6, aabb.end.y - bottom) * 0.92, sz.z * 0.96)
	cs.shape = bs
	cs.position = Vector3(aabb.get_center().x, bottom + bs.size.y / 2.0, aabb.get_center().z)
	add_child(cs)
	center_of_mass = Vector3(0, bottom - 0.45 if def.style != "monster" else -0.1, 0)
	# wheels
	var n_drive := 0
	var n_w: int = build.wheels.size()
	var travel := 0.5 if def.style != "monster" else 0.75
	# spring rate so the car sits a third into its travel; damping a little under critical
	var spring_k := mass * 24.0 / n_w / (travel * 0.36)
	var damp_c := 2.0 * 0.5 * sqrt(spring_k * mass / n_w)
	for w in build.wheels:
		var rw := RayWheel.new()
		rw.setup(self, w.pos + Vector3(0, travel * 0.75, 0), w.r, travel, w.front)
		rw.stiffness = spring_k
		rw.damping = damp_c
		rw.antiroll = spring_k * travel * 0.6
		rw.mass_share = mass / n_w
		n_drive += 1
		if w.style != "hidden":
			var wm := CarModels.wheel_mesh(w.r, w.w, w.style)
			if w.pos.x < 0:
				wm.rotation.y = PI
			rw.add_child(wm)
			rw.visual = wm
		add_child(rw)
		wheel_nodes.append(rw)
		if w.front:
			front_wheels.append(rw)
		else:
			rear_wheels.append(rw)
	# pair each wheel with its opposite on the same axle for anti-roll
	for a in wheel_nodes:
		for b in wheel_nodes:
			if a != b and absf(a.position.z - b.position.z) < 0.05 and signf(a.position.x) != signf(b.position.x):
				a.mirror = b
	_engine_n = maxi(1, n_drive)
	var copies := {}
	var wheel_copies := {}
	var wheel_meshes := []
	for wn in wheel_nodes:
		wheel_meshes.append_array(_all_meshes(wn))
	for mi in _all_meshes(self):
		meshes.append(mi)
		MK.damage_material(mi, wheel_copies if mi in wheel_meshes else copies)
	for m in wheel_copies.values():
		m.set_shader_parameter("dent_geo", 0.0)
	damage_materials.assign(copies.values() + wheel_copies.values())
	# effects
	smoke_fx = FX.damage_smoke()
	smoke_fx.emitting = false
	smoke_fx.position = Vector3(0, 1.5, 1.0)
	add_child(smoke_fx)
	fire_fx = FX.flames(1.0 if not is_boss else 2.0)
	fire_fx.emitting = false
	fire_fx.position = Vector3(0, 1.2, 0.5)
	add_child(fire_fx)
	for e in build.exhaust:
		var b := FX.boost_flame()
		b.position = e
		b.emitting = false
		add_child(b)
		boost_fx.append(b)
	dust_fx = FX.dust()
	dust_fx.emitting = false
	dust_fx.position = Vector3(0, 0.0, -1.5)
	add_child(dust_fx)
	var sr: float = maxf(sz.x, sz.z) * 0.62
	shield_mesh = MeshInstance3D.new()
	shield_mesh.mesh = MK.sphere(1.0, 24)
	shield_mesh.scale = Vector3(sz.x * 0.75, sz.y * 0.9, sz.z * 0.62)
	shield_mesh.position = aabb.get_center()
	var shm := StandardMaterial3D.new()
	shm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	shm.albedo_color = Color(0.3, 0.7, 1.6, 0.35)
	shm.rim_enabled = true
	shield_mesh.material_override = shm
	shield_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shield_mesh.visible = false
	add_child(shield_mesh)
	ice_mesh = MeshInstance3D.new()
	ice_mesh.mesh = MK.bevel_box(Vector3(sz.x * 1.1, sz.y * 1.05, sz.z * 1.05), 0.4)
	ice_mesh.position = aabb.get_center()
	var im := StandardMaterial3D.new()
	im.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	im.albedo_color = Color(0.7, 0.9, 1.0, 0.45)
	im.roughness = 0.05
	im.metallic = 0.3
	im.emission_enabled = true
	im.emission = Color(0.2, 0.5, 0.8)
	im.emission_energy_multiplier = 0.6
	im.rim_enabled = true
	im.rim = 1.0
	im.rim_tint = 0.2
	im.normal_enabled = true
	im.normal_texture = MK.normal_tex()
	im.normal_scale = 0.8
	im.uv1_triplanar = true
	im.uv1_scale = Vector3(0.6, 0.6, 0.6)
	ice_mesh.material_override = im
	ice_node = Node3D.new()
	ice_node.visible = false
	add_child(ice_node)
	ice_node.add_child(ice_mesh)
	ice_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# jagged crystals growing out of the shell
	var cm := im.duplicate() as StandardMaterial3D
	cm.albedo_color = Color(0.8, 0.95, 1.0, 0.7)
	cm.emission_energy_multiplier = 1.4
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(k)
	for i in 14:
		var side := -1.0 if i % 2 == 0 else 1.0
		var px := rng.randf_range(0.3, 0.55) * sz.x * side
		var pz := rng.randf_range(-0.45, 0.45) * sz.z
		var py := aabb.position.y + rng.randf_range(0.4, 1.0) * sz.y
		var h := rng.randf_range(0.7, 1.7)
		var cr := MK.add(ice_node, MK.cyl(0.0, rng.randf_range(0.18, 0.38), h, 5), cm, Vector3(px, py, pz), Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0, TAU), -side * rng.randf_range(0.4, 1.1)), Vector3.ONE, false)
		cr.position += Vector3(side * h * 0.3, 0, 0)
	for i in 5:
		var h := rng.randf_range(0.8, 1.5)
		MK.add(ice_node, MK.cyl(0.0, rng.randf_range(0.2, 0.35), h, 5), cm, Vector3(rng.randf_range(-0.3, 0.3) * sz.x, aabb.end.y + h * 0.3, rng.randf_range(-0.4, 0.4) * sz.z), Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(0, TAU), rng.randf_range(-0.4, 0.4)), Vector3.ONE, false)
	ice_ring = MK.add(ice_node, MK.torus(0.92, 1.0), MK.glow(Color(0.5, 0.85, 1.0), 4.0), Vector3(0, aabb.position.y + 0.15, 0), Vector3.ZERO, Vector3(sz.z * 0.75, 1, sz.z * 0.75), false)
	ice_label = Label3D.new()
	ice_label.font = UI.title_font()
	ice_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	ice_label.no_depth_test = true
	ice_label.font_size = 72
	ice_label.outline_size = 18
	ice_label.pixel_size = 0.012
	ice_label.modulate = Color(0.7, 0.95, 1.0)
	ice_label.outline_modulate = Color(0.02, 0.1, 0.2)
	ice_label.position = Vector3(0, aabb.end.y + 2.4, 0)
	ice_node.add_child(ice_label)
	if def.get("power", "") == "flame" or def.style == "tanker" or def.style == "warden":
		flame_fx = FX.flamethrower()
		flame_fx.emitting = false
		add_child(flame_fx)
		flame_fx.position = build.muzzle_special
	# headlights (player and bosses only: keeps light count sane)
	if is_player or is_boss:
		for h in build.head:
			var sl := SpotLight3D.new()
			sl.light_cull_mask = 0 if Game.lite() else 0xFFFFF
			sl.position = h + Vector3(0, 0, 0.1)
			sl.rotation = Vector3(-0.12, PI, 0)
			sl.light_color = Color(1, 0.93, 0.8)
			sl.light_energy = 3.0
			sl.spot_range = 40.0
			sl.spot_angle = 32.0
			sl.light_volumetric_fog_energy = 0.6
			sl.shadow_enabled = false
			add_child(sl)
			head_lights.append(sl)
	# audio
	engine_snd = AudioStreamPlayer3D.new()
	var es: AudioStreamOggVorbis = (Sfx.streams.engine as AudioStreamOggVorbis).duplicate()
	es.loop = true
	engine_snd.stream = es
	engine_snd.bus = "SFX"
	engine_snd.unit_size = 10.0 if not is_player else 30.0
	engine_snd.volume_db = -8.0 if not is_player else -3.0
	engine_snd.max_distance = 120.0
	add_child(engine_snd)
	skid_snd = AudioStreamPlayer3D.new()
	var ss: AudioStreamOggVorbis = (Sfx.streams.skid as AudioStreamOggVorbis).duplicate()
	ss.loop = true
	skid_snd.stream = ss
	skid_snd.bus = "SFX"
	skid_snd.volume_db = -10.0
	add_child(skid_snd)
	body_entered.connect(_on_body_entered)

func _ready() -> void:
	_touch = TouchControls.wanted()
	engine_snd.play()

func _rel_xform(n: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur: Node = n
	while cur and cur != body_node:
		t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t

func _all_meshes(n: Node) -> Array:
	var out := []
	for c in n.get_children():
		if c is MeshInstance3D:
			out.append(c)
		out.append_array(_all_meshes(c))
	return out

func display_name() -> String:
	return net_name if net_name != "" else def.car

## Online: make this car follow another player's updates instead of its own physics.
func make_puppet(id: int, pname: String) -> void:
	puppet = true
	net_id = id
	net_name = pname
	net_pos = global_position
	net_rot = global_basis.get_rotation_quaternion()
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	set("freeze", true)

func net_snapshot(pos: Vector3, rot: Quaternion, vel: Vector3, nhp: float, bits: int, s: String, fr: float, sh: float, cl: float) -> void:
	net_pos = pos
	net_rot = rot
	net_vel = vel
	net_age = 0.0
	if not dead:
		hp = nhp
	inp.fire = (bits & 1) != 0
	boosting = (bits & 2) != 0
	if s in weapons or s == "mg" or s == "special":
		sel = s
	frozen = fr
	if fr > 0.0:
		frozen_max = maxf(frozen_max, fr)
	shield = sh
	cloak = cl

func _net_follow(dt: float) -> void:
	net_age += dt
	var want := net_pos + net_vel * minf(net_age, 0.25)
	var gp := global_position
	if gp.distance_to(want) > 12.0:
		gp = want
	else:
		gp = gp.lerp(want, clampf(dt * 14.0, 0.0, 1.0))
	var q := global_basis.get_rotation_quaternion().slerp(net_rot, clampf(dt * 14.0, 0.0, 1.0))
	global_transform = Transform3D(Basis(q), gp)
	prev_vel = net_vel

func forward() -> Vector3:
	return global_basis.z

func speed() -> float:
	return (net_vel if puppet and not dead else linear_velocity).length()

func fwd_speed() -> float:
	return (net_vel if puppet and not dead else linear_velocity).dot(global_basis.z)

func heading() -> float:
	var f := global_basis.z
	return atan2(f.x, f.z)

func center() -> Vector3:
	return global_position + global_basis.y * 1.0

# ------------------------------------------------------------------ physics

func _physics_process(dt: float) -> void:
	var M = MatchScene.current
	if puppet and not dead:
		_net_follow(dt)
		return
	if dead:
		engine_force = 0.0
		steering = 0.0
		for w in wheel_nodes:
			w.drive_force = 0.0
			w.brake_force = mass / wheel_nodes.size() * 4.0
			w.step(dt)
		prev_vel = linear_velocity
		return
	_tick_status(dt)
	qturn_cd -= dt
	if qturn != 0.0:
		# quick 180: swing the car round and carry its speed into the new heading
		var stp := signf(qturn) * minf(absf(qturn), PI / 0.32 * dt)
		qturn -= stp
		global_basis = Basis(Vector3.UP, stp) * global_basis
		var hv := Vector3(linear_velocity.x, 0, linear_velocity.z).rotated(Vector3.UP, stp)
		linear_velocity = Vector3(hv.x, linear_velocity.y, hv.z)
		angular_velocity = Vector3.ZERO
		if absf(qturn) < 0.001:
			qturn = 0.0
	# keep cars on the road: no rocket launches or helicopter spins, whatever hits them
	if linear_velocity.y > 9.0:
		linear_velocity.y = 9.0
	if angular_velocity.length() > 5.0:
		angular_velocity = angular_velocity.normalized() * 5.0
	var fwd := global_basis.z
	var up := global_basis.y
	var right := global_basis.x
	var vel := linear_velocity
	var sf := vel.dot(fwd)
	var contacts := 0
	for w in wheel_nodes:
		if w.is_in_contact():
			contacts += 1
	grounded = contacts >= 2
	var throttle: float = inp.throttle
	var steer_in: float = inp.steer
	var hand: bool = inp.handbrake
	var playing: bool = M != null and M.state == "play"
	if not playing:
		throttle = 0.0
		hand = true if M == null or M.state != "end" else hand
	if frozen > 0.0:
		throttle = 0.0
		steer_in = 0.0
	var hd: Dictionary = Game.handling() if is_player else Game.HANDLING.arcade
	if is_player:
		steer_in = clampf(steer_in, -1.0, 1.0) * clampf(float(Game.settings.get("steer_sens", 1.0)), 0.6, 1.5)
		if _touch:
			# a thumb on glass jitters: smooth it, so small corrections don't make the car wobble
			_steer_f = lerpf(_steer_f, steer_in, 1.0 - exp(-dt * 7.0))
			steer_in = _steer_f
	if stun > 0.0:
		steer_in += sin(Time.get_ticks_msec() * 0.02) * 0.6
	# turbo
	boosting = TURBO and inp.boost and boost > 0.0 and frozen <= 0.0 and playing
	if boosting:
		boost = maxf(0.0, boost - 26.0 * dt)
	else:
		boost = minf(100.0, boost + 7.0 * dt * (2.0 if has_perk("nitro") else 1.0))
	var zone_mul := 1.0
	if zone_t == "cold":
		zone_mul = 0.5
	var max_spd: float = def.max_speed * SPEED_MUL * spd_up * (1.5 if boosting else 1.0) * zone_mul
	if is_boss and boss_state.get("phase", 1) == 2:
		max_spd *= 1.15
	var accel: float = def.engine * ACCEL_MUL * spd_up
	var ef := 0.0
	var brake_force := 0.0
	if throttle > 0.05:
		if sf < -2.0:
			brake_force = 1.0
		var t := clampf(1.0 - sf / max_spd, 0.0, 1.0)
		ef = mass * accel * throttle * (0.35 + 0.65 * sqrt(t)) / _engine_n
		if sf > max_spd:
			ef = 0.0
	elif throttle < -0.05:
		if sf > 2.0:
			brake_force = 1.0
		else:
			ef = mass * accel * 0.7 * throttle / _engine_n
			if sf < -max_spd * 0.45:
				ef = 0.0
	else:
		# engine braking
		if grounded:
			apply_central_force(-fwd * sf * mass * 0.35)
	engine_force = ef
	if brake_force > 0.0 and grounded:
		apply_central_force(-fwd * signf(sf) * mass * 26.0)
	if boosting:
		apply_central_force(fwd * mass * 17.0 * (1.0 if grounded else 0.5))
	# steering
	var spd_ratio := clampf(absf(sf) / (def.max_speed * SPEED_MUL), 0.0, 1.0)
	var max_steer: float = def.steer * 1.15 * lerpf(1.0, 0.5, spd_ratio)
	if hand:
		max_steer = def.steer * 1.1
	steering = move_toward(steering, steer_in * max_steer, hd.rate * dt)
	# grip / handbrake drift
	var ice := zone_t == "ice"
	var grip_mul := 0.45 if ice else 1.0
	if not hand and drift_t > 1.2 and is_player and M:
		M.drift_reward(self, drift_t)
	if hand and drifting and drift_t > 1.0 and has_perk("scorched") and M:
		_scorch_t -= dt
		if _scorch_t <= 0.0:
			_scorch_t = 0.25
			var gp := global_position - forward() * 2.0
			gp.y = M.arena.ground_height(gp.x, gp.z) + 0.1
			M.make_fire(gp, 1.8, 2.5, self, true, true)
	if not hand:
		drift_t = 0.0
	drifting = false
	# tires: grip budget, drive and steering, then let each wheel push on the body
	var mu := _base_grip * GRIP_MUL * grip_mul
	for w in wheel_nodes:
		w.drive_force = engine_force
		w.brake_force = 0.0
		if w.front:
			w.mu = mu * 1.1
			w.rotation.y = steering
		elif hand and grounded:
			w.mu = mu * 0.32
			w.brake_force = mass / wheel_nodes.size() * 6.0
		else:
			w.mu = mu
		w.step(dt)
	var lat := vel.dot(right)
	if grounded:
		if hand:
			drifting = absf(lat) > 4.0
			if drifting:
				boost = minf(100.0, boost + 22.0 * dt)
				drift_t += dt
			# help the car rotate into the slide
			apply_torque(up * steer_in * mass * hd.drift * clampf(absf(sf) / 12.0, 0.0, 1.0))
			apply_central_force(-right * lat * mass * hd.slide)
			# beginner: cap how fast a slide can rotate the car, so it can't spin round
			var ycap: float = hd.get("max_yaw", 99.0)
			var yr := angular_velocity.dot(up)
			if absf(yr) > ycap:
				angular_velocity -= up * signf(yr) * (absf(yr) - ycap)
			# keep the slide moving: throttle pushes along the direction of travel
			if throttle > 0.0 and vel.length() > 6.0:
				apply_central_force(vel.normalized() * throttle * mass * 5.0)
		else:
			# light arcade grip on top of the tires, so slides settle instead of spinning out
			var g := (float(hd.grip) if not ice else 0.3)
			apply_central_force(-right * lat * mass * g)
			drifting = absf(lat) > 7.0
			# yaw assist: the car answers the wheel immediately, arcade style
			var want_yaw = steer_in * def.steer * hd.yaw * 1.18 * clampf(absf(sf) / 8.0, 0.0, 1.0) * signf(sf if absf(sf) > 0.5 else 1.0)
			var cur_yaw := angular_velocity.dot(up)
			if _touch and is_player:
				# touch: turn less sharply at speed, and hold the line when the stick is centred
				want_yaw *= lerpf(1.0, 0.6, spd_ratio)
				var calm := 1.0 - clampf(absf(steer_in) / 0.25, 0.0, 1.0)
				apply_torque(up * (want_yaw - cur_yaw) * mass * (2.2 + 1.6 * calm))
			else:
				apply_torque(up * (want_yaw - cur_yaw) * mass * 2.2)
		# anti-roll: gently pull the body upright so ramming rarely tips cars over
		apply_torque(up.cross(Vector3.UP) * mass * float(hd.roll))
		# downforce keeps it planted
		apply_central_force(-up * mass * minf(sf * sf * 0.014, 24.0))
		air_t = 0.0
	else:
		air_t += dt
		# air control: pitch with throttle, roll with steer, plus auto-levelling
		var err := up.cross(Vector3.UP)
		apply_torque(err * mass * 9.0)
		# gentle pitch: throttle tips the nose down, brake lifts it, for cleaner landings
		apply_torque(right * -throttle * mass * 1.2)
		apply_torque(Vector3.UP * steer_in * mass * 2.5)
		angular_velocity *= 1.0 - 1.5 * dt
		if slam and linear_velocity.y < 0:
			apply_central_force(Vector3.DOWN * mass * 40.0)
	# collision recovery: the player pinned against a wall with the pedal down gets
	# pulled back out and turned away after a moment
	if is_player and playing and absf(throttle) > 0.5 and speed() < 3.0 and frozen <= 0.0 and _touching_scenery(signf(throttle)):
		stuck_t += dt
		if stuck_t > 1.6:
			stuck_t = 0.0
			var back := -fwd * signf(throttle)
			back.y = 0.0
			global_transform = Transform3D(Basis(Vector3.UP, heading() + 0.6 * (1.0 if randf() < 0.5 else -1.0)), global_position + back.normalized() * 2.5 + Vector3(0, 0.6, 0))
			linear_velocity = Vector3.ZERO
			angular_velocity = Vector3.ZERO
			if M:
				M.hud.toast("UNSTUCK")
	else:
		stuck_t = maxf(0.0, stuck_t - dt * 0.5)
	# self-righting
	if up.y < 0.35 and speed() < 6.0:
		flip_t += dt
		if flip_t > 1.4:
			flip_t = 0.0
			var h := heading()
			global_transform = Transform3D(Basis(Vector3.UP, h), global_position + Vector3(0, 2.0, 0))
			linear_velocity = Vector3.ZERO
			angular_velocity = Vector3.ZERO
	else:
		flip_t = 0.0
	# landing from a slam
	if slam and grounded and air_t == 0.0:
		slam = false
		if M:
			M.quake_blast(self)
	# keep inside the arena
	if M:
		var S: float = M.level.S - 2.5
		var p := global_position
		if absf(p.x) > S or absf(p.z) > S:
			var push := Vector3(-signf(p.x) * maxf(0.0, absf(p.x) - S), 0, -signf(p.z) * maxf(0.0, absf(p.z) - S))
			apply_central_force(push * mass * 30.0)
		if p.y < -20.0:
			global_position = Vector3(p.x * 0.8, 6.0, p.z * 0.8)
			linear_velocity = Vector3.ZERO
	prev_vel = linear_velocity

func _tick_status(dt: float) -> void:
	frozen = maxf(0.0, frozen - dt)
	stun = maxf(0.0, stun - dt)
	cloak = maxf(0.0, cloak - dt)
	shield = maxf(0.0, shield - dt)
	mg_cd -= dt
	sp_cd -= dt
	last_dmg_t += dt
	zone_hit_cd -= dt
	energy = minf(100.0, energy + 6.0 * dt)
	if sig.n < sig.max:
		sig.t += dt
		if sig.t >= 16.0 * (Game.special_mul() if is_player else 1.0) * pow(0.8, int(upgrades.get("capacitor", 0))):
			sig.t = 0.0
			sig.n += 1
	sig_boost_t = maxf(0.0, sig_boost_t - dt)
	reactive_cd = maxf(0.0, reactive_cd - dt)
	if burn > 0.0:
		burn -= dt
		take_damage(9.0 * dt, burn_by if is_instance_valid(burn_by) else null, "burn", false)

func _process(dt: float) -> void:
	# visual state
	hit_flash = maxf(0.0, hit_flash - dt * 6.0)
	var ratio0 := clampf(hp / max_hp, 0.0, 1.0)
	# damage shows: soot and scorch build up and the panels dent as armor drops
	var ch := 1.0 if dead else clampf((0.75 - ratio0) * 0.7, 0.0, 0.5)
	var dn := 1.0 if dead else maxf(clampf((1.0 - ratio0) * 1.1, 0.0, 1.0), crash_dent)
	for m in damage_materials:
		m.set_shader_parameter("hit_flash", hit_flash)
		if m.shader != MK._shader:
			continue
		m.set_shader_parameter("char_amount", ch)
		m.set_shader_parameter("dent", dn)
		m.set_shader_parameter("cloak", 1.0 if cloak > 0.0 else 0.0)
		m.set_shader_parameter("frozen", 1.0 if frozen > 0.0 else 0.0)
	for m in meshes:
		if not is_instance_valid(m):
			continue
		m.transparency = 0.82 if cloak > 0.0 else 0.0
	var ratio := hp / max_hp
	smoke_fx.emitting = not dead and ratio < 0.5
	fire_fx.emitting = (dead and not wreck_out) or (not dead and (burn > 0.0 or ratio < 0.22))
	for b in boost_fx:
		b.emitting = boosting and not dead
	# dust off dirt and snow at speed; tire smoke off asphalt when sliding
	var loose: bool = MatchScene.current != null and MatchScene.current.level.theme.ground in ["dirt", "snow", "scorch"]
	dust_fx.emitting = grounded and not dead and ((loose and speed() > 22.0) or (drifting and speed() > 8.0))
	shield_mesh.visible = shield > 0.0
	if shield > 0.0:
		shield_mesh.rotation.y += dt * 2.0
	_update_ice()
	if flame_fx:
		flame_fx.emitting = flame_t > 0.0 and not dead and frozen <= 0.0
	# audio
	if dead:
		engine_snd.stop()
		skid_snd.stop()
	else:
		var s := clampf(absf(fwd_speed()) / (def.max_speed * SPEED_MUL), 0.0, 1.5)
		var base := 0.55 if not (is_boss or def.mass > 2200) else 0.4
		engine_snd.pitch_scale = base + s * 1.1 + (0.15 if boosting else 0.0)
		if drifting and grounded:
			if not skid_snd.playing:
				skid_snd.play()
		elif skid_snd.playing:
			skid_snd.stop()

# ------------------------------------------------------------------ combat

func take_damage(amount: float, source, kind := "", flash := true) -> void:
	if dead or amount <= 0.0:
		return
	var M = MatchScene.current
	# online: the shooter's machine decides hits and the victim's machine applies them
	if Net.online and not Net.applying:
		if puppet:
			if source is Car and source.is_player:
				if shield > 0.0 and kind != "burn":
					if M:
						M.fx.sparks(center(), 6, Color(0.4, 0.8, 1.0))
					return
				Net.send_damage(self, amount, kind)
				if flash:
					hit_flash = minf(1.0, hit_flash + 0.25)
				if M:
					M.player_hit_enemy(self, amount, kind)
			return
		elif source is Car and source.puppet:
			return
	if shield > 0.0 and kind != "burn" and kind != "lava":
		if M:
			M.fx.sparks(center(), 6, Color(0.4, 0.8, 1.0))
		return
	if is_player and source is Car and source != self and not Net.online:
		amount *= Game.diff().dmg
	if source is Car and source.cloak > 0.0 and kind == "mg":
		amount *= 2.0
	if source is Car and source.dmg_mul != 1.0 and kind not in ["burn", "lava", "wall"]:
		amount *= source.dmg_mul
	if source is Car and not source.perks.is_empty():
		if source.sig_boost_t > 0.0 and kind not in ["mg", "ram", "burn", "lava", "wall"]:
			amount *= 1.5
		if source.has_perk("grudge") and M and M.nemesis == self:
			amount *= 1.4
		if source.has_perk("hot_barrels") and kind == "mg":
			var now := Time.get_ticks_msec() / 1000.0
			var h: Array = source.mg_heat.get(get_instance_id(), [now, now])
			if now - h[1] > 0.4:
				h = [now, now]
			h[1] = now
			source.mg_heat[get_instance_id()] = h
			if now - h[0] >= 2.0:
				burn = maxf(burn, 3.0)
				burn_by = source
	if has_perk("reactive") and amount > 30.0 and reactive_cd <= 0.0 and M:
		reactive_cd = 12.0
		shield = maxf(shield, 2.0)
		M.explode(center(), 9.0, 18.0, self, {"size": 1.2, "kind": "shock"})
	hp -= amount
	if is_player and OS.has_environment("MM_DEBUG"):
		print("DMG ", snappedf(amount, 0.1), " ", kind, " from ", (source.key if source is Car else "env"), " hp=", int(hp))
	last_dmg_t = 0.0
	if source is Car and source != self:
		last_attacker = source
	if flash:
		hit_flash = minf(1.0, hit_flash + 0.25)
	if source is Car and source.is_player and source != self and MatchScene.current:
		MatchScene.current.player_hit_enemy(self, amount, kind)
	if M and is_player and amount > 2.0:
		M.on_player_hit(amount)
	if hp <= 0.0:
		hp = 0.0
		_die(source)

## Freeze solid for t seconds: an ice shell grows over the car, a timer floats above
## it, and it shatters when time runs out. The player can wiggle the steering to
## break out sooner.
func freeze(t: float) -> void:
	if dead or shield > 0.0:
		return
	if is_player:
		t *= 0.7
	if frozen <= 0.0:
		frozen_max = t
		ice_node.scale = Vector3.ONE * 0.4
		create_tween().tween_property(ice_node, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var M = MatchScene.current
		if M:
			M.fx.frost_burst(center())
			if is_player:
				M.hud.big("FROZEN!  WIGGLE LEFT / RIGHT TO BREAK FREE", 1.4)
	else:
		frozen_max = maxf(frozen_max, frozen + t * 0.5)
	frozen = maxf(frozen, t) if frozen <= 0.0 else minf(frozen + t * 0.5, frozen_max)
	# slide on: a frozen car keeps sliding but loses grip
	linear_velocity *= 0.7

func _update_ice() -> void:
	var on := frozen > 0.0 and not dead
	if on != _was_frozen:
		_was_frozen = on
		ice_node.visible = on
		if not on and not dead:
			var M = MatchScene.current
			if M:
				M.fx.ice_shatter(center())
				Sfx.play("clink", global_position, 4.0, 0.6)
	if on:
		ice_label.text = "%.1f" % frozen
		var f := clampf(frozen / maxf(frozen_max, 0.01), 0.0, 1.0)
		ice_ring.scale = Vector3(f, 1.0, f) * maxf(body_len * 0.75, 2.0)
		ice_label.modulate = Color(0.7, 0.95, 1.0).lerp(Color(1, 1, 1), 1.0 - f)
		if is_player:
			var sgn := signf(inp.steer)
			if sgn != 0.0 and sgn != _wiggle_sign:
				_wiggle_sign = sgn
				frozen = maxf(0.0, frozen - 0.25)
				ice_node.rotation.y = randf_range(-0.04, 0.04)

func heal(amount: float) -> void:
	hp = minf(max_hp, hp + amount)

static func _ram_knock(attacker: Car, target: Car, dir: Vector3, push: float) -> void:
	if target.puppet or target.is_boss:
		return
	var k := (1.5 + push * 0.3 + (6.0 if attacker.boosting else 0.0)) * clampf(attacker.mass / target.mass, 0.5, 2.5)
	k = minf(k, 14.0)
	var d := Vector3(dir.x, 0.0, dir.z).normalized() + Vector3(0, 0.22, 0)
	target.apply_central_impulse(d.normalized() * k * target.mass)

## Extra panel denting from hard crashes, on top of the dents that follow armor loss.
var crash_dent := 0.0
## Passive perks (player, Endless Mayhem) and their timers.
var perks: Array = []
var upgrades := {}      # Endless Mayhem stacking upgrades: id -> level
var dmg_mul := 1.0
var sig_boost_t := 0.0
var reactive_cd := 0.0
var _scorch_t := 0.0
var mg_heat := {}   # target instance id -> [first hit time, last hit time] for Hot Barrels

func has_perk(p: String) -> bool:
	return p in perks
## Set when a wreck's fire has burnt out.
var wreck_out := false

func _crash_dent(closing: float) -> void:
	crash_dent = minf(1.0, crash_dent + clampf((closing - 10.0) / 50.0, 0.0, 0.35))

## True when a wall or building is right against the nose (or the tail when reversing).
func _touching_scenery(dir_sign: float) -> bool:
	var d := forward()
	d.y = 0.0
	var from := global_position + Vector3(0, 0.8, 0)
	var space := get_world_3d().direct_space_state
	# a fan of rays, so a car wedged at an angle against a wall counts too
	for ang in [0.0, 0.6, -0.6, 1.1, -1.1]:
		var dir := d.normalized().rotated(Vector3.UP, ang) * dir_sign
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * (3.6 if ang == 0.0 else 3.0), 1)
		q.exclude = [get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and hit.collider is StaticBody3D:
			return true
	return false

func _die(killer) -> void:
	if dead:
		return
	dead = true
	engine_force = 0.0
	inp.throttle = 0.0
	frozen = 0.0
	cloak = 0.0
	shield = 0.0
	flame_t = 0.0
	var M = MatchScene.current
	if puppet:
		set("freeze", false)
		linear_velocity = net_vel
	if M:
		M.on_car_died(self, killer)
	if is_player and Net.online and M and M.player == self:
		Net.send_died(killer.net_id if killer is Car and killer.puppet else 0)
	# wreck pops up and tumbles
	apply_central_impulse(Vector3(randf_range(-1.5, 1.5), 5.0, randf_range(-1.5, 1.5)) * mass)
	apply_torque_impulse(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * mass * 1.5)
	died.emit(self, killer)

func _on_body_entered(other: Node) -> void:
	if dead:
		return
	var M = MatchScene.current
	if M == null:
		return
	if other is Car:
		if Net.online:
			# online each machine only scores hits between its own car and the others
			if not is_player or other.dead:
				return
		elif other.get_instance_id() < get_instance_id():
			return
		var rel: Vector3 = prev_vel - other.prev_vel
		var closing := rel.length()
		if closing < 6.0:
			return
		var now := Time.get_ticks_msec() / 1000.0
		if now < float(_ram_cd.get(other.get_instance_id(), 0.0)):
			return
		_ram_cd[other.get_instance_id()] = now + 0.6
		var dir: Vector3 = (other.global_position - global_position).normalized()
		var my_push := maxf(0.0, prev_vel.dot(dir))
		var their_push := maxf(0.0, -other.prev_vel.dot(dir))
		var dmg_to_other: float = (closing * 0.9 + my_push * 0.8) * def.ram * clampf(mass / other.mass, 0.4, 2.5) * 0.55
		var dmg_to_me: float = (closing * 0.9 + their_push * 0.8) * other.def.ram * clampf(other.mass / mass, 0.4, 2.5) * 0.55
		# the car that drives into the other hits hardest; turbo rams hit harder still
		var my_cap := 30.0 + (25.0 if boosting else 0.0) + (10.0 if my_push > their_push else 0.0)
		var their_cap := 30.0 + (25.0 if other.boosting else 0.0) + (10.0 if their_push > my_push else 0.0)
		dmg_to_other = minf(dmg_to_other * (0.75 if boosting else 0.55), my_cap if not is_boss else 18.0)
		dmg_to_me = minf(dmg_to_me * (0.75 if other.boosting else 0.55), their_cap if not other.is_boss else 18.0)
		# the one that rams takes less back
		if my_push > their_push * 1.5:
			dmg_to_me *= 0.6
		elif their_push > my_push * 1.5:
			dmg_to_other *= 0.6
		if other.is_boss and not is_boss:
			dmg_to_other *= 0.5
		if has_perk("nitro"):
			dmg_to_other *= 1.35
		if other.has_perk("nitro"):
			dmg_to_me *= 1.35
		other.take_damage(dmg_to_other, self, "ram")
		take_damage(dmg_to_me, other, "ram")
		if has_perk("vampire"):
			hp = minf(max_hp, hp + dmg_to_other * 0.35)
		if other.has_perk("vampire"):
			other.hp = minf(other.max_hp, other.hp + dmg_to_me * 0.35)
		# knockback, worked out the same way for both cars: each is thrown by the other's
		# push, scaled by their weight ratio, so a heavy car on turbo throws a light one
		_ram_knock(self, other, dir, my_push)
		_ram_knock(other, self, -dir, their_push)
		_crash_dent(closing)
		other._crash_dent(closing)
		var p: Vector3 = (global_position + other.global_position) / 2.0 + Vector3(0, 1.0, 0)
		M.fx.sparks(p, int(clampf(closing, 10, 60)))
		M.fx.flash(p, Color(1, 0.7, 0.3), 3.0, 10.0, 0.2)
		Sfx.play("crunch", p, clampf(closing / 3.0 - 10.0, -10.0, 4.0))
		if is_player or other.is_player:
			M.shake(clampf(closing / 30.0, 0.2, 1.0))
			var pl: Car = self if is_player else other
			var dealt := dmg_to_other if is_player else dmg_to_me
			if dealt >= 22.0 and M.has_method("ram_callout"):
				M.ram_callout(pl, dealt, pl.boosting)
	else:
		var closing := prev_vel.length()
		if closing > 14.0:
			var p := global_position + prev_vel.normalized() * 2.0 + Vector3(0, 0.8, 0)
			M.fx.sparks(p, int(closing))
			Sfx.play("impact", p, -4.0)
			_crash_dent(closing * 0.8)
			if other.has_method("hit_by_car"):
				other.hit_by_car(self, closing)
			if closing > 22.0:
				take_damage((closing - 22.0) * 0.4, null, "wall", false)
			if is_player:
				M.shake(clampf(closing / 40.0, 0.15, 0.6))

# ------------------------------------------------------------------ weapons

func gun_points() -> Array:
	return build.guns

func muzzle(i: int) -> Vector3:
	var g: Vector3 = build.guns[i % build.guns.size()]
	return to_global(g + Vector3(0, 0.03, 0.8))

func special_point() -> Vector3:
	return to_global(build.muzzle_special)

func cycle_weapon(dirn: int) -> void:
	var order: Array = Data.WEAPON_ORDER
	var i := order.find(sel)
	for k in order.size():
		i = (i + dirn + order.size()) % order.size()
		var w: String = order[i]
		if has_ammo(w):
			sel = w
			return

func has_ammo(w: String) -> bool:
	if w == "mg":
		return true
	return sig.n >= 1 if w == "special" else weapons.get(w, 0) > 0

## Blow the car apart: the biggest body panels and two wheels fly off as physics debris.
func burst() -> void:
	var M = MatchScene.current
	if M == null:
		return
	var parts: Array = []
	for c in body_node.get_children():
		if c is MeshInstance3D:
			parts.append(c)
	parts.sort_custom(func(a, b): return a.get_aabb().get_volume() > b.get_aabb().get_volume())
	var n := mini(6 if not is_boss else 9, parts.size())
	var flying: Array = []
	for i in n:
		# skip the main hull so a wreck stays behind
		if i == 0:
			continue
		flying.append(parts[i])
	var wheels_off := 0
	for w in wheel_nodes:
		if wheels_off >= 2:
			break
		if w.get_child_count() > 0 and randf() < 0.7:
			flying.append(w.get_child(0))
			wheels_off += 1
	for mi in flying:
		var rb := RigidBody3D.new()
		rb.collision_layer = 8
		rb.collision_mask = 1
		rb.mass = 40.0
		M.add_child(rb)
		rb.global_position = mi.global_position
		mi.reparent(rb, true)
		var cs := CollisionShape3D.new()
		var sp := SphereShape3D.new()
		var sz := Vector3.ONE * 0.6
		if mi is MeshInstance3D:
			sz = mi.get_aabb().size * mi.scale
		sp.radius = clampf(maxf(sz.x, maxf(sz.y, sz.z)) * 0.35, 0.2, 1.6)
		cs.shape = sp
		rb.add_child(cs)
		var out: Vector3 = (mi.global_position - global_position)
		out.y = 0.0
		out = out.normalized() if out.length() > 0.05 else Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
		rb.linear_velocity = linear_velocity * 0.6 + out * randf_range(6.0, 14.0) + Vector3(0, randf_range(9.0, 17.0), 0)
		rb.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
		for m in [mi] + mi.find_children("*", "MeshInstance3D", true, false):
			if m is MeshInstance3D:
				MK.scorch(m, 0.9)
		var fl := FX.flames(0.6)
		fl.amount = 10
		fl.emitting = true
		rb.add_child(fl)
		get_tree().create_timer(9.0, false).timeout.connect(rb.queue_free)
	meshes = meshes.filter(func(m): return is_instance_valid(m) and body_node.is_ancestor_of(m))
