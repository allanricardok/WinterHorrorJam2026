class_name ContaminatedWaterSource
extends Area3D

@export var look_text: String = "Grey, stagnant reservoir water... It's contaminated, but I'm desperate. [E / Left-Click to drink]"
@export var drink_text: String = "I forced down the bitter water... My stomach immediately turned."
@export var hydration_gain: float = 28.0
@export var warmth_loss: float = 6.0
@export var radiation_spike: float = 18.0
@export var drink_cooldown: float = 4.0

var _cooldown_timer: float = 0.0

func _ready() -> void:
	monitorable = true
	monitoring = false

func _process(delta: float) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer -= delta

func get_look_text() -> String:
	return look_text

func can_drink() -> bool:
	return _cooldown_timer <= 0.0

func drink(stats: SurvivalStats) -> void:
	if not stats or not can_drink():
		return
	_cooldown_timer = drink_cooldown
	stats.drink_contaminated_water(hydration_gain, warmth_loss, radiation_spike, drink_text)
