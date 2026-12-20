extends CanvasLayer

const SETTINGS := "user://audio.cfg"
const GOLD := Color("#d6b980")
var slider := HSlider.new()
var readout := Label.new()
var menu := VBoxContainer.new()


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	hide()
	var veil := ColorRect.new()
	veil.color = Color("#070c10d9")
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(veil)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.add_child(center)
	center.add_child(menu)
	menu.custom_minimum_size.x = 352
	menu.add_theme_constant_override("separation", 13)
	line("L A S T   S E R V I C E     /     0 4", 13, GOLD)
	line("Paused", 36, Color("#edece4"))
	menu.add_child(HSeparator.new())
	var row := HBoxContainer.new()
	menu.add_child(row)
	var title := line("Master volume", 18, Color("#edece4"))
	title.reparent(row,false)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(readout)
	readout.add_theme_color_override("font_color", GOLD)
	slider.max_value = 100
	slider.step = 1
	slider.custom_minimum_size.y = 26
	menu.add_child(slider)
	line("E   Interact         Tab   Inventory         Esc   Resume", 14, Color("#acb9b9"))
	var resume := Button.new()
	resume.text = "Resume"
	resume.custom_minimum_size.y = 43
	resume.pressed.connect(close)
	menu.add_child(resume)
	var saved := ConfigFile.new()
	saved.load(SETTINGS)
	slider.value = clampf(saved.get_value("sound","master",80.),0.,100.)
	slider.value_changed.connect(adjust)
	adjust(slider.value)
	# Install once even when restarting from a checkpoint.
	var installed := false
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0,i) is AudioEffectHardLimiter:
			installed = true
	if not installed:
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -2.0
		AudioServer.add_bus_effect(0,limiter)


func line(words: String, size: int, ink: Color) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",ink)
	menu.add_child(label)
	return label


func adjust(value: float) -> void:
	readout.text = "%d%%" % int(value)
	AudioServer.set_bus_mute(0,value == 0)
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(.001,value*.01)))


func open() -> void:
	get_parent().set_mode("pause")
	show()
	get_tree().paused = true
	slider.grab_focus()


func close() -> void:
	var saved := ConfigFile.new()
	saved.set_value("sound","master",slider.value)
	saved.save(SETTINGS)
	hide()
	get_tree().paused = false
	get_parent().set_mode("play")


func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_ESCAPE,KEY_ENTER]:
		get_viewport().set_input_as_handled()
		close()
