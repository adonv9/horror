extends Node3D

const Mood := preload("res://mood.gd")
const CELL := 3.2
const WALL_THICKNESS := 0.25
const CONTROL_DEPTH := 0.17
const LANES := [
	"###################",
	"#S....#.....#....X#",
	"#.###.#.###.#.....#",
	"#.#...#.#...#.....#",
	"#.#.###.#.#####.#.#",
	"#.#.....#...#...#.#",
	"#.#####.###.#.###.#",
	"#.....#...#.#.....#",
	"###.#.###.#.#####.#",
	"#K..#.....#.....#.#",
	"#...#####.#####.#.#",
	"#...A...#...#...#.#",
	"#.#####.###.#.###.#",
	"#.......T.........#",
	"####.####.#########",
	"###...........B.###",
	"###.............###",
	"###################",
]
const PISTOL_CELL := Vector2i(3, 13)
const AMMO_CELLS: Array[Vector2i] = [Vector2i(12, 13), Vector2i(3, 15)]

const MOVES := [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]

var stage := 1
var dressing := preload("res://dressing.gd").new()
var lanes := LANES
var locations := {}
var architecture := {}
var rooms: Node3D
var dressing_pages: Array[Vector3] = []
var markers := {}
var notes := {}
var gate: StaticBody3D
var batteries: Array[Node3D] = []
var medkits: Array[Node3D] = []
var pistol_pickup: Node3D
var cransh_pickup: Node3D
var ammo_pickups: Array[Node3D] = []


func _ready() -> void:
	lanes = LANES
	var sky := Environment.new()
	sky.background_mode = Environment.BG_COLOR
	sky.background_color = Color("#060910")
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color("#8499b4")
	sky.ambient_light_energy = 0.30
	sky.fog_enabled = true
	sky.fog_light_color = Color("#141c1b")
	sky.fog_density = .020
	sky.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	Mood.air(sky, true)
	var world := WorldEnvironment.new()
	world.environment = sky
	add_child(world)

	architecture.wall = scanned("painted_plaster_wall", Color("#8b918a"), .42)
	architecture.floor = scanned("worn_tile_floor", Color("#8d9290"), .5)
	architecture.ceiling = scanned("white_plaster_02", Color("#6d716c"), .4)
	architecture.trim = worn(Color("#4d5456"))
	architecture.pipe = worn(Color("#686a69"))
	architecture.sign = material(Color("#161c1f"))
	architecture.access_panel = material(Color("#92958a"))
	architecture.access_panel.albedo_texture = load("res://assets/station-panel.jpg")
	var random := RandomNumberGenerator.new()
	random.seed = 751

	for z in lanes.size():
		for x in lanes[z].length():
			var cell := Vector2i(x, z)
			if not walkable(cell):
				continue
			var symbol: String = lanes[z][x]
			if symbol != ".":
				locations[symbol] = cell
			var spot := at(cell)
			box(self, spot + Vector3.DOWN * 0.16, Vector3(CELL, 0.30, CELL), architecture.floor, true)
			box(self, spot + Vector3.UP * 3.02, Vector3(CELL, 0.20, CELL), architecture.ceiling, true)
			for offset: Vector2i in MOVES:
				if not has_wall(cell, offset):
					continue
				var tangent := Vector2i(-offset.y, offset.x)
				if not has_wall(cell - tangent, offset):
					add_wall_run(cell, offset, tangent)
				if (x * 7 + z * 3 + offset.x * 2 + offset.y) % 13 == 0:
					add_access_panel(spot, offset)
			if random.randf() < 0.21:
				ceiling_pipes(cell)
			if (x * 3 + z * 5) % 11 == 0:
				fixture(spot, Color("#7196ae"), 0.24)

	add_station_objectives()
	add_gate()
	add_street()
	add_child(dressing)


func add_station_objectives() -> void:
	add_start_room()
	rooms = preload("res://rooms.gd").new()
	add_child(rooms)
	make_sign("EXT.    NORTH STREET", at(locations.X) + Vector3(0, 2.38, -1.43), 0.0, Color("#84b2a1"))
	make_sign("LARCH STREET / LINE 04", at(locations.S) + Vector3(0, 2.36, -1.43), 0.0, Color("#9eb6b7"))
	make_sign("TRACTION POWER", at(locations.B) + Vector3(0, 2.38, -1.43), 0.0, Color("#c0ab82"))
	make_sign("02:17   •   NO SERVICE", at(Vector2i(1, 5)) + Vector3(-1.43, 2.31, 0), PI / 2.0, Color("#97a8a3"))
	make_sign("SERVICE ACCESS / 04", at(Vector2i(5, 1)) + Vector3(1.43, 2.31, 0), -PI / 2.0, Color("#91a09c"))
	fixture(at(locations.S), Color("#8598b5"), 0.53)
	fixture(at(Vector2i(5, 1)), Color("#983b35"), 0.39)
	fixture(at(locations.K), Color("#a07645"), 0.59)
	fixture(at(Vector2i(3,7)),Color("#c1ab83"),.23)
	fixture(at(Vector2i(1,7)),Color("#b2bfb7"),.23)
	make_object("K", Color("#eaa653"), Vector3(0, 0.88, -0.65))
	add_note("log", Vector3(-1.2, 1.48, .95), 0.0)
	add_note("warning", at(locations.K) + Vector3(-1.45, 1.48, 0), PI / 2.0)
	make_wall_control("B", Color("#cc4134"), Vector2i.UP)
	make_wall_control("X", Color("#b9473d"), Vector2i.RIGHT, 0.45)
	for cell in [
		Vector2i(1,4), Vector2i(2,9), Vector2i(7,13),
		Vector2i(13,11), Vector2i(17,4), Vector2i(5,5),
	]:
		add_battery(cell)
	for cell in [Vector2i(7, 5), Vector2i(17, 11), Vector2i(11, 5)]:
		add_medkit(cell)
	# On the way from the pass to the platform, before the breaker.
	make_sign("EQUIPMENT LOCKER", at(PISTOL_CELL) + Vector3(0, 2.36, 1.43), PI, Color("#b8af98"))
	pistol_pickup = add_supply_stand(PISTOL_CELL, Color("#9bafbc"))
	# The same gun the player ends up holding.
	var pistol := preload("res://pistol_prop.gd").make(false)
	pistol_pickup.add_child(pistol)
	cransh_pickup = station_stand(PISTOL_CELL,.88)
	cransh_pickup.add_child(preload("res://cransh_prop.gd").make(false))
	for cell: Vector2i in AMMO_CELLS:
		var pickup := add_supply_stand(cell, Color("#a69d6e"))
		ammo_pickups.append(pickup)
		var crate := (load("res://assets/real/ammo_box/ammo_box.gltf") as PackedScene).instantiate() as Node3D
		pickup.add_child(crate)
		crate.position.y = -.03
		weather(crate, Color("#a8a290"), .4, 1)


func add_battery(cell: Vector2i) -> void:
	var pickup := add_supply_stand(cell, Color("#d9a25d"))
	batteries.append(pickup)
	var pack := cells()
	pickup.add_child(pack)
	pack.rotation = Vector3(-PI * .5, .4, 0)
	pack.position.y = -.012
	var glint := OmniLight3D.new()
	glint.position = Vector3(0, .24, 0)
	glint.light_color = Color("#d9a25d")
	glint.light_energy = .22
	glint.omni_range = .8
	pickup.add_child(glint)


static func medkit(layer := 1) -> Node3D:
	var kit := (load("res://assets/real/medical_box/medical_box.gltf") as PackedScene).instantiate() as Node3D
	weather(kit, Color("#8d8270"), .35, layer)
	return kit


func add_medkit(cell: Vector2i) -> void:
	place_medkit(add_supply_stand(cell, Color.WHITE), at(cell))


# The lettering reads the right way up from the side you walk in from.
func place_medkit(pickup: Node3D, from: Vector3) -> void:
	medkits.append(pickup)
	var kit := medkit()
	kit.scale = Vector3.ONE * .60
	kit.position.y = -.03
	kit.rotation.y = atan2(from.x - pickup.position.x, from.z - pickup.position.z) + PI + .25
	pickup.add_child(kit)
	var glint := OmniLight3D.new()
	glint.position = Vector3(0, .34, 0)
	glint.light_color = Color("#b9cfc0")
	glint.light_energy = .26
	glint.omni_range = .9
	pickup.add_child(glint)


func add_supply_stand(cell: Vector2i, _color: Color) -> Node3D:
	return station_stand(cell,0.)


func station_stand(cell: Vector2i,lateral: float) -> Node3D:
	var pickup := Node3D.new()
	var wall_side := Vector2i.ZERO
	for side: Vector2i in MOVES:
		if has_wall(cell, side):
			wall_side = side
			break
	var out := Vector3(wall_side.x, 0, wall_side.y)
	var shelf := at(cell) + out * 1.18 + out.cross(Vector3.UP)*lateral
	pickup.position = shelf + Vector3.UP * 0.79
	add_child(pickup)
	if stage == 3:
		if wall_side == Vector2i.ZERO or (cell.x + cell.y) % 2 == 0:
			pickup.position.y = .020 if indoors(cell) else .035
		else:
			var steel := scanned("rusty_metal_04", Color("#736b60"), 1.2, false)
			var span := Vector3(.84,.046,.64) if out.z else Vector3(.64,.046,.84)
			box(self, shelf + out*.10 + Vector3.UP*.737, span, steel)
			for signum in [-1,1]:
				box(self, shelf + out*.34 + out.cross(Vector3.UP)*signum*.27 + Vector3.UP*.60, Vector3(.08,.23,.08), steel)
		return pickup
	# Whatever was to hand: a stool, a crate, stacked crates, a cupboard or a table.
	var turn := atan2(-out.x, -out.z)
	match (cell.x * 3 + cell.y * 2) % 5:
		0:
			prop(self, "metal_stool_01", shelf, .864).rotation.y = cell.x * 1.7
		1:
			prop(self, "wooden_crate_02", shelf, 1.0, Color("#7d705c")).rotation.y = turn + PI * .5
			pickup.position.y = .49
		2:
			for level in 2:
				prop(self, "plastic_crate_02", shelf + Vector3.UP * .25 * level, 1.0, Color("#6f7f83")).rotation.y = turn + PI + (.2 if level else -.05)
			pickup.position.y = .53
		3:
			prop(self, "painted_wooden_cabinet", shelf - out * .04, .85, Color("#77705f")).rotation.y = turn
			pickup.position.y = 1.03
		4:
			prop(self, "WoodenTable_01", shelf, .9, Color("#7d6b57")).rotation.y = turn
			pickup.position.y = .53
	return pickup


const PASSAGE_LENGTH := 16.
func add_street() -> void:
	build_passage(at(locations.X)+Vector3.FORWARD*1.6,false)

func build_passage(start: Vector3, street: bool) -> void:
	var tile := scanned("worn_tile_floor",Color("#878985"),.5)
	var plaster := scanned("painted_plaster_wall",Color("#807e74"),.42)
	var dado := scanned("long_white_tiles",Color("#455953"),.65)
	var steel := scanned("rusty_metal_04",Color("#6b6560"),.8)
	var center := start+Vector3.FORWARD*PASSAGE_LENGTH*.5
	box(self,center+Vector3.DOWN*.16,Vector3(3.2,.30,PASSAGE_LENGTH),tile,true)
	box(self,center+Vector3.UP*2.83,Vector3(3.6,.24,PASSAGE_LENGTH),plaster,true)
	for side in [-1,1]:
		var wall: Vector3 = center+Vector3.RIGHT*side*1.69
		box(self,wall+Vector3.UP*1.35,Vector3(.2,2.74,PASSAGE_LENGTH),plaster,true)
		box(self,wall+Vector3(-side*.115,.6,0),Vector3(.04,1.22,PASSAGE_LENGTH),dado)
		box(self,wall+Vector3(-side*.15,1.21,0),Vector3(.08,.055,PASSAGE_LENGTH),steel)
		for z in [-6,-2,2,6]:
			box(self,wall+Vector3(-side*.17,1.34,z),Vector3(.15,2.73,.19),steel)
	for z in [3.,11.5]:
		var spot := start+Vector3(0,2.65,-z)
		box(self,spot,Vector3(1.12,.12,.27),steel)
		for offset in [-.065,.065]:
			box(self,spot+Vector3(0,-.074,offset),Vector3(.98,.034,.036),material(Color("#c5dbd2"),2.))
		var lamp := OmniLight3D.new()
		lamp.position=spot+Vector3.DOWN*.24
		lamp.light_color=Color("#b2d8ca")
		lamp.light_energy=1.5
		lamp.omni_range=5.1
		add_child(lamp)
	enamel(self,"EXIT   /   LARCH STREET",center+Vector3(0,2.48,0),0.,Vector2(2.2,.46),Color("#c1ddbc"))
	if street:
		box(self,start+Vector3(0,1.35,.1),Vector3(3.2,2.74,.2),steel,true)
		for n in 21:
			box(self,start+Vector3(0,n*.123+.1,-.03),Vector3(3.16,.024,.05),steel)
	else:
		box(self,start+Vector3(0,1.35,-PASSAGE_LENGTH),Vector3(3.2,2.74,.2),steel,true)


func has_wall(cell: Vector2i, offset: Vector2i) -> bool:
	return (
		walkable(cell)
		and not walkable(cell + offset)
		and not (stage == 1 and cell == Vector2i(1,1) and offset == Vector2i.LEFT)
		# The platform is open to the track along its south side.
		and not (stage == 1 and cell.y == 16 and offset == Vector2i.DOWN)
		and not (lanes[cell.y][cell.x] == "X" and offset == Vector2i.UP)
	)


# A pair of pipes over this square, from inside one wall to inside the other.
# These squares already have a cable and pipe hanging across them.
var piped: Array[Rect2i] = [Rect2i(1, 6, 1, 1), Rect2i(7, 3, 1, 1), Rect2i(11, 8, 1, 1), Rect2i(17, 10, 1, 1), Rect2i(4, 1, 1, 1), Rect2i(5, 11, 1, 1), Rect2i(14, 7, 1, 1)]
func ceiling_pipes(cell: Vector2i) -> void:
	if cell.y >= 15 or Rect2i(13, 1, 5, 3).has_point(cell):
		return
	var best: Array = []
	for way: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
		var first := cell
		var last := cell
		while walkable(first - way):
			first -= way
		while walkable(last + way):
			last += way
		# Never out over the track or through the gate.
		if not has_wall(first, -way) or not has_wall(last, way):
			continue
		# No two runs may meet, and the hall has columns in the way.
		var strip := Rect2i(first, last - first + Vector2i.ONE)
		if strip.intersects(Rect2i(13, 1, 5, 3)) or piped.any(func(other: Rect2i) -> bool: return other.intersects(strip)):
			continue
		var cells := (last - first).x + (last - first).y + 1
		if best.is_empty() or cells < best[0]:
			best = [cells, first, last, way]
	if best.is_empty():
		return
	piped.append(Rect2i(best[1], best[2] - best[1] + Vector2i.ONE))
	var along := Vector3(best[3].x, 0, best[3].y)
	var aside := Vector3(along.z, 0, along.x)
	var middle: Vector3 = (at(best[1]) + at(best[2])) * .5 + aside * .85
	for line in [[0.0, 2.79, .13], [-.22, 2.70, .085]]:
		var pipe := long_pipe(self, middle + aside * line[0] + Vector3.UP * line[1], best[0] * CELL, line[2])
		if best[3].y:
			pipe.rotation.y = PI * .5


func add_wall_run(start: Vector2i, offset: Vector2i, tangent: Vector2i) -> void:
	var cells := 1
	while has_wall(start + tangent * cells, offset):
		cells += 1
	var length := CELL * cells
	var center := (at(start) + at(start + tangent * (cells - 1))) * 0.5
	center += Vector3(offset.x, 0, offset.y) * (CELL * 0.5)
	center.y = 1.43
	var size := Vector3(WALL_THICKNESS, 2.96, length) if offset.x else Vector3(length, 2.96, WALL_THICKNESS)
	box(self, center, size, architecture.wall, true)


func add_access_panel(spot: Vector3, offset: Vector2i) -> void:
	var direction := Vector3(offset.x, 0, offset.y)
	var panel := Node3D.new()
	panel.position = spot + direction * 1.44 + Vector3.UP * 1.47
	panel.rotation.y = atan2(-direction.x, -direction.z)
	add_child(panel)
	box(panel, Vector3.ZERO, Vector3(1.06, 1.06, 0.07), architecture.trim)
	var face := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.99, 0.99)
	face.mesh = quad
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	face.material_override = architecture.access_panel
	face.position.z = 0.041
	panel.add_child(face)


var fixtures: Array[Vector3] = []

func fixture(spot: Vector3, color: Color, strength: float) -> void:
	for other in fixtures:
		if other.distance_to(spot) < 4.5:
			return
	fixtures.append(spot)
	strength = minf(strength,.28) * 3.4
	# Parallel diffusers in a shallow steel tray, aligned with the passage.
	var glass := Node3D.new()
	add_child(glass)
	glass.position = spot + Vector3.UP * 2.795
	var cell := cell_at(spot)
	if not walkable(cell + Vector2i.RIGHT) and not walkable(cell + Vector2i.LEFT):
		glass.rotation.y = PI / 2
	var tray := box(self, glass.position + Vector3.UP * .075, Vector3(1.58,.10,.36), architecture.trim)
	tray.rotation.y = glass.rotation.y
	var tube := material(color,1.65)
	for side in [-1,1]:
		box(glass, Vector3(0,0,.082*side), Vector3(1.46,.052,.095), tube)
		box(tray, Vector3(.753*side,-.068,0), Vector3(.05,.07,.34), architecture.pipe)
	var light := OmniLight3D.new()
	light.position = glass.position + Vector3.DOWN * .18
	light.light_color = color
	light.light_energy = strength
	light.omni_range = 5.4
	Mood.lamp(light, 2.6)
	strength = light.light_energy
	add_child(light)
	var relay := AudioStreamPlayer3D.new()
	relay.unit_size = 2.4
	relay.max_distance = 7
	relay.volume_db = -12
	light.add_child(relay)
	lamps.append({"glass":glass,"broken":false,"bulb":light,"tube":tube,"power":strength,"timer":randf_range(1,9),"relay":relay,"dim":false})

var lamps: Array[Dictionary] = []

func _process(delta: float) -> void:
	for lamp in lamps:
		if lamp.broken:
			continue
		lamp.timer -= delta
		if lamp.timer <= 0:
			lamp.dim = not lamp.dim
			lamp.timer = randf_range(4,13)
			if lamp.dim:
				var take := randi_range(0,2)
				lamp.timer = [.39,.35,.46][take]
				lamp.relay.stream = [preload("res://assets/ballast0.wav"),preload("res://assets/ballast1.wav"),preload("res://assets/ballast2.wav")][take]
				lamp.relay.play()
			var level: float = lamp.power * (.08 if lamp.dim else 1.0)
			lamp.bulb.light_energy = level
			lamp.tube.emission_energy_multiplier = level * (2.7 if Mood.full() else 7.0)

func break_near(spot: Vector3) -> void:
	for lamp in lamps:
		if lamp.broken or lamp.glass.position.distance_to(spot) > .67:
			continue
		lamp.broken = true
		lamp.glass.hide()
		lamp.bulb.light_energy = 0
		lamp.relay.stream = preload("res://assets/real/sound/glass.wav")
		# Retain left/right direction but keep the shatter audible at every distance.
		lamp.relay.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		lamp.relay.attenuation_filter_db = 0
		lamp.relay.max_distance = 0
		lamp.relay.max_db = -7
		lamp.relay.volume_db = -8
		lamp.relay.pitch_scale = randf_range(.94,1.07)
		lamp.relay.play()
		var bits := CPUParticles3D.new()
		var shard := BoxMesh.new()
		shard.size = Vector3(.012,.036,.006)
		shard.material = material(Color("#aed9dd"),.72)
		bits.mesh = shard
		bits.amount = 32
		bits.one_shot = true
		bits.explosiveness = 1
		bits.spread = 85
		bits.direction = Vector3.DOWN
		bits.initial_velocity_min = .32
		bits.initial_velocity_max = 2.5
		bits.angular_velocity_max = 720
		bits.angular_velocity_min = -720
		bits.lifetime = .66
		bits.position = lamp.glass.position
		add_child(bits)
		bits.finished.connect(bits.queue_free)
		bits.restart()

func make_sign(caption: String, spot: Vector3, angle: float, color: Color) -> void:
	# Screwed flat to the wall.
	var sign := enamel(self, caption, spot - Vector3(sin(angle), 0, cos(angle)) * .026, angle, Vector2(2.42, .34), color)
	sign.add_to_group("signs")


# A painted steel sign: rusted panel, raised rim, rivets and cut-out letters.
static func enamel(parent: Node3D, words: String, spot: Vector3, angle: float, size: Vector2, ink: Color, ground: Material = null) -> Node3D:
	var root := Node3D.new()
	root.position = spot
	root.rotation.y = angle
	parent.add_child(root)
	box(root, Vector3.ZERO, Vector3(size.x, size.y, .04), ground if ground else scanned("green_metal_rust", Color("#5d6660"), .9))
	var rim := scanned("rusty_metal_04", Color("#6d665c"), 1.4)
	var lip := minf(.022, size.y * .09)
	for side in [-1, 1]:
		box(root, Vector3(0, side * (size.y - lip) * .5, .012), Vector3(size.x, lip, .05), rim)
		box(root, Vector3(side * (size.x - lip) * .5, 0, .012), Vector3(lip, size.y - lip * 2, .05), rim)
		for up in [-1, 1]:
			box(root, Vector3(side * (size.x * .5 - lip * 2.2), up * (size.y * .5 - lip * 2.2), .024), Vector3(.014, .014, .012), rim).rotation.z = .6
	var room := Vector2(size.x - lip * 7, size.y - lip * 4)
	var shift := 0.0
	if words.begins_with("<"):
		words = words.substr(1).strip_edges()
		var reach := room.y * .95
		var head := MeshInstance3D.new()
		var wedge := PrismMesh.new()
		wedge.size = Vector3(room.y * .8, reach * .62, .014)
		head.mesh = wedge
		head.material_override = worn(ink)
		head.rotation.z = PI * .5
		head.position = Vector3(-room.x * .5 + reach * .31, 0, .027)
		root.add_child(head)
		box(root, Vector3(-room.x * .5 + reach * .8, 0, .027), Vector3(reach * .42, room.y * .26, .014), head.material_override)
		shift = (reach * 1.15) * .5
		room.x -= reach * 1.15
	letters(root, words, Vector3(shift, 0, .026), 0, room, ink)
	return root


# Raised letters, always scaled to stay inside `room`.
static func letters(parent: Node3D, words: String, spot: Vector3, angle: float, room: Vector2, ink: Color, depth := .012) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	var mesh := TextMesh.new()
	mesh.font = preload("res://assets/real/font/BarlowCondensed-SemiBold.ttf")
	mesh.font_size = 64
	mesh.pixel_size = .01
	mesh.curve_step = 4.0
	mesh.depth = .01
	mesh.text = words
	var bounds := mesh.get_aabb()
	var fit := minf(room.x / maxf(bounds.size.x, .01), room.y / maxf(bounds.size.y, .01))
	item.mesh = mesh
	item.material_override = worn(ink)
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var face := Basis(Vector3.UP, angle)
	item.basis = face.scaled_local(Vector3(fit, fit, depth / .01))
	item.position = spot - face * (Vector3(bounds.get_center().x, bounds.get_center().y, 0) * fit)
	parent.add_child(item)
	return item


func make_wall_control(id: String, color: Color, wall: Vector2i, along_wall := 0.0) -> void:
	var direction := Vector3(wall.x, 0, wall.y)
	var tangent := Vector3(-wall.y, 0, wall.x)
	var inset := (CELL - WALL_THICKNESS - CONTROL_DEPTH) * 0.5
	var offset := direction * inset + tangent * along_wall + Vector3.UP * 1.05
	var control := make_object(id, color, offset)
	control.rotation.y = atan2(-direction.x, -direction.z)


func make_object(id: String, color: Color, offset: Vector3) -> Node3D:
	var marker := Node3D.new()
	marker.position = at(locations[id]) + offset
	add_child(marker)
	markers[id] = marker
	if id == "K":
		marker.position.y += .086
		marker.rotation.x = -.35
		var ink := material(Color("#122429"))
		box(marker,Vector3.ZERO,Vector3(.34,.21,.012),material(Color("#d8d1b3"),.17))
		box(marker,Vector3(0,.077,.007),Vector3(.336,.048,.002),material(Color("#a44818"),.24))
		box(marker,Vector3(-.111,-.002,.007),Vector3(.071,.088,.002),ink)
		for i in 24:
			box(marker,Vector3(-.045+i*.008,-.072,.008),Vector3(.002+(i%3)*.0015,.032,.002),ink)
		for line in [["LARCH    /    04",0,.078],["MAINTENANCE",.04,.023],["ACCESS   0217",.04,-.018]]:
			var label := Label3D.new()
			label.text = line[0]
			label.position = Vector3(line[1],line[2],.011)
			label.font = preload("res://assets/real/font/BarlowCondensed-SemiBold.ttf")
			label.font_size = 36
			label.pixel_size = .00078
			label.outline_size = 0
			label.modulate = Color.WHITE if line[2]>.05 else Color("#142328")
			marker.add_child(label)
		return marker
	else:
		# Child 1 is the status lamp. restore_power() recolours it.
		prop(marker, "power_box_01", Vector3(0, 0, -.03), 1.0, Color("#8e8d84"))
		box(marker, Vector3(.06, .275, .03), Vector3(.11, .045, .05), material(color, 0.55))
	var light := OmniLight3D.new()
	light.position = Vector3(0, 0.12, 0.28)
	light.light_color = color
	light.light_energy = 0.68
	light.omni_range = 2.1
	marker.add_child(light)
	return marker


func add_note(id: String, spot: Vector3, angle: float) -> void:
	var note := Node3D.new()
	note.position = spot
	note.rotation.y = angle
	add_child(note)
	notes[id] = note
	var board := (load("res://assets/real/clipboard/clipboard.gltf") as PackedScene).instantiate() as Node3D
	note.add_child(board)
	board.rotation.x = PI * .5
	weather(board, Color("#b3a68c"), .3, 1)
	# A printed sheet with ruled writing, clipped under the steel jaw.
	box(note, Vector3(0, -.026, .006), Vector3(.185, .235, .003), material(Color("#b9ae8f")))
	var ink := material(Color("#2a2d2c"))
	for i in 11:
		box(note, Vector3(-.012 * (i % 3), .062 - i * .017, .008), Vector3(.150 - .024 * (i % 3), .0032, .001), ink)
	var light := OmniLight3D.new()
	light.position = Vector3(0, .22, .34)
	light.light_color = Color("#d8b98a")
	light.light_energy = .30
	light.omni_range = 1.2
	note.add_child(light)


func add_gate() -> void:
	# The wall above the way out, which carries the sign.
	box(self, at(locations.X) + Vector3(0, 2.60, -CELL * .5), Vector3(CELL, .68, WALL_THICKNESS), architecture.wall, true)
	gate = StaticBody3D.new()
	gate.position = at(locations.X) + Vector3(0, 1.43, -1.02)
	add_child(gate)
	for x in range(-5, 6):
		box(gate, Vector3(x * 0.24, 0, 0), Vector3(0.045, 2.83, 0.07), architecture.pipe)
	for height in [-0.87, 0.07, 0.91]:
		box(gate, Vector3(0, height, 0), Vector3(2.68, 0.11, 0.14), architecture.trim)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.95, 2.83, 0.16)
	collider.shape = shape
	gate.add_child(collider)


func open_gate() -> void:
	markers.X.hide()
	gate.collision_layer = 0
	create_tween().tween_property(gate, "position:y", 4.65, 1.1)


func restore_power() -> void:
	if rooms:
		rooms.power_up()
	var green := Color("#73bd8d")
	var light: OmniLight3D = markers.B.get_child(-1)
	light.light_color = green
	var lamp: MeshInstance3D = markers.B.get_child(1)
	lamp.material_override = material(green, 0.6)
	var exit_light: OmniLight3D = markers.X.get_child(-1)
	exit_light.light_color = green
	var exit_lamp: MeshInstance3D = markers.X.get_child(1)
	exit_lamp.material_override = material(green, 0.6)
	fixture(at(locations.X), green, 0.82)


func walkable(cell: Vector2i) -> bool:
	return cell.y >= 0 and cell.y < lanes.size() and cell.x >= 0 and cell.x < lanes[0].length() and lanes[cell.y][cell.x] != "#"


func indoors(_cell: Vector2i) -> bool:
	return true


func at(cell: Vector2i) -> Vector3:
	return Vector3(cell.x * CELL, 0, cell.y * CELL)


# The first room sits outside the grid, west of the start tile. Creatures treat
# it as two extra cells on that row, wherever in the room the player stands.
func in_first_room(cell: Vector2i) -> bool:
	return stage == 1 and cell.y == 1 and cell.x in [-1, 0]


func cell_at(spot: Vector3) -> Vector2i:
	if stage == 1 and spot.x < 1.6 and spot.x > -4.4 and spot.z > .6 and spot.z < 5.8:
		return Vector2i(-1 if spot.x < -1.6 else 0, 1)
	return Vector2i(roundi(spot.x / CELL), roundi(spot.z / CELL))


func next_cell(start: Vector2i, finish: Vector2i) -> Vector2i:
	var queue: Array[Vector2i] = [start]
	var first := {start: start}
	var index := 0
	while index < queue.size():
		var current := queue[index]
		if current == finish:
			return first[current]
		index += 1
		for offset: Vector2i in MOVES:
			var candidate := current + offset
			if (walkable(candidate) or in_first_room(candidate)) and not first.has(candidate):
				first[candidate] = candidate if current == start else first[current]
				queue.append(candidate)
	return start


static func material(color: Color, emission := 0.0) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = color
	surface.roughness = 0.93
	if emission > 0.0:
		surface.emission_enabled = true
		surface.emission = color
		surface.emission_energy_multiplier = emission
	return surface


static func prop(parent: Node3D, id: String, at: Vector3, size := 1.0, tint := Color("#8c877c")) -> Node3D:
	var item := (load("res://assets/real/%s/%s.gltf" % [id, id]) as PackedScene).instantiate() as Node3D
	item.position = at
	item.scale = Vector3.ONE * size
	parent.add_child(item)
	weather(item, tint, .25, 1)
	return item


# One piece of a modular kit, centred on its own bounds. Meshes are shared.
static var kits := {}
static func piece(parent: Node3D, kit: String, part: String, at: Vector3, tint := Color("#8c877c"), centred := true) -> MeshInstance3D:
	if not kits.has(kit):
		kits[kit] = {}
		var scene := (load("res://assets/real/%s/%s.gltf" % [kit, kit]) as PackedScene).instantiate()
		for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			kits[kit][str(node.name).trim_prefix(kit + "_")] = node.mesh
		scene.free()
	var item := MeshInstance3D.new()
	item.mesh = kits[kit][part]
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in item.mesh.get_surface_count():
		var source := item.mesh.surface_get_material(i) as BaseMaterial3D
		var key := "%s/%d/%s" % [kit, source.get_instance_id(), tint.to_html()]
		if not kits.has(key):
			var surface := source.duplicate() as BaseMaterial3D
			surface.albedo_color = tint
			surface.metallic = minf(surface.metallic, .25)
			if "glass" in source.resource_name:
				surface.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
				surface.albedo_color = Color("#0b0f13")
				surface.roughness = .2
			kits[key] = surface
			# House fronts get the same rain and soot as everything else.
			if "facade" in kit and not "glass" in source.resource_name and surface.albedo_texture:
				var dirty := grimy(surface.albedo_texture, surface.normal_texture, surface.roughness_texture, tint.lightened(.08))
				dirty.set_shader_parameter("unwrapped", true)
				dirty.set_shader_parameter("fade", .55 if "apartments" in kit else .65)
				dirty.set_shader_parameter("dirt", 1.25)
				dirty.set_shader_parameter("gloss_mask", Vector4(0, 1, 0, 0))
				kits[key] = dirty
		item.set_surface_override_material(i, kits[key])
	var holder := item
	if centred:
		var pivot := MeshInstance3D.new()
		item.position = -item.mesh.get_aabb().get_center()
		pivot.add_child(item)
		holder = pivot
	holder.position = at
	parent.add_child(holder)
	return holder


# A scanned steel pipe along X, stretched to length.
static func long_pipe(parent: Node3D, center: Vector3, length: float, width: float, tint := Color("#8a6a55")) -> Node3D:
	var pipe := piece(parent, "modular_industrial_pipes_01", "pipe02", center, tint)
	pipe.rotation.z = PI * .5
	pipe.scale = Vector3(width / .21, length / 1.95, width / .21)
	pipe.add_to_group("pipes")
	return pipe


# A scanned surface laid over plain geometry in metres, with the dirt on top.
const PUDDLED := ["worn_tile_floor", "floor_tiles_06", "granite_tile", "old_linoleum_flooring_01", "cobblestone_floor_04", "asphalt_02", "concrete_pavement"]
static func scanned(id: String, tint: Color, tiles: float, world := true) -> ShaderMaterial:
	var key := "%s%s%f%s" % [id, tint.to_html(), tiles, world]
	if kits.has(key):
		return kits[key]
	var folder := "res://assets/real/tex/%s/" % id
	var surface := grimy(load(folder + "Diffuse.jpg"), load(folder + "nor_gl.jpg"), load(folder + "Rough.jpg"), tint.lightened(.26))
	surface.set_shader_parameter("tiles", tiles)
	surface.set_shader_parameter("fixed_to_world", world)
	surface.set_shader_parameter("bumps", 1.3)
	surface.set_shader_parameter("wet", 1.0 if id in PUDDLED and world else 0.0)
	kits[key] = surface
	return surface


static func grimy(skin: Texture2D, relief: Texture2D, gloss: Texture2D, tint: Color) -> ShaderMaterial:
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://grime.gdshader")
	surface.set_shader_parameter("albedo", skin)
	if relief:
		surface.set_shader_parameter("relief", relief)
	if gloss:
		surface.set_shader_parameter("gloss", gloss)
	surface.set_shader_parameter("clouds", preload("res://assets/real/clouds.png"))
	surface.set_shader_parameter("tint", tint)
	return surface


# Handheld items use their own layer so the torch beam cannot overexpose them.
static func handheld(mesh: MeshInstance3D) -> void:
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.layers = 2


# Tone scanned props down to the station's palette. There are no reflections
# down here, so full metal would render black.
static func weather(prop: Node3D, tint: Color, metal: float, layer := 2) -> void:
	for mesh: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.layers = layer
		for i in mesh.mesh.get_surface_count():
			var surface := mesh.mesh.surface_get_material(i).duplicate() as BaseMaterial3D
			# Keep clear covers clear, such as the glass on the clock and torch.
			if "glass" in surface.resource_name.to_lower() or surface.albedo_color.a < .99:
				surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				surface.albedo_color = Color(tint, .07)
				mesh.set_surface_override_material(i, surface)
				continue
			surface.albedo_color = tint
			surface.metallic = metal
			mesh.set_surface_override_material(i, surface)


# Two taped battery cells.
static func cells() -> Node3D:
	var pack := Node3D.new()
	for side in [-1, 1]:
		var cell := Node3D.new()
		cell.position.x = side * .0172
		cell.rotation.y = side * .9
		pack.add_child(cell)
		# radius, height, centre, colour, metal, gloss, wear texture
		for piece in [
			[.0165, .0475, 0.0, Color("#4a2016"), .05, .55], [.01662, .0105, .0165, Color("#8f7836"), .25, .45],
			[.01662, .0012, .0108, Color("#c3b890"), .0, .6], [.01662, .0012, -.0195, Color("#c3b890"), .0, .6],
			[.0158, .0530, 0.0, Color("#77756e"), .5, .5], [.0128, .0555, 0.0, Color("#5c5a55"), .5, .5], [.0050, .0605, .0015, Color("#8f8c83"), .5, .4],
		]:
			var mesh := MeshInstance3D.new()
			var tube := CylinderMesh.new()
			tube.top_radius = piece[0]
			tube.bottom_radius = piece[0]
			tube.height = piece[1]
			tube.radial_segments = 32
			mesh.mesh = tube
			mesh.position = Vector3(0, piece[2], 0)
			mesh.material_override = gear(piece[3], piece[4], piece[5])
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cell.add_child(mesh)
		for rim in [-.0240, .0240]:
			var ring := MeshInstance3D.new()
			var torus := TorusMesh.new()
			torus.inner_radius = .0146
			torus.outer_radius = .0170
			torus.rings = 32
			torus.ring_segments = 8
			ring.mesh = torus
			ring.position.y = rim
			ring.material_override = gear(Color("#77756e"), .5, .45)
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cell.add_child(ring)
		for line in [["D  1.5V", .0026, 22], ["HEAVY DUTY", -.0062, 13], ["+", .0165, 26]]:
			var label := Label3D.new()
			label.text = line[0]
			label.font = preload("res://assets/plex.ttf")
			label.font_size = line[2]
			label.pixel_size = .00026
			label.outline_size = 0
			label.modulate = Color("#b5aa84") if line[1] < .01 else Color("#2a1d10")
			label.position = Vector3(0, line[1], .0170)
			cell.add_child(label)
	return pack


static func gear(color: Color, metal: float, gloss: float, texture: Texture2D = null) -> ShaderMaterial:
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://gear.gdshader")
	surface.set_shader_parameter("tint", Vector3(color.r, color.g, color.b))
	surface.set_shader_parameter("metal", metal)
	surface.set_shader_parameter("gloss", gloss)
	if texture:
		surface.set_shader_parameter("skin", texture)
	return surface


static func worn(color: Color) -> ShaderMaterial:
	var key := "worn" + color.to_html()
	if not kits.has(key):
		var surface := grimy(preload("res://assets/patina.png"), null, null, color.lightened(.10))
		surface.set_shader_parameter("tiles", 1.3)
		surface.set_shader_parameter("rough", .8)
		surface.set_shader_parameter("metal", .25)
		surface.set_shader_parameter("dirt", .8)
		kits[key] = surface
	return kits[key]


static func textured(color: Color, tiles: Vector2) -> StandardMaterial3D:
	var surface := material(color)
	var image := Image.create_empty(96, 96, false, Image.FORMAT_RGB8)
	var random := RandomNumberGenerator.new()
	random.seed = 491
	for y in 96:
		for x in 96:
			var tile_x := x * int(tiles.x) % 96
			var tile_y := y * int(tiles.y) % 96
			var value := random.randf_range(0.56, 1.0)
			value *= 0.76 + 0.22 * sin(x * 0.091 + sin(y * 0.103))
			if tile_x < 6 or tile_y < 6:
				value *= 0.55
			image.set_pixel(x, y, Color(value, value, value * 0.97))
	image.generate_mipmaps()
	surface.albedo_texture = ImageTexture.create_from_image(image)
	return surface


static func box(parent: Node3D, spot: Vector3, size: Vector3, surface: Material, solid := false) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	item.mesh = mesh
	item.material_override = surface
	# Keep the flashlight depth pass off visible faces. Only solid walls get
	# recessed occluders, so the narrow sides cannot shade their own panels.
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if solid and size.y > 1.8 and maxf(size.x,size.z) >= 1.0:
		var shadow := MeshInstance3D.new()
		var core := BoxMesh.new()
		core.size = Vector3(maxf(.02,size.x-.19),size.y,maxf(.02,size.z-.19))
		shadow.mesh = core
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		item.add_child(shadow)
	item.position = spot
	parent.add_child(item)
	if solid:
		var body := StaticBody3D.new()
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collider.shape = shape
		item.add_child(body)
		body.add_child(collider)
	return item


func add_start_room() -> void:
	# A private maintenance bay west of the existing start tile.
	var center := Vector3(-1.3,0,3.2)
	box(self,center+Vector3.DOWN*.16,Vector3(5.8,.30,4.8),architecture.floor,true)
	box(self,center+Vector3.UP*3.02,Vector3(5.8,.20,4.8),architecture.ceiling,true)
	box(self,Vector3(-4.2,1.46,3.2),Vector3(.25,3,4.8),architecture.wall,true)
	for side in [-1,1]:
		box(self,center+Vector3(0,1.46,side*2.4),Vector3(5.8,3,.25),architecture.wall,true)
		box(self,Vector3(1.6,1.46,3.2+side*1.54),Vector3(.25,3,1.72),architecture.wall,true)
		box(self,Vector3(1.6,1.15,3.2+side*.69),Vector3(.33,2.3,.09),architecture.trim,true)
		long_pipe(self,center+Vector3(0,2.62,side*2.13),5.75,.13)
	box(self,Vector3(1.6,2.61,3.2),Vector3(.31,.73,1.42),architecture.trim,true)
	fixture(center+Vector3(-.44,0,0),Color("#cba77e"),.26)
	box(self,Vector3(-1.2,.43,1.25),Vector3(2.25,.12,.52),architecture.pipe,true)
	get_child(-1).hide()
	for x in [-1.79,-.61]:
		prop(self,"painted_wooden_bench",Vector3(x,0,1.23),1.0,Color("#77695c"))
	prop(self,"metal_toolbox",Vector3(-2.75,0,1.42),1.0,Color("#8b8172")).rotation.y = .5
	prop(self,"cardboard_box_01",Vector3(.98,0,4.95),1.0,Color("#83755f")).rotation.y = .35
	prop(self,"cardboard_box_01",Vector3(.93,.335,4.99),.82,Color("#786b58")).rotation.y = -.3
	var clock := prop(self,"wall_clock",Vector3(1.43,2.56,3.2),1.0,Color("#b5ad98"))
	clock.rotation.y = -PI * .5
	# The scanned hands rest at 10:10, so turn each one from there to 02:17.
	for hand in [["hours",2.283/12.0+.1514],["minute",17.0/60.0-.1597],["second",0.0]]:
		for node: Node3D in clock.find_children("*%s_hand*" % hand[0],"Node3D",true,false):
			node.rotation = Vector3(0,0,-TAU*hand[1])
	for i in 3:
		add_access_panel(Vector3(-2+i*1.14,0,4.0),Vector2i.DOWN)


func splash(hit: Vector3, direction: Vector3) -> void:
	dressing.blood(hit,direction)
	var spray := CPUParticles3D.new()
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bead := SphereMesh.new()
	bead.radius = .006
	bead.height = .023
	bead.radial_segments = 6
	bead.rings = 3
	bead.material = material(Color("#490507"))
	var mist := CPUParticles3D.new()
	var cloud := QuadMesh.new()
	cloud.size = Vector2(.18,.15)
	var tint := material(Color("#4b0807a2"))
	tint.albedo_texture = preload("res://assets/mist.png")
	tint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tint.vertex_color_use_as_albedo = true
	cloud.material = tint
	mist.mesh = cloud
	mist.one_shot = true
	mist.amount = 18
	mist.lifetime = .35
	mist.explosiveness = .94
	mist.gravity = Vector3.DOWN*4.2
	mist.direction = -direction
	mist.spread = 56
	mist.initial_velocity_min = .32
	mist.initial_velocity_max = 1.55
	mist.scale_amount_min = .24
	mist.scale_amount_max = 1.5
	mist.color_ramp = Gradient.new()
	mist.color_ramp.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	mist.position = hit
	add_child(mist)
	mist.finished.connect(mist.queue_free)
	mist.restart()
	spray.mesh = bead
	spray.amount = 68
	spray.one_shot = true
	spray.explosiveness = 1
	spray.direction = (-direction + Vector3.UP*.46).normalized()
	spray.spread = 53
	spray.initial_velocity_min = .7
	spray.initial_velocity_max = 3.1
	spray.gravity = Vector3.DOWN*8.6
	spray.particle_flag_align_y = true
	spray.scale_amount_min = .32
	spray.scale_amount_max = 1.32
	spray.lifetime = .81
	spray.position = hit - direction*.16
	add_child(spray)
	spray.finished.connect(spray.queue_free)
	spray.restart()

# Window transforms are in station space. Keep the glass separate from the
# permanent frames. Only a struck bay leaves the renderer's instance batch.
var windows: Array[Dictionary] = []

func glazing(parent: Node3D, center: Vector3, size: Vector3, finish: Material, recess := 0.0, angle := 0.0) -> void:
	var pane := box(parent,center,size,finish)
	pane.rotation.y = angle
	var pose := global_transform.affine_inverse() * pane.global_transform
	windows.append({"pose":pose,"half":size*.5,"node":pane,"recess":recess})


func strike_window(eye: Vector3, direction: Vector3, reach: float) -> bool:
	if windows.is_empty():
		return false
	var ray := PhysicsRayQueryParameters3D.create(eye, eye + direction*reach, 5)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	var stop := reach if hit.is_empty() else eye.distance_to(hit.position)
	var nearest := -1
	var start := to_local(eye)
	var travel := global_basis.inverse() * direction
	for i in windows.size():
		var pane := windows[i]
		var pose: Transform3D = pane.pose
		var incidence := pose.basis.z.dot(travel)
		if absf(incidence) < .001:
			continue
		var distance := (pose.origin-start).dot(pose.basis.z)/incidence
		if distance <= 0 or distance > reach or (distance-stop)*absf(incidence) > pane.recess + .01:
			continue
		var point := pose.inverse() * (start+travel*distance)
		if absf(point.x)>pane.half.x or absf(point.y)>pane.half.y:
			continue
		nearest = i
		reach = distance
	if nearest < 0:
		return false
	var broken: Dictionary = windows.pop_at(nearest)
	if broken.has("batch"):
		broken.batch.set_instance_transform(broken.index, Transform3D(Basis.from_scale(Vector3.ZERO),Vector3.ZERO))
	else:
		broken.node.free()
	glass_fragments(broken.pose,broken.half,start+travel*reach)
	return true


func glass_fragments(pose: Transform3D, half: Vector3, point: Vector3) -> void:
	var sound := AudioStreamPlayer3D.new()
	add_child(sound)
	sound.position = point
	sound.stream = preload("res://assets/real/sound/glass.wav")
	sound.unit_size = 6
	sound.volume_db = -8
	sound.max_db = -6
	sound.pitch_scale = randf_range(.89,1.15)
	sound.finished.connect(sound.queue_free)
	sound.play()
	var edge := material(Color(.55,.72,.76,.58))
	edge.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	edge.cull_mode = BaseMaterial3D.CULL_DISABLED
	edge.roughness = .17
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,edge)
	mesh.surface_set_normal(Vector3.BACK)
	for side in [-1,1]:
		for vertical in [true,false]:
			var width := half.y if vertical else half.x
			var offset := -width
			while offset < width:
				var end := minf(width,offset+randf_range(.045,.31))
				if randf()>.24:
					var peak := randf_range(offset,end)
					var depth := randf_range(.013,.18)
					for v in [Vector3(offset,0,0),Vector3(end,0,0),Vector3(peak,depth,.016)]:
						mesh.surface_add_vertex(Vector3(side*(half.x-v.y),v.x,v.z) if vertical else Vector3(v.x,side*(half.y-v.y),v.z))
				offset = end
	mesh.surface_end()
	var rim := MeshInstance3D.new()
	rim.mesh = mesh
	rim.transform = pose
	add_child(rim)
	var chips := CPUParticles3D.new()
	var shard := ImmediateMesh.new()
	shard.surface_begin(Mesh.PRIMITIVE_TRIANGLES,edge)
	shard.surface_set_normal(Vector3.BACK)
	for v in [Vector3(-.6,.6,0),Vector3(.1,-1,.2),Vector3(.65,.45,0)]:
		shard.surface_add_vertex(v)
	shard.surface_end()
	chips.mesh = shard
	chips.amount = 28
	chips.lifetime = .68
	chips.one_shot = true
	chips.explosiveness = 1
	chips.direction = Vector3.UP
	chips.spread = 108
	chips.initial_velocity_min = 1
	chips.initial_velocity_max = 3
	chips.scale_amount_min = .025
	chips.scale_amount_max = .09
	chips.angular_velocity_max = 640
	chips.position = point
	add_child(chips)
	chips.finished.connect(chips.queue_free)
	chips.emitting = true
