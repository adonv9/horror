extends CanvasLayer

# F1 opens it. Only added in test runs, never in a released build.
const PLACES := [["Start", "start"], ["Platform", "platform"], ["Street", "street"], ["Police station", "police"], ["Grocery", "grocery"], ["Back yard door", "yard"]]
const MONSTERS := ["Watcher", "Crawler", "Doll", "Baby", "Tall one"]

# Kept when a jump reloads the scene.
static var on := {"safe": false, "calm": false, "fly": false, "speed": false}
static var waiting := ""

var game: Node3D
var back := ColorRect.new()
var readout := Label.new()
var before := "play"
var quiet: Array = []


func _ready() -> void:
	layer = 50
	process_mode = PROCESS_MODE_ALWAYS
	var face := preload("res://assets/plex.ttf")
	back.color = Color(0, 0, 0, .55)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 28)
	columns.position = Vector2(40, 40)
	back.add_child(columns)
	var lists: Array[VBoxContainer] = []
	for title in ["JUMP TO", "CHEATS", "SPAWN IN FRONT"]:
		var list := VBoxContainer.new()
		list.custom_minimum_size.x = 210
		columns.add_child(list)
		var head := Label.new()
		head.text = title
		head.add_theme_font_override("font", face)
		list.add_child(head)
		lists.append(list)
	for place in PLACES:
		button(lists[0], place[0], face).pressed.connect(jump.bind(place[1]))
	for switch in [["Can't die", "safe"], ["Monsters off", "calm"], ["Fly through walls", "fly"], ["Show speed", "speed"]]:
		var box := button(lists[1], switch[0], face)
		box.toggle_mode = true
		box.button_pressed = on[switch[1]]
		box.toggled.connect(flip.bind(switch[1], box, switch[0]))
		mark(box, switch[0])
	button(lists[1], "Give everything", face).pressed.connect(give)
	button(lists[1], "Turn on the power", face).pressed.connect(power)
	for i in MONSTERS.size():
		button(lists[2], MONSTERS[i], face).pressed.connect(spawn.bind(i))
	var note := Label.new()
	note.text = "F1 closes"
	note.add_theme_font_override("font", face)
	note.position = Vector2(40, 400)
	back.add_child(note)
	readout.position = Vector2(12, 8)
	readout.add_theme_font_override("font", face)
	readout.add_theme_font_size_override("font_size", 14)
	readout.add_theme_constant_override("outline_size", 4)
	readout.add_theme_color_override("font_outline_color", Color.BLACK)
	add_child(readout)
	back.hide()
	if waiting:
		go.call_deferred(waiting)
		waiting = ""


func button(list: Node, words: String, face: Font) -> Button:
	var made := Button.new()
	made.text = words
	made.name = words.validate_node_name()
	made.focus_mode = Control.FOCUS_NONE
	made.alignment = HORIZONTAL_ALIGNMENT_LEFT
	made.add_theme_font_override("font", face)
	list.add_child(made)
	return made


func mark(box: Button, words: String) -> void:
	box.text = words + ("   ON" if box.button_pressed else "   off")


func flip(pressed: bool, what: String, box: Button, words: String) -> void:
	on[what] = pressed
	mark(box, words)
	if what == "safe" and not pressed:
		game.immunity = 0


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_F1 or (back.visible and event.physical_keycode == KEY_ESCAPE):
		if back.visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()
	elif back.visible:
		get_viewport().set_input_as_handled()


func open() -> void:
	before = game.mode
	back.show()
	if before == "play":
		game.set_mode("pause")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	back.hide()
	if game.mode == "pause":
		game.set_mode("play")
	else:
		game.update_cursor()


# The cutscene and the waking up are skipped before anything else.
func settle() -> void:
	if game.mode == "scene":
		game.cutscene.index = 99
		game.cutscene.finish()
	if game.mode == "wake":
		game.finish_intro()


func jump(place: String) -> void:
	back.hide()
	var above: bool = place in ["street", "police", "grocery", "yard"]
	# Going back down, or coming back to life, needs a fresh level.
	if place == "start" or game.mode in ["dead", "won"] or (not above and game.station.stage != 1):
		var top := get_tree().root
		if top.has_meta("checkpoint"):
			top.remove_meta("checkpoint")
		waiting = "" if place == "start" else place
		get_tree().reload_current_scene()
		return
	go(place)


func go(place: String) -> void:
	settle()
	if game.mode in ["pause", "read"]:
		game.story.close_note()
		game.set_mode("play")
	if place == "platform":
		stand(game.station.at(Vector2i(9, 15)), -PI * .5)
		return
	if game.station.stage != 3 or game.station.step == game.station.LEAVING:
		var kit: Dictionary = {"pistol": true, "rounds": 6, "reserve": 12, "spares": 2, "medkits": 1, "battery": game.player.FULL_CHARGE}
		get_tree().root.set_meta("checkpoint", kit)
		game.enter_town(kit)
	var town: Node3D = game.station
	match place:
		"street":
			stand(town.at(town.locations.S), 0.0)
		"police":
			stand(town.at(Vector2i(13, 7)), 0.0)
		"grocery":
			stand(town.at(Vector2i(7, 10)), PI)
		"yard":
			# The door can be unlocked straight away.
			town.step = town.HUNTED
			stand(town.at(town.locations.T), -PI * .5)


func stand(spot: Vector3, facing: float) -> void:
	game.player.position = spot
	game.player.velocity = Vector3.ZERO
	game.player.rotation.y = facing
	game.player.camera.rotation = Vector3.ZERO


func give() -> void:
	settle()
	var body: Node3D = game.player
	if not body.loadout.has_pistol:
		body.loadout.collect_pistol()
	body.loadout.rounds = 6
	body.loadout.reserve = 60
	body.battery = body.FULL_CHARGE
	body.spares = body.Pocket.SPARE_SLOTS
	body.medkits = body.Pocket.MED_SLOTS
	game.has_card = true
	game.health = game.FULL_HEALTH
	game.wounds.hp = game.health
	game.wounds.queue_redraw()
	close()


func power() -> void:
	if game.station.stage == 1 and not game.powered:
		settle()
		game.powered = true
		game.station.restore_power()
	close()


func spawn(kind: int) -> void:
	settle()
	close()
	var ahead: Vector3 = -game.player.global_basis.z
	var cell: Vector2i = game.station.cell_at(game.player.position)
	for far in [2.4, 1.6, .9]:
		var there: Vector2i = game.station.cell_at(game.player.position + ahead * 3.2 * far)
		if game.station.walkable(there):
			cell = there
			break
	game.spawn_creature(cell, [cell] as Array[Vector2i], kind, game.player.rotation.y + PI)
	game.creatures[-1].active = true
	game.creatures[-1].show()


func _process(_delta: float) -> void:
	if on.safe:
		game.immunity = 9999.0
	if game.player.flying != on.fly:
		game.player.flying = on.fly
	if on.calm:
		for creature in game.creatures:
			if creature.visible:
				creature.hide()
				creature.pause_presence(true)
				creature.voice.stream_paused = true
				quiet.append(creature)
	elif not quiet.is_empty():
		for creature in quiet:
			if is_instance_valid(creature):
				creature.show()
				creature.pause_presence(false)
				creature.voice.stream_paused = false
		quiet.clear()
	readout.visible = on.speed
	if on.speed:
		readout.text = "%d fps   cell %s" % [Engine.get_frames_per_second(), game.station.cell_at(game.player.position)]
