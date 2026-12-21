class_name CarModels
## Procedural vehicle bodies. Every car faces +Z. Returns a dictionary describing the build:
## { root: Node3D, wheels: [{pos, r, w, front, drive}], guns: [Vector3], muzzle_special: Vector3,
##   turret: Node3D or null, glow_nodes: [], head: [Vector3], tail: [Vector3], exhaust: [Vector3] }

static func tube(p: Node3D, a: Vector3, b: Vector3, r: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = MK.cyl(r, r, a.distance_to(b), 8)
	mi.material_override = mat
	p.add_child(mi)
	mi.position = (a + b) / 2.0
	var dir := (b - a).normalized()
	var up := Vector3.UP
	if absf(dir.dot(up)) > 0.99:
		mi.basis = Basis.IDENTITY if dir.y > 0 else Basis(Vector3.RIGHT, PI)
	else:
		var axis := up.cross(dir).normalized()
		mi.basis = Basis(axis, up.angle_to(dir))
	return mi

# Share immutable geometry only. Suspension, steering and debris still own their nodes.
static var _wheel_cache := {}

static func wheel_mesh(r: float, w: float, style := "std") -> Node3D:
	var key := Vector3(r, w, 1.0 if style == "chrome" else 0.0)
	if not _wheel_cache.has(key):
		_wheel_cache[key] = _make_wheel(r, w, style)
	var n := Node3D.new()
	var tire := MeshInstance3D.new()
	tire.mesh = _wheel_cache[key]
	tire.name = "tire"
	n.add_child(tire)
	return n

# Revolve a section from the inner face to the outer face around the axle (+X).
# Each strip has its own normals so the rim lip retains a machined edge.
static func _turn(st: SurfaceTool, profile: PackedVector2Array, steps: int) -> void:
	for j in range(1, profile.size()):
		var delta := (profile[j] - profile[j - 1]).normalized()
		for i in steps:
			for k in [0, 1, 3, 0, 3, 2]:
				var p := profile[j - 1 + (k & 1)]
				var angle: float = TAU * (i + (k >> 1)) / steps
				var radial := Vector3(0, cos(angle), sin(angle))
				st.set_normal(radial * delta.x - Vector3.RIGHT * delta.y)
				st.set_uv(Vector2(p.x, angle / TAU))
				st.set_tangent(Plane(Vector3(0, -sin(angle), cos(angle)), 1))
				st.add_vertex(Vector3.RIGHT * p.x + radial * p.y)

static func _make_wheel(r: float, w: float, style: String) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st := SurfaceTool.new()
	var h := w * 0.5
	var chrome := style == "chrome"
	var spokes := 8 if chrome else 5
	var segments := 40 if chrome else 32
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(MK.rubber())
	_turn(st, [Vector2(-h,0.57*r), Vector2(-h,0.83*r), Vector2(-0.94*h,0.91*r),
		Vector2(-0.78*h,0.96*r), Vector2(0.78*h,0.96*r), Vector2(0.94*h,0.91*r),
		Vector2(h,0.83*r), Vector2(h,0.77*r), Vector2(0.98*h,0.75*r),
		Vector2(h,0.73*r), Vector2(h,0.57*r)], segments)
	st.index()
	var tread := MK.box(Vector3(w*0.44, r*0.06, r*0.16))
	for i in 24:
		var spin := Basis(Vector3.RIGHT, TAU * i / 24.0)
		for side in [-1, 1]:
			var pos := Vector3(side*h*0.46, r*0.968, 0)
			st.append_from(tread, 0, Transform3D(spin * Basis(Vector3.UP, side*0.28), spin * pos))
	st.commit(mesh)

	# Recessed brake disc, central hub and lug nuts.
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(MK.metal(Color(0.16,0.18,0.21), 0.42))
	var axle := Basis(Vector3.BACK, PI / 2)
	st.append_from(MK.cyl(r*0.61,r*0.61,w*0.76,segments), 0, Transform3D(axle,Vector3.LEFT*h*0.24))
	var lug := MK.cyl(r*0.03,r*0.03,w*0.08,6)
	for i in 5:
		var a := TAU * i / 5
		st.append_from(lug, 0, Transform3D(axle,Vector3(h*1.12,cos(a)*r*0.13,sin(a)*r*0.13)))
	st.commit(mesh)

	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(MK.chrome() if chrome else MK.metal(Color(0.56,0.58,0.62), 0.3))
	_turn(st, [Vector2(-h,0.60*r),Vector2(h,0.60*r),Vector2(h*1.06,0.58*r),
		Vector2(h*1.06,0.54*r),Vector2(h*0.94,0.52*r),Vector2(h*0.50,0.52*r)], segments)
	st.index()
	st.append_from(MK.cyl(r*0.2,r*0.18,w*0.32,segments), 0, Transform3D(axle,Vector3.RIGHT*h*0.80))
	st.append_from(MK.cyl(r*0.08,r*0.09,w*0.07,12), 0, Transform3D(axle,Vector3.RIGHT*h*1.14))
	var spoke := MK.box(Vector3(w*0.13,r*0.43,r*(0.065 if chrome else 0.13)))
	for i in spokes:
		var spin := Basis(Vector3.RIGHT, TAU * i / spokes)
		var pos := Vector3(h*0.85,r*0.35,0)
		st.append_from(spoke, 0, Transform3D(spin * Basis(Vector3.RIGHT,0.16), spin * pos))
	st.commit(mesh)
	return mesh

static func build(style: String, d: Dictionary) -> Dictionary:
	var root := Node3D.new()
	root.name = "Body"
	var col: Color = d.color
	var glow: Color = d.glow
	var P := MK.auto_paint(col)
	var P2 := MK.auto_paint(col.darkened(0.45))
	var M := MK.metal()
	var DK := MK.metal(Color(0.09, 0.09, 0.1), 0.6)
	var CH := MK.chrome()
	var GL := MK.cabin_glass()
	var GW := MK.glow(glow, 5.0)
	var HL := MK.glow(Color(1.0, 0.95, 0.85), 7.0)
	var TL := MK.glow(Color(1.0, 0.06, 0.03), 5.0)
	var r := {"root": root, "wheels": [], "guns": [], "muzzle_special": Vector3(0, 1.2, 2.5), "turret": null,
		"head": [], "tail": [], "exhaust": [], "glow": glow}
	match style:
		"muscle":
			MK.add(root, MK.taper(2.2, 4.8, 2.05, 4.6, 0.6), P, Vector3(0, 0.38, 0))
			MK.add(root, MK.taper(2.05, 4.6, 1.95, 4.5, 0.12), P, Vector3(0, 0.74, 0))
			MK.add(root, MK.taper(1.82, 2.05, 1.5, 1.25, 0.56, -0.2), GL, Vector3(0, 1.08, -0.45))
			MK.add(root, MK.taper(1.5, 1.3, 1.42, 1.15, 0.08, -0.05), P, Vector3(0, 1.39, -0.62))
			# supercharger
			MK.bb(root, Vector3(0.7, 0.32, 0.9), CH, Vector3(0, 0.95, 1.25), Vector3.ZERO, 0.06)
			MK.bb(root, Vector3(0.55, 0.22, 0.35), DK, Vector3(0, 1.2, 1.4), Vector3.ZERO, 0.04)
			for x in [-0.15, 0.15]:
				MK.add(root, MK.cyl(0.11, 0.13, 0.25, 12), CH, Vector3(x, 1.36, 1.42))
			# stripes
			for x in [-0.28, 0.28]:
				MK.add(root, MK.box(Vector3(0.22, 0.02, 4.55)), MK.auto_paint(Color(0.92, 0.9, 0.86)), Vector3(x, 0.81, 0.0), Vector3.ZERO)
			# spoiler
			MK.bb(root, Vector3(2.0, 0.08, 0.45), P2, Vector3(0, 1.22, -2.2), Vector3(-0.12, 0, 0), 0.03)
			for x in [-0.75, 0.75]:
				MK.bb(root, Vector3(0.08, 0.42, 0.2), DK, Vector3(x, 0.98, -2.15))
			# bumpers / fenders
			MK.bb(root, Vector3(2.25, 0.28, 0.3), CH, Vector3(0, 0.3, 2.42))
			MK.bb(root, Vector3(2.25, 0.28, 0.3), DK, Vector3(0, 0.32, -2.42))
			for s in [-1, 1]:
				MK.bb(root, Vector3(0.2, 0.36, 1.2), DK, Vector3(s * 1.1, 0.52, 1.45))
				MK.bb(root, Vector3(0.24, 0.42, 1.3), DK, Vector3(s * 1.12, 0.55, -1.4))
				MK.hcyl(root, 0.07, 1.6, CH, Vector3(s * 1.15, 0.2, 0.0), "z")
				MK.add(root, MK.box(Vector3(0.02, 0.05, 3.4)), GW, Vector3(s * 1.105, 0.42, 0.0))
			r.head = [Vector3(-0.72, 0.6, 2.42), Vector3(0.72, 0.6, 2.42)]
			r.tail = [Vector3(-0.75, 0.62, -2.42), Vector3(0.75, 0.62, -2.42)]
			r.guns = [Vector3(-0.55, 0.95, 1.9), Vector3(0.55, 0.95, 1.9)]
			r.exhaust = [Vector3(-0.5, 0.25, -2.5), Vector3(0.5, 0.25, -2.5)]
			r.wheels = [_w(-1.0, 0.0, 1.55, 0.44, 0.36, true), _w(1.0, 0.0, 1.55, 0.44, 0.36, true), _w(-1.02, 0.03, -1.5, 0.48, 0.48, false), _w(1.02, 0.03, -1.5, 0.48, 0.48, false)]
			r.muzzle_special = Vector3(0, 0.9, 2.6)
		"buggy":
			MK.bb(root, Vector3(1.4, 0.16, 3.2), DK, Vector3(0, 0.22, -0.1))
			MK.add(root, MK.taper(1.4, 1.2, 0.9, 0.9, 0.45, 0.15), P, Vector3(0, 0.48, 1.45))
			MK.bb(root, Vector3(0.6, 0.6, 0.12), DK, Vector3(0, 0.75, -0.05), Vector3(-0.2, 0, 0))
			MK.bb(root, Vector3(0.62, 0.12, 0.6), DK, Vector3(0, 0.42, 0.25))
			# cage
			var tm := MK.auto_paint(col.lightened(0.1))
			var pts := [Vector3(-0.68, 0.3, 1.0), Vector3(0.68, 0.3, 1.0), Vector3(-0.68, 0.3, -1.3), Vector3(0.68, 0.3, -1.3)]
			var tops := [Vector3(-0.55, 1.55, 0.35), Vector3(0.55, 1.55, 0.35), Vector3(-0.55, 1.55, -0.6), Vector3(0.55, 1.55, -0.6)]
			for i in 4:
				tube(root, pts[i], tops[i], 0.06, tm)
			tube(root, tops[0], tops[1], 0.06, tm)
			tube(root, tops[2], tops[3], 0.06, tm)
			tube(root, tops[0], tops[2], 0.06, tm)
			tube(root, tops[1], tops[3], 0.06, tm)
			tube(root, tops[0], tops[3], 0.05, tm)
			tube(root, pts[0], pts[2], 0.07, tm)
			tube(root, pts[1], pts[3], 0.07, tm)
			for s in [-1, 1]:
				tube(root, Vector3(s * 0.4, 0.6, 1.9), Vector3(s * 0.95, 0.4, 1.4), 0.05, tm)
				tube(root, Vector3(s * 0.68, 0.32, -1.3), Vector3(s * 0.9, 0.55, -1.75), 0.05, tm)
			# storm generator
			MK.bb(root, Vector3(1.0, 0.55, 0.8), M, Vector3(0, 0.62, -1.35))
			MK.add(root, MK.cyl(0.32, 0.32, 0.8, 18), DK, Vector3(0, 1.25, -1.35))
			for i in 4:
				MK.add(root, MK.cyl(0.36, 0.36, 0.06, 18), GW, Vector3(0, 0.95 + i * 0.18, -1.35))
			MK.add(root, MK.sphere(0.22, 12), MK.glow(glow, 9.0), Vector3(0, 1.75, -1.35))
			MK.add(root, MK.cyl(0.03, 0.03, 0.5, 6), CH, Vector3(0, 1.55, -1.35))
			MK.bb(root, Vector3(1.5, 0.08, 0.35), P, Vector3(0, 1.62, -0.6))
			r.head = [Vector3(-0.45, 0.65, 1.95), Vector3(0.45, 0.65, 1.95)]
			r.tail = [Vector3(-0.5, 0.5, -1.8), Vector3(0.5, 0.5, -1.8)]
			r.guns = [Vector3(-0.42, 1.62, 0.5), Vector3(0.42, 1.62, 0.5)]
			r.exhaust = [Vector3(0.35, 0.5, -1.85)]
			r.wheels = [_w(-0.95, 0.0, 1.35, 0.45, 0.34, true), _w(0.95, 0.0, 1.35, 0.45, 0.34, true), _w(-1.0, 0.08, -1.2, 0.56, 0.52, false), _w(1.0, 0.08, -1.2, 0.56, 0.52, false)]
			r.muzzle_special = Vector3(0, 1.75, -1.35)
		"hauler":
			MK.bb(root, Vector3(1.6, 0.35, 6.0), DK, Vector3(0, 0.45, 0))
			MK.add(root, MK.taper(2.6, 2.0, 2.4, 1.6, 1.9, -0.15), P, Vector3(0, 1.55, 1.9))
			MK.add(root, MK.taper(2.42, 0.1, 2.2, 0.1, 0.8, -0.18), GL, Vector3(0, 1.95, 2.82), Vector3(-0.18, 0, 0))
			MK.bb(root, Vector3(2.5, 1.5, 3.4), P2, Vector3(0, 1.4, -1.25), Vector3.ZERO, 0.12)
			for i in 4:
				MK.bb(root, Vector3(2.58, 0.1, 0.12), M, Vector3(0, 1.0 + i * 0.3, -1.25), Vector3.ZERO, 0.02)
			for z in [-2.7, -1.25, 0.2]:
				MK.bb(root, Vector3(2.6, 1.6, 0.14), M, Vector3(0, 1.4, z), Vector3.ZERO, 0.03)
			# plow
			var plow := MK.surf(Color(0.85, 0.65, 0.05), {"metallic": 0.6, "roughness": 0.5, "stripes": 0.5, "stripe_color": Color(0.05, 0.05, 0.05), "grime": 0.5, "edge_wear": 0.6})
			MK.add(root, MK.taper(2.9, 0.6, 2.9, 0.3, 1.2, 0.25), plow, Vector3(0, 0.8, 3.2), Vector3(0.0, 0, 0))
			for s in [-1, 1]:
				MK.add(root, MK.cyl(0.1, 0.12, 2.3, 10), CH, Vector3(s * 1.15, 2.5, 0.75))
				MK.add(root, MK.cyl(0.13, 0.1, 0.2, 10), DK, Vector3(s * 1.15, 3.7, 0.75))
				MK.bb(root, Vector3(0.12, 0.5, 1.0), DK, Vector3(s * 1.32, 1.35, 1.95))
			MK.bb(root, Vector3(2.0, 0.14, 0.25), DK, Vector3(0, 2.55, 2.4))
			for x in [-0.6, -0.2, 0.2, 0.6]:
				MK.add(root, MK.box(Vector3(0.22, 0.12, 0.05)), MK.glow(Color(1, 0.75, 0.3), 6.0), Vector3(x, 2.55, 2.54))
			r.head = [Vector3(-0.9, 1.05, 2.92), Vector3(0.9, 1.05, 2.92)]
			r.tail = [Vector3(-1.05, 0.9, -3.0), Vector3(1.05, 0.9, -3.0)]
			r.guns = [Vector3(-0.75, 2.62, 2.0), Vector3(0.75, 2.62, 2.0)]
			r.exhaust = [Vector3(-1.15, 3.8, 0.75), Vector3(1.15, 3.8, 0.75)]
			r.wheels = [_w(-1.15, 0.0, 2.0, 0.62, 0.5, true), _w(1.15, 0.0, 2.0, 0.62, 0.5, true),
				_w(-1.15, 0.0, -1.0, 0.62, 0.55, false), _w(1.15, 0.0, -1.0, 0.62, 0.55, false),
				_w(-1.15, 0.0, -2.35, 0.62, 0.55, false), _w(1.15, 0.0, -2.35, 0.62, 0.55, false)]
			r.muzzle_special = Vector3(0, 0.5, 3.0)
		"hearse":
			MK.add(root, MK.taper(2.2, 5.4, 2.1, 5.2, 0.62), P, Vector3(0, 0.42, 0))
			MK.add(root, MK.taper(1.95, 1.3, 1.75, 0.9, 0.55, -0.2), GL, Vector3(0, 1.0, 1.0))
			MK.add(root, MK.taper(2.0, 3.0, 1.9, 3.0, 0.95), P, Vector3(0, 1.2, -1.05))
			for s in [-1, 1]:
				MK.add(root, MK.box(Vector3(0.02, 0.5, 2.2)), GL, Vector3(s * 0.99, 1.25, -1.0))
				MK.add(root, MK.box(Vector3(0.025, 0.06, 2.2)), MK.glow(glow, 3.0), Vector3(s * 1.0, 1.02, -1.0))
				MK.add(root, MK.box(Vector3(0.03, 0.06, 5.0)), CH, Vector3(s * 1.08, 0.62, 0.0))
				# landau bars
				MK.add(root, MK.torus(0.28, 0.34), CH, Vector3(s * 1.0, 1.35, -2.05), Vector3(0, 0, PI / 2))
			MK.bb(root, Vector3(1.6, 0.1, 2.6), DK, Vector3(0, 1.73, -1.05))
			# coffin on roof
			MK.add(root, MK.taper(0.7, 2.0, 0.6, 1.9, 0.35), MK.surf(Color(0.22, 0.12, 0.07), {"roughness": 0.55, "variation": 0.4, "metallic": 0.1, "clearcoat": 0.5}), Vector3(0, 1.98, -1.05))
			MK.add(root, MK.box(Vector3(0.08, 0.02, 0.5)), CH, Vector3(0, 2.17, -0.75))
			MK.add(root, MK.box(Vector3(0.3, 0.02, 0.08)), CH, Vector3(0, 2.17, -0.65))
			MK.bb(root, Vector3(1.8, 0.4, 0.2), CH, Vector3(0, 0.6, 2.68))
			for x in [-0.6, -0.3, 0.0, 0.3, 0.6]:
				MK.add(root, MK.box(Vector3(0.04, 0.34, 0.04)), DK, Vector3(x, 0.6, 2.79))
			for s in [-1, 1]:
				MK.add(root, MK.cyl(0.09, 0.12, 0.3, 8), MK.glow(glow, 7.0), Vector3(s * 0.85, 1.85, -2.45))
			r.head = [Vector3(-0.75, 0.62, 2.7), Vector3(0.75, 0.62, 2.7)]
			r.tail = [Vector3(-0.8, 0.6, -2.7), Vector3(0.8, 0.6, -2.7)]
			r.guns = [Vector3(-0.6, 0.86, 2.2), Vector3(0.6, 0.86, 2.2)]
			r.exhaust = [Vector3(0.6, 0.22, -2.75)]
			r.wheels = [_w(-1.0, 0.0, 1.75, 0.45, 0.36, true, "chrome"), _w(1.0, 0.0, 1.75, 0.45, 0.36, true, "chrome"), _w(-1.0, 0.0, -1.7, 0.47, 0.4, false, "chrome"), _w(1.0, 0.0, -1.7, 0.47, 0.4, false, "chrome")]
			r.muzzle_special = Vector3(0, 2.0, -1.5)
		"tanker":
			MK.bb(root, Vector3(1.4, 0.3, 6.2), DK, Vector3(0, 0.45, 0))
			MK.add(root, MK.taper(2.4, 1.9, 2.25, 1.5, 1.7, -0.1), P, Vector3(0, 1.4, 2.0))
			MK.add(root, MK.taper(2.27, 0.1, 2.1, 0.1, 0.7, -0.15), GL, Vector3(0, 1.75, 2.9), Vector3(-0.2, 0, 0))
			var tank := MK.surf(Color(0.72, 0.72, 0.7), {"metallic": 0.95, "roughness": 0.25, "grime": 0.45, "edge_wear": 0.3, "tex_scale": 0.5, "variation": 0.15})
			MK.hcyl(root, 1.15, 3.9, tank, Vector3(0, 1.75, -1.15), "z", 24)
			for z in [-3.1, 0.8]:
				MK.add(root, MK.sphere(1.15, 20), tank, Vector3(0, 1.75, z), Vector3.ZERO, Vector3(1, 1, 0.3))
			for z in [-2.4, -1.15, 0.1]:
				MK.hcyl(root, 1.19, 0.14, P, Vector3(0, 1.75, z), "z", 24)
			MK.bb(root, Vector3(0.6, 0.2, 0.6), DK, Vector3(0, 2.95, -1.15))
			MK.bb(root, Vector3(0.5, 0.5, 0.02), MK.surf(Color(0.95, 0.55, 0.05), {"roughness": 0.6}), Vector3(0, 1.75, -3.45))
			# nozzle
			MK.bb(root, Vector3(0.7, 0.4, 0.9), DK, Vector3(0, 2.45, 2.05))
			MK.hcyl(root, 0.16, 1.4, M, Vector3(0, 2.45, 2.9), "z", 12)
			MK.add(root, MK.cyl(0.24, 0.2, 0.25, 12), MK.glow(glow, 6.0), Vector3(0, 2.45, 3.62), Vector3(PI / 2, 0, 0))
			for s in [-1, 1]:
				MK.add(root, MK.cyl(0.09, 0.11, 1.9, 10), CH, Vector3(s * 1.15, 2.3, 1.2))
			r.head = [Vector3(-0.85, 0.95, 2.95), Vector3(0.85, 0.95, 2.95)]
			r.tail = [Vector3(-0.9, 0.8, -3.1), Vector3(0.9, 0.8, -3.1)]
			r.guns = [Vector3(-0.7, 2.3, 2.6), Vector3(0.7, 2.3, 2.6)]
			r.exhaust = [Vector3(-1.15, 3.3, 1.2), Vector3(1.15, 3.3, 1.2)]
			r.wheels = [_w(-1.1, 0.0, 2.0, 0.6, 0.5, true), _w(1.1, 0.0, 2.0, 0.6, 0.5, true),
				_w(-1.1, 0.0, -1.3, 0.6, 0.5, false), _w(1.1, 0.0, -1.3, 0.6, 0.5, false),
				_w(-1.1, 0.0, -2.6, 0.6, 0.5, false), _w(1.1, 0.0, -2.6, 0.6, 0.5, false)]
			r.muzzle_special = Vector3(0, 2.45, 3.8)
		"ambulance":
			MK.bb(root, Vector3(1.5, 0.3, 5.2), DK, Vector3(0, 0.4, 0))
			MK.add(root, MK.taper(2.3, 1.7, 2.15, 1.2, 1.3, -0.2), P, Vector3(0, 1.1, 1.75))
			MK.add(root, MK.taper(2.17, 0.1, 2.0, 0.1, 0.62, -0.25), GL, Vector3(0, 1.42, 2.4), Vector3(-0.35, 0, 0))
			MK.bb(root, Vector3(2.4, 2.0, 3.4), P, Vector3(0, 1.5, -0.95), Vector3.ZERO, 0.12)
			var red := MK.auto_paint(Color(0.75, 0.05, 0.05))
			for s in [-1, 1]:
				MK.add(root, MK.box(Vector3(0.02, 0.3, 3.4)), red, Vector3(s * 1.205, 1.2, -0.95))
				MK.add(root, MK.box(Vector3(0.02, 0.6, 0.18)), red, Vector3(s * 1.21, 1.85, -0.95))
				MK.add(root, MK.box(Vector3(0.02, 0.18, 0.6)), red, Vector3(s * 1.21, 1.85, -0.95))
				MK.add(root, MK.box(Vector3(0.03, 0.5, 0.8)), GL, Vector3(s * 1.08, 1.5, 1.75))
			MK.add(root, MK.box(Vector3(0.6, 0.02, 0.18)), red, Vector3(0, 2.51, -0.95))
			MK.add(root, MK.box(Vector3(0.18, 0.02, 0.6)), red, Vector3(0, 2.51, -0.95))
			MK.bb(root, Vector3(1.8, 0.16, 0.36), DK, Vector3(0, 2.58, 0.55))
			MK.add(root, MK.box(Vector3(0.7, 0.14, 0.3)), MK.glow(Color(1, 0.1, 0.1), 8.0), Vector3(-0.45, 2.7, 0.55))
			MK.add(root, MK.box(Vector3(0.7, 0.14, 0.3)), MK.glow(Color(0.1, 0.3, 1.0), 8.0), Vector3(0.45, 2.7, 0.55))
			# armor grille
			MK.bb(root, Vector3(2.3, 0.7, 0.25), M, Vector3(0, 0.75, 2.65))
			for x in [-0.8, -0.4, 0.0, 0.4, 0.8]:
				MK.bb(root, Vector3(0.08, 0.75, 0.32), DK, Vector3(x, 0.75, 2.7))
			r.head = [Vector3(-0.8, 0.95, 2.6), Vector3(0.8, 0.95, 2.6)]
			r.tail = [Vector3(-1.0, 0.9, -2.67), Vector3(1.0, 0.9, -2.67)]
			r.guns = [Vector3(-0.65, 1.88, 2.0), Vector3(0.65, 1.88, 2.0)]
			r.exhaust = [Vector3(0.7, 0.25, -2.7)]
			r.wheels = [_w(-1.05, 0.0, 1.7, 0.5, 0.4, true), _w(1.05, 0.0, 1.7, 0.5, 0.4, true), _w(-1.05, 0.0, -1.7, 0.52, 0.45, false), _w(1.05, 0.0, -1.7, 0.52, 0.45, false)]
			r.muzzle_special = Vector3(0, 1.2, 2.9)
		"monster":
			var lift := 1.25
			MK.bb(root, Vector3(1.3, 0.3, 4.2), DK, Vector3(0, 0.55, 0))
			MK.add(root, MK.taper(2.4, 4.6, 2.3, 4.5, 0.6), P, Vector3(0, lift + 0.2, 0))
			MK.add(root, MK.taper(2.1, 1.7, 1.8, 1.3, 0.7, -0.1), P, Vector3(0, lift + 0.85, -0.1))
			MK.add(root, MK.taper(2.12, 0.1, 1.82, 0.1, 0.55, -0.12), GL, Vector3(0, lift + 0.82, 0.72), Vector3(-0.3, 0, 0))
			for s in [-1, 1]:
				MK.add(root, MK.box(Vector3(0.02, 0.4, 1.0)), GL, Vector3(s * 1.03, lift + 0.85, -0.1))
				MK.bb(root, Vector3(0.12, 0.25, 4.0), DK, Vector3(s * 1.2, lift - 0.05, 0))
				for z in [1.5, -1.5]:
					tube(root, Vector3(s * 0.5, 0.55, z), Vector3(s * 1.25, 0.1, z), 0.09, CH)
					tube(root, Vector3(s * 0.8, 1.4, z + 0.3), Vector3(s * 1.15, 0.2, z), 0.12, MK.glow(glow, 2.0))
			# mortar tube in bed
			MK.bb(root, Vector3(1.0, 0.5, 1.0), M, Vector3(0, lift + 0.65, -1.5))
			MK.add(root, MK.cyl(0.3, 0.34, 1.6, 14), DK, Vector3(0, lift + 1.3, -1.65), Vector3(-0.5, 0, 0))
			MK.add(root, MK.cyl(0.34, 0.34, 0.1, 14), GW, Vector3(0, lift + 1.98, -2.03), Vector3(-0.5, 0, 0))
			MK.bb(root, Vector3(1.9, 0.14, 0.3), DK, Vector3(0, lift + 1.25, 0.3))
			for x in [-0.6, -0.2, 0.2, 0.6]:
				MK.add(root, MK.box(Vector3(0.24, 0.14, 0.05)), MK.glow(Color(1, 0.85, 0.5), 6.0), Vector3(x, lift + 1.25, 0.45))
			MK.bb(root, Vector3(2.5, 0.3, 0.3), CH, Vector3(0, lift - 0.05, 2.3))
			r.head = [Vector3(-0.8, lift + 0.25, 2.27), Vector3(0.8, lift + 0.25, 2.27)]
			r.tail = [Vector3(-0.9, lift + 0.25, -2.27), Vector3(0.9, lift + 0.25, -2.27)]
			r.guns = [Vector3(-0.65, lift + 1.3, 0.8), Vector3(0.65, lift + 1.3, 0.8)]
			r.exhaust = [Vector3(-0.4, lift + 0.2, -2.3)]
			r.wheels = [_w(-1.45, 0.15, 1.6, 1.0, 0.85, true), _w(1.45, 0.15, 1.6, 1.0, 0.85, true), _w(-1.45, 0.15, -1.6, 1.0, 0.85, false), _w(1.45, 0.15, -1.6, 1.0, 0.85, false)]
			r.muzzle_special = Vector3(0, lift + 2.1, -2.1)
		"coupe":
			MK.add(root, MK.hull8([Vector3(-1.05, 0.15, -2.3), Vector3(1.05, 0.15, -2.3), Vector3(1.0, 0.15, 2.3), Vector3(-1.0, 0.15, 2.3),
				Vector3(-1.0, 0.75, -2.2), Vector3(1.0, 0.75, -2.2), Vector3(0.75, 0.48, 2.35), Vector3(-0.75, 0.48, 2.35)]), P, Vector3(0, 0.12, 0))
			MK.add(root, MK.hull8([Vector3(-0.85, 0.0, -1.3), Vector3(0.85, 0.0, -1.3), Vector3(0.8, 0.0, 0.9), Vector3(-0.8, 0.0, 0.9),
				Vector3(-0.6, 0.48, -0.85), Vector3(0.6, 0.48, -0.85), Vector3(0.5, 0.42, -0.1), Vector3(-0.5, 0.42, -0.1)]), GL, Vector3(0, 0.82, 0))
			for s in [-1, 1]:
				MK.add(root, MK.hull8([Vector3(0, 0, -0.5), Vector3(0.08, 0, -0.5), Vector3(0.08, 0, 0.3), Vector3(0, 0, 0.3),
					Vector3(0, 0.55, -0.85), Vector3(0.06, 0.55, -0.85), Vector3(0.06, 0.55, -0.55), Vector3(0, 0.55, -0.55)]), P, Vector3(s * 0.8 - 0.04, 0.85, -1.6))
				MK.add(root, MK.box(Vector3(0.03, 0.04, 4.2)), GW, Vector3(s * 1.03, 0.32, 0.0))
				MK.add(root, MK.box(Vector3(0.03, 0.03, 1.6)), GW, Vector3(s * 0.88, 0.85, 1.2), Vector3(0.12, 0, 0))
				MK.bb(root, Vector3(0.18, 0.3, 1.0), DK, Vector3(s * 1.03, 0.45, -1.4))
			MK.add(root, MK.box(Vector3(1.6, 0.05, 0.05)), MK.glow(Color(1, 0.05, 0.05), 6.0), Vector3(0, 0.82, -2.36))
			MK.add(root, MK.box(Vector3(1.4, 0.06, 0.04)), MK.glow(glow, 7.0), Vector3(0, 0.55, 2.42))
			r.head = [Vector3(-0.6, 0.55, 2.4), Vector3(0.6, 0.55, 2.4)]
			r.tail = []
			r.guns = [Vector3(-0.5, 0.75, 1.9), Vector3(0.5, 0.75, 1.9)]
			r.exhaust = [Vector3(-0.4, 0.3, -2.35), Vector3(0.4, 0.3, -2.35)]
			r.wheels = [_w(-0.98, 0.0, 1.45, 0.42, 0.34, true), _w(0.98, 0.0, 1.45, 0.42, 0.34, true), _w(-1.0, 0.0, -1.45, 0.45, 0.42, false), _w(1.0, 0.0, -1.45, 0.45, 0.42, false)]
			r.muzzle_special = Vector3(0, 0.8, 2.5)
		"dreadnought":
			var hullm := MK.surf(col, {"metallic": 0.7, "roughness": 0.55, "grime": 0.55, "edge_wear": 0.6, "panel": 1.2, "tex_scale": 0.3, "variation": 0.3})
			MK.add(root, MK.taper(4.6, 9.6, 4.0, 8.2, 1.6), hullm, Vector3(0, 1.4, 0))
			MK.add(root, MK.taper(4.0, 2.0, 4.0, 0.6, 1.2, 0.6), hullm, Vector3(0, 1.0, 5.2))
			for s in [-1, 1]:
				MK.bb(root, Vector3(1.0, 1.4, 10.0), DK, Vector3(s * 2.7, 0.8, 0), Vector3.ZERO, 0.4)
				for i in 16:
					MK.add(root, MK.box(Vector3(1.06, 0.12, 0.25)), M, Vector3(s * 2.7, 1.52, -4.7 + i * 0.63))
				MK.bb(root, Vector3(0.2, 0.9, 9.0), hullm, Vector3(s * 3.25, 1.5, 0), Vector3(0, 0, s * 0.15))
			var tur := Node3D.new()
			tur.position = Vector3(0, 2.4, -0.6)
			root.add_child(tur)
			MK.add(tur, MK.taper(3.4, 4.0, 2.6, 3.0, 1.2, -0.2), hullm, Vector3(0, 0.6, 0))
			MK.hcyl(tur, 0.38, 6.0, M, Vector3(0, 0.7, 4.6), "z", 16)
			MK.hcyl(tur, 0.5, 1.0, DK, Vector3(0, 0.7, 7.4), "z", 16)
			MK.add(tur, MK.box(Vector3(1.2, 0.15, 0.05)), MK.glow(glow, 8.0), Vector3(0, 0.9, 1.52))
			for s in [-1, 1]:
				MK.bb(tur, Vector3(0.7, 0.6, 1.4), DK, Vector3(s * 1.6, 0.6, -0.5))
				for k in 3:
					MK.add(tur, MK.cyl(0.12, 0.12, 0.3, 8), MK.glow(Color(1, 0.6, 0.2), 3.0), Vector3(s * 1.6, 0.95, -0.9 + k * 0.4), Vector3(PI / 2, 0, 0))
			r.turret = tur
			r.head = [Vector3(-1.5, 1.3, 5.3), Vector3(1.5, 1.3, 5.3)]
			r.tail = [Vector3(-1.8, 1.4, -4.8), Vector3(1.8, 1.4, -4.8)]
			r.guns = [Vector3(-1.2, 2.3, 4.0), Vector3(1.2, 2.3, 4.0)]
			r.exhaust = [Vector3(-1.2, 2.6, -4.6), Vector3(1.2, 2.6, -4.6)]
			r.wheels = [_w(-2.7, 0.0, 3.4, 0.75, 0.9, true, "hidden"), _w(2.7, 0.0, 3.4, 0.75, 0.9, true, "hidden"),
				_w(-2.7, 0.0, 0.0, 0.75, 0.9, false, "hidden"), _w(2.7, 0.0, 0.0, 0.75, 0.9, false, "hidden"),
				_w(-2.7, 0.0, -3.4, 0.75, 0.9, false, "hidden"), _w(2.7, 0.0, -3.4, 0.75, 0.9, false, "hidden")]
			r.muzzle_special = Vector3(0, 3.1, 7.6)
		"warden":
			var arm := MK.surf(col, {"metallic": 0.8, "roughness": 0.4, "grime": 0.45, "edge_wear": 0.5, "panel": 1.0, "tex_scale": 0.3, "clearcoat": 0.3})
			var gold := MK.surf(Color(0.85, 0.6, 0.18), {"metallic": 1.0, "roughness": 0.25, "grime": 0.3, "edge_wear": 0.2, "variation": 0.1})
			MK.bb(root, Vector3(2.4, 0.6, 12.6), DK, Vector3(0, 0.8, 0))
			MK.add(root, MK.taper(5.4, 4.2, 4.6, 3.0, 2.8, -0.3), arm, Vector3(0, 2.3, 3.6))
			MK.add(root, MK.taper(4.62, 0.1, 4.0, 0.1, 0.9, -0.2), MK.glow(glow, 2.5), Vector3(0, 3.1, 5.6), Vector3(-0.3, 0, 0))
			MK.bb(root, Vector3(5.6, 2.6, 6.6), arm, Vector3(0, 2.4, -2.8), Vector3.ZERO, 0.2)
			for z in [-5.6, -3.8, -2.0, -0.2]:
				MK.bb(root, Vector3(5.8, 0.25, 0.3), gold, Vector3(0, 3.8, z), Vector3.ZERO, 0.05)
			# ram with spikes
			MK.add(root, MK.taper(6.2, 1.2, 6.0, 0.5, 2.0, 0.3), arm, Vector3(0, 1.4, 6.2))
			for x in [-2.4, -1.2, 0.0, 1.2, 2.4]:
				MK.add(root, MK.cyl(0.0, 0.28, 1.4, 8), gold, Vector3(x, 1.4, 7.2), Vector3(PI / 2, 0, 0))
			# flame cannons
			for s in [-1, 1]:
				MK.hcyl(root, 0.35, 2.4, DK, Vector3(s * 2.0, 4.1, 3.4), "z", 14)
				MK.add(root, MK.cyl(0.45, 0.38, 0.4, 14), MK.glow(glow, 6.0), Vector3(s * 2.0, 4.1, 4.7), Vector3(PI / 2, 0, 0))
				MK.add(root, MK.cyl(0.25, 0.3, 3.2, 10), CH, Vector3(s * 2.5, 5.0, 1.0))
				MK.add(root, MK.cyl(0.32, 0.25, 0.3, 10), DK, Vector3(s * 2.5, 6.6, 1.0))
			# crown
			var crown := Node3D.new()
			crown.position = Vector3(0, 4.0, -2.8)
			root.add_child(crown)
			MK.add(crown, MK.cyl(1.3, 1.4, 0.5, 20), gold, Vector3.ZERO)
			for i in 6:
				var a := TAU * i / 6.0
				MK.add(crown, MK.cyl(0.0, 0.25, 0.9, 6), gold, Vector3(sin(a) * 1.2, 0.65, cos(a) * 1.2))
				MK.add(crown, MK.sphere(0.12, 8), MK.glow(glow, 8.0), Vector3(sin(a) * 1.2, 1.15, cos(a) * 1.2))
			r.turret = crown
			r.head = [Vector3(-2.0, 1.6, 6.9), Vector3(2.0, 1.6, 6.9)]
			r.tail = [Vector3(-2.4, 1.6, -6.1), Vector3(2.4, 1.6, -6.1)]
			r.guns = [Vector3(-2.0, 4.1, 4.8), Vector3(2.0, 4.1, 4.8)]
			r.exhaust = [Vector3(-2.5, 6.8, 1.0), Vector3(2.5, 6.8, 1.0)]
			r.wheels = [_w(-2.6, 0.0, 4.0, 1.0, 0.8, true), _w(2.6, 0.0, 4.0, 1.0, 0.8, true),
				_w(-2.6, 0.0, -2.2, 1.0, 0.8, false), _w(2.6, 0.0, -2.2, 1.0, 0.8, false),
				_w(-2.6, 0.0, -4.6, 1.0, 0.8, false), _w(2.6, 0.0, -4.6, 1.0, 0.8, false)]
			r.muzzle_special = Vector3(0, 4.1, 5.2)
		# second roster: bodies come from models/cars/<style>.glb; these are the gameplay points
		"grader":
			MK.add(root, MK.box(Vector3(2.3, 1.4, 6.6)), P, Vector3(0, 1.3, -0.2))
			r.head = [Vector3(-0.45, 1.1, 3.47), Vector3(0.45, 1.1, 3.47)]
			r.tail = [Vector3(-0.85, 1.2, -3.52), Vector3(0.85, 1.2, -3.52)]
			r.guns = [Vector3(-0.5, 1.55, 2.4), Vector3(0.5, 1.55, 2.4)]
			r.exhaust = [Vector3(-0.85, 2.9, -2.9), Vector3(0.85, 2.9, -2.9)]
			r.wheels = [_w(-1.15, 0.05, 2.7, 0.6, 0.5, true), _w(1.15, 0.05, 2.7, 0.6, 0.5, true),
				_w(-1.2, 0.05, -1.5, 0.65, 0.55, false), _w(1.2, 0.05, -1.5, 0.65, 0.55, false),
				_w(-1.2, 0.05, -2.9, 0.65, 0.55, false), _w(1.2, 0.05, -2.9, 0.65, 0.55, false)]
			r.muzzle_special = Vector3(0, 0.6, 1.4)
		"hyper":
			MK.add(root, MK.box(Vector3(2.0, 0.6, 4.8)), P, Vector3(0, 0.45, 0))
			r.head = [Vector3(-0.48, 0.3, 2.38), Vector3(0.48, 0.3, 2.38)]
			r.tail = []
			r.guns = [Vector3(-0.6, 0.68, 1.5), Vector3(0.6, 0.68, 1.5)]
			r.exhaust = [Vector3(0, 0.55, -2.4)]
			r.wheels = [_w(-1.0, 0.0, 1.5, 0.4, 0.38, true), _w(1.0, 0.0, 1.5, 0.4, 0.38, true), _w(-1.02, 0.0, -1.45, 0.43, 0.46, false), _w(1.02, 0.0, -1.45, 0.43, 0.46, false)]
			r.muzzle_special = Vector3(0, 1.4, -2.0)
		"utility":
			MK.add(root, MK.box(Vector3(2.1, 1.4, 5.5)), P, Vector3(0, 1.2, 0))
			r.head = [Vector3(-0.75, 1.0, 2.73), Vector3(0.75, 1.0, 2.73)]
			r.tail = [Vector3(-0.85, 1.1, -2.92), Vector3(0.85, 1.1, -2.92)]
			r.guns = [Vector3(-0.6, 2.35, 1.2), Vector3(0.6, 2.35, 1.2)]
			r.exhaust = [Vector3(0.9, 0.3, -2.9)]
			r.wheels = [_w(-1.05, 0.0, 1.75, 0.5, 0.4, true), _w(1.05, 0.0, 1.75, 0.5, 0.4, true), _w(-1.08, 0.0, -1.65, 0.52, 0.48, false), _w(1.08, 0.0, -1.65, 0.52, 0.48, false)]
			r.muzzle_special = Vector3(0, 3.45, -1.9)
		"resurfacer":
			MK.add(root, MK.box(Vector3(2.3, 1.8, 4.6)), P, Vector3(0, 1.3, 0))
			r.head = [Vector3(-0.7, 1.25, 2.22), Vector3(0.7, 1.25, 2.22)]
			r.tail = [Vector3(-0.8, 1.2, -2.22), Vector3(0.8, 1.2, -2.22)]
			r.guns = [Vector3(-0.7, 2.2, 1.9), Vector3(0.7, 2.2, 1.9)]
			r.exhaust = [Vector3(0, 2.9, -1.9)]
			r.wheels = [_w(-1.0, 0.0, 1.45, 0.48, 0.42, true), _w(1.0, 0.0, 1.45, 0.48, 0.42, true), _w(-1.0, 0.0, -1.35, 0.48, 0.42, false), _w(1.0, 0.0, -1.35, 0.48, 0.42, false)]
			r.muzzle_special = Vector3(0, 1.0, 2.8)
		"garbage":
			MK.add(root, MK.box(Vector3(2.5, 2.4, 6.4)), P, Vector3(0, 1.7, -0.1))
			r.head = [Vector3(-0.95, 1.0, 3.08), Vector3(0.95, 1.0, 3.08)]
			r.tail = [Vector3(-1.05, 0.85, -3.3), Vector3(1.05, 0.85, -3.3)]
			r.guns = [Vector3(-0.75, 2.55, 2.4), Vector3(0.75, 2.55, 2.4)]
			r.exhaust = [Vector3(0.7, 4.3, -1.6)]
			r.wheels = [_w(-1.15, 0.0, 2.05, 0.6, 0.5, true), _w(1.15, 0.0, 2.05, 0.6, 0.5, true),
				_w(-1.15, 0.0, -1.2, 0.6, 0.55, false), _w(1.15, 0.0, -1.2, 0.6, 0.55, false),
				_w(-1.15, 0.0, -2.5, 0.6, 0.55, false), _w(1.15, 0.0, -2.5, 0.6, 0.55, false)]
			r.muzzle_special = Vector3(0, 2.65, 3.4)
		"airboat":
			MK.add(root, MK.box(Vector3(2.0, 1.0, 4.6)), P, Vector3(0, 0.7, 0))
			r.head = [Vector3(-0.35, 1.0, 2.38), Vector3(0.35, 1.0, 2.38)]
			r.tail = [Vector3(-0.8, 0.8, -2.02), Vector3(0.8, 0.8, -2.02)]
			r.guns = [Vector3(-0.55, 1.25, 1.6), Vector3(0.55, 1.25, 1.6)]
			r.exhaust = [Vector3(-0.35, 2.1, -1.05), Vector3(0.35, 2.1, -1.05)]
			r.wheels = [_w(-1.1, 0.05, 1.45, 0.55, 0.55, true), _w(1.1, 0.05, 1.45, 0.55, 0.55, true), _w(-1.15, 0.05, -1.25, 0.6, 0.62, false), _w(1.15, 0.05, -1.25, 0.6, 0.62, false)]
			r.muzzle_special = Vector3(0, 1.4, 2.6)
		"apc":
			MK.add(root, MK.box(Vector3(2.5, 1.6, 6.0)), P, Vector3(0, 1.25, 0))
			r.head = [Vector3(-0.85, 0.95, 2.95), Vector3(0.85, 0.95, 2.95)]
			r.tail = [Vector3(-1.0, 1.0, -2.93), Vector3(1.0, 1.0, -2.93)]
			r.guns = [Vector3(-0.6, 2.1, 1.4), Vector3(0.6, 2.1, 1.4)]
			r.exhaust = [Vector3(-1.1, 1.4, -2.8)]
			r.wheels = [_w(-1.25, 0.05, 2.0, 0.6, 0.5, true), _w(1.25, 0.05, 2.0, 0.6, 0.5, true),
				_w(-1.25, 0.05, 0.1, 0.6, 0.5, false), _w(1.25, 0.05, 0.1, 0.6, 0.5, false),
				_w(-1.25, 0.05, -1.8, 0.6, 0.5, false), _w(1.25, 0.05, -1.8, 0.6, 0.5, false)]
			r.muzzle_special = Vector3(0, 3.4, -1.6)
		"tuner":
			MK.add(root, MK.box(Vector3(2.1, 1.1, 4.2)), P, Vector3(0, 0.75, 0))
			r.head = [Vector3(-0.6, 0.55, 2.08), Vector3(0.6, 0.55, 2.08)]
			r.tail = []
			r.guns = [Vector3(-0.5, 0.92, 1.6), Vector3(0.5, 0.92, 1.6)]
			r.exhaust = [Vector3(-0.25, 0.25, -2.1), Vector3(0.25, 0.25, -2.1)]
			r.wheels = [_w(-0.98, 0.0, 1.35, 0.4, 0.38, true, "chrome"), _w(0.98, 0.0, 1.35, 0.4, 0.38, true, "chrome"), _w(-1.0, 0.0, -1.3, 0.42, 0.44, false, "chrome"), _w(1.0, 0.0, -1.3, 0.42, 0.44, false, "chrome")]
			r.muzzle_special = Vector3(0, 1.7, -0.6)
	var modelled := _use_model(style, root, col, glow)
	# headlight / taillight meshes (modelled cars carry their own)
	for h in ([] if modelled else r.head):
		MK.add(root, MK.cyl(0.14, 0.14, 0.06, 12), HL, h, Vector3(PI / 2, 0, 0), Vector3.ONE, false)
	for t in ([] if modelled else r.tail):
		MK.add(root, MK.box(Vector3(0.32, 0.12, 0.05)), TL, t, Vector3.ZERO, Vector3.ONE, false)
	# hood guns
	for g in r.guns:
		var gm := Node3D.new()
		gm.position = g
		root.add_child(gm)
		MK.bb(gm, Vector3(0.22, 0.2, 0.55), DK, Vector3(0, 0, -0.1), Vector3.ZERO, 0.03)
		MK.hcyl(gm, 0.05, 0.6, M, Vector3(0, 0.03, 0.4), "z", 8)
		MK.hcyl(gm, 0.07, 0.12, DK, Vector3(0, 0.03, 0.7), "z", 8)
	return r

## Bodies modelled in Blender (tools/blender/cars.py). Each .glb replaces the procedural body
## for its style; wheels, guns and gameplay points above stay as they are.
const MODEL_DIR := "res://models/cars/"

static func _use_model(style: String, root: Node3D, col: Color, glow: Color) -> bool:
	var path := MODEL_DIR + style + ".glb"
	if not ResourceLoader.exists(path):
		return false
	for c in root.get_children():
		root.remove_child(c)
		c.free()
	var scene := load(path) as PackedScene
	var inst := scene.instantiate()
	root.add_child(inst)
	for mi in _meshes_in(inst):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		for i in mesh.get_surface_count():
			var m: Material = mesh.surface_get_material(i)
			var role: String = m.resource_name.get_slice(".", 0) if m else ""
			var gm := _role_material(role, col, glow)
			if gm:
				(mi as MeshInstance3D).set_surface_override_material(i, gm)
	return true

static func _meshes_in(n: Node) -> Array:
	var out := []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_meshes_in(c))
	return out

static func _role_material(role: String, col: Color, glow: Color) -> Material:
	match role:
		"paint": return MK.auto_paint(col)
		"paint2": return MK.auto_paint(col.darkened(0.45))
		"trim": return MK.auto_paint(Color(0.92, 0.9, 0.86))
		"red": return MK.auto_paint(Color(0.75, 0.05, 0.05))
		"dark": return MK.metal(Color(0.09, 0.09, 0.1), 0.6)
		"metal": return MK.metal()
		"chrome": return MK.chrome()
		"glass": return MK.cabin_glass()
		"rubber": return MK.rubber()
		"glow": return MK.glow(glow, 5.0)
		"head": return MK.glow(Color(1.0, 0.95, 0.85), 7.0)
		"tail": return MK.glow(Color(1.0, 0.06, 0.03), 5.0)
		"amber": return MK.glow(Color(1, 0.75, 0.3), 6.0)
		"blue": return MK.glow(Color(0.1, 0.3, 1.0), 8.0)
		"gold": return MK.surf(Color(0.85, 0.6, 0.18), {"metallic": 1.0, "roughness": 0.25, "grime": 0.3, "edge_wear": 0.2, "variation": 0.1})
		"hazard": return MK.surf(Color(0.85, 0.65, 0.05), {"metallic": 0.6, "roughness": 0.5, "stripes": 0.5, "stripe_color": Color(0.05, 0.05, 0.05), "grime": 0.5, "edge_wear": 0.6})
		"tank": return MK.surf(Color(0.72, 0.72, 0.7), {"metallic": 0.95, "roughness": 0.25, "grime": 0.45, "edge_wear": 0.3, "tex_scale": 0.5, "variation": 0.15})
		"wood": return MK.surf(Color(0.22, 0.12, 0.07), {"roughness": 0.55, "variation": 0.4, "metallic": 0.1, "clearcoat": 0.5})
		"orange": return MK.surf(Color(0.95, 0.55, 0.05), {"roughness": 0.6})
	return null

static func _w(x: float, y: float, z: float, rad: float, w: float, front: bool, style := "std") -> Dictionary:
	return {"pos": Vector3(x, y, z), "r": rad, "w": w, "front": front, "style": style}
