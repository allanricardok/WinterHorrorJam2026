class_name HeatSource
extends Area3D

## Multiplicador aplicado sobre a taxa de recuperação de calor do jogador
@export var warmth_recovery_multiplier: float = 1.0
## Multiplicador aplicado sobre a taxa de recuperação de energia ao descansar perto do fogo
@export var energy_recovery_multiplier: float = 1.0
## Frase narrada na primeira vez que o jogador entra na área de calor
@export var enter_monologue: String = "Some warmth is still radiating from here."

const SFX_FIRE_CRACKLE := preload("res://DownloadedAssets/Voxel_Winter_Christmas_Pack_DEMO/Audio/WAV/fireplace_crackle_loop.wav")

var _has_narrated: bool = false
var _fire_audio: AudioStreamPlayer3D = null
var _snapped: bool = false

func _ready() -> void:
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_setup_fire_audio()

func _physics_process(_delta: float) -> void:
	if not _snapped:
		_snapped = true
		set_physics_process(false)
		GroundSnap.snap_node_to_terrain(self, 1.15)

func _setup_fire_audio() -> void:
	_fire_audio = AudioStreamPlayer3D.new()
	_fire_audio.name = "FireCrackleAudio3D"
	_fire_audio.stream = SFX_FIRE_CRACKLE
	_fire_audio.volume_db = -6.0
	_fire_audio.unit_size = 3.5
	_fire_audio.max_distance = 14.0
	_fire_audio.autoplay = true
	_fire_audio.finished.connect(_fire_audio.play)
	add_child(_fire_audio)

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
