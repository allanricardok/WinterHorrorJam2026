class_name BuxtonBarnGoal
extends Area3D

var _triggered: bool = false

func _ready() -> void:
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node3D) -> void:
	if _triggered:
		return
	if not body.is_in_group("player"):
		return
	var stats: SurvivalStats = body.get_node_or_null("SurvivalStats")
	if not stats or stats.is_dead:
		return
	var evaluator := get_tree().get_first_node_in_group("ending_evaluator")
	if evaluator and evaluator.has_method("evaluate_barn_arrival"):
		_triggered = true
		evaluator.evaluate_barn_arrival(stats)
