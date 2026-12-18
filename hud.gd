extends Control

const Station := preload("res://station.gd")
const INK := Color("#d7ddd5")
const SOFT := Color("#929e95")
const AMBER := Color("#d2a46e")
const PANEL := Color("#0c1114")

var mode := "title"
var objective := ""
var prompt := ""
var message := ""
var battery := 1.0
var stamina := 1.0
var injury := 0.0
var map_visible := false
var flashlight := true
var powered := false
var card := false
var cell := Vector2i.ZERO
var facing := Vector2.UP
var danger := false

var normal: Font
var mono: Font
var headline: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	normal = ThemeDB.fallback_font
	mono = SystemFont.new()
	mono.font_names = PackedStringArray(["DejaVu Sans Mono", "Consolas", "Menlo", "Courier New"])
	headline = SystemFont.new()
	headline.font_names = PackedStringArray(["Arial Black", "DejaVu Sans", "Arial"])
	headline.font_weight = 800


func _draw() -> void:
	draw_rect(Rect2(0, 0, size.x, 94), Color(0.02, 0.026, 0.035, 0.47))
	draw_rect(Rect2(0, size.y - 100, size.x, 100), Color(0.02, 0.026, 0.035, 0.63))
	var center := size * 0.5
	if injury > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.53, 0.02, 0.02, injury * 0.32))
	for index in 5:
		var margin := float(index * 9)
		draw_rect(Rect2(Vector2(margin, margin), size - Vector2.ONE * margin * 2), Color(0.02, 0.025, 0.033, 0.12), false, 9.0)
	if mode != "play":
		draw_menu()
		return

	line_text(mono, "02:17  /  LARCH STREET", Vector2(32, 35), 13, AMBER)
	line_text(normal, objective, Vector2(32, 65), 23, INK)
	var meter := Vector2(size.x - 201, 34)
	line_text(mono, "PHONE LIGHT  %02d%%" % ceili(battery * 100), meter, 13, AMBER if flashlight else SOFT)
	draw_bar(meter + Vector2(0, 14), 166, battery, AMBER if flashlight else SOFT)
	if stamina < 0.996:
		draw_bar(meter + Vector2(0, 26), 166, stamina, SOFT)
	draw_circle(center, 2.0, Color(0.9, 0.92, 0.85, 0.75))
	if not prompt.is_empty() and not map_visible:
		center_text(normal, prompt, center + Vector2(0, 35), 19, INK)
	if not message.is_empty() and not map_visible:
		center_text(normal, message, Vector2(center.x, size.y - 118), 19, AMBER)
	if danger:
		center_text(mono, "RUN", Vector2(center.x, 46), 15, Color("#f27b6a"))
	line_text(mono, "F  LIGHT     TAB  MAP     SHIFT  SPRINT", Vector2(32, size.y - 22), 13, SOFT)
	if map_visible:
		draw_map()


func draw_menu() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.012, 0.018, 0.027, 0.74))
	var start := Vector2(size.x * 0.12, size.y * 0.29)
	var heading := "LAST SERVICE"
	var subtitle := "02:17  /  LARCH STREET"
	var detail := "Restore power to the street gate. Keep moving when the screaming starts."
	var action := "ENTER   Begin"
	match mode:
		"pause":
			heading = "PAUSED"
			detail = "The station is waiting."
			action = "ENTER   Resume"
		"dead":
			heading = "IT FOUND YOU"
			subtitle = "02:17  /  SIGNAL LOST"
			detail = "Break line of sight around corners. Save your sprint for a chase."
			action = "ENTER   Try again"
		"won":
			heading = "STREET LEVEL"
			subtitle = "02:24  /  NORTH EXIT"
			detail = "You made it out. Something is still down there."
			action = "ENTER   Play again"
	line_text(mono, subtitle, start, 17, AMBER)
	draw_line(start + Vector2(0, 16), start + Vector2(530, 16), Color("#5b4b3b"), 1)
	line_text(headline, heading, start + Vector2(-4, 92), 75, INK)
	line_text(normal, detail, start + Vector2(0, 136), 22, SOFT)
	var button := Rect2(start + Vector2(0, 170), Vector2(276, 53))
	draw_rect(button, Color("#d2a46e"))
	line_text(mono, action, button.position + Vector2(17, 33), 17, PANEL)
	if mode == "title":
		line_text(mono, "WASD  MOVE   MOUSE  LOOK   E  INTERACT   F  LIGHT", start + Vector2(0, 282), 13, INK)
		line_text(mono, "SHIFT  SPRINT   TAB  MAP   ESC  PAUSE", start + Vector2(0, 310), 13, SOFT)
		line_text(mono, "Contains sudden loud sounds.", start + Vector2(0, 345), 12, SOFT)


func draw_map() -> void:
	var panel_size := Vector2(438, 434)
	var start := (size - panel_size) * 0.5
	draw_rect(Rect2(start - Vector2(5, 5), panel_size + Vector2(10, 10)), Color("#05090b"))
	draw_rect(Rect2(start, panel_size), PANEL)
	draw_rect(Rect2(start, panel_size), Color("#46534f"), false, 1.0)
	line_text(mono, "LARCH STREET / STATION MAP", start + Vector2(24, 35), 16, INK)
	if battery <= 0.0:
		center_text(mono, "PHONE BATTERY DEPLETED", start + panel_size * 0.5, 16, AMBER)
		line_text(mono, "TAB  CLOSE", start + Vector2(24, 406), 12, SOFT)
		return

	var unit := 19.0
	var grid := start + Vector2(38, 55)
	for y in Station.LANES.size():
		for x in Station.LANES[y].length():
			var symbol: String = Station.LANES[y][x]
			var point := grid + Vector2(x, y) * unit
			if symbol != "#":
				draw_rect(Rect2(point, Vector2.ONE * (unit - 1)), Color("#233334"))
			var marked := symbol == "X" or (symbol == "K" and not card) or (symbol == "B" and not powered)
			if marked:
				var map_icon := "P" if symbol == "K" else symbol
				center_text(mono, map_icon, point + Vector2(8.7, 14), 13, AMBER)
	var dot := grid + Vector2(cell) * unit + Vector2.ONE * unit * 0.5
	draw_circle(dot, 5, Color("#d9eee3"))
	draw_line(dot, dot + facing * 10, Color("#d9eee3"), 2, true)
	var legend := "X EXIT" if powered else ("B BREAKER    X EXIT" if card else "P PASS    B BREAKER    X EXIT")
	line_text(mono, legend, start + Vector2(24, 369), 13, AMBER)
	line_text(mono, "TAB  CLOSE", start + Vector2(24, 405), 12, SOFT)


func draw_bar(point: Vector2, width: float, fill: float, color: Color) -> void:
	draw_rect(Rect2(point, Vector2(width, 3)), Color("#343d3a"))
	draw_rect(Rect2(point, Vector2(width * fill, 3)), color)


func line_text(font: Font, value: String, point: Vector2, font_size: int, color: Color) -> void:
	draw_string(font, point, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func center_text(font: Font, value: String, point: Vector2, font_size: int, color: Color) -> void:
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	line_text(font, value, point - Vector2(width * 0.5, 0), font_size, color)
