extends Control

# The cutscenes, and the notes left around the station. Edit the story here.
# What the basement belongs to is never said. Nobody in the story knows.
const CELL := 3.2


func intro(_station: Node3D) -> Array:
	return [
		{"text": "At 00:40, control reported the last train had arrived. The platform was empty.", "time": 5.4, "light": 2.8,
			"from": Vector3(15.2, 1.2, 2.6) * Vector3(CELL, 1, CELL), "to": Vector3(13.6, 1.5, 2.1) * Vector3(CELL, 1, CELL),
			"look": Vector3(17, 1.9, 1.0) * Vector3(CELL, 1, CELL), "look_to": Vector3(16.4, 1.7, 1.6) * Vector3(CELL, 1, CELL)},
		{"text": "At 02:17, it came in without a driver. The passengers were dead.", "time": 7.6, "light": 3.8,
			"from": Vector3(4.2, 1.55, 15.5) * Vector3(CELL, 1, CELL), "to": Vector3(8.6, 1.5, 15.7) * Vector3(CELL, 1, CELL),
			"look": Vector3(6.4, 1.05, 17.1) * Vector3(CELL, 1, CELL), "look_to": Vector3(10.2, .95, 17.1) * Vector3(CELL, 1, CELL)},
		{"text": "Two passengers vanished. Ines cut the breaker to keep the street gate shut.", "time": 6.4, "light": 2.5,
			"from": Vector3(1, 2.35, 4.2) * Vector3(CELL, 1, CELL), "to": Vector3(1, 1.1, 5.4) * Vector3(CELL, 1, CELL),
			"look": Vector3(1, .6, 7) * Vector3(CELL, 1, CELL), "look_to": Vector3(1.05, 1.3, 7) * Vector3(CELL, 1, CELL)},
		{"text": "A basement lies below the platform, missing from every station plan. Ines went down to look for the two passengers.", "time": 6.8, "light": 2.5,
			"from": Vector3(3.3, 1.9, 11.3) * Vector3(CELL, 1, CELL), "to": Vector3(3.2, 1.35, 10.9) * Vector3(CELL, 1, CELL),
			"look": Vector3(2.3, .6, 10.4) * Vector3(CELL, 1, CELL), "look_to": Vector3(2.4, .55, 10.4) * Vector3(CELL, 1, CELL)},
		{"text": "Then maintenance stopped answering. You were sent to find Ines and secure the station.", "time": 6.4, "light": 2.0,
			"from": Vector3(1.0, 2.2, 4.7), "to": Vector3(-.4, 1.7, 4.1), "look": Vector3(-2.6, .8, 2.6), "look_to": Vector3(-2.9, .6, 3.0)},
	]


func street(town: Node3D) -> Array:
	return [
		{"text": "The gate is open. Ines shut it for a reason.", "time": 4.6, "light": 1.4, "from": Vector3(56.9, 1.57, 61.6), "to": Vector3(57.2, 1.57, 59.4), "look": Vector3(57.6, 1.5, 65.4), "look_to": Vector3(57.6, 1.9, 65.4)},
		{"text": "Police received calls from thirty homes. Every caller saw the same girl at 02:17.", "time": 7.4, "from": Vector3(62, 1.57, 58), "to": Vector3(50, 1.57, 52), "look": Vector3(46, 1, 34), "look_to": Vector3(40, 1.5, 26)},
		{"text": "They locked one child-sized figure in a cell. It vanished when the lights failed.", "time": 6.2, "from": Vector3(50, 1.57, 29.4), "to": Vector3(45.4, 1.57, 27.6), "look": Vector3(41.6, 3.2, 21), "look_to": Vector3(41.6, 2.2, 21)},
		{"text": "Now it is in the square, between you and the yard.", "time": 5.6, "start": town.show_omen, "from": Vector3(57.6, 1.6, 63.2), "to": Vector3(57.5, 1.55, 61.0), "look": Vector3(56.0, 1.1, 52), "look_to": Vector3(56.0, 1.0, 52)},
	]


const NOTES := {
	"log": "NIGHT MAINTENANCE  /  LOG\n\n00:40   Last service hasn't come in. Control says it already did.\n\n01:30   Lights failing. Something is scratching in the ceiling. Not rats.\n\n02:17   Train in. Nobody driving. Passengers collapsed in the seats.\n\n02:17   Counted forty when the doors opened. Thirty-eight now. Two walked away.\n\n02:17   Clock has stopped. I cut the breaker so the street gate stays shut. Whatever came in on that train is not getting out.\n\nMy pass is on the desk at the far end.\nIf you have to move, walk. They hear running.\n\n                                                     - Ines",
	"warning": "To whoever they send next,\n\nDev went looking for the two missing passengers. He came back, but he doesn't answer to his name any more.\n\nHe is somewhere in the dark past this desk. He stays quiet as long as nobody touches the pass.\n\nTake it, reset the breaker, get out by North Street. I left a pistol in the equipment locker, on the way to the platform. If he sees you, there is a locker in the hall. Shut the door and don't breathe.\n\nDon't fight him with your hands. I tried.\n\n                                                     - Ines",
	"desk": "LARCH STREET POLICE  /  FRONT DESK\n\n23:50   Quiet.\n\n00:40   Station control asks if we have seen the last train. Told them to check their own tracks.\n\n01:15   Four calls. All say a girl is standing at the end of the bed. Four different houses.\n\n02:00   Thirty calls. Same girl.\n\n02:17   Woman in a maintenance jacket walks in carrying a doll as big as a child. Says her name is Ines. Says do not let it see the door. Put it in the cell, facing the wall.\n\n02:17   Everyone sent down to Larch Street station.\n\n02:17   Nobody has come back. I can hear the train from here.\n\n02:17   Phone call. Someone says they are standing at my desk, reading this.\n\nI am going down to look.",
	"till": "LARCH STREET GROCERY  /  NIGHT TILL\n\n01:50   No customers since midnight. Street lamps went out. All of them, all at once.\n\n02:17   Little girl at the window. Red dress, hair all over her face. I waved. She did not wave back.\n\n02:17   Rang the station. They say they have had thirty calls tonight and to stay away from the glass.\n\n02:17   She is still there. She has not moved, but she is closer.\n\n02:17   I have propped the front door so I can hear if she comes in. Back way out is through the stock room.\n\nDon't look up from the counter.",
}
const ENDING := "02:18\n\nThe first minute to pass all night.\n\nUnder the road, the last service pulls out of Larch Street.\nThirty-nine passengers, sitting up straight.\n\n\nThere were forty.\n\n\n[Enter]  Play again"
const FONT := preload("res://assets/plex.ttf")

var page := Label.new()
var reader := Control.new()
var speech := Label.new()
var lines: Array = []
var after := Callable()
var line_time := 0.0
var paused := false


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	reader.mouse_filter = MOUSE_FILTER_IGNORE
	reader.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(reader)
	speech.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	speech.offset_top = -190
	speech.offset_bottom = -120
	speech.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speech.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	speech.mouse_filter = MOUSE_FILTER_IGNORE
	speech.add_theme_font_override("font", FONT)
	speech.add_theme_font_size_override("font_size", 17)
	speech.add_theme_color_override("font_color", Color("#cdd0c6"))
	speech.add_theme_constant_override("outline_size", 5)
	speech.add_theme_color_override("font_outline_color", Color(0, 0, 0, .8))
	add_child(speech)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, .76)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	reader.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	reader.add_child(center)
	var paper := PanelContainer.new()
	var sheet := StyleBoxFlat.new()
	sheet.bg_color = Color("#aaa087")
	sheet.set_content_margin_all(28)
	paper.add_theme_stylebox_override("panel", sheet)
	center.add_child(paper)
	page.custom_minimum_size.x = 540
	page.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_theme_font_override("font", FONT)
	page.add_theme_font_size_override("font_size", 14)
	page.add_theme_color_override("font_color", Color("#1d211f"))
	paper.add_child(page)
	var close := Label.new()
	close.text = "[LMB]  Put back"
	close.add_theme_font_override("font", FONT)
	close.add_theme_font_size_override("font_size", 13)
	close.add_theme_color_override("font_color", Color("#c1c6be"))
	close.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	close.offset_top = -34
	close.offset_bottom = -12
	close.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reader.add_child(close)
	close_note()


func open(id: String) -> void:
	page.text = NOTES[id]
	reader.show()


func close_note() -> void:
	reader.hide()


# Subtitles. Each entry is [text, seconds]. `done` runs when the last one ends.
func say(entries: Array, done := Callable()) -> void:
	lines = entries.duplicate()
	after = done
	line_time = 0.0
	speech.text = lines[0][0]


func _process(delta: float) -> void:
	if lines.is_empty() or paused:
		return
	line_time += delta
	var length: float = lines[0][1]
	speech.modulate.a = smoothstep(0.0, .25, line_time) * (1.0 - smoothstep(length - .3, length, line_time))
	if line_time < length:
		return
	line_time = 0.0
	lines.pop_front()
	if lines.is_empty():
		speech.text = ""
		if after.is_valid():
			after.call()
	else:
		speech.text = lines[0][0]


# Closing card for the end of the story so far.
func finish(text: String) -> void:
	lines.clear()
	speech.text = ""
	var shade := ColorRect.new()
	shade.color = Color.BLACK
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.modulate.a = 0
	add_child(shade)
	var card := Label.new()
	card.text = text
	card.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	card.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	card.add_theme_font_override("font", FONT)
	card.add_theme_font_size_override("font_size", 21)
	card.add_theme_color_override("font_color", Color("#b9bfb8"))
	shade.add_child(card)
	create_tween().tween_property(shade, "modulate:a", 1.0, 1.4)
