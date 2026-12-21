extends CanvasLayer

# F1 opens it. Only added in test runs, never in a released build.
const PLACES := [["Start", "start"], ["Platform", "platform"], ["Street", "street"], ["Police station", "police"], ["Grocery", "grocery"], ["Back yard door", "yard"], ["Hospital B1", "ward"], ["Animation Room", "studio"]]
const MONSTERS := ["Watcher", "Crawler", "Doll", "Baby", "Tall one"]

# Kept when a jump reloads the scene.
static var on := {"safe": false, "calm": false, "fly": false, "speed": false}
static var waiting := ""

var game: Node3D
var back := ColorRect.new()
var lighting: Array[HSlider] = []
var readout := Label.new()
var before := "play"
var quiet: Array = []
const Gear := preload("res://loadout.gd")
const Talon := preload("res://pistol_gallery.gd")
var gallery := Talon.new()
var menu := HBoxContainer.new()
var gallery_button: Button
var playlist: Array[int] = []
var pose_buttons: Array[Button] = []
var lab := HBoxContainer.new()
var lab_button: Button
var choices: Array[Button] = []
var review := false
var knife_review := false
var knife_button: Button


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
	knife_button = button(lists[2],"Knife sequence",face)
	knife_button.pressed.connect(try_knife)
	for field in [["Brightness",0.,8.,1.],["Street fog",0.,.05,.001],["Street lamps",0.,2.,.05]]:
		var column:VBoxContainer=lists[lighting.size()]
		var label:=Label.new()
		label.text=field[0]
		label.add_theme_font_override("font",face)
		column.add_child(label)
		var slider:=HSlider.new()
		slider.min_value=field[1]
		slider.max_value=field[2]
		slider.step=field[3]
		slider.value_changed.connect(adjust_light.bind(lighting.size()))
		column.add_child(slider)
		lighting.append(slider)
	game.player.camera.add_child(gallery)
	gallery_button = button(lists[1], "Imported clips  >", face)
	gallery_button.pressed.connect(browse)
	menu.position = columns.position
	menu.add_theme_constant_override("separation", 20)
	back.add_child(menu)
	menu.hide()
	for caption in ["RELOADS", "CRANSH", "HOLD"]:
		var group := VBoxContainer.new()
		group.custom_minimum_size.x = 205
		menu.add_child(group)
		var heading := Label.new()
		heading.text = caption
		heading.add_theme_font_override("font", face)
		group.add_child(heading)
	for i in gallery.CLIPS.size():
		var column := 0 if i<2 else 1
		button(menu.get_child(column), "%02d  %s" % [i+1,gallery.NAMES[i]],face).pressed.connect(watch.bind(i))
	for i in gallery.POSES.size():
		var b := button(menu.get_child(2),gallery.POSES[i],face)
		b.toggle_mode = true
		b.pressed.connect(pick_hold.bind(i))
		pose_buttons.append(b)
	mark_hold()
	button(menu.get_child(0), "Play Talon",face).pressed.connect(play_talon)
	button(menu.get_child(0), "<  Back",face).pressed.connect(show_lab.bind(false))
	lab_button = button(lists[0], "Pistol tests  >", face)
	lab_button.pressed.connect(show_lab.bind(true))
	lab.position = columns.position
	lab.add_theme_constant_override("separation", 20)
	back.add_child(lab)
	for title in ["RELOAD", "SOUND", "PREVIEW"]:
		var col := VBoxContainer.new()
		col.custom_minimum_size.x = 205
		lab.add_child(col)
		var heading := Label.new()
		heading.text = title
		heading.add_theme_font_override("font",face)
		col.add_child(heading)
	var labels := ["Auto", "Full", "Quick", "1   Short", "2   Sharp", "3   Deep", "Camera shake"]
	for i in labels.size():
		var b := button(lab.get_child(i/3), labels[i], face)
		b.toggle_mode = true
		b.pressed.connect(choose.bind(i))
		choices.append(b)
	button(lab.get_child(2),"Play reload",face).pressed.connect(preview)
	button(lab.get_child(2),"Talon reload",face).pressed.connect(preview.bind(Gear.PISTOL))
	button(lab.get_child(2),"Cransh reload",face).pressed.connect(preview.bind(Gear.CRANSH))
	button(lab.get_child(2),"<  Admin",face).pressed.connect(show_lab.bind(false))
	lab.hide()
	var note := Label.new()
	note.text = "F1 / F10 closes"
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
	if gallery.which >= 0:
		if event.physical_keycode in [KEY_F1,KEY_F10,KEY_ESCAPE]:
			browse()
		get_viewport().set_input_as_handled()
		return
	if event.physical_keycode in [KEY_F1,KEY_F10] or (back.visible and event.physical_keycode == KEY_ESCAPE):
		if back.visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()
	elif back.visible:
		get_viewport().set_input_as_handled()


func play_talon() -> void:
	playlist.assign([3,4,0,1])
	watch(2)


func browse() -> void:
	playlist.clear()
	if gallery.which >= 0:
		gallery.finish()
	back.show()
	back.get_child(0).hide()
	lab.hide()
	menu.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func mark_hold() -> void:
	for i in pose_buttons.size():
		pose_buttons[i].set_pressed_no_signal(i==gallery.pose)
		pose_buttons[i].modulate = Color("#82e9c2") if i==gallery.pose else Color.WHITE


func pick_hold(i: int) -> void:
	gallery.pose = i
	game.player.loadout.talon.pose = i
	game.player.loadout.cransh.pose = i
	mark_hold()
	watch(2)


func watch(i: int) -> void:
	back.hide()
	gallery.start(i,game.player.loadout)


func show_lab(active: bool) -> void:
	menu.hide()
	back.get_child(0).visible = not active
	lab.visible = active
	for i in choices.size():
		choices[i].set_pressed_no_signal(i == Gear.style or i == Talon.sound_set+3 or (i == 6 and Gear.shake_enabled))
		choices[i].modulate = Color("#82e9c2") if choices[i].button_pressed else Color.WHITE


func choose(i: int) -> void:
	if i < 3:
		Gear.style = i
	elif i < 6:
		Talon.sound_set = i-3
		game.player.loadout.cransh.sound_set = i-3
		if not gallery.actor: gallery.build()
		gallery.actor.hide()
		gallery.cue(8+Talon.sound_set)
	else:
		Gear.shake_enabled = not Gear.shake_enabled
	show_lab(true)


func preview(slot := 0) -> void:
	var l = game.player.loadout
	l.cancel_reload()
	if not slot: slot = Gear.CRANSH if l.selected==Gear.CRANSH else Gear.PISTOL
	l.select(slot)
	if slot==Gear.CRANSH:
		l.cransh_rounds = 0
	else:
		l.talon_rounds = 0
	l.reserve = 60
	review = true
	close()


func try_knife() -> void:
	var kit = game.player.loadout
	kit.cancel_reload()
	kit.select(Gear.KNIFE)
	review = false
	knife_review = true
	close()


func adjust_light(value:float, index:int) -> void:
	if index==0:
		game.brightness.level=int(value)
		game.brightness.apply(game.station)
	elif game.station.stage==3:
		if index==1:
			for world:WorldEnvironment in game.station.find_children("*","WorldEnvironment",true,false):
				world.environment.fog_density=value
		else:
			game.station.set_street_lights(value)

func open() -> void:
	lighting[0].set_value_no_signal(game.brightness.level)
	for idx in [1,2]: lighting[idx].editable=game.station.stage==3
	if game.station.stage==3:
		for world:WorldEnvironment in game.station.find_children("*","WorldEnvironment",true,false):
			lighting[1].set_value_no_signal(world.environment.fog_density)
		lighting[2].set_value_no_signal(game.station.street_light_level)
	lab_button.visible = game.station.stage == 2 and game.mode == "play"
	gallery_button.visible = lab_button.visible
	knife_button.visible = lab_button.visible
	show_lab(lab_button.visible and lab.visible)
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
	review = false
	show_lab(false)
	back.hide()
	var above: bool = place in ["studio", "street", "police", "grocery", "yard", "ward"]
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
	if place == "studio":
		game.change_level(preload("res://animation_room.gd").new())
		stand(game.station.at(game.station.locations.S), 0.0)
		give()
		return
	if place == "platform":
		stand(game.station.at(Vector2i(9, 15)), -PI * .5)
		return
	if place=="yard" or game.station.stage != 3 or game.station.step == game.station.LEAVING:
		var kit: Dictionary = {"pistol": true, "rounds": 6, "cransh": true, "cransh_rounds": 6, "reserve": 12, "spares": 2, "medkits": 1, "battery": game.player.FULL_CHARGE}
		if place=="yard":
			kit.merge({"pistol":false,"cransh":false,"rounds":0,"cransh_rounds":0,"reserve":0},true)
			game.player.loadout.select(game.player.loadout.KNIFE)
		get_tree().root.set_meta("checkpoint", kit)
		game.enter_town(kit)
	var town: Node3D = game.station
	match place:
		"ward":
			town.crossing.enter_ward(game)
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
	body.loadout.talon_rounds = 6
	body.loadout.has_cransh = true
	body.loadout.cransh_rounds = 6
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
	if gallery.which >= 0 and gallery.tick(_delta):
		if playlist.is_empty():
			browse()
		else:
			gallery.finish()
			watch(playlist.pop_front())
	if knife_review and game.mode == "play" and not game.player.loadout.swapping:
		knife_review = false
		if game.player.loadout.selected == Gear.KNIFE:
			game.player.loadout.play_knife("Original")
	if review and game.mode == "play" and not game.player.loadout.swapping:
		review = false
		game.player.loadout.reload()
	if on.safe:
		game.immunity = 9999.0
	if game.player.flying != on.fly:
		game.player.flying = on.fly
		if not on.fly:
			land_after_flight()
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

# Only F1 flight may finish above a ceiling or inside a wall.
func land_after_flight() -> void:
	var p: CharacterBody3D = game.player
	var collider := p.get_child(0) as CollisionShape3D
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = collider.shape
	query.collision_mask = p.collision_mask
	var origin: Vector2i = game.station.cell_at(p.position)
	for radius in range(5):
		for x in range(-radius,radius+1):
			for z in range(-radius,radius+1):
				if maxi(absi(x),absi(z)) != radius:
					continue
				var cell := origin + Vector2i(x,z)
				if not game.station.walkable(cell):
					continue
				var point: Vector3 = game.station.at(cell)
				for candidate: Vector3 in [Vector3(p.position.x,0,p.position.z),point] if radius==0 else [point]:
					query.transform = Transform3D(Basis.IDENTITY,candidate+collider.position+Vector3.UP*.04)
					if p.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
						p.position = candidate
						p.velocity = Vector3.ZERO
						return
