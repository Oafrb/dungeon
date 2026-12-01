extends Control

var scan_elapsed := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	scan_elapsed = fmod(scan_elapsed + delta, 3.0)
	queue_redraw()

func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var width := minf(size.x * 0.72, 420.0)
	var height := width * 0.28
	var left := (size.x - width) * 0.5
	var top := minf(size.y * 0.15, size.x * 0.22)
	var green := Color("#55ffad")
	var dim_green := Color(0.2, 1.0, 0.62, 0.26)
	var outline := PackedVector2Array([
		_point(left, top, width, height, 0.03, 0.5),
		_point(left, top, width, height, 0.16, 0.16),
		_point(left, top, width, height, 0.77, 0.16),
		_point(left, top, width, height, 0.97, 0.5),
		_point(left, top, width, height, 0.77, 0.84),
		_point(left, top, width, height, 0.16, 0.84),
		_point(left, top, width, height, 0.03, 0.5),
	])
	_wire_polyline(outline, green)

	# Decks and bulkheads create a cutaway view through the ship.
	_wire(_point(left, top, width, height, 0.08, 0.5), _point(left, top, width, height, 0.93, 0.5), green)
	_wire(_point(left, top, width, height, 0.17, 0.33), _point(left, top, width, height, 0.78, 0.33), dim_green)
	_wire(_point(left, top, width, height, 0.17, 0.67), _point(left, top, width, height, 0.78, 0.67), dim_green)
	for divider in [0.29, 0.47, 0.65, 0.81]:
		_wire(_point(left, top, width, height, divider, 0.19), _point(left, top, width, height, divider, 0.81), dim_green)

	# Engines, storage, computer core, and cockpit consoles.
	for engine_offset in [0.39, 0.61]:
		var engine_center := _point(left, top, width, height, 0.105, engine_offset)
		draw_circle(engine_center, height * 0.055, Color(0.1, 1.0, 0.58, 0.12))
		draw_arc(engine_center, height * 0.055, 0.0, TAU, 20, green, 1.0, false)
	_wire(_point(left, top, width, height, 0.34, 0.4), _point(left, top, width, height, 0.42, 0.4), green)
	_wire(_point(left, top, width, height, 0.42, 0.4), _point(left, top, width, height, 0.42, 0.6), green)
	_wire(_point(left, top, width, height, 0.42, 0.6), _point(left, top, width, height, 0.34, 0.6), green)
	_wire(_point(left, top, width, height, 0.34, 0.6), _point(left, top, width, height, 0.34, 0.4), green)
	_wire(_point(left, top, width, height, 0.52, 0.4), _point(left, top, width, height, 0.60, 0.4), dim_green)
	_wire(_point(left, top, width, height, 0.52, 0.6), _point(left, top, width, height, 0.60, 0.6), dim_green)
	_wire(_point(left, top, width, height, 0.84, 0.35), _point(left, top, width, height, 0.92, 0.5), green)
	_wire(_point(left, top, width, height, 0.84, 0.65), _point(left, top, width, height, 0.92, 0.5), green)

	# A slow, stepped scanline gives the wireframe a retro display feel.
	var scan_y := top + fmod(scan_elapsed * height * 0.42, height)
	draw_line(Vector2(left + width * 0.08, scan_y), Vector2(left + width * 0.91, scan_y), Color(0.28, 1.0, 0.68, 0.62), 1.0, false)
	for node in [Vector2(0.29, 0.33), Vector2(0.47, 0.5), Vector2(0.65, 0.33), Vector2(0.81, 0.5)]:
		draw_rect(Rect2(_point(left, top, width, height, node.x, node.y) - Vector2(1.5, 1.5), Vector2(3, 3)), green, true)

func _point(left: float, top: float, width: float, height: float, x_ratio: float, y_ratio: float) -> Vector2:
	return Vector2(roundf(left + width * x_ratio), roundf(top + height * y_ratio))

func _wire(from: Vector2, to: Vector2, color: Color) -> void:
	draw_line(from, to, Color(color.r, color.g, color.b, 0.14), 4.0, false)
	draw_line(from, to, color, 1.0, false)

func _wire_polyline(points: PackedVector2Array, color: Color) -> void:
	draw_polyline(points, Color(color.r, color.g, color.b, 0.14), 5.0, false)
	draw_polyline(points, color, 1.0, false)
