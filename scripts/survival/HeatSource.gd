class_name HeatSource
extends Area3D

## Multiplicador aplicado sobre a taxa de recuperação de calor do jogador
@export var warmth_recovery_multiplier: float = 1.0
## Multiplicador aplicado sobre a taxa de recuperação de energia ao descansar perto do fogo
@export var energy_recovery_multiplier: float = 1.0
## Frase narrada na primeira vez que o jogador entra na área de calor
@export var enter_monologue: String = "Some warmth is still radiating from here."

var _has_narrated: bool = false

func _ready() -> void:
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node3D) -> void:
	if body.has_method("set_near_heat_source"):
		body.set_near_heat_source(true, warmth_recovery_multiplier, energy_recovery_multiplier)
		if not _has_narrated and enter_monologue != "":
			_has_narrated = true
			if body.has_method("trigger_monologue"):
				body.trigger_monologue(enter_monologue, 2)

func _on_body_exited(body: Node3D) -> void:
	if body.has_method("set_near_heat_source"):
		body.set_near_heat_source(false, 1.0, 1.0)
