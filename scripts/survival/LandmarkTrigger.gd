class_name LandmarkTrigger
extends Area3D

@export var landmark_monologue: String = ""

var _triggered: bool = false

func _ready() -> void:
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node3D) -> void:
	if _triggered or landmark_monologue == "":
		return
	if body.is_in_group("player") and body.has_method("trigger_monologue"):
		_triggered = true
		body.trigger_monologue(landmark_monologue, 2)
