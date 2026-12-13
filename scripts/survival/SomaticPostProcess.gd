class_name SomaticPostProcess
extends CanvasLayer

const POST_SHADER := preload("res://shaders/psx_post.gdshader")

@export var stats: SurvivalStats

var _rect: ColorRect
var _mat: ShaderMaterial
var _target_frost: float = 0.0
var _target_rad: float = 0.0
var _current_frost: float = 0.0
var _current_rad: float = 0.0

func _ready() -> void:
	layer = 50
	_build_overlay()
	_resolve_stats.call_deferred()

func _build_overlay() -> void:
	_rect = ColorRect.new()
	_rect.name = "PSX16mmOverlay"
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = POST_SHADER
	_rect.material = _mat
	add_child(_rect)

func _resolve_stats() -> void:
	if not stats:
		var parent := get_parent()
		if parent:
			stats = parent.get_node_or_null("SurvivalStats")
	if not stats:
		var player := get_tree().get_first_node_in_group("player")
		if player:
			stats = player.get_node_or_null("SurvivalStats")
	if stats and not stats.stats_updated.is_connected(_on_stats_updated):
		stats.stats_updated.connect(_on_stats_updated)
		_on_stats_updated(stats.energy, stats.food, stats.hydration, stats.warmth, stats.radiation)

func _on_stats_updated(_energy: float, _food: float, _hydration: float, warmth: float, radiation: float) -> void:
	# Frost creeps in below 45 warmth, peaks at 0
	_target_frost = clampf((45.0 - warmth) / 45.0, 0.0, 1.0)
	# Radiation tunnel blur & chromatic aberration ramps up above 30 radiation
	_target_rad = clampf((radiation - 30.0) / 70.0, 0.0, 1.0)

func _process(delta: float) -> void:
	if not _mat:
		return
	_current_frost = lerpf(_current_frost, _target_frost, 2.5 * delta)
	_current_rad = lerpf(_current_rad, _target_rad, 2.0 * delta)
	_mat.set_shader_parameter("frost_intensity", _current_frost)
	_mat.set_shader_parameter("radiation_intensity", _current_rad)
