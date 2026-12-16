@tool
class_name FpSocketModifier3D
extends SkeletonModifier3D
## Godot 4.6. Put it as the FIRST child of the arms Skeleton3D (before the IK nodes).
## Each frame, after the AnimationPlayer:
##  1. moves `weapon_socket` by the procedural offset FpRig computed (view-space, rotation about
##     the socket itself), blended by `influence` (built into SkeletonModifier3D);
##  2. places the IK target/pole markers from the item's ik_* bones, using the MODIFIED socket,
##     so TwoBoneIK3D / CopyTransformModifier3D (later siblings) solve to the moved item this frame.

@export var socket_bone: StringName = &"weapon_socket"
@export var camera_bone: StringName = &"camera"

## View-space offset, set by FpRig: x right, y up, z back (Godot camera convention).
var offset_pos: Vector3 = Vector3.ZERO
## View-space rotation offset in radians (pitch x, yaw y, roll z).
var offset_rot: Vector3 = Vector3.ZERO
## ADS: 0..1 (set by FpRig). The sight bone is pulled onto the camera axis, ads_distance ahead.
var ads_weight: float = 0.0
var ads_distance: float = 0.12
## Filled by FpRig: {skeleton: Skeleton3D, bone: int, rel: Transform3D} for the item's ik_sight bone.
var sight: Dictionary = {}

## Filled by FpRig: [{marker: Node3D, skeleton: Skeleton3D, bone: int, rel: Transform3D, from_item: bool}]
var markers: Array = []

## Last processing cost in microseconds (FpRig exposes it as a Performance monitor).
var last_us: int = 0

## The Blender glTF exporter converts every node (bones included) by the same axis change, so a
## bone that pointed forward with Z up in Blender has local -Z forward, +Y up, +X right in Godot —
## the Camera3D convention. view_fix (degrees) is a safety valve if an import ever differs.
@export var view_fix_deg: Vector3 = Vector3.ZERO


func _process_modification() -> void:
	var t0 := Time.get_ticks_usec()
	var sk := get_skeleton()
	if sk == null:
		return
	var si := sk.find_bone(socket_bone)
	var ci := sk.find_bone(camera_bone)
	if si < 0 or ci < 0:
		return
	var socket_g := sk.get_bone_global_pose(si)
	var cam_g := sk.get_bone_global_pose(ci)

	var view := cam_g.basis.orthonormalized() * Basis.from_euler(view_fix_deg * (PI / 180.0))

	# 1) ADS: move the item so its sight sits on the camera axis with the camera's axes
	if ads_weight > 0.0001 and not sight.is_empty():
		var isk: Skeleton3D = sight.skeleton
		var sight_g: Transform3D = socket_g * sight.rel * isk.get_bone_global_pose(sight.bone)
		var want := Transform3D(view, cam_g.origin - view.z * ads_distance)
		var ads_socket := want * sight_g.affine_inverse() * socket_g
		socket_g = socket_g.interpolate_with(ads_socket, clampf(ads_weight, 0.0, 1.0))

	# 2) procedural offset in view axes, rotation about the socket origin
	var rot := view * Basis.from_euler(offset_rot) * view.inverse()
	socket_g = Transform3D(rot * socket_g.basis, socket_g.origin + view * offset_pos)

	var parent := sk.get_bone_parent(si)
	var parent_g := sk.get_bone_global_pose(parent) if parent >= 0 else Transform3D.IDENTITY
	sk.set_bone_pose(si, parent_g.affine_inverse() * socket_g)

	# 3) IK markers
	var sk_g := sk.global_transform
	for m in markers:
		var node: Node3D = m.marker
		if not is_instance_valid(node):
			continue
		if m.from_item:
			var isk: Skeleton3D = m.skeleton
			node.global_transform = sk_g * socket_g * m.rel * isk.get_bone_global_pose(m.bone)
		else:
			node.global_transform = sk_g * sk.get_bone_global_pose(m.bone)
	last_us = Time.get_ticks_usec() - t0
