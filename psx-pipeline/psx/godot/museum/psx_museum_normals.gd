class_name PsxMuseumNormals
## Helpers of the Museum's NORMAL MAPS and DETERIORATION rooms (physics QA run B, A8 / A13).


## Turn the normal maps of a prop off (its own material copies: StandardMaterial3D normal_enabled false, the surface
## shaders use_normal false); the library keeps the copies live for the other values.
static func normals_off(root: Node) -> int:
	var n := 0
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for s in m.mesh.get_surface_count():
			var mat := m.get_active_material(s)
			if mat is BaseMaterial3D and (mat as BaseMaterial3D).normal_enabled:
				var d := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
				d.normal_enabled = false
				PsxMaterialLibrary.track(d)
				m.set_surface_override_material(s, d)
				n += 1
			elif mat is ShaderMaterial and bool((mat as ShaderMaterial).get_shader_parameter("use_normal")):
				var d2 := (mat as ShaderMaterial).duplicate() as ShaderMaterial
				d2.set_shader_parameter("use_normal", false)
				m.set_surface_override_material(s, d2)
				n += 1
	return n


## True when any surface of the node shows a normal map (QA: the ON copy has them, the OFF copy none).
static func has_normals(root: Node) -> bool:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for s in m.mesh.get_surface_count():
			var mat := m.get_active_material(s)
			if mat is BaseMaterial3D and (mat as BaseMaterial3D).normal_enabled:
				return true
			if mat is ShaderMaterial and bool((mat as ShaderMaterial).get_shader_parameter("use_normal")):
				return true
	return false


## The world bounds of everything drawn under a node (itself included).
static func bounds(n: Node3D) -> AABB:
	var out := AABB(n.global_position, Vector3.ZERO)
	var first := true
	var all: Array = n.find_children("*", "VisualInstance3D", true, false)
	if n is VisualInstance3D:
		all.append(n)
	for v in all:
		if v is Light3D or not (v as Node3D).is_inside_tree() or not (v as Node3D).is_visible_in_tree():
			continue
		if (v as Node3D).global_position.distance_to(n.global_position) > 20.0:
			continue                             # not placed yet (a split body's first frame)
		var b := (v as VisualInstance3D).global_transform * (v as VisualInstance3D).get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out
