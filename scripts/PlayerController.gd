extends CharacterBody3D

@export_group("Velocidades")
@export var walk_speed: float = 3.2
@export var sprint_speed: float = 5.5
@export var acceleration: float = 10.0
@export var gravity: float = 18.0

@export_group("Subsistema de Sprint (Fôlego)")
## Tempo máximo correndo continuamente (segundos)
@export var max_sprint_duration: float = 5.0
## Tempo necessário para recuperar totalmente (segundos)
@export var sprint_recovery_duration: float = 5.0
## Atraso antes de começar a recuperar o fôlego após soltar o Shift
@export var recovery_delay: float = 0.4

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
var _somatic_time: float = 0.0
var _camera_pitch: float = 0.0
var _is_collapsed: bool = false
var is_control_locked: bool = false

# Estado do fôlego (0.0 a 100.0)
var sprint_stamina: float = 100.0
var is_sprint_exhausted: bool = false
var _recovery_delay_timer: float = 0.0

func _ready() -> void:
	add_to_group("player")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.4

	if stats:
		stats.player_collapsed.connect(_on_player_collapsed)

func _unhandled_input(event: InputEvent) -> void:
	if is_control_locked:
		return

	if event.is_action_pressed("ui_cancel"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if _is_collapsed:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_G and is_on_floor() and stats:
			stats.eat_contaminated_snow()

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		_camera_pitch -= event.relative.y * mouse_sensitivity
		_camera_pitch = clampf(_camera_pitch, deg_to_rad(-max_look_angle), deg_to_rad(max_look_angle))
		head.rotation.x = _camera_pitch

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta

	if _is_collapsed or is_control_locked:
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
	var is_moving: bool = input_dir != Vector2.ZERO

	# Verifica se pode sprintar (não está bloqueada pela trava de 5s e tem energia geral > 5)
	# Verifica se pode sprintar (não está bloqueada pela trava de 5s, tem energia > 5 e calor > 0)
	var can_move_fast: bool = not stats or (stats.energy > 5.0 and stats.warmth > 0.0)
	var wants_sprint: bool = Input.is_key_pressed(KEY_SHIFT) and input_dir.y < 0.0
	var is_sprinting: bool = wants_sprint and not is_sprint_exhausted and can_move_fast and sprint_stamina > 0.0
	_update_sprint_stamina(delta, is_sprinting)

	if stats:
		stats.is_moving = is_moving
		stats.is_sprinting = is_sprinting
		stats.sprint_stamina = sprint_stamina
		stats.is_sprint_exhausted = is_sprint_exhausted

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
	_update_somatic_camera(delta)

func _update_sprint_stamina(delta: float, is_sprinting: bool) -> void:
	var drain_per_sec: float = 100.0 / maxf(0.1, max_sprint_duration)
	var regen_per_sec: float = 100.0 / maxf(0.1, sprint_recovery_duration)

	if is_sprinting:
		sprint_stamina = maxf(0.0, sprint_stamina - drain_per_sec * delta)
		_recovery_delay_timer = recovery_delay

		# Zerou os 5s de corrida: ativa a proibição de sprintar por 5s até encher tudo
		if sprint_stamina <= 0.0:
			is_sprint_exhausted = true
			_recovery_delay_timer = 0.0
			if stats:
				stats.monologue_requested.emit("I'm out of breath... I need to slow down.", 2)
	else:
		if _recovery_delay_timer > 0.0 and not is_sprint_exhausted:
			_recovery_delay_timer -= delta
		else:
			sprint_stamina = minf(100.0, sprint_stamina + regen_per_sec * delta)
			# Libera o sprint novamente quando completar os 5s de recuperação
			if is_sprint_exhausted and sprint_stamina >= 100.0:
				is_sprint_exhausted = false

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

func _update_somatic_camera(delta: float) -> void:
	if not stats or not camera:
		return
	_somatic_time += delta

	var target_roll: float = 0.0
	var jitter := Vector3.ZERO

	# Hypothermia: irregular shivering / tremor below 40 warmth
	if stats.warmth < 40.0:
		var cold_f: float = clampf((40.0 - stats.warmth) / 40.0, 0.0, 1.0)
		var burst: float = maxf(0.0, sin(_somatic_time * 3.1) * sin(_somatic_time * 7.7))
		var amp: float = cold_f * (0.004 + 0.008 * burst)
		jitter = Vector3(
			sin(_somatic_time * 43.0) * amp,
			cos(_somatic_time * 51.0) * amp * 0.7,
			0.0
		)
		target_roll += sin(_somatic_time * 37.0) * cold_f * 0.012

	# Radiation sickness: slow disorienting nausea sway above 35 radiation
	if stats.radiation > 35.0:
		var rad_f: float = clampf((stats.radiation - 35.0) / 65.0, 0.0, 1.0)
		target_roll += sin(_somatic_time * 1.15) * rad_f * 0.065
		head.rotation.x = clampf(
			_camera_pitch + cos(_somatic_time * 0.85) * rad_f * 0.035,
			deg_to_rad(-max_look_angle),
			deg_to_rad(max_look_angle)
		)

	camera.position += jitter
	camera.rotation.z = lerpf(camera.rotation.z, target_roll, 6.0 * delta)

func set_near_heat_source(active: bool, warmth_mult: float, energy_mult: float) -> void:
	if stats:
		stats.is_near_fire = active
		stats.fire_warmth_mult = warmth_mult
		stats.fire_energy_mult = energy_mult

func set_in_shelter(active: bool, warmth_drain_mult: float, rad_mult: float) -> void:
	if stats:
		stats.is_sheltered = active
		stats.shelter_warmth_drain_mult = warmth_drain_mult
		stats.shelter_radiation_mult = rad_mult

func trigger_monologue(text: String, priority: int = 2) -> void:
	if stats:
		stats.monologue_requested.emit(text, priority)

func _on_player_collapsed(_reason: String) -> void:
	_is_collapsed = true
