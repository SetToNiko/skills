@tool
class_name FpPoseModifier3D
extends SkeletonModifier3D
## Godot 4.6 — Rosen-style holds: single authored POSES blended by springs instead of baked loops.
## FIRST child of the arms Skeleton3D (before FpSocketModifier3D and the IK nodes).
## Pose library = the bundle's 1-frame animations "<item>_pose_<name>" (exported from Blender
## fps-poses). FpRig chooses the active hold and fades this modifier's influence out while a
## baked stage clip plays, back in when it ends -> spring-damped hand-offs (fp_presets "hold_blend").

@export var animation_player: AnimationPlayer
@export var item_name: String = "pistol"

## name -> {bone_idx: [pos, rot, scale]}
var poses: Dictionary = {}
## name -> weight (FpRig drives these through SecondOrderDynamics; normalised here)
var weights: Dictionary = {}
var last_us: int = 0


func build_library(sk: Skeleton3D) -> Array:
	poses.clear()
	if animation_player == null:
		return []
	var root := animation_player.get_node_or_null(animation_player.root_node)
	var prefix := item_name + "_pose_"
	for anim_name in animation_player.get_animation_list():
		if not String(anim_name).begins_with(prefix):
			continue
		var anim := animation_player.get_animation(anim_name)
		var lib := {}
		for t in anim.get_track_count():
			var path := anim.track_get_path(t)
			var node := root.get_node_or_null(NodePath(path.get_concatenated_names())) if root else null
			if node != sk:
				continue
			var bi := sk.find_bone(path.get_concatenated_subnames())
			if bi < 0:
				continue
			if not lib.has(bi):
				lib[bi] = [sk.get_bone_rest(bi).origin, sk.get_bone_rest(bi).basis.get_rotation_quaternion(), Vector3.ONE]
			match anim.track_get_type(t):
				Animation.TYPE_POSITION_3D:
					lib[bi][0] = anim.position_track_interpolate(t, 0.0)
				Animation.TYPE_ROTATION_3D:
					lib[bi][1] = anim.rotation_track_interpolate(t, 0.0)
				Animation.TYPE_SCALE_3D:
					lib[bi][2] = anim.scale_track_interpolate(t, 0.0)
		poses[String(anim_name).trim_prefix(prefix)] = lib
	return poses.keys()


func _process_modification() -> void:
	var t0 := Time.get_ticks_usec()
	var sk := get_skeleton()
	if sk == null or poses.is_empty():
		return
	var total := 0.0
	for n in weights:
		total += maxf(weights[n], 0.0)
	if total <= 0.0001:
		return
	# blend every bone any pose touches: position/scale weighted sum, rotation by incremental slerp
	var acc := {}   # bi -> [pos, rot, scale, cum]
	for n in weights:
		var w: float = maxf(weights[n], 0.0) / total
		if w <= 0.0001 or not poses.has(n):
			continue
		var lib: Dictionary = poses[n]
		for bi in lib:
			var p: Array = lib[bi]
			if not acc.has(bi):
				acc[bi] = [p[0] * w, p[1], p[2] * w, w]
			else:
				var a: Array = acc[bi]
				a[3] += w
				a[0] += p[0] * w
				a[2] += p[2] * w
				a[1] = (a[1] as Quaternion).slerp(p[1], w / a[3])
	for bi in acc:
		var a: Array = acc[bi]
		var cum: float = a[3]
		sk.set_bone_pose_position(bi, a[0] / cum)
		sk.set_bone_pose_rotation(bi, a[1])
		sk.set_bone_pose_scale(bi, a[2] / cum)
	last_us = Time.get_ticks_usec() - t0
