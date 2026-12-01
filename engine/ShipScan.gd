extends Control

# The scanner draws onto a deliberately coarse, single-colour grid. The hull
# is assembled from interrupted pixel traces so it reads like a weak sensor return.
const GRID_WIDTH := 128
const GRID_HEIGHT := 48
const CYCLE_SECONDS := 8.0
const SWEEP_SECONDS := 6.8
const SCAN_COLOR := Color("#60917a")

var elapsed := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	elapsed = fmod(elapsed + delta, CYCLE_SECONDS)
	queue_redraw()

func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var pixel_size := minf(size.x * 0.88 / GRID_WIDTH, size.y * 0.33 / GRID_HEIGHT)
	var map_size := Vector2(GRID_WIDTH, GRID_HEIGHT) * pixel_size
	var origin := Vector2((size.x - map_size.x) * 0.5, size.y * 0.12)
	var progress := clampf(elapsed / SWEEP_SECONDS, 0.0, 1.0)
	var scan_edge := progress * float(GRID_WIDTH)

	# Side cutaway: nose and bridge at right, engine and service bay at left.
	_trace([Vector2i(3, 23), Vector2i(10, 18), Vector2i(18, 12), Vector2i(106, 12), Vector2i(121, 20), Vector2i(125, 24), Vector2i(121, 28), Vector2i(106, 36), Vector2i(18, 36), Vector2i(10, 30), Vector2i(3, 25), Vector2i(3, 23)], scan_edge, origin, pixel_size)
	_trace([Vector2i(12, 18), Vector2i(12, 30)], scan_edge, origin, pixel_size)
	_trace([Vector2i(18, 24), Vector2i(118, 24)], scan_edge, origin, pixel_size)
	_trace([Vector2i(19, 13), Vector2i(19, 35)], scan_edge, origin, pixel_size)
	_trace([Vector2i(104, 13), Vector2i(104, 35)], scan_edge, origin, pixel_size)

	# Broken bulkheads and doorways divide the ship into readable spaces.
	_trace([Vector2i(35, 13), Vector2i(35, 21), Vector2i(32, 24), Vector2i(35, 27), Vector2i(35, 35)], scan_edge, origin, pixel_size)
	_trace([Vector2i(55, 13), Vector2i(55, 20), Vector2i(52, 24), Vector2i(55, 28), Vector2i(55, 35)], scan_edge, origin, pixel_size)
	_trace([Vector2i(77, 13), Vector2i(77, 20), Vector2i(80, 24), Vector2i(77, 28), Vector2i(77, 35)], scan_edge, origin, pixel_size)
	_trace([Vector2i(91, 13), Vector2i(91, 21), Vector2i(94, 24), Vector2i(91, 27), Vector2i(91, 35)], scan_edge, origin, pixel_size)

	# Aft drive details, storage, bunks, a console, and the narrow bridge.
	_trace([Vector2i(5, 21), Vector2i(15, 21), Vector2i(15, 27), Vector2i(5, 27)], scan_edge, origin, pixel_size)
	_trace([Vector2i(7, 20), Vector2i(7, 16), Vector2i(11, 18)], scan_edge, origin, pixel_size)
	_trace([Vector2i(7, 28), Vector2i(7, 32), Vector2i(11, 30)], scan_edge, origin, pixel_size)
	_trace([Vector2i(24, 17), Vector2i(31, 17), Vector2i(31, 21), Vector2i(24, 21), Vector2i(24, 17)], scan_edge, origin, pixel_size)
	_trace([Vector2i(23, 28), Vector2i(32, 28), Vector2i(32, 33), Vector2i(23, 33), Vector2i(23, 28)], scan_edge, origin, pixel_size)
	_trace([Vector2i(40, 16), Vector2i(50, 16), Vector2i(50, 20)], scan_edge, origin, pixel_size)
	_trace([Vector2i(40, 18), Vector2i(47, 18)], scan_edge, origin, pixel_size)
	_trace([Vector2i(40, 30), Vector2i(50, 30), Vector2i(50, 33)], scan_edge, origin, pixel_size)
	_trace([Vector2i(61, 16), Vector2i(71, 16), Vector2i(71, 20)], scan_edge, origin, pixel_size)
	_trace([Vector2i(61, 18), Vector2i(68, 18)], scan_edge, origin, pixel_size)
	_trace([Vector2i(61, 30), Vector2i(71, 30), Vector2i(71, 33)], scan_edge, origin, pixel_size)
	_trace([Vector2i(81, 17), Vector2i(87, 17), Vector2i(87, 21)], scan_edge, origin, pixel_size)
	_trace([Vector2i(82, 29), Vector2i(88, 29), Vector2i(88, 33)], scan_edge, origin, pixel_size)
	_trace([Vector2i(97, 16), Vector2i(101, 18), Vector2i(101, 22)], scan_edge, origin, pixel_size)
	_trace([Vector2i(97, 32), Vector2i(101, 30), Vector2i(101, 26)], scan_edge, origin, pixel_size)

	# Scattered returns make the scan feel incomplete and low-confidence.
	for point in [Vector2i(22, 14), Vector2i(27, 24), Vector2i(30, 35), Vector2i(39, 25), Vector2i(45, 23), Vector2i(49, 34), Vector2i(58, 14), Vector2i(64, 25), Vector2i(72, 34), Vector2i(83, 23), Vector2i(89, 14), Vector2i(96, 34), Vector2i(108, 22), Vector2i(113, 27), Vector2i(117, 20)]:
		_draw_pixel(point, scan_edge, origin, pixel_size, false)

	# A single hard pixel cursor sweeps across and clears for a short interval.
	if elapsed <= SWEEP_SECONDS:
		var cursor_x := mini(GRID_WIDTH - 1, floori(scan_edge))
		for y in range(8, 41, 2):
			_draw_pixel(Vector2i(cursor_x, y), float(GRID_WIDTH), origin, pixel_size, true)

func _trace(points: Array[Vector2i], scan_edge: float, origin: Vector2, pixel_size: float) -> void:
	for segment_index in range(points.size() - 1):
		var start := points[segment_index]
		var finish := points[segment_index + 1]
		var steps := maxi(absi(finish.x - start.x), absi(finish.y - start.y))
		for step in range(steps + 1):
			var amount := 0.0 if steps == 0 else float(step) / float(steps)
			var point := Vector2i(roundi(lerpf(start.x, finish.x, amount)), roundi(lerpf(start.y, finish.y, amount)))
			if (point.x * 17 + point.y * 31 + segment_index * 7) % 11 == 0:
				continue
			_draw_pixel(point, scan_edge, origin, pixel_size, false)

func _draw_pixel(point: Vector2i, scan_edge: float, origin: Vector2, pixel_size: float, solid: bool) -> void:
	if point.x < 0 or point.x >= GRID_WIDTH or point.y < 0 or point.y >= GRID_HEIGHT or float(point.x) > scan_edge:
		return
	if not solid and (point.x * 13 + point.y * 19) % 7 == 0:
		return
	var rect := Rect2(origin + Vector2(point) * pixel_size, Vector2(pixel_size, pixel_size))
	draw_rect(rect, SCAN_COLOR)
