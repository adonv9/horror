extends Node3D

# A loading passage behind the police station, turning north.
const Doll := preload("res://doll.gd")
const LONG := 10.4
const WIDE := 6.4
enum {CLOSED, WATCHING, CHASE, DONE}
var guards: Array[Node3D] = []
var idle_time := 0.
var path: Array[Vector3] = []
var next := [0,0,0,0]
var cries: Array[AudioStreamPlayer3D] = []
var town: Node3D
var game: Node
var state := CLOSED
var time := 0.0
var origin := Vector3.ZERO
var crowd: Array[Node3D] = []
var gate: Node3D
var clock: Node3D
var lamps: Array[OmniLight3D] = []
var effect := AudioStreamPlayer3D.new()


# `at` is the middle of the back door. +X leads out to the street gate.
func build(at: Vector3) -> void:
	origin = at
	var brick: Material = town.scanned("dark_brick_wall", Color("#7c716a"), .5)
	var cap: Material = town.scanned("concrete_pavement", Color("#6d6d69"), .8)
	var mid := at + Vector3(LONG * .5, 0, 0)
	town.box(self, mid + Vector3.DOWN * .16, Vector3(LONG, .30, WIDE), town.scanned("cobblestone_floor_04", Color("#6b6c6d"), .35), true)
	for side in [-1, 1]:
		var length_here := LONG if side > 0 else 6.4
		var wall := at + Vector3(length_here*.5,1.7,side*WIDE*.5)
		town.box(self, wall, Vector3(length_here,3.4,.24), brick, true)
		town.box(self, wall + Vector3.UP*1.73, Vector3(length_here,.08,.34), cap)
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
	town.box(self,mid + Vector3.UP*3.54,Vector3(LONG+.2,.14,WIDE+.2),cap)
	for x in [1.4,5.2,9.0]:
		town.box(self,at + Vector3(x,3.32,0),Vector3(.16,.3,WIDE),steel)
	var mouth := at + Vector3(8.4,0,-3.2)
	path.append(mouth + Vector3.BACK*.6)
	var middle := mouth + Vector3.FORWARD*15
	town.box(self, middle + Vector3.DOWN*.16, Vector3(4,.3,30), cap, true)
	town.box(self, middle + Vector3.UP*3.1, Vector3(4.3,.24,30), cap)
	# Two side lanes end in occupied loading bays. The right branch is beyond
	# the edge of the playable city, clear of the street above the station.
	for side in [-1,1]:
		var fork := 8. if side < 0 else 20.
		var center := mouth + Vector3(5.*side,0,-fork)
		for segment in [[0.,fork-1.6],[fork+1.6,30.]]:
			var wall := mouth + Vector3(2*side,1.5,-(segment[0]+segment[1])*.5)
			town.box(self,wall,Vector3(.24,3.1,segment[1]-segment[0]),brick,true)
		town.box(self,middle + Vector3(1.81*side,2.65,0),Vector3(.14,.14,30),steel)
		town.box(self,center+Vector3.DOWN*.16,Vector3(6,.30,3.2),cap,true)
		town.box(self,center+Vector3.UP*3.1,Vector3(6,.24,3.4),cap)
		for edge in [-1,1]:
			town.box(self,center+Vector3(0,1.5,edge*1.6),Vector3(6,3,.24),brick,true)
		town.box(self,center+Vector3(side*3,1.5,0),Vector3(.24,3,3.2),steel,true)
		var guard := (preload("res://assets/the-watcher.glb") as PackedScene).instantiate() as Node3D
		add_child(guard)
		for surface: MeshInstance3D in guard.find_children("*","MeshInstance3D",true,false):
			var finish := surface.get_active_material(0) as StandardMaterial3D
			if finish:
				var skin := finish.duplicate() as StandardMaterial3D
				skin.roughness = .87
				skin.metallic = 0.
				skin.metallic_specular = .15
				skin.albedo_color *= Color("#797271")
				surface.material_override = skin
		guard.position = center-Vector3.RIGHT*side*1.36
		guard.rotation.y = -side*PI*.5
		var anim := guard.find_child("AnimationPlayer",true,false) as AnimationPlayer
		anim.get_animation("walk").loop_mode = Animation.LOOP_LINEAR
		anim.play("walk")
		anim.speed_scale = .29
		guards.append(guard)
		var warning := OmniLight3D.new()
		warning.position = center + Vector3(-side*2.,1.72,.52)
		warning.light_color = Color("#d64932")
		warning.light_energy = .56
		warning.light_specular = .04
		warning.omni_range = 4.4
		add_child(warning)
	for i in 6:
		var bay := mouth + Vector3.FORWARD*(i*5.0)
		town.box(self, bay + Vector3.UP*2.88, Vector3(3.8,.22,.21), steel)
		var beacon := OmniLight3D.new()
		beacon.position = bay + Vector3(0,2.45,.65)
		beacon.light_color = Color("#98bab8") if i%2 else Color("#ff9062")
		beacon.light_energy = 1.65
		beacon.omni_range = 6.6
		beacon.shadow_enabled = i in [1,3,5]
		beacon.light_specular = .13
		beacon.distance_fade_enabled = true
		beacon.distance_fade_begin = 20.
		beacon.distance_fade_shadow = 12.
		beacon.distance_fade_length = 4.
		add_child(beacon)
		town.box(self,bay + Vector3(0,2.745,0),Vector3(.88,.065,.09),town.glow(beacon.light_color))
	var cart := (preload("res://assets/market_cart.glb") as PackedScene).instantiate() as Node3D
	add_child(cart)
	cart.position = mouth + Vector3(-.57,-.011,-4.65)
	cart.rotation.y = 1.02
	town.invisible(cart.position+Vector3.UP*.5,Vector3(.61,.99,1.1)).rotation.y = cart.rotation.y
	var car := mouth + Vector3(.81,-.01,-13.6)
	town.street_car(car,-.04,1)
	town.invisible(car + Vector3.UP*.7,Vector3(1.84,1.4,4.52)).rotation.y = -.04
	for offset in [Vector3(-1.32,0,-23),Vector3(-.54,0,-23.48)]:
		var bin: Node3D = town.prop(self,"metal_trash_can",mouth+offset,.95,Color("#80776b"))
		var bounds := AABB()
		for piece: MeshInstance3D in bin.find_children("*","MeshInstance3D",true,false):
			var part := piece.global_transform * piece.get_aabb()
			bounds = part if not bounds.size else bounds.merge(part)
		if bounds.size:
			var shift: Vector3 = mouth+offset-bounds.get_center()
			shift.y = -.01-bounds.position.y
			bin.position += shift
			town.invisible(bounds.get_center()+shift,bounds.size)
	town.prop(self,"trashbag",mouth+Vector3(-1.28,-.01,-24.),.8,Color("#58595d"))
	for lane in [[.84,3.5],[.84,5.7],[-.98,10.6],[-.98,16.55],[.87,21.9],[.87,24.6]]:
		path.append(mouth + Vector3(lane[0],0,-lane[1]))
	var exit := mouth + Vector3.FORWARD*30
	town.box(self,exit + Vector3.UP*1.48,Vector3(4,3,.18),steel,true)
	town.box(self,exit + Vector3.UP*1.32,Vector3(1.62,2.67,.2),town.glow(Color("#94b5af")))
	path.append(exit + Vector3.BACK*.62)
	add_child(effect)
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
		town.box(self,lamp.position+Vector3.UP*.43,Vector3(.09,.28,.09),steel)
		town.box(self,lamp.position+Vector3.UP*.23,Vector3(.4,.13,.22),town.glow(lamp.light_color))
	for i in 4:
		var other := Doll.make("walk", .1 + i*.12)
		var side := -1.0 if i%2 else 1.0
		other.position = at + Vector3(3.25 if i<2 else 5.85, 0, side*2.07)
		other.rotation.y = PI if side > 0 else 0.
		add_child(other)
		crowd.append(other)
		var cry := AudioStreamPlayer3D.new()
		cry.position.y = 1.23
		cry.stream = Doll.Stalker.SHRIEKS[i%3]
		cry.pitch_scale = .87+i*.09
		cry.unit_size = 5
		cry.max_db = -11
		other.add_child(cry)
		cries.append(cry)


func play(source: AudioStreamPlayer3D, clip: String, pitch := 1.0) -> void:
	source.stream = load(town.SOUND + clip)
	source.pitch_scale = pitch
	source.play()


func shut_in(with_game: Node) -> void:
	game = with_game
	state = WATCHING
	time = 0
	# Whatever was chasing you is on the other side of the door now.
	for creature in game.creatures:
		creature.voice.stop()
		creature.stop_presence()
		creature.queue_free()
	game.creatures.clear()
	game.nursery.baby = null
	game.nursery.rest = INF
	for body in town.back_door.find_children("*", "StaticBody3D", true, false):
		body.collision_layer = 1
	create_tween().tween_property(town.back_door, "rotation:y", 0.0, .16)
	effect.position = origin + Vector3.UP
	play(effect, "door.wav", .8)


func prompt() -> String:
	return ""

func interact() -> bool:
	return false

func tick(delta: float, session: Node) -> void:
	if session.mode != "play" or state == DONE:
		return
	var you: Vector3 = session.player.position
	var local := you - origin
	if state == CLOSED and local.x > 1.45:
		shut_in(session)
	if state <= WATCHING:
		idle_time += delta
		for i in crowd.size():
			var doll := crowd[i]
			var relative := you - doll.position
			var yaw := atan2(relative.x, relative.z)
			var rest := PI if i%2 == 0 else 0.
			doll.rotation.y = rest + angle_difference(rest,yaw)*.34
			var breath := idle_time*(1.45+i*.08)+i*1.75
			doll.rotation.z = .014*sin(breath)
			doll.rotation.x = .011*cos(breath*.82)
			Doll.look(doll,angle_difference(doll.rotation.y,yaw),-atan2(.2,maxf(.4,relative.length()))+.027*sin(breath*1.21))
		if state == WATCHING and local.x > 6.4 and local.z < -1.05:
			state = CHASE
			session.story.say([["Every one of them has her face. Run.",2.8]])
			game.player.stamina = 1.0
			game.player.exhausted = false
			for i in crowd.size():
				crowd[i].rotation.x = 0.
				crowd[i].rotation.z = 0.
				cries[i].play()
				var anim := crowd[i].find_child("AnimationPlayer",true,false) as AnimationPlayer
				var clip := "run" if anim.has_animation("run") else "walk"
				anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
				anim.play(clip,.09)
				anim.speed_scale = 1.52
		return
	if local.z < -31.9 and absf(local.x-8.4) < 1.0:
		state = DONE
		return
	time += delta
	for guard in guards:
		if absf(you.z-guard.position.z) < 1.6:
			var end := origin.x+8.4+signf(guard.position.x-origin.x-8.4)*2.22
			guard.position.x = move_toward(guard.position.x,end,delta*3.4)
			if guard.position.distance_to(you)<1.02 or (absf(local.x-8.4)>2.7 and absf(you.z-guard.position.z)<1.25):
				game.immunity = 0
				game.player.blow = game.health
				game.on_hit()
				return
	for i in crowd.size():
		var doll := crowd[i]
		var point := path[next[i]] + Vector3.RIGHT*(i-1.5)*.16
		var direction := point - doll.position
		doll.rotation.y = lerp_angle(doll.rotation.y,atan2(direction.x,direction.z),minf(1,delta*14))
		if time > .36 + .09*i:
			doll.position = doll.position.move_toward(point,delta*(5.32+i*.055))
			if doll.position.distance_to(point) < .045 and next[i] < path.size()-1:
				next[i] += 1
		if not cries[i].playing:
			cries[i].play()
		if doll.position.distance_to(you) < 1.06:
			game.immunity = 0
			game.player.blow = game.health
			game.on_hit()
			return
