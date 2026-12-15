class_name EndingEvaluator
extends CanvasLayer

enum EndingType {
	NONE,
	LESS_OF_EVILS,   # Ending 1: "December 25th"
	BAD_ENDING,      # Ending 2: "Threads (2027)"
	HORRIBLE_ENDING  # Ending 3: "You did not make it."
}

@export_group("Limiares de Final (Ao chegar no Celeiro)")
@export var max_radiation_for_live_birth: float = 55.0
@export var min_food_for_live_birth: float = 25.0
@export var min_hydration_for_live_birth: float = 25.0

@export_group("Mensagens Durante o Fade (5 Segundos)")
@export_multiline var msg_fade_ending_1: String = "December 25th.\n\nYou reached the ruined barn outside Buxton. Sheltered from the ash and wind, labor begins."
@export_multiline var msg_fade_ending_2: String = "You collapse onto the frozen straw inside the Buxton barn. Poisoned by fallout and hunger, labor begins."
@export_multiline var msg_fade_ending_3: String = "Your strength gives out. You sink into the frozen mud and ash, unable to rise again."

@export_group("Mensagens Finais (Após a Imagem)")
@export_multiline var doc_text_ending_1: String = "With fuel supplies exhausted, hypothermia, respiratory infections, and persistent radiation fall heavily upon the very young and the old.\n\nIn the first few winters, millions simply disappear."
@export var title_text_ending_2: String = "THREADS (2027)"
@export var title_text_ending_3: String = "You did not make it."

@export_group("Cenas")
@export var main_menu_scene_path: String = "res://scenes/MainMenu.tscn"

const TEX_ENDING_1 := preload("res://assets/concept_art/less_of_3_evils_ending.jpeg")
const TEX_ENDING_2 := preload("res://assets/concept_art/bad_ending.jpeg")
const TEX_ENDING_3 := preload("res://assets/concept_art/death.jpeg")
const FONT_DOC := preload("res://assets/Mom.ttf")

var active_ending: EndingType = EndingType.NONE
var _is_paused: bool = false

var _root_control: Control
var _bg_rect: ColorRect
var _transition_label: Label
var _image_rect: TextureRect
var _doc_label: Label
var _title_label: Label
var _button_box: HBoxContainer
var _pause_panel: ColorRect

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("ending_evaluator")

	_build_ui()
	_connect_player_signals.call_deferred()

func _connect_player_signals() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player:
		var stats := player.get_node_or_null("SurvivalStats")
		if stats and stats.has_signal("player_collapsed") and not stats.player_collapsed.is_connected(_on_player_collapsed):
			stats.player_collapsed.connect(_on_player_collapsed)

func _build_ui() -> void:
	_root_control = Control.new()
	_root_control.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_control.visible = false
	add_child(_root_control)

	_bg_rect = ColorRect.new()
	_bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_control.add_child(_bg_rect)

	_transition_label = Label.new()
	_transition_label.set_anchors_preset(Control.PRESET_CENTER)
	_transition_label.offset_left = -300
	_transition_label.offset_right = 300
	_transition_label.offset_top = -90
	_transition_label.offset_bottom = 90
	_transition_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_transition_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_transition_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_transition_label.add_theme_font_override("font", FONT_DOC)
	_transition_label.add_theme_font_size_override("font_size", 17)
	_transition_label.add_theme_color_override("font_color", Color(0.92, 0.92, 0.90, 1.0))
	_transition_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_transition_label.modulate.a = 0.0
	_root_control.add_child(_transition_label)

	_image_rect = TextureRect.new()
	_image_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_image_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_image_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_image_rect.modulate.a = 0.0
	_root_control.add_child(_image_rect)

	_title_label = Label.new()
	_title_label.set_anchors_preset(Control.PRESET_CENTER)
	_title_label.offset_left = -280
	_title_label.offset_right = 280
	_title_label.offset_top = -60
	_title_label.offset_bottom = 60
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_override("font", FONT_DOC)
	_title_label.add_theme_font_size_override("font_size", 29)
	_title_label.add_theme_color_override("font_color", Color(0.95, 0.95, 0.92, 1.0))
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_label.modulate.a = 0.0
	_root_control.add_child(_title_label)

	_doc_label = Label.new()
	_doc_label.set_anchors_preset(Control.PRESET_CENTER)
	_doc_label.offset_left = -280
	_doc_label.offset_right = 280
	_doc_label.offset_top = -110
	_doc_label.offset_bottom = 80
	_doc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_doc_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_doc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_doc_label.add_theme_font_override("font", FONT_DOC)
	_doc_label.add_theme_font_size_override("font_size", 15)
	_doc_label.add_theme_color_override("font_color", Color(0.92, 0.92, 0.90, 1.0))
	_doc_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_doc_label.modulate.a = 0.0
	_root_control.add_child(_doc_label)

	_button_box = HBoxContainer.new()
	_button_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_button_box.offset_top = -95
	_button_box.offset_bottom = -35
	_button_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_button_box.add_theme_constant_override("separation", 24)
	_button_box.visible = false
	_root_control.add_child(_button_box)

	var retry_btn := _make_button("TRY AGAIN")
	retry_btn.pressed.connect(_on_restart_pressed)
	_button_box.add_child(retry_btn)

	var menu_btn := _make_button("MAIN MENU")
	menu_btn.pressed.connect(_on_main_menu_pressed)
	_button_box.add_child(menu_btn)

	# Pause overlay
	_pause_panel = ColorRect.new()
	_pause_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_panel.color = Color(0.03, 0.04, 0.05, 0.78)
	_pause_panel.visible = false
	add_child(_pause_panel)

	var p_vbox := VBoxContainer.new()
	p_vbox.set_anchors_preset(Control.PRESET_CENTER)
	p_vbox.offset_left = -160
	p_vbox.offset_right = 160
	p_vbox.offset_top = -120
	p_vbox.offset_bottom = 120
	p_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	p_vbox.add_theme_constant_override("separation", 16)
	_pause_panel.add_child(p_vbox)

	var p_title := Label.new()
	p_title.text = "PAUSED"
	p_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p_title.add_theme_font_override("font", FONT_DOC)
	p_title.add_theme_font_size_override("font_size", 22)
	p_vbox.add_child(p_title)

	var resume_btn := _make_button("RESUME")
	resume_btn.pressed.connect(_toggle_pause)
	p_vbox.add_child(resume_btn)

	var p_restart_btn := _make_button("RESTART")
	p_restart_btn.pressed.connect(_on_restart_pressed)
	p_vbox.add_child(p_restart_btn)

	var p_menu_btn := _make_button("MAIN MENU")
	p_menu_btn.pressed.connect(_on_main_menu_pressed)
	p_vbox.add_child(p_menu_btn)

func _make_button(label_text: String) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(200, 44)
	btn.add_theme_font_override("font", FONT_DOC)
	btn.add_theme_font_size_override("font_size", 14)
	return btn

func _unhandled_input(event: InputEvent) -> void:
	if active_ending != EndingType.NONE:
		# No WebGL, garante que qualquer clique/tecla libere o cursor caso o navegador bloqueie o unlock automático
		if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return

	if event.is_action_pressed("ui_cancel"):
		_toggle_pause()
		get_viewport().set_input_as_handled()

func _toggle_pause() -> void:
	_is_paused = not _is_paused
	get_tree().paused = _is_paused
	_pause_panel.visible = _is_paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if _is_paused else Input.MOUSE_MODE_CAPTURED

func _on_player_collapsed(_reason: String) -> void:
	if active_ending != EndingType.NONE:
		return
	trigger_ending(EndingType.HORRIBLE_ENDING)

func evaluate_barn_arrival(stats) -> void:
	if active_ending != EndingType.NONE or not stats:
		return
	if "is_dead" in stats and stats.is_dead:
		return

	var healthy_enough: bool = (
		stats.radiation < max_radiation_for_live_birth
		and stats.food >= min_food_for_live_birth
		and stats.hydration >= min_hydration_for_live_birth
	)

	if healthy_enough:
		trigger_ending(EndingType.LESS_OF_EVILS)
	else:
		trigger_ending(EndingType.BAD_ENDING)

func trigger_ending(ending: EndingType) -> void:
	if active_ending != EndingType.NONE:
		return
	active_ending = ending
	_is_paused = false
	_pause_panel.visible = false
	get_tree().paused = false

	# Atribuição segura: evita erro fatal caso o nome da variável tenha mudado em outros scripts
	var tc := get_tree().get_first_node_in_group("time_controller")
	if tc and "is_paused" in tc:
		tc.is_paused = true

	var player := get_tree().get_first_node_in_group("player")
	if player:
		if "is_control_locked" in player:
			player.is_control_locked = true
		elif "_is_collapsed" in player:
			player._is_collapsed = true

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_root_control.visible = true
	_bg_rect.modulate.a = 0.0
	_transition_label.modulate.a = 0.0
	_image_rect.modulate.a = 0.0
	_title_label.modulate.a = 0.0
	_doc_label.modulate.a = 0.0
	_button_box.visible = false

	match ending:
		EndingType.LESS_OF_EVILS:
			_play_ending_1()
		EndingType.BAD_ENDING:
			_play_ending_2()
		EndingType.HORRIBLE_ENDING:
			_play_ending_3()

func _append_five_second_intro(tw: Tween, message: String) -> void:
	_transition_label.text = message
	tw.tween_property(_bg_rect, "modulate:a", 1.0, 3.5)
	tw.parallel().tween_property(_transition_label, "modulate:a", 1.0, 1.0).set_delay(0.3)
	tw.parallel().tween_property(_transition_label, "modulate:a", 0.0, 1.0).set_delay(4.0)

func _play_ending_1() -> void:
	_image_rect.texture = TEX_ENDING_1
	_doc_label.text = doc_text_ending_1

	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_append_five_second_intro(tw, msg_fade_ending_1)
	tw.tween_property(_image_rect, "modulate:a", 1.0, 1.5)
	tw.tween_interval(4.5)
	tw.tween_property(_image_rect, "modulate:a", 0.0, 1.8)
	tw.tween_property(_doc_label, "modulate:a", 1.0, 1.5)
	tw.tween_interval(2.0)
	tw.tween_callback(func(): _button_box.visible = true)

func _play_ending_2() -> void:
	_image_rect.texture = TEX_ENDING_2
	_title_label.text = title_text_ending_2

	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_append_five_second_intro(tw, msg_fade_ending_2)
	tw.tween_property(_image_rect, "modulate:a", 1.0, 1.5)
	tw.tween_interval(4.5)
	tw.tween_callback(_silence_ambience)
	tw.tween_callback(func():
		_image_rect.modulate.a = 0.0
		_title_label.modulate.a = 1.0
	)
	tw.tween_interval(2.5)
	tw.tween_callback(func(): _button_box.visible = true)

func _play_ending_3() -> void:
	_image_rect.texture = TEX_ENDING_3
	_title_label.text = title_text_ending_3

	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_append_five_second_intro(tw, msg_fade_ending_3)
	tw.tween_property(_image_rect, "modulate:a", 1.0, 1.4)
	tw.tween_interval(3.5)
	tw.tween_callback(func():
		_image_rect.modulate.a = 0.0
		_title_label.modulate.a = 1.0
	)
	tw.tween_interval(1.5)
	tw.tween_callback(func(): _button_box.visible = true)

func _silence_ambience() -> void:
	var root := get_tree().current_scene
	if not root:
		return
	var amb := root.get_node_or_null("AmbiencePlayer")
	if amb is AudioStreamPlayer:
		amb.stop()

func _on_restart_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_main_menu_pressed() -> void:
	get_tree().paused = false
	if ResourceLoader.exists(main_menu_scene_path):
		get_tree().change_scene_to_file(main_menu_scene_path)
	else:
		get_tree().reload_current_scene()
