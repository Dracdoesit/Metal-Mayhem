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

const CELL := 128.0  # metres: merged pieces stay this local, so off-screen parts still get culled

static func merge(root: Node3D, keep: Array, shadows := true) -> int:
	var skip := {}
	for n in keep:
		if n is Node:
			skip[n] = true
	var groups := {}    # key -> {mat, shadow, tool}
	var used: Array[MeshInstance3D] = []
	var inv := root.global_transform.affine_inverse()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		if not _mergeable(mi as MeshInstance3D, root, skip):
			continue
		var m := mi as MeshInstance3D
		var xf: Transform3D = inv * m.global_transform
		var c: Vector3 = xf * m.get_aabb().get_center()
		var cell := Vector2i(floori(c.x / CELL), floori(c.z / CELL))
		var key := "%d|%d|%d|%d" % [m.material_override.get_instance_id(), int(m.cast_shadow) if shadows else 0, cell.x, cell.y]
		if not groups.has(key):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			groups[key] = {"mat": m.material_override, "shadow": m.cast_shadow if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "st": st}
		for s in m.mesh.get_surface_count():
			if m.mesh is ArrayMesh and (m.mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			groups[key].st.append_from(m.mesh, s, xf)
		used.append(m)
	if used.is_empty():
		return 0
	var holder := Node3D.new()
	holder.name = "MergedScenery"
	root.add_child(holder)
	for g in groups.values():
		var mesh: ArrayMesh = g.st.commit()
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		var out := MeshInstance3D.new()
		out.mesh = mesh
		out.material_override = g.mat
		out.cast_shadow = g.shadow
		holder.add_child(out)
	for m in used:
		m.get_parent().remove_child(m)
		m.queue_free()
	return used.size()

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
