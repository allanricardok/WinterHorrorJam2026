class_name ColdOpenIntro
extends CanvasLayer

const TEX_HOUSE := preload("res://assets/concept_art/ruths_house_start.jpeg")
const FONT_DOC := preload("res://assets/Mom«t___.ttf")

@export var enabled: bool = true

var _root: Control
var _bg: ColorRect
var _img: TextureRect
var _label: Label
var _hint: Label
var _finished: bool = false

func _ready() -> void:
	layer = 95
	if not enabled:
		queue_free()
		return

	_build_ui()
	_start_sequence.call_deferred()

func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	_bg = ColorRect.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.color = Color(0.0, 0.0, 0.0, 1.0)
	_root.add_child(_bg)

	_img = TextureRect.new()
	_img.set_anchors_preset(Control.PRESET_FULL_RECT)
	_img.texture = TEX_HOUSE
	_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_img.modulate = Color(0.65, 0.65, 0.65, 0.0)
	_root.add_child(_img)

	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_CENTER)
	_label.offset_left = -290
	_label.offset_right = 290
	_label.offset_top = -120
	_label.offset_bottom = 100
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_override("font", FONT_DOC)
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", Color(0.94, 0.92, 0.88, 1.0))
	_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	_label.add_theme_constant_override("outline_size", 6)
	_label.text = "SHEFFIELD — DECEMBER 2027\nFour months after the exchange.\n\nGrandmother died first in the cellar. Then the looters came and killed Mom and Dad for what little we had left.\nI wrapped them in black plastic like the leaflets said.\nThere is nothing left here. I have to reach Buxton before the baby comes."
	_label.modulate.a = 0.0
	_root.add_child(_label)

	_hint = Label.new()
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_top = -48
	_hint.offset_bottom = -16
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_override("font", FONT_DOC)
	_hint.add_theme_font_size_override("font_size", 11)
	_hint.add_theme_color_override("font_color", Color(0.75, 0.72, 0.64, 0.85))
	_hint.text = "[ PRESS SPACE OR CLICK TO STEP OUTSIDE ]"
	_hint.modulate.a = 0.0
	_root.add_child(_hint)

func _start_sequence() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player:
		player.is_control_locked = true
	var tc := get_tree().get_first_node_in_group("time_controller")
	if tc:
		tc.is_paused = true

	var tw := create_tween()
	tw.tween_property(_img, "modulate:a", 1.0, 1.4)
	tw.parallel().tween_property(_label, "modulate:a", 1.0, 1.6)
	tw.tween_interval(1.0)
	tw.tween_property(_hint, "modulate:a", 1.0, 0.8)

func _input(event: InputEvent) -> void:
	if _finished:
		return
	var advance: bool = false
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_E]:
			advance = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		advance = true

	if advance:
		get_viewport().set_input_as_handled()
		_finish_intro()

func _finish_intro() -> void:
	if _finished:
		return
	_finished = true

	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 1.0)
	tw.tween_callback(_release_control)

func _release_control() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player:
		player.is_control_locked = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		if player.has_method("trigger_monologue"):
			player.trigger_monologue("Follow the road southwest out of Sheffield... Look for the Buxton signs and stay near the fires.", 2)
	var tc := get_tree().get_first_node_in_group("time_controller")
	if tc:
		tc.is_paused = false
	queue_free()
