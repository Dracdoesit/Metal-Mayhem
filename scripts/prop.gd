class_name Prop
extends StaticBody3D
## Destructible scenery: explosive barrels, fuel tanks, scrap piles, containers, kiosks, billboards, scaffolds.

var kind := "barrel"
var hp := 30.0
var alive := true
var explosive := false
var drop := ""
var visual: Node3D
var shapes: Array[CollisionShape3D] = []

func setup(k: String, theme: Dictionary) -> void:
	# props char when wrecked, so they need the per-instance shader
	var was_static := MK.static_mode
	MK.static_mode = false
	_setup(k, theme)
	MK.static_mode = was_static

func _setup(k: String, theme: Dictionary) -> void:
	kind = k
	collision_layer = 4
	collision_mask = 0
	visual = Node3D.new()
	add_child(visual)
	match k:
		"barrel":
			hp = 12.0
			explosive = true
			var red := MK.paint(Color(0.7, 0.08, 0.04))
			MK.add(visual, MK.cyl(0.62, 0.62, 1.5, 18), red, Vector3(0, 0.75, 0))
			for y in [0.2, 0.75, 1.3]:
				MK.add(visual, MK.cyl(0.65, 0.65, 0.08, 18), MK.metal(Color(0.3, 0.28, 0.25)), Vector3(0, y, 0))
			MK.add(visual, MK.cyl(0.6, 0.6, 0.02, 18), MK.glow(Color(1.0, 0.75, 0.1), 3.0), Vector3(0, 1.51, 0))
			MK.add(visual, MK.box(Vector3(0.55, 0.4, 0.02)), MK.glow(Color(1.0, 0.65, 0.05), 2.5), Vector3(0, 0.85, 0.62))
			_shape_cyl(0.65, 1.5, Vector3(0, 0.75, 0))
		"tank":
			hp = 60.0
			explosive = true
			drop = "health"
			var tm := MK.surf(Color(0.78, 0.76, 0.7), {"metallic": 0.85, "roughness": 0.35, "grime": 0.55, "edge_wear": 0.4})
			MK.add(visual, MK.cyl(2.2, 2.2, 4.5, 24), tm, Vector3(0, 2.6, 0))
			MK.add(visual, MK.sphere(2.2, 24), tm, Vector3(0, 4.85, 0), Vector3.ZERO, Vector3(1, 0.35, 1))
			for a in 4:
				var x := cos(a * PI / 2) * 1.8
				var z := sin(a * PI / 2) * 1.8
				MK.add(visual, MK.cyl(0.15, 0.15, 0.8, 8), MK.metal(), Vector3(x, 0.4, z))
			MK.add(visual, MK.cyl(2.25, 2.25, 0.5, 24), MK.surf(Color(0.85, 0.65, 0.05), {"stripes": 0.6, "stripe_color": Color(0.05, 0.05, 0.05), "metallic": 0.4, "roughness": 0.5}), Vector3(0, 2.0, 0))
			MK.add(visual, MK.box(Vector3(1.4, 1.0, 0.03)), MK.glow(Color(1, 0.3, 0.05), 2.0), Vector3(0, 3.3, 2.2))
			_shape_cyl(2.2, 5.0, Vector3(0, 2.5, 0))
		"scrap":
			hp = 45.0
			drop = "weapon"
			for i in 9:
				var c := Color(randf_range(0.2, 0.6), randf_range(0.15, 0.35), randf_range(0.1, 0.3))
				MK.bb(visual, Vector3(randf_range(1.5, 3.5), randf_range(0.6, 1.4), randf_range(1.5, 3.5)), MK.surf(c, {"metallic": 0.7, "roughness": 0.6, "grime": 0.8, "edge_wear": 0.6}),
					Vector3(randf_range(-2, 2), 0.4 + i * 0.28, randf_range(-2, 2)), Vector3(randf_range(-0.4, 0.4), randf() * TAU, randf_range(-0.4, 0.4)))
			var wm := CarModels.wheel_mesh(0.6, 0.4)
			wm.position = Vector3(1.5, 0.6, 1.8)
			wm.rotation = Vector3(0.3, 0, 1.2)
			visual.add_child(wm)
			_shape_box(Vector3(5, 3, 5), Vector3(0, 1.5, 0))
		"container":
			hp = 80.0
			drop = "weapon"
			var cc: Color = [Color(0.65, 0.12, 0.08), Color(0.1, 0.3, 0.55), Color(0.15, 0.45, 0.25), Color(0.75, 0.45, 0.05)].pick_random()
			var cm := MK.surf(cc, {"metallic": 0.6, "roughness": 0.55, "grime": 0.55, "panel": 0.35, "edge_wear": 0.6, "tex_scale": 0.3})
			MK.bb(visual, Vector3(6.0, 2.7, 2.5), cm, Vector3(0, 1.35, 0), Vector3.ZERO, 0.06)
			MK.bb(visual, Vector3(6.0, 2.7, 2.5), MK.surf(cc.darkened(0.2), {"metallic": 0.6, "roughness": 0.55, "grime": 0.6, "panel": 0.35, "edge_wear": 0.6}), Vector3(0.3, 4.05, 0.1), Vector3(0, 0.05, 0), 0.06)
			if theme.get("ground", "") == "snow":
				MK.add(visual, MK.box(Vector3(6.1, 0.15, 2.6)), MK.surf(Color(0.92, 0.95, 1.0), {"roughness": 0.8, "grime": 0.0}), Vector3(0.3, 5.47, 0.1))
			_shape_box(Vector3(6.2, 5.4, 2.7), Vector3(0.15, 2.7, 0.05))
		"parked":
			# an ordinary parked car or van: blocks lanes, crumples and burns when shot up
			hp = 55.0
			explosive = true
			var van := randf() < 0.3
			var pc: Color = [Color(0.75, 0.75, 0.78), Color(0.1, 0.1, 0.12), Color(0.55, 0.08, 0.06), Color(0.12, 0.22, 0.45), Color(0.85, 0.85, 0.82), Color(0.3, 0.32, 0.3), Color(0.6, 0.5, 0.25)].pick_random()
			var paint := MK.surf(pc, {"metallic": 0.55, "roughness": 0.3, "grime": 0.25, "clearcoat": 0.6})
			var glass := StandardMaterial3D.new()
			glass.albedo_color = Color(0.08, 0.1, 0.12)
			glass.roughness = 0.05
			glass.metallic = 0.8
			var L := 5.0 if van else 4.4
			var W := 1.9 if van else 1.8
			MK.bb(visual, Vector3(W, 0.75, L), paint, Vector3(0, 0.65, 0), Vector3.ZERO, 0.12)
			if van:
				MK.bb(visual, Vector3(W - 0.04, 1.2, L * 0.75), paint, Vector3(0, 1.6, -L * 0.1), Vector3.ZERO, 0.1)
				MK.add(visual, MK.box(Vector3(W - 0.1, 0.6, 0.05)), glass, Vector3(0, 1.7, L * 0.27 + 0.02))
				MK.add(visual, MK.box(Vector3(W + 0.04, 0.5, 1.0)), glass, Vector3(0, 1.75, L * 0.18))
			else:
				MK.bb(visual, Vector3(W - 0.2, 0.6, L * 0.5), glass, Vector3(0, 1.28, -L * 0.05), Vector3.ZERO, 0.15)
				MK.bb(visual, Vector3(W - 0.18, 0.08, L * 0.42), paint, Vector3(0, 1.6, -L * 0.05), Vector3.ZERO, 0.04)
			# one tyre cylinder per axle and one light strip per end: few draw calls per car
			var tyre := MK.paint(Color(0.05, 0.05, 0.05))
			for sz in [-1, 1]:
				MK.add(visual, MK.cyl(0.36, 0.36, W + 0.08, 12), tyre, Vector3(0, 0.36, sz * L * 0.32), Vector3(0, 0, PI / 2))
			MK.add(visual, MK.box(Vector3(W * 0.8, 0.12, 0.04)), MK.glow(Color(1, 0.95, 0.8), 1.2), Vector3(0, 0.8, L * 0.5 + 0.01))
			MK.add(visual, MK.box(Vector3(W * 0.8, 0.12, 0.04)), MK.glow(Color(0.8, 0.05, 0.03), 1.5), Vector3(0, 0.85, -L * 0.5 - 0.01))
			_shape_box(Vector3(W, 1.9 if van else 1.6, L), Vector3(0, 0.95 if van else 0.8, 0))
			# only the body casts a shadow: keeps a street full of cars cheap to draw
			var first := true
			for mi in visual.find_children("*", "MeshInstance3D", true, false):
				if not first:
					(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				first = false
		"kiosk":
			hp = 30.0
			drop = "weapon"
			MK.bb(visual, Vector3(3.0, 0.3, 3.0), MK.metal(Color(0.2, 0.2, 0.22)), Vector3(0, 0.15, 0))
			var gm := StandardMaterial3D.new()
			gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			gm.albedo_color = Color(0.4, 0.7, 0.9, 0.25)
			gm.roughness = 0.05
			gm.metallic = 0.5
			MK.add(visual, MK.box(Vector3(2.8, 2.4, 2.8)), gm, Vector3(0, 1.5, 0))
			MK.bb(visual, Vector3(3.2, 0.4, 3.2), MK.metal(Color(0.15, 0.15, 0.18)), Vector3(0, 2.9, 0))
			var nc: Color = [Color(1, 0.15, 0.8), Color(0.1, 0.9, 1.0), Color(1, 0.7, 0.1)].pick_random()
			MK.add(visual, MK.box(Vector3(3.22, 0.12, 3.22)), MK.glow(nc, 6.0), Vector3(0, 2.72, 0))
			_shape_box(Vector3(3.0, 3.1, 3.0), Vector3(0, 1.55, 0))
		"billboard":
			hp = 50.0
			drop = "weapon"
			for x in [-2.5, 2.5]:
				MK.add(visual, MK.cyl(0.25, 0.3, 8.0, 10), MK.metal(Color(0.25, 0.25, 0.27)), Vector3(x, 4.0, 0))
			MK.bb(visual, Vector3(9.0, 4.5, 0.5), MK.metal(Color(0.1, 0.1, 0.12)), Vector3(0, 9.5, 0))
			var nc2: Color = [Color(1, 0.15, 0.8), Color(0.1, 0.9, 1.0), Color(1, 0.7, 0.1)].pick_random()
			var screen := MK.surf(nc2 * 0.4, {"emission": nc2, "emission_energy": 2.5, "panel": 0.25, "roughness": 0.3, "grime": 0.1})
			MK.add(visual, MK.box(Vector3(8.4, 3.9, 0.05)), screen, Vector3(0, 9.5, 0.28))
			MK.add(visual, MK.box(Vector3(8.4, 3.9, 0.05)), screen, Vector3(0, 9.5, -0.28))
			_shape_box(Vector3(6.0, 7.5, 1.0), Vector3(0, 3.75, 0))
		"scaffold":
			hp = 40.0
			drop = "weapon"
			var sm := MK.surf(Color(0.85, 0.5, 0.08), {"metallic": 0.7, "roughness": 0.5, "grime": 0.5, "edge_wear": 0.6})
			for x in [-2.0, 2.0]:
				for z in [-2.0, 2.0]:
					MK.add(visual, MK.cyl(0.12, 0.12, 9.0, 8), sm, Vector3(x, 4.5, z))
			for y in [1.0, 3.5, 6.0, 8.5]:
				MK.bb(visual, Vector3(4.4, 0.2, 4.4), MK.metal(Color(0.3, 0.3, 0.3)), Vector3(0, y, 0))
				CarModels.tube(visual, Vector3(-2, y, -2), Vector3(2, y + 2.5, 2), 0.08, sm)
			_shape_box(Vector3(4.4, 9.0, 4.4), Vector3(0, 4.5, 0))

func _shape_box(size: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = pos
	add_child(cs)
	shapes.append(cs)

func _shape_cyl(r: float, h: float, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = r
	c.height = h
	cs.shape = c
	cs.position = pos
	add_child(cs)
	shapes.append(cs)

func take_hit(dmg: float, source) -> void:
	if not alive:
		return
	hp -= dmg
	if hp <= 0.0:
		destroy(source)

func hit_by_car(car: Car, spd: float) -> void:
	if kind == "barrel" and spd > 8.0:
		destroy(car)
	elif spd > 16.0:
		take_hit((spd - 12.0) * car.def.ram * 1.5, car)

func destroy(source) -> void:
	if not alive:
		return
	alive = false
	var M = MatchScene.current
	for s in shapes:
		s.set_deferred("disabled", true)
	var center := global_position + Vector3(0, 1.5, 0)
	if M:
		if explosive:
			var big := kind == "tank"
			M.explode(center, 14.0 if big else 9.0, 55.0 if big else 32.0, source, {"size": 2.2 if big else 1.4, "kind": "barrel"})
		else:
			M.fx.explosion(center, 1.0)
			M.fx.sparks(center, 50)
			Sfx.play("crunch", center, 2.0)
		if drop != "":
			M.spawn_drop(global_position, drop)
	# leave rubble: flatten and char the visual
	var tw := create_tween()
	tw.tween_property(visual, "scale", Vector3(1.15, 0.18, 1.15), 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	for mi in visual.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).set_instance_shader_parameter("char_amount", 0.85)
	if kind == "kiosk" or kind == "barrel":
		tw.tween_callback(visual.hide)
