class_name MonologueUI
extends CanvasLayer

@export_group("Configuração Typewriter")
@export var chars_per_second: float = 38.0
@export var display_duration: float = 4.5
@export var fade_speed: float = 2.5

@export_group("Debug HUD (Testes de Game Design)")
## Mostra ou esconde as barras numéricas de teste no canto superior esquerdo
@export var show_debug_hud: bool = true:
	set(value):
		show_debug_hud = value
		if _debug_panel:
			_debug_panel.visible = show_debug_hud
@export var toggle_debug_key: Key = KEY_F1

@export_group("Referências (Automáticas se for filho do Player)")
@export var stats: SurvivalStats
@export var inventory: InventorySystem

@export_group("Áudio Opcional")
@export var type_sound: AudioStreamPlayer

const DEFAULT_TYPE_SFX := preload("res://DownloadedAssets/assets/audio/click.wav")

@onready var line1: Label = $MarginContainer/VBoxContainer/VBoxContainerLine1
@onready var line2: Label = $MarginContainer/VBoxContainer/VBoxContainerLine2

# Estado do Monólogo
var _l1_full_text: String = ""
var _l1_timer: float = 0.0
var _l1_alpha: float = 0.0

var _l2_full_text: String = ""
var _l2_visible_chars: float = 0.0
var _l2_timer: float = 0.0
var _l2_alpha: float = 0.0
var _l2_priority: int = 3
var _is_typing: bool = false

# Nós do Painel de Debug
var _debug_panel: PanelContainer
var _debug_bars: Dictionary = {}
var _debug_labels: Dictionary = {}
var _debug_state_label: Label

func _ready() -> void:
	line1.text = ""
	line2.text = ""
	line1.modulate.a = 0.0
	line2.modulate.a = 0.0

	var parent := get_parent()
	if not stats and parent:
		stats = parent.get_node_or_null("SurvivalStats")
	if not inventory and parent:
		inventory = parent.get_node_or_null("InventorySystem")

	if not stats:
		var player := get_tree().get_first_node_in_group("player")
		if not player and parent:
			player = parent.get_node_or_null("Player")
		if player:
			stats = player.get_node_or_null("SurvivalStats")
			inventory = player.get_node_or_null("InventorySystem")

	_setup_debug_hud()

	if not type_sound:
		type_sound = AudioStreamPlayer.new()
		type_sound.name = "TypewriterTick"
		type_sound.stream = DEFAULT_TYPE_SFX
		type_sound.volume_db = -20.0
		add_child(type_sound)

	if stats:
		stats.monologue_requested.connect(show_monologue)
		stats.stats_updated.connect(_on_stats_updated)
		_on_stats_updated(stats.energy, stats.food, stats.hydration, stats.warmth, stats.radiation)
	if inventory:
		inventory.monologue_requested.connect(show_monologue)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == toggle_debug_key:
			show_debug_hud = not show_debug_hud

func _setup_debug_hud() -> void:
	_debug_panel = PanelContainer.new()
	_debug_panel.name = "DebugStatsPanel"
	_debug_panel.position = Vector2(16, 16)
	_debug_panel.custom_minimum_size = Vector2(250, 0)
	_debug_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_debug_panel.visible = show_debug_hud

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.05, 0.05, 0.05, 0.72)
	panel_style.border_color = Color(0.4, 0.4, 0.4, 0.6)
	panel_style.set_border_width_all(1)
	panel_style.set_content_margin_all(10)
	_debug_panel.add_theme_stylebox_override("panel", panel_style)
	add_child(_debug_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	_debug_panel.add_child(vbox)

	var title := Label.new()
	title.text = "DEBUG STATS (F1 para ocultar)"
	title.add_theme_font_size_override("font_size", 12)
	title.modulate = Color(0.8, 0.8, 0.7)
	vbox.add_child(title)

	var metrics := [
		["energy", "Energia", Color(0.35, 0.82, 0.45)],
		["food", "Alimentação", Color(0.85, 0.68, 0.25)],
		["hydration", "Hidratação", Color(0.28, 0.65, 0.92)],
		["warmth", "Calor", Color(0.95, 0.42, 0.20)],
		["radiation", "Radiação", Color(0.85, 0.22, 0.35)]
	]

	for m in metrics:
		var key: String = m[0]
		var label_name: String = m[1]
		var bar_color: Color = m[2]

		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 1)
		vbox.add_child(row)

		var lbl := Label.new()
		lbl.text = "%s: 100.0" % label_name
		lbl.add_theme_font_size_override("font_size", 13)
		row.add_child(lbl)
		_debug_labels[key] = lbl

		var bar := ProgressBar.new()
		bar.min_value = 0.0
		bar.max_value = 100.0
		bar.value = 100.0 if key != "radiation" else 0.0
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(220, 10)

		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.15, 0.15, 0.15, 0.9)
		var fill := StyleBoxFlat.new()
		fill.bg_color = bar_color

		bar.add_theme_stylebox_override("background", bg)
		bar.add_theme_stylebox_override("fill", fill)
		row.add_child(bar)
		_debug_bars[key] = bar

	_debug_state_label = Label.new()
	_debug_state_label.text = "Estado: Normal | Vel: 100%"
	_debug_state_label.add_theme_font_size_override("font_size", 12)
	_debug_state_label.modulate = Color(0.75, 0.9, 0.75)
	vbox.add_child(_debug_state_label)

func _on_stats_updated(energy: float, food: float, hydration: float, warmth: float, radiation: float) -> void:
	if not _debug_panel or not _debug_panel.visible:
		return

	_debug_bars["energy"].value = energy
	_debug_labels["energy"].text = "Energia: %.1f / 100" % energy

	_debug_bars["food"].value = food
	_debug_labels["food"].text = "Alimentação: %.1f / 100" % food

	_debug_bars["hydration"].value = hydration
	_debug_labels["hydration"].text = "Hidratação: %.1f / 100" % hydration

	_debug_bars["warmth"].value = warmth
	_debug_labels["warmth"].text = "Calor: %.1f / 100" % warmth

	_debug_bars["radiation"].value = radiation
	_debug_labels["radiation"].text = "Radiação: %.1f / 100" % radiation

	if stats and _debug_state_label:
		var flags: Array[String] = []
		if stats.is_sprinting:
			flags.append("CORRENDO")
		elif stats.is_moving:
			flags.append("ANDANDO")
		else:
			flags.append("PARADO")

		if stats.is_sprint_exhausted:
			flags.append("SEM FÔLEGO (BLOQUEADO)")
		if stats.is_near_fire:
			flags.append("FOGUEIRA")
		if stats.is_sheltered:
			flags.append("ABRIGO")

		var clock_str: String = ""
		var tc := get_tree().get_first_node_in_group("time_controller")
		if tc and tc.has_method("get_formatted_clock"):
			clock_str = "\n" + tc.get_formatted_clock()

		var speed_pct: int = int(stats.get_speed_multiplier() * 100.0)
		var stam_pct: int = int(stats.sprint_stamina)
		_debug_state_label.text = "Estado: %s\nFôlego Sprint: %d%% | Vel: %d%%%s\n[G] Comer neve cinza" % [", ".join(flags), stam_pct, speed_pct, clock_str]
		
func show_monologue(text: String, priority: int = 2) -> void:
	if text.strip_edges() == "":
		return

	if text == _l2_full_text and _l2_alpha > 0.3:
		_l2_timer = display_duration
		return

	if priority == 1:
		_l1_full_text = ""
		_l1_alpha = 0.0
		line1.text = ""
	elif _l2_full_text != "" and _l2_alpha > 0.15:
		_l1_full_text = _l2_full_text
		line1.text = _l1_full_text
		line1.visible_characters = -1
		_l1_alpha = minf(_l2_alpha, 0.72)
		_l1_timer = maxf(_l2_timer, 2.5)

	_l2_full_text = text
	_l2_visible_chars = 0.0
	_l2_timer = display_duration
	_l2_alpha = 1.0
	_l2_priority = priority
	_is_typing = true

	line2.text = _l2_full_text
	line2.visible_characters = 0
	line2.modulate.a = 1.0

func _process(delta: float) -> void:
	_process_line2(delta)
	_process_line1(delta)

func _process_line2(delta: float) -> void:
	if _l2_full_text == "":
		return

	if _is_typing:
		var prev_int: int = int(_l2_visible_chars)
		_l2_visible_chars += chars_per_second * delta
		var curr_int: int = int(_l2_visible_chars)

		if curr_int > prev_int:
			line2.visible_characters = curr_int
			if type_sound and curr_int <= _l2_full_text.length():
				var ch: String = _l2_full_text[curr_int - 1]
				if ch != " " and not type_sound.playing:
					type_sound.pitch_scale = randf_range(0.92, 1.08)
					type_sound.play()

		if curr_int >= _l2_full_text.length():
			line2.visible_characters = -1
			_is_typing = false
	else:
		if _l2_priority != 1:
			_l2_timer -= delta
			if _l2_timer <= 0.0:
				_l2_alpha = maxf(0.0, _l2_alpha - fade_speed * delta)
				line2.modulate.a = _l2_alpha
				if _l2_alpha <= 0.0:
					_l2_full_text = ""
					line2.text = ""

func _process_line1(delta: float) -> void:
	if _l1_full_text == "":
		return

	_l1_timer -= delta
	if _l1_timer <= 0.0:
		_l1_alpha = maxf(0.0, _l1_alpha - fade_speed * delta)
		line1.modulate.a = _l1_alpha
		if _l1_alpha <= 0.0:
			_l1_full_text = ""
			line1.text = ""
	else:
		line1.modulate.a = _l1_alpha
