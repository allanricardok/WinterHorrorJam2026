class_name TimeController
extends Node

signal time_updated(day: int, hour: float, daylight_factor: float, remaining_seconds: float)
signal day_changed(new_day: int)
signal time_expired()

@export_group("Ciclo de Tempo (Spec: 4 min/dia, 3 dias = 12 min)")
## Duração real em segundos de um dia de 24h no jogo (240s = 4 minutos)
@export var day_duration_seconds: float = 240.0
## Número máximo de dias antes do colapso por tempo esgotado
@export var max_days: int = 3
## Hora inicial no Dia 1 (0.0 a 24.0)
@export_range(0.0, 23.9) var start_hour: float = 8.0

@export_group("Clima & Radiação Diurna")
## Multiplicador de frio durante a noite profunda (1.0 = igual ao dia)
@export var max_night_cold_multiplier: float = 1.65
## Radiação ambiental durante a noite (fração da taxa diurna; 0.15 = residual)
@export_range(0.0, 1.0) var night_radiation_floor: float = 0.15

@export_group("Referências de Iluminação (Automáticas se vazias)")
@export var world_environment: WorldEnvironment
@export var sun_light: DirectionalLight3D

@export_group("Paleta Threads (2027)")
## Midday Sickly Ochre (#8C7E5A) & Ash Grey (#4A4E52)
@export var day_ambient_color: Color = Color(0.549, 0.494, 0.353, 1.0)
@export var day_fog_color: Color = Color(0.290, 0.306, 0.322, 1.0)
@export var day_ambient_energy: float = 3.2
@export var day_fog_density: float = 0.032

## Night Cold Slate (#263038) -> soot-stained blackout
@export var night_ambient_color: Color = Color(0.075, 0.095, 0.118, 1.0)
@export var night_fog_color: Color = Color(0.035, 0.042, 0.052, 1.0)
@export var night_ambient_energy: float = 0.95
@export var night_fog_density: float = 0.055

var elapsed_seconds: float = 0.0
var total_duration_seconds: float = 720.0
var current_day: int = 1
var current_hour: float = 8.0
var daylight_factor: float = 1.0
var night_cold_multiplier: float = 1.0
var is_expired: bool = false
var is_paused: bool = false

var _last_day: int = 1
var _was_night: bool = false
var _warned_first_night: bool = false

func _ready() -> void:
	add_to_group("time_controller")
	total_duration_seconds = day_duration_seconds * float(max_days)
	current_hour = start_hour
	current_day = 1
	_last_day = 1

	_resolve_scene_references()
	_update_cycle_values()
	_apply_environment()

func _resolve_scene_references() -> void:
	var root := get_parent()
	if not world_environment and root:
		world_environment = root.get_node_or_null("WorldEnvironment")
	if not sun_light and root:
		sun_light = root.get_node_or_null("SootSunLight")
		if not sun_light:
			sun_light = DirectionalLight3D.new()
			sun_light.name = "SootSunLight"
			sun_light.shadow_enabled = false
			sun_light.light_color = Color(0.68, 0.62, 0.45, 1.0)
			sun_light.light_energy = 0.55
			root.add_child.call_deferred(sun_light)

func _process(delta: float) -> void:
	if is_paused or is_expired:
		return

	elapsed_seconds += delta
	if elapsed_seconds >= total_duration_seconds:
		elapsed_seconds = total_duration_seconds
		is_expired = true
		_update_cycle_values()
		_apply_environment()
		time_updated.emit(current_day, current_hour, daylight_factor, 0.0)
		time_expired.emit()
		return

	_update_cycle_values()
	_apply_environment()
	_check_narrative_cues()
	time_updated.emit(current_day, current_hour, daylight_factor, get_remaining_seconds())

func _update_cycle_values() -> void:
	var hours_elapsed: float = (elapsed_seconds / maxf(1.0, day_duration_seconds)) * 24.0
	var total_hours: float = start_hour + hours_elapsed
	current_day = mini(max_days, int(floor(elapsed_seconds / maxf(1.0, day_duration_seconds))) + 1)
	current_hour = fposmod(total_hours, 24.0)

	if current_day != _last_day:
		_last_day = current_day
		day_changed.emit(current_day)

	# Sem pôr-do-sol quente: colapso direto de Sickly Ochre/Ash Grey para noite preta/ardósia.
	# Amanhecer curto (06:00 - 08:00), dia nublado (08:00 - 16:30), anoitecer brusco (16:30 - 18:00).
	if current_hour >= 8.0 and current_hour <= 16.5:
		daylight_factor = 1.0
	elif current_hour > 6.0 and current_hour < 8.0:
		daylight_factor = smoothstep(6.0, 8.0, current_hour)
	elif current_hour > 16.5 and current_hour < 18.0:
		daylight_factor = 1.0 - smoothstep(16.5, 18.0, current_hour)
	else:
		daylight_factor = 0.0

	night_cold_multiplier = lerpf(max_night_cold_multiplier, 1.0, daylight_factor)

func _apply_environment() -> void:
	if world_environment and world_environment.environment:
		var env: Environment = world_environment.environment
		env.ambient_light_color = night_ambient_color.lerp(day_ambient_color, daylight_factor)
		env.ambient_light_energy = lerpf(night_ambient_energy, day_ambient_energy, daylight_factor)
		env.fog_light_color = night_fog_color.lerp(day_fog_color, daylight_factor)
		env.fog_density = lerpf(night_fog_density, day_fog_density, daylight_factor)

	if sun_light and is_instance_valid(sun_light):
		# Sol ocluído por fuligem: ângulo baixo de dezembro no norte da Inglaterra
		var sun_progress: float = clampf((current_hour - 6.0) / 12.0, 0.0, 1.0)
		var pitch_deg: float = lerpf(-12.0, -32.0, sin(sun_progress * PI))
		var yaw_deg: float = lerpf(-75.0, 75.0, sun_progress)
		sun_light.rotation_degrees = Vector3(pitch_deg, yaw_deg, 0.0)
		sun_light.light_energy = lerpf(0.08, 0.65, daylight_factor)
		sun_light.light_color = Color(0.24, 0.29, 0.36).lerp(Color(0.72, 0.65, 0.48), daylight_factor)

func _check_narrative_cues() -> void:
	var is_night_now: bool = daylight_factor < 0.15
	if is_night_now and not _was_night and not _warned_first_night:
		_warned_first_night = true
		var player := get_tree().get_first_node_in_group("player")
		if player and player.has_method("trigger_monologue"):
			player.trigger_monologue("Night is falling... The wind is freezing right through my coat.", 2)
	_was_night = is_night_now

func get_remaining_seconds() -> float:
	return maxf(0.0, total_duration_seconds - elapsed_seconds)

func get_radiation_multiplier() -> float:
	return lerpf(night_radiation_floor, 1.0, daylight_factor)

func get_formatted_clock() -> String:
	var h: int = int(floor(current_hour))
	var m: int = int(floor((current_hour - float(h)) * 60.0))
	return "Day %d/%d - %02d:%02d" % [current_day, max_days, h, m]
