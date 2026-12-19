extends Label

# How bright the game is drawn. Minus and plus change it at any time, and the
# choice is kept for next time.
const FILE := "user://settings.cfg"
const TOP := 8
const USUAL := 4

var level := USUAL
var shown := 0.0


func _ready() -> void:
	var saved := ConfigFile.new()
	if saved.load(FILE) == OK:
		level = clampi(int(saved.get_value("screen", "brightness", USUAL)), 0, TOP)
	set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	grow_horizontal = GROW_DIRECTION_BOTH
	offset_top = 26
	mouse_filter = MOUSE_FILTER_IGNORE
	process_mode = PROCESS_MODE_ALWAYS
	add_theme_font_override("font", preload("res://assets/plex.ttf"))
	add_theme_font_size_override("font_size", 16)
	add_theme_color_override("font_color", Color("#d5d8cf"))
	hide()


# 0 is as dark as the game used to be.
func apply(station: Node3D) -> void:
	for world: WorldEnvironment in station.find_children("*", "WorldEnvironment", true, false):
		var sky := world.environment
		if not sky.has_meta("ambient"):
			sky.set_meta("ambient", sky.ambient_light_energy)
		sky.ambient_light_energy = sky.get_meta("ambient") * (1.0 + level * .38)
		sky.tonemap_exposure = pow(1.17, level)


func handle(event: InputEvent, station: Node3D) -> bool:
	if not (event is InputEventKey and event.pressed):
		return false
	var step := 0
	if event.keycode in [KEY_MINUS, KEY_KP_SUBTRACT] or event.physical_keycode == KEY_MINUS:
		step = -1
	elif event.keycode in [KEY_PLUS, KEY_EQUAL, KEY_KP_ADD] or event.physical_keycode == KEY_EQUAL:
		step = 1
	if step == 0:
		return false
	level = clampi(level + step, 0, TOP)
	apply(station)
	text = "Brightness  %d / %d" % [level + 1, TOP + 1]
	shown = 1.8
	show()
	var saved := ConfigFile.new()
	saved.load(FILE)
	saved.set_value("screen", "brightness", level)
	saved.save(FILE)
	return true


func _process(delta: float) -> void:
	shown -= delta
	if shown <= 0:
		hide()
