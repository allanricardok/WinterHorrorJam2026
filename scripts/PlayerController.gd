extends CharacterBody3D

@export_group("Velocidades")
@export var walk_speed: float = 3.2
@export var sprint_speed: float = 5.5
@export var acceleration: float = 10.0
@export var gravity: float = 18.0

@export_group("Câmera e Mira")
@export var mouse_sensitivity: float = 0.0022
@export_range(45.0, 89.0) var max_look_angle: float = 80.0

@export_group("Head Bobble")
@export var bob_enabled: bool = true
@export var bob_frequency: float = 2.2
@export var bob_amplitude_y: float = 0.045
@export var bob_amplitude_x: float = 0.025

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var stats: SurvivalStats = $SurvivalStats

var _bob_timer: float = 0.0
var _camera_pitch: float = 0.0
var _is_collapsed: bool = false

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.4

	if stats:
		stats.player_collapsed.connect(_on_player_collapsed)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if _is_collapsed:
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		_camera_pitch -= event.relative.y * mouse_sensitivity
		_camera_pitch = clampf(_camera_pitch, deg_to_rad(-max_look_angle), deg_to_rad(max_look_angle))
		head.rotation.x = _camera_pitch

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta

	if _is_collapsed:
		velocity.x = lerpf(velocity.x, 0.0, 5.0 * delta)
		velocity.z = lerpf(velocity.z, 0.0, 5.0 * delta)
		move_and_slide()
		return

	var input_dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		input_dir.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		input_dir.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		input_dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		input_dir.x += 1.0

	input_dir = input_dir.normalized()

	# Só permite correr se houver energia mínima (> 5)
	var can_sprint: bool = not stats or stats.energy > 5.0
	var is_sprinting: bool = Input.is_key_pressed(KEY_SHIFT) and input_dir.y < 0.0 and can_sprint

	if stats:
		stats.is_sprinting = is_sprinting

	var speed_penalty: float = stats.get_speed_multiplier() if stats else 1.0
	var target_speed: float = (sprint_speed if is_sprinting else walk_speed) * speed_penalty

	var direction: Vector3 = (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()

	if direction != Vector3.ZERO:
		velocity.x = lerpf(velocity.x, direction.x * target_speed, acceleration * delta)
		velocity.z = lerpf(velocity.z, direction.z * target_speed, acceleration * delta)
	else:
		velocity.x = lerpf(velocity.x, 0.0, acceleration * delta)
		velocity.z = lerpf(velocity.z, 0.0, acceleration * delta)

	move_and_slide()
	_update_head_bob(delta)

func _update_head_bob(delta: float) -> void:
	if not bob_enabled:
		camera.position = camera.position.lerp(Vector3.ZERO, 10.0 * delta)
		return

	var horizontal_speed: float = Vector2(velocity.x, velocity.z).length()

	if is_on_floor() and horizontal_speed > 0.2:
		_bob_timer += delta * horizontal_speed * bob_frequency
		var target_pos := Vector3(
			cos(_bob_timer * 0.5) * bob_amplitude_x,
			sin(_bob_timer) * bob_amplitude_y,
			0.0
		)
		camera.position = camera.position.lerp(target_pos, 12.0 * delta)
	else:
		_bob_timer = 0.0
		camera.position = camera.position.lerp(Vector3.ZERO, 8.0 * delta)

# Métodos chamados pelo HeatSource da Etapa 1
func set_near_heat_source(active: bool, warmth_mult: float, energy_mult: float) -> void:
	if stats:
		stats.is_near_fire = active
		stats.fire_warmth_mult = warmth_mult
		stats.fire_energy_mult = energy_mult

# No PlayerController.gd, mantenha ou ajuste para:
func trigger_monologue(text: String, priority: int = 2) -> void:
	if stats:
		stats.monologue_requested.emit(text, priority)

func _on_player_collapsed(_reason: String) -> void:
	_is_collapsed = true
