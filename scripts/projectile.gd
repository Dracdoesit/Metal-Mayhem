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

static var _mesh_cache := {}

func setup(owner_car: Car, k: String, pos: Vector3, dir: Vector3, tgt: Car = null, m := "fly", v0 := Vector3.ZERO) -> void:
	shooter = owner_car
	kind = k
	mode = m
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
	_build_visual()

func _build_visual() -> void:
	var col: Color = P.col
	var s: float = P.size
	var body := Node3D.new()
	add_child(body)
	if kind in ["napalm", "mortar"]:
		MK.add(body, MK.sphere(0.45 * s, 12), MK.glow(col, 4.0))
		MK.add(body, MK.sphere(0.7 * s, 12), MK.additive(col, 1.2, FX.tex_soft()), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)
	elif kind == "ricochet":
		MK.add(body, MK.sphere(0.5, 14), MK.metal(Color(0.15, 0.35, 0.2), 0.4))
		for i in 3:
			MK.add(body, MK.torus(0.48, 0.55), MK.glow(col, 4.0), Vector3.ZERO, Vector3(i * 1.0, i * 0.7, 0))
	elif kind == "drone":
		MK.add(body, MK.sphere(0.35, 10), MK.metal(Color(0.12, 0.1, 0.15), 0.4))
		MK.add(body, MK.sphere(0.16, 8), MK.glow(col, 8.0), Vector3(0, 0, 0.28))
		MK.add(body, MK.box(Vector3(1.0, 0.04, 0.2)), MK.metal(Color(0.2, 0.2, 0.2)), Vector3(0, 0.1, 0))
	elif kind == "ice":
		MK.add(body, MK.sphere(0.5, 12), MK.glow(col, 5.0), Vector3.ZERO, Vector3.ZERO, Vector3(1, 1, 2.2))
	elif kind == "shell":
		MK.add(body, MK.sphere(0.4, 10), MK.glow(col, 6.0), Vector3.ZERO, Vector3.ZERO, Vector3(1, 1, 2.5))
	else:
		# missile
		var bm := MK.metal(Color(0.75, 0.75, 0.72), 0.35)
		MK.add(body, MK.cyl(0.14 * s, 0.14 * s, 1.1 * s, 10), bm, Vector3.ZERO, Vector3(PI / 2, 0, 0))
		MK.add(body, MK.cyl(0.0, 0.14 * s, 0.35 * s, 10), MK.paint(col), Vector3(0, 0, 0.72 * s), Vector3(PI / 2, 0, 0))
		for i in 4:
			MK.add(body, MK.box(Vector3(0.02, 0.32 * s, 0.25 * s)), MK.paint(col.darkened(0.3)), Vector3(0, 0, -0.45 * s), Vector3(0, 0, i * PI / 2))
		MK.add(body, MK.sphere(0.22 * s, 8), MK.glow(Color(1, 0.8, 0.4), 12.0), Vector3(0, 0, -0.62 * s))
	trail_fx = FX.trail(col, s)
	trail_fx.emitting = true
	add_child(trail_fx)
	trail_fx.position = Vector3(0, 0, -0.7 * s)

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
			var to_t: Vector3 = (target.center() - from).normalized()
			var cur := vel.normalized()
			var nd := cur.slerp(to_t, clampf(P.turn * dt, 0.0, 1.0)).normalized()
			_speed = minf(P.max, _speed + 40.0 * dt)
			vel = nd * _speed
		else:
			_speed = minf(P.max, _speed + 30.0 * dt)
			vel = vel.normalized() * _speed
			# missiles hug the terrain a little so they don't sail over cars
			vel.y -= 2.0 * dt
	else:
		vel.y -= 26.0 * dt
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
			Sfx.play("clink", global_position, -6.0)
			return
		_detonate(hit.position, col if col is Car else null, col)
		return
	# proximity fuse for missiles
	if mode == "fly" and _arm <= 0.0:
		for c in M.cars:
			if c == shooter or c.dead:
				continue
			var rr := 1.6 + (3.0 if c.is_boss else 0.0)
			if c.center().distance_to(to) < rr:
				_detonate(to, c)
				return
	global_position = to
	if vel.length() > 0.1:
		look_at(to + vel, Vector3.UP if absf(vel.normalized().y) < 0.98 else Vector3.RIGHT)
		rotate_object_local(Vector3.UP, PI)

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
		get_tree().create_timer(1.6, false).timeout.connect(t.queue_free)
	queue_free()
