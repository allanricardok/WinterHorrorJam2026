class_name ShelterZone
extends Area3D

## Multiplicador de perda de calor dentro do abrigo (0.25 = 75% menos vento/frio)
@export_range(0.0, 1.0) var warmth_drain_multiplier: float = 0.25
## Multiplicador de radiação atmosférica dentro do abrigo (0.2 = 80% bloqueada)
@export_range(0.0, 1.0) var radiation_multiplier: float = 0.2
## Frase narrada na primeira vez que Ruth entra no abrigo
@export var enter_monologue: String = "The walls break the wind... at least for a moment."

var _has_narrated: bool = false

func _ready() -> void:
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node3D) -> void:
	if body.has_method("set_in_shelter"):
		body.set_in_shelter(true, warmth_drain_multiplier, radiation_multiplier)
		if not _has_narrated and enter_monologue != "":
			_has_narrated = true
			if body.has_method("trigger_monologue"):
				body.trigger_monologue(enter_monologue, 2)

func _on_body_exited(body: Node3D) -> void:
	if body.has_method("set_in_shelter"):
		body.set_in_shelter(false, 1.0, 1.0)
