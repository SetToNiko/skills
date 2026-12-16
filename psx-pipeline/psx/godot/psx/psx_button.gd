class_name PsxButton
extends RigidBody3D
## A push button on a small pedestal for the gym and the museum (psx-pipeline 1.12): aim at it and press Q.
## It cannot be picked up or pushed (frozen). Connect `pressed`, or pass a Callable to make().

signal pressed

## The text of the key hint ("Q <label>") and of the sign above it.
@export var label: String = "Press"
@export var color: Color = Color(0.85, 0.2, 0.15)

var _cap: MeshInstance3D


func _init() -> void:
	freeze = true
	mass = 1000.0


func _ready() -> void:
	var post := MeshInstance3D.new()
	post.mesh = PsxKit.relief_mesh("tpl_stand_metal_64", Vector3(0.3, 0.9, 0.3), Color(0.8, 0.8, 0.8))   # material relief: a stand
	if post.mesh == null:
		var pm := BoxMesh.new(); pm.size = Vector3(0.3, 0.9, 0.3); post.mesh = pm
		post.material_override = PsxKit.surface_material("tpl_stand_metal_64", Color(0.8, 0.8, 0.8))     # template surface (QA A8)
	post.position = Vector3(0, 0.45, 0)
	add_child(post)
	_cap = MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 0.09; cm.bottom_radius = 0.1; cm.height = 0.05; cm.radial_segments = 8
	_cap.mesh = cm
	_cap.position = Vector3(0, 0.925, 0)
	var cmat := StandardMaterial3D.new(); cmat.albedo_color = color
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	_cap.material_override = cmat
	add_child(_cap)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new(); bs.size = Vector3(0.3, 0.95, 0.3)
	cs.shape = bs; cs.position = Vector3(0, 0.475, 0)
	add_child(cs)
	PsxKit.label(self, label, Vector3(-0.35, 1.25, 0), 18, PsxKit.ORANGE, true, 0.0, 0.8)


## The player pressed Q while aiming at the button.
func press() -> void:
	var tw := create_tween()
	tw.tween_property(_cap, "position:y", 0.905, 0.06)
	tw.tween_property(_cap, "position:y", 0.925, 0.12)
	pressed.emit()


func hint() -> String:
	return "Q %s" % label


## A button that calls `action` when pressed.
static func make(text: String, action: Callable, tint: Color = Color(0.85, 0.2, 0.15)) -> PsxButton:
	var b := PsxButton.new()
	b.label = text
	b.color = tint
	b.pressed.connect(action)
	return b
