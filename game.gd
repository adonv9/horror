extends Node3D

const Station := preload("res://station.gd")
const Player := preload("res://player.gd")
const Stalker := preload("res://stalker.gd")
const HUD := preload("res://hud.gd")

var station := Station.new()
var player := Player.new()
var hud := HUD.new()
var creatures: Array[Stalker] = []
var ambience := AudioStreamPlayer.new()
var steps := AudioStreamPlayer.new()
var mode := "title"
var has_card := false
var powered := false
var gate_open := false
var health := 3
var notice := ""
var notice_time := 0.0
var last_footstep := 0


func _ready() -> void:
	add_child(station)
	player.position = station.at(station.locations.S)
	player.rotation.y = -PI / 2.0
	add_child(player)
	player.take_hit.connect(on_hit)

	spawn_creature("A", [Vector2i(1, 11), Vector2i(5, 9), Vector2i(7, 11)], 0)
	spawn_creature("T", [Vector2i(9, 13), Vector2i(13, 11), Vector2i(17, 7)], 1)
	var interface := CanvasLayer.new()
	add_child(interface)
	interface.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	ambience.stream = load("res://assets/station-ambience.ogg")
	ambience.volume_db = -16.0
	if ambience.stream:
		ambience.stream.loop = true
	add_child(ambience)
	steps.stream = load("res://assets/footstep.ogg")
	steps.volume_db = -19.0
	add_child(steps)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func spawn_creature(id: String, route: Array[Vector2i], variant: int) -> void:
	var creature := Stalker.new()
	creature.station = station
	creature.route = route
	creature.variant = variant
	creature.position = station.at(station.locations[id])
	creature.hide()
	add_child(creature)
	creatures.append(creature)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and mode == "play":
		player.look(event.screen_relative)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and mode == "title":
		set_mode("play")
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_ENTER:
		match mode:
			"title", "pause":
				set_mode("play")
			"dead", "won":
				get_tree().reload_current_scene()
	if event.physical_keycode == KEY_ESCAPE and mode in ["play", "pause"]:
		set_mode("pause" if mode == "play" else "play")
	if mode != "play":
		return
	match event.physical_keycode:
		KEY_F:
			player.torch_on = not player.torch_on
		KEY_TAB:
			player.map_open = not player.map_open
		KEY_E:
			interact()


func _physics_process(delta: float) -> void:
	if mode != "play":
		return
	var active_danger := false
	for creature in creatures:
		creature.hunt(player, delta)
		active_danger = active_danger or creature.chasing
	hud.danger = active_danger
	if gate_open and player.position.z < station.at(station.locations.X).z - 1.8:
		for creature in creatures:
			creature.voice.stop()
		set_mode("won")
	var footstep := floori(player.step_phase / PI)
	if footstep != last_footstep:
		last_footstep = footstep
		if steps.stream:
			steps.volume_db = -15.0 if player.sprinting else -22.0
			steps.pitch_scale = 0.90 + float(footstep % 4) * 0.07
			steps.play()
	notice_time = maxf(0.0, notice_time - delta)


func _process(_delta: float) -> void:
	hud.mode = mode
	hud.objective = objective()
	hud.prompt = interaction_prompt() if mode == "play" else ""
	hud.message = notice if notice_time > 0.0 else ""
	hud.battery = player.battery / 84.0
	hud.stamina = player.stamina
	hud.injury = player.damage
	hud.map_visible = player.map_open
	hud.flashlight = player.torch_on
	hud.powered = powered
	hud.card = has_card
	hud.cell = station.cell_at(player.position)
	hud.facing = Vector2(-player.basis.z.x, -player.basis.z.z)
	hud.queue_redraw()


func objective() -> String:
	if gate_open:
		return "Get to street level."
	if powered:
		return "Open the north street gate."
	if has_card:
		return "Restore power at the breaker."
	return "Find the maintenance pass."


func interaction_prompt() -> String:
	if not has_card and near_marker("K"):
		return "[E]  Take maintenance pass + battery pack"
	if not powered and near_marker("B"):
		return "[E]  Reset breaker" if has_card else "[E]  Inspect breaker"
	if not gate_open and near_marker("X"):
		return "[E]  Open street gate" if powered else "[E]  Inspect street gate"
	return ""


func interact() -> void:
	if player.map_open:
		return
	if not has_card and near_marker("K"):
		has_card = true
		player.battery = 84.0
		station.markers.K.hide()
		wake_creature(0)
		show_notice("Maintenance pass acquired. Phone charged.")
	elif not powered and near_marker("B"):
		if has_card:
			powered = true
			player.battery = maxf(player.battery, 64.0)
			station.restore_power()
			wake_creature(1)
			show_notice("Street gate online. Phone topped up at the breaker.")
		else:
			show_notice("The breaker cover needs a maintenance pass.")
	elif not gate_open and near_marker("X"):
		if powered:
			gate_open = true
			station.open_gate()
		else:
			show_notice("No power to the street gate.")


func near_marker(id: String) -> bool:
	var marker: Node3D = station.markers[id]
	var offset := marker.position - player.position
	return offset.length() < 2.0 and offset.dot(-player.basis.z) > 0.05


func wake_creature(index: int) -> void:
	var creature := creatures[index]
	creature.active = true
	creature.show()
	creature.scream(1.02 - index * 0.19)


func on_hit() -> void:
	if mode != "play":
		return
	health -= 1
	if health <= 0:
		set_mode("dead")
	else:
		show_notice("Keep moving.")


func show_notice(value: String) -> void:
	notice = value
	notice_time = 3.2


func set_mode(value: String) -> void:
	mode = value
	player.enabled = mode == "play"
	if player.enabled and not ambience.playing:
		ambience.play()
	if mode in ["dead", "won"]:
		ambience.stop()
	ambience.stream_paused = mode == "pause"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if player.enabled else Input.MOUSE_MODE_VISIBLE
	for creature in creatures:
		creature.voice.stream_paused = mode == "pause"
		if mode in ["dead", "won"]:
			creature.voice.stop()
