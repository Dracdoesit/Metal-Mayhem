class_name Batch
## Merges the arena's static scenery into a few big meshes.
##
## Arenas are built from hundreds of small boxes and cylinders. On a desktop GPU that is fine,
## but in a browser every mesh is a separate WebGL draw call with a high fixed cost, and phones
## stalled at 2,000+ draw calls a frame. Static pieces that share a material and sit in the same
## part of the map become one mesh, which brings the count down to a few hundred.
##
## Only plain scenery is merged: a mesh is skipped when anything between it and the arena moves
## or has a script, when its material is see-through, or when the arena keeps a handle on it.

const CELL := 256.0  # metres: merged pieces stay this local, so off-screen parts still get culled

static var groups_made := 0

static func merge(root: Node3D, keep: Array, shadows := true) -> int:
	var skip := {}
	for n in keep:
		if n is Node:
			skip[n] = true
	var groups := {}    # key -> {mat, shadow, st}
	var looks := {}     # material -> [shared material, tint or null]
	var used: Array[MeshInstance3D] = []
	var inv := root.global_transform.affine_inverse()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		if not _mergeable(mi as MeshInstance3D, root, skip):
			continue
		var m := mi as MeshInstance3D
		if not looks.has(m.material_override):
			looks[m.material_override] = _look(m.material_override)
		var look: Array = looks[m.material_override]
		var xf: Transform3D = inv * m.global_transform
		var c: Vector3 = xf * m.get_aabb().get_center()
		var cell := Vector2i(floori(c.x / CELL), floori(c.z / CELL))
		var key := "%d|%d|%d|%d" % [look[0].get_instance_id(), int(m.cast_shadow) if shadows else 0, cell.x, cell.y]
		if not groups.has(key):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			groups[key] = {"mat": look[0], "shadow": m.cast_shadow if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "st": st}
		for s in m.mesh.get_surface_count():
			if m.mesh is ArrayMesh and (m.mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			if look[1] == null:
				groups[key].st.append_from(m.mesh, s, xf)
			else:
				groups[key].st.append_from(_tinted(m.mesh, s, look[1]), 0, xf)
		used.append(m)
	if used.is_empty():
		return 0
	var holder := Node3D.new()
	holder.name = "MergedScenery"
	root.add_child(holder)
	groups_made = 0
	if OS.has_environment("MM_LOOKS"):
		var cnt := {}
		for l in looks.values():
			cnt[l[0]] = cnt.get(l[0], 0) + 1
		var kinds := {}
		for mm in cnt.keys():
			var k: String = mm.get_class() + (":" + str((mm as ShaderMaterial).shader.resource_path) if mm is ShaderMaterial else "")
			kinds[k] = kinds.get(k, 0) + 1
		print("LOOKS shared=", cnt.size(), " from=", looks.size(), " ", kinds)
	for g in groups.values():
		var mesh: ArrayMesh = g.st.commit()
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		var out := MeshInstance3D.new()
		out.mesh = mesh
		out.material_override = g.mat
		out.cast_shadow = g.shadow
		holder.add_child(out)
		groups_made += 1
	for m in used:
		m.get_parent().remove_child(m)
		m.queue_free()
	return used.size()

## Materials that differ only in colour share one material, with the colour moved into the
## vertices; materials identical in every setting share one too. Returns [material, tint].
static var _shared := {}
static func _look(mat: Material) -> Array:
	if mat is StandardMaterial3D and not (mat as StandardMaterial3D).vertex_color_use_as_albedo:
		var sm := mat as StandardMaterial3D
		var tint := sm.albedo_color
		var sig := _signature(sm, ["albedo_color"])
		if not _shared.has(sig):
			var base := sm.duplicate() as StandardMaterial3D
			base.albedo_color = Color.WHITE
			base.vertex_color_use_as_albedo = true
			base.vertex_color_is_srgb = true
			_shared[sig] = base
		return [_shared[sig], tint]
	var sig2 := _signature(mat, [])
	if not _shared.has(sig2):
		_shared[sig2] = mat
	return [_shared[sig2], null]

static func _signature(mat: Material, ignore: Array) -> String:
	var parts := [mat.get_class()]
	for p in mat.get_property_list():
		if not (p.usage & PROPERTY_USAGE_STORAGE) or p.name in ignore or p.name.begins_with("resource_"):
			continue
		var v = mat.get(p.name)
		parts.append("%s=%s" % [p.name, str(v.get_instance_id()) if v is Object else str(v)])
	if mat is ShaderMaterial:
		var sh: Shader = (mat as ShaderMaterial).shader
		if sh:
			for u in sh.get_shader_uniform_list():
				var v2 = (mat as ShaderMaterial).get_shader_parameter(u.name)
				parts.append("%s=%s" % [u.name, str(v2.get_instance_id()) if v2 is Object else str(v2)])
	return "|".join(parts)

static var _tint_cache := {}
static func _tinted(mesh: Mesh, s: int, tint: Color) -> ArrayMesh:
	var key := "%d|%d|%s" % [mesh.get_instance_id(), s, tint.to_html()]
	if _tint_cache.has(key):
		return _tint_cache[key]
	var arr := mesh.surface_get_arrays(s)
	var n: int = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var cols := PackedColorArray()
	cols.resize(n)
	cols.fill(tint)
	arr[Mesh.ARRAY_COLOR] = cols
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_tint_cache[key] = out
	return out

static func _mergeable(m: MeshInstance3D, root: Node3D, skip: Dictionary) -> bool:
	if m.mesh == null or m.material_override == null or not m.visible or m.skeleton != NodePath(""):
		return false
	if m.transparency > 0.0 or m.visibility_range_end > 0.0 or m.get_script() != null or skip.has(m):
		return false
	if m.get_child_count() > 0 or not _opaque(m.material_override):
		return false
	var n: Node = m.get_parent()
	while n != root:
		if n == null or skip.has(n) or n.get_script() != null:
			return false
		if not (n.get_class() == "Node3D" or n.get_class() == "StaticBody3D"):
			return false
		if not (n as Node3D).visible:
			return false
		n = n.get_parent()
	return true

static func _opaque(mat: Material) -> bool:
	if mat is BaseMaterial3D:
		return (mat as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and (mat as BaseMaterial3D).blend_mode == BaseMaterial3D.BLEND_MODE_MIX
	if mat is ShaderMaterial:
		var sh: Shader = (mat as ShaderMaterial).shader
		if sh == null:
			return false
		var code := sh.code
		return not ("ALPHA" in code or "blend_add" in code or "TIME" in code or "INSTANCE" in code)
	return false
