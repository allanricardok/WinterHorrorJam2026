class_name WorldPickup
extends Area3D

@export var item_data: ItemData
## Opcional: sobrescreve o texto padrão do ItemData apenas para este objeto específico na cena
@export var custom_look_text: String = ""

func _ready() -> void:
	# Garante que o RayCast3D da câmera detecte este objeto
	monitorable = true
	monitoring = false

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
