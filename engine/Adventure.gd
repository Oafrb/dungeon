extends Control

const PIXELS := 100.0
const PLANETS := {
	"ocean": preload("res://Planets/Rivers/Rivers.tscn"),
	"dry": preload("res://Planets/DryTerran/DryTerran.tscn"),
	"islands": preload("res://Planets/LandMasses/LandMasses.tscn"),
	"barren": preload("res://Planets/NoAtmosphere/NoAtmosphere.tscn"),
	"gas": preload("res://Planets/GasPlanet/GasPlanet.tscn"),
	"layered_gas": preload("res://Planets/GasPlanetLayers/GasPlanetLayers.tscn"),
	"ice": preload("res://Planets/IceWorld/IceWorld.tscn"),
	"lava": preload("res://Planets/LavaWorld/LavaWorld.tscn"),
	"asteroid": preload("res://Planets/Asteroids/Asteroid.tscn"),
	"black_hole": preload("res://Planets/BlackHole/BlackHole.tscn"),
	"galaxy": preload("res://Planets/Galaxy/Galaxy.tscn"),
	"star": preload("res://Planets/Star/Star.tscn"),
}

const QUESTIONS := [
	{
		"title": "A signal flickers in the dark.",
		"answers": [
			["LISTEN", "Try to understand who is calling.", "ocean", "A living ocean answers your signal."],
			["GATHER", "Look for what could keep the ship alive.", "islands", "Mineral rich islands turn in the starlight."],
			["VENTURE", "Follow the signal beyond the charted sky.", "black_hole", "A black hole bends the route into the unknown."],
			["WANDER", "Let the current carry you somewhere new.", "asteroid", "A drifting asteroid field crosses your path."],
		],
	},
	{
		"title": "The ship asks what comes next.",
		"answers": [
			["MAKE PEACE", "Answer the faint life signs below.", "ocean", "New life stirs beneath the blue clouds."],
			["PROSPECT", "Scan the bright seams under the crust.", "barren", "A quiet mineral world glints in your scanner."],
			["GO FURTHER", "Take the route around the impossible.", "galaxy", "A whole galaxy opens beyond the event horizon."],
			["KEEP MOVING", "Land wherever the drive takes you.", "ice", "A distant ice world rises through the dark."],
		],
	},
	{
		"title": "A new horizon takes shape.",
		"answers": [
			["NURTURE", "Search for a place to build a home.", "dry", "A dry world waits for its first green season."],
			["CLAIM", "Follow the energy beneath the surface.", "lava", "A volcanic world burns with useful energy."],
			["OBSERVE", "Study the giant in the distance.", "layered_gas", "A vast gas giant rolls in painted bands."],
			["SHELTER", "Head toward the nearest warm light.", "star", "A young star floods the viewport with color."],
		],
	},
]

var question_index := -1
var world_index := 0
var current_planet: Control
var current_planet_extent := 1.0
var planet_viewport: SubViewport
var last_layout_size := Vector2.ZERO
var current_question: Dictionary
var story_label: Label
var choices: VBoxContainer
var input_row: Control
var free_text: LineEdit
var input_display: Label
var input_cursor_visible := true
var input_blink_elapsed := 0.0
var font: Font
var world_history: Array[String] = []

func _ready() -> void:
	font = load("res://QuinqueFive.ttf")
	_build_interface()
	_update_planet_viewport()
	_show_start()
	_set_planet("ocean", 20261128)

func _build_interface() -> void:
	var background := ColorRect.new()
	background.color = Color.BLACK
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var planet_view := SubViewportContainer.new()
	planet_view.name = "PlanetView"
	planet_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	planet_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	planet_view.stretch = false
	add_child(planet_view)
	planet_viewport = SubViewport.new()
	planet_viewport.name = "PlanetViewport"
	planet_viewport.size = Vector2i(512, 512)
	planet_viewport.transparent_bg = true
	planet_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	planet_view.add_child(planet_viewport)
	var planet_holder := Control.new()
	planet_holder.name = "PlanetHolder"
	planet_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	planet_viewport.add_child(planet_holder)

	var safe_area := MarginContainer.new()
	safe_area.name = "SafeArea"
	safe_area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Center the text column as a block; keep its contents left aligned.
	safe_area.anchor_left = 0.08
	safe_area.anchor_right = 0.92
	# Keep all story controls in a dedicated lower band, clear of the planet.
	safe_area.anchor_top = 0.52
	safe_area.add_theme_constant_override("margin_left", 0)
	safe_area.add_theme_constant_override("margin_right", 0)
	safe_area.add_theme_constant_override("margin_top", 14)
	safe_area.add_theme_constant_override("margin_bottom", 12)
	add_child(safe_area)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_BEGIN
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 4)
	safe_area.add_child(column)
	story_label = _label(11, Color("#f2f8ff"))
	story_label.custom_minimum_size = Vector2(0, 36)
	story_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	story_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story_label.max_lines_visible = 2
	story_label.clip_text = true
	story_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	column.add_child(story_label)
	choices = VBoxContainer.new()
	choices.custom_minimum_size = Vector2(0, 139)
	choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choices.add_theme_constant_override("separation", 1)
	column.add_child(choices)
	input_row = Control.new()
	input_row.custom_minimum_size = Vector2(0, 36)
	free_text = LineEdit.new()
	free_text.custom_minimum_size = Vector2(0, 36)
	free_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	free_text.add_theme_font_override("font", font)
	free_text.add_theme_font_size_override("font_size", 9)
	free_text.add_theme_color_override("font_color", Color(0, 0, 0, 0))
	free_text.add_theme_color_override("font_placeholder_color", Color(0, 0, 0, 0))
	free_text.add_theme_color_override("caret_color", Color(0, 0, 0, 0))
	free_text.add_theme_stylebox_override("normal", _flat_style())
	free_text.add_theme_stylebox_override("focus", _flat_style())
	free_text.add_theme_stylebox_override("read_only", _flat_style())
	free_text.text_submitted.connect(_submit_free_text)
	free_text.text_changed.connect(_update_input_display)
	input_row.add_child(free_text)
	input_display = _label(9, Color("#eaf4ff"))
	input_display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	input_display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	input_row.add_child(input_display)
	column.add_child(input_row)

func _label(size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label

func _process(delta: float) -> void:
	if get_viewport_rect().size != last_layout_size:
		_update_planet_viewport()
	input_blink_elapsed += delta
	if input_blink_elapsed >= 0.5:
		input_blink_elapsed = 0.0
		input_cursor_visible = not input_cursor_visible
		if is_instance_valid(free_text) and free_text.visible:
			_update_input_display(free_text.text)

func _update_planet_viewport() -> void:
	var screen_size := get_viewport_rect().size
	if screen_size.x <= 0.0 or screen_size.y <= 0.0:
		return
	last_layout_size = screen_size
	planet_viewport.size = Vector2i(
		maxi(1, roundi(screen_size.x)),
		maxi(1, roundi(screen_size.y))
	)
	if is_instance_valid(current_planet):
		_position_planet()

func _update_input_display(value: String) -> void:
	if not is_instance_valid(input_display):
		return
	var caret := "_" if input_cursor_visible else " "
	input_display.text = "> " + (value if not value.is_empty() else "ENTER TEXT") + caret

func _type_text(label: Label, value: String) -> void:
	label.text = ""
	for character in value:
		if not is_instance_valid(label):
			return
		label.text += character
		await get_tree().create_timer(0.035).timeout

func _type_button(button: Button, value: String) -> void:
	button.text = ""
	for character in value:
		if not is_instance_valid(button):
			return
		button.text += character
		await get_tree().create_timer(0.035).timeout

func _show_start() -> void:
	story_label.text = ""
	input_row.visible = false
	free_text.visible = false
	_clear_choices()
	_add_button("START JOURNEY", _start_journey)

func _start_journey() -> void:
	question_index = 0
	_show_question()

func _show_question() -> void:
	current_question = QUESTIONS[question_index % QUESTIONS.size()]
	_type_text(story_label, "> " + current_question["title"])
	input_row.visible = true
	free_text.visible = true
	free_text.clear()
	_update_input_display("")
	_clear_choices()
	for answer in current_question["answers"]:
		_add_button(answer[0], func(): _choose(answer))

func _choose(answer: Array) -> void:
	world_index += 1
	var seed_value := absi(hash("%s:%s:%s:%d" % [world_history, answer[0], answer[2], world_index]))
	world_history.append(answer[0])
	_set_planet(answer[2], seed_value)
	_type_text(story_label, "> " + answer[3])
	_clear_choices()
	_add_button("CONTINUE", func(): _advance())
	input_row.visible = false
	free_text.visible = false

func _submit_free_text(value: String) -> void:
	var response := value.strip_edges()
	if response.is_empty():
		return
	var lowered := response.to_lower()
	var destination := "asteroid"
	var outcome := "A drifting world crosses your path."
	if lowered.contains("communicat") or lowered.contains("listen") or lowered.contains("life") or lowered.contains("water"):
		destination = "ocean"
		outcome = "A living ocean answers your signal."
	elif lowered.contains("resource") or lowered.contains("mineral") or lowered.contains("gather") or lowered.contains("mine"):
		destination = "islands"
		outcome = "Mineral rich islands turn in the starlight."
	elif lowered.contains("explor") or lowered.contains("unknown") or lowered.contains("black hole"):
		destination = "black_hole"
		outcome = "A black hole bends the route into the unknown."
	_choose([response.to_upper(), response, destination, outcome])

func _advance() -> void:
	question_index += 1
	_show_question()

func _set_planet(kind: String, seed_value: int) -> void:
	var holder := get_node("PlanetView/PlanetViewport/PlanetHolder")
	if is_instance_valid(current_planet):
		current_planet.queue_free()
	current_planet = PLANETS.get(kind, PLANETS["ocean"]).instantiate()
	current_planet_extent = 3.0 if kind == "black_hole" else maxf(1.0, float(current_planet.relative_scale))
	holder.add_child(current_planet)
	current_planet.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	current_planet.size = Vector2(PIXELS, PIXELS)
	current_planet.set_pixels(PIXELS)
	current_planet.set_seed(seed_value)
	current_planet.set_dither(true)
	_position_planet()

func _position_planet() -> void:
	var scale_factor: float = 2.2 / current_planet_extent
	current_planet.scale = Vector2(scale_factor, scale_factor)
	var stage_size := Vector2(planet_viewport.size)
	var visual_center := Vector2(stage_size.x * 0.5, stage_size.y * 0.26)
	current_planet.position = visual_center - Vector2(PIXELS, PIXELS) * scale_factor * 0.5

func _clear_choices() -> void:
	for child in choices.get_children():
		child.queue_free()

func _add_button(text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = ""
	button.custom_minimum_size = Vector2(0, 34)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode = TextServer.AUTOWRAP_OFF
	button.add_theme_font_override("font", font)
	button.add_theme_font_size_override("font_size", 9)
	button.add_theme_color_override("font_color", Color("#eaf4ff"))
	button.add_theme_color_override("font_hover_color", Color("#77c4ff"))
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _flat_style())
	button.add_theme_stylebox_override("hover", _flat_style())
	button.add_theme_stylebox_override("pressed", _flat_style())
	button.add_theme_stylebox_override("focus", _flat_style())
	button.pressed.connect(action)
	choices.add_child(button)
	_type_button(button, "> " + text)

func _flat_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.set_border_width_all(0)
	style.set_content_margin_all(0)
	return style
