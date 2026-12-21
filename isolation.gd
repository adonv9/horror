extends Node3D
# St. Anne's B1. Coordinates below are local to the ward, in metres.
const ORIGIN := Vector3(0,0,-400)
const BAYS := [-10., -24., -38.]
enum {CALL, CLEAR, RECEIVER, LOCATE, PROPERTY, MORGUE, PLAYBACK, RELEASE, MEET, CHOICE, GUIDE, EXIT, BOARD, SAFE}
var phase := CALL
var game: Node
var town: Node
var d: Node
var panels := {}
var steel: Material
var plaster: Material
var tile: Material
var rail: Material
var bed: Node3D
var wheel: Node3D
var receiver: Node3D
var phone: AudioStreamPlayer3D
var bay := 0
var testing := -1
var beats := 0
var elapsed := 0.
var answered := {}
var effort := 0.
var escort_z := -42.
var escort: OmniLight3D
var foot: AudioStreamPlayer3D
var doors: Array[Node3D] = []
var door_fraction := 1.
var lift_closed := false
var lamps := []
var shadow_sent := false
var warned := false
var finished := false

func start(session: Node) -> void:
	game = session
	town = game.station
	d = town.dressing
	position = ORIGIN
	for enemy in game.creatures:
		enemy.queue_free()
	game.creatures.clear()
	bay = randi_range(0,2)
	build()
	var p = game.player
	p.position = ORIGIN + Vector3(0,.04,1.8)
	p.velocity = Vector3.ZERO
	p.rotation.y = 0.
	p.camera.rotation = Vector3.ZERO
	p.battery = p.FULL_CHARGE
	p.spares = maxi(1,p.spares)
	p.medkits = maxi(1,p.medkits)
	p.reset_physics_interpolation()
	game.health = game.FULL_HEALTH
	game.wounds.hp = game.health
	game.wounds.queue_redraw()
	# Patrols exist before any interaction. Keep the lift outside their sight range.
	spawn(Vector3(0,.04,-15.8))
	spawn(Vector3(15.7,.04,-17.))
	spawn(Vector3(-15.6,.04,-28.))
	var kit = p.loadout
	get_tree().root.set_meta("checkpoint", {"ward":true,"pistol":kit.has_pistol,"rounds":kit.talon_rounds,"cransh":kit.has_cransh,"cransh_rounds":kit.cransh_rounds,"reserve":kit.reserve,"medkits":p.medkits,"spares":p.spares,"battery":p.battery})
	game.story.say([["ST. ANNE’S     /     B1     •     Isolation",3.],["That’s the ward phone. Left side, under the clock.",4.]])
	phone = sound(panels.call_box,"ring.wav",-6.)
	phone.play()

func sound(point: Node3D, clip: String, volume := -6.) -> AudioStreamPlayer3D:
	return town.emitter(point.global_position,clip,volume,16.)

func block(at: Vector3, size: Vector3, mat: Material, solid := false, parent: Node3D = self) -> Node3D:
	return town.box(parent,at,size,mat,solid)

func wall(x: float,z: float,length: float,side := false) -> void:
	var root: Node3D = d.group(self,Vector3(x,0,z),PI*.5 if side else 0.)
	block(Vector3(0,1.52,0),Vector3(length,3.04,.18),plaster,true,root)
	block(Vector3(0,.73,0),Vector3(length+.004,1.46,.204),tile,false,root)
	for h in [.08,1.46]:
		block(Vector3(0,h,0),Vector3(length+.01,.095,.23),rail,false,root)
	for face in [-1,1]:
		block(Vector3(0,.87,.146*face),Vector3(length,.08,.065),steel,false,root)
		if length > 4:
			d.stain(root,"streaks",Vector3(length*.19*face,1.84,.12*face),Vector2(1.7,2.1),Color("#44251899"),false,0 if face>0 else PI)
			d.stain(root,"mold",Vector3(-length*.27*face,.4,.121*face),Vector2(1.16,.83),Color("#17241ed0"),false,0 if face>0 else PI)

func signboard(words: String,at: Vector3,yaw := 0.,width := 2.) -> void:
	town.enamel(self,words,at,yaw,Vector2(width,.35),Color("#e2dfc6"))

func lamp(at: Vector3, tint: Color, power: float, reach := 6.) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = tint
	l.light_energy = power
	l.omni_range = reach
	l.distance_fade_enabled = true
	l.distance_fade_begin = 18.
	l.distance_fade_length = 6.
	add_child(l)
	return l

func fixture(x: float,z: float,warm := false) -> void:
	var tint := Color("#ffc183") if warm else Color("#a2d4d0")
	var pos := Vector3(x,2.91,z)
	block(pos,Vector3(.52,.12,1.42),steel)
	for offset in [-.12,.12]:
		block(pos+Vector3(offset,-.08,0),Vector3(.085,.06,1.23),town.material(tint,2.))
	lamp(pos+Vector3.DOWN*.32,tint,2.25,7.)

func point(id: String,pos: Vector3) -> Node3D:
	var marker: Node3D = d.group(self,pos)
	panels[id] = marker
	return marker

func trolley(pos: Vector3,angle: float) -> Node3D:
	var cart: Node3D = d.group(self,pos,angle)
	block(Vector3(0,.61,0),Vector3(2.12,.09,.82),steel,true,cart)
	block(Vector3(0,.74,0),Vector3(2.,.18,.79),town.scanned("long_white_tiles",Color("#878e81"),.21),false,cart)
	for end in [-1,1]:
		for side in [-1,1]:
			var base := Vector3(.94*end,.12,.35*side)
			d.rod(cart,base,base+Vector3.UP*.94,.027,"steel")
			d.ring(cart,base,.084,.026,"black")
		d.rod(cart,Vector3(end*.94,1.06,-.35),Vector3(end*.94,1.06,.35),.026,"steel")
	d.stain(cart,"spatter",Vector3(.35,.836,0),Vector2(.73,.58),Color("#491812f0"),true)
	return cart

func furnish(id: String,pos: Vector3,yaw: float,size: Vector3,scale_by := 1.) -> void:
	town.prop(self,id,pos,scale_by,Color("#827d71")).rotation.y=yaw
	town.invisible(ORIGIN+pos+Vector3.UP*size.y*.5,size).rotation.y=yaw

func build() -> void:
	steel = town.scanned("rusty_metal_04",Color("#878384"),1.4)
	plaster = town.scanned("concrete_pavement",Color("#928f78"),.5)
	tile = town.scanned("long_white_tiles",Color("#627f76"),1.3)
	rail = town.scanned("green_metal_rust",Color("#365147"),1.2)
	block(Vector3(0,-.15,-24),Vector3(36,.3,48),town.scanned("floor_tiles_06",Color("#686b62"),.7),true)
	block(Vector3(0,3.14,-24),Vector3(36,.24,48),plaster,true)
	for side in [-1,1]:
		wall(9.6*side,0,16.8)
		wall(1.48*side,1.51,3.04,true)
	wall(0,3.04,3.)
	block(Vector3(0,2.75,0),Vector3(2.4,.62,.18),steel,true)
	block(Vector3(0,-.15,1.54),Vector3(3.,.3,3.08),steel,true)
	block(Vector3(0,3.14,1.54),Vector3(3.,.24,3.08),steel,true)
	fixture(0,1.63,true)
	signboard("B1    /    ST. ANNE’S",Vector3(0,1.92,2.86),PI)
	for side in [-1,1]:
		var leaf := block(Vector3(1.88*side,1.21,-.205),Vector3(1.24,2.42,.09),steel,true)
		doors.append(leaf)
	wall(0,-48,36.)
	for side in [-1,1]:
		wall(side*18,-24,48.,true)
		for z in [-6,-22,-26,-42]: wall(side*7.5,z,11.)
		for x in [2,13]:
			if side>0:
				for z in [-14,-34]:
					if (x==2 and z==-14) or (x==13 and z==-34):
						for off in [-4.6,4.6]: wall(x,z+off,6.8,true)
						block(Vector3(x,2.66,z),Vector3(.23,.72,2.4),rail,true)
					else: wall(x,z,16.,true)
			else:
				for z in [-14,-34]:
					for off in [-4.6,4.6]: wall(-x,z+off,6.8,true)
					block(Vector3(-x,2.66,z),Vector3(.23,.72,2.4),rail,true)
		for z in [-4,-24,-44]:
			fixture(side*8,z)
			signboard("ISOLATION   >" if side>0 else "<   SURGERY",Vector3(side*5,2.14,z-1.86))
		for z in [-10,-24,-38]:
			fixture(side*15.6,z,side<0)
		for y in [2.67,2.81]:
			d.rod(self,Vector3(side*1.72,y,-.2),Vector3(side*1.72,y,-47.8),.048,"rust")
		block(Vector3(side*1.17,.003,-24),Vector3(.07,.005,47.7),rail)
	for z in [-5,-16,-24,-34,-44]:
		fixture(0,z,z==-24)
		d.cable(ORIGIN+Vector3(0,0,z-2),0.,1.78)
		d.pages(ORIGIN+Vector3(.48,.015,z),5)
	for z in [-8.,-19.,-29.,-40.]:
		furnish("painted_wooden_bench",Vector3(1.48,0,z),-PI*.5,Vector3(1.88,.96,.6))
		d.stain(self,"spatter",Vector3(.86,.011,z-.67),Vector2(.96,1.12),Color("#511914bd"),true,z)
	for z in [-14,-34]:
		fixture(-8,z,true)
		for x in [-4,-11]:
			if z==-14: furnish("painted_wooden_cabinet",Vector3(x,0,z-7.18),0.,Vector3(1.18,1.89,.64))
			trolley(Vector3(x,0,z+4),PI*.5)
		furnish("metal_office_desk",Vector3(-7.3,0,z+6.9),PI,Vector3(1.65,.83,.83))
		signboard("THEATRE  1" if z==-14 else "FIRE CONTROL",Vector3(-1.85,2.6,z),PI*.5)
		signboard("THEATRE  1" if z==-14 else "FIRE CONTROL",Vector3(-13.15,2.6,z),-PI*.5)
	for z in [-10,-24,-38]:
		furnish("worn_metal_rack",Vector3(-17.48,0,z),PI*.5,Vector3(1.8,2.,.72))
	for z in [-17,-31]:
		trolley(Vector3(13.9,0,z),PI*.5)
		town.prop(self,"WetFloorSign_01",Vector3(17.2,0,z),1.).rotation.y=.5
	setup_controls()
	build_records()
	var furnishings := preload("res://clinical.gd").new()
	add_child(furnishings)
	furnishings.ward(self)

func setup_controls() -> void:
	var call_box := point("call_box",Vector3(-1.61,1.24,-8))
	call_box.rotation.y=PI*.5
	town.prop(call_box,"korean_public_payphone_01",Vector3(.06,-.2,-.12),1.,Color("#969c8c"))
	signboard("NURSES   /   06",Vector3(-1.84,1.96,-8),PI*.5)
	town.prop(self,"wall_clock",Vector3(-1.8,2.52,-8),1.).rotation.y=PI*.5
	lamp(Vector3(-1.25,1.9,-8),Color("#ffc28a"),.85,3.)
	bed=trolley(Vector3(-1.92,0,-14),PI*.5)
	point("cart",Vector3(-1.46,.86,-14))
	# The rear door is chained. Only the centre aisle gives access to theatre.
	block(Vector3(-13,1.15,-14),Vector3(.15,2.3,2.4),rail,true)
	signboard("SEALED",Vector3(-13.14,1.6,-14),-PI*.5)
	block(Vector3(-7.6,.46,-19),Vector3(1.9,.92,.72),rail,true)
	block(Vector3(-7.6,.94,-19),Vector3(2.,.06,.79),steel)
	receiver=town.prop(self,"vintage_radio_transceiver",Vector3(-7.6,.97,-19),.95,Color("#867653"))
	point("receiver",Vector3(-7.6,1.17,-18.78))
	lamp(Vector3(-7.6,1.74,-18.8),Color("#ffb874"),1.,3.)
	signboard("CALL BELL TESTER",Vector3(-7.6,.64,-18.56))
	for i in 3:
		var z: float = BAYS[i]
		var door := Vector3(17.82,1.13,z)
		block(door,Vector3(.12,2.26,1.42),rail)
		block(door+Vector3(-.09,.4,0),Vector3(.045,.5,.75),steel)
		block(door+Vector3(-.13,-.1,.5),Vector3(.11,.06,.22),steel)
		signboard("ISOLATION   /   0%d"%(i+1),door+Vector3(-.06,1.36,0),-PI*.5)
		var jack := point(str(i),door+Vector3(-.19,.1,-.97))
		block(jack.position,Vector3(.18,.32,.19),steel)
		block(jack.position+Vector3.LEFT*.108,Vector3(.055,.105,.1),town.material(Color("#ef784c"),1.))
		lamps.append(lamp(jack.position+Vector3.LEFT*.28,Color("#ff9d59"),.18,2.6))
		d.stain(self,"palm",Vector3(17.73,1.36,z+.99),Vector2(.44,.44),Color("#4b0d0cbf")).rotation.y=-PI*.5
	var mount := point("valve",Vector3(-7.55,1.25,-41.43))
	d.rod(self,mount.position+Vector3.DOWN*1.25,mount.position+Vector3.UP*1.61,.12,"rust")
	wheel=d.group(mount,Vector3.BACK*.23)
	d.ring(wheel,Vector3.ZERO,.36,.038,"red")
	for i in 3:
		var end := Vector3.RIGHT.rotated(Vector3.BACK,i*PI/3.)*.36
		d.rod(wheel,-end,end,.021,"red")
	d.rod(mount,Vector3.ZERO,Vector3.BACK*.27,.084,"steel")
	signboard("FIRE DOORS    /    MANUAL",Vector3(-7.55,2.23,-41.12),0.,3.1)
	lamp(Vector3(-7.55,2.,-40.64),Color("#ff9f74"),1.72,4.)
	var meet := point("meet",Vector3(0,1.3,-47.64))
	block(meet.position,Vector3(2.42,2.6,.18),steel)
	signboard("TRANSFER   /   B",Vector3(0,2.29,-47.47))
	block(Vector3(0,1.47,-47.52),Vector3(1.64,.52,.09),rail)
	escort=lamp(Vector3(1.7,1.48,-42.),Color("#ffb456"),0.,3.)
	foot=AudioStreamPlayer3D.new()
	foot.max_distance=12.
	foot.volume_db=-9.
	add_child(foot)
	signboard("AMBULANCE   /   LIFT",Vector3(0,2.64,-.38),PI,2.9)
	point("lift",Vector3(1.51,1.32,-.34))
	block(panels.lift.position,Vector3(.26,.45,.16),rail)
	block(panels.lift.position+Vector3.FORWARD*.1,Vector3(.11,.1,.06),town.material(Color("#ea7047"),1.))
	for z in [-9,-11.5,-17,-20,-27,-31,-35,-39]:
		block(Vector3(1.868,1.94,z),Vector3(.07,.82,2.3),steel)
		block(Vector3(1.82,1.94,z),Vector3(.034,.65,2.14),rail)
		block(Vector3(1.79,1.94,z),Vector3(.038,.69,.041),steel)
		# The safety glass lights up as the stretcher passes.
		var glass: StandardMaterial3D = town.material(Color("#40524c"))
		block(Vector3(1.797,1.94,z),Vector3(.014,.63,2.1),glass)
		frames[z] = glass

var frames := {}
func objective() -> String:
	match phase:
		CALL: return "B1   /   Answer the ringing phone under the clock."
		CLEAR: return "Theatre 1   /   Push the bloody trolley aside from the main hall."
		RECEIVER: return "Take the call bell tester from the lit worktop in Theatre 1."
		LOCATE: return "East of the main hall   /   Test the orange call points. Answer only two knocks."
		PROPERTY: return "Patient Property   /   Opposite Theatre 1. Find your belongings by seat number."
		MORGUE: return "Mortuary by Isolation 03   /   Pull out drawer B 0"+str(cold+1)+"."
		PLAYBACK: return "Listen to the last transmission."
		CHOICE: return "Answer Mara at the hatch."
		RELEASE: return "West wing   /   Turn the red wheel in Fire Control, opposite Room 03."
		MEET: return "Meet Ines at Transfer B, the end of the main hall opposite the lift."
		GUIDE: return "Walk beside the amber light back to the lift. Stop if they fall behind."
		BOARD: return "Step inside the ambulance lift."
		EXIT: return "Call the ambulance lift beside the silver doors."
	return ""

func near(id: String) -> bool:
	return game.aiming_at(panels[id])

func focus() -> String:
	match phase:
		CALL: if near("call_box"): return "call_box"
		CLEAR: if near("cart"): return "cart"
		RECEIVER: if near("receiver"): return "receiver"
		LOCATE:
			for i in 3:
				if near(str(i)): return str(i)
		PROPERTY,MORGUE:
			for i in 3:
				var slot := ("seat" if phase==PROPERTY else "cold")+str(i)
				if near(slot): return slot
		CHOICE: if near("meet"): return "reply"
		RELEASE: if near("valve"): return "valve"
		MEET: if near("meet"): return "meet"
		EXIT: if near("lift"): return "lift"
	return ""

func prompt() -> String:
	var id := focus()
	if id == "":
		if phase == GUIDE: return "Stay close to the amber light" if warned else ""
		if phase != SAFE and game.story.lines.is_empty(): return objective()
		return ""
	if id.begins_with("seat"): return "[E]  Search belongings   /   Seat "+str(38+int(id.right(1)))
	if id.begins_with("cold"):
		return "Empty drawer" if searched.has(id) else "[E]  Open drawer B 0"+str(1+int(id.right(1)))
	match id:
		"reply": return "[E]  Tell her what you heard      [Q]  Say the train broke down"
		"call_box": return "[E]  Answer Ines"
		"cart": return "[Hold E]  Roll trolley clear    %d%%" % int(effort*100)
		"receiver": return "[E]  Unplug call bell tester"
		"valve": return "[Hold E]  Release fire doors    %d%%" % int(effort*100)
		"meet": return "[E]  Speak through the hatch"
		"lift": return "[E]  Call ambulance lift"
	if answered.has(int(id)): return "Empty room. That was a recording."
	if testing != int(id): return "[E]  Connect tester   /   Room 0"+str(int(id)+1)
	return "[E]  Answer once   /   Walk away to disconnect" if elapsed>2. else "Listen…"

func spawn(at: Vector3, yaw := 0.) -> void:
	town.crossing.encounter(game,ORIGIN+at,yaw)

func use() -> bool:
	var id := focus()
	if id == "": return false
	if id.begins_with("seat") or id.begins_with("cold"):
		search(id)
		return true
	match id:
		"call_box":
			phone.stop()
			phase=CLEAR
			game.story.say([["Ines:  Dev? You’re downstairs?",2.2],["Where’s Mara?",1.8],["Ines:  Behind the glass. I put her in isolation when the other one came in.",4.6],["Ines:  I can hear three bells. She can’t be ringing all three.",3.8],["Ines:  There’s a tester in Theatre One. Push the trolley out of the doorway.",4.8]])
		"receiver":
			receiver.hide()
			sound(panels.receiver,"unlock.wav").play()
			phase=LOCATE
			spawn(Vector3(0,.04,-23.))
			game.story.say([["Ines:  Plug it in beside each door on the east side.",3.5],["If it’s her, she’ll knock twice.",3.]])
		"cart","valve": pass # Continuous input in tick.
		"meet":
			phase=CHOICE
			game.story.say([["Mara:  Dad, what happened on the train?",4.]])
		"reply": answer_mara(true)
		"lift":
			phase=BOARD
			elapsed=0.
			sound(panels.lift,"unlock.wav").play()
			game.story.say([["Ines:  Come on. There’s room.",3.]])
		_:
			var n := int(id)
			if answered.has(n): return true
			if testing!=n:
				testing=n
				elapsed=0.
				beats=0
			elif elapsed>2.:
				sound(panels[id],"knock.wav").play(.78)
				testing=-1
				if n==bay:
					phase=PROPERTY
					game.story.say([["Mara:  Dad? I kept my eyes shut like you said.",3.8],["Keep them shut a little longer. Ines is coming.",3.6],["Ines:  She won’t leave without your ring. Patient Property, opposite Theatre One.",4.6]])
				else:
					answered[n]=true
					spawn(Vector3(15.6,.04,BAYS[n]+(6 if n==2 else -6)),PI if n==2 else 0.)
					game.story.say([["That’s my voice coming through the speaker.",3.],["Ines:  Get away from that door!",2.4]])
	return true

func tick(delta: float) -> void:
	var local: Vector3 = game.player.position-ORIGIN
	if phase==CHOICE and near("meet") and Input.is_physical_key_pressed(KEY_Q) and not game.player.pocket.raised:
		answer_mara(false)
	if phase==PLAYBACK:
		if open_time==0.:
			game.story.say([["[Radio]  Ines:  Dev? Can you hear me? Squeeze my hand.",4.],
				["[Radio]  No pulse. Seat forty. Time of death, two seventeen.",4.],
				["That’s my radio. Where’s the body?",3.],
				["Ines:  You walked out of there an hour ago.",3.8]])
		open_time+=delta
		alarm.light_energy=.45+1.6*pow(sin(open_time*3.),4)
		if open_time>=14.8:
			phase=RELEASE
			spawn(Vector3(15.6,.04,-23.),PI)
			game.story.say([["Ines:  Dev, listen. The doors are stuck. I can’t get to her.",3.8],["Ines:  Turn the red wheel in Fire Control. West of Room Three.",4.4]])
	if phase==CALL and not phone.playing: phone.play()
	if phase in [CLEAR,RELEASE]:
		var cart := phase==CLEAR
		var handle := "cart" if cart else "valve"
		if near(handle) and Input.is_physical_key_pressed(KEY_E) and not game.player.pocket.raised:
			if effort==0.: sound(panels[handle],"door.wav").play()
			effort=minf(1.,effort+delta/(1.65 if cart else 3.2))
			if cart:
				bed.position.z=-14.+2.65*effort
			else:
				wheel.rotation.z=-effort*TAU*2.
			if effort>=1.:
				effort=0.
				if cart:
					phase=RECEIVER
				else:
					phase=MEET
					sound(panels.meet,"door.wav",0.).play()
					game.story.say([["Ines:  That did it. I’m going in.",3.],["Ines:  Meet us at Transfer B. End of the main hall.",4.]])
	if phase==LOCATE and testing>=0:
		var jack: Node3D = panels[str(testing)]
		if jack.global_position.distance_to(game.player.global_position)>2.6:
			testing=-1
		else:
			elapsed+=delta
			var count := 2 if testing==bay else 3
			if beats<count and elapsed>=.38+.58*beats:
				beats+=1
				sound(jack,"knock.wav",0.).play(.78)
				lamps[testing].light_energy=2.2
				game.story.say([["[Room 0%d]  "%(testing+1)+"Knock.  ".repeat(beats),3.6]])
			if elapsed>6.:
				elapsed=0.
				beats=0
	for l in lamps: l.light_energy=move_toward(l.light_energy,.18,delta*5.)
	if phase==GUIDE:
		var gap := local.z-escort_z
		warned=gap>5. or absf(local.x)>2.25
		if not warned and gap>-.9:
			var before := escort_z
			escort_z=minf(-2.,escort_z+delta*3.1)
			escort.position.z=escort_z
			foot.position=Vector3(2.5,.4,escort_z)
			if floori(before*1.1)!=floori(escort_z*1.1):
				foot.stream=game.boots[beats%game.boots.size()]
				beats+=1
				foot.play()
		for z in frames:
			var glass: StandardMaterial3D=frames[z]
			glass.emission_enabled=true
			glass.emission=Color("#ffa456")*(1.-smoothstep(.2,3.8,absf(z-escort_z)))
		if escort_z>-34. and not shadow_sent:
			shadow_sent=true
			spawn(Vector3(0,.04,-6),PI)
			game.story.say([["Ines:  There’s someone by the lift.",3.2]])
		if escort_z>=-2.:
			phase=EXIT
			game.story.say([["Ines:  We’re through. Call it now.",3.]])
	if not lift_closed and local.z < -2.6:
		lift_closed=true
		sound(panels.lift,"door.wav").play()
	if phase==BOARD and local.z>1.:
		phase=SAFE
		game.player.velocity=Vector3.ZERO
		game.player.enabled=false
		game.story.say([["Ines:  Mind her fingers.",2.],["Mara:  Don’t let go, Dad.",3.2]])
		sound(panels.lift,"door.wav").play()
	var opening := not lift_closed or phase==BOARD
	# Stay open if the player backs into the doorway.
	if not opening and absf(local.z+.2)<.65: opening=true
	door_fraction=move_toward(door_fraction,1. if opening else 0.,delta*.85)
	var width := .62+1.26*smoothstep(0.,1.,door_fraction)
	doors[0].position.x=-width
	doors[1].position.x=width
	if phase==SAFE:
		elapsed+=delta

		finished=elapsed>=5.4

# The belongings tags identify a cold drawer. The number changes on a fresh run.
const RACKS := [4.1,7.5,10.9]
var cold := 0
var drawers := []
var searched := {}
var honest := false
var transmission: AudioStreamPlayer3D
var alarm: OmniLight3D
var dial := 0.
var open_time := 0.

func build_records() -> void:
	cold=randi_range(0,2)
	signboard("PATIENT PROPERTY",Vector3(1.84,2.61,-14),-PI*.5,2.3)
	signboard("MORTUARY",Vector3(13.16,2.61,-34),PI*.5)
	fixture(7.5,-14)
	fixture(7.5,-34)
	alarm=lamp(Vector3(11.9,2.5,-34),Color("#fc4738"),.12,4.)
	for z in [-9,-18]:
		furnish("worn_metal_rack",Vector3(12.35,0,z),-PI*.5,Vector3(1.8,2.,.78))
		furnish("wooden_bookshelf_worn",Vector3(2.78,0,z),PI*.5,Vector3(1.72,1.9,.77))
	for x in [4.8,10.2]:
		furnish("metal_office_desk",Vector3(x,0,-10),PI,Vector3(1.78,.82,.78))
		furnish("modern_arm_chair_01",Vector3(x,0,-8.7),PI,Vector3(.75,1.,.75),.86)
		trolley(Vector3(x,0,-29.),.3)
		d.pages(ORIGIN+Vector3(x,.015,-15),6)
	for i in 3:
		var x: float = RACKS[i]
		var shelf := Vector3(x,0,-20.4)
		furnish("worn_metal_rack",shelf,0.,Vector3(1.92,2.,.72))
		var locker := point("seat"+str(i),shelf+Vector3(0,1.23,.56))
		signboard("SEAT   "+str(38+i),locker.position,0.,1.24)
		# Effects are gathered on the floor in front of their numbered racks.
		town.prop(self,"cardboard_box_01",shelf+Vector3(0,0,.8),1.3,Color("#867455"))
		town.prop(self,"trashbag",shelf+Vector3(.58,0,.68),.85,Color("#514943"))
		d.pages(ORIGIN+shelf+Vector3(0,.014,1.55),4)
		lamp(shelf+Vector3(0,1.85,1.1),Color("#ffce8d"),.9,3.)
		var body := Vector3(x,0,-40.3)
		block(body+Vector3(0,1.34,0),Vector3(3.29,2.68,2.7),rail,true)
		for y in [.44,1.31,2.18]:
			var tray: Node3D = d.group(self,body+Vector3(0,y,1.38))
			block(Vector3.ZERO,Vector3(3.12,.79,.07),steel,false,tray)
			d.rod(tray,Vector3(-.25,0,.09),Vector3(.25,0,.09),.035,"lead")
			if i==2 and y==.44:
				block(tray.position,Vector3(3.12,.79,.026),town.material(Color("#0c0e0e")))
				tray.position.z+=1.02
				block(Vector3(0,-.32,-.53),Vector3(3.,.05,1.06),steel,true,tray)
				town.invisible(ORIGIN+tray.position,Vector3(3.12,.79,.075))
			if y==1.31:
				drawers.append(tray)
				point("cold"+str(i),tray.position+Vector3.BACK*.14)
				town.enamel(tray,"B  /  0"+str(i+1),Vector3(-.98,.03,.063),0.,Vector2(.86,.29),Color("#ede7cf"))
				block(Vector3(0,-.34,-.67),Vector3(3.,.05,1.34),steel,false,tray)
				if i==cold:
					town.prop(tray,"vintage_radio_transceiver",Vector3(.12,-.31,-.57),.82,Color("#966e45"))
					d.stain(tray,"spatter",Vector3(-.44,-.303,-.68),Vector2(.8,.71),Color("#600906df"),true)
		lamp(body+Vector3(0,2.32,2.27),Color("#98c8de"),.87,3.8)
	transmission=sound(panels["cold"+str(cold)],"radio.wav",-10.)

func search(id: String) -> void:
	var index := int(id.right(1))
	if id.begins_with("seat"):
		if index==2:
			phase=MORGUE
			transmission.play()
			game.story.say([["My wedding ring. There’s still soap in the groove.",3.4],
				["Ines:  What does the little brass key say?",2.8],
				["Mortuary. B zero "+str(cold+1)+".",3.]])
		elif not searched.has(id):
			searched[id]=true
			game.story.say([["A child’s red mitten. Wrong seat." if index==1 else "These aren’t mine.",2.5]])
		return
	if searched.has(id): return
	searched[id]=true
	sound(panels[id],"locker-move.wav").play()
	var drawer: Node3D=drawers[index]
	create_tween().tween_property(drawer,"position:z",drawer.position.z+1.15,.84)
	if index!=cold:
		game.story.say([["Empty. The key says B 0"+str(cold+1)+".",2.5]])
		return
	transmission.stop()
	phase=PLAYBACK
	open_time=0.

func answer_mara(truth: bool) -> void:
	honest=truth
	phase=GUIDE
	escort.light_energy=2.
	escort.position.z=escort_z
	elapsed=0.
	var reply := "I heard myself die on that radio, love. I don’t know how I got here." if truth else "The train broke down. I walked the rest."
	var response := "Mara:  You came back for me anyway." if truth else "Mara:  I heard it too, Dad."
	game.story.say([[reply,4.],[response,3.],["Ines:  Stay by the glass. I’ll push her along this side.",4.]])

func ending() -> String:
	var end := "Mara turns your wedding ring round and round on your finger.\n“Does it hurt?”\n\nFor the first time since the train, you can feel her hand." if honest else "Mara hands you the ring. It slips straight through your palm.\n\nShe looks down at the lift floor.\n“I wish you’d told me.”"
	return "02:18   /   ST. ANNE’S\n\nThe ambulance lift reaches the street.\n\n"+end+"\n\nBelow Larch Street the train pulls away with thirty-eight passengers.\n\n[Enter]  Play again"
