class_name InventorySystem
extends Node

signal monologue_requested(text: String, priority: int)
signal inventory_changed(items: Array[ItemData], selected_index: int)
signal item_picked_up(item: ItemData)
signal item_consumed(item: ItemData)

@export_group("Configuração do Inventário")
@export var max_slots: int = 5
@export var interaction_distance: float = 2.8

@export_group("Referências (Preenchidas automaticamente se vazias)")
@export var camera: Camera3D
@export var stats: SurvivalStats

var items: Array[ItemData] = []
var selected_index: int = 0

var _raycast: RayCast3D
var _hand_holder: Node3D
var _current_hand_visual: Node3D
var _hovered_pickup: WorldPickup = null
var _hovered_water: ContaminatedWaterSource = null
var _last_looked_id: int = -1
var _look_cooldown: float = 0.0

func _ready() -> void:
	var player := get_parent()
	if not camera and player:
		camera = player.get_node_or_null("Head/Camera3D")
	if not stats and player:
		stats = player.get_node_or_null("SurvivalStats")

	_setup_raycast()
	_setup_hand_holder()

func _setup_raycast() -> void:
	if not camera:
		return
	_raycast = camera.get_node_or_null("InteractionRay")
	if not _raycast:
		_raycast = RayCast3D.new()
		_raycast.name = "InteractionRay"
		camera.add_child(_raycast)

	_raycast.target_position = Vector3(0.0, 0.0, -interaction_distance)
	_raycast.collide_with_areas = true
	_raycast.collide_with_bodies = true
	_raycast.enabled = true

func _setup_hand_holder() -> void:
	if not camera:
		return
	_hand_holder = camera.get_node_or_null("HandHolder")
	if not _hand_holder:
		_hand_holder = Node3D.new()
		_hand_holder.name = "HandHolder"
		camera.add_child(_hand_holder)

func _process(delta: float) -> void:
	if stats and stats.is_dead:
		return
	if _look_cooldown > 0.0:
		_look_cooldown -= delta
	_update_hovered_object()

func _update_hovered_object() -> void:
	if not _raycast:
		return
	var collider := _raycast.get_collider()
	var pickup: WorldPickup = null
	var water: ContaminatedWaterSource = null

	if collider is WorldPickup:
		pickup = collider
	elif collider and collider.get_parent() is WorldPickup:
		pickup = collider.get_parent()
	elif collider is ContaminatedWaterSource:
		water = collider
	elif collider and collider.get_parent() is ContaminatedWaterSource:
		water = collider.get_parent()

	if pickup != _hovered_pickup:
		_hovered_pickup = pickup
		if _hovered_pickup:
			var obj_id: int = _hovered_pickup.get_instance_id()
			if obj_id != _last_looked_id or _look_cooldown <= 0.0:
				_last_looked_id = obj_id
				_look_cooldown = 3.0
				monologue_requested.emit(_hovered_pickup.get_look_text(), 2)

	if water != _hovered_water:
		_hovered_water = water
		if _hovered_water:
			var w_id: int = _hovered_water.get_instance_id()
			if w_id != _last_looked_id or _look_cooldown <= 0.0:
				_last_looked_id = w_id
				_look_cooldown = 3.0
				monologue_requested.emit(_hovered_water.get_look_text(), 2)

func _unhandled_input(event: InputEvent) -> void:
	if stats and stats.is_dead:
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return

	if event is InputEventMouseButton and event.pressed:
		# Scroll: alterna entre os itens carregados
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cycle_selection(-1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cycle_selection(1)
		# Botão Esquerdo: EXCLUSIVO para pegar objetos no mundo (ou beber água contaminada)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if _hovered_pickup:
				_try_pickup(_hovered_pickup)
			elif _hovered_water and stats:
				_hovered_water.drink(stats)
		# Botão Direito: EXCLUSIVO para usar/consumir o item selecionado na mão
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_try_use_selected()

	# Tecla E também coleta o item mirado ou bebe água contaminada
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_E:
			if _hovered_pickup:
				_try_pickup(_hovered_pickup)
			elif _hovered_water and stats:
				_hovered_water.drink(stats)

func _cycle_selection(direction: int) -> void:
	if items.is_empty():
		_update_hand_visual()
		monologue_requested.emit("My pockets are empty.", 2)
		return

	selected_index = posmod(selected_index + direction, items.size())
	_update_hand_visual()

	var current_item: ItemData = items[selected_index]
	var slot_tag: String = "[%d/%d] " % [selected_index + 1, items.size()]
	monologue_requested.emit(slot_tag + current_item.inventory_select_text, 2)
	inventory_changed.emit(items, selected_index)

func _try_pickup(pickup: WorldPickup) -> void:
	if items.size() >= max_slots:
		monologue_requested.emit("I can't carry anything else. My pockets are full.", 2)
		return

	var data: ItemData = pickup.collect()
	_hovered_pickup = null
	if not data:
		return

	items.append(data)
	selected_index = items.size() - 1
	_update_hand_visual()

	var slot_tag: String = "[%d/%d] " % [selected_index + 1, items.size()]
	monologue_requested.emit("Picked up: " + data.item_name + " " + slot_tag, 2)
	item_picked_up.emit(data)
	inventory_changed.emit(items, selected_index)

func _try_use_selected() -> void:
	if items.is_empty():
		return

	var item: ItemData = items[selected_index]
	if not item.is_consumable:
		monologue_requested.emit(item.inventory_select_text, 2)
		return

	if stats:
		stats.apply_item(item)

	monologue_requested.emit(item.consume_text, 2)
	item_consumed.emit(item)
	items.remove_at(selected_index)

	if items.is_empty():
		selected_index = 0
	else:
		selected_index = clampi(selected_index, 0, items.size() - 1)

	_update_hand_visual()
	inventory_changed.emit(items, selected_index)

func _update_hand_visual() -> void:
	if _current_hand_visual:
		_current_hand_visual.queue_free()
		_current_hand_visual = null

	if items.is_empty() or not _hand_holder:
		return

	var current_item: ItemData = items[selected_index]
	if current_item and current_item.hand_model_scene:
		var instance := current_item.hand_model_scene.instantiate()
		if instance is Node3D:
			_current_hand_visual = instance
			_hand_holder.add_child(_current_hand_visual)
			_current_hand_visual.scale = current_item.hand_scale
			_current_hand_visual.position = current_item.hand_offset
			_current_hand_visual.rotation_degrees = current_item.hand_rotation_deg
