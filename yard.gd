extends Node3D

# A loading passage behind the police station, turning north.
const Doll := preload("res://doll.gd")
const LONG := 10.4
const WIDE := 6.4
enum {CLOSED, WATCHING, CHASE, DONE}
var guards: Array[Node3D] = []
var idle_time := 0.
var path: Array[Vector3] = []
var wing := preload("res://armory.gd").new()
var climb := -1.
var crawl := 0.
var start_pos: Vector3
var yaw_start: float
var pitch_start: float
var impact_time := 0.
const RUNGS := [preload("res://assets/rung_0.res"), preload("res://assets/rung_1.res")]
var climber := -1
var ascent := 0.
var last_rung := -1
var player_rung := -1
var chase_target: Vector3
var search_time := 0.
var hidden := false
var incoming := [false,false]
var sealed := false
var parents := {}
var last_cell := Vector2i.MAX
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
	add_child(wing)
	wing.position = mouth
	wing.build(town)
	for cell in [Vector2i(0,8),wing.END]:
		path.append(mouth+wing.center(cell))
	path.append(wing.vent+Vector3.BACK*.75)
	for post in wing.POSTS:
		var center := mouth+wing.center(post)
		var side := signi(post.x)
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
		guard.position = center
		guard.rotation.y = -side*PI*.5
		var anim := guard.find_child("AnimationPlayer",true,false) as AnimationPlayer
		anim.get_animation("walk").loop_mode = Animation.LOOP_LINEAR
		anim.play("walk")
		anim.speed_scale = .29
		guards.append(guard)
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
	sealed = true
	if state == CLOSED: state = WATCHING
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


func struck(eye: Vector3, forward: Vector3, reach: float, session: Node) -> bool:
	if climb >= 0.: return false
	var hit := Vector3.ZERO
	for girl in crowd:
		var point := girl.position+Vector3.UP*.94
		var depth := (point-eye).dot(forward)
		if depth <= 0 or depth > reach: continue
		var aim := eye+forward*depth
		point.y += clampf(aim.y-point.y,-.68,.64)
		if point.distance_to(aim)>.32: continue
		if not clear(eye,aim): continue
		reach = depth
		hit = aim
	if hit == Vector3.ZERO: return false
	town.splash(hit,forward)
	if state <= WATCHING:
		game = session
		alert()
	return true

func clear(a: Vector3,b: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,5)).is_empty()

func alert() -> void:
	state = CHASE
	town.game_node.story.say([["Every one of them has her face. Run.",2.8]])
	game.player.stamina = 1.0
	game.player.exhausted = false
	for i in crowd.size():
		var girl := crowd[i]
		girl.rotation = Vector3.ZERO
		cries[i].play()
		var anim := girl.find_child("AnimationPlayer",true,false) as AnimationPlayer
		var clip := "run" if anim.has_animation("run") else "walk"
		anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		anim.play(clip,.09)
		anim.speed_scale = 1.52

func closest_locker(player: Node3D, current: Node3D) -> Node3D:
	if climb>=0. or state!=CHASE: return null
	if current and (current.dragging or current.occupied): return current
	var best: Node3D
	var score := 0.0
	for unit in wing.lockers:
		var p := unit.to_local(player.global_position)
		if absf(p.x)>.98 or p.z>1.85 or p.z< -1.14: continue
		if p.z<-.30 and absf(p.x)<.54: return unit
		if p.z<-.3: continue
		var forward: Vector3 = -player.camera.global_basis.z
		var aim := forward.dot(player.global_position.direction_to(unit.global_position))
		if aim>score:
			score = aim
			best = unit
	return best

func rung(index: int, pitch: float) -> void:
	effect.stream = RUNGS[index%2]
	effect.pitch_scale = pitch
	effect.volume_db = -5.
	effect.unit_size = 5.
	effect.play()

func near_ladder() -> bool:
	return state==CHASE and game.player.position.distance_to(wing.vent)<2.05 and absf(game.player.position.x-wing.vent.x)<1.25

func prompt() -> String:
	if climb >= 0.: return "[W]  Crawl" if climb>=1. else ""
	return "[E]  Climb into vent" if near_ladder() else ""

func interact() -> bool:
	if climb>=0. or not near_ladder(): return false
	climb = 0.
	var player: CharacterBody3D = game.player
	start_pos = player.position
	yaw_start = player.rotation.y
	pitch_start = player.camera.rotation.x
	player.velocity = Vector3.ZERO
	player.sprinting = false
	player.camera.rotation.z = 0.
	player.camera.v_offset = 0.
	player.enabled = false
	player.loadout.hide()
	effect.position = wing.vent+Vector3.UP*1.6
	effect.max_polyphony = 4
	return true

func escape(delta: float) -> void:
	var player: CharacterBody3D = game.player
	player.camera.fov = lerpf(player.camera.fov,77.,minf(delta*8.,1.))
	if climb<1.:
		climb = minf(1.,climb+delta*.84)
		var rise := smoothstep(0.,1.,climb)
		var step := floori(rise*4.)
		if step!=player_rung:
			player_rung = step
			rung(step,1.12+step*.03)
		player.position = start_pos.lerp(wing.vent+Vector3.BACK*.48+Vector3.UP*1.86,rise)
		player.rotation.y = lerp_angle(yaw_start,0.,rise)
		player.camera.rotation.x = lerpf(pitch_start,0.,rise)+.28*sin(PI*rise)
		player.camera.position.y = lerpf(1.57,.62,rise)+.04*sin(PI*6*climb)
		return
	if Input.is_physical_key_pressed(KEY_W):
		crawl += delta*1.22
		player.camera.h_offset = .018*sin(crawl*5.)
		player.position.z = wing.vent.z+.48-crawl
		player.camera.position.y = .62+.032*sin(crawl*9.)
	if crawl>=6.:
		state = DONE
		for cry in cries: cry.stop()
		effect.stop()

# Flood from the player's bay only when crossing a junction. Take a straight
# line whenever there is shoulder clearance, even when doubling back.
func cell(p: Vector3) -> Vector2i:
	var local := p-wing.position
	if local.z>=0: return Vector2i.UP
	return Vector2i(roundi(local.x/4.),floori(-local.z/4.))

func routes(target: Vector2i) -> void:
	if last_cell==target: return
	last_cell = target
	parents.clear()
	parents[target] = target
	var queue := [target]
	while not queue.is_empty():
		var current: Vector2i = queue.pop_front()
		for d in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
			var neighbor: Vector2i = current+d
			if neighbor in parents: continue
			if neighbor!=Vector2i.UP and neighbor not in wing.bays: continue
			parents[neighbor] = current
			queue.append(neighbor)

func steer(p: Vector3,target: Vector3) -> Vector3:
	var across := (target-p).cross(Vector3.UP).normalized()*.25
	for offset in [across,-across,Vector3.ZERO]:
		var shift: Vector3 = Vector3.UP*.88+offset
		if clear(p+shift,target+shift): continue
		var here := cell(p)
		var next: Vector2i = parents.get(here,here)
		if here==Vector2i.UP and absf(p.x-wing.position.x)>1.65: next = here
		var point := wing.position+wing.center(next)
		if not clear(p+shift,point+shift):
			point = wing.position+wing.center(here)
		return point
	return target

# Solve the two bone lengths in model space. The bend vector keeps elbows
# outside the torso and knees towards the wall as the body rises.
func plant(girl: Node3D, chain: Array, target: Vector3, bend: Vector3) -> void:
	var rig := Doll.skeleton(girl)
	var basis_to_model := Doll.inside(girl)
	var points: Array[Vector3] = []
	for bone in chain:
		points.append(basis_to_model*rig.get_bone_global_pose(rig.find_bone(bone)).origin)
	var a := points[0].distance_to(points[1])
	var b := points[1].distance_to(points[2])
	var delta := girl.to_local(target)-points[0]
	var axis := delta.normalized()
	var d := clampf(delta.length(),absf(a-b)+.001,a+b-.001)
	var projection := (a*a+d*d-b*b)/(2.*d)
	var joint := axis*projection+bend.slide(axis).normalized()*sqrt(maxf(0.,a*a-projection*projection))
	Doll.aim(girl,chain[0],chain[1],joint)
	Doll.aim(girl,chain[1],chain[2],axis*d-joint)

func climb_after_player(girl: Node3D,delta: float) -> void:
	if not girl.has_meta("reaching"):
		Doll.pose(girl,"walk",.24)
		girl.set_meta("reaching",true)
	girl.rotation.y = PI
	ascent += delta
	var cycle := minf(6.,ascent/.84)
	var step := floori(cycle)
	var f := cycle-step
	var lift := smoothstep(.16,.88,f)
	var rise := (step+lift)*.1535
	girl.position = wing.vent+Vector3(.026*sin(cycle*PI),rise,.585+.014*cos(cycle*TAU))
	for limb in [["joint14","LeftForeArm","joint12","LeftUpLeg","LeftLeg","joint7",1.],["joint14_2","RightForeArm","joint12_2","RightUpLeg","RightLeg","joint7_2",-1.]]:
		var side: float = limb[6]
		# Alternate diagonal pairs. The opposite hand stays on its rung.
		var first := (step%2==0)==(side>0)
		var base := floorf(step*.5)
		var hand := base+(0. if side>0 else 1.)+(1. if side>0 and step%2==1 else 0.)
		var foot := base+(1. if side>0 else 0.)+(1. if side<0 and step%2==1 else 0.)
		var move := smoothstep(.04,.77,f) if first else 0.
		var grip := wing.vent+Vector3(-side*.213,.878+.307*(hand+move),.386+.067*sin(PI*move))
		if grip.y>wing.vent.y+1.802:
			grip.y=wing.vent.y+1.802
		var knee_lift := 0. if first else lift
		var ankle := wing.vent+Vector3(-side*.14,.101+.307*(foot+knee_lift),.43+.06*sin(PI*knee_lift))
		plant(girl,limb.slice(0,3),grip,Vector3(side,-.4,-.6))
		plant(girl,limb.slice(3,6),ankle,Vector3(side*.72,0,1))
	if last_rung!=step:
		last_rung=step
		rung(step,.8+.07*(step%3))
		if step%3==0: cries[climber].play()

func reach_up(girl: Node3D,i: int) -> void:
	var beat := time*5.2+i*1.7
	if not girl.has_meta("reaching"):
		Doll.pose(girl,"walk",.24)
		girl.set_meta("reaching",true)
	girl.rotation.y = PI
	girl.position.y = .42*maxf(0.,sin(beat))
	for arm in [["joint14","LeftForeArm","joint12",1.],["joint14_2","RightForeArm","joint12_2",-1.]]:
		var swing := sin(beat*arm[3])
		Doll.aim(girl,arm[0],arm[1],Vector3(arm[3]*.28,.8+swing*.54,.64))
		Doll.aim(girl,arm[1],arm[2],Vector3(0,.84,.42+swing*.26))
	if impact_time<=0. and sin(beat)>.85:
		impact_time = .48
		rung(i,.64+float(i)*.05)

func tick(delta: float, session: Node) -> void:
	if session.mode != "play" or state == DONE:
		return
	var you: Vector3 = session.player.position
	var local := you - origin
	if not sealed and local.x > 1.45:
		shut_in(session)
	if state <= WATCHING:
		idle_time += delta
		for i in crowd.size():
			var doll := crowd[i]
			var relative := you - doll.position
			if relative.length()<.86:
				alert()
				session.immunity = 0.
				session.player.blow = session.health
				session.on_hit()
				return
			var yaw := atan2(relative.x, relative.z)
			var rest := PI if i%2 == 0 else 0.
			doll.rotation.y = rest + angle_difference(rest,yaw)*.34
			var breath := idle_time*(1.45+i*.08)+i*1.75
			doll.rotation.z = .014*sin(breath)
			doll.rotation.x = .011*cos(breath*.82)
			Doll.look(doll,angle_difference(doll.rotation.y,yaw),-atan2(.2,maxf(.4,relative.length()))+.027*sin(breath*1.21))
		if state == WATCHING and local.x > 6.4 and local.z < -1.05:
			alert()
		return
	time += delta
	impact_time -= delta
	if climb>=0.:
		escape(delta)
		if state==DONE: return
		you = wing.vent+Vector3.BACK*.66
	if not session.player.concealed:
		chase_target = you
		hidden = false
	else:
		if not hidden:
			hidden = true
			search_time = 0.
			chase_target = wing.position+wing.center(cell(you))
		search_time += delta
		if search_time>1.35:
			chase_target = wing.position+wing.center(wing.POSTS[int(search_time/6.)%2])
		you = chase_target
	routes(cell(you))
	for i in crowd.size()+guards.size():
		var girl := i<crowd.size()
		var actor := crowd[i] if girl else guards[i-crowd.size()]
		var goal := you
		var speed := 4.65+i*.04
		if girl:
			if not cries[i].playing: cries[i].play()
			if climb>=0.:
				if climber<0:
					goal = you
				if climber<0 and actor.position.distance_to(you)<.22:
					climber=i
				if i==climber:
					climb_after_player(actor,delta)
					continue
				if climber>=0:
					goal.x += [-.88,-.44,.44,.88][i]
					goal.z += .5+(i%2)*.43
				if actor.has_meta("reaching") or actor.position.distance_to(goal)<.13:
					reach_up(actor,i)
					continue
		else:
			var j := i-crowd.size()
			if not incoming[j]:
				if not clear(actor.position+Vector3.UP*1.4,you+Vector3.UP*1.4): continue
				incoming[j] = true
				var anim := actor.find_child("AnimationPlayer",true,false) as AnimationPlayer
				if anim.has_animation("run"):
					anim.get_animation("run").loop_mode = Animation.LOOP_LINEAR
					anim.play("run",.12)
					anim.speed_scale = 1.12
				else: anim.speed_scale = 2.2
				var roar := AudioStreamPlayer3D.new()
				actor.add_child(roar)
				roar.position.y = 1.6
				roar.stream = Doll.Stalker.BELLOW
				roar.pitch_scale = .92+j*.09
				roar.unit_size = 7.
				roar.volume_db = -6.
				roar.play()
			speed = 4.4
			if climb>=0.:
				goal.x += -.54 if j==0 else .54
				goal.z += 1.56
				if actor.position.distance_to(goal)<.3:
					actor.rotation.y = PI
					var swing := actor.find_child("AnimationPlayer",true,false) as AnimationPlayer
					var clip := "attack1_l" if j==0 else "attack1_r"
					if swing.has_animation(clip) and swing.current_animation!=clip:
						swing.play(clip,.15)
					continue
		var point := steer(actor.position,goal)
		var direction := point-actor.position
		actor.rotation.y = lerp_angle(actor.rotation.y,atan2(direction.x,direction.z),minf(1,delta*14))
		actor.position = actor.position.move_toward(point,delta*speed)
		if not hidden and climb<0. and actor.position.distance_to(you)<1.03 and clear(actor.position+Vector3.UP,you+Vector3.UP):
			game.immunity = 0
			game.player.blow = game.health
			game.on_hit()
			return
