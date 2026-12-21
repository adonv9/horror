extends Node3D
const Station = preload("res://station.gd")
const CELL := Vector2i(3,7)
var number := 0
var hinge := Node3D.new()
var sound := AudioStreamPlayer3D.new()
var dragging := false
var angle := 0.0
var hidden := false
var forced := false
var occupied := false
var searches := {}
var opener: Node3D
var wait := 0.0
var grip := false

func _ready() -> void:
	var steel := Station.scanned("green_metal_rust",Color("#8d7d78"),.85,false)
	var rim := Station.scanned("green_metal_rust",Color("#4b504c"),1.3,false)
	var iron := Station.material(Color("#292f30"))
	iron.metallic = .28
	if number:
		steel = Station.worn(Color("#52625f"))
		rim = Station.worn(Color("#303a3b"))
	for side in [-.59,.59]:
		Station.box(self,Vector3(side,1.12,-.57),Vector3(.06,2.24,1.17),steel,true)
	Station.box(self,Vector3(0,1.12,-1.14),Vector3(1.2,2.24,.05),rim,true)
	Station.box(self,Vector3(0,2.22,-.57),Vector3(1.24,.06,1.18),steel,true)
	hinge.position.x = -.56
	add_child(hinge)
	# Separate slats leave real viewing gaps. A single invisible box covers the door.
	for panel in [[.72,1.44],[1.99,.43]]:
		Station.box(hinge,Vector3(.56,panel[0],0),Vector3(1.11,panel[1],.044),steel)
	for x in [.12,1.0]:
		Station.box(hinge,Vector3(x,1.61,0),Vector3(.24,.35,.044),steel)
	for i in 6:
		Station.box(hinge,Vector3(.56,1.465+i*.057,0),Vector3(.65,.032,.055),rim).rotation.x = -.28
	for z in [-.06,.06]:
		if number:
			var pull := MeshInstance3D.new()
			var tube := CylinderMesh.new()
			tube.top_radius=.014
			tube.bottom_radius=.014
			tube.height=.21
			tube.radial_segments=12
			pull.mesh=tube
			pull.material_override=Station.worn(Color("#777d79"))
			pull.position=Vector3(.946,1.08,z*1.35)
			hinge.add_child(pull)
			for h in [.986,1.174]:
				Station.box(hinge,Vector3(.946,h,z),Vector3(.026,.026,.057),iron)
		else:
			Station.box(hinge,Vector3(.946,1.08,z),Vector3(.042,.29,.061),iron)
		Station.box(hinge,Vector3(.946,1.08,z*.45),Vector3(.094,.38,.025),rim)
	for y in [.18,1.05,2.05]:
		Station.box(hinge,Vector3(.01,y,.03),Vector3(.052,.15,.06),iron)
	for x in [.034,1.084]:
		Station.box(hinge,Vector3(x,1.1,.025),Vector3(.022,2.18,.012),rim)
		for y in [.06,.43,1.34,2.14]:
			Station.box(hinge,Vector3(x,y,.035),Vector3(.018,.018,.009),iron)
	# Pressed ribs and a raised lower panel catch the torch like folded sheet steel.
	for side in [-1,1]:
		for face in [[.25,1.16],[.40,1.30]]:
			var edge := Station.box(hinge,Vector3(.56+side*face[0],.74,side*0+.026),Vector3(.016,face[1],.016),steel)
			edge.rotation.y = PI*.25
	for face in [[.50,.58],[.80,.65]]:
		for end in [-1,1]:
			var edge := Station.box(hinge,Vector3(.56,.74+end*face[1],.026),Vector3(face[0],.016,.016),steel)
			edge.rotation.x = PI*.25
	for y in [.30,.36,.42]:
		Station.box(hinge,Vector3(.56,y,.026),Vector3(.30,.014,.02),rim).rotation.x = .5
	Station.box(self,Vector3(0,2.262,-.57),Vector3(1.30,.028,1.24),rim)
	Station.box(self,Vector3(0,.03,-.57),Vector3(1.26,.06,1.20),rim)
	Station.box(hinge,Vector3(.56,1.94,.027),Vector3(.31,.106,.012),iron)
	var tag := Label3D.new()
	tag.text = "PD   /   %03d"%number if number else "LS   /   017"
	tag.font = preload("res://assets/real/font/BarlowCondensed-SemiBold.ttf")
	tag.font_size = 40
	tag.pixel_size = .00135
	tag.modulate = Color("#c6c2ab") if number else Color("#707973")
	tag.outline_size = 0
	tag.position = Vector3(.56,1.94,.035)
	hinge.add_child(tag)
	var body := StaticBody3D.new()
	body.collision_layer = 4
	hinge.add_child(body)
	var shape := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = Vector3(1.11,2.2,.045)
	shape.shape = bounds
	shape.position = Vector3(.56,1.1,0)
	body.add_child(shape)
	add_child(sound)
	sound.position.y = 1.1
	sound.max_distance = 9
	sound.volume_db = -10

# Keep the axis fixed throughout each drag, even when the handle crosses the lens.
var drag_sign := -1.0

func open_sign(camera: Camera3D) -> float:
	var screen_right := camera.global_basis.x
	var alignment := screen_right.dot(global_basis.x)
	if absf(alignment) < .24:
		return 1.0 if occupied else -1.0
	return -signf(alignment)

func move_door(value: float, player: Node3D) -> void:
	var next := clampf(value,0,1.68)
	if is_equal_approx(angle,next):
		return
	# Sweep in small increments so fast mouse motion cannot pass through the player.
	var p := hinge.to_local(player.global_position)
	p = p.rotated(Vector3.UP,-angle)
	var steps := ceili(absf(next-angle)/.035)
	var start := angle
	for i in range(1,steps+1):
		var a := lerpf(start,next,float(i)/steps)
		var q := p.rotated(Vector3.UP,a)
		if Vector2(q.x-clampf(q.x,0,1.11),q.z).length() < .32:
			break
		angle = a
	hinge.rotation.y = -angle
	if angle == start:
		return
	if angle == 0 or angle >= 1.68 or not sound.playing:
		sound.stream = preload("res://assets/real/sound/locker-shut.wav") if angle == 0 or angle >= 1.68 else preload("res://assets/real/sound/locker-move.wav")
		sound.play()

func update(player: Node3D, enemies: Array, delta: float) -> void:
	var p := to_local(player.global_position)
	var inside := absf(p.x)<.54 and p.z < -.30 and p.z > -1.14
	var front := p.z >= -.3 and p.z < 1.85 and absf(p.x)<1.17
	var facing: Vector3 = -player.camera.global_basis.z
	grip = not forced and (inside or (front and facing.dot((global_position+Vector3.UP*1.35-player.camera.global_position).normalized())>.45))
	if not grip and not inside and not front:
		dragging = false
	if not inside:
		occupied = false
		hidden = false
		forced = false
		searches.clear()
		opener = null
		return
	if not occupied:
		occupied = true
		wait = 2.3
		var nearest := INF
		for c in enemies:
			if c.slain or not c.chasing:
				continue
			var distance := global_position.distance_to(c.global_position)
			if distance < nearest:
				nearest = distance
				opener = c
		# One coin toss for the whole hiding attempt, even under group pursuit.
		if randf() >= .5:
			opener = null
		for c in enemies:
			if c.chasing and not c.slain:
				searches[c] = c == opener
				c.waypoint = c.station.cell_at(c.position)
				c.chasing = false
				c.chase_time = 0
				c.suspicion = 0
				c.voice.stop()
	hidden = angle < .12
	wait -= delta
	if not hidden and wait < 0 and not forced:
		reveal()
	if forced:
		move_door(angle+delta*2.7,player)
		if angle >= 1.48:
			forced = false
			reveal()

func reveal() -> void:
	for c in searches:
		if not c.slain:
			c.chasing = false
			c.chase_time = 0
			c.suspicion = 0
	searches.clear()
	opener = null

func handle(c, delta: float) -> bool:
	if c.slain or not occupied or (not hidden and searches.is_empty()):
		return false
	if not searches.has(c):
		if not hidden:
			return false
		if c.position.distance_to(position) > 8:
			return false
		if not c.active and c.variant != 2:
			return true
		if not c.visible:
			return true
		searches[c] = false
		c.waypoint = c.station.cell_at(c.position)
	c.chasing = false
	c.chase_time = 0
	c.suspicion = 0
	var inspect: bool = searches[c]
	var current: Vector2i = c.station.cell_at(c.position)
	var goal := CELL if inspect else (Vector2i(1,5) if c.position.x < position.x else Vector2i(5,9))
	var destination: Vector3 = c.station.at(c.waypoint)
	if c.position.distance_to(destination)<.19:
		c.waypoint = c.station.next_cell(current,goal)
		destination = c.station.at(c.waypoint)
	if current == CELL and inspect:
		destination = global_position+Vector3(0,0,.92)
	var d: Vector3 = destination-c.position
	d.y = 0
	if not c.active and c.variant == 2:
		c.drop_elapsed = maxf(0,c.drop_elapsed)
		c.fall_from_ceiling(delta)
		return true
	c.shell.rotation = Vector3(.12,0,.05)
	c.shell.position = Vector3.ZERO
	if c.animation and c.animation.has_animation("walk"):
		if c.animation.current_animation != "walk":
			c.animation.play("walk",.22)
		c.animation.speed_scale = .52 if d.length()>.16 else .02
	if d.length()>.16:
		c.rotation.y = lerp_angle(c.rotation.y,atan2(d.x,d.z),minf(1,delta*5))
		c.velocity = d.normalized()*.93 + Vector3.DOWN*4
		c.move_and_slide()
		c.update_presence(get_parent().player,delta)
	elif inspect:
		c.rotation.y = lerp_angle(c.rotation.y,PI,minf(1,delta*6))
		if wait <= 0 and hidden:
			forced = true
			dragging = false
	return true
