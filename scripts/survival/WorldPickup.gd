class_name WorldPickup
extends Area3D

@export var item_data: ItemData
## Opcional: sobrescreve o texto padrão do ItemData apenas para este objeto específico na cena
@export var custom_look_text: String = ""
@export var auto_snap_to_ground: bool = false

@export_group("Flutuação e Rotação")
## Altura base acima do chão (metros)
@export var float_height: float = 0.25
## Amplitude do movimento de subir e descer (metros)
@export var bob_amplitude: float = 0.08
## Velocidade da flutuação
@export var bob_speed: float = 2.4
## Velocidade de giro (graus por segundo)
@export var spin_speed_deg: float = 65.0
## Inclinação do eixo do objeto (graus) para dar destaque visual
@export_range(-45.0, 45.0) var axis_tilt_deg: float = 16.0

@export_group("Brilho ao Redor")
@export var glow_enabled: bool = true
@export var glow_color: Color = Color(1.0, 0.92, 0.72, 0.35)
## Tamanho do halo luminoso atrás do item
@export var glow_halo_size: float = 0.85
## Luz suave projetada no chão próximo (sem sombras para manter 60 FPS no navegador)
@export var ground_light_enabled: bool = true
@export var ground_light_energy: float = 0.55
@export var ground_light_range: float = 1.6

var _visual_pivot: Node3D
var _bob_time: float = 0.0
var _snapped: bool = false

func _ready() -> void:
	# Garante que o RayCast3D da câmera detecte este objeto
	monitorable = true
	monitoring = false

	# Fase aleatória para itens próximos não flutuarem em sincronia robótica
	_bob_time = randf() * TAU

	_setup_visual_pivot()
	if glow_enabled:
		_setup_glow_effects()

func _physics_process(_delta: float) -> void:
	if _snapped or not auto_snap_to_ground:
		set_physics_process(false)
		return
	_snapped = true
	set_physics_process(false)
	GroundSnap.snap_node_to_terrain(self, 0.35)

func _setup_visual_pivot() -> void:
	_visual_pivot = Node3D.new()
	_visual_pivot.name = "VisualPivot"
	_visual_pivot.position = Vector3(0.0, float_height, 0.0)
	_visual_pivot.rotation_degrees = Vector3(axis_tilt_deg * 0.5, randf() * 360.0, axis_tilt_deg)

	# Move todos os nós visuais (MeshInstance3D, modelos .glb, etc.) para dentro do pivô
	var visual_children: Array[Node3D] = []
	for child in get_children():
		if child is Node3D and not (child is CollisionShape3D):
			visual_children.append(child)

	add_child(_visual_pivot)

	for v_child in visual_children:
		var saved_transform := v_child.transform
		remove_child(v_child)
		_visual_pivot.add_child(v_child)
		v_child.transform = saved_transform

func _setup_glow_effects() -> void:
	# 1. Halo radial suave (funciona em modo Compatibility sem precisar de Glow pós-processado)
	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(glow_color.r, glow_color.g, glow_color.b, glow_color.a),
		Color(glow_color.r, glow_color.g, glow_color.b, glow_color.a * 0.25),
		Color(glow_color.r, glow_color.g, glow_color.b, 0.0)
	])
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])

	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 64
	tex.height = 64

	var halo := Sprite3D.new()
	halo.name = "GlowHalo"
	halo.texture = tex
	halo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	halo.shaded = false
	halo.no_depth_test = false
	halo.render_priority = -1
	halo.pixel_size = glow_halo_size / 64.0
	_visual_pivot.add_child(halo)

	# 2. Luz pontual leve para iluminar levemente o chão abaixo do item
	if ground_light_enabled and ground_light_energy > 0.0:
		var light := OmniLight3D.new()
		light.name = "PickupLight"
		light.light_color = Color(glow_color.r, glow_color.g, glow_color.b, 1.0)
		light.light_energy = ground_light_energy
		light.omni_range = ground_light_range
		light.omni_attenuation = 1.5
		light.shadow_enabled = false
		_visual_pivot.add_child(light)

func _process(delta: float) -> void:
	if not _visual_pivot:
		return

	_bob_time += delta * bob_speed
	_visual_pivot.position.y = float_height + sin(_bob_time) * bob_amplitude
	# Gira em torno do próprio eixo inclinado
	_visual_pivot.rotate_object_local(Vector3.UP, deg_to_rad(spin_speed_deg) * delta)

func get_look_text() -> String:
	if custom_look_text != "":
		return custom_look_text
	if item_data:
		return item_data.world_look_text
	return "Something is lying on the ground."

func collect() -> ItemData:
	var data := item_data
	queue_free()
	return data
