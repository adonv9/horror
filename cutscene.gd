extends Control

# Slow camera moves between black bars. The words for each shot are in story.gd.
# A shot is {from, to, look, look_to, time, text, light?, start?}.
const BAR := .125
const CLOSE := 1.1
const DIP := .45

var shots: Array = []
var index := -1
var time := 0.0
var total := 0.0
var leaving := -1.0
var done := Callable()
var camera := Camera3D.new()
var lamp := OmniLight3D.new()
var caption := Label.new()
var skip := Label.new()
var bars := 0.0
var shade := 1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	for label: Label in [caption, skip]:
		label.add_theme_font_override("font", preload("res://assets/plex.ttf"))
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.set_anchors_preset(PRESET_FULL_RECT)
		label.anchor_top = 1.0 - BAR
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(label)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 18)
	caption.add_theme_color_override("font_color", Color("#cdd0c6"))
	skip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	skip.offset_right = -28
	# Up in the top bar, clear of the words.
	skip.anchor_top = 0
	skip.anchor_bottom = BAR
	skip.text = "[-] [+]  Brightness      [Space]  Skip"
	skip.add_theme_font_size_override("font_size", 12)
	skip.add_theme_color_override("font_color", Color("#6d716b"))
	skip.modulate.a = 0
	lamp.omni_range = 9
	lamp.light_color = Color("#a3b1bd")
	lamp.light_energy = 0
	camera.add_child(lamp)
	camera.fov = 48
	hide()


func play(world: Node3D, list: Array, after: Callable) -> void:
	if not camera.is_inside_tree():
		world.add_child(camera)
	shots = list
	done = after
	index = -1
	total = 0
	leaving = -1
	shade = 1
	show()
	camera.current = true
	next()


func next() -> void:
	index += 1
	time = 0
	if index >= shots.size():
		finish()
		return
	var shot: Dictionary = shots[index]
	caption.text = shot.text
	lamp.light_energy = shot.get("light", 0.0)
	if shot.has("start"):
		shot.start.call()
	place(0)


func place(amount: float) -> void:
	var shot: Dictionary = shots[index]
	var eased := amount * amount * (3 - 2 * amount) * .5 + amount * .5
	camera.look_at_from_position(shot.from.lerp(shot.to, eased), shot.look.lerp(shot.look_to, eased))


func stop() -> void:
	if leaving < 0 and index < shots.size():
		leaving = 0


func finish() -> void:
	hide()
	lamp.light_energy = 0
	camera.current = false
	var after := done
	done = Callable()
	if after.is_valid():
		after.call()


func advance(delta: float) -> void:
	if index >= shots.size():
		return
	total += delta
	time += delta
	var length: float = shots[index].time
	bars = smoothstep(0.0, CLOSE, total)
	shade = maxf(1.0 - smoothstep(0.0, DIP, time), smoothstep(length - DIP, length, time))
	caption.modulate.a = smoothstep(.5, 1.0, time) * (1.0 - smoothstep(length - .6, length - .1, time))
	skip.modulate.a = smoothstep(1.0, 2.0, total)
	if leaving >= 0:
		leaving += delta
		shade = maxf(shade, smoothstep(0.0, .3, leaving))
		caption.modulate.a = minf(caption.modulate.a, 1.0 - shade)
	place(minf(time / length, 1.0))
	queue_redraw()
	if leaving > .32:
		finish()
		index = shots.size()
	elif time >= length:
		next()


func _draw() -> void:
	if shade > 0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, shade))
	var high := size.y * BAR * bars
	draw_rect(Rect2(0, 0, size.x, high), Color.BLACK)
	draw_rect(Rect2(0, size.y - high, size.x, high + 1), Color.BLACK)
