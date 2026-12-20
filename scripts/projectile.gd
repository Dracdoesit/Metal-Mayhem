class_name Projectile
extends Node3D
## Missiles, shells, drones, lobbed bombs and bouncing bombs.

var shooter: Car
var kind := "homing"
var P: Dictionary
var vel := Vector3.ZERO
var target: Car
var life := 3.0
var mode := "fly"   # fly, lob, bounce
var bounces := 0
var trail_fx: GPUParticles3D
var _speed := 50.0
var _arm := 0.08
var _flame: MeshInstance3D
var _body: Node3D
var _t := 0.0
var _wobble := 0.0
var trail2: GPUParticles3D
var _phase := 0.0
var _spin := Vector3.ZERO
var los := true          # clear line to the target at launch (same road)

static var _mesh_cache := {}

func setup(owner_car: Car, k: String, pos: Vector3, dir: Vector3, tgt: Car = null, m := "fly", v0 := Vector3.ZERO) -> void:
	shooter = owner_car
	kind = k
	mode = m
	add_to_group("proj")
	P = Data.PROJ.get(k, {"spd": 30.0, "max": 30.0, "turn": 0.0, "dmg": 30.0, "splash": 8.0, "life": 6.0, "home": false, "size": 1.0, "col": Color(1, 0.6, 0.2)})
	position = pos
	target = tgt
	life = P.life
	_speed = P.spd
	if mode == "fly":
		vel = dir.normalized() * _speed
	else:
		vel = v0
		life = 8.0 if mode == "lob" else 3.2
	_phase = randf() * TAU
	_build_visual()
	# missiles read better from the chase camera a size up
	if _body and kind in ["homing", "fire", "power", "bossmis"]:
		_body.scale = Vector3.ONE * 1.4

func _build_visual() -> void:
	var col: Color = P.col
	var s: float = P.size
	var body := Node3D.new()
	add_child(body)
	if kind == "napalm":
		# a fuel canister with a burning rag, tumbling end over end
		_body = body
		_spin = Vector3(randf_range(7.0, 10.0), randf_range(-2.0, 2.0), randf_range(-3.0, 3.0))
		MK.add(body, MK.cyl(0.32, 0.32, 0.9, 14), MK.paint(Color(0.7, 0.08, 0.05)))
		MK.add(body, MK.cyl(0.33, 0.33, 0.14, 14), MK.surf(Color(0.9, 0.7, 0.05), {"stripes": 0.12, "stripe_color": Color(0.05, 0.05, 0.05), "roughness": 0.5}))
		MK.add(body, MK.cyl(0.08, 0.1, 0.22, 8), MK.metal(Color(0.3, 0.3, 0.3)), Vector3(0, 0.55, 0))
		MK.add(body, MK.sphere(0.24, 8), MK.additive(Color(1.0, 0.5, 0.1), 3.0, FX.tex_soft()), Vector3(0, 0.75, 0), Vector3.ZERO, Vector3.ONE, false)
		var fl := FX.flames(0.6)
		fl.emitting = true
		fl.position = Vector3(0, 0.7, 0)
		body.add_child(fl)
		trail_fx = FX.missile_trail("fire", 0.8)
		trail_fx.emitting = true
		add_child(trail_fx)
		return
	elif kind == "mortar":
		MK.add(body, MK.sphere(0.45 * s, 12), MK.glow(col, 4.0))
		MK.add(body, MK.sphere(0.7 * s, 12), MK.additive(col, 1.2, FX.tex_soft()), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)
	elif kind == "ricochet":
		_body = body
		_spin = Vector3(14.0, 3.0, 6.0)
		MK.add(body, MK.sphere(0.5, 14), MK.metal(Color(0.15, 0.35, 0.2), 0.4))
		for i in 3:
			MK.add(body, MK.torus(0.48, 0.55), MK.glow(col, 4.0), Vector3.ZERO, Vector3(i * 1.0, i * 0.7, 0))
		for i in 6:
			var a := TAU * i / 6.0
			MK.add(body, MK.cyl(0.0, 0.1, 0.3, 6), MK.metal(Color(0.6, 0.6, 0.6)), Vector3(sin(a), 0, cos(a)) * 0.55, Vector3(PI / 2, a, 0))
	elif kind == "drone":
		MK.add(body, MK.sphere(0.35, 10), MK.metal(Color(0.12, 0.1, 0.15), 0.4))
		MK.add(body, MK.sphere(0.16, 8), MK.glow(col, 8.0), Vector3(0, 0, 0.28))
		MK.add(body, MK.box(Vector3(1.0, 0.04, 0.2)), MK.metal(Color(0.2, 0.2, 0.2)), Vector3(0, 0.1, 0))
	elif kind == "ice":
		# a spinning ice crystal with a frost glow and a snowy trail
		_body = body
		_spin = Vector3(0, 0, 10.0)
		var ice := MK.glass()
		MK.add(body, MK.cyl(0.0, 0.32, 0.9, 6), MK.glow(col, 3.0), Vector3(0, 0, 0.45), Vector3(PI / 2, 0, 0))
		MK.add(body, MK.cyl(0.32, 0.0, 0.6, 6), MK.glow(col.lightened(0.3), 3.0), Vector3(0, 0, -0.3), Vector3(PI / 2, 0, 0))
		for i in 3:
			var a := TAU * i / 3.0
			MK.add(body, MK.cyl(0.0, 0.12, 0.5, 5), ice, Vector3(sin(a) * 0.3, cos(a) * 0.3, 0), Vector3(0, 0, -a))
		MK.add(body, MK.sphere(0.8, 10), MK.additive(col, 1.0, FX.tex_soft()), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)
		trail_fx = FX.missile_trail("white", 0.7)
		trail_fx.emitting = true
		add_child(trail_fx)
		return
	elif kind == "shell":
		MK.add(body, MK.sphere(0.4, 10), MK.glow(col, 6.0), Vector3.ZERO, Vector3.ZERO, Vector3(1, 1, 2.5))
	else:
		_missile(body, col, s)
		return
	trail_fx = FX.trail(col, s)
	trail_fx.emitting = true
	add_child(trail_fx)
	trail_fx.position = Vector3(0, 0, -0.7 * s)

## Three missile families that read differently at a glance:
##   homing (and boss missiles): slim white dart, red fins, long white smoke, weaving flight
##   fire (and Hellfire): stubby glowing rocket wrapped in flame, no smoke, dead straight
##   power: fat yellow-and-black warhead, huge booster flame, thick dark smoke
func _missile(body: Node3D, col: Color, s: float) -> void:
	_body = body
	var fam := "white"
	if kind in ["fire", "hell"]:
		fam = "fire"
	elif kind == "power":
		fam = "heavy"
	var tail_z := -0.62 * s
	match fam:
		"white":
			var bm := MK.paint(Color(0.92, 0.92, 0.9))
			MK.add(body, MK.cyl(0.11 * s, 0.11 * s, 1.3 * s, 10), bm, Vector3.ZERO, Vector3(PI / 2, 0, 0))
			MK.add(body, MK.cyl(0.0, 0.11 * s, 0.4 * s, 10), MK.paint(col), Vector3(0, 0, 0.85 * s), Vector3(PI / 2, 0, 0))
			MK.add(body, MK.cyl(0.115 * s, 0.115 * s, 0.08 * s, 10), MK.paint(col), Vector3(0, 0, 0.3 * s), Vector3(PI / 2, 0, 0))
			for i in 4:
				MK.add(body, MK.box(Vector3(0.02, 0.36 * s, 0.3 * s)), MK.paint(col), Vector3(0, 0, -0.5 * s), Vector3(0, 0, i * PI / 2 + PI / 4))
				MK.add(body, MK.box(Vector3(0.015, 0.2 * s, 0.12 * s)), MK.paint(col.darkened(0.2)), Vector3(0, 0, 0.45 * s), Vector3(0, 0, i * PI / 2 + PI / 4))
			tail_z = -0.7 * s
			_wobble = 1.0
		"fire":
			MK.add(body, MK.cyl(0.17 * s, 0.17 * s, 0.8 * s, 10), MK.paint(Color(0.25, 0.08, 0.05)), Vector3.ZERO, Vector3(PI / 2, 0, 0))
			MK.add(body, MK.sphere(0.2 * s, 10), MK.glow(col, 6.0), Vector3(0, 0, 0.42 * s), Vector3.ZERO, Vector3(1, 1, 1.6))
			MK.add(body, MK.sphere(0.45 * s, 10), MK.additive(col, 1.6, FX.tex_soft()), Vector3(0, 0, 0.2 * s), Vector3.ZERO, Vector3(1, 1, 2.0), false)
			for i in 3:
				MK.add(body, MK.box(Vector3(0.02, 0.28 * s, 0.22 * s)), MK.paint(col), Vector3(0, 0, -0.35 * s), Vector3(0, 0, i * TAU / 3))
			tail_z = -0.45 * s
		"heavy":
			MK.add(body, MK.cyl(0.2 * s, 0.2 * s, 1.2 * s, 12), MK.paint(Color(0.12, 0.12, 0.13)), Vector3.ZERO, Vector3(PI / 2, 0, 0))
			for k in 3:
				MK.add(body, MK.cyl(0.205 * s, 0.205 * s, 0.12 * s, 12), MK.paint(col), Vector3(0, 0, (-0.3 + k * 0.3) * s), Vector3(PI / 2, 0, 0))
			MK.add(body, MK.cyl(0.0, 0.2 * s, 0.5 * s, 12), MK.paint(col), Vector3(0, 0, 0.85 * s), Vector3(PI / 2, 0, 0))
			MK.add(body, MK.sphere(0.06 * s, 8), MK.glow(Color(1, 0.1, 0.05), 10.0), Vector3(0, 0, 1.12 * s))
			for i in 4:
				MK.add(body, MK.box(Vector3(0.03, 0.55 * s, 0.4 * s)), MK.paint(Color(0.12, 0.12, 0.13)), Vector3(0, 0, -0.5 * s), Vector3(0, 0, i * PI / 2))
			tail_z = -0.65 * s
	# exhaust: a bright core and a flickering additive flame cone
	MK.add(body, MK.sphere(0.12 * s, 8), MK.glow(Color(1, 0.9, 0.6), 14.0), Vector3(0, 0, tail_z))
	_flame = MeshInstance3D.new()
	_flame.mesh = MK.cyl(0.0, 0.14 * s * (1.8 if fam == "heavy" else 1.0), 1.0 * s, 10)
	_flame.material_override = MK.additive(Color(1.0, 0.6, 0.2) if fam != "white" else Color(1.0, 0.8, 0.5), 3.0, FX.tex_soft())
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flame.rotation = Vector3(-PI / 2, 0, 0)
	_flame.position = Vector3(0, 0, tail_z - 0.5 * s)
	body.add_child(_flame)
	trail_fx = FX.missile_trail(fam, s)
	trail_fx.emitting = true
	add_child(trail_fx)
	trail_fx.position = Vector3(0, 0, tail_z - 0.2 * s)
	if fam == "heavy":
		trail2 = FX.missile_trail("fire", s * 1.3)
		trail2.emitting = true
		add_child(trail2)
		trail2.position = Vector3(0, 0, tail_z - 0.1 * s)
	if MatchScene.current:
		MatchScene.current.fx.flash(position, Color(1, 0.7, 0.3), 4.0 if fam != "heavy" else 9.0, 8.0)

func _process(dt: float) -> void:
	if _body == null or mode != "fly":
		return
	if kind == "ice":
		_body.rotation.z += dt * 10.0
		return
	_t += dt
	# spin about the flight axis, flame flicker, and a weave for homing darts
	_body.rotation.z += dt * (9.0 if _wobble > 0.0 else 4.0)
	if _flame:
		var f := 0.75 + 0.5 * absf(sin(_t * 47.0)) + randf() * 0.2
		_flame.scale = Vector3(1.0, f, 1.0)
	if _wobble > 0.0:
		_body.position = Vector3(sin(_t * 11.0) * 0.08, cos(_t * 9.0) * 0.06, 0)

func _physics_process(dt: float) -> void:
	var M = MatchScene.current
	if M == null:
		queue_free()
		return
	life -= dt
	_arm -= dt
	if life <= 0.0:
		_detonate(global_position, null)
		return
	var from := global_position
	if mode == "fly":
		if P.home and is_instance_valid(target) and not target.dead and target.cloak <= 0.0:
			# lead the target: aim where it will be when the missile gets there
			var tc: Vector3 = target.center()
			var eta := tc.distance_to(from) / maxf(_speed, 1.0)
			var aim: Vector3 = tc + target.linear_velocity * clampf(eta, 0.0, 1.5)
			var to_t: Vector3 = (aim - from).normalized()
			var cur := vel.normalized()
			# homing darts curve in quickly; they steer harder the closer they get, so they don't orbit
			var age: float = P.life - life
			var dist := tc.distance_to(from)
			var turn: float = P.turn * (clampf(age / 0.35, 0.6, 1.0) if kind == "homing" else 1.0) * (1.0 + clampf((25.0 - dist) / 10.0, 0.0, 2.0))
			if is_instance_valid(shooter) and not shooter.is_player and kind in ["homing", "fire", "power"]:
				turn *= 0.55     # enemy missiles stay dodgeable
			if not los:
				turn *= 0.45     # round the corner: it tries, but buildings get in the way
			var nd := cur.slerp(to_t, clampf(turn * dt, 0.0, 1.0)).normalized()
			_speed = minf(P.max, _speed + 40.0 * dt)
			vel = nd * _speed
		else:
			_speed = minf(P.max, _speed + 30.0 * dt)
			vel = vel.normalized() * _speed
			# missiles hug the terrain a little so they don't sail over cars
			vel.y -= 2.0 * dt
	else:
		vel.y -= 26.0 * dt
	if kind == "homing" and mode == "fly":
		# a weave on top of the steering: the dart snakes side to side and up and down
		var age2: float = P.life - life
		var near := 1.0
		if is_instance_valid(target):
			near = clampf((target.center().distance_to(from) - 6.0) / 25.0, 0.0, 1.0)
		near *= clampf(age2 / 0.3, 0.0, 1.0)
		var side := vel.cross(Vector3.UP).normalized()
		var up := side.cross(vel).normalized()
		vel += (side * sin(age2 * 7.0 + _phase) * 14.0 + up * cos(age2 * 5.0 + _phase) * 5.0) * dt * near
		vel = vel.normalized() * _speed
	var to := from + vel * dt
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 2 | 4)
	if is_instance_valid(shooter):
		q.exclude = [shooter.get_rid()]
	var hit := space.intersect_ray(q)
	if hit:
		var col = hit.collider
		if mode == "bounce" and not (col is Car):
			var n: Vector3 = hit.normal
			vel = vel.bounce(n) * 0.72
			global_position = hit.position + n * 0.3
			bounces += 1
			_spin = Vector3(randf_range(-20, 20), randf_range(-20, 20), randf_range(-20, 20))
			M.fx.sparks(global_position, 18, Color(0.5, 1.0, 0.6))
			M.fx.flash(global_position, Color(0.4, 1.0, 0.5), 3.0, 8.0, 0.15)
			Sfx.play("clink", global_position, -6.0)
			return
		_detonate(hit.position, col if col is Car else null, col)
		return
	# proximity fuse for missiles
	if mode == "fly" and _arm <= 0.0:
		for c in M.cars:
			if c == shooter or c.dead:
				continue
			var rr := 2.6 + (3.0 if c.is_boss else 0.0)
			if c.center().distance_to(to) < rr:
				_detonate(to, c)
				return
	global_position = to
	if mode != "fly":
		if _body and _spin != Vector3.ZERO:
			_body.rotation += _spin * dt
		return
	if vel.length() > 0.1:
		look_at(to + vel, Vector3.UP if absf(vel.normalized().y) < 0.98 else Vector3.RIGHT)
		rotate_object_local(Vector3.UP, PI)

## Homing missiles look ahead: a wall or building between them and the target makes them
## climb over it rather than fly into it.
func _avoid(from: Vector3, dt: float, dist: float) -> void:
	var look := minf(18.0, dist - 3.0)
	if look < 4.0:
		return
	var q := PhysicsRayQueryParameters3D.create(from, from + vel.normalized() * look, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit and not (hit.collider is Car):
		vel = (vel.normalized() + Vector3(0, 2.2 * dt * 6.0, 0)).normalized() * _speed

func _detonate(pos: Vector3, direct: Car, collider = null) -> void:
	var M = MatchScene.current
	if M == null:
		queue_free()
		return
	M.projectile_hit(self, pos, direct, collider)
	if trail_fx:
		# leave the smoke trail behind to fade
		var t := trail_fx
		var gp := t.global_position
		remove_child(t)
		M.fx.add_child(t)
		t.global_position = gp
		t.emitting = false
		get_tree().create_timer(2.8, false).timeout.connect(t.queue_free)
	if trail2:
		trail2.queue_free()
	queue_free()
