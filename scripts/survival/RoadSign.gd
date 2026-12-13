@tool
class_name RoadSign
extends Node3D

@export var sign_text: String = "BUXTON  ->":
	set(value):
		sign_text = value
		if has_node("Label3D"):
			$Label3D.text = sign_text

var _snapped: bool = false

func _ready() -> void:
	if has_node("Label3D"):
		$Label3D.text = sign_text

func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint() or _snapped:
		set_physics_process(false)
		return
	_snapped = true
	set_physics_process(false)
	GroundSnap.snap_node_to_terrain(self, -0.05)
