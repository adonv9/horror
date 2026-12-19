extends Node3D

# The girl from the grocery note. "She has not moved, but she is closer."
# Out in the street she only moves while nobody is looking at her.
const Doll := preload("res://doll.gd")
const SPEED := 3.3
const REACH := 1.25

var game: Node
var station: Node3D
var model: Node3D
var steps := AudioStreamPlayer3D.new()
var voice := AudioStreamPlayer3D.new()
var rest := 9.0
var stride := 0.0
var moved := 0.0
var warned := false
var out := false
var health := 3
var dead := false


func _ready() -> void:
	model = Doll.make("walk", .2)
	add_child(model)
	var glow := OmniLight3D.new()
	glow.position = Vector3(.35, 1.6, .75)
	glow.light_color = Color("#a9b6c4")
	glow.light_energy = .8
	glow.omni_range = 2.0
	add_child(glow)
	for source: AudioStreamPlayer3D in [steps, voice]:
		source.max_distance = 24
		source.unit_size = 4
		source.position.y = 1.0
		add_child(source)
	steps.volume_db = -4
	hide()


func outdoors(cell: Vector2i) -> bool:
	return station.walkable(cell) and not station.indoors(cell)


func seen_at(spot: Vector3) -> bool:
	var camera: Camera3D = game.player.camera
	var eye := camera.global_position
	var across := camera.global_basis.x * .32
	for point: Vector3 in [spot + Vector3.UP * 1.25, spot + Vector3.UP * .75, spot + Vector3.UP * .2, spot + Vector3.UP + across, spot + Vector3.UP - across]:
		if not camera.is_position_in_frustum(point):
			continue
		var ray := PhysicsRayQueryParameters3D.create(eye, point, 1)
		if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			return true
	return false


# Somewhere ahead of you, but out of sight for now.
func appear() -> void:
	var player: Node3D = game.player
	var ahead: Vector3 = -player.camera.global_basis.z
	var best := -INF
	var spot := Vector3.ZERO
	for z in station.lanes.size():
		for x in station.lanes[z].length():
			var cell := Vector2i(x, z)
			if not outdoors(cell) or station.taken.has(cell):
				continue
			var place: Vector3 = station.at(cell)
			var gap := place - player.global_position
			if gap.length() < 11 or gap.length() > 24 or seen_at(place):
				continue
			var score := gap.normalized().dot(ahead) * 4 - absf(gap.length() - 15) * .12 + randf()
			if score > best:
				best = score
				spot = place
	if best == -INF:
		rest = 1.0
		return
	position = spot
	out = true
	warned = false
	moved = 9
	face()
	show()


func vanish(wait: float) -> void:
	out = false
	rest = wait
	hide()


func face() -> void:
	var gap: Vector3 = game.player.global_position - global_position
	rotation.y = atan2(gap.x, gap.z)


# A cut sends her off into the dark, to try again. Three cuts or one shot kill her.
func struck(eye: Vector3, forward: Vector3, damage: int) -> bool:
	if not out or dead:
		return false
	var reach := 2.05 if damage == 1 else 24.0
	var depth := (global_position + Vector3.UP * .9 - eye).dot(forward)
	var aim := eye + forward * depth
	if depth <= 0 or depth > reach or Vector2(aim.x - global_position.x, aim.z - global_position.z).length() > .5 or aim.y - global_position.y > 1.6:
		return false
	var ray := PhysicsRayQueryParameters3D.create(eye, aim, 1)
	if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		return false
	health -= damage
	station.splash(global_position + Vector3.UP * .9, forward)
	voice.stream = [preload("res://assets/real/sound/doll-hurt-1.wav"), preload("res://assets/real/sound/doll-hurt-3.wav")].pick_random()
	if health <= 0:
		dead = true
		voice.stream = preload("res://assets/real/sound/doll-1.wav")
		voice.pitch_scale = .8
		voice.play()
		Doll.pose(model, "walk", .2)
		var fall := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fall.tween_property(model, "rotation:x", -1.5, .52)
		fall.parallel().tween_property(model, "position:y", .12, .52)
		return true
	voice.pitch_scale = 1.0
	voice.play()
	game.wounds.dark = .20
	vanish(randf_range(9, 15))
	return true


func laugh() -> void:
	voice.stream = preload("res://assets/real/sound/giggle.wav")
	voice.pitch_scale = randf_range(.94, 1.04)
	voice.play()


func tick(delta: float) -> void:
	if not game or dead or game.mode != "play":
		return
	var player: Node3D = game.player
	var here: Vector2i = station.cell_at(player.global_position)
	if not out:
		rest -= delta
		if rest <= 0 and outdoors(here):
			appear()
		return
	var gap: Vector3 = player.global_position - global_position
	gap.y = 0
	if seen_at(global_position):
		return
	# She does not follow you through a door.
	if not outdoors(here):
		if gap.length() > 5:
			vanish(6)
		return
	if gap.length() > 34:
		vanish(1)
		return
	var cell: Vector2i = station.cell_at(global_position)
	var goal: Vector3 = player.global_position if gap.length() < 3.4 else station.at(station.next_cell(cell, here))
	var way := goal - global_position
	way.y = 0
	var pace := minf(SPEED * delta, way.length())
	global_position += way.normalized() * pace
	moved += pace
	stride += pace
	face()
	if stride > 1.5:
		stride = 0
		steps.stream = [preload("res://assets/real/sound/grit-1.wav"), preload("res://assets/real/sound/grit-3.wav")].pick_random()
		steps.pitch_scale = randf_range(.8, 1.0)
		steps.play()
	if moved > .8:
		moved = 0
		model.remove_meta("neck")
		Doll.pose(model, "walk", randf_range(0, 1.2))
		if gap.length() < 5.5:
			Doll.reach(model)
		Doll.look(model, 0, randf_range(-.1, .3))
	if gap.length() < 7 and not warned:
		warned = true
		laugh()
	if gap.length() < REACH:
		game.on_hit()
		voice.stream = preload("res://assets/real/sound/doll-2.wav")
		voice.play()
		game.wounds.dark = .14
		vanish(randf_range(22, 32))
