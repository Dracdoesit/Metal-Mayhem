class_name RayWheel
extends RayCast3D
## One raycast wheel: a spring-damper suspension with anti-roll, and a per-wheel grip budget
## shared between driving, braking and cornering (a friction circle). When the budget runs
## out the tire slides, which is what makes drifts and spin-outs happen.
##
## The approach follows the Wheel script of godot-vehicle by Serban Andrei
## (https://github.com/Seerban/godot-vehicle, MIT licence, see third_party/godot-vehicle-LICENSE.txt):
## raycast suspension, grip that scales with the load on the tire, and accel/brake eating into
## lateral grip. It is rewritten here for Metal Mayhem's cars, timestep and arcade assists.

var car: RigidBody3D
var radius := 0.45
var rest := 0.5               # suspension travel
var stiffness := 40000.0      # N per metre of compression
var damping := 3000.0         # N per m/s of suspension speed
var antiroll := 0.0           # N per unit of compression difference with the mirror wheel
var front := false
var mirror: RayWheel
var visual: Node3D            # tire mesh, child of this node
var side_sign := 1.0          # +1 right side, -1 left (spin direction of the mirrored mesh)

# set by the car every physics step
var drive_force := 0.0        # N along the tire's forward direction
var brake_force := 0.0        # N opposing rolling
var mu := 1.5                 # friction coefficient: grip budget = mu * load
var lat_rate := 12.0          # how hard the tire fights sideways sliding (1/s per kg share)
var mass_share := 400.0

# state, readable by the car
var contact := false
var compression := 0.0        # 0..1 of travel
var load := 0.0
var slip := 0.0               # 0 = full grip, 1+ = sliding
var hit_point := Vector3.ZERO
var ground_normal := Vector3.UP
var _spin := 0.0

func setup(c: RigidBody3D, mount: Vector3, r: float, travel: float, is_front: bool) -> void:
	car = c
	radius = r
	rest = travel
	front = is_front
	position = mount
	target_position = Vector3(0, -(rest + radius), 0)
	collision_mask = 1
	add_exception(car)
	enabled = true
	side_sign = 1.0 if mount.x >= 0.0 else -1.0

func is_in_contact() -> bool:
	return contact

func step(dt: float) -> void:
	force_raycast_update()
	contact = is_colliding()
	var up := car.global_basis.y
	var reach := rest + radius
	var dist := reach
	if contact:
		hit_point = get_collision_point()
		ground_normal = get_collision_normal()
		dist = clampf((global_position - hit_point).dot(up), 0.0, reach)
		var x := reach - dist
		compression = x / rest
		var r_pos := hit_point - car.global_position
		var pv := car.linear_velocity + car.angular_velocity.cross(r_pos)
		var f := stiffness * x - damping * pv.dot(up)
		if mirror:
			f += (compression - mirror.compression) * antiroll
		# bump stop: the last 10% of travel gets very stiff instead of bottoming through
		if compression > 0.9:
			f += (compression - 0.9) * stiffness * 6.0 * rest
		f = maxf(f, 0.0)
		load = f
		car.apply_force(up * f, r_pos)
		# tire frame on the ground plane
		var fwd := global_basis.z
		fwd = (fwd - ground_normal * fwd.dot(ground_normal)).normalized()
		var side := ground_normal.cross(fwd).normalized()
		var v_fwd := pv.dot(fwd)
		var v_side := pv.dot(side)
		var budget := mu * load
		var f_long := drive_force
		if brake_force > 0.0:
			f_long -= clampf(v_fwd * mass_share * 8.0, -brake_force, brake_force)
		f_long = clampf(f_long, -budget, budget)
		# whatever driving and braking use is no longer available for cornering
		var lat_budget := sqrt(maxf(budget * budget - f_long * f_long, 0.0))
		var f_lat := -v_side * mass_share * lat_rate
		slip = absf(f_lat) / maxf(lat_budget, 1.0)
		f_lat = clampf(f_lat, -lat_budget, lat_budget)
		car.apply_force(fwd * f_long + side * f_lat, r_pos)
		_spin += v_fwd / radius * dt
	else:
		compression = 0.0
		load = 0.0
		slip = 0.0
		_spin += drive_force * 0.00002 * dt
	if visual:
		visual.position = Vector3(0, -(dist - radius), 0)
		visual.rotation.x = _spin * side_sign
