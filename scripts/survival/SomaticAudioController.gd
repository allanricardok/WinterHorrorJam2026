class_name SomaticAudioController
extends Node

const SFX_STEP_1 := preload("res://DownloadedAssets/Voxel_Winter_Christmas_Pack_DEMO/Audio/WAV/footstep_snow_1.wav")
const SFX_STEP_2 := preload("res://DownloadedAssets/Voxel_Winter_Christmas_Pack_DEMO/Audio/WAV/footstep_snow_2.wav")
const SFX_BREATHING := preload("res://DownloadedAssets/Horror_SFX_FREE_DEMO_v2.0/WAV/Player/breathing_scared.wav")
const SFX_HEARTBEAT := preload("res://DownloadedAssets/assets/audio/heartbeat.wav")
const SFX_PICKUP := preload("res://DownloadedAssets/assets/audio/pickup.wav")
const SFX_CLICK := preload("res://DownloadedAssets/assets/audio/click.wav")

@export var player: CharacterBody3D
@export var stats: SurvivalStats
@export var inventory: InventorySystem

@export_group("Passos na Neve")
@export var walk_step_interval: float = 0.58
@export var sprint_step_interval: float = 0.36
@export var step_volume_db: float = -16.0

var _step_player: AudioStreamPlayer
var _breath_player: AudioStreamPlayer
var _heart_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer

var _step_timer: float = 0.0
var _step_toggle: bool = false
var _breath_cooldown: float = 0.0
var _heart_cooldown: float = 0.0

var _lowpass_effect: AudioEffectLowPassFilter = null
var _lowpass_bus_idx: int = 0
var _lowpass_effect_idx: int = -1

func _ready() -> void:
	var parent := get_parent()
	if not player and parent is CharacterBody3D:
		player = parent
	if not stats and parent:
		stats = parent.get_node_or_null("SurvivalStats")
	if not inventory and parent:
		inventory = parent.get_node_or_null("InventorySystem")

	_step_player = _make_player("FootstepPlayer", step_volume_db)
	_breath_player = _make_player("BreathingPlayer", -14.0)
	_heart_player = _make_player("HeartbeatPlayer", -12.0)
	_sfx_player = _make_player("InteractionSFXPlayer", -8.0)

	if inventory:
		inventory.item_picked_up.connect(_on_item_picked_up)
		inventory.item_consumed.connect(_on_item_consumed)

	_setup_radiation_lowpass()

func _make_player(node_name: String, vol_db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = node_name
	p.volume_db = vol_db
	add_child(p)
	return p

func _setup_radiation_lowpass() -> void:
	_lowpass_bus_idx = AudioServer.get_bus_index("Master")
	if _lowpass_bus_idx < 0:
		return
	_lowpass_effect = AudioEffectLowPassFilter.new()
	_lowpass_effect.cutoff_hz = 20500.0
	AudioServer.add_bus_effect(_lowpass_bus_idx, _lowpass_effect)
	_lowpass_effect_idx = AudioServer.get_bus_effect_count(_lowpass_bus_idx) - 1

func _exit_tree() -> void:
	if _lowpass_effect_idx >= 0 and _lowpass_bus_idx >= 0:
		if _lowpass_effect_idx < AudioServer.get_bus_effect_count(_lowpass_bus_idx):
			if AudioServer.get_bus_effect(_lowpass_bus_idx, _lowpass_effect_idx) == _lowpass_effect:
				AudioServer.remove_bus_effect(_lowpass_bus_idx, _lowpass_effect_idx)

func _process(delta: float) -> void:
	if not player or not stats:
		return

	_update_footsteps(delta)
	_update_somatic_breathing_and_heart(delta)
	_update_radiation_muffling(delta)

func _update_footsteps(delta: float) -> void:
	if stats.is_dead:
		return
	var horiz_speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	if player.is_on_floor() and horiz_speed > 0.35:
		_step_timer -= delta
		if _step_timer <= 0.0:
			_step_timer = sprint_step_interval if stats.is_sprinting else walk_step_interval
			_step_toggle = not _step_toggle
			_step_player.stream = SFX_STEP_1 if _step_toggle else SFX_STEP_2
			_step_player.pitch_scale = randf_range(0.88, 1.12)
			_step_player.volume_db = step_volume_db + (2.0 if stats.is_sprinting else 0.0)
			_step_player.play()
	else:
		_step_timer = minf(_step_timer, 0.12)

func _update_somatic_breathing_and_heart(delta: float) -> void:
	if _breath_cooldown > 0.0:
		_breath_cooldown -= delta
	if _heart_cooldown > 0.0:
		_heart_cooldown -= delta

	if stats.is_dead:
		return

	# Laboured breathing when cold, hungry, exhausted, or out of sprint breath
	var distress: float = 0.0
	if stats.warmth < 35.0:
		distress = maxf(distress, (35.0 - stats.warmth) / 35.0)
	if stats.food < 30.0:
		distress = maxf(distress, (30.0 - stats.food) / 30.0)
	if stats.energy < 30.0 or stats.is_sprint_exhausted:
		distress = maxf(distress, 0.65)

	if distress > 0.15 and _breath_cooldown <= 0.0 and not _breath_player.playing:
		_breath_player.stream = SFX_BREATHING
		_breath_player.volume_db = lerpf(-22.0, -10.0, distress)
		_breath_player.pitch_scale = randf_range(0.92, 1.05)
		_breath_player.play()
		_breath_cooldown = lerpf(9.0, 3.5, distress)

	# Heartbeat when critically low on warmth, hydration, or high radiation
	var critical: float = 0.0
	if stats.warmth < 25.0:
		critical = maxf(critical, (25.0 - stats.warmth) / 25.0)
	if stats.hydration < 25.0:
		critical = maxf(critical, (25.0 - stats.hydration) / 25.0)
	if stats.radiation > 60.0:
		critical = maxf(critical, (stats.radiation - 60.0) / 40.0)

	if critical > 0.1 and _heart_cooldown <= 0.0 and not _heart_player.playing:
		_heart_player.stream = SFX_HEARTBEAT
		_heart_player.volume_db = lerpf(-20.0, -7.0, critical)
		_heart_player.pitch_scale = lerpf(0.95, 1.25, critical)
		_heart_player.play()
		_heart_cooldown = lerpf(3.2, 1.1, critical)

func _update_radiation_muffling(delta: float) -> void:
	if not _lowpass_effect:
		return
	var rad_f: float = clampf((stats.radiation - 35.0) / 65.0, 0.0, 1.0)
	var target_cutoff: float = lerpf(20500.0, 650.0, rad_f)
	_lowpass_effect.cutoff_hz = lerpf(_lowpass_effect.cutoff_hz, target_cutoff, 2.5 * delta)

func _on_item_picked_up(_item: ItemData) -> void:
	_sfx_player.stream = SFX_PICKUP
	_sfx_player.pitch_scale = randf_range(0.95, 1.05)
	_sfx_player.volume_db = -8.0
	_sfx_player.play()

func _on_item_consumed(_item: ItemData) -> void:
	_sfx_player.stream = SFX_CLICK
	_sfx_player.pitch_scale = 0.85
	_sfx_player.volume_db = -10.0
	_sfx_player.play()
