extends SceneTree
## Run after import with godot --headless --script tools/qa/vehicle_materials.gd

func _initialize() -> void:
	_check.call_deferred()

func _check() -> void:
	var data = load("res://scripts/data.gd")
	var failed := false
	for key in data.DRIVER_KEYS:
		var d: Dictionary = data.DRIVERS[key]
		var car := CarModels.build(d.style, d)
		var copies := {}
		for wheel in car.wheels:
			if wheel.style != "hidden":
				car.root.add_child(CarModels.wheel_mesh(wheel.r, wheel.w, wheel.style))
		for mi in car.root.find_children("*", "MeshInstance3D", true, false):
			MK.damage_material(mi, copies)
		var count := 0
		for src in copies:
			if src.shader != MK._shader:
				continue
			copies[src].set_shader_parameter("char_amount", 0.85)
			if src.get_shader_parameter("char_amount"):
				push_error("Damage reached shared material on " + key)
				failed = true
			count += 1
		if count < 3 or car.root.find_child("Body_" + d.style, true, false) == null:
			push_error("Missing body or damage surfaces on " + key)
			failed = true
		print(key, " isolated materials: ", count)
		car.root.free()
	quit(1 if failed else 0)
