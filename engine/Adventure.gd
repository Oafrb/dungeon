extends Control

const PIXELS := 100.0
const VIEWPORT_SIZE := 512.0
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
		"eyebrow": "FIRST CONTACT",
		"title": "A signal flickers in the dark.",
		"copy": "Your first instinct will shape the world that answers.",
		"answers": [
			["LISTEN", "Try to understand who is calling.", "ocean", "A living ocean answers your signal."],
			["GATHER", "Look for what could keep the ship alive.", "islands", "Mineral rich islands turn in the starlight."],
			["VENTURE", "Follow the signal beyond the charted sky.", "black_hole", "A black hole bends the route into the unknown."],
			["WANDER", "Let the current carry you somewhere new.", "asteroid", "A drifting asteroid field crosses your path."],
		],
	},
	{
		"eyebrow": "THE LONG WAY",
		"title": "The ship asks what comes next.",
		"copy": "There are more worlds than the maps can hold.",
		"answers": [
			["MAKE PEACE", "Answer the faint life signs below.", "ocean", "New life stirs beneath the blue clouds."],
			["PROSPECT", "Scan the bright seams under the crust.", "barren", "A quiet mineral world glints in your scanner."],
			["GO FURTHER", "Take the route around the impossible.", "galaxy", "A whole galaxy opens beyond the event horizon."],
			["KEEP MOVING", "Land wherever the drive takes you.", "ice", "A distant ice world rises through the dark."],
		],
	},
	{
		"eyebrow": "UNCHARTED SPACE",
		"title": "A new horizon takes shape.",
		"copy": "Your choices keep making new places to go.",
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
var current_question: Dictionary
var world_label: Label
var eyebrow_label: Label
var title_label: Label
var copy_label: Label
var choices: VBoxContainer
var font: Font
var world_history: Array[String] = []

func _ready() -> void:
	font = load("res://QuinqueFive.ttf")
	_build_interface()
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
	planet_view.stretch = true
	add_child(planet_view)
	var viewport := SubViewport.new()
	viewport.name = "PlanetViewport"
	viewport.size = Vector2i(512, 512)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	planet_view.add_child(viewport)
	var planet_holder := Control.new()
	planet_holder.name = "PlanetHolder"
	planet_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	viewport.add_child(planet_holder)

	var shade := ColorRect.new()
	shade.name = "LowerShade"
	shade.color = Color(0, 0, 0, 0.45)
	shade.anchor_left = 0.0
	shade.anchor_top = 0.42
	shade.anchor_right = 1.0
	shade.anchor_bottom = 1.0
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	var safe_area := MarginContainer.new()
	safe_area.name = "SafeArea"
	safe_area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe_area.add_theme_constant_override("margin_left", 22)
	safe_area.add_theme_constant_override("margin_right", 22)
	safe_area.add_theme_constant_override("margin_top", 20)
	safe_area.add_theme_constant_override("margin_bottom", 20)
	add_child(safe_area)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_END
	column.add_theme_constant_override("separation", 10)
	safe_area.add_child(column)
	world_label = _label(9, Color("#73bfff"))
	column.add_child(world_label)
	eyebrow_label = _label(9, Color("#73bfff"))
	column.add_child(eyebrow_label)
	title_label = _label(19, Color("#f2f8ff"))
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(title_label)
	copy_label = _label(12, Color("#bdcfe0"))
	copy_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(copy_label)
	choices = VBoxContainer.new()
	choices.add_theme_constant_override("separation", 7)
	column.add_child(choices)

func _label(size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label

func _show_start() -> void:
	world_label.text = "WAYWARD  /  WORLD %02d" % max(1, world_index + 1)
	eyebrow_label.text = "A PIXEL PLANETS JOURNEY"
	title_label.text = "A universe made by your choices."
	copy_label.text = "No route is set. The worlds you find will follow what you value."
	_clear_choices()
	_add_button("START JOURNEY", _start_journey)

func _start_journey() -> void:
	question_index = 0
	_show_question()

func _show_question() -> void:
	current_question = QUESTIONS[question_index % QUESTIONS.size()]
	world_label.text = "WAYWARD  /  WORLD %02d" % (world_index + 1)
	eyebrow_label.text = current_question["eyebrow"]
	title_label.text = current_question["title"]
	copy_label.text = current_question["copy"]
	_clear_choices()
	for answer in current_question["answers"]:
		_add_button(answer[0] + "   ·   " + answer[1], func(): _choose(answer))

func _choose(answer: Array) -> void:
	world_index += 1
	var seed_value := absi(hash("%s:%s:%s:%d" % [world_history, answer[0], answer[2], world_index]))
	world_history.append(answer[0])
	_set_planet(answer[2], seed_value)
	eyebrow_label.text = "DESTINATION  /  %s" % answer[0]
	title_label.text = answer[3]
	copy_label.text = "Seed %d  ·  This world was generated from your route." % seed_value
	world_label.text = "WAYWARD  /  WORLD %02d" % world_index
	_clear_choices()
	_add_button("CHOOSE YOUR NEXT WORLD", func(): _advance())

func _advance() -> void:
	question_index += 1
	_show_question()

func _set_planet(kind: String, seed_value: int) -> void:
	var holder := get_node("PlanetView/PlanetViewport/PlanetHolder")
	if is_instance_valid(current_planet):
		current_planet.queue_free()
	current_planet = PLANETS.get(kind, PLANETS["ocean"]).instantiate()
	holder.add_child(current_planet)
	current_planet.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	current_planet.set_pixels(PIXELS)
	current_planet.set_seed(seed_value)
	current_planet.set_dither(true)
	var scale_factor: float = 2.55 / maxf(1.0, float(current_planet.relative_scale))
	current_planet.scale = Vector2(scale_factor, scale_factor)
	current_planet.position = Vector2((VIEWPORT_SIZE - PIXELS * scale_factor) * 0.5, (VIEWPORT_SIZE - PIXELS * scale_factor) * 0.5 - 24.0)

func _clear_choices() -> void:
	for child in choices.get_children():
		child.queue_free()

func _add_button(text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 46)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_font_override("font", font)
	button.add_theme_font_size_override("font_size", 9)
	button.add_theme_color_override("font_color", Color("#eaf4ff"))
	button.add_theme_color_override("font_hover_color", Color("#77c4ff"))
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _button_style(Color("#07111e"), Color("#244d71")))
	button.add_theme_stylebox_override("hover", _button_style(Color("#0b1d31"), Color("#70bcff")))
	button.add_theme_stylebox_override("pressed", _button_style(Color("#102c47"), Color("#a3d7ff")))
	button.pressed.connect(action)
	choices.add_child(button)

func _button_style(fill: Color, edge: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_content_margin_all(10)
	return style
