extends Node3D

# The last scene. The door shuts behind you and she is standing at the gate.
# The caller asked if she was still facing the wall. She has to be.
const Doll := preload("res://doll.gd")
const LONG := 10.4
const WIDE := 6.4
const PATIENCE := 5.0

enum {CLOSED, NEARING, WAITING, TURNING, FREE, DONE}

var town: Node3D
var game: Node
var state := CLOSED
var time := 0.0
var nearer := 0
var origin := Vector3.ZERO
var girl: Node3D
var crowd: Array[Node3D] = []
var gate: Node3D
var clock: Node3D
var lamps: Array[OmniLight3D] = []
var head := Node3D.new()
var voice := AudioStreamPlayer3D.new()
var effect := AudioStreamPlayer3D.new()


# `at` is the middle of the back door. +X leads out to the street gate.
func build(at: Vector3) -> void:
	origin = at
	var brick: Material = town.scanned("dark_brick_wall", Color("#7c716a"), .5)
	var cap: Material = town.scanned("concrete_pavement", Color("#6d6d69"), .8)
	var mid := at + Vector3(LONG * .5, 0, 0)
	town.box(self, mid + Vector3.DOWN * .16, Vector3(LONG, .30, WIDE), town.scanned("cobblestone_floor_04", Color("#6b6c6d"), .35), true)
	for side in [-1, 1]:
		town.box(self, mid + Vector3(0, 1.7, side * WIDE * .5), Vector3(LONG, 3.4, .24), brick, true)
		town.box(self, mid + Vector3(0, 3.43, side * WIDE * .5), Vector3(LONG, .08, .34), cap)
		town.box(self, at + Vector3(.0, 1.7, side * 2.4), Vector3(.26, 3.4, 1.62), brick, true)
		town.box(self, at + Vector3(LONG, 1.7, side * 2.0), Vector3(.24, 3.4, 2.5), brick, true)
		town.box(self, at + Vector3(LONG, 3.43, side * 2.0), Vector3(.34, .08, 2.5), cap)
	town.box(self, at + Vector3(.02, 3.2, 0), Vector3(.28, .5, 3.3), brick)
	town.box(self, at + Vector3(LONG, 3.0, 0), Vector3(.24, .8, 1.6), brick)
	var steel: Material = town.scanned("rusty_metal_04", Color("#6e6a66"), 1.6, false)
	gate = town.invisible(at + Vector3(LONG, 0, 0), Vector3(.01, .01, .01))
	gate.get_child(0).shape.size = Vector3(.12, 2.6, 1.5)
	gate.get_child(0).position.y = 1.3
	for i in 9:
		town.box(gate, Vector3(0, 1.3, -.68 + i * .17), Vector3(.03, 2.56, .03), steel)
	for y in [.12, 1.3, 2.5]:
		town.box(gate, Vector3(0, y, 0), Vector3(.05, .07, 1.5), steel)
	# The lane behind the gate, so there is somewhere to walk to.
	town.box(self, at + Vector3(LONG + 1.25, -.16, 0), Vector3(2.5, .30, 2.2), town.scanned("asphalt_02", Color("#5f6468"), .28), true)
	for side in [-1, 1]:
		town.box(self, at + Vector3(LONG + 1.25, 1.7, side * 1.1), Vector3(2.5, 3.4, .2), brick, true)
	town.box(self, at + Vector3(LONG + 2.5, 1.7, 0), Vector3(.2, 3.4, 2.2), town.material(Color("#040506")), true)
	for bag in [[2.1, -2.6, 0], [2.6, -2.5, 1], [7.9, 2.5, 2]]:
		town.prop(self, "trashbag", at + Vector3(bag[0], 0, bag[1]), 1.0, Color("#666666")).rotation.y = bag[2] * 2.0
	town.prop(self, "metal_trash_can", at + Vector3(1.4, 0, 2.5), .9, Color("#74736e"))
	town.prop(self, "wooden_crate_02", at + Vector3(5.2, 0, -2.6), 1.0, Color("#7d705c")).rotation.y = PI * .5
	town.prop(self, "water_manhole_cover", at + Vector3(5.6, .0, .7), 1.0)
	clock = town.prop(self, "wall_clock", at + Vector3(LONG - .16, 3.0, 0), 1.25, Color("#b5ad98"))
	clock.rotation.y = -PI * .5
	town.set_clock(clock)
	for spot in [[3.0, Color("#a9b6c4"), .9], [LONG - 1.0, Color("#e0b376"), 1.3]]:
		var lamp := OmniLight3D.new()
		lamp.position = at + Vector3(spot[0], 2.9, 0)
		lamp.light_color = spot[1]
		lamp.light_energy = spot[2]
		lamp.set_meta("power", spot[2])
		lamp.omni_range = 6.5
		add_child(lamp)
		lamps.append(lamp)
	for i in 8:
		var other := Doll.make("walk", .1 + i * .13)
		var side := -1.0 if i % 2 else 1.0
		other.position = at + Vector3(2.4 + i * .86, 0, side * 2.55)
		other.rotation.y = 0.0 if side > 0 else PI
		add_child(other)
		other.hide()
		crowd.append(other)
	girl = Doll.make("walk", .2)
	add_child(girl)
	girl.position = at + Vector3(LONG - 1.3, 0, 0)
	girl.rotation.y = -PI * .5
	girl.hide()
	head.position.y = 1.05
	girl.add_child(head)
	for source: AudioStreamPlayer3D in [voice, effect]:
		source.max_distance = 40
		source.unit_size = 6
		source.position = at + Vector3(5, 1.2, 0)
		add_child(source)


func play(source: AudioStreamPlayer3D, clip: String, pitch := 1.0) -> void:
	source.stream = load(town.SOUND + clip)
	source.pitch_scale = pitch
	source.play()


func shut_in(with_game: Node) -> void:
	game = with_game
	state = NEARING
	time = 0
	# Whatever was chasing you is on the other side of the door now.
	for creature in game.creatures:
		creature.voice.stop()
		creature.stop_presence()
		creature.queue_free()
	game.creatures.clear()
	for body in town.back_door.find_children("*", "StaticBody3D", true, false):
		body.collision_layer = 1
	create_tween().tween_property(town.back_door, "rotation:y", 0.0, .16)
	effect.position = origin + Vector3.UP
	play(effect, "door.wav", .8)
	girl.show()
	game.story.say([["Is she still facing the wall?", 3.4]])


# The lamps cut out, and when they come back she is closer.
func step_closer() -> void:
	nearer += 1
	time = 0
	game.wounds.dark = .24
	effect.position = girl.position + Vector3.UP
	play(effect, "grit-%d.wav" % (1 + nearer % 3), .85)
	for i in crowd.size():
		crowd[i].visible = i < nearer * 3
	var you: Vector3 = game.player.global_position
	girl.remove_meta("neck")
	Doll.pose(girl, "walk", nearer * .31)
	if nearer >= 3:
		var ahead: Vector3 = -game.player.camera.global_basis.z
		ahead.y = 0
		var spot := you + ahead.normalized() * 1.25
		spot.x = clampf(spot.x, origin.x + .6, origin.x + LONG - .6)
		spot.z = clampf(spot.z, origin.z - WIDE * .5 + .6, origin.z + WIDE * .5 - .6)
		girl.position = Vector3(spot.x, 0, spot.z)
		Doll.reach(girl)
		state = WAITING
		play(voice, "doll-3.wav", .8)
	else:
		var far := origin + Vector3(LONG - 1.3, 0, 0)
		girl.position = far.lerp(Vector3(you.x, 0, you.z), nearer * .27)
	Doll.look(girl, 0, .1 * nearer)
	var gap: Vector3 = you - girl.position
	girl.rotation.y = atan2(gap.x, gap.z)


func prompt() -> String:
	return "[LMB]  Turn her to the wall" if state == WAITING and close_enough() else ""


func close_enough() -> bool:
	var camera: Camera3D = game.player.camera
	var gap: Vector3 = girl.global_position + Vector3.UP * .9 - camera.global_position
	return gap.length() < 2.4 and gap.normalized().dot(-camera.global_basis.z) > .6


func interact() -> bool:
	if state != WAITING or not close_enough():
		return false
	state = TURNING
	time = 0
	effect.position = girl.position + Vector3.UP
	play(effect, "grit-1.wav", .6)
	Doll.pose(girl, "walk", .2)
	girl.remove_meta("neck")
	Doll.look(girl, 0, .3)
	# Round to the nearer side wall.
	var aim := 0.0 if girl.position.z > origin.z else PI
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(girl, "rotation:y", girl.rotation.y + wrapf(aim - girl.rotation.y, -PI, PI), 1.8)
	return true


# For the first time tonight, a minute goes by.
func strike_minute() -> void:
	for hand: Node3D in clock.find_children("*minute_hand*", "Node3D", true, false):
		create_tween().tween_property(hand, "rotation:z", hand.rotation.z - TAU / 60.0, .12)
	effect.position = clock.position
	play(effect, "switch.wav", .6)
	game.story.say([["02:18.", 3.6]])
	get_tree().create_timer(1.5, false).timeout.connect(func() -> void:
		gate.collision_layer = 0
		create_tween().set_trans(Tween.TRANS_SINE).tween_property(gate, "position:z", gate.position.z + 1.45, 1.1)
		play(effect, "cell-open.wav"))


func tick(delta: float, with_game: Node) -> void:
	var you: Vector3 = with_game.player.global_position
	if state == CLOSED:
		if you.x > origin.x + 1.5:
			shut_in(with_game)
		return
	time += delta
	for lamp in lamps:
		lamp.light_energy = 0.0 if game.wounds.dark > 0 else lamp.get_meta("power") * (.35 if fmod(time, 1.9) < .06 and state < TURNING else 1.0)
	match state:
		NEARING:
			if time > [3.6, 2.8, 2.6][nearer] or (time > .9 and you.distance_to(girl.position) < 3.2):
				step_closer()
		WAITING:
			if time > PATIENCE:
				# Too slow. It hurts, but this is not where you die.
				if game.health > 1:
					game.on_hit()
				play(voice, "doll-2.wav")
				state = NEARING
				nearer = 0
				step_closer()
		TURNING:
			if time > 2.5:
				state = FREE
				strike_minute()
		FREE:
			if girl.visible and you.x > girl.position.x + 1.5 and not game.player.camera.is_position_in_frustum(girl.global_position + Vector3.UP * .8):
				girl.hide()
			if you.x > origin.x + LONG + 1.6:
				state = DONE
