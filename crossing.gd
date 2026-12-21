extends Node3D

# Shared mesh library, imported from PolyNeast's Blender groups.
const BLOCKS := preload("res://blocks.scn")
const ENEMY := preload("res://decraniated.gd")
const SPAN := preload("res://span.scn")
const START := Vector3(0,0,-80)
const LENGTH := 96.0
const QUAY := START + Vector3.FORWARD * LENGTH
const HOSPITAL := QUAY + Vector3(0,0,-74.5)
const City := preload("res://city.gd")
var details := City.new()
var templates := {}
var town: Node3D
var arrived := false
var entered := false
var lift_ready := false
var ward: Node3D

func enter_ward(game: Node) -> void:
	arrived = true
	town.step = town.LEAVING
	ward = preload("res://isolation.gd").new()
	add_child(ward)
	ward.start(game)

var read_register := false
var ward_keys: Node3D
var has_keys := false
var observation := Node3D.new()
var ward_light := OmniLight3D.new()
var ward_sound := AudioStreamPlayer3D.new()
var signal_time := 0.
var heard := 0
var decoy := true
var answer_time := 0.
var crossed := false
var last_call := false

func setup(owner_town: Node3D) -> void:
	town = owner_town
	City.skyline(town,Vector3(45,0,33),72.,443)
	var pack := BLOCKS.instantiate()
	for child: MeshInstance3D in pack.get_children():
		child.mesh = child.mesh.duplicate()
		var key := child.name.get_slice("_",1).to_int() if child.name.begins_with("Building_") else 0
		# Preserve the pack's furniture, glass and signage. Give masonry and
		# structural materials the same scanned relief as the subway walls.
		for i in child.mesh.get_surface_count():
			var original: StandardMaterial3D = child.mesh.surface_get_material(i)
			var finish: Material
			match original.resource_name:
				"Plaster_Old","Wall_Interior","Paint_White": finish=town.scanned("painted_plaster_wall",Color("#908779"),.38)
				"Metal_Rusty","Metal_Galvanised": finish=town.scanned("rusty_metal_04",Color("#796b57"),.5)
				"Wood_Dark","Wood_Floor": finish=town.scanned("dark_wooden_planks",Color("#71614e"),.6)
				"Concrete_Dirty": finish=town.scanned("concrete_pavement",Color("#989087"),.53)
				"Brick_Dark","Brick_Red","Stone_Blocks","Roof_Shingle":
					finish=town.weathered_finish(original,"concrete_pavement",.71,Color("#cac3ba"),.82)
				"Floor_Tile": finish=town.scanned("worn_tile_floor",Color("#888278"),.5)
				_:
					finish=original.duplicate()
					finish.roughness=maxf(original.roughness,.68)
					if original.emission_enabled:
						finish.emission_enabled=false
						finish.albedo_color=Color("#10171c")
			child.mesh.surface_set_material(i,finish)
		templates[key if key else str(child.name)] = child.mesh
	pack.free()
	# Retain the playable police and grocery interiors and the uphill plaza.
	row(Vector3(19.2,0,65.6),PI,[1,"Mini_Mart",3],35.2)
	row(Vector3(67.2,0,65.6),PI,[7,4,"Hotel",2],41.6)
	row(Vector3(1.6,0,44.8),PI*.5,[6,3],22.4)
	row(Vector3(88,0,44.8),-PI*.5,[8,4],22.4)
	details.finish(town)

func row(center: Vector3, yaw: float, ids: Array, span: float) -> void:
	var direction := Basis(Vector3.UP,yaw)
	var width := span/ids.size()
	for i in ids.size():
		var item := MeshInstance3D.new()
		item.mesh = templates[ids[i]]
		var size := item.mesh.get_aabb().size
		item.position = center+direction.x*((i+.5)*width-span*.5)
		item.rotation.y = yaw
		item.scale.x = (width-.03)/size.x
		item.layers |= 4
		item.visibility_range_end = 145.
		add_child(item)
		item.gi_mode=GeometryInstance3D.GI_MODE_STATIC
		open_lobby(item,ids[i])

func open_lobby(item: MeshInstance3D, kind: Variant) -> void:
	item.set_meta("building",str(kind))
	# Sink the raised foundation to pavement level. Keep the actual imported
	# door opening and collision against its interior walls and furniture.
	item.position.y = -.308
	# The pavement is already solid. Exclude the overlapping foundation
	# and bevel slivers from the doorway collision.
	var faces := item.mesh.get_faces()
	var walls := PackedVector3Array()
	for i in range(0,faces.size(),3):
		var a := faces[i]
		var b := faces[i+1]
		var c := faces[i+2]
		if maxf(a.y,maxf(b.y,c.y)) < .39 or minf(a.y,minf(b.y,c.y)) > 3.65: continue
		if (b-a).cross(c-a).length_squared() < .000001: continue
		walls.append(a*item.scale)
		walls.append(b*item.scale)
		walls.append(c*item.scale)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(walls)
	var solid := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	collision.shape = shape
	solid.add_child(collision)
	solid.transform = item.transform.orthonormalized()
	add_child(solid)
	var face := item.transform.orthonormalized()
	var door: float = {"1":2., "4":1.78, "6":1.01, "Mini_Mart":1.1}.get(str(kind), .6)
	details.frontage(town,item,str(kind),door)
	if str(kind) not in ["Mini_Mart","Hotel","8"]:
		return
	var room := face * Vector3(0,2.52,-door-2.2)
	if (str(kind)=="Mini_Mart" and item.position.z<QUAY.z) or item.position.distance_squared_to(HOSPITAL)<1.:
		light(room,Color("#a3d4c7"),2.8,6.)
		town.box(self,room+Vector3.UP*.45,Vector3(.78,.04,.16),town.material(Color("#c5dbd2"),1.7)).basis=face.basis
	if str(kind)=="8": return
	if str(kind)=="Mini_Mart" and item.position.z < QUAY.z:
		ward_keys = Node3D.new()
		# A dropped ward tag makes the small keys visible against the dark tiles.
		ward_keys.position = Vector3(room.x, .052, room.z)
		var tag: Node3D = town.enamel(ward_keys, "OBS   /   6", Vector3(-.12, -.014, .02), 0., Vector2(.31, .14), Color("#30251c"), town.material(Color("#dec397")))
		tag.rotation = Vector3(-PI * .5, PI * .42, 0)
		add_child(ward_keys)
		town.key_ring(ward_keys)
		town.enamel(self, "ST. ANNE’S   /   FIELD INTAKE", item.position + Vector3(1.14, 2.58, 0), PI * .5, Vector2(2.7,.32), Color("#ffedcf"))
	var pickup := Node3D.new()
	pickup.position=face*Vector3(-1.05 if str(kind)=="Mini_Mart" else 1.55,.37,-door-2.25)
	add_child(pickup)
	town.place_medkit(pickup,item.position)

func encounter(game: Node, pos: Vector3, heading := 0.) -> void:
	var monster := ENEMY.new()
	monster.station = town
	monster.position = pos
	monster.rotation.y = heading
	game.add_child(monster)
	game.creatures.append(monster)

func light(p: Vector3, color: Color, power: float, reach: float) -> void:
	var source := OmniLight3D.new()
	source.position = p
	source.light_color = color
	source.light_energy = power*.78
	source.light_indirect_energy = .65
	source.light_bake_mode = Light3D.BAKE_DYNAMIC
	source.omni_range = reach
	add_child(source)

func place_car(p: Vector3, angle: float, index: int) -> void:
	town.street_car(p,angle,index)
	town.invisible(p+Vector3.UP*.71,Vector3(1.8,1.42,4.4)).rotation.y=angle

func cross(game: Node) -> void:
	if arrived: return
	arrived = true
	for sound in town.yard.cries: sound.stop()
	town.yard.effect.stop()
	var span := SPAN.instantiate()
	span.position = START
	add_child(span)
	for piece: MeshInstance3D in span.get_children():
		piece.layers |= 4
		piece.gi_mode=GeometryInstance3D.GI_MODE_STATIC
		for i in piece.mesh.get_surface_count():
			var source := piece.mesh.surface_get_material(i) as StandardMaterial3D
			if not source or not source.albedo_texture: continue
			var scan := "concrete_pavement"
			if piece.name=="road": scan="asphalt_02"
			elif source.resource_name=="Bridge": scan="rusty_metal_04"
			piece.set_surface_override_material(i,town.weathered_finish(source,scan,.44,Color("#b7b5af"),.62))
	# Fit the collision surface to the crown of the exported road. The decorative
	# seams and support meshes otherwise catch capsules on the downhill section.
	var profile := [Vector2(0,1.66),Vector2(7.21,2.43),Vector2(11.74,2.83),
		Vector2(17.78,3.07),Vector2(28.51,3.55),Vector2(48.55,4.19),
		Vector2(58.07,4.03),Vector2(68.62,3.56),Vector2(69.8,3.44),Vector2(71.7,3.18),Vector2(74.3,2.78),Vector2(LENGTH,0)]
	for i in range(1,profile.size()):
		var slope: Vector2 = profile[i]-profile[i-1]
		var mid: Vector2 = (profile[i]+profile[i-1])*.5
		var tilt := Basis(Vector3.RIGHT,slope.angle())
		var center := START+Vector3(0,mid.y+.015,-mid.x)-tilt.y*.12
		town.invisible(center,Vector3(11.2,.24,slope.length()+.01)).basis=tilt
	# Guard against slipping through the railing gaps.
	for side in [-1,1]:
		town.invisible(START+Vector3(side*4.68,3,-LENGTH*.5),Vector3(.14,10,LENGTH))
	town.invisible(START+Vector3(0,2,.02),Vector3(12,5,.25))
	for i in range(-3,4):
		town.prop(self,"concrete_road_barrier_02",START+Vector3(i*1.6,1.66,0),1.,Color("#8d8a82"))
	var water: Material = town.material(Color("#14252e"))
	water.roughness = .24
	town.box(self,START+Vector3(0,-3,-LENGTH*.5),Vector3(540,.2,LENGTH+6),water)
	for z in [8.,28.,48.,68.,88.]:
		var y: float = 1.66+sin(z*PI/LENGTH)*3.35-z*.017
		light(START+Vector3(-3.2,y+4,-z),Color("#98bfd9"),2.1,11.)
	evacuation(profile)
	build_district()
	# Release the vent controls and return to normal first-person movement.
	town.yard.climb = -1.
	game.player.camera.h_offset = 0.
	game.player.camera.position.y = 1.57
	game.player.enabled = true
	game.player.loadout.show()
	game.player.position = START+Vector3(0,2.3,-4)
	game.player.rotation.y = 0.
	game.player.camera.rotation.x = 0.
	game.player.velocity = Vector3.ZERO
	game.player.stamina = 1.
	game.player.exhausted = false
	game.player.reset_physics_interpolation()
	game.story.say([["Ambulance Six stopped here. Check the log on the left.",4.2]])
	town.add_note("manifest",deck(profile,-2.8,9.).origin+Vector3(0,.63,.36),-.31)
	town.add_note("triage",HOSPITAL+Vector3(.32,1.44,-.588),0.)
	town.enamel(self,"INTAKE    /    02:17",HOSPITAL+Vector3(.32,1.88,-.577),0.,Vector2(1.05,.23),Color("#e4d4a9"))
	# The station sample has three strikes. Only play its last transient.
	ward_sound.stream=preload("res://assets/real/sound/knock.wav")
	ward_sound.position=HOSPITAL+Vector3(3.2,1.4,-5.43)
	ward_sound.max_distance=9.
	ward_sound.max_polyphony=3
	add_child(ward_sound)
	build_observation()
	var triage := preload("res://clinical.gd").new()
	triage.position=HOSPITAL
	add_child(triage)
	triage.entrance(town)
	# Settle on the imported road surface instead of assuming a flat deck.
	for point in [Vector3(.6,0,-20), Vector3(-1.6,0,-70)]:
		var ray := PhysicsRayQueryParameters3D.create(START+point+Vector3.UP*11,START+point+Vector3.DOWN,1)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit: encounter(game,hit.position)
	encounter(game,QUAY+Vector3(2,.02,-30.5))
	encounter(game,QUAY+Vector3(-7,.02,-59.5),.55)

func evacuation_trail() -> void:
	# Discarded intake forms and worn lane markings run toward emergency.
	var slips := []
	var ink := []
	var paint := []
	var rng := RandomNumberGenerator.new()
	rng.seed=21740
	for i in 96:
		var x := rng.randf_range(-8.6,8.6)
		var z := rng.randf_range(3.,68.)
		var p := QUAY+Vector3(x,-.004,-z)
		var turn := Basis(Vector3.UP,rng.randf_range(-PI,PI))
		slips.append(Transform3D(turn.scaled_local(Vector3(.23,.002,.33)),p))
		for line in 5:
			var bar := Vector3(.17 if line==0 else .13,.001,.031 if line==0 else .009)
			ink.append(Transform3D(turn.scaled_local(bar),p+turn*Vector3(0,.002,.113-.042*line)))
	for i in 13:
		var p := QUAY+Vector3(0,-.008,-4.8*i-3.)
		paint.append(Transform3D(Basis.IDENTITY.scaled(Vector3(.099,.002,2.1)),p))
		for side in [-1,1]:
			paint.append(Transform3D(Basis.IDENTITY.scaled(Vector3(2.35,.002,.065)),p+Vector3(side*7.65,0,0)))
	var cube := BoxMesh.new()
	town.pour(cube,town.scanned("white_plaster_02",Color("#938876"),1.8),slips)
	town.pour(cube,town.material(Color("#2e2c29")),ink)
	town.pour(cube,town.scanned("concrete_pavement",Color("#a29d7e"),1.4),paint)

func build_district() -> void:
	evacuation_trail()
	City.skyline(town,QUAY+Vector3(0,0,-40),70.,98)
	var asphalt: Material = town.scanned("asphalt_02",Color("#878788"),.34)
	var paving: Material = town.scanned("concrete_pavement",Color("#97918a"),.43)
	var red: Material = town.material(Color("#c72e24"),1.35)
	var enamel: Material = town.material(Color("#1a282b"))
	var steel: Material = town.worn(Color("#555b57"))
	town.box(self,QUAY+Vector3(0,-.17,-44.25),Vector3(110,.32,88.5),asphalt,true)
	for side in [-1,1]:
		var yaw: float = -side*PI*.5
		row(QUAY+Vector3(side*13,0,-17.5),yaw,[1,3,"Mini_Mart"] if side<0 else [5,2,6],32.)
		row(QUAY+Vector3(side*13,0,-59.5),yaw,["Church",7] if side<0 else ["Hotel",4,3],30.)
		row(QUAY+Vector3(side*38,0,-39.0),yaw,[8,2],27.)
		for z in [-17.5,-59.5]:
			town.box(self,QUAY+Vector3(11*side,-.04,z),Vector3(4,.15,32 if z==-17.5 else 30),paving)
		for z in [-2.5,-20.5,-31.5,-47.5,-66.5]:
			var p := QUAY+Vector3(9.55*side,0,z)
			town.box(self,p+Vector3.UP*2.35,Vector3(.1,4.7,.1),steel,true)
			town.box(self,p+Vector3(-side*.65,4.7,0),Vector3(1.4,.09,.13),steel)
			town.box(self,p+Vector3(-side*1.24,4.61,0),Vector3(.45,.09,.21),town.material(Color("#bfd7df"),1.8))
			light(p+Vector3(-side*1.24,4.38,0),Color("#b2ccdb"),4.5,12)
		# Service lane through the broken cordon. Return walls meet the rear lots.
		for z in [-29.45,-48.55]:
			var end_z := -25.5 if z>-39 else -52.5
			town.box(self,QUAY+Vector3(side*35,1.62,end_z),Vector3(6,3.26,.24),paving,true)
			town.box(self,QUAY+Vector3(side*31.88,1.62,z),Vector3(.24,3.26,7.62),paving,true)
			var start := 23.71 if z>-39 else (31.8 if side<0 else 23.71)
			var extent := 32.-start
			town.box(self,QUAY+Vector3(side*(32.-extent*.5),1.62,-33.38 if z>-39 else -44.62),Vector3(extent,3.26,.24),paving,true)
		# Seal the quay beside the bridge and the narrow gaps at each street corner.
		town.invisible(QUAY+Vector3(side*9.15,2,-0.15),Vector3(8,4,.18))
		for i in 5:
			town.prop(self,"concrete_road_barrier_02",QUAY+Vector3(side*(5.95+1.6*i),0,-0.26),1.,Color("#8d8a82"))
		for z in [-1.4,-44.55]:
			town.invisible(QUAY+Vector3(side*13,2,z),Vector3(.22,4,2.8))
			town.prop(self,"concrete_road_barrier_02",QUAY+Vector3(side*13,0,z),1.46,Color("#8d8a82")).rotation.y=PI*.5
		for i in [0,1,3,4]:
			var barrier := QUAY+Vector3(side*13,0,-34.5-i*2.22)
			town.invisible(barrier+Vector3.UP*.43,Vector3(.5,.86,2.22))
			town.prop(self,"concrete_road_barrier_02",barrier,1.38,Color("#8d8a82")).rotation.y=PI*.5
	for car in [[-6.7,-11.5,.12,1],[7.6,-24.5,-.25,0],[-7.,-41.5,.43,2],[6.,-61.5,-.17,1]]:
		place_car(QUAY+Vector3(car[0],0,car[1]),car[2],car[3])
	var entry := HOSPITAL
	row(entry,0,[8,8,8],34.)
	details.finish(town)
	town.box(self,entry+Vector3(0,3.48,2.1),Vector3(10,.27,4.5),steel)
	for x in [-4.6,4.6]:
		town.box(self,entry+Vector3(x,1.7,4),Vector3(.25,3.4,.25),steel,true)
	town.box(self,entry+Vector3(0,3.68,4.38),Vector3(10,1.05,.15),enamel)
	town.plate("ST. ANNE    /    EMERGENCY",entry+Vector3(0,3.68,4.49),0,Color("#ffebdb"),Vector2(7.7,.68))
	for size in [Vector3(.68,.21,.08),Vector3(.21,.68,.08)]:
		town.box(self,entry+Vector3(-4.43,3.69,4.5),size,red)
	town.plate("ST. ANNE'S HOSPITAL",entry+Vector3(0,10.45,.95),0,Color("#f8eee0"),Vector2(10.3,1.14))
	light(entry+Vector3(-4.1,3,4.8),Color("#ff3a27"),3.,6.)
	light(entry+Vector3(0,2.94,1.86),Color("#b2d8d6"),5.,8.)
	light(entry+Vector3(0,10,3),Color("#f8d7ad"),4.,9.)
	for obj: GeometryInstance3D in find_children("*","GeometryInstance3D",true,false): obj.layers |= 4

func build_observation() -> void:
	# Two openings in the imported ground-floor partition, 5.63 m behind the facade.
	var steel: Material = town.scanned("green_metal_rust",Color("#58746a"),.75)
	var trim: Material = town.scanned("rusty_metal_04",Color("#796f5f"),.8)
	for x in [-.84,3.2]:
		var sill := HOSPITAL+Vector3(x,0,-5.57)
		var leaf := observation if x>0 else Node3D.new()
		leaf.position=sill+Vector3.LEFT*.57
		add_child(leaf)
		town.box(leaf,Vector3(.57,1.08,0),Vector3(1.14,2.18,.065),steel,true)
		town.box(leaf,Vector3(.57,.19,.04),Vector3(1.10,.36,.025),trim)
		town.box(leaf,Vector3(.95,1.08,.08),Vector3(.044,.27,.11),trim)
		for edge in [-.6,.6]:
			town.box(self,sill+Vector3(edge,1.11,0),Vector3(.07,2.23,.12),trim)
		town.enamel(self,"OBSERVATION" if x>0 else "RECORDS",sill+Vector3(0,2.31,.006),0.,Vector2(1.34,.26),Color("#e6dfbb"))
		town.enamel(leaf,"02" if x>0 else "01",Vector3(.57,1.59,.056),0.,Vector2(.31,.24),Color("#e6dfbb"))
	ward_light.position=ward_sound.position+Vector3(.0,.48,.54)
	ward_light.light_color=Color("#ffb67c")
	ward_light.light_energy=.46
	ward_light.omni_range=3.1
	add_child(ward_light)

func at_entrance(player: Node3D) -> bool:
	var relative := player.position-HOSPITAL
	return absf(relative.x)<2.7 and relative.z<2.8 and relative.z> -3.2

func in_reception(player: Node3D) -> bool:
	var local := player.position-HOSPITAL
	return local.z < -.94 and local.z > -5.62 and absf(local.x)<4.

func objective() -> String:
	if ward: return ward.objective()
	if lift_ready: return "Take the staff lift through Observation 02."
	if not crossed: return "Check the log on the left and follow the flares across the bridge."
	if not has_keys: return "Observation keys • Inside the lit mini mart on the left after the bridge."
	if not read_register: return "Find the register under the red cross at St. Anne’s."
	return "Listen inside observation. Two knocks, answer once."


func prompt(game: Node) -> String:
	if ward: return ward.prompt()
	if lift_ready:
		return "[E]  Take staff lift to B1" if game.aiming_at(ward_light) else objective()
	if not has_keys and game.aiming_at(ward_keys): return "[E]  Take observation keys"
	if not has_keys and in_reception(game.player): return objective()
	if answer_time>0.: return ""
	if game.aiming_at(town.notes.triage): return "[E]  Read the intake register"
	if game.aiming_at(town.notes.manifest): return "[E]  Read the checkpoint log"
	if not read_register:
		return "Check the intake register beside the door" if at_entrance(game.player) else ""
	if not in_reception(game.player):
		return "Go inside and listen" if at_entrance(game.player) else ""
	if heard>0 and signal_time>=1.9:
		return "[E]  Knock once     /     Stay quiet to wait"
	return "Listen at the observation room"

func respond(game: Node) -> bool:
	if ward: return ward.use()
	if lift_ready:
		if game.aiming_at(ward_light): enter_ward(game)
		return true
	if not has_keys and game.aiming_at(ward_keys):
		has_keys = true
		ward_keys.hide()
		town.emitter(ward_keys.position, "keys.wav", 0, 8).play()
		game.story.say([[objective(), 5.]])
		return true
	if answer_time>0.: return true
	if not has_keys or not read_register or not in_reception(game.player) or signal_time<1.9: return false
	ward_sound.play(.78)
	if decoy:
		game.story.say([["Three knocks. That wasn’t her.",2.4]])
		signal_time=-2.5
		heard=0
	else:
		answer_time=8.
		game.player.velocity=Vector3.ZERO
		game.story.say([["Ines:  You heard her through the intercom?",3.5],
			["Ines:  Take the staff lift down. B1. Hurry.",3.7]])
	return true

func advance(game: Node, delta: float) -> void:
	if ward:
		ward.tick(delta)
		entered=ward.finished
		return
	if lift_ready: return
	if answer_time>0.:
		if answer_time>4.5 and answer_time-delta<=4.5:
			town.emitter(observation.position+Vector3.UP,"unlock.wav",-5.,8.).play()
		answer_time=maxf(0.,answer_time-delta)
		var opening := 1.-smoothstep(2.4,4.4,answer_time)
		observation.rotation.y=-.28*opening
		ward_light.light_energy=.46+opening*1.35
		if answer_time<=0.: lift_ready=true
		return
	if not crossed and game.player.position.z<QUAY.z:
		crossed=true
		game.story.say([["The mini mart on the left. There’s a light inside.",4.2]])
	if not last_call and at_entrance(game.player):
		last_call=true
		game.story.say([["The light’s on in reception. There’s a register by the door.",3.6]])
	if not has_keys or not read_register or not in_reception(game.player):
		ward_light.light_energy=.46
		if heard>0: game.story.say([["",.35]])
		signal_time=0.
		heard=0
		return
	ward_light.light_energy=move_toward(ward_light.light_energy,.46,delta*4.)
	signal_time+=delta
	var count := 3 if decoy else 2
	if heard<count and signal_time>=.35+heard*.59:
		ward_sound.play(.78)
		heard+=1
		ward_light.light_energy=2.3
		game.story.say([["[  "+"Knock.  ".repeat(heard)+"]",3.9]])
	if signal_time>=5.6:
		decoy=not decoy
		signal_time=0.
		heard=0

# The same deck profile drives the collision and the evacuation queue.
func deck(profile: Array, x: float, distance: float) -> Transform3D:
	for i in range(1,profile.size()):
		var end: Vector2 = profile[i]
		if distance <= end.x:
			var start: Vector2 = profile[i-1]
			var slope := end-start
			var height := start.y + (distance-start.x)*slope.y/slope.x
			return Transform3D(Basis(Vector3.RIGHT,slope.angle()), START+Vector3(x,height,-distance))
	return Transform3D.IDENTITY

func evacuation(profile: Array) -> void:
	var metal: Material = town.scanned("rusty_metal_04",Color("#81756c"),.42)
	for i in range(1,profile.size()):
		var end: Vector2 = profile[i]
		var start: Vector2 = profile[i-1]
		if start.x < 68.: continue
		var fit := deck(profile,0,(start.x+end.x)*.5)
		town.box(self,fit.origin-fit.basis.y*.071,Vector3(4.82,.17,end.distance_to(start)+.002),metal).basis=fit.basis
	var shade := GradientTexture2D.new()
	shade.fill=GradientTexture2D.FILL_RADIAL
	shade.fill_from=Vector2(.5,.5)
	shade.fill_to=Vector2(1,.5)
	shade.gradient=Gradient.new()
	shade.gradient.colors=PackedColorArray([Color(0,0,0,.96),Color(0,0,0,.82),Color(0,0,0,0)])
	shade.gradient.offsets=PackedFloat32Array([0.,.52,1.])
	var contact := StandardMaterial3D.new()
	contact.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	contact.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	contact.albedo_texture=shade
	for wreck in [[2.68,13.,-.27,2],[-2.64,28.,PI+.33,0],[2.65,47.,.28,1],[-2.68,64.,-.25,2],[3.57,86.,PI-.025,0]]:
		var pose := deck(profile,wreck[0],wreck[1]).rotated_local(Vector3.UP,wreck[2])
		var car: Node3D = town.STREET_CARS[wreck[3]].instantiate()
		add_child(car)
		car.transform = pose.translated_local(Vector3.UP*.73).scaled_local(Vector3.ONE*2.42)
		town.distress_car(car,wreck[3])
		var shadow := MeshInstance3D.new()
		var patch := PlaneMesh.new()
		patch.size=Vector2(3.35,6.45)
		shadow.mesh=patch
		shadow.material_override=contact
		shadow.transform=pose.translated_local(Vector3.UP*.036)
		add_child(shadow)
		town.invisible(pose.origin+pose.basis.y*.72,Vector3(1.86,1.44,4.52)).basis=pose.basis
	for checkpoint in [[6.,"EVACUATION   /   ST. ANNE"],[39.,"STOP   •   QUARANTINE"],[74.,"MEDICAL TRIAGE   ↑"]]:
		var origin := deck(profile,0,checkpoint[0]).origin
		town.enamel(self,checkpoint[1],origin+Vector3(0,4.52,.11),0.,Vector2(5.2,.89),Color("#eee4c9"),town.scanned("rusty_metal_04",Color("#893626"),1.1))
		light(origin+Vector3(0,4.5,1.6),Color("#eed7ae"),1.35,4.)
	for stop in [[-2.85,9.,-.31],[2.73,34.,.21],[-2.72,39.,-.25],[2.8,58.,-.34],[-3.49,77.,-.23],[-3.49,90.,.23]]:
		var pose := deck(profile,stop[0],stop[1]).rotated_local(Vector3.UP,stop[2])
		town.prop(self,"concrete_road_barrier_02",pose.origin,1.,Color("#afa18d")).basis=pose.basis
		town.invisible(pose.origin+pose.basis.y*.4,Vector3(1.65,.8,.54)).basis=pose.basis
	for flare in [[-1.82,7.8],[1.84,32.7],[-2.24,37.8],[2.05,56.9],[-3.13,75.2]]:
		var pose := deck(profile,flare[0],flare[1])
		var p := pose.origin+Vector3.UP*.085
		town.box(self,p,Vector3(.32,.058,.06),town.worn(Color("#89140b"))).basis=pose.basis
		var tip := p+Vector3.RIGHT*.16
		town.box(self,tip,Vector3(.073,.073,.073),town.material(Color("#ff4021"),5.))
		light(tip+Vector3.UP*.25,Color("#ff3017"),5.8,5.6)
		var sparks := CPUParticles3D.new()
		sparks.position=tip
		sparks.amount=32
		sparks.lifetime=.65
		sparks.direction=Vector3.UP
		sparks.spread=43.
		sparks.initial_velocity_min=.7
		sparks.initial_velocity_max=2.2
		sparks.gravity=Vector3(.6,-3.8,0)
		var ember := QuadMesh.new()
		ember.size=Vector2(.009,.032)
		ember.material=town.material(Color("#ff7127"),3.)
		sparks.mesh=ember
		add_child(sparks)
		var smoke := CPUParticles3D.new()
		smoke.position=tip
		smoke.lifetime=3.5
		smoke.preprocess=3.
		smoke.amount=22
		smoke.direction=Vector3.UP
		smoke.gravity=Vector3(.32,.08,-.14)
		smoke.spread=18.
		smoke.initial_velocity_min=.4
		smoke.initial_velocity_max=.7
		smoke.scale_amount_min=.5
		smoke.scale_amount_max=1.25
		smoke.scale_amount_curve=Curve.new()
		smoke.scale_amount_curve.add_point(Vector2(0,.15))
		smoke.scale_amount_curve.add_point(Vector2(1,1))
		smoke.color_ramp=Gradient.new()
		smoke.color_ramp.colors=PackedColorArray([Color(1,.26,.12,.27),Color(.32,.25,.24,.14),Color(.15,.16,.17,0)])
		smoke.color_ramp.offsets=PackedFloat32Array([0.,.35,1.])
		var vapor := QuadMesh.new()
		vapor.size=Vector2(1.7,1.7)
		var fog := contact.duplicate(true) as StandardMaterial3D
		fog.albedo_texture.gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.28),Color(1,1,1,0)])
		fog.vertex_color_use_as_albedo=true
		fog.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
		vapor.material=fog
		smoke.mesh=vapor
		add_child(smoke)
