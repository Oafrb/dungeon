extends Control

const PIXELS := 100.0
const PLANET_VISUALS_ENABLED := false
const SHIPS := [
	preload("res://Ships/ship_6.png"),
	preload("res://Ships/ship_30.png"),
	preload("res://Ships/ship_38.png"),
	preload("res://Ships/ship_76.png"),
	preload("res://Ships/ship_83.png"),
	preload("res://Ships/ship_166.png"),
	preload("res://Ships/ship_167.png"),
	preload("res://Ships/ship_168.png"),
	preload("res://Ships/ship_169.png"),
	preload("res://Ships/ship_267.png"),
]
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

const DEFAULT_QUESTIONS := [
	{
		"title": "An alarm wakes you aboard a drifting ship. What do you feel?",
		"answers": [],
	},
	{
		"title": "What do you check first?",
		"answers": [],
	},
	{
		"title": "You log into the damaged computer. Encrypted files appear. What kind of ship do you remember?",
		"answers": [],
	},
	{
		"title": "Do you try to read the encrypted files?",
		"answers": [],
	},
	{
		"title": "The mission plan reveals a hidden destination. What do you inspect next?",
		"answers": [],
	},
	{
		"title": "Can you crack this code? 2, 4, 8, 16, __",
		"answers": [],
	},
]

const LEGACY_QUESTION_TITLE_REPLACEMENTS := {
	"What kind of ship do you remember?": "You log into the damaged computer. Encrypted files appear. What kind of ship do you remember?",
	"A strange signal crackles over the comms. What does it remind you of?": "Do you try to read the encrypted files?",
	"As the ship nears a world, what do you hope to find?": "Do you try to read the encrypted files?",
}

var question_index := -1
var world_index := 0
var questions: Array = []
var current_planet: Control
var current_planet_extent := 1.0
var planet_viewport: SubViewport
var scan_display: Control
var ship_display: TextureRect
var ship_float_elapsed := 0.0
var ship_base_position := Vector2.ZERO
var last_layout_size := Vector2.ZERO
var alarm_light: Control
var alarm_outer_beam: Polygon2D
var alarm_inner_beam: Polygon2D
var alarm_active := false
var alarm_pulse_elapsed := 0.0
var current_question: Dictionary
var story_label: Label
var choices: VBoxContainer
var restart_button: Button
var story_button: Button
var inventory_button: Button
var inventory_overlay: ColorRect
var ai_button: Button
var ai_input: LineEdit
var ai_input_wrapper: Control
var ai_input_row: HBoxContainer
var ai_caret_label: Label
var ai_caret_blink_elapsed := 0.0
var ai_placeholder_blink_elapsed := 0.0
var ai_ready := false
var ai_waiting := false
var ai_pending_answer := ""
var ai_callback
var editor_overlay: ColorRect
var editor_fields: Array[Dictionary] = []
var font: Font
var world_history: Array[String] = []
var story_text_generation := 0

func _ready() -> void:
	font = load("res://QuinqueFive.ttf")
	ai_ready = OS.has_feature("web")
	if ai_ready:
		ai_callback = JavaScriptBridge.create_callback(_on_ai_bridge_message)
		JavaScriptBridge.get_interface("window").waywardSetGodotCallback(ai_callback)
	questions = DEFAULT_QUESTIONS.duplicate(true)
	_load_saved_story()
	_build_interface()
	_update_planet_viewport()
	_show_start()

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
	planet_view.visible = false
	add_child(planet_view)
	planet_viewport = SubViewport.new()
	planet_viewport.name = "PlanetViewport"
	planet_viewport.size = Vector2i(512, 512)
	planet_viewport.transparent_bg = true
	planet_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	planet_view.add_child(planet_viewport)
	var planet_holder := Control.new()
	planet_holder.name = "PlanetHolder"
	planet_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	planet_viewport.add_child(planet_holder)
	scan_display = Control.new()
	scan_display.name = "ShipInteriorScan"
	scan_display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scan_display.set_script(load("res://ShipScan.gd"))
	add_child(scan_display)
	ship_display = TextureRect.new()
	ship_display.name = "RememberedShip"
	ship_display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ship_display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ship_display.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ship_display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ship_display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ship_display.visible = false
	add_child(ship_display)
	var status_panel := PanelContainer.new()
	status_panel.name = "ShipStatus"
	status_panel.anchor_left = 0.08
	status_panel.anchor_right = 0.92
	status_panel.anchor_top = 0.36
	status_panel.anchor_bottom = 0.45
	status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var status_style := StyleBoxFlat.new()
	status_style.bg_color = Color(0.0, 0.08, 0.04, 0.78)
	status_style.border_color = Color("#36e994")
	status_style.set_border_width_all(1)
	status_style.set_content_margin_all(5)
	status_panel.add_theme_stylebox_override("panel", status_style)
	add_child(status_panel)
	var status_text := VBoxContainer.new()
	status_text.add_theme_constant_override("separation", 0)
	status_panel.add_child(status_text)
	var status_heading := _label(6, Color("#55ffad"))
	status_heading.text = "SHIP SYSTEMS // INTERIOR SCAN"
	status_text.add_child(status_heading)
	var status_line_one := _label(7, Color("#8effc4"))
	status_line_one.text = "HULL 43%     POWER 18%"
	status_text.add_child(status_line_one)
	var status_line_two := _label(7, Color("#8effc4"))
	status_line_two.text = "COMMS NONE     COMPUTER DAMAGED"
	status_text.add_child(status_line_two)
	alarm_outer_beam = Polygon2D.new()
	alarm_outer_beam.color = Color(1.0, 0.67, 0.29, 0.12)
	alarm_outer_beam.antialiased = false
	alarm_outer_beam.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	alarm_outer_beam.visible = false
	add_child(alarm_outer_beam)
	alarm_inner_beam = Polygon2D.new()
	alarm_inner_beam.color = Color(1.0, 0.82, 0.48, 0.09)
	alarm_inner_beam.antialiased = false
	alarm_inner_beam.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	alarm_inner_beam.visible = false
	add_child(alarm_inner_beam)
	alarm_light = Control.new()
	alarm_light.name = "AlarmPixel"
	alarm_light.size = Vector2(8, 8)
	alarm_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	alarm_light.visible = false
	var alarm_pixel := ColorRect.new()
	alarm_pixel.size = Vector2(8, 8)
	alarm_pixel.color = Color("#ffb347")
	alarm_pixel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	alarm_pixel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	alarm_light.add_child(alarm_pixel)
	add_child(alarm_light)

	var safe_area := MarginContainer.new()
	safe_area.name = "SafeArea"
	safe_area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Center the text column as a block; keep its contents left aligned.
	safe_area.anchor_left = 0.08
	safe_area.anchor_right = 0.92
	# Keep all story controls in a dedicated lower band.
	safe_area.anchor_top = 0.45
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
	choices.custom_minimum_size = Vector2(0, 0)
	choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choices.add_theme_constant_override("separation", 1)
	column.add_child(choices)
	restart_button = Button.new()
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
	story_button = Button.new()
	story_button.text = "STORY"
	story_button.position = Vector2(get_viewport_rect().size.x - 72, 14)
	story_button.size = Vector2(58, 32)
	story_button.custom_minimum_size = Vector2(58, 32)
	story_button.add_theme_font_override("font", font)
	story_button.add_theme_font_size_override("font_size", 8)
	story_button.add_theme_color_override("font_color", Color.WHITE)
	story_button.add_theme_color_override("font_hover_color", Color.WHITE)
	story_button.add_theme_color_override("font_pressed_color", Color("#b8c9dc"))
	story_button.add_theme_stylebox_override("normal", _flat_style())
	story_button.add_theme_stylebox_override("hover", _flat_style())
	story_button.add_theme_stylebox_override("pressed", _flat_style())
	story_button.add_theme_stylebox_override("focus", _flat_style())
	story_button.pressed.connect(_open_story_editor)
	add_child(story_button)
	inventory_button = Button.new()
	inventory_button.text = "INVENTORY"
	inventory_button.position = Vector2(64, 14)
	inventory_button.size = Vector2(84, 32)
	inventory_button.custom_minimum_size = Vector2(84, 32)
	inventory_button.add_theme_font_override("font", font)
	inventory_button.add_theme_font_size_override("font_size", 6)
	inventory_button.add_theme_color_override("font_color", Color("#55ffad"))
	inventory_button.add_theme_color_override("font_hover_color", Color.WHITE)
	inventory_button.add_theme_stylebox_override("normal", _flat_style())
	inventory_button.add_theme_stylebox_override("hover", _flat_style())
	inventory_button.add_theme_stylebox_override("pressed", _flat_style())
	inventory_button.add_theme_stylebox_override("focus", _flat_style())
	inventory_button.pressed.connect(_open_inventory)
	add_child(inventory_button)
	ai_button = Button.new()
	ai_button.text = "GROQ API"
	ai_button.position = Vector2(get_viewport_rect().size.x - 158, 14)
	ai_button.size = Vector2(78, 32)
	ai_button.custom_minimum_size = Vector2(78, 32)
	ai_button.add_theme_font_override("font", font)
	ai_button.add_theme_font_size_override("font_size", 7)
	ai_button.add_theme_color_override("font_color", Color.WHITE)
	ai_button.add_theme_color_override("font_hover_color", Color("#77c4ff"))
	ai_button.add_theme_stylebox_override("normal", _flat_style())
	ai_button.add_theme_stylebox_override("hover", _flat_style())
	ai_button.add_theme_stylebox_override("pressed", _flat_style())
	ai_button.add_theme_stylebox_override("focus", _flat_style())
	ai_button.disabled = true
	add_child(ai_button)
	ai_input_row = HBoxContainer.new()
	ai_input_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ai_input_row.add_theme_constant_override("separation", 3)
	ai_input_row.visible = false
	column.add_child(ai_input_row)
	var prompt_label := _label(11, Color("#f2f8ff"))
	prompt_label.text = ">"
	prompt_label.custom_minimum_size = Vector2(12, 34)
	prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ai_input_row.add_child(prompt_label)
	ai_input_wrapper = Control.new()
	ai_input_wrapper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ai_input_wrapper.custom_minimum_size = Vector2(0, 34)
	ai_input_row.add_child(ai_input_wrapper)
	ai_input = LineEdit.new()
	ai_input.placeholder_text = "ENTER TEXT..."
	ai_input.max_length = 24
	ai_input.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ai_input.add_theme_font_override("font", font)
	ai_input.add_theme_font_size_override("font_size", 11)
	ai_input.add_theme_color_override("font_color", Color("#f2f8ff"))
	ai_input.add_theme_color_override("font_placeholder_color", Color("#91a7bb"))
	ai_input.add_theme_color_override("caret_color", Color(0, 0, 0, 0))
	ai_input.caret_blink = false
	var input_style := StyleBoxEmpty.new()
	ai_input.add_theme_stylebox_override("normal", input_style)
	ai_input.add_theme_stylebox_override("focus", input_style)
	ai_input.add_theme_stylebox_override("read_only", input_style)
	ai_input.editable = false
	ai_input.text_submitted.connect(_on_ai_text_submitted)
	ai_input.text_changed.connect(_on_ai_input_changed)
	ai_input_wrapper.add_child(ai_input)
	ai_caret_label = _label(11, Color("#f2f8ff"))
	ai_caret_label.text = "_"
	ai_caret_label.custom_minimum_size = Vector2(0, 34)
	ai_caret_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ai_caret_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ai_caret_label.visible = false
	ai_input_wrapper.add_child(ai_caret_label)

func _label(size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label

func _process(delta: float) -> void:
	if get_viewport_rect().size != last_layout_size:
		_update_planet_viewport()
		if is_instance_valid(story_button):
			story_button.position.x = get_viewport_rect().size.x - 72
		if is_instance_valid(ai_button):
			ai_button.position.x = get_viewport_rect().size.x - 158
	if alarm_active:
		alarm_pulse_elapsed += delta
		_update_alarm_brightness()
	_update_ai_placeholder(delta)
	_update_ai_caret(delta)
	_update_ship_float(delta)

func _update_ship_float(delta: float) -> void:
	if not is_instance_valid(ship_display) or not ship_display.visible:
		return
	ship_float_elapsed += delta
	var pixel_bob := roundf(sin(ship_float_elapsed * TAU / 1.8) * 2.0)
	ship_display.position.y = ship_base_position.y + pixel_bob

func _update_ai_placeholder(delta: float) -> void:
	if not is_instance_valid(ai_input) or not is_instance_valid(ai_input_row):
		return
	var placeholder_color := Color("#91a7bb")
	if not ai_input_row.visible or not ai_input.editable or not ai_input.text.is_empty():
		ai_placeholder_blink_elapsed = 0.0
		ai_input.add_theme_color_override("font_placeholder_color", placeholder_color)
		return
	ai_placeholder_blink_elapsed += delta
	var pulse := 0.2 + 0.8 * (0.5 + 0.5 * sin(ai_placeholder_blink_elapsed * TAU / 2.4))
	placeholder_color.a = pulse
	ai_input.add_theme_color_override("font_placeholder_color", placeholder_color)

func _update_ai_caret(delta: float) -> void:
	if not is_instance_valid(ai_input) or not is_instance_valid(ai_caret_label):
		return
	if not ai_input.has_focus() or not ai_input.editable or ai_waiting:
		ai_caret_blink_elapsed = 0.0
		ai_caret_label.visible = false
		return
	ai_caret_blink_elapsed += delta
	if ai_caret_blink_elapsed >= 0.5:
		ai_caret_blink_elapsed = 0.0
		ai_caret_label.visible = not ai_caret_label.visible
	var caret_column := mini(ai_input.caret_column, ai_input.text.length())
	var first_visible_column := mini(floori(ai_input.get_scroll_offset()), caret_column)
	var visible_prefix := ai_input.text.substr(first_visible_column, caret_column - first_visible_column)
	var caret_x := font.get_string_size(visible_prefix, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	ai_caret_label.position = Vector2(caret_x, 0)

func _update_planet_viewport() -> void:
	var screen_size := get_viewport_rect().size
	if screen_size.x <= 0.0 or screen_size.y <= 0.0:
		return
	last_layout_size = screen_size
	if alarm_active:
		_update_alarm_beam()
	planet_viewport.size = Vector2i(
		maxi(1, roundi(screen_size.x)),
		maxi(1, roundi(screen_size.y))
	)
	if is_instance_valid(current_planet):
		_position_planet()
	if is_instance_valid(ship_display) and ship_display.visible:
		_position_ship()

func _update_alarm_beam() -> void:
	var screen_size := get_viewport_rect().size
	var origin := Vector2(roundi(screen_size.x * 0.5 / 8.0) * 8.0, roundi(screen_size.y * 0.2 / 8.0) * 8.0)
	alarm_light.position = origin - Vector2(4, 4)
	var depth := minf(screen_size.y * 0.78, screen_size.x * 1.2)
	alarm_outer_beam.polygon = _cone_points(origin, depth, 34.0)
	alarm_inner_beam.polygon = _cone_points(origin, depth * 0.9, 22.0)
	_update_alarm_brightness()

func _update_alarm_brightness() -> void:
	var fade := 0.5 - 0.5 * cos(alarm_pulse_elapsed * TAU / 3.6)
	alarm_light.modulate = Color(1, 1, 1, fade)
	alarm_outer_beam.color = Color(1.0, 0.67, 0.29, 0.16 * fade)
	alarm_inner_beam.color = Color(1.0, 0.82, 0.48, 0.08 * fade)

func _cone_points(origin: Vector2, depth: float, half_angle_degrees: float) -> PackedVector2Array:
	var steps := maxi(1, floori(depth / 8.0))
	var direction := Vector2.DOWN
	var perpendicular := Vector2.RIGHT
	var spread := tan(deg_to_rad(half_angle_degrees))
	var left_edge := PackedVector2Array()
	var right_edge := PackedVector2Array()
	for step in range(steps + 1):
		var distance := float(step * 8)
		var half_width := 4.0 + floorf(distance * spread / 8.0) * 8.0
		var center := origin + direction * distance
		var left := center - perpendicular * half_width
		var right := center + perpendicular * half_width
		left_edge.append(Vector2(roundi(left.x / 8.0) * 8.0, roundi(left.y / 8.0) * 8.0))
		right_edge.append(Vector2(roundi(right.x / 8.0) * 8.0, roundi(right.y / 8.0) * 8.0))
	var points := PackedVector2Array()
	for point in left_edge:
		points.append(point)
	for index in range(right_edge.size() - 1, -1, -1):
		points.append(right_edge[index])
	return points

func _type_text(label: Label, value: String) -> void:
	story_text_generation += 1
	var generation := story_text_generation
	label.text = ""
	for character in value.to_upper():
		if not is_instance_valid(label) or generation != story_text_generation:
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
	alarm_outer_beam.visible = false
	alarm_inner_beam.visible = false
	ship_display.visible = false
	story_label.text = ""
	current_question = {}
	ai_input.editable = false
	ai_input_row.visible = false
	_clear_choices()
	_add_button("START JOURNEY", _start_journey)
	_update_ai_controls()

func _on_ai_bridge_message(args: Array) -> void:
	if args.is_empty():
		return
	var message: Variant = JSON.parse_string(str(args[0]))
	if not message is Dictionary:
		return
	match str(message.get("type", "")):
		"reply":
			ai_waiting = false
			ai_input.editable = false
			ai_input_row.visible = false
			ai_button.text = "GROQ API"
			var scene_key := str(message.get("scene", ""))
			if not PLANETS.has(scene_key):
				ai_input.editable = ai_ready
				ai_input_row.visible = ai_ready
				ai_input.text = ai_pending_answer
				ai_input.caret_column = ai_input.text.length()
				_type_text(story_label, "> AI returned an unknown scene. Please try again.")
				return
			var ship_index := -1
			if question_index == 2:
				ship_index = int(message.get("ship_index", -1))
				if ship_index < 0 or ship_index >= SHIPS.size():
					ai_input.editable = ai_ready
					ai_input_row.visible = ai_ready
					ai_input.text = ai_pending_answer
					ai_input.caret_column = ai_input.text.length()
					_type_text(story_label, "> AI returned an unknown ship. Please try again.")
					return
			ai_pending_answer = ""
			ai_input.clear()
			world_history.append(str(message.get("word", "")))
			if question_index == 2:
				world_index += 1
				_set_ship(ship_index)
				var ship_reply := (str(message.get("meaning", "")) + " " + str(message.get("narration", ""))).strip_edges()
				_type_text(story_label, "> " + ship_reply)
				_clear_choices()
				_add_button("CONTINUE", _advance_question)
				_update_ai_controls()
				return
			world_index += 1
			var interpretation := str(message.get("meaning", ""))
			var narration := str(message.get("narration", ""))
			var reply_text := (interpretation + " " + narration).strip_edges()
			_type_text(story_label, "> " + reply_text)
			_clear_choices()
			if question_index < questions.size() - 1:
				_add_button("CONTINUE", _advance_question)
			else:
				_add_button("RESTART JOURNEY", _restart_journey)
		"error":
			ai_waiting = false
			ai_button.disabled = false
			ai_button.text = "GROQ API"
			ai_input.editable = ai_ready
			ai_input_row.visible = ai_ready
			ai_input.text = ai_pending_answer
			ai_input.caret_column = ai_input.text.length()
			ai_input.grab_focus()
			_type_text(story_label, "> AI ERROR: " + str(message.get("text", "The story service is unavailable.")))
	_update_ai_controls()

func _on_ai_text_submitted(_value: String) -> void:
	if not ai_input.has_focus() or not ai_input.editable or ai_waiting:
		return
	_submit_ai_text()

func _on_ai_input_changed(value: String) -> void:
	ai_caret_blink_elapsed = 0.0
	ai_caret_label.visible = not value.is_empty()

func _submit_ai_text() -> void:
	var player_text := ai_input.text.strip_edges()
	if ai_waiting or player_text.is_empty():
		return
	var word_check := RegEx.new()
	word_check.compile("^[\\p{L}\\p{N}]+(?:[-'’][\\p{L}\\p{N}]+)*$")
	if word_check.search(player_text) == null:
		_type_text(story_label, "> PLEASE ENTER ONE WORD ONLY.")
		return
	if question_index == 5:
		_handle_code_answer(player_text)
		return
	if not ai_ready:
		_type_text(story_label, "> GROQ API IS UNAVAILABLE.")
		return
	ai_waiting = true
	ai_pending_answer = player_text
	ai_input.clear()
	ai_input.editable = false
	ai_input_row.visible = false
	ai_button.text = "THINKING..."
	_type_text(story_label, "> ...")
	var context := {
		"question": current_question.get("title", ""),
		"answer_word": player_text,
		"previous_answer_words": world_history,
		"phase": "ship" if question_index == 2 else ("mission" if question_index == 4 else "story"),
	}
	var payload := JSON.stringify(context)
	JavaScriptBridge.get_interface("window").waywardAI.respond(payload)

func _handle_code_answer(answer: String) -> void:
	ai_input.clear()
	var normalized := answer.to_lower()
	if ["32", "thirtytwo", "thirty-two"].has(normalized):
		ai_input.editable = false
		ai_input_row.visible = false
		world_history.append(answer)
		_type_text(story_label, "> CODE ACCEPTED. COMPUTER LOG: 10,000 YEARS SINCE LAUNCH.")
		_clear_choices()
		_add_button("RESTART JOURNEY", _restart_journey)
	else:
		ai_input.editable = ai_ready
		ai_input_row.visible = ai_ready
		_type_text(story_label, "> NOT QUITE. 2, 4, 8, 16, __. TRY AGAIN.")
		ai_input.grab_focus()

func _advance_question() -> void:
	if question_index >= questions.size() - 1:
		return
	question_index += 1
	_show_question()

func _update_ai_controls() -> void:
	if not is_instance_valid(ai_button):
		return
	ai_button.disabled = true
	ai_button.text = "THINKING..." if ai_waiting else ("GROQ API" if ai_ready else "AI OFFLINE")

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

func _show_question() -> void:
	current_question = questions[question_index % questions.size()]
	ai_pending_answer = ""
	ai_input.clear()
	ai_input_row.visible = ai_ready
	alarm_active = question_index == 0
	alarm_light.visible = alarm_active
	alarm_outer_beam.visible = alarm_active
	alarm_inner_beam.visible = alarm_active
	alarm_pulse_elapsed = 0.0
	if alarm_active:
		_update_alarm_beam()
	ai_input.editable = ai_ready
	_type_text(story_label, "> " + current_question["title"])
	_clear_choices()

func _load_saved_story() -> void:
	if not FileAccess.file_exists("user://story.json"):
		return
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://story.json"))
	if not saved is Array or saved.size() < 2 or saved.size() > DEFAULT_QUESTIONS.size():
		return
	var loaded_questions := DEFAULT_QUESTIONS.duplicate(true)
	for question_index_check in saved.size():
		var entry: Variant = saved[question_index_check]
		if not entry is Dictionary or typeof(entry.get("title")) != TYPE_STRING:
			return
		if not entry.get("answers") is Array:
			return
		var question: Dictionary = DEFAULT_QUESTIONS[question_index_check].duplicate(true)
		question["title"] = entry["title"]
		if LEGACY_QUESTION_TITLE_REPLACEMENTS.has(question["title"]):
			question["title"] = LEGACY_QUESTION_TITLE_REPLACEMENTS[question["title"]]
		loaded_questions[question_index_check] = question
	questions = loaded_questions

func _open_story_editor() -> void:
	if is_instance_valid(editor_overlay):
		return
	alarm_active = false
	alarm_light.visible = false
	alarm_outer_beam.visible = false
	alarm_inner_beam.visible = false
	restart_button.visible = false
	story_button.visible = false
	editor_fields.clear()
	editor_overlay = ColorRect.new()
	editor_overlay.name = "StoryEditor"
	editor_overlay.color = Color.BLACK
	editor_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	editor_overlay.z_index = 10
	add_child(editor_overlay)

	var back_button := _editor_button("BACK", Vector2(14, 12), Vector2(64, 34), _close_story_editor)
	var save_button := _editor_button("SAVE", Vector2(get_viewport_rect().size.x - 78, 12), Vector2(64, 34), _save_story_edits)
	editor_overlay.add_child(back_button)
	editor_overlay.add_child(save_button)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 24
	scroll.offset_top = 58
	scroll.offset_right = -24
	scroll.offset_bottom = -14
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	editor_overlay.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	scroll.add_child(content)

	for scene_index in questions.size():
		var question: Dictionary = questions[scene_index]
		_add_editor_caption(content, "PLAYER QUESTION %02d" % (scene_index + 1))
		_add_editor_field(content, question["title"], 76, scene_index, -1, "title")

func _editor_button(label_text: String, button_position: Vector2, button_size: Vector2, action: Callable) -> Button:
	var button := Button.new()
	button.text = label_text
	button.position = button_position
	button.size = button_size
	button.custom_minimum_size = button_size
	button.add_theme_font_override("font", font)
	button.add_theme_font_size_override("font_size", 8)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _flat_style())
	button.add_theme_stylebox_override("hover", _flat_style())
	button.add_theme_stylebox_override("pressed", _flat_style())
	button.add_theme_stylebox_override("focus", _flat_style())
	button.pressed.connect(action)
	return button

func _add_editor_caption(parent: VBoxContainer, caption: String) -> void:
	var label := _label(8, Color("#91a7bb"))
	label.text = caption
	parent.add_child(label)

func _open_inventory() -> void:
	if is_instance_valid(inventory_overlay):
		return
	inventory_overlay = ColorRect.new()
	inventory_overlay.name = "InventoryMenu"
	inventory_overlay.color = Color(0.0, 0.015, 0.01, 0.94)
	inventory_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inventory_overlay.z_index = 20
	inventory_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(inventory_overlay)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.anchor_left = 0.1
	panel.anchor_right = 0.9
	panel.anchor_top = 0.19
	panel.anchor_bottom = 0.81
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#00190f")
	panel_style.border_color = Color("#42f29a")
	panel_style.set_border_width_all(1)
	panel_style.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", panel_style)
	inventory_overlay.add_child(panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 7)
	panel.add_child(rows)
	var heading := _label(9, Color("#72ffb7"))
	heading.text = "SHIP INVENTORY / DIAGNOSTICS"
	rows.add_child(heading)
	_add_inventory_row(rows, "HULL INTEGRITY", "43% / DAMAGED")
	_add_inventory_row(rows, "POWER RESERVE", "18% / CRITICAL")
	_add_inventory_row(rows, "COMMUNICATIONS", "NO SYSTEM")
	_add_inventory_row(rows, "COMPUTER", "DAMAGED")
	_add_inventory_row(rows, "MISSION FILES", "ENCRYPTED")
	_add_inventory_row(rows, "ITEM SCAN", "UNAVAILABLE")
	_add_inventory_row(rows, "CARGO RECORD", "UNREADABLE")
	var close_button := Button.new()
	close_button.text = "> CLOSE"
	close_button.custom_minimum_size = Vector2(0, 36)
	close_button.add_theme_font_override("font", font)
	close_button.add_theme_font_size_override("font_size", 8)
	close_button.add_theme_color_override("font_color", Color("#55ffad"))
	close_button.add_theme_color_override("font_hover_color", Color.WHITE)
	close_button.add_theme_stylebox_override("normal", _flat_style())
	close_button.add_theme_stylebox_override("hover", _flat_style())
	close_button.add_theme_stylebox_override("pressed", _flat_style())
	close_button.add_theme_stylebox_override("focus", _flat_style())
	close_button.pressed.connect(_close_inventory)
	rows.add_child(close_button)

func _add_inventory_row(parent: VBoxContainer, label_text: String, value_text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var label := _label(7, Color("#8effc4"))
	label.text = label_text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var value := _label(7, Color("#55ffad"))
	value.text = value_text
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	parent.add_child(row)

func _close_inventory() -> void:
	if is_instance_valid(inventory_overlay):
		inventory_overlay.queue_free()
	inventory_overlay = null
	inventory_button.grab_focus()

func _add_editor_field(parent: VBoxContainer, value: String, height: float, scene_index: int, answer_index: int, field_name: String) -> void:
	var field := TextEdit.new()
	field.custom_minimum_size = Vector2(0, height)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.text = value.to_upper()
	field.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	field.add_theme_font_override("font", font)
	field.add_theme_font_size_override("font_size", 9)
	field.add_theme_color_override("font_color", Color("#f2f8ff"))
	field.add_theme_color_override("caret_color", Color("#f2f8ff"))
	field.add_theme_color_override("selection_color", Color("#244d71"))
	field.add_theme_stylebox_override("normal", _editor_field_style(false))
	field.add_theme_stylebox_override("focus", _editor_field_style(true))
	parent.add_child(field)
	editor_fields.append({"control": field, "scene": scene_index, "answer": answer_index, "field": field_name})

func _editor_field_style(focused: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.border_color = Color("#526779") if focused else Color("#263442")
	style.set_border_width_all(0)
	style.border_width_bottom = 1
	style.set_content_margin_all(5)
	return style

func _save_story_edits() -> void:
	for item in editor_fields:
		var value := (item["control"] as TextEdit).text.strip_edges().to_upper()
		var scene_index: int = item["scene"]
		questions[scene_index]["title"] = value
	var file := FileAccess.open("user://story.json", FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(questions, "\t"))
	file.close()
	_close_story_editor()

func _close_story_editor() -> void:
	if is_instance_valid(editor_overlay):
		editor_overlay.queue_free()
	editor_overlay = null
	restart_button.visible = true
	story_button.visible = true

func _set_planet(kind: String, seed_value: int) -> void:
	if not PLANET_VISUALS_ENABLED:
		return
	planet_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_node("PlanetView").visible = true
	ship_display.visible = false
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

func _set_ship(ship_index: int) -> void:
	get_node("PlanetView").visible = false
	ship_display.texture = SHIPS[ship_index]
	ship_display.modulate = Color(0.48, 1.0, 0.72, 0.82)
	ship_float_elapsed = 0.0
	ship_display.visible = true
	_position_ship()

func _position_ship() -> void:
	if not is_instance_valid(ship_display) or ship_display.texture == null:
		return
	var screen_size := get_viewport_rect().size
	var target_width := clampf(screen_size.x * 0.32, 88.0, 176.0)
	var aspect_ratio := float(ship_display.texture.get_width()) / maxf(1.0, float(ship_display.texture.get_height()))
	var target_height := target_width / aspect_ratio
	ship_display.size = Vector2(target_width, target_height)
	ship_base_position = Vector2((screen_size.x - target_width) * 0.5, screen_size.y * 0.23 - target_height * 0.5)
	ship_display.position = ship_base_position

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
