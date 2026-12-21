extends Node3D
# Reuse the eight meshes from Infirmary.blend. Keep collision out of overhead fixtures.
const KIT := preload("res://infirmary.scn")
var meshes := {}
var finish := ShaderMaterial.new()
var town: Node
var d: Node
var rust: Material

func prepare(level: Node) -> void:
	town=level
	d=town.dressing
	rust=town.scanned("rusty_metal_04",Color("#925542"),2.)
	var kit := KIT.instantiate()
	for child in kit.get_children(): meshes[child.name]=child.mesh
	kit.free()
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D patina : repeat_enable, filter_linear_mipmap;
varying vec3 p;
void vertex(){p=VERTEX;}
void fragment(){
	vec2 uv=vec2(p.x+p.z*.55,p.y+p.z*.81);
	float dirt=texture(patina,uv*1.63).r;
	float wear=texture(patina,uv*7.7).g;
	ALBEDO=COLOR.rgb*(.43+.51*dirt+.29*wear);
	ROUGHNESS=.88-.22*dirt;
	if(COLOR.g>.53 && COLOR.r<.15) EMISSION=COLOR.rgb*1.7;
	if(COLOR.b>.51 && COLOR.g>.55 && COLOR.r>.5 && p.y>1.75) EMISSION=COLOR.rgb*2.7;
}
"""
	finish.shader=shader
	finish.set_shader_parameter("patina",preload("res://assets/patina.png"))

func put(id: String, p: Vector3, yaw := 0.) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh=meshes[id]
	m.position=p
	m.rotation.y=yaw
	m.material_override=finish
	m.visibility_range_end=34.
	add_child(m)
	if id not in ["Pendant","Shroud"]:
		var size := m.get_aabb().size
		size.y=minf(size.y,1.12)
		town.invisible(global_position+p+Vector3.UP*size.y*.5,size).rotation.y=yaw
	return m

func ink(text: String,p: Vector3,turn: float,w: float,h: float,color := "#e6dec1") -> void:
	town.letters(self,text,p,turn,Vector2(w,h),Color(color),.005)

func suspended(words: String,z: float) -> void:
	for x in [-1.12,1.12]:
		d.rod(self,Vector3(x,2.77,z),Vector3(x,3.01,z),.012,"steel")
	town.enamel(self,words,Vector3(0,2.56,z),0.,Vector2(2.94,.45),Color("#eee9cb"))
	ink("AMBULANCE LIFT   ↑",Vector3(0,2.56,z-.029),PI,2.48,.22)

func theatre(w: Node) -> void:
	var table := Vector3(-5.1,0,-17.24)
	put("Surgery",table,.13)
	put("Pendant",table)
	put("Monitor",table+Vector3(-1.43,0,.4),.52)
	put("Drip",table+Vector3(.58,0,-.94))
	put("Divider",Vector3(-3.03,0,-17.94),-1.34)
	put("Oxygen",Vector3(-2.51,0,-19.94),-PI*.5)
	put("Divider",Vector3(-10.56,0,-16.8),1.18)
	put("Wheelchair",Vector3(-11.98,0,-20.4),.64)
	w.lamp(table+Vector3(.16,1.93,.27),Color("#cbf5ea"),2.45,3.75)
	w.lamp(table+Vector3(-1.3,1.19,.8),Color("#56d7a7"),.4,1.8)
	d.stain(self,"spatter",table+Vector3(.02,.995,0),Vector2(.94,.49),Color("#511313f5"),true,.08)
	d.stain(self,"spatter",table+Vector3(.78,.011,.64),Vector2(1.34,1.16),Color("#530c07ee"),true,.6)
	ink("01",Vector3(-8.4,1.98,-21.88),0.,1.54,.99,"#832922")
	ink("OPERATING THEATRE",Vector3(-6.19,1.86,-21.87),0.,2.8,.22)
	for z in [-9.3,-11.6]:
		put("Drip",Vector3(-4.84,0,z))
	# Gas manifold with twin pressure gauges instead of office furniture.
	for x in [-3.6,-5.15,-9.86,-11.35]:
		put("Oxygen",Vector3(x,0,-41.37))
		d.rod(self,Vector3(x,1.35,-41.39),Vector3(x,2.43,-41.39),.035,"lead")
		d.rod(self,Vector3(x,1.86,-41.41),Vector3(x,1.86,-41.22),.15,"iron")
		d.rod(self,Vector3(x,1.86,-41.21),Vector3(x,1.86,-41.20),.123,"paper")
		d.rod(self,Vector3(x,1.86,-41.18),Vector3(x+.06,1.915,-41.18),.009,"red")
	for y in [2.4,2.65]:
		d.rod(self,Vector3(-12.88,y,-41.41),Vector3(-2.1,y,-41.41),.063,"rust")
		for x in [-12,-9,-6,-3]:
			d.rod(self,Vector3(x,y,-41.9),Vector3(x,y,-41.4),.04,"iron")

func ward(w: Node) -> void:
	prepare(w.town)
	suspended("<   THEATRE      /      ISOLATION   >",-5.77)
	suspended("<   GAS      /      MORTUARY   >",-25.68)
	put("Wheelchair",Vector3(-1.21,0,-5.92),.57)
	put("Drip",Vector3(1.46,0,-6.42))
	put("Monitor",Vector3(-1.48,0,-10.65),1.)
	put("Divider",Vector3(-1.45,0,-19.32),PI*.5)
	put("Oxygen",Vector3(-1.47,0,-29.),PI*.5)
	put("Wheelchair",Vector3(1.35,0,-31.85),-1.02)
	put("Drip",Vector3(-1.44,0,-39.4))
	for z in [-6.,-26.]:
		town.box(self,Vector3(0,.009,z),Vector3(2.35,.006,.094),rust)
	for z in [-10.,-24.,-38.]:
		# Distinct identification bands at the observation doors.
		var n := int((absf(z)-10.)/14.)+1
		var stripe: Material=town.scanned("green_metal_rust",Color(["#b66d36","#4d8c91","#96342c"][n-1]),1.)
		var p := Vector3(17.858,1.54,z+1.85)
		town.box(self,p,Vector3(.039,2.83,1.18),stripe)
		ink("0"+str(n),p+Vector3(-.031,.41,0),-PI*.5,1.04,.78)
		ink("ISOLATION",p+Vector3(-.031,-.23,0),-PI*.5,.92,.17)
		put("Drip",Vector3(17.38,0,z+2.86))
		for edge in [-.78,.78]:
			town.box(self,Vector3(17.73,1.14,z+edge),Vector3(.11,2.28,.074),w.steel)
		for y in [.31,.45,.59]:
			town.box(self,Vector3(17.742,y,z),Vector3(.05,.06,.93),w.rail)
		w.lamp(Vector3(16.95,2.16,z+1.84),Color("#e6bc89"),.84,2.8)
	put("Divider",Vector3(13.71,0,-12.56),1.48)
	put("Monitor",Vector3(13.67,0,-19.02),1.25)
	put("Wheelchair",Vector3(17.01,0,-22.18),-1.4)
	put("Oxygen",Vector3(17.46,0,-28.),-PI*.5)
	put("Divider",Vector3(13.82,0,-37.4),1.62)
	for z in [-17,-31]:
		put("Shroud",Vector3(13.9,.825,z),PI*.5)
	# Patient transfer lane and wheel tracks.
	for x in [14.86,15.23]:
		town.box(self,Vector3(x,.006,-23.9),Vector3(.063,.006,39.6),rust)
	for i in 12:
		var z := -6.5-i*2.97
		d.stain(self,"streaks",Vector3(14.86,.014,z),Vector2(.6,1.86),Color("#3618108d"),true,.11*sin(i))
	# Steel trays, hanging rails and a drain in cold storage.
	for x in [4.8,10.2]:
		put("Shroud",Vector3(x,.825,-29.),.3)
	for x in [4.1,7.5,10.9]:
		d.rod(self,Vector3(x,2.82,-41.86),Vector3(x,2.82,-26.12),.048,"steel")
		for z in [-38.,-33.,-29.]:
			d.rod(self,Vector3(x,3.,z),Vector3(x,2.81,z),.025,"iron")
		w.lamp(Vector3(x,1.45,-37.94),Color("#759baa"),.63,2.67)
	town.box(self,Vector3(7.5,.008,-36.57),Vector3(9.4,.01,.23),w.steel)
	for i in 44:
		town.box(self,Vector3(2.97+.21*i,.017,-36.57),Vector3(.092,.012,.17),w.rail)
	# A discarded shroud and fresh drag marks break the line of closed drawers.
	put("Shroud",Vector3(10.9,.146,-38.31),.02)
	d.stain(self,"spatter",Vector3(10.84,.012,-37.32),Vector2(1.38,.99),Color("#690e09ed"),true,.37)
	for i in 4:
		var pos := Vector3(9.97-.48*i,.01,-37.1+.94*i)
		d.stain(self,"spatter",pos,Vector2(.47,.67),Color("#530c07d5"),true,.68*i)
	for x in [4.1,7.5,10.9]:
		ink("B  /  0"+str(1+roundi((x-4.1)/3.4)),Vector3(x-.96,2.18,-38.871),0.,.78,.23,"#dbdac3")
		for side in [-1,1]:
			town.box(self,Vector3(x+1.52*side,1.31,-38.86),Vector3(.048,2.61,.045),w.steel)
	w.lamp(Vector3(10.8,.89,-37.69),Color("#f5a585"),1.,2.8)
	put("Drip",Vector3(11.98,0,-36.14))
	ink("COLD STORAGE   /   B",Vector3(2.14,2.,-34),PI*.5,4.2,.36)
	# Search room holds bundled patient effects.
	put("Wheelchair",Vector3(3.12,0,-11.55),1.1)
	put("Divider",Vector3(9.7,0,-7.2),-.23)
	for i in 3:
		var p := Vector3(4.1+3.4*i,0,-20.4)
		ink("0"+str(i+1),p+Vector3(0,2.52,-1.47),0.,1.,.51)
		d.stain(self,"streaks",p+Vector3(-.4,1.77,-1.475),Vector2(1.84,2.1),Color("#3a251486"))
	theatre(w)

func entrance(level: Node) -> void:
	prepare(level)
	# The imported hospital facade has its pavement 2 cm below the origin.
	var mark := Vector3(1.19,1.91,-5.43)
	for dims in [Vector3(.19,.62,.045),Vector3(.62,.19,.045)]:
		town.box(self,mark,dims,rust)
	ink("ST. ANNE’S   /   TRIAGE",Vector3(1.19,1.35,-5.41),0.,2.15,.22)
	ink("STAFF LIFT   >",Vector3(1.19,1.,-5.41),0.,1.42,.16,"#e7b373")
	town.box(self,Vector3(1.19,.76,-5.46),Vector3(2.42,.08,.23),rust)
	d.stain(self,"spatter",Vector3(1.19,.007,-4.75),Vector2(1.13,1.26),Color("#500907c9"),true)
	put("Wheelchair",Vector3(-2.45,0,2.7),.76)
	put("Drip",Vector3(-3.5,0,2.84))
	put("Divider",Vector3(-3.27,0,2.05),.13)
	put("Oxygen",Vector3(3.75,0,1.55))
	put("Monitor",Vector3(3.92,0,3.2),-.35)
	town.crossing.light(global_position+Vector3(1.2,2.36,-4.68),Color("#8cb6ba"),1.12,3.6)
