extends Control

# The cutscenes, and the notes left around the station. Edit the story here.
# What the basement belongs to is never said. Nobody in the story knows.
const CELL := 3.2


func intro(_station: Node3D) -> Array:
	return [
		{"text": "00:40. Control marked the last train in. Ines stood on the empty platform and asked them to check again.", "time": 5.4, "light": 2.8,
			"from": Vector3(15.2, 1.2, 2.6) * Vector3(CELL, 1, CELL), "to": Vector3(13.6, 1.5, 2.1) * Vector3(CELL, 1, CELL),
			"look": Vector3(17, 1.9, 1.0) * Vector3(CELL, 1, CELL), "look_to": Vector3(16.4, 1.7, 1.6) * Vector3(CELL, 1, CELL)},
		{"text": "At 02:17 the train arrived. No driver. Forty people in their seats. Nobody breathing.", "time": 7.6, "light": 3.8,
			"from": Vector3(4.2, 1.55, 15.5) * Vector3(CELL, 1, CELL), "to": Vector3(8.6, 1.5, 15.7) * Vector3(CELL, 1, CELL),
			"look": Vector3(6.4, 1.05, 17.1) * Vector3(CELL, 1, CELL), "look_to": Vector3(10.2, .95, 17.1) * Vector3(CELL, 1, CELL)},
		{"text": "Ines went for the first-aid bag. When she got back, seats 39 and 40 were empty.", "time": 6.4, "light": 2.5,
			"from": Vector3(1, 2.35, 4.2) * Vector3(CELL, 1, CELL), "to": Vector3(1, 1.1, 5.4) * Vector3(CELL, 1, CELL),
			"look": Vector3(1, .6, 7) * Vector3(CELL, 1, CELL), "look_to": Vector3(1.05, 1.3, 7) * Vector3(CELL, 1, CELL)},
		{"text": "Small wet footprints led down a stairwell that wasn’t on the plans. Beside them, a pair of boot prints.", "time": 6.8, "light": 2.5,
			"from": Vector3(3.3, 1.9, 11.3) * Vector3(CELL, 1, CELL), "to": Vector3(3.2, 1.35, 10.9) * Vector3(CELL, 1, CELL),
			"look": Vector3(2.3, .6, 10.4) * Vector3(CELL, 1, CELL), "look_to": Vector3(2.4, .55, 10.4) * Vector3(CELL, 1, CELL)},
		{"text": "The last thing you remember is a voice on the radio. “Maintenance, come in. I need you to find Ines.”", "time": 6.4, "light": 2.0,
			"from": Vector3(1.0, 2.2, 4.7), "to": Vector3(-.4, 1.7, 4.1), "look": Vector3(-2.6, .8, 2.6), "look_to": Vector3(-2.9, .6, 3.0)},
	]


const NOTES := {
	"roll": "PLATFORM 04   /   EVACUATION COUNT\n\n38 aboard. Two walked out.\n\n39   Child, red coat\n40   Adult, rail staff\n\nDev, I know what I wrote in the log. I checked him twice. Then I saw him on the stairs with the girl in his arms.\n\nHe was wearing your jacket.\n\nTake this count to the ticket window in the north hall. Sign for the two missing passengers so they’ll release the gate.\n\nInes",
	"release": "NORTH GATE   /   RELEASED TO STAFF\n\nSeats 39 and 40. Two out.\n\nThere’s a signature on the line where mine should go. Even the ink stain from my little finger is there.\n\nOn the back, in pencil\n\nDad, we’re in the grocery. Ines says to wait by the till. I got you milk too.\n\nMara",
	"log": "NIGHT MAINTENANCE  /  INES RUIZ\n\n00:40   Control insists the train is here. Told them to send someone to stand out here with me.\n\n02:17   Forty on board. I tried the man in 40 first. No pulse. Girl next to him had a little red coat. Same result.\n\n02:17   Went for the bag. When I got back both of them were gone. Counted the rest twice. Thirty-eight.\n\n02:17   Dev found a staircase under the platform. He took the radio down with him. I can still hear him singing to the kid.\n\nI cut power to the street gate. We’ll use the side stairs. My pass is on the far desk.\nWalk. They come running if you do.",
	"warning": "Dev,\n\nYour radio is still on the stairs. I keep hearing that call about finding me. Control has been off the air since midnight.\n\nI got the little girl up the stairs. Her name’s Mara. She says the man in 40 carried her up the steps. She won’t let me take his jacket off her.\n\nWe’re going to the police on Larch Street. Take my pass, reset the breaker and come up through the service tunnel. There’s a pistol by the platform.\n\nSomething came back up in your boots. I shut myself in the hall locker until it went by.\n\nIf you get this, check the passenger list at the far end of Platform 04.\n\nInes",
	"desk": "LARCH STREET POLICE  /  NIGHT DUTY\n\n02:17   Ines Ruiz, rail maintenance, brought in a girl of about seven. No injuries I can see. Keeps asking for the man who gave her his coat.\n\n02:17   Another girl at the front door. Same face. This one’s got a seam down the back of her neck. Put her in the holding cell. Keys on the hook inside.\n\n02:17   Thirty calls now. Same kid at thirty different windows. Ordered everyone off the street. Sent Ruiz and the child over the bridge in the last ambulance.\n\n02:17   The thing in the cell just asked me to find Ines. In my own voice.\n\nRuiz will ring the back office once she gets a reply on the radio in the square. Check the grocery for her signal.",
	"till": "LARCH STREET GROCERY  /  BACK OF A RECEIPT\n\nThe little girl came in with a railway woman. Bought a carton of milk. She was wearing a man’s coat, had to hold the sleeves up to drink.\n\nShe tapped twice on the counter and waited. I tapped once. She laughed and said that’s how Dad finds her when they play hide and seek.\n\nAfter they left I heard it again, this time on the glass.\n\nThree taps.\n\nI can see the stitches from here.\n\nInes left a radio at the stone fountain uphill. She said to tap the button once if I heard two knocks.",
	"manifest": "CIVIL DEFENCE  /  EAST BRIDGE\n\n02:17   Ambulance 6 cleared for St. Anne’s.\nMara, approx. 7. Accompanied by I. Ruiz.\n\nField intake moved to the mini mart on the left across the bridge. Nurse dropped the observation keys there when they rushed the last child out.\n\nThe driver came back on foot. Half his head was gone and he was still walking. We let him past the line before we saw.\n\nClose both lanes. Leave the red flares burning for anyone coming up from the station.\n\nIf a child calls out from the river, keep walking. The girl made it across.",
	"triage": "ST. ANNE’S  /  EMERGENCY INTAKE\n\nMARA  /  seat 39. Responsive. Still wearing the coat she came in with. Found a ticket pinned inside the lining.\n\nSeat 40. Same surname. His radio is still clipped to the pocket.\n\nThe child asked us to leave the radio on. Every few minutes she holds down the button and says, “Maintenance, come in. I need you to find Ines.”\n\nShe says he always comes when she calls.\n\nObservation locked from inside. Spare keys at field intake in the mini mart. Wait for TWO knocks. Answer ONCE. If you hear three, keep quiet.",
}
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
