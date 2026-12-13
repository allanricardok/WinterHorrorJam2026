class_name SurvivalStats
extends Node

signal stats_updated(energy: float, food: float, hydration: float, warmth: float, radiation: float)
signal monologue_requested(text: String, priority: int)
signal player_collapsed(reason: String)

@export_group("Valores Atuais (0 a 100)")
@export_range(0.0, 100.0) var energy: float = 100.0
@export_range(0.0, 100.0) var food: float = 100.0
@export_range(0.0, 100.0) var hydration: float = 100.0
@export_range(0.0, 100.0) var warmth: float = 100.0
@export_range(0.0, 100.0) var radiation: float = 0.0

@export_group("Taxas Base por Segundo (Andando)")
@export var energy_drain_rate: float = 0.14
@export var food_drain_rate: float = 0.22
@export var hydration_drain_rate: float = 0.28
@export var warmth_drain_rate: float = 0.62
@export var ambient_radiation_rate: float = 0.08

@export_group("Multiplicadores Parado (Sem Input)")
@export var idle_energy_mult: float = 0.05
@export var idle_food_mult: float = 0.08
@export var idle_hydration_mult: float = 0.08
@export var idle_warmth_mult: float = 1.25

@export_group("Multiplicadores de Corrida (Shift)")
@export var sprint_energy_mult: float = 2.6
@export var sprint_food_mult: float = 2.4
@export var sprint_hydration_mult: float = 3.0
@export var sprint_warmth_gain_rate: float = 0.45

@export_group("Recuperação em Fogueira / Abrigo")
@export var base_fire_warmth_rate: float = 3.2
@export var base_fire_energy_rate: float = 0.35

@export_group("Penalidades Críticas & Hipotermia")
@export var starvation_energy_drain: float = 1.2
@export var radiation_sickness_drain: float = 0.8
## Multiplicador de velocidade quando o calor chega a 0 (0.20 = 20% da velocidade)
@export_range(0.05, 1.0) var zero_warmth_speed_mult: float = 0.20
## Tempo máximo (segundos) abaixo de 10% após atingir 0% antes do colapso
@export var hypothermia_grace_duration: float = 10.0

@export_group("Monólogos Automáticos")
@export var status_monologue_cooldown: float = 18.0
@export var critical_zero_reminder_interval: float = 5.0

var is_moving: bool = false
var is_sprinting: bool = false
var sprint_stamina: float = 100.0
var is_sprint_exhausted: bool = false
var is_near_fire: bool = false
var fire_warmth_mult: float = 1.0
var fire_energy_mult: float = 1.0
var is_sheltered: bool = false
var shelter_warmth_drain_mult: float = 1.0
var shelter_radiation_mult: float = 1.0
var is_dead: bool = false

var _time_controller: TimeController = null
var _snow_cooldown: float = 0.0
var _cooldown_timer: float = 0.0
var _zero_reminder_timer: float = 0.0
var _alternate_zero_warning: bool = false
var _prev_warmth: float = 100.0

# Controle de hipotermia extrema após atingir 0
var _has_hit_zero_warmth: bool = false
var _hypothermia_death_timer: float = 0.0

var _warned_flags: Dictionary = {
	"food_50": false, "food_20": false,
	"hyd_50": false, "hyd_20": false,
	"warm_20": false,
	"rad_40": false, "rad_75": false,
	"eng_30": false
}

func _ready() -> void:
	_prev_warmth = warmth
	_resolve_time_controller.call_deferred()

func _resolve_time_controller() -> void:
	if _time_controller and is_instance_valid(_time_controller):
		return
	var node := get_tree().get_first_node_in_group("time_controller")
	if node is TimeController:
		_time_controller = node
		if not _time_controller.time_expired.is_connected(_on_time_expired):
			_time_controller.time_expired.connect(_on_time_expired)

func _on_time_expired() -> void:
	if is_dead:
		return
	is_dead = true
	monologue_requested.emit("Three days... I can't go any further...", 1)
	player_collapsed.emit("TIME_EXPIRED")

func _process(delta: float) -> void:
	if is_dead:
		return

	if not _time_controller:
		_resolve_time_controller()

	if _cooldown_timer > 0.0:
		_cooldown_timer -= delta
	if _snow_cooldown > 0.0:
		_snow_cooldown -= delta

	var night_cold_mult: float = _time_controller.night_cold_multiplier if _time_controller else 1.0
	var daylight_rad_mult: float = _time_controller.get_radiation_multiplier() if _time_controller else 1.0

	# 1. Alimentação e Hidratação
	var f_mult: float = idle_food_mult
	var h_mult: float = idle_hydration_mult
	if is_sprinting:
		f_mult = sprint_food_mult
		h_mult = sprint_hydration_mult
	elif is_moving:
		f_mult = 1.0
		h_mult = 1.0

	food = clampf(food - (food_drain_rate * f_mult * delta), 0.0, 100.0)
	hydration = clampf(hydration - (hydration_drain_rate * h_mult * delta), 0.0, 100.0)

	# 2. Calor Corporal
	if is_near_fire:
		warmth = clampf(warmth + (base_fire_warmth_rate * fire_warmth_mult * delta), 0.0, 100.0)
	elif is_sprinting:
		warmth = clampf(warmth + (sprint_warmth_gain_rate * delta), 0.0, 100.0)
	else:
		var w_mult: float = (1.0 if is_moving else idle_warmth_mult) * night_cold_mult
		if is_sheltered:
			w_mult *= shelter_warmth_drain_mult
		warmth = clampf(warmth - (warmth_drain_rate * w_mult * delta), 0.0, 100.0)

	_check_warmth_transitions()
	_update_hypothermia_state(delta)

	# 3. Radiação (exposição atmosférica diurna, reduzida à noite ou em abrigo)
	var rad_mult: float = daylight_rad_mult * (shelter_radiation_mult if is_sheltered else 1.0)
	radiation = clampf(radiation + (ambient_radiation_rate * rad_mult * delta), 0.0, 100.0)

	# 4. Energia
	if is_near_fire and not is_moving:
		energy = clampf(energy + (base_fire_energy_rate * fire_energy_mult * delta), 0.0, 100.0)
	else:
		var e_mult: float = idle_energy_mult
		if is_sprinting:
			e_mult = sprint_energy_mult
		elif is_moving:
			e_mult = 1.0

		var e_drain: float = energy_drain_rate * e_mult
		if food <= 0.0:
			e_drain += starvation_energy_drain
		if hydration <= 0.0:
			e_drain += starvation_energy_drain
		if radiation >= 70.0:
			e_drain += radiation_sickness_drain
		energy = clampf(energy - (e_drain * delta), 0.0, 100.0)

	stats_updated.emit(energy, food, hydration, warmth, radiation)

	if _check_collapse():
		return

	_evaluate_zero_reminders(delta)
	_evaluate_monologues()

func _update_hypothermia_state(delta: float) -> void:
	if warmth <= 0.0 and not _has_hit_zero_warmth:
		_has_hit_zero_warmth = true
		_hypothermia_death_timer = 0.0
		monologue_requested.emit("My body is stiffening from the cold... I have to warm up immediately!", 2)

	if _has_hit_zero_warmth:
		if warmth < 10.0:
			_hypothermia_death_timer += delta
		else:
			# Jogador conseguiu se aquecer acima de 10%
			_has_hit_zero_warmth = false
			_hypothermia_death_timer = 0.0
			monologue_requested.emit("Some feeling is coming back to my limbs...", 2)

func apply_item(item: ItemData) -> void:
	if not item or is_dead:
		return

	food = clampf(food + item.food_change, 0.0, 100.0)
	hydration = clampf(hydration + item.hydration_change, 0.0, 100.0)
	energy = clampf(energy + item.energy_change, 0.0, 100.0)
	warmth = clampf(warmth + item.warmth_change, 0.0, 100.0)
	radiation = clampf(radiation + item.radiation_change, 0.0, 100.0)

	_check_warmth_transitions()
	_update_hypothermia_state(0.0)
	_reset_recovered_flags()
	stats_updated.emit(energy, food, hydration, warmth, radiation)
	_check_collapse()

func _check_warmth_transitions() -> void:
	if _prev_warmth >= 50.0 and warmth < 50.0:
		monologue_requested.emit("I'm starting to feel cold", 2)
	elif _prev_warmth < 50.0 and warmth >= 50.0:
		monologue_requested.emit("I feel warmer now", 2)
	elif _prev_warmth < 100.0 and warmth >= 100.0:
		monologue_requested.emit("I'm actually a bit too hot", 2)

	_prev_warmth = warmth

func eat_contaminated_snow() -> bool:
	if is_dead or _snow_cooldown > 0.0:
		return false
	_snow_cooldown = 3.5
	hydration = clampf(hydration + 18.0, 0.0, 100.0)
	warmth = clampf(warmth - 8.0, 0.0, 100.0)
	radiation = clampf(radiation + 14.0, 0.0, 100.0)
	_check_warmth_transitions()
	_reset_recovered_flags()
	monologue_requested.emit("I scooped up grey snow... It tastes like ash and metal.", 2)
	stats_updated.emit(energy, food, hydration, warmth, radiation)
	_check_collapse()
	return true

func drink_contaminated_water(hyd_gain: float, warmth_loss: float, rad_spike: float, text: String) -> void:
	if is_dead:
		return
	hydration = clampf(hydration + hyd_gain, 0.0, 100.0)
	warmth = clampf(warmth - warmth_loss, 0.0, 100.0)
	radiation = clampf(radiation + rad_spike, 0.0, 100.0)
	_check_warmth_transitions()
	_reset_recovered_flags()
	monologue_requested.emit(text, 2)
	stats_updated.emit(energy, food, hydration, warmth, radiation)
	_check_collapse()

func get_speed_multiplier() -> float:
	# Se o calor zerou, força a velocidade para 20% (0.20)
	if warmth <= 0.0:
		return zero_warmth_speed_mult

	var mult: float = 1.0
	if hydration < 35.0:
		mult *= 0.85
	if energy < 25.0:
		mult *= 0.72
	if warmth < 20.0:
		mult *= 0.75
	if radiation > 75.0:
		mult *= 0.75
	return mult

func _check_collapse() -> bool:
	if food <= 0.0:
		is_dead = true
		monologue_requested.emit("My stomach gave out... I have nothing left in me...", 1)
		player_collapsed.emit("STARVATION")
		return true
	if hydration <= 0.0:
		is_dead = true
		monologue_requested.emit("My throat is sealed shut... I can't stand...", 1)
		player_collapsed.emit("DEHYDRATION")
		return true
	if energy <= 0.0:
		is_dead = true
		monologue_requested.emit("My legs won't move... I can't stay awake...", 1)
		player_collapsed.emit("EXHAUSTION")
		return true
	if _has_hit_zero_warmth and _hypothermia_death_timer >= hypothermia_grace_duration:
		is_dead = true
		monologue_requested.emit("I can't feel my hands... everything is going numb...", 1)
		player_collapsed.emit("HYPOTHERMIA")
		return true
	if radiation >= 100.0:
		is_dead = true
		monologue_requested.emit("My vision is blurring... I'm coughing blood...", 1)
		player_collapsed.emit("RADIATION")
		return true
	return false

func _evaluate_zero_reminders(delta: float) -> void:
	var is_starving: bool = food <= 0.0
	var is_dehydrated: bool = hydration <= 0.0

	if not is_starving and not is_dehydrated:
		_zero_reminder_timer = 0.0
		return

	_zero_reminder_timer -= delta
	if _zero_reminder_timer <= 0.0:
		_zero_reminder_timer = critical_zero_reminder_interval

		if is_starving and is_dehydrated:
			_alternate_zero_warning = not _alternate_zero_warning
			if _alternate_zero_warning:
				monologue_requested.emit("I'm completely dehydrated... I need water now.", 2)
			else:
				monologue_requested.emit("I'm completely starving... my body is shutting down.", 2)
		elif is_dehydrated:
			monologue_requested.emit("I'm completely dehydrated... I need water now.", 2)
		elif is_starving:
			monologue_requested.emit("I'm completely starving... my body is shutting down.", 2)

func _evaluate_monologues() -> void:
	if _cooldown_timer > 0.0:
		return

	if hydration <= 20.0 and hydration > 0.0 and not _warned_flags["hyd_20"]:
		_warned_flags["hyd_20"] = true
		_emit_status_line("My throat is completely dry... I need water soon.", 3)
	elif food <= 20.0 and food > 0.0 and not _warned_flags["food_20"]:
		_warned_flags["food_20"] = true
		_emit_status_line("I'm very hungry, I think I'll pass out.", 3)
	elif warmth <= 20.0 and warmth > 0.0 and not _warned_flags["warm_20"]:
		_warned_flags["warm_20"] = true
		_emit_status_line("I'm freezing... I have to find shelter or fire.", 3)
	elif radiation >= 75.0 and not _warned_flags["rad_75"]:
		_warned_flags["rad_75"] = true
		_emit_status_line("My head is spinning and my stomach burns. Too much fallout.", 3)
	elif energy <= 30.0 and not _warned_flags["eng_30"]:
		_warned_flags["eng_30"] = true
		_emit_status_line("I'm exhausted. Every step feels heavier.", 3)
	elif hydration <= 50.0 and hydration > 20.0 and not _warned_flags["hyd_50"]:
		_warned_flags["hyd_50"] = true
		_emit_status_line("I'm getting thirsty.", 3)
	elif food <= 50.0 and food > 20.0 and not _warned_flags["food_50"]:
		_warned_flags["food_50"] = true
		_emit_status_line("I'm hungry.", 3)
	elif radiation >= 40.0 and not _warned_flags["rad_40"]:
		_warned_flags["rad_40"] = true
		_emit_status_line("There's a metallic taste in my mouth.", 3)

func _emit_status_line(text: String, priority: int) -> void:
	_cooldown_timer = status_monologue_cooldown
	monologue_requested.emit(text, priority)

func _reset_recovered_flags() -> void:
	if food > 55.0: _warned_flags["food_50"] = false
	if food > 25.0: _warned_flags["food_20"] = false
	if hydration > 55.0: _warned_flags["hyd_50"] = false
	if hydration > 25.0: _warned_flags["hyd_20"] = false
	if warmth > 25.0: _warned_flags["warm_20"] = false
	if radiation < 35.0: _warned_flags["rad_40"] = false
	if radiation < 70.0: _warned_flags["rad_75"] = false
	if energy > 35.0: _warned_flags["eng_30"] = false
