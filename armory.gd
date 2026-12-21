extends Node3D
# Each 4 m bay is both an architectural module and a pursuit waypoint.
var town: Node3D
var bays: Array[Vector2i] = []
var plaster: Material
var tile: Material
var steel: Material
var enamel: Material
var brass: Material
var paper: Material
var vent: Vector3
const Locker := preload("res://locker.gd")
var lockers: Array[Locker] = []
var zinc: Material
var iron: Material
const END := Vector2i(3,8)
const POSTS := [Vector2i(3,6), Vector2i(-3,4)]

func center(cell: Vector2i) -> Vector3:
	return Vector3(cell.x*4,0,-2-cell.y*4)

func block(parent: Node3D, p: Vector3, size: Vector3, mat: Material, solid := false) -> MeshInstance3D:
	return town.box(parent,p,size,mat,solid)

func signboard(parent: Node3D, p: Vector3, caption: String, width := 2.6) -> void:
	block(parent,p,Vector3(width,.4,.06),enamel)
	var label := Label3D.new()
	label.text = caption
	label.font_size = 56
	label.pixel_size = minf(.0038,width/(caption.length()*39.))
	label.modulate = Color("#f3e7c4")
	label.position = p + Vector3.BACK*.034
	parent.add_child(label)

func lamp(p: Vector3, tint: Color, power: float) -> void:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = tint
	l.light_energy = power
	l.light_specular = .14
	l.omni_range = 5.3
	l.distance_fade_enabled = true
	l.distance_fade_begin = 17
	l.distance_fade_length = 5
	add_child(l)

func build(station: Node3D) -> void:
	town = station
	plaster = town.scanned("painted_plaster_wall",Color("#aca995"),.44)
	tile = town.scanned("worn_tile_floor",Color("#888a84"),.6)
	steel = town.scanned("rusty_metal_04",Color("#595c60"),1.2)
	enamel = town.scanned("green_metal_rust",Color("#375963"),.8)
	brass = town.material(Color("#bc853e"))
	zinc = town.worn(Color("#8d9496"))
	iron = town.worn(Color("#43494b"))
	paper = town.worn(Color("#dcd5b3"))
	for i in 9: bays.append(Vector2i(0,i))
	for i in range(1,5):
		bays.append(Vector2i(i,6))
		bays.append(Vector2i(-i,4))
	for i in range(3,5):
		bays.append(Vector2i(i,5))
		bays.append(Vector2i(-i,5))
	for i in range(1,4): bays.append(Vector2i(i,8))
	for cell in bays:
		var p := center(cell)
		block(self,p+Vector3.DOWN*.16,Vector3(4,.3,4),tile,true)
		block(self,p+Vector3.UP*3.48,Vector3(4,.2,4),plaster)
		var across := cell.x != 0
		var tint := Color("#b2d8d6") if cell.x >= 0 else Color("#ffba7d")
		if cell in POSTS: tint = Color("#ff6542")
		var tray := block(self,p+Vector3.UP*3.28,Vector3(.44,.16,1.66),steel)
		if across: tray.rotation.y = PI*.5
		for side in [-1,1]:
			block(tray,Vector3(side*.12,-.1,0),Vector3(.065,.065,1.51),town.material(tint,1.25))
			block(tray,Vector3(side*1.52,-.08,0),Vector3(.09,.1,4),steel)
		if (cell.x+cell.y)%2==0 or cell in POSTS or cell==END:
			lamp(p+Vector3.UP*2.85,tint,1.45)
		for d in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
			if cell+d in bays or (cell==Vector2i.ZERO and d==Vector2i.UP): continue
			var wall := Node3D.new()
			add_child(wall)
			wall.position = p+Vector3(d.x*2,0,-d.y*2)
			wall.rotation.y = atan2(-float(d.x),float(d.y))
			if cell==END and d==Vector2i.DOWN:
				duct(wall)
				continue
			block(wall,Vector3(0,1.7,0),Vector3(4.01,3.4,.16),plaster,true)
			block(wall,Vector3(0,.61,.09),Vector3(4,1.22,.04),enamel)
			for h in [.1,1.24]:
				block(wall,Vector3(0,h,.12),Vector3(4,.075,.06),steel)
			if cell==Vector2i.ZERO and d.x==-1:
				signboard(wall,Vector3(0,1.88,.12),"P.D.   /   WEAPON ISSUE")
				town.prop(wall,"security_camera_02",Vector3(.92,2.52,.13),.88)
			elif cell==Vector2i(0,2) and d.x==1:
				door(wall,"Quartermaster")
			elif d.x and cell.x==0 and cell.y<3:
				cabinets(wall,cell.y==1)
			elif cell.x!=0 and d.y and abs(cell.x)>=2 and cell.y!=8:
				if cell.x>0: evidence(wall)
				else: cabinets(wall,false)
			elif d.x and abs(cell.x)==4:
				bench(wall)
			elif (cell.x==0 and d.x and cell.y in [3,5,7]) or (cell==END and d.x):
				door(wall,["RADIO","INTERVIEW  2","DUTY OFFICE","PLANT  04"][clampi((cell.y-3)/2,0,3)] if cell!=END else "PLANT  04")
			elif cell==Vector2i(0,8) and d.y==1:
				signboard(wall,Vector3(0,1.77,.16),"SERVICE   >")
			elif cell.y==8 and d.y==1 and cell.x==2:
				town.prop(wall,"worn_metal_rack",Vector3(0,0,.52),.95)
				town.prop(wall,"plastic_crate_02",Vector3(.34,.41,.53),.78)
				town.prop(wall,"cardboard_box_01",Vector3(-.27,.88,.51),.71)
				town.invisible(wall.global_position+Vector3(0,.95,.52),Vector3(1.9,1.9,.76))
			elif cell.y==8 and d.y==-1:
				bench(wall)
	for entry in [[Vector2i.ZERO,0.,"01    ARMORY"],[Vector2i(1,6),-PI*.5,"03    EVIDENCE"],[Vector2i(-1,4),PI*.5,"02    LOCKER ROOM"],[Vector2i(1,8),-PI*.5,"04    MAINTENANCE"]]:
		var frame := Node3D.new()
		add_child(frame)
		frame.rotation.y = entry[1]
		frame.position = center(entry[0])+frame.basis.z*1.96
		for s in [-1,1]:
			block(frame,Vector3(1.86*s,1.4,0),Vector3(.26,2.8,.29),steel,true)
		block(frame,Vector3(0,3.05,0),Vector3(4,.72,.28),steel,true)
		signboard(frame,Vector3(0,3,.17),entry[2],3.1)

func cabinets(w: Node3D, racks: bool) -> void:
	if not racks:
		for x in [-.66,.66]:
			var unit := Locker.new()
			unit.number = 31+lockers.size()
			unit.position = Vector3(x,0,1.33)
			w.add_child(unit)
			lockers.append(unit)
		return
	for i in 5:
		var x := (i-2)*.62
		block(w,Vector3(x,1.06,.39),Vector3(.61,2.12,.52),steel,true)
		block(w,Vector3(x,1.09,.665),Vector3(.57,2,.04),enamel)
		block(w,Vector3(x+.19,1.1,.71),Vector3(.04,.19,.055),iron)
		block(w,Vector3(x,1.64,.7),Vector3(.21,.08,.02),paper)
		for j in 3:
			var h := .53+j*.42
			block(w,Vector3(x,h,.82),Vector3(.57,.038,.26),steel)
			if (i+j)%3==0: continue
			var pistol := preload("res://pistol_prop.gd").make(false)
			w.add_child(pistol)
			pistol.position = Vector3(x,h+.12,.79)
			pistol.basis = Basis(Vector3.RIGHT,PI*.5)*Basis(Vector3.UP,-PI*.32)*pistol.basis
		for j in 6:
			block(w,Vector3(x-.25+j*.1,1.05,.96),Vector3(.015,1.9,.025),steel)
		block(w,Vector3(x,2,.81),Vector3(.59,.045,.36),steel)
		block(w,Vector3(x,.11,.81),Vector3(.59,.045,.36),steel,true)

func evidence(w: Node3D) -> void:
	for i in [-1,1]:
		block(w,Vector3(1.54*i,1.14,.42),Vector3(.07,2.28,.6),steel)
	for i in 4:
		var h := .17+i*.55
		block(w,Vector3(0,h,.42),Vector3(3.1,.06,.6),steel)
		for j in 4:
			if (j+i)%5==0: continue
			var p := Vector3((j-1.5)*.73,h+.23,.42)
			if (i*3+j)%4==1:
				town.prop(w,"cardboard_box_01",p-Vector3.UP*.2,.68).rotation.y = .08*i
				continue
			block(w,p,Vector3(.67,.4,.52),town.worn(Color("#ae855c") if j%2 else Color("#81705e")))
			block(w,p+Vector3.UP*.17,Vector3(.69,.08,.55),paper)
			block(w,p+Vector3.BACK*.264,Vector3(.2,.08,.015),paper)
			for k in 3:
				block(w,p+Vector3(-.024,.018-k*.017,.273),Vector3(.12-.02*k,.007,.002),enamel)
	var body: StaticBody3D = town.invisible(w.global_position+w.global_basis*Vector3(0,1.1,.42),Vector3(3.1,2.2,.6))
	body.rotation.y = w.rotation.y

func bench(w: Node3D) -> void:
	for s in [-1,1]:
		block(w,Vector3(s*1.1,.22,.52),Vector3(.1,.44,.47),steel)
	block(w,Vector3(0,.47,.52),Vector3(2.7,.1,.54),town.scanned("dark_wooden_planks",Color("#897560"),.8),true)
	block(w,Vector3(0,1.61,.14),Vector3(2.5,1.15,.09),steel)
	for j in 7:
		block(w,Vector3((j-3)*.31,1.6+.17*sin(j*4.),.2),Vector3(.26,.39,.01),paper).rotation.z = .14*cos(j)

func door(w: Node3D, title: String) -> void:
	block(w,Vector3(0,1.24,.15),Vector3(1.52,2.48,.15),steel)
	block(w,Vector3(0,1.18,.24),Vector3(1.32,2.36,.06),enamel)
	block(w,Vector3(.48,1.05,.29),Vector3(.092,.23,.036),iron)
	rod(w,Vector3(.48,1.08,.31),Vector3(.48,1.08,.37),.023,zinc)
	rod(w,Vector3(.48,1.08,.37),Vector3(.31,1.08,.37),.017,zinc)
	var plate := Vector3(0,1.68,.283)
	block(w,plate,Vector3(.69,.157,.025),iron)
	block(w,plate+Vector3.BACK*.014,Vector3(.653,.124,.006),town.material(Color("#c4bca3")))
	var label := Label3D.new()
	label.font = preload("res://assets/real/font/BarlowCondensed-SemiBold.ttf")
	label.font_size = 56
	label.pixel_size = .00161
	label.text = title.capitalize()
	label.outline_size = 0
	label.shaded = true
	label.modulate = Color("#080b0c")
	label.position = plate+Vector3.BACK*.019
	w.add_child(label)
	for x in [-.301,.301]:
		rod(w,plate+Vector3(x,0,.017),plate+Vector3(x,0,.021),.007,iron)
	for y in [.29,1.17,2.1]:
		rod(w,Vector3(-.669,y,.263),Vector3(-.669,y+.118,.263),.018,iron)

func rod(w: Node3D, a: Vector3, b: Vector3, radius: float, surface: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.radial_segments = 16
	mesh.height = a.distance_to(b)
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = surface
	piece.position = (a+b)*.5
	piece.basis = Basis(Quaternion(Vector3.UP,a.direction_to(b)))
	w.add_child(piece)

func duct(w: Node3D) -> void:
	vent = w.global_position
	# Carry the plaster, wainscot and rails under the service opening.
	for side in [-1,1]:
		block(w,Vector3(side*1.315,1.7,0),Vector3(1.37,3.4,.16),plaster,true)
	block(w,Vector3(0,.92,0),Vector3(1.26,1.84,.16),plaster,true)
	block(w,Vector3(0,3.21,0),Vector3(1.26,.38,.16),plaster)
	block(w,Vector3(0,.61,.09),Vector3(4,1.22,.04),enamel)
	for h in [.1,1.24]:
		block(w,Vector3(0,h,.12),Vector3(4,.075,.06),steel)
	# Flanged sheet-metal trunk. The last visible stretch is well beyond the exit trigger.
	for s in [-1,1]:
		block(w,Vector3(s*.61,2.43,-15),Vector3(.04,1.18,30.18),zinc)
		block(w,Vector3(0,2.43+s*.57,-15),Vector3(1.22,.04,30.18),zinc)
		block(w,Vector3(s*.663,2.43,.107),Vector3(.146,1.38,.05),iron)
		block(w,Vector3(0,2.43+s*.62,.107),Vector3(1.18,.14,.05),iron)
		for j in 17:
			var z := .14-j*1.65
			block(w,Vector3(s*.579,2.43,z),Vector3(.026,1.11,.044),iron)
			block(w,Vector3(0,2.43+s*.536,z),Vector3(1.15,.027,.044),iron)
		for j in 5:
			var k := (j-2)*.302
			for p in [Vector3(s*.676,2.43+k,.13),Vector3(k,2.43+s*.63,.13)]:
				rod(w,p,p+Vector3.BACK*.014,.015,zinc)
	# Progressively absorb the flashlight beyond the playable part of the duct.
	for i in 12:
		var shade := StandardMaterial3D.new()
		shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		shade.disable_fog = true
		shade.albedo_color = Color(0,0,0,.1+.075*i)
		block(w,Vector3(0,2.43,-8.-i*1.25),Vector3(1.19,1.11,.005),shade)
	# Wall-mounted ladder with stand-offs, anchor plates and knurled rungs.
	for side in [-1,1]:
		var x: float = side*.326
		for h in [.26,1.53]:
			block(w,Vector3(x,h,.125),Vector3(.127,.182,.04),iron)
			block(w,Vector3(x,h,.235),Vector3(.045,.054,.213),zinc)
			for offset in [-.061,.061]:
				rod(w,Vector3(x,h+offset,.145),Vector3(x,h+offset,.161),.015,zinc)
		rod(w,Vector3(x,.09,.338),Vector3(x,1.865,.338),.032,iron)
		rod(w,Vector3(x,1.865,.338),Vector3(side*.47,2.05,.338),.032,iron)
		rod(w,Vector3(side*.47,2.05,.338),Vector3(side*.47,2.47,.338),.03,iron)
		rod(w,Vector3(side*.47,2.47,.338),Vector3(side*.61,2.54,.12),.03,iron)
		for h in [1.97,2.06]:
			rod(w,Vector3(side*.47,h+.15,.338),Vector3(side*.47,h+.194,.338),.031,brass)
	for j in 6:
		var y := .267+j*.307
		rod(w,Vector3(-.33,y,.338),Vector3(.33,y,.338),.022,zinc)
		for side in [-1,1]:
			rod(w,Vector3(.275*side,y,.338),Vector3(.332*side,y,.338),.029,iron)
			for k in 5:
				var x: float = (.112+k*.023)*side
				rod(w,Vector3(x,y,.338),Vector3(x+.006,y,.338),.0235,iron)
	# Recessed maintenance light and an open louvered cover folded against the wall.
	block(w,Vector3(0,3.218,.17),Vector3(.86,.119,.2),iron)
	block(w,Vector3(0,3.182,.243),Vector3(.72,.058,.094),town.material(Color("#c8e8d6"),1.8))
	var cover := Node3D.new()
	w.add_child(cover)
	cover.position = Vector3(-.698,2.43,.16)
	cover.rotation.y = -PI+.17
	for s in [-1,1]:
		block(cover,Vector3(.596+s*.575,0,0),Vector3(.044,1.16,.045),iron)
		block(cover,Vector3(.596,s*.56,0),Vector3(1.15,.04,.045),iron)
	for i in 16:
		block(cover,Vector3(.596,-.5+i*.067,0),Vector3(1.12,.068,.018),zinc).rotation.x=.65
	lamp(w.position+Vector3(0,2.85,.64),Color("#c1e6db"),1.85)
	lamp(w.position+Vector3(0,2.57,-1.7),Color("#869ca7"),.23)
