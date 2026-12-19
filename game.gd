extends Node3D

const Station := preload("res://station.gd")
const Player := preload("res://player.gd")
const Stalker := preload("res://stalker.gd")

var station := Station.new()
var player := Player.new()
var creatures: Array[Stalker] = []
var ambience := AudioStreamPlayer.new()
var steps := AudioStreamPlayer.new()
var mode := "play"
var has_card := false
var powered := false
var gate_open := false
var health := 3
var last_footstep := 0
var interaction_requested := false


func _ready() -> void:
	add_child(station)
	player.position = station.at(station.locations.S)
	player.rotation.y = -PI / 2.0
	add_child(player)
	player.take_hit.connect(on_hit)

	spawn_station_creatures()

	ambience.stream = load("res://assets/station-ambience.ogg")
	ambience.volume_db = -16.0
	if ambience.stream:
		ambience.stream.loop = true
	add_child(ambience)
	steps.stream = load("res://assets/footstep.ogg")
	steps.volume_db = -19.0
	add_child(steps)
	set_mode("play")


func spawn_station_creatures() -> void:
	spawn_creature(station.locations.A, [Vector2i(1, 11), Vector2i(5, 9), Vector2i(7, 11)], 0)
	spawn_creature(station.locations.T, [Vector2i(9, 13), Vector2i(13, 11), Vector2i(17, 7)], 1)
	spawn_creature(
		Vector2i(3, 8), [Vector2i(1, 7), Vector2i(1, 3), Vector2i(5, 5), Vector2i(3, 7), Vector2i(1, 11)],
		Stalker.CEILING_ZOMBIE, PI
	)
	spawn_creature(
		Vector2i(17, 7), [Vector2i(17, 3), Vector2i(13, 1), Vector2i(15, 5), Vector2i(13, 11), Vector2i(12, 13)],
		Stalker.CEILING_ZOMBIE
	)


func enter_annex() -> void:
	for creature in creatures:
		remove_child(creature)
		creature.queue_free()
	creatures.clear()
	remove_child(station)
	station.queue_free()
	station = Station.new()
	station.stage = 2
	add_child(station)
	player.position = station.at(station.locations.S)
	player.rotation.y = -PI * 0.5
	player.camera.rotation = Vector3.ZERO
	player.velocity = Vector3.ZERO
	if player.pocket.raised:
		player.pocket.toggle()
	powered = true
	gate_open = false
	spawn_creature(station.locations.C, [Vector2i(9, 5), Vector2i(7, 5), Vector2i(3, 3)], 1)
	creatures[0].active = true
	creatures[0].show()
	set_mode("play")


func spawn_creature(cell: Vector2i, route: Array[Vector2i], variant: int, facing := 0.0) -> void:
	var creature := Stalker.new()
	creature.station = station
	creature.route = route
	creature.variant = variant
	creature.position = station.at(cell)
	creature.rotation.y = facing
	if variant != Stalker.CEILING_ZOMBIE:
		creature.hide()
	add_child(creature)
	creatures.append(creature)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and mode == "play":
		player.look(event.screen_relative)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if mode == "pause":
			set_mode("play")
		elif mode == "play":
			interaction_requested = true
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_ENTER:
		match mode:
			"pause":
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
		KEY_E:
			player.pocket.toggle()
		KEY_R:
			player.replace_battery()
		KEY_1:
			player.loadout.select(Player.Loadout.KNIFE)
		KEY_2:
			player.loadout.select(Player.Loadout.PISTOL)
		KEY_G:
			player.loadout.reload()


func _physics_process(delta: float) -> void:
	if mode != "play":
		return
	if interaction_requested:
		interaction_requested = false
		if not player.pocket.raised and not interact():
			attack()
	if gate_open and player.position.z < station.at(station.locations.X).z - 1.8:
		if station.stage == 1:
			set_mode("transition")
			enter_annex.call_deferred()
		else:
			set_mode("won")
		return
	for creature in creatures:
		creature.hunt(player, delta)
		if mode != "play":
			return
	var footstep := floori(player.step_phase / PI)
	if footstep != last_footstep:
		last_footstep = footstep
		if steps.stream:
			steps.volume_db = -15.0 if player.sprinting else -22.0
			steps.pitch_scale = 0.90 + float(footstep % 4) * 0.07
			steps.play()


func _process(_delta: float) -> void:
	player.pocket.sync(player.battery / Player.FULL_CHARGE, player.spares, has_card)


func interact() -> bool:
	if station.stage == 1 and not has_card and aiming_at(station.markers.K):
		has_card = true
		station.markers.K.hide()
		wake_creature(0)
		return true
	if station.stage == 1 and not powered and aiming_at(station.markers.B):
		if has_card:
			powered = true
			station.restore_power()
			wake_creature(1)
		return true
	if not gate_open and aiming_at(station.markers.X):
		if powered:
			gate_open = true
			station.open_gate()
		return true
	if station.pistol_pickup and station.pistol_pickup.visible and aiming_at(station.pistol_pickup):
		player.loadout.collect_pistol()
		station.pistol_pickup.hide()
		return true
	for pickup in station.ammo_pickups:
		if pickup.visible and aiming_at(pickup):
			player.loadout.collect_ammo()
			pickup.hide()
			return true
	for pickup in station.batteries:
		if pickup.visible and aiming_at(pickup):
			if player.store_battery():
				pickup.hide()
			return true
	return false


func attack() -> void:
	var damage := player.loadout.attack()
	if damage == 0:
		return
	var eye := player.camera.global_position
	var forward := -player.camera.global_basis.z
	var reach := 2.05 if damage == 1 else 24.0
	var radius := 0.62 if damage == 1 else 0.39
	var target: Stalker
	for creature in creatures:
		if creature.slain or not creature.visible:
			continue
		var point := creature.hit_point()
		var depth := (point - eye).dot(forward)
		if depth <= 0.0 or depth > reach:
			continue
		var aim := eye + forward * depth
		var height_tolerance := 0.55 if creature.active else 0.30
		point.y += clampf(aim.y - point.y, -height_tolerance, height_tolerance)
		if point.distance_to(aim) > radius:
			continue
		var ray := PhysicsRayQueryParameters3D.create(eye, point, 1)
		if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			continue
		target = creature
		reach = depth
	if target:
		target.take_damage(damage)


func aiming_at(marker: Node3D) -> bool:
	var eye := player.camera.global_position
	var offset := marker.global_position - eye
	if offset.length() >= 2.15 or offset.normalized().dot(-player.camera.global_basis.z) < 0.91:
		return false
	var ray := PhysicsRayQueryParameters3D.create(eye, marker.global_position, 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func wake_creature(index: int) -> void:
	var creature := creatures[index]
	creature.active = true
	creature.show()
	creature.scream(1.02 - index * 0.19)


func on_hit() -> void:
	if mode != "play":
		return
	health -= 1
	if health > 0:
		return
	set_mode("dead")
	player.torch.hide()
	var fall := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(player.camera, "position:y", 0.26, 0.42)
	fall.tween_property(player.camera, "rotation:z", 1.12, 0.42)


func set_mode(value: String) -> void:
	mode = value
	player.enabled = mode == "play"
	interaction_requested = false
	if player.enabled and not ambience.playing:
		ambience.play()
	if mode in ["dead", "won"]:
		ambience.stop()
		player.pocket.hide()
		player.loadout.hide()
	ambience.stream_paused = mode == "pause"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if player.enabled else Input.MOUSE_MODE_VISIBLE
	for creature in creatures:
		creature.voice.stream_paused = mode == "pause"
		if mode in ["dead", "won"]:
			creature.voice.stop()
