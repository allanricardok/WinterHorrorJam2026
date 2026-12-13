extends Control

@export var game_scene_path: String = "res://scenes/map.tscn"

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _on_start_pressed() -> void:
	get_tree().change_scene_to_file(game_scene_path)

func _on_quit_pressed() -> void:
	get_tree().quit()
