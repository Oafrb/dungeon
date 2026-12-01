extends Control

const PIXEL := 6.0
const DOTS := [
	"000111000",
	"001111100",
	"011111110",
	"111111111",
	"111111111",
	"111111111",
	"011111110",
	"001111100",
	"000111000",
]

var flash_elapsed := 0.0
var orange_phase := false

func _process(delta: float) -> void:
	flash_elapsed += delta
	if flash_elapsed >= 0.32:
		flash_elapsed -= 0.32
		orange_phase = not orange_phase
		queue_redraw()

func _draw() -> void:
	var origin := (size - Vector2(PIXEL * 9.0, PIXEL * 9.0)) * 0.5
	var edge_color := Color("ff9b18") if orange_phase else Color("ffd52a")
	var core_color := Color("ffd52a") if orange_phase else Color("fff06a")
	for y in range(DOTS.size()):
		for x in range(DOTS[y].length()):
			if DOTS[y].substr(x, 1) != "1":
				continue
			var in_core := x >= 3 and x <= 5 and y >= 3 and y <= 5
			var pixel_color := core_color if in_core else edge_color
			draw_rect(Rect2(origin + Vector2(x, y) * PIXEL, Vector2(PIXEL - 1.0, PIXEL - 1.0)), pixel_color)
