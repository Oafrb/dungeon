extends Control

const PIXELS := 100.0
const PLANET_VISUALS_ENABLED := false
enum Backdrop { NONE, ALARM, SCAN, SHIP, PLANET }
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

const DEFAULT_OPENING_PROMPT := "An alarm jolts you awake aboard a damaged ship. What do you check?"
const INITIAL_WORLD_STATE := {
	"location": "central passage",
	"inventory": [],
	"required_items": [],
	"findings": [],
	"active_problem": "",
	"repaired_systems": [],
	"ship_revealed": false,
	"puzzle_active": false,
	"code_solved": false,
	"destination_revealed": false,
}
var opening_prompt := DEFAULT_OPENING_PROMPT
var current_question := ""
var current_planet: Control
var current_planet_extent := 1.0
var planet_viewport: SubViewport
var scan_display: Control
var ship_display: TextureRect
var ship_float_elapsed := 0.0
var ship_base_position := Vector2.ZERO
var last_layout_size := Vector2.ZERO
var alarm_light: Control
var active_backdrop := Backdrop.NONE
var story_label: Label
var choices: VBoxContainer
var restart_button: Button
var story_button: Button
var ai_button: Button
var ai_input: LineEdit
var ai_input_wrapper: Control
var ai_input_row: HBoxContainer
var ai_caret_label: Label
var ai_caret_blink_elapsed := 0.0
var ai_placeholder_blink_elapsed := 0.0
var ai_ready := false
var ai_waiting := false
var active_request_id := 0
var ai_pending_answer := ""
var ai_callback
var editor_overlay: ColorRect
var editor_fields: Array[TextEdit] = []
var editor_previous_backdrop := Backdrop.NONE
var font: Font
var recent_turns: Array[Dictionary] = []
var world_state: Dictionary = {}
var story_text_generation := 0

func _ready() -> void:
	font = load("res://QuinqueFive.ttf")
	ai_ready = OS.has_feature("web")
	if ai_ready:
		ai_callback = JavaScriptBridge.create_callback(_on_ai_bridge_message)
		JavaScriptBridge.get_interface("window").waywardSetGodotCallback(ai_callback)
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
	scan_display.visible = false
	alarm_light = Control.new()
	alarm_light.name = "AlarmPixel"
	alarm_light.size = Vector2(54, 54)
	alarm_light.set_script(load("res://AlarmPixel.gd"))
	alarm_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	alarm_light.visible = false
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
	if active_backdrop == Backdrop.ALARM:
		_update_alarm_brightness()
	planet_viewport.size = Vector2i(
		maxi(1, roundi(screen_size.x)),
		maxi(1, roundi(screen_size.y))
	)
	if is_instance_valid(current_planet):
		_position_planet()
	if is_instance_valid(ship_display) and ship_display.visible:
		_position_ship()

func _update_alarm_brightness() -> void:
	var screen_size := get_viewport_rect().size
	alarm_light.position = Vector2(
		roundf((screen_size.x - alarm_light.size.x) * 0.5),
		roundf((screen_size.y - alarm_light.size.y) * 0.5)
	)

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
	_set_backdrop(Backdrop.SCAN)
	ship_display.texture = null
	story_label.text = ""
	current_question = ""
	ai_waiting = false
	ai_pending_answer = ""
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
	if message.has("request_id") and int(message.get("request_id", -1)) != active_request_id:
		return
	match str(message.get("type", "")):
		"reply":
			ai_waiting = false
			ai_button.text = "GROQ API"
			var scene_key := str(message.get("scene", ""))
			if not PLANETS.has(scene_key):
				_restore_ai_input("> AI RETURNED AN UNKNOWN SCENE. TRY AGAIN.")
				return
			var ship_index := int(message.get("ship_index", -1))
			var returned_state: Variant = message.get("world_state", {})
			if not returned_state is Dictionary:
				_restore_ai_input("> AI RETURNED INVALID SHIP STATE. TRY AGAIN.")
				return
			world_state = returned_state
			var narration := str(message.get("narration", "")).strip_edges()
			current_question = str(message.get("next_question", "")).strip_edges()
			if narration.is_empty() or current_question.is_empty():
				_restore_ai_input("> AI RETURNED AN INCOMPLETE TURN. TRY AGAIN.")
				return
			var action := ai_pending_answer
			recent_turns.append({"action": action, "result": narration, "next_question": current_question})
			if recent_turns.size() > 8:
				recent_turns.pop_front()
			if bool(message.get("show_ship", false)):
				if ship_index < 0 or ship_index >= SHIPS.size():
					_restore_ai_input("> AI RETURNED AN UNKNOWN SHIP. TRY AGAIN.")
					return
				_set_ship(ship_index)
			elif ship_display.texture != null:
				_set_backdrop(Backdrop.SHIP)
			else:
				_set_backdrop(Backdrop.SCAN)
			story_label.text = "> " + narration.to_upper() + "\n> " + current_question.to_upper()
			ai_pending_answer = ""
			ai_input.clear()
			ai_input.editable = ai_ready
			ai_input_row.visible = ai_ready
			if ai_ready:
				ai_input.grab_focus()
		"error":
			ai_waiting = false
			ai_button.disabled = false
			ai_button.text = "GROQ API"
			_restore_ai_input("> AI ERROR: " + str(message.get("text", "The story service is unavailable.")))
	_update_ai_controls()

func _restore_ai_input(message: String) -> void:
	story_label.text = message
	ai_input.text = ai_pending_answer
	ai_input.caret_column = ai_input.text.length()
	ai_input.editable = ai_ready
	ai_input_row.visible = ai_ready
	if ai_ready:
		ai_input.grab_focus()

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
	if not ai_ready:
		_type_text(story_label, "> GROQ API IS UNAVAILABLE.")
		return
	ai_waiting = true
	active_request_id += 1
	ai_pending_answer = player_text
	ai_input.clear()
	ai_input.editable = false
	ai_input_row.visible = false
	ai_button.text = "THINKING..."
	story_label.text = "> ..."
	var context := {
		"question": current_question,
		"answer_word": player_text,
		"recent_turns": recent_turns,
		"world_state": world_state,
		"phase": "opening" if recent_turns.is_empty() else "explore",
		"request_id": active_request_id,
	}
	var payload := JSON.stringify(context)
	JavaScriptBridge.get_interface("window").waywardAI.respond(payload)

func _update_ai_controls() -> void:
	if not is_instance_valid(ai_button):
		return
	ai_button.disabled = true
	ai_button.text = "THINKING..." if ai_waiting else ("GROQ API" if ai_ready else "AI OFFLINE")

func _start_journey() -> void:
	active_request_id += 1
	if is_instance_valid(current_planet):
		current_planet.queue_free()
		current_planet = null
	recent_turns.clear()
	world_state = INITIAL_WORLD_STATE.duplicate(true)
	ai_waiting = false
	ai_pending_answer = ""
	current_question = opening_prompt
	_set_backdrop(Backdrop.ALARM)
	_clear_choices()
	story_label.text = "> " + current_question.to_upper()
	ai_input.clear()
	ai_input.editable = ai_ready
	ai_input_row.visible = ai_ready
	if ai_ready:
		ai_input.grab_focus()

func _restart_journey() -> void:
	active_request_id += 1
	recent_turns.clear()
	world_state.clear()
	_show_start()

func _load_saved_story() -> void:
	if not FileAccess.file_exists("user://story.json"):
		return
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://story.json"))
	if not saved is Array or saved.is_empty() or saved.size() > 6:
		return
	var entry: Variant = saved[0]
	if not entry is Dictionary or typeof(entry.get("title")) != TYPE_STRING or not entry.get("answers") is Array:
		return
	opening_prompt = str(entry["title"]).strip_edges()
	if opening_prompt == "An alarm wakes you aboard a drifting ship. What do you feel?":
		opening_prompt = DEFAULT_OPENING_PROMPT

func _open_story_editor() -> void:
	if is_instance_valid(editor_overlay):
		return
	editor_previous_backdrop = active_backdrop
	_set_backdrop(Backdrop.NONE)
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

	_add_editor_caption(content, "OPENING PROMPT")
	_add_editor_field(content, opening_prompt, 92)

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

func _add_editor_field(parent: VBoxContainer, value: String, height: float) -> void:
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
	editor_fields.append(field)

func _editor_field_style(focused: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.border_color = Color("#526779") if focused else Color("#263442")
	style.set_border_width_all(0)
	style.border_width_bottom = 1
	style.set_content_margin_all(5)
	return style

func _save_story_edits() -> void:
	if editor_fields.is_empty():
		return
	opening_prompt = editor_fields[0].text.strip_edges().to_upper()
	var file := FileAccess.open("user://story.json", FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify([{"title": opening_prompt, "answers": []}], "\t"))
	file.close()
	_close_story_editor()

func _close_story_editor() -> void:
	if is_instance_valid(editor_overlay):
		editor_overlay.queue_free()
	editor_overlay = null
	restart_button.visible = true
	story_button.visible = true
	_set_backdrop(editor_previous_backdrop)

func _set_planet(kind: String, seed_value: int) -> void:
	if not PLANET_VISUALS_ENABLED:
		return
	planet_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_set_backdrop(Backdrop.PLANET)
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
	ship_display.texture = SHIPS[ship_index]
	ship_display.modulate = Color(0.48, 1.0, 0.72, 0.82)
	ship_float_elapsed = 0.0
	_set_backdrop(Backdrop.SHIP)
	_position_ship()

func _set_backdrop(backdrop: Backdrop) -> void:
	active_backdrop = backdrop
	alarm_light.visible = backdrop == Backdrop.ALARM
	scan_display.visible = backdrop == Backdrop.SCAN
	ship_display.visible = backdrop == Backdrop.SHIP
	get_node("PlanetView").visible = backdrop == Backdrop.PLANET
	if backdrop == Backdrop.ALARM:
		_update_alarm_brightness()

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
