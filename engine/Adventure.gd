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
		"title": "You awaken from a slumber. Blaring alarm lights flash. Do you feel panicked, scared, or rested?",
		"answers": [
			["PANICKED", "", "asteroid", "You launch into an asteroid field."],
			["SCARED", "", "ice", "You drift toward a silent ice world."],
			["RESTED", "", "ocean", "A calm ocean world appears beyond the alarm lights."],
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
var alarm_light: ColorRect
var alarm_active := false
var alarm_blink_elapsed := 0.0
var current_question: Dictionary
var story_label: Label
var choices: VBoxContainer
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
	alarm_light = ColorRect.new()
	alarm_light.name = "AlarmPixel"
	alarm_light.size = Vector2(8, 8)
	alarm_light.color = Color("#ffb347")
	alarm_light.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	alarm_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	alarm_light.visible = false
	add_child(alarm_light)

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
	safe_area.add_theme_constant_override("margin_top", 8)
	safe_area.add_theme_constant_override("margin_bottom", 8)
	add_child(safe_area)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_BEGIN
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 4)
	safe_area.add_child(column)
	story_label = _label(11, Color("#f2f8ff"))
	story_label.custom_minimum_size = Vector2(0, 80)
	story_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	story_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story_label.max_lines_visible = 4
	story_label.clip_text = true
	story_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	column.add_child(story_label)
	choices = VBoxContainer.new()
	choices.custom_minimum_size = Vector2(0, 139)
	choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choices.add_theme_constant_override("separation", 1)
	column.add_child(choices)
	var restart_button := Button.new()
	restart_button.text = "X"
	restart_button.position = Vector2(14, 14)
	restart_button.size = Vector2(32, 32)
	restart_button.custom_minimum_size = Vector2(32, 32)
	restart_button.add_theme_font_override("font", font)
	restart_button.add_theme_font_size_override("font_size", 10)
	restart_button.add_theme_color_override("font_color", Color.WHITE)
	restart_button.add_theme_color_override("font_hover_color", Color.WHITE)
	restart_button.add_theme_color_override("font_pressed_color", Color("#b8c9dc"))
	restart_button.add_theme_stylebox_override("normal", _flat_style())
	restart_button.add_theme_stylebox_override("hover", _flat_style())
	restart_button.add_theme_stylebox_override("pressed", _flat_style())
	restart_button.add_theme_stylebox_override("focus", _flat_style())
	restart_button.pressed.connect(_restart_journey)
	add_child(restart_button)

func _label(size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label

func _process(_delta: float) -> void:
	if get_viewport_rect().size != last_layout_size:
		_update_planet_viewport()
	if alarm_active:
		alarm_blink_elapsed += _delta
		if alarm_blink_elapsed >= 0.28:
			alarm_blink_elapsed = 0.0
			alarm_light.visible = not alarm_light.visible

func _update_planet_viewport() -> void:
	var screen_size := get_viewport_rect().size
	if screen_size.x <= 0.0 or screen_size.y <= 0.0:
		return
	last_layout_size = screen_size
	alarm_light.position = Vector2(roundi(screen_size.x * 0.5 - 4.0), roundi(screen_size.y * 0.2))
	planet_viewport.size = Vector2i(
		maxi(1, roundi(screen_size.x)),
		maxi(1, roundi(screen_size.y))
	)
	if is_instance_valid(current_planet):
		_position_planet()

func _type_text(label: Label, value: String) -> void:
	label.text = ""
	for character in value.to_upper():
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
	alarm_active = false
	alarm_light.visible = false
	story_label.text = ""
	_clear_choices()
	_add_button("START JOURNEY", _start_journey)

func _start_journey() -> void:
	if is_instance_valid(current_planet):
		current_planet.queue_free()
		current_planet = null
	question_index = 0
	_show_question()

func _restart_journey() -> void:
	question_index = -1
	world_index = 0
	world_history.clear()
	_show_start()
	_set_planet("ocean", 20261128)

func _show_question() -> void:
	current_question = QUESTIONS[question_index % QUESTIONS.size()]
	alarm_active = question_index == 0
	alarm_light.visible = alarm_active
	alarm_blink_elapsed = 0.0
	_type_text(story_label, "> " + current_question["title"])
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
