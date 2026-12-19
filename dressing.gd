extends Node3D
# All positions for wall assemblies are local. +Z points into the passage.
var station
var rng := RandomNumberGenerator.new()
var paint := {}
var surfaces := {}
var jets: Array[Dictionary] = []
var fans: Array[Node3D] = []
var marks: Array[MeshInstance3D] = []
var knocks: AudioStreamPlayer3D
var heard := false

func finish(tint:Color, texture:Texture2D=null, metal:=0.0, rough:=.88) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color=tint
	m.albedo_texture=texture
	m.metallic=metal
	m.roughness=rough
	return m

func group(parent:Node3D,at:Vector3,angle:=0.0) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	root.position=at
	root.rotation.y=angle
	return root

func against(cell:Vector2i,side:Vector2i) -> Node3D:
	var normal := -Vector3(side.x,0,side.y)
	return group(self,station.at(cell)-normal*1.465,atan2(normal.x,normal.z))

func box(root:Node3D,p:Vector3,s:Vector3,mat:String,solid:=false) -> MeshInstance3D:
	return station.box(root,p,s,surfaces[mat],solid)

func mesh(root:Node3D,shape:Mesh,at:Vector3,material:Material) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh=shape
	item.material_override=material
	item.position=at
	item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(item)
	return item

func rod(root:Node3D,a:Vector3,b:Vector3,r:float,mat:String) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius=r
	shape.bottom_radius=r
	shape.radial_segments=12
	shape.height=a.distance_to(b)
	var item := mesh(root,shape,(a+b)*.5,surfaces[mat])
	item.quaternion=Quaternion(Vector3.UP,(b-a).normalized())
	return item

func stain(root:Node3D,kind:String,p:Vector3,s:Vector2,tint:Color,flat:=false,angle:=0.0) -> MeshInstance3D:
	var key := kind+tint.to_html()
	if not paint.has(key):
		var m:=finish(tint,load("res://assets/"+kind+".png"),0,.22 if kind=="damp" else .85)
		m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		paint[key]=m
	var q:=QuadMesh.new()
	q.size=s
	var item:=mesh(root,q,p,paint[key])
	item.rotation=Vector3(-PI/2 if flat else 0.,0.,angle)
	return item

func ring(root:Node3D,p:Vector3,r:float,thickness:float,mat:String) -> MeshInstance3D:
	var m:=TorusMesh.new()
	m.inner_radius=r-thickness
	m.outer_radius=r+thickness
	m.rings=32
	m.ring_segments=8
	var wheel:=mesh(root,m,p,surfaces[mat])
	wheel.rotation.x=PI/2
	return wheel

func _ready() -> void:
	station=get_parent()
	rng.seed=417+station.stage
	var patina:=preload("res://assets/patina.png")
	surfaces={
		"steel":finish(Color("#a5aeaf"),patina,.33),
		"rust":station.scanned("rusty_metal_04",Color("#8d7566"),1.4),
		"old":finish(Color("#685448"),preload("res://assets/wood.png")),
		"paper":finish(Color("#a59b83"),preload("res://assets/wood.png")),
		"iron":finish(Color("#282725"),null,.56,.58),
		"black":finish(Color("#0c0f0f")),
		"red":station.scanned("rusty_metal_04",Color("#a8382a"),2.2),
		"lead":finish(Color("#606363"),null,.43),
		"file":finish(Color("#76664a")),
	}
	# Seeded weathering keeps the same landmarks between deaths.
	for z in station.lanes.size():
		for x in station.lanes[z].length():
			var c := Vector2i(x,z)
			if not station.walkable(c) or not station.indoors(c): continue
			for side in station.MOVES:
				if not station.has_wall(c,side): continue
				var chance:=rng.randf()
				if chance<.36:
					var root:=against(c,side)
					stain(root,"mold",Vector3(rng.randf_range(-.62,.62),.44 if chance<.23 else 2.46,0),Vector2(rng.randf_range(1.05,2.1),1.24),Color("#142018da"))
					if chance>.26:
						stain(root,"streaks",Vector3(.1,2.06,.002),Vector2(1.25,2.06),Color("#45301f99"))
			if rng.randf()<.19:
				stain(self,"damp",station.at(c)+Vector3(.15,-.005,0),Vector2(2.5,1.66),Color("#101820ac"),true,rng.randf_range(-.7,.7))
			if rng.randf()<.14:
				pages(station.at(c),rng.randi_range(2,5))
	for thing in ([[Vector2i(8,13),Vector2i.DOWN,"metal_trash_can",.7,.36],[Vector2i(17,6),Vector2i.RIGHT,"utility_box_01",-.3,.24],[Vector2i(14,1),Vector2i.UP,"metal_trash_can",-.5,.36],[Vector2i(1,12),Vector2i.LEFT,"cardboard_box_01",.6,.32],[Vector2i(11,13),Vector2i.UP,"wooden_crate_02",0,.34],[Vector2i(5,10),Vector2i.RIGHT,"utility_box_01",.2,.24]] if station.stage==1 else []):
		clutter(thing[0],thing[1],thing[2],thing[3],thing[4])
	if station.stage==1:
		desk(station.at(station.locations.K)+Vector3(0,0,-.8))
		pipe(against(Vector2i(1,3),Vector2i.RIGHT))
		pipe(against(Vector2i(17,9),Vector2i.LEFT))
		fan(against(Vector2i(5,3),Vector2i.RIGHT))
		fan(against(Vector2i(9,8),Vector2i.RIGHT))
		rack(against(Vector2i(3,1),Vector2i.UP))
		rack(against(Vector2i(11,9),Vector2i.DOWN))
		rack(against(Vector2i(15,13),Vector2i.DOWN))
		stain(against(Vector2i(1,7),Vector2i.DOWN),"eye",Vector3(0,1.48,.01),Vector2(1.83,1.43),Color("#611b10ed"))
		stain(against(Vector2i(2,7),Vector2i.DOWN),"tally",Vector3(.32,1.46,0),Vector2(1.08,.72),Color("#afa591ce"))
		stain(against(Vector2i(5,5),Vector2i.DOWN),"palm",Vector3(.34,1.38,0),Vector2(.6,.64),Color("#571208ee"))
		stain(against(Vector2i(13,11),Vector2i.UP),"streaks",Vector3(-.6,.89,0),Vector2(1.27,1.8),Color("#4a130bcb"))
		# Cracked maintenance bay. Keep the doorway and player path clear.
		var back:=group(self,Vector3(-4.063,0,3.2),PI/2)
		rack(back)
		stain(self,"mold",Vector3(1.462,.32,4.52),Vector2(1.31,1.05),Color("#10170ce0")).rotation.y=-PI/2
		stain(self,"tally",Vector3(1.461,1.41,2.17),Vector2(.58,.42),Color("#bdb69cb0")).rotation.y=-PI/2
		pages(Vector3(.23,0,2.65),6)
		for spot in station.dressing_pages: pages(spot,7)
		drain(Vector3(-.47,0,3.33))
		cable(Vector3(-.55,0,3.2),PI/2,2.32,2.78)
		for c in [Vector2i(1,6),Vector2i(7,3),Vector2i(11,8),Vector2i(17,10)]:
			cable(station.at(c),0)
		for c in [Vector2i(4,1),Vector2i(5,11),Vector2i(14,7)]:
			cable(station.at(c),PI/2)
		for c in [Vector2i(1,3),Vector2i(5,3),Vector2i(9,8),Vector2i(17,9)]:
			drain(station.at(c))
		knocks=speaker(self,station.at(Vector2i(1,6))+Vector3(.95,1.92,0),preload("res://assets/real/sound/knock.wav"),-8.)
		for i in 7:
			stain(self,"spatter",station.at(Vector2i(1,11))+Vector3(rng.randf_range(-.3,.3),-.003,i*.57),Vector2(.48,.62),Color("#530c07ee"),true,i*.75)

func pages(center:Vector3,count:int) -> void:
	for i in count:
		var p := center+Vector3(rng.randf_range(-1,1),-.006+i*.0012,rng.randf_range(-.86,.86))
		box(self,p,Vector3(.203,.001,.285),"paper").rotation.y=rng.randf_range(-2,2)

func drain(p:Vector3) -> void:
	p.y = -.002
	box(self,p,Vector3(.64,.006,.42),"black")
	for i in 12:
		box(self,p+Vector3(.052*i-.287,.006,0),Vector3(.027,.01,.4),"rust")
	for z in [-.203,.203]:
		box(self,p+Vector3(0,.01,z),Vector3(.68,.012,.034),"steel")

func cable(p:Vector3,angle:float,half:=1.51,height:=2.73) -> void:
	var root:=group(self,p,angle)
	var a:=Vector3(-half,2.81,0)
	var sag:=rng.randf_range(.41,.78)
	for i in range(1,15):
		var t:=i/14.
		var b:=Vector3(half*2*t-half,2.81-sag*sin(t*PI),sin(6*t)*.1)
		rod(root,a,b,.018,"black")
		a=b
	station.long_pipe(root,Vector3(0,height,.32),half*2,.085)

func desk(p:Vector3) -> void:
	var root:=group(self,p)
	box(root,Vector3(0,.43,0),Vector3(1.82,.84,.79),"steel",true).hide()
	station.prop(root,"metal_office_desk",Vector3.ZERO,1.0,Color("#86857b")).scale=Vector3(.91,1.077,.85)
	for i in 5:
		box(root,Vector3(.586,.861+i*.018,-.015),Vector3(.28,.016,.345),"file" if i%2 else "paper").rotation.y=.22+rng.randf_range(-.12,.12)
	var lamp:=Vector3(-.61,.86,-.12)
	station.prop(root,"desk_lamp_arm_01",lamp,.62,Color("#6f665c")).rotation.y=1.2
	var glow:=SpotLight3D.new()
	glow.position=lamp+Vector3(.273,.41,.01)
	glow.rotation=Vector3(-1.04,-1.34,0)
	glow.spot_angle=52
	glow.spot_range=1.38
	glow.light_color=Color("#e6bc89")
	glow.light_energy=.34
	root.add_child(glow)
	box(root,Vector3(0,.899,.1),Vector3(.18,.024,.044),"iron").rotation.x=-.96
	stain(root,"spatter",Vector3(.24,.854,.2),Vector2(.49,.39),Color("#47120cdb"),true)
	stain(root,"palm",Vector3(-.24,1.39,-.658),Vector2(.73,.67),Color("#571813dc"))
	stain(root,"streaks",Vector3(.42,1.91,-.662),Vector2(1.12,2.1),Color("#2a211aa0"))
	pages(p+Vector3(.29,0,1.1),7)

func rack(root:Node3D) -> void:
	box(root,Vector3(0,.9,.24),Vector3(1.6,1.82,.46),"black",true).hide()
	for side in [-.46,.46]:
		station.prop(root,"worn_metal_rack",Vector3(side,0,.30),1.0,Color("#8a857a"))
		for shelf in [.44,.93,1.42]:
			if rng.randf()<.34: continue
			var box_size:=rng.randf_range(.80,1.05)
			station.prop(root,"cardboard_box_01",Vector3(side+rng.randf_range(-.14,.14),shelf+.015,.30),box_size,Color("#83755f")).rotation.y=rng.randf_range(-.35,.35)

# Wall-side props only. They stay out of the walking line and have no collision.
func clutter(cell:Vector2i,side:Vector2i,id:String,x:float,z:float,tint:=Color("#8c877c")) -> void:
	if not station.has_wall(cell,side): return
	var item: Node3D=station.prop(against(cell,side),id,Vector3(x,0,z),1.0,tint)
	if id=="metal_trash_can":
		item.position.x+=.52
		for part in item.find_children("metal_trash_can*","Node3D",true,false):
			if not "rust" in part.name: part.hide()

func fan(root:Node3D) -> void:
	# A dead ventilation unit on the wall, with the rust it has bled below it.
	var unit: Node3D=station.piece(root,"exterior_aircon_unit","rusted",Vector3(0,1.62,.23),Color("#85827a"))
	unit.scale=Vector3.ONE*1.25
	# Its pipe rises from the top of the unit into the ceiling.
	var shell:=AABB()
	for mesh:MeshInstance3D in ([unit] if unit.mesh else [])+unit.find_children("*","MeshInstance3D",true,false):
		var part:AABB=(root.global_transform.affine_inverse()*mesh.global_transform)*mesh.mesh.get_aabb()
		shell=part if not shell.size else shell.merge(part)
	station.long_pipe(root,Vector3(shell.get_center().x+.2,(shell.end.y+2.97)*.5,shell.get_center().z),2.97-shell.end.y,.07).rotation=Vector3.ZERO
	stain(root,"streaks",Vector3(0,.62,.012),Vector2(1.1,1.31),Color("#3b271dc4"))

func speaker(root:Node3D,p:Vector3,stream:AudioStream,db:float) -> AudioStreamPlayer3D:
	var source:=AudioStreamPlayer3D.new()
	source.stream=stream
	source.position=p
	source.volume_db=db
	source.max_distance=12
	source.unit_size=3.1
	source.max_db=-2
	root.add_child(source)
	return source

func pipe(root:Node3D) -> void:
	stain(root,"streaks",Vector3(.1,1.3,0),Vector2(1.86,2.95),Color("#442518bb"))
	for x in [-1.15,.84]:
		station.long_pipe(root,Vector3(x,1.48,.2),2.96,.25).rotation=Vector3.ZERO
	station.long_pipe(root,Vector3(-.155,1.45,.2),2.0,.22)
	for part in [["pipe08",Vector3(-.72,1.45,.26),.9],["pipe07",Vector3(.19,1.45,.22),.9]]:
		station.piece(root,"modular_industrial_pipes_01",part[0],part[1],Color("#8a6a55")).scale=Vector3.ONE*part[2]
	rod(root,Vector3(.19,1.45,.26),Vector3(.19,1.45,.52),.06,"rust")
	rod(root,Vector3(.19,1.45,.46),Vector3(.19,1.45,.54),.085,"iron")
	rod(root,Vector3(.19,1.45,.54),Vector3(.19,1.45,.545),.055,"black")
	rod(root,Vector3(-.72,1.45,.32),Vector3(-.72,1.45,.564),.031,"iron")
	ring(root,Vector3(-.72,1.45,.57),.22,.024,"red")
	for i in 3:
		box(root,Vector3(-.72,1.45,.57),Vector3(.032,.42,.028),"red").rotation.z=i*PI/3
	var tip:=Vector3(.19,1.45,.56)
	var jet:=CPUParticles3D.new()
	jet.emitting=false
	jet.position=tip
	jet.amount=64
	jet.lifetime=1.28
	jet.direction=Vector3(0,.055,1)
	jet.spread=15
	jet.gravity=Vector3(.18,.83,-1.7)
	jet.initial_velocity_min=1.45
	jet.initial_velocity_max=2.56
	jet.angular_velocity_min=-92
	jet.angular_velocity_max=92
	jet.scale_amount_min=.65
	jet.scale_amount_max=1.13
	var growth:=Curve.new()
	growth.add_point(Vector2(0,.1))
	growth.add_point(Vector2(.65,.94))
	growth.add_point(Vector2(1,1))
	jet.scale_amount_curve=growth
	var fade:=Gradient.new()
	fade.set_color(0,Color(1,1,1,.34))
	fade.set_color(1,Color(1,1,1,0))
	jet.color_ramp=fade
	var fog:=QuadMesh.new()
	fog.size=Vector2(1.64,1.64)
	var mist:=finish(Color("#778381"),preload("res://assets/mist.png"))
	mist.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mist.billboard_mode=BaseMaterial3D.BILLBOARD_PARTICLES
	mist.billboard_keep_scale=true
	mist.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	fog.material=mist
	jet.mesh=fog
	jet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(jet)
	jets.append({"source":speaker(root,tip,preload("res://assets/steam.wav"),-4),"jet":jet,"time":0.0,"armed":true})

func tick(delta:float,player:Node3D) -> void:
	if station.rooms: station.rooms.tick(delta,player)
	for fan_node in fans:
		fan_node.rotation.z+=delta*.44
	if knocks and not heard and player.position.distance_to(station.at(Vector2i(1,4)))<1.6:
		heard=true
		knocks.play()
	for leak in jets:
		var distance:=player.global_position.distance_to(leak.source.global_position)
		leak.time-=delta
		if distance>8: leak.armed=true
		if leak.armed and leak.time<=0 and distance<3.36:
			leak.time=15.
			leak.source.play()
			leak.armed=false
		leak.jet.emitting=leak.time>11.86 and leak.time<14.74

func pause_effects(paused:bool) -> void:
	for leak in jets:
		leak.source.stream_paused=paused
		leak.jet.speed_scale=0. if paused else 1.
	if knocks: knocks.stream_paused=paused

func blood(hit:Vector3,direction:Vector3) -> void:
	var drop:=Vector3(hit.x,-.003+rng.randf_range(0,.002),hit.z)
	var size:=rng.randf_range(.41,.89)
	marks.append(stain(self,"spatter",drop,Vector2(size,size*1.41),Color("#700906f5"),true,rng.randf_range(-PI,PI)))
	var query:=PhysicsRayQueryParameters3D.create(hit,hit+direction*2.15,1)
	var result:=get_world_3d().direct_space_state.intersect_ray(query)
	if not result.is_empty() and absf(result.normal.y)<.2:
		var splat:=stain(self,"spatter",result.position+result.normal*.009,Vector2(.86,.95),Color("#620705ef"))
		splat.look_at(splat.global_position+result.normal,Vector3.UP,true)
		marks.append(splat)
	while marks.size()>25:
		marks.pop_front().queue_free()
