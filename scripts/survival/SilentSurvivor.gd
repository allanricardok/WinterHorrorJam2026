class_name SilentSurvivor
extends Node3D

@export var proximity_monologue: String = "They didn't even look up... Just staring at the frozen mud."
@export var shiver_speed: float = 11.0
@export var shiver_amount: float = 0.015

var _base_rot_z: float = 0.0
var _time: float = 0.0
var _narrated: bool = false
var _snapped: bool = false

func _ready() -> void:
	_time = randf() * TAU
	_base_rot_z = rotation.z
	var area := get_node_or_null("ProximityArea")
	if area is Area3D:
		area.body_entered.connect(_on_body_entered)

func _physics_process(_delta: float) -> void:
	if not _snapped:
		_snapped = true
		set_physics_process(false)
		GroundSnap.snap_node_to_terrain(self, -0.02)

func _process(delta: float) -> void:
	_time += delta
	rotation.z = _base_rot_z + sin(_time * shiver_speed) * shiver_amount

func _on_body_entered(body: Node3D) -> void:
	if _narrated or proximity_monologue == "":
		return
	if body.is_in_group("player") and body.has_method("trigger_monologue"):
		_narrated = true
		body.trigger_monologue(proximity_monologue, 2)
