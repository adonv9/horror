extends "res://station.gd"

# Stage 2 of the story: the block above Larch Street at night.
# "," is road and "_" is pavement. Everything else that is not "#" is indoors,
# apart from S, where you come out.
const TOWN_LANES := [
	"#############################",
	"####_,_####O..#J#####_,_#####",
	"####_,_####...#.#####_,_#####",
	"####_,_#####.##.#####_,_#####",
	"####_,_####..R..T####_,_#####",
	"####_,_####.....#####_,_#####",
	"####_,_######E#######_,_#####",
	"#____,________________,_____#",
	"#,,,,,,,,,,,,,,,,,,,,,,,,,,,#",
	"#,,,,,,,,,,,,,,,,,,,,,,,,,,,#",
	"#_,_________,,,__##,,,####,_#",
	"#_,_#.....#_,,,__##,,,####,_#",
	"#_,_#.....#_,,,_#_______##,_#",
	"#_,_#.....#_,,,,,_______##,_#",
	"#_,_####.##_,,,,,_______##,_#",
	"#_,_,,,,,,,,,,,,,_______##,_#",
	"#_,_#######_,,,_#_______##,_#",
	"#_,_#######_,,,__##,,,####,_#",
	"#_,_________,,,__##,,,####,_#",
	"#,,,,,,,,,,,,,,,,,,,,,,,,,,,#",
	"#____________S______________#",
	"#############################",
]
# The only ways between indoors and outdoors.
const DOORWAYS := [
	[Vector2i(13, 7), Vector2i(13, 6)],
	[Vector2i(7, 10), Vector2i(7, 11)],
	[Vector2i(8, 15), Vector2i(8, 14)],
]
const SHOP := Rect2i(5, 11, 5, 4)
const SOUND := "res://assets/real/sound/"
const FLATS := "modular_urban_apartments_facade"
const BRICK := "modular_factory_facade"
const MOONLIT := 4
const STREET_CARS := [
	preload("res://sedan_black.scn"),
	preload("res://sedan_blue.scn"),
	preload("res://sedan_beige.scn"),
]
const CALL := [
	["Ines?  It’s me. Can you hear me?", 2.4],
	["I hear you. I checked for a pulse. I swear I checked.", 3.2],
	["Mara’s here with me. St. Anne’s, across the bridge.", 3.6],
	["They copy her voice. Wait for two knocks. Answer once.\nThree knocks, keep quiet.", 4.7],
	["The yard keys are in the cell. Don’t go back out front.", 3.5],
	["Hang on. Who’s there with you?", 2.4],
]
const ARRIVAL := [
	["Grocery on the left. She said to wait by the till.", 4.3],
	["Still 02:17.     [Tab]  Check lead", 2.6],
]

enum {ARRIVED, RINGING, CALLING, DARK, HUNTED, LEAVING}

var step := ARRIVED
var clock := 0.0
var payphone: Node3D
var cell_gate: Node3D
var gate_lock := Node3D.new()
var cell_doll: Node3D
var cell_key: Node3D
var back_door: Node3D
var bell: AudioStreamPlayer3D
var receipt := false
var desk_checked := false
var relayed := false
var relay: Node3D
var taps := 0
var next_tap := 0.
var signal_click: AudioStreamPlayer3D
var static_noise: AudioStreamPlayer3D
var hiss: AudioStreamPlayer3D
var inside: Array[Dictionary] = []
var shop_lamps: Array[Dictionary] = []
var red: OmniLight3D
var fan_blades: Node3D
var shop_bell: AudioStreamPlayer3D
var in_shop := false
var watcher: Node3D
var omen: Node3D
var watched := 0.0
var outside := Node3D.new()
var crossing := preload("res://crossing.gd").new()
var batches := {}
var taken := {}
var girl: Node3D = preload("res://still.gd").new()
var yard: Node3D = preload("res://yard.gd").new()
var game_node: Node
var street_lights: Array[OmniLight3D] = []
var street_light_level := 1.0


func _init() -> void:
	stage = 3


func indoors(cell: Vector2i) -> bool:
	return walkable(cell) and not lanes[cell.y][cell.x] in [",", "_", "S"]


func _ready() -> void:
	lanes = TOWN_LANES
	add_child(outside)
	var sky := Environment.new()
	var clouds := ShaderMaterial.new()
	clouds.shader = preload("res://village_sky.gdshader")
	clouds.set_shader_parameter("clouds",load("res://assets/real/sky/kloppenheim_02_puresky.hdr"))
	sky.sky = Sky.new()
	sky.sky.sky_material = clouds
	sky.background_mode = Environment.BG_SKY
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color("#718ba2")
	sky.ambient_light_energy = .085
	sky.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	sky.fog_enabled = false
	sky.fog_light_color = Color("#071314")
	sky.fog_density = 0.0
	sky.fog_sky_affect = .15
	Mood.air(sky,true)
	sky.adjustment_contrast = 1.035
	if Mood.full():
		sky.sdfgi_enabled = true
		sky.sdfgi_cascades = 4
		sky.sdfgi_min_cell_size = .35
		sky.sdfgi_read_sky_light = false
		sky.sdfgi_energy = .65
	var world := WorldEnvironment.new()
	world.environment = sky
	add_child(world)
	# Moonlight only touches what is out of doors.
	var moon := DirectionalLight3D.new()
	moon.rotation = Vector3(-.85, .65, 0)
	moon.light_color = Color("#a3b9ba")
	moon.light_energy = .086
	moon.light_cull_mask = MOONLIT
	add_child(moon)

	architecture.trim = scanned("dark_wooden_planks", Color("#6a5848"), .8)
	architecture.pipe = worn(Color("#686a69"))
	architecture.sign = material(Color("#191b1b"))
	for z in lanes.size():
		for x in lanes[z].length():
			var cell := Vector2i(x, z)
			if walkable(cell) and not lanes[z][x] in [".", ",", "_"]:
				locations[lanes[z][x]] = cell
	build_rooms(false)
	build_rooms(true)
	rng_larch.seed=217
	build_block()
	outside.add_child(crossing)
	crossing.setup(self)
	build_square()
	build_street_mood()
	build_newspapers()
	decay()
	build_shop()
	build_lobby()
	build_office()
	build_cell()
	build_back_door()
	yard.town = self
	outside.add_child(yard)
	yard.build(at(locations.T) + Vector3(1.3, 0, 0))
	girl.station = self
	add_child(girl)
	flush_batches()
	for item: GeometryInstance3D in outside.find_children("*", "GeometryInstance3D", true, false):
		item.layers |= MOONLIT
	add_child(dressing)


func build_rooms(shop: bool) -> void:
	if shop:
		architecture.wall = scanned("white_plaster_02", Color("#8d8674"), .4)
		architecture.floor = scanned("floor_tiles_06", Color("#8f8a7e"), .45)
		architecture.ceiling = scanned("white_plaster_02", Color("#5d5950"), .4)
	else:
		architecture.wall = scanned("painted_plaster_wall", Color("#8f8872"), .4)
		architecture.floor = scanned("worn_tile_floor", Color("#858078"), .5)
		architecture.ceiling = scanned("white_plaster_02", Color("#6b675c"), .4)
	for z in lanes.size():
		for x in lanes[z].length():
			var cell := Vector2i(x, z)
			if not indoors(cell) or SHOP.has_point(cell) != shop:
				continue
			box(self, at(cell) + Vector3.DOWN * .16, Vector3(CELL, .30, CELL), architecture.floor, true)
			box(self, at(cell) + Vector3.UP * 3.02, Vector3(CELL, .20, CELL), architecture.ceiling, true)
			for side: Vector2i in MOVES:
				var tangent := Vector2i(-side.y, side.x)
				if has_wall(cell, side) and not (has_wall(cell - tangent, side) and indoors(cell - tangent)):
					add_wall_run(cell, side, tangent)
					panelling(cell, side, tangent, shop)


# Dark boards to waist height in the station, a plain skirting in the shop.
func panelling(start: Vector2i, side: Vector2i, tangent: Vector2i, shop: bool) -> void:
	var count := 1
	while has_wall(start + tangent * count, side) and indoors(start + tangent * count):
		count += 1
	var middle := (at(start) + at(start + tangent * (count - 1))) * .5 + Vector3(side.x, 0, side.y) * 1.465
	var long := CELL * count - .25
	var size := func(deep: float, high: float) -> Vector3: return Vector3(deep, high, long) if side.x else Vector3(long, high, deep)
	if shop:
		box(self, middle + Vector3.UP * .07, size.call(.03, .15), architecture.trim)
		return
	box(self, middle + Vector3.UP * .52, size.call(.026, 1.04), scanned("wooden_panels", Color("#575a47"), .62))
	box(self, middle + Vector3.UP * 1.06, size.call(.055, .05), architecture.trim)
	box(self, middle + Vector3.UP * .08, size.call(.045, .16), architecture.trim)


# --- Finding a way -----------------------------------------------------------

func passage(from: Vector2i, to: Vector2i) -> bool:
	if not walkable(to) or taken.has(to):
		return false
	# The shelving runs right across this column of the shop.
	if from.x == 8 and to.x == 8 and mini(from.y, to.y) in [11, 12]:
		return false
	if indoors(from) == indoors(to):
		return true
	return [from, to] in DOORWAYS or [to, from] in DOORWAYS


func next_cell(start: Vector2i, finish: Vector2i) -> Vector2i:
	var queue: Array[Vector2i] = [start]
	var first := {start: start}
	var index := 0
	var best := start
	while index < queue.size():
		var current := queue[index]
		index += 1
		if current == finish:
			return first[current]
		# Someone standing in a blocked cell is still worth walking up to.
		if (current - finish).length_squared() < (best - finish).length_squared():
			best = current
		for offset: Vector2i in MOVES:
			var candidate := current + offset
			if not first.has(candidate) and passage(current, candidate):
				first[candidate] = candidate if current == start else first[current]
				queue.append(candidate)
	return first[best]


# The back passage ends in a door, so its east side is left open.
func has_wall(cell: Vector2i, offset: Vector2i) -> bool:
	if cell == Vector2i(16, 4) and offset == Vector2i.RIGHT:
		return false
	return super(cell, offset)


# --- Out of doors ------------------------------------------------------------

# Repeated kit parts are drawn together, a few streets at a time.
func stamp(kit: String, part: String, place: Transform3D, tint: Color, outdoors := true) -> void:
	var zone := Vector2i(floori(place.origin.x / 16.0), floori(place.origin.z / 16.0))
	var key := [kit, part, tint, zone, outdoors]
	if not batches.has(key):
		batches[key] = []
	batches[key].append(place)


func flush_batches() -> void:
	var dressed := {}
	for key: Array in batches:
		var look := [key[0], key[1], key[2]]
		if not dressed.has(look):
			var sample := piece(self, key[0], key[1], Vector3.ZERO, key[2], false)
			var mesh: ArrayMesh = sample.mesh.duplicate()
			for i in mesh.get_surface_count():
				var old := sample.get_surface_override_material(i)
				if key[0] in [FLATS,BRICK] and str(key[1]).begins_with("wall_"):
					var original := sample.mesh.surface_get_material(i) as StandardMaterial3D
					if original:
						var wall := original.duplicate() as StandardMaterial3D
						wall.albedo_color=key[2]
						old=plaster(wall)
				mesh.surface_set_material(i, old)
			dressed[look] = mesh
			sample.free()
		if key[1].begins_with("window_centered_") and dressed[look].get_surface_count()>1:
			window_batch(dressed[look],1,batches[key])
			continue
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = dressed[look]
		many.instance_count = batches[key].size()
		for i in many.instance_count:
			many.set_instance_transform(i, batches[key][i])
		var item := MultiMeshInstance3D.new()
		item.multimesh = many
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(outside if key[4] else self).add_child(item)
	batches.clear()


# The square sits above three pitched lanes. Grid centres, paving and collision
# all use the same height, including enemy spawn and pursuit waypoints.
const RISE := 1.42
const PLAZA := Rect2i(17,12,7,5)
const ASCENTS := [Rect2i(15,13,2,3),Rect2i(19,10,3,2),Rect2i(19,17,3,2)]

func is_ramp(cell: Vector2i) -> bool:
	for area: Rect2i in ASCENTS:
		if area.has_point(cell): return true
	return false

func at(cell: Vector2i) -> Vector3:
	var p := super(cell)
	if PLAZA.has_point(cell):
		p.y = RISE
	elif is_ramp(cell):
		var progress := cell.x-15 if cell.x<17 else mini(cell.y-10,18-cell.y)
		p.y = RISE*(progress+.5)/2.
	return p

func hill_square() -> void:
	invisible(Vector3(64,RISE*.5,44.8),Vector3(22.4,RISE,16))
	for i in ASCENTS.size():
		var area: Rect2i = ASCENTS[i]
		var uphill: Vector3 = [Vector3.RIGHT,Vector3.BACK,Vector3.FORWARD][i]
		var mid := area.get_center()
		var centre := Vector3(mid.x*CELL,RISE*.5,mid.y*CELL)
		if i==0: centre.x-=CELL*.5
		else: centre.z-=CELL*.5
		var axis := Vector3.UP.cross(uphill)
		var rot := Basis(axis, -atan2(RISE,CELL*2.))
		var length := Vector2(CELL*2.,RISE).length()
		var size := Vector3(length,.26,CELL*3) if i==0 else Vector3(CELL*3,.26,length)
		var origin := centre-rot.y*.13
		invisible(origin,size).basis=rot
		if i==0:
			for side in [-1,1]:
				invisible(centre+axis*side*4.78,Vector3(length,.54,.2)).basis=rot
	for foot in [Vector3(47.06,.15,40.31),Vector3(52.5,1.36,40.31),Vector3(58.9,RISE,37.28),Vector3(69.44,RISE,37.28)]:
		invisible(foot+Vector3.UP*2,Vector3(.22,4,.22))

func build_block() -> void:
	# Blender meshes follow the same 3.2 m grid as the interaction and collision map.
	var hillside := preload("res://larch_hill.scn").instantiate()
	var surfaces := {
		"Road":village_tile(false), "Clay":village_tile(true),
		"Path":scanned("concrete_pavement", Color("#989288"),.46),
		"Curb":scanned("concrete_pavement",Color("#a3a5a3"),.9),
		"Cream":scanned("white_plaster_02",Color("#ddd2ba"),.32),
		"Mint":scanned("white_plaster_02",Color("#9daea5"),.34),
		"Ochre":scanned("white_plaster_02",Color("#cdab89"),.34),
		"Stone":scanned("concrete_pavement",Color("#999684"),.72),
		"Lime":scanned("white_plaster_02",Color("#baab94"),.61),
		"Slate":scanned("granite_tile",Color("#78776b"),.85),
		"Wood":scanned("dark_wooden_planks",Color("#7f6553"),.62),
		"Shutter":scanned("green_metal_rust",Color("#44635e"),.6),
		"Rust":scanned("rusty_metal_04",Color("#934b32"),.57),
		"Iron":worn(Color("#323738")), "Light":material(Color("#10181a")), "Pane":material(Color("#10181a")),
		"Shadow":material(Color("#08090b")), "Water":material(Color("#172626"),.09)
	}
	# Keep pane edges behind the plaster reveal instead of sharing its depth.
	for kind in ["Light","Pane"]:
		surfaces[kind].grow = true
		surfaces[kind].grow_amount = -.006
	for item: MeshInstance3D in hillside.get_children():
		var kind := item.name.get_slice("_",0)
		if surfaces.has(kind): item.material_override=surfaces[kind]
		item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	outside.add_child(hillside)
	var middle := at(Vector2i(14, 11))
	invisible(middle + Vector3.DOWN * .51, Vector3(150, 1, 130))
	for z in lanes.size():
		for x in lanes[z].length():
			var cell := Vector2i(x, z)
			if not walkable(cell) or indoors(cell):
				continue
			for side: Vector2i in MOVES:
				var next := cell + side
				if next.x < 1 and z in [7, 8, 9, 10, 18, 19, 20] or next.x > 27 and z in [7, 8, 9, 10, 18, 19, 20] or next.y < 1:
					continue
				if not walkable(next) or indoors(next):
					house(cell, side)
	hill_square()
	road_ends()
	for i in range(1, 4):
		for row in [[7, Vector2i.UP], [10, Vector2i.DOWN], [18, Vector2i.UP], [20, Vector2i.DOWN]]:
			house(Vector2i(1 - i, row[0]), row[1])
			house(Vector2i(27 + i, row[0]), row[1])
		for column in [[4, Vector2i.LEFT], [6, Vector2i.RIGHT], [21, Vector2i.LEFT], [23, Vector2i.RIGHT]]:
			house(Vector2i(column[0], 1 - i), column[1])
	var barriers := [[0.35, 8.5, PI * .5, 4], [27.65, 8.5, PI * .5, 4], [0.35, 19, PI * .5, 3], [27.65, 19, PI * .5, 3], [5, .4, 0.0, 3], [22, .4, 0.0, 3]]
	for line in barriers:
		for i in line[3] * 2:
			var along: float = (i - line[3] + .5) * 1.62
			var spot := Vector3(line[0] * CELL, .03, line[1] * CELL) + (Vector3(0, 0, along) if line[2] > 0 else Vector3(along, 0, 0))
			prop(outside, "concrete_road_barrier_02", spot, 1.0, Color("#8d8a82")).rotation.y = line[2] + .07 * sin(i * 2.7 + line[0])
		invisible(Vector3(line[0] * CELL, 1.5, line[1] * CELL), Vector3(.6, 3, CELL * 5) if line[2] > 0 else Vector3(CELL * 4, 3, .6))
	street_wear()


func street_wear() -> void:
	# Repairs, oil, drainage and worn paint break up the large road planes.
	var repair := scanned("asphalt_02", Color("#505961"), .42)
	var oil := material(Color("#202932"))
	var drain := material(Color("#303538"))
	for patch in [[2.3, 8.15, 2.4, .45], [6.8, 8.9, 3.0, .62], [12.4, 8.25, 2.0, .52], [21.0, 9.0, 3.7, .52], [4.1, 19.1, 2.1, .40], [16.4, 19.3, 3.2, .62], [25.0, 19.0, 2.4, .45]]:
		box(outside, Vector3(patch[0] * CELL, -.011, patch[1] * CELL), Vector3(patch[2], .008, patch[3]), repair)
	for stain in [[9.5, 9.15], [17.0, 7.9], [24.5, 9.2], [7.4, 19.2], [13.5, 18.9], [22.6, 19.3]]:
		box(outside, Vector3(stain[0] * CELL, -.006, stain[1] * CELL), Vector3(1.05, .004, .38), oil)
	for gutter in [[4.8, 7.05], [11.3, 10.02], [23.8, 7.05], [26.2, 10.02], [3.7, 18.05], [18.5, 20.02]]:
		box(outside, Vector3(gutter[0] * CELL, .004, gutter[1] * CELL), Vector3(.65, .006, .24), drain)
		for slot in 4:
			box(outside, Vector3((gutter[0] - .21 + slot * .14) * CELL, .009, gutter[1] * CELL), Vector3(.022, .005, .17), material(Color("#666b6b")))


# Sparse pools of cold light give the empty street a readable path through the dark.
func build_street_mood() -> void:
	var iron := material(Color("#1b2429"), .35)
	var glass := material(Color("#b9d1da"), .08)
	glass.emission_enabled = true
	glass.emission = Color("#d0e7f1")
	glass.emission_energy_multiplier = 1.5
	for spot in [Vector2(2.1, 20.2), Vector2(9.2, 10.2), Vector2(12.1, 20.2), Vector2(14.65, 17.65), Vector2(11.4, 12.2), Vector2(14.65, 10.1), Vector2(11.3, 18.0), Vector2(25.8, 10.2)]:
		var base := Vector3(spot.x * CELL, .02, spot.y * CELL)
		box(outside, base + Vector3.UP * 1.65, Vector3(.085, 3.3, .085), iron)
		box(outside, base + Vector3.UP * 3.32, Vector3(.30, .055, .30), iron)
		var globe := MeshInstance3D.new()
		var orb := SphereMesh.new()
		orb.radius = .17
		orb.height = .34
		globe.mesh = orb
		globe.material_override = glass
		globe.position = base + Vector3.UP * 3.49
		outside.add_child(globe)
		var light := OmniLight3D.new()
		light.position = base + Vector3.UP * 3.32
		light.light_color = Color("#a6c5d5")
		light.light_energy = 1.1
		light.omni_range = 8.0
		light.shadow_enabled = false
		outside.add_child(light)
		street_lights.append(light)
		invisible(base + Vector3.UP * 1.65, Vector3(.2, 3.3, .2))
func set_street_lights(value: float) -> void:
	street_light_level = value
	for light in street_lights:
		light.light_energy = 1.1 * value


func build_newspapers() -> void:
	var paper := material(Color("#9a9b91"))
	var ink := material(Color("#252b2b"))
	var pages := []
	var marks := []
	for spot in [Vector2(3.4, 19.7), Vector2(6.7, 19.2), Vector2(10.2, 20.1), Vector2(13.1, 19.4), Vector2(18.9, 19.2), Vector2(22.2, 20.1), Vector2(7.7, 8.6), Vector2(13.4, 8.2), Vector2(21.3, 9.1), Vector2(16.8, 12.3)]:
		var base := Vector3(spot.x * CELL, .018, spot.y * CELL)
		var turn := Basis(Vector3.UP, spot.x * 2.13)
		pages.append(Transform3D(turn.scaled_local(Vector3(.38, .003, .52)), base))
		marks.append(Transform3D(turn.scaled_local(Vector3(.30, .001, .035)), base + turn * Vector3(0, .003, -.19)))
		for row in 4:
			for column in [-.085, .085]:
				marks.append(Transform3D(turn.scaled_local(Vector3(.12, .001, .012)), base + turn * Vector3(column, .003, -.09 + row * .075)))
	var cube := BoxMesh.new()
	pour(cube, paper, pages)
	pour(cube, ink, marks)


# One front, one cell wide. Neighbouring cells share a style so they read as a
# building rather than a row of tiles.
func house(cell: Vector2i, side: Vector2i) -> void:
	if cell == locations.S and side == Vector2i.DOWN: return
	# These lots use complete PolyNeast buildings in place of the old fronts.
	if side==Vector2i.DOWN and cell.y==20 and (cell.x in range(1,12) or cell.x in range(15,28)): return
	if cell.y in range(11,18) and ((cell.x==1 and side==Vector2i.LEFT) or (cell.x==27 and side==Vector2i.RIGHT)): return
	var normal := -Vector3(side.x, 0, side.y)
	var edge := at(cell) - normal * 1.6
	if is_ramp(cell):
		edge.y = RISE
		detail("stone",edge-Vector3.UP*RISE*.5-normal*.12,Vector3(.32,RISE,CELL) if side.x else Vector3(CELL,RISE,.32))
	var run := cell.x if side.x == 0 else cell.y
	var police := side == Vector2i.UP and cell.y == 7 and cell.x >= 11 and cell.x <= 16
	var shop := side == Vector2i.DOWN and cell.y == 10 and cell.x >= 5 and cell.x <= 9
	var entrance := [cell, cell + side] in DOORWAYS
	var lot := posmod(floori((run + side.x * 2 + side.y) / 4.0) * 5 + (3 if side.y > 0 else 0) + side.x * 2 + (cell.y if side.y else cell.x), 7)
	if shop:
		lot = 1
	var kit: String = BRICK if police or shop or lot in [2,5] else FLATS
	var tint: Color = [Color("#93857a"), Color("#8a6f62"), Color("#85817a"), Color("#968b78"), Color("#7b6a60"), Color("#7c8083"), Color("#6f6763")][lot]
	tint = tint.lightened(.42)
	if police:
		tint = Color("#bca88c")
	var floors := 2
	# Use the fixed street coordinate as a salt. On north-south roads
	# the old expression collapsed to 12 * run, repeating the same bay.
	var street := cell.x if side.x else cell.y
	var pick := posmod(run * 5 + street * 3 + lot + side.x, 6)
	var tall := floors * 3.0
	var open := entrance or shop
	if not open:
		invisible(edge - normal * .2 + Vector3.UP * 2, Vector3(CELL, 4, .4) if side.x == 0 else Vector3(.4, 4, CELL))
	var front := Transform3D(Basis(Vector3.UP, atan2(normal.x, normal.z)), edge)
	if cell.x>0 and cell.x<28 and cell.y>=1 and cell.y<=20:
		bay(front,abs(run*7+street*11+lot),open or cell == locations.S,tall)
	var trim := Color("#6a655e") if kit == FLATS else Color("#8a8a86")
	var way_up: bool = lanes[clampi(cell.y, 0, 21)][clampi(cell.x, 0, 28)] == "S"
	if shop:
		pass
	elif way_up:
		panel(front, kit, "wall_standard_standard_01", 0, tint)
	elif entrance:
		panel(front, kit, "wall_door_centered_large_01" if police else "wall_door_centered_small_01", 0, tint)
	elif police:
		panel(front, kit, "wall_window_centered_large_02", 0, tint)
		panel(front, kit, "window_centered_large_02", 0, trim)
	elif kit == BRICK:
		if pick == 0:
			panel(front, kit, "wall_door_centered_large_01", 0, tint)
			panel(front, kit, "door_centered_large_01", 0, Color("#6c7468"))
		elif pick in [1, 3]:
			panel(front, kit, "wall_standard_standard_01", 0, tint)
			shutter(front, pick == 3)
		elif pick == 2:
			panel(front, kit, "wall_door_centered_small_01", 0, tint)
			panel(front, kit, "door_centered_small_01", 0, Color("#75695a"))
		else:
			panel(front, kit, "wall_window_centered_medium_01", 0, tint)
			panel(front, kit, "window_centered_medium_01", 0, trim)
	elif pick in [1, 4]:
		panel(front, kit, "wall_door_centered_small_01", 0, tint)
		panel(front, kit, "door_centered_small_01", 0, trim)
	else:
		panel(front, kit, "wall_window_centered_small_01", 0, tint)
		panel(front, kit, "window_centered_small_01", 0, trim)
	if kit == BRICK:
		if not open and not way_up and pick in [1, 3, 4, 5]:
			panel(front, kit, "base_standard_standard_01", 0, trim)
		panel(front, kit, "cornice01_standard_standard_01", 2.95, trim)
		panel(front, kit, "crown_standard_standard_01", tall - .1, trim)
	else:
		panel(front, kit, "cornice_standard_standard_01", 2.9, tint)
		panel(front, kit, "crown_standard_standard_01", tall, trim)



func village_tile(roof: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://village_tile.gdshader")
	mat.set_shader_parameter("grain",load("res://assets/real/tex/concrete_pavement/Diffuse.jpg"))
	mat.set_shader_parameter("stains",load("res://assets/real/tex/rusty_metal_04/Diffuse.jpg"))
	mat.set_shader_parameter("roof",roof)
	return mat


# A lamp behind a blind: dim, and dark where the moon would otherwise whiten it.
func glow(color: Color) -> StandardMaterial3D:
	var surface := material(color, .30)
	surface.albedo_color = color * .12
	return surface


func pour(mesh: Mesh, surface: Material, places: Array) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, places[i])
	var item := MultiMeshInstance3D.new()
	item.multimesh = many
	item.material_override = surface
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	outside.add_child(item)


func panel(front: Transform3D, kit: String, part: String, height: float, tint: Color) -> void:
	stamp(kit, part, front * Transform3D(Basis.from_scale(Vector3(CELL / 3.0, 1, 1)), Vector3(CELL * .5, height, 0)), tint)


func shutter(front: Transform3D, tagged: bool) -> void:
	stamp("rollershutter_window_01", "graffiti" if tagged else "rollershutter_window_01", front * Transform3D(Basis.from_scale(Vector3(1.25, 1.22, .55)), Vector3(0, .30, 0)), Color("#8b8a84"))


func invisible(at_point: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.position = at_point
	body.add_child(collider)
	add_child(body)
	return body


# A prop with a collider, which also keeps creatures from walking through it.
func obstacle(id: String, spot: Vector3, turn: float, size: Vector3, tint: Color, scale_by := 1.0) -> Node3D:
	var item := prop(outside, id, spot, scale_by, tint)
	item.rotation.y = turn
	invisible(spot + Vector3.UP * size.y * .5, size).rotation.y = turn
	taken[cell_at(spot)] = true
	return item


func weathered_finish(source: StandardMaterial3D, scan: String, scale_m: float, tint: Color, strength: float) -> ShaderMaterial:
	var cache_key := "finish_%s_%s_%s_%s_%s" % [source.get_instance_id(),scan,scale_m,tint,strength]
	if finishes_by_id.has(cache_key):return finishes_by_id[cache_key]
	var skin := scanned(scan,tint,scale_m).duplicate() as ShaderMaterial
	skin.set_shader_parameter("tint",tint)
	skin.set_shader_parameter("finish_map",source.albedo_texture)
	skin.set_shader_parameter("finish_weight",strength)
	skin.set_shader_parameter("baked_soot",source.vertex_color_use_as_albedo)
	skin.set_shader_parameter("bumps",.76 if scan=="rusty_metal_04" else 1.18)
	if scan=="asphalt_02":
		skin.set_shader_parameter("road_height",5.)
		skin.set_shader_parameter("wet",1.)
	finishes_by_id[cache_key]=skin
	return skin

var finishes_by_id := {}

func distress_car(car: Node3D, index: int) -> void:
	var tint: Color = [Color("#acadaa"),Color("#919b9e"),Color("#8c877f")][index%3]
	for part: MeshInstance3D in car.find_children("*","MeshInstance3D",true,false):
		part.layers |= MOONLIT
		for i in part.mesh.get_surface_count():
			var source := part.mesh.surface_get_material(i) as StandardMaterial3D
			var skin := weathered_finish(source,"rusty_metal_04",.61,tint,.86)
			skin.set_shader_parameter("metal",.23)
			skin.set_shader_parameter("rough",.74)
			part.set_surface_override_material(i,skin)


func street_car(spot: Vector3, heading: float, index: int) -> void:
	var car := (STREET_CARS[index % STREET_CARS.size()] as PackedScene).instantiate() as Node3D
	outside.add_child(car)
	# The source sedans are 1.9 units long and centred at the origin.
	car.position = spot + Vector3.UP * .73
	car.rotation.y = heading
	contact(spot+Vector3.UP*.001,3.15,5.75,heading)
	car.scale = Vector3.ONE * 2.42
	distress_car(car,index)


func build_square() -> void:
	# Blender stone basin on the old memorial footprint.
	var heart := at(Vector2i(20, 14))
	invisible(heart+Vector3.UP*.28,Vector3(3,.56,3))
	taken[Vector2i(20,14)] = true
	relay = prop(self, "vintage_radio_transceiver", heart + Vector3(-2.05, .035, 0), .88, Color("#b5a886"))
	relay.rotation.y = -PI * .5
	var speaker := relay.position + Vector3.UP * .2
	static_noise = emitter(speaker, "radio.wav", -5., 16.)
	signal_click = emitter(speaker, "knock.wav", 1., 10.)
	signal_click.max_polyphony = 3
	for car in [[71.6,51.25,.04,0],[56.7,51.22,-.13,2]]:
		var parked := Vector3(car[0],RISE+.01,car[1])
		street_car(parked,PI*.5+car[2],car[3])
		invisible(parked+Vector3.UP*.7,Vector3(4.4,1.4,1.8)).rotation.y=car[2]
		for dx in [-1.6,0.,1.6]:
			taken[cell_at(parked+Vector3.RIGHT*dx)]=true
	for bench in [[17.4, 12.0, 0.0], [22.9,14.4,-PI*.5]]:
		var place := Vector3(bench[0] * CELL, RISE+.03, bench[1] * CELL)
		obstacle("painted_wooden_bench", place, bench[2], Vector3(1.5, .9, .6), Color("#7b6e60"))
		contact(place-Vector3.UP*.016,2.4,1.3)
	# Nobody came back for the cars.
	var car_index := 0
	for car in [[9.6, 9.18, 0.04], [17.0, 7.84, -.03], [24.6, 9.2, .35], [3.1, 8.0, -.10], [7.4, 19.2, .03], [16.55, 19.02, -.05], [22.6, 19.3, .6]]:
		var spot := Vector3(car[0] * CELL, 0, car[1] * CELL)
		street_car(spot, PI * .5 + car[2], car_index)
		car_index += 1
		invisible(spot + Vector3.UP * .7, Vector3(4.4, 1.4, 1.8)).rotation.y = car[2]
		for end in [-1.5, 0.0, 1.5]:
			taken[cell_at(spot + Vector3(end, 0, 0))] = true
	for side_car in [[12.01, 17.0, .04], [14.03, 12.2, -.09], [5.15, 3.0, .05], [26.1, 13.0, -.06], [2.1, 13.4, .08]]:
		var spot := Vector3(side_car[0] * CELL, 0, side_car[1] * CELL)
		street_car(spot, side_car[2], car_index)
		car_index += 1
		invisible(spot + Vector3.UP * .7, Vector3(1.8, 1.4, 4.4)).rotation.y = side_car[2]
		for end in [-1.5, 0.0, 1.5]:
			taken[cell_at(spot + Vector3(0, 0, end))] = true
	for bag in [[4.6, 14.66, 0], [4.85, 14.7, 1], [6.36, 2.1, 1], [9.2, 20.36, 2], [9.42, 20.3, 1], [23.35, 4.6, 0]]:
		prop(outside, "trashbag", Vector3(bag[0] * CELL, .03, bag[1] * CELL), 1.0, Color("#666666")).rotation.y = bag[2] * 2.0
	for cover in [[7.0, 8.8], [19.5, 9.2], [5.0, 5.4], [2.0, 16.6], [16.4, 19.1]]:
		prop(outside, "water_manhole_cover", Vector3(cover[0] * CELL, 0, cover[1] * CELL), 1.0)
	for unit in [[6.46, 14.62, 0.0], [10.2, 15.38, PI]]:
		var fan := piece(outside, "exterior_aircon_unit", "exterior_aircon_unit", Vector3(unit[0] * CELL, 2.5, unit[1] * CELL))
		fan.rotation.y = unit[2]
	prop(outside, "metal_trash_can", Vector3(9.1 * CELL, .03, 14.68 * CELL), 1.0, Color("#74736e"))
	var way_out := at(locations.S)+Vector3.BACK*1.6
	build_passage(way_out+Vector3.BACK*PASSAGE_LENGTH,true)
	box(outside,way_out+Vector3(0,4.35,.16),Vector3(3.2,3.3,.32),scanned("painted_plaster_wall",Color("#767067"),.45))
	plate("LARCH STREET  /  SERVICE",way_out+Vector3(0,2.95,-.06),PI,Color("#a39d88"),Vector2(2.3,.28),30)
	finger_post(Vector3(14.64 * CELL, 0, 18.15 * CELL), PI)
	finger_post(Vector3(14.8 * CELL, 0, 10.4 * CELL), PI)
	for cell in [Vector2i(2, 20), Vector2i(23, 2), Vector2i(8, 12), Vector2i(11, 5)]:
		add_battery(cell)
	# One up the side street and one in the station office. The shop has its own.
	for cell in [Vector2i(4, 2), Vector2i(13, 2)]:
		add_medkit(cell)


func finger_post(spot: Vector3, _turn: float) -> void:
	var iron := worn(Color("#3d423f"))
	box(outside, spot + Vector3.UP * 1.3, Vector3(.07, 2.6, .07), iron)
	plate("POLICE  40 m" if spot.z > 50 else "POLICE  12 m", spot + Vector3(0, 2.42, .05), 0.0, Color("#c3bda8"), Vector2(1.6, .32), 26)
	plate("<  GROCERY", spot + Vector3(0, 2.05, .05), 0.0, Color("#c3bda8"), Vector2(1.6, .32), 26)


# --- Indoor lamps ------------------------------------------------------------

# A glass pendant with a plain warm bulb. Returns its record so it can be cut.
func pendant(spot: Vector3, strength: float, reach := 6.5) -> Dictionary:
	var lamp := prop(self, "modern_ceiling_lamp_01", spot + Vector3.UP * 1.75, 1.0, Color("#6f675a"))
	var bulb := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = .045
	ball.height = .10
	bulb.mesh = ball
	bulb.material_override = material(Color("#ffcf8d"), 1.2 if strength > 0 else 0.0)
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bulb.position = spot + Vector3.UP * 2.10
	add_child(bulb)
	var light := OmniLight3D.new()
	light.position = spot + Vector3.UP * 2.0
	light.light_color = Color("#f2bd7c")
	light.light_energy = strength
	light.omni_range = reach
	light.omni_attenuation = 1.2
	add_child(light)
	return {"light": light, "tube": bulb, "power": strength, "lamp": lamp}


func wall_lamp(parent: Node3D, spot: Vector3, turn: float, strength: float) -> void:
	prop(parent, "industrial_wall_lamp", spot, 1.0, Color("#70685c")).rotation.y = turn
	var light := OmniLight3D.new()
	light.position = spot + Vector3(sin(turn), -.15, cos(turn)) * .34
	light.light_color = Color("#f0b877")
	light.light_energy = strength
	light.omni_range = 6.0
	light.light_cull_mask = 1 | MOONLIT
	add_child(light)


# Signs out of doors join the street, so moonlight reaches them.
func plate(text: String, spot: Vector3, angle: float, color: Color, size := Vector2(2.4, .34), _font := 40, back: Material = null) -> void:
	enamel(self if indoors(cell_at(spot)) else outside, text, spot, angle, size, color, back)


# --- The grocery -------------------------------------------------------------

func build_shop() -> void:
	var front := 10.5 * CELL
	var west := 4.5 * CELL
	var wide := SHOP.size.x * CELL
	var door := at(Vector2i(7, 11)).x
	var paint := scanned("dark_wooden_planks", Color("#4f6154"), .7)
	var tile := scanned("long_white_tiles", Color("#6f7f74"), .8)
	var glass := material(Color(.55, .62, .60, .10))
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = .08
	glass.metallic_specular = .7
	for part in [[west, door - .62], [door + .62, west + wide]]:
		var long: float = part[1] - part[0]
		var mid: float = (part[0] + part[1]) * .5
		box(self, Vector3(mid, .28, front), Vector3(long, .58, .24), tile)
		box(self, Vector3(mid, .60, front), Vector3(long, .06, .32), paint)
		invisible(Vector3(mid,.31,front),Vector3(long,.62,.22))
		invisible(Vector3(mid,2.76,front),Vector3(long,.50,.22))
		var bars := roundi(long / 1.5)
		for i in bars:
			glazing(self,Vector3(part[0]+long*(i+.5)/bars,1.57,front),Vector3(long/bars-.07,1.88,.012),glass)
		for i in bars + 1:
			box(self, Vector3(part[0] + long * i / bars, 1.5, front), Vector3(.07, 2.0, .10), paint,true)
	for side in [-1, 1]:
		box(self, Vector3(door + side * .62, 1.25, front), Vector3(.10, 2.5, .16), paint)
	box(self, Vector3(west + wide * .5, 2.76, front), Vector3(wide, .50, .22), paint)
	box(outside, Vector3(west + wide * .5, 3.02, front - .16), Vector3(wide, .08, .42), paint)
	plate("LARCH STREET GROCERY", Vector3(door, 2.78, front - .13), PI, Color("#cbbf9f"), Vector2(5.2, .42), 78, paint)
	plate("OPEN TILL LATE", Vector3(door - 4.6, 2.78, front - .13), PI, Color("#9c937a"), Vector2(2.2, .30), 34, paint)
	# The door is wedged open.
	var hinge := Node3D.new()
	hinge.position = Vector3(door + .56, 0, front + .05)
	hinge.rotation.y = 1.32
	add_child(hinge)
	for frame in [[-.05, 1.2, .09, 2.36], [-1.05, 1.2, .09, 2.36]]:
		box(hinge, Vector3(frame[0], frame[1], 0), Vector3(frame[2], frame[3], .045), paint)
	for rail in [.10, 1.0, 2.33]:
		box(hinge, Vector3(-.55, rail, 0), Vector3(1.0, .12, .045), paint)
	glazing(hinge, Vector3(-.55, 1.68, 0), Vector3(.92, 1.24, .01), glass)
	prop(self, "WetFloorSign_01", Vector3(door - .95, 0, front + .75), 1.0, Color("#97885a")).rotation.y = .5

	var room := at(Vector2i(7, 12))
	shop_lamps = [pendant(room + Vector3(-4.6, 0, -1.7), .95), pendant(room + Vector3(1.4, 0, .2), .8, 7.5), pendant(room + Vector3(5.6, 0, 2.6), 0.0)]
	# Three aisles, picked over.
	var random := RandomNumberGenerator.new()
	random.seed = 217
	for row in [-1.45, 1.9]:
		for x in [1.2, 2.32, 3.44, 4.56]:
			shelf(room + Vector3(x, 0, row), 0.0, random)
			shelf(room + Vector3(x, 0, row + .52), PI, random)
		invisible(room + Vector3(2.88, 1.07, row + .26), Vector3(4.5, 2.14, 1.04))
	for x in [-6.6, -5.48, -4.36, -3.24, -2.12]:
		shelf(room + Vector3(x, 0, 4.40), PI, random)
	invisible(room + Vector3(-4.36, 1.07, 4.42), Vector3(5.7, 2.14, .52))
	for z in [-3.0, -1.88, -.76, .36, 1.48]:
		shelf(room + Vector3(7.60, 0, z), -PI * .5, random)
	invisible(room + Vector3(7.62, 1.07, -.76), Vector3(.52, 2.14, 5.7))
	# The till stands in front of the window, so you read it facing the street.
	var till := room + Vector3(-4.6, 0, -2.35)
	var boards := scanned("wooden_panels", Color("#676650"), .8)
	box(self, till + Vector3(0, .46, 0), Vector3(2.7, .92, .62), boards)
	box(self, till + Vector3(0, .94, 0), Vector3(2.84, .05, .74), scanned("dark_wooden_planks", Color("#8a7158"), 1.0))
	invisible(till + Vector3.UP * .5, Vector3(2.8, 1.0, .72))
	prop(self, "CashRegister_01", till + Vector3(-.75, .965, -.03), .82, Color("#8b857a")).rotation.y = .12
	prop(self, "television_02", till + Vector3(1.05, .965, -.05), .85, Color("#77736b")).rotation.y = .4
	stock("russian_food_cans_01", "can_fish", till + Vector3(.48, .965, .16), .4, 1.6, Color("#9b927f"))
	stock("wine_bottles_01", "bordeaux", till + Vector3(.64, .965, -.16), .0, 1.0, Color("#6c7a66"))
	add_note("till", till + Vector3(-.02, 1.22, .22), 0.0)
	var reading := OmniLight3D.new()
	reading.position = till + Vector3(0, 1.75, .45)
	reading.light_color = Color("#eebd80")
	reading.light_energy = .4
	reading.omni_range = 2.2
	add_child(reading)
	prop(self, "metal_stool_01", till + Vector3(-.3, 0, -.82), 1.0, Color("#6c675f"))
	var corner := room + Vector3(-7.3, 0, -.5)
	prop(self, "metal_stool_01", corner, .864, Color("#6c675f"))
	var kit := Node3D.new()
	kit.position = corner + Vector3.UP * .79
	add_child(kit)
	place_medkit(kit, corner + Vector3(1, 0, 0))
	# What got knocked over on the way out.
	prop(self, "plastic_crate_02", room + Vector3(-.5, 0, 3.2), 1.0, Color("#6f7f83")).rotation.y = .4
	prop(self, "plastic_crate_02", room + Vector3(-.46, .25, 3.22), 1.0, Color("#8a6b5a")).rotation.y = .2
	for i in 15:
		var tin: Array = [["russian_food_cans_01", "can_cond", 1.9], ["long_life_food", "beans", 1.0], ["russian_food_cans_01", "can_fish", 1.8]][i % 3]
		var lying := Basis.from_euler(Vector3(PI * .5 if i % 2 else 0.0, random.randf() * TAU, 0))
		stamp(tin[0], tin[1], Transform3D(lying.scaled(Vector3.ONE * tin[2]), room + Vector3(random.randf_range(-1.6, 1.0), .045 if i % 2 else 0.0, random.randf_range(-.7, 1.5))), Color("#8f877a"), false)
	prop(self, "long_life_food", room + Vector3(-.1, 0, 1.1), 1.0, Color("#8f877a")).rotation.y = 1.2
	prop(self, "compost_bags", room + Vector3(5.3, 0, 4.2), 1.0, Color("#77736a")).rotation.y = PI
	var back := at(Vector2i(8, 14))
	prop(self, "worn_metal_rack", back + Vector3(1.12, 0, -.3), .95, Color("#7b766d")).rotation.y = -PI * .5
	invisible(back + Vector3(1.2, .95, -.3), Vector3(.6, 1.9, .95))
	for i in 3:
		prop(self, "cardboard_box_01", back + Vector3(1.12, [.41, .88, .0][i], -.3), .82, Color("#85765f")).rotation.y = PI * .5 + i * .12
	prop(self, "plastic_broom", back + Vector3(1.2, 0, .75), 1.0, Color("#7c786f")).rotation.y = -1.4
	shop_lamps.append(pendant(back + Vector3(-.1, 0, -.4), .35, 4.0))
	# Back door, standing open on the alley.
	var sill := back + Vector3(0, 0, 1.6)
	for side in [-1, 1]:
		box(self, sill + Vector3(side * 1.1, 1.5, 0), Vector3(1.0, 3.0, .26), architecture.wall, true)
		box(self, sill + Vector3(side * .61, 1.18, 0), Vector3(.07, 2.36, .30), paint)
	box(self, sill + Vector3(0, 2.68, 0), Vector3(1.3, .66, .26), architecture.wall, true)
	var leaf := Node3D.new()
	leaf.position = sill + Vector3(-.58, 0, .14)
	leaf.rotation.y = -1.9
	add_child(leaf)
	box(leaf, Vector3(.56, 1.17, 0), Vector3(1.10, 2.3, .05), scanned("green_metal_rust", Color("#77807a"), .8))
	ammo_pickups.append(add_supply_stand(Vector2i(8, 14), Color.WHITE))
	prop(ammo_pickups[-1], "ammo_box", Vector3(0, -.03, 0), 1.0, Color("#a8a290"))
	shop_bell = emitter(Vector3(door, 2.4, front + .2), "keys.wav", -7, 14)
	shop_bell.pitch_scale = 1.7
	for cell in [Vector2i(5, 11), Vector2i(6, 13), Vector2i(8, 11), Vector2i(8, 13), Vector2i(5, 13)]:
		taken[cell] = true
	taken.erase(Vector2i(8, 13))
	taken.erase(Vector2i(8, 11))
	taken.erase(Vector2i(6, 13))


func shelf(spot: Vector3, turn: float, random: RandomNumberGenerator) -> void:
	var face := Transform3D(Basis(Vector3.UP, turn), spot)
	stamp("steel_frame_shelves_01", "steel_frame_shelves_01", face * Transform3D(Basis.from_scale(Vector3.ONE * .1), Vector3.ZERO), Color("#8b877d"), false)
	var goods := [["long_life_food", "milk", .12, 1.0], ["long_life_food", "tomatoes", .13, 1.0], ["long_life_food", "beans", .11, 1.0], ["russian_food_cans_01", "can_cond", .095, 1.9], ["russian_food_cans_01", "can_fish", .11, 1.9], ["russian_food_cans_01", "salt_box", .08, 1.9], ["long_life_food", "sardines", .15, 1.0], ["bleach_bottle", "bleach_bottle", .12, 1.0], ["multi_cleaner_5_litre", "multi_cleaner_5_litre", .25, 1.0], ["wine_bottles_01", "bordeaux", .10, 1.0], ["all_purpose_cleaner", "all_purpose_cleaner", .18, 1.0]]
	for board in [.13, .64, 1.14, 1.65]:
		var item: Array = goods[random.randi() % goods.size()]
		var full := random.randf_range(.15, .85)
		var x := -.48
		while x < .48:
			if random.randf() < .06:
				item = goods[random.randi() % goods.size()]
			if random.randf() < full:
				var deep := random.randf_range(.02, .15)
				var basis := Basis(Vector3.UP, random.randf_range(-.35, .35)).scaled(Vector3.ONE * item[3])
				var faded := Color("#4d5a4c") if item[0] in ["bleach_bottle", "all_purpose_cleaner", "multi_cleaner_5_litre"] else Color("#918a7d")
				stamp(item[0], item[1], face * Transform3D(basis, Vector3(x, board + .004, deep)), faded, false)
			x += item[2]


func stock(kit: String, part: String, spot: Vector3, turn: float, size: float, tint: Color) -> void:
	stamp(kit, part, Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), spot), tint, false)


# --- The police station ------------------------------------------------------

func build_lobby() -> void:
	var door := at(Vector2i(13, 7)) + Vector3(0, 0, -1.6)
	var oak := scanned("dark_wooden_planks", Color("#77604a"), .7)
	var granite := scanned("granite_tile", Color("#96938c"), .8)
	# Stone doorcase, painted board, and two ordinary lamps.
	for side in [-1, 1]:
		box(outside, door + Vector3(side * 1.24, 1.36, .10), Vector3(.42, 2.72, .34), granite)
		box(self, door + Vector3(side * 1.09, 1.18, -.18), Vector3(.14, 2.36, .42), oak, true)
		box(self, door + Vector3(side * 1.38, 1.5, -.30), Vector3(.46, 3.0, .30), architecture.wall, true)
		wall_lamp(outside, door + Vector3(side * 1.24, 2.2, .28), 0.0, 1.1)
	box(outside, door + Vector3(0, 2.90, .12), Vector3(3.2, .52, .40), granite)
	box(outside, door + Vector3(0, 3.19, .16), Vector3(3.44, .10, .54), granite)
	box(self, door + Vector3(0, 2.66, -.18), Vector3(2.3, .62, .42), oak)
	plate("POLICE", door + Vector3(0, 2.90, .34), 0.0, Color("#c9bf9f"), Vector2(2.9, .46), 66)
	for side in [-1, 1]:
		var hinge := Node3D.new()
		hinge.position = door + Vector3(side * 1.02, 0, -.30)
		hinge.rotation.y = side * 1.42
		add_child(hinge)
		box(hinge, Vector3(-side * .46, 1.16, 0), Vector3(.92, 2.32, .05), oak)
		box(hinge, Vector3(-side * .46, 1.62, 0), Vector3(.50, .78, .056), material(Color("#0c1012")))
		box(hinge, Vector3(-side * .46, .58, 0), Vector3(.62, .70, .062), scanned("wooden_panels", Color("#5c5c47"), .9))
		for face in [-.05, .05]:
			box(hinge, Vector3(-side * .80, 1.05, face), Vector3(.03, .34, .03), worn(Color("#8f7c52")))

	var lobby := at(Vector2i(13, 4))
	inside.append(pendant(lobby + Vector3(-2.5, 0, 1.9), .85, 7.5))
	inside.append(pendant(lobby + Vector3(2.7, 0, 1.9), .7, 7.0))
	inside.append(pendant(at(Vector2i(13, 6)) + Vector3(0, 0, -.3), .4, 4.5))
	var fan := prop(self, "ceiling_fan", lobby + Vector3(0, 2.92, 2.5), 1.0, Color("#6f6252"))
	fan_blades = fan.find_child("*blades*", true, false)
	# A built counter, worn pale where forty years of sleeves have rested.
	var counter := lobby + Vector3(0, 0, -.35)
	box(self, counter + Vector3(0, .52, .10), Vector3(4.3, 1.04, .10), scanned("wooden_panels", Color("#6c6a50"), .75))
	for side in [-1, 1]:
		box(self, counter + Vector3(side * 2.11, .52, -.18), Vector3(.09, 1.04, .62), scanned("wooden_panels", Color("#6c6a50"), .75))
	box(self, counter + Vector3(0, 1.065, -.12), Vector3(4.5, .055, .78), scanned("dark_wooden_planks", Color("#a08566"), .9))
	box(self, counter + Vector3(0, .07, .17), Vector3(4.34, .14, .05), oak)
	invisible(counter + Vector3(0, .55, -.12), Vector3(4.4, 1.1, .76))
	taken[Vector2i(13, 4)] = true
	var top := counter + Vector3.UP * 1.093
	prop(self, "classic_laptop", top + Vector3(1.35, 0, -.16), .80, Color("#8f8b7d")).rotation.y = PI + .25
	prop(self, "television_02", top + Vector3(-1.72, 0, -.2), .95, Color("#77736b")).rotation.y = .35
	var radio := prop(self, "vintage_radio_transceiver", top + Vector3(.55, 0, -.20), .62, Color("#7d7a6c"))
	radio.rotation.y = .12
	prop(self, "desk_lamp_arm_01", top + Vector3(-.98, 0, -.22), .62, Color("#6f665c")).rotation.y = -1.2
	prop(self, "stationery_supplies", top + Vector3(-.60, 0, .02), 1.0, Color("#9b9484")).rotation.y = .4
	prop(self, "vintage_stapler", top + Vector3(.14, 0, .10), 1.0, Color("#807b71")).rotation.y = -.5
	prop(self, "office_notepads", top + Vector3(1.0, 0, .08), .55, Color("#a39a82")).rotation.y = .3
	var lamp := OmniLight3D.new()
	lamp.position = top + Vector3(-.55, .48, .15)
	lamp.light_color = Color("#f4bd78")
	lamp.light_energy = .55
	lamp.omni_range = 2.6
	add_child(lamp)
	inside.append({"light": lamp, "tube": null, "power": .55})
	prop(self, "modern_arm_chair_01", lobby + Vector3(.35, 0, -1.10), .86, Color("#4b4a48")).rotation.y = 2.2
	for x in [-4.1, 4.15]:
		prop(self, "wooden_bookshelf_worn" if x < 0 else "painted_wooden_cabinet", lobby + Vector3(x, 0, -1.16), 1.0, Color("#8a7a66"))
		invisible(lobby + Vector3(x, .95, -1.18), Vector3(1.35, 1.9, .55))
	if true:
		var files := prop(self, "cardboard_box_01", lobby + Vector3(4.15, 1.18, -1.2), .8, Color("#85765f"))
		files.rotation.y = .2
	for seat in [[11, -1.12, -.55, PI * .5], [11, -1.12, .35, PI * .5 + .1], [15, 1.12, -.9, -PI * .5], [15, 1.0, .0, -PI * .5 + .5]]:
		prop(self, "painted_wooden_chair_01", at(Vector2i(seat[0], 5)) + Vector3(seat[1], 0, seat[2]), 1.0, Color("#7b6a56")).rotation.y = seat[3]
	prop(self, "standing_chalkboard_01", at(Vector2i(15, 5)) + Vector3(-.7, 0, 1.0), 1.0, Color("#857866")).rotation.y = PI + .35
	prop(self, "security_camera_02", at(Vector2i(11, 5)) + Vector3(-1.42, 2.5, 1.0), 1.0, Color("#8c8a84")).rotation.y = PI * .5
	var face := prop(self, "wall_clock", lobby + Vector3(0, 2.28, -1.42), 1.0, Color("#b5ad98"))
	set_clock(face)
	for frame in [[-1.35, 1.45], [1.35, 1.45]]:
		prop(self, "hanging_picture_frame_01", lobby + Vector3(frame[0], frame[1], -1.46), .9, Color("#8d7b62"))
	plate("LARCH STREET POLICE", lobby + Vector3(0, 2.74, -1.44), 0.0, Color("#c3b48f"), Vector2(2.6, .26), 32, oak)
	plate("CELLS", at(Vector2i(15, 3)) + Vector3(0, 2.62, 1.72), 0.0, Color("#c3b48f"), Vector2(1.1, .26), 34, oak)
	plate("DUTY OFFICE", at(Vector2i(12, 3)) + Vector3(0, 2.62, 1.72), 0.0, Color("#c3b48f"), Vector2(1.5, .26), 34, oak)
	# Forty notices, one face. Nobody has drawn the face.
	box(self, at(Vector2i(11, 4)) + Vector3(-1.465, 1.72, -.15), Vector3(.02, 1.5, 1.9), scanned("wooden_panels", Color("#8a8463"), 1.4))
	for i in 12:
		poster(at(Vector2i(11, 4)) + Vector3(-1.45, 1.24 + (i % 3) * .46, -.83 + floori(i / 3.0) * .45 + sin(i * 3.1) * .03), PI * .5, sin(i * 5.3) * .06)
	add_note("desk", counter + Vector3(-.25, 1.34, .16), 0.0)
	hiss = emitter(radio.position + Vector3.UP * .2, "radio.wav", -14.0, 9.0)
	hiss.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	hiss.stream.loop_end = 8 * 44100
	hiss.autoplay = true
	hiss.play.call_deferred()
	var ammo := add_supply_stand(Vector2i(15, 5), Color.WHITE)
	ammo_pickups.append(ammo)
	prop(ammo, "ammo_box", Vector3(0, -.03, 0), 1.0, Color("#a8a290"))


func set_clock(face: Node3D) -> void:
	for hand in [["hours", 2.283 / 12.0 + .1514], ["minute", 17.0 / 60.0 - .1597], ["second", 0.0]]:
		for node: Node3D in face.find_children("*%s_hand*" % hand[0], "Node3D", true, false):
			node.rotation = Vector3(0, 0, -TAU * hand[1])


func poster(spot: Vector3, angle: float, tilt: float) -> void:
	var root := Node3D.new()
	root.position = spot
	root.rotation = Vector3(0, angle, tilt)
	add_child(root)
	box(root, Vector3.ZERO, Vector3(.27, .38, .004), material(Color("#8f8871")))
	box(root, Vector3(0, .02, .004), Vector3(.16, .19, .002), material(Color("#2a2926")))
	for line in [["MISSING", .155, 22], ["LAST SEEN", -.11, 10], ["LARCH STREET", -.145, 11]]:
		var label := Label3D.new()
		label.text = line[0]
		label.font = preload("res://assets/plex.ttf")
		label.font_size = line[2] * 2
		label.pixel_size = .0009
		label.outline_size = 0
		label.modulate = Color("#1c1a17")
		label.position = Vector3(0, line[1], .006)
		root.add_child(label)


func build_office() -> void:
	var room := at(Vector2i(12, 2))
	inside.append(pendant(room + Vector3(0, 0, -1.6), .7, 7.0))
	for spot in [[-2.7, .55, PI * .5], [2.6, -2.2, -PI * .5]]:
		prop(self, "metal_office_desk", room + Vector3(spot[0], 0, spot[1]), 1.0, Color("#84837a")).rotation.y = spot[2]
		invisible(room + Vector3(spot[0], .45, spot[1]), Vector3(.9, .9, 1.9))
		prop(self, "office_notepads", room + Vector3(spot[0], .782, spot[1] + .1), .6, Color("#a39a82")).rotation.y = spot[2] + .2
	prop(self, "modern_arm_chair_01", room + Vector3(-1.7, 0, .7), .86, Color("#4b4a48")).rotation.y = -1.1
	# One chair has gone over.
	var fallen := prop(self, "painted_wooden_chair_01", room + Vector3(1.35, .28, -1.3), 1.0, Color("#75695c"))
	fallen.rotation = Vector3(-PI * .5, .7, 0)
	prop(self, "classic_laptop", room + Vector3(2.6, .78, -2.5), .7, Color("#8f8b7d")).rotation.y = -PI * .5
	prop(self, "drawer_cabinet", room + Vector3(.2, 0, -4.36), 1.0, Color("#777a74"))
	prop(self, "wooden_bookshelf_worn", room + Vector3(-1.4, 0, -4.36), 1.0, Color("#8a7a66"))
	prop(self, "vintage_electric_kettle", room + Vector3(-2.7, .78, 1.1), .8, Color("#8b857a"))
	for i in 2:
		prop(self, "cardboard_box_01", room + Vector3(1.3 + i * .6, 0, -4.2), .95, Color("#83755f")).rotation.y = i * .5
	# The phone is on the west wall.
	payphone = Node3D.new()
	payphone.position = at(locations.O) + Vector3(-1.34, 1.12, -.1)
	payphone.rotation.y = PI * .5
	add_child(payphone)
	prop(payphone, "korean_public_payphone_01", Vector3(.06, -.2, 0), 1.0, Color("#9a8f80"))
	var glint := OmniLight3D.new()
	glint.position = Vector3(0, .6, .5)
	glint.light_color = Color("#d9b27a")
	glint.light_energy = .35
	glint.omni_range = 1.7
	payphone.add_child(glint)
	bell = emitter(payphone.position + Vector3.UP * .3, "ring.wav", 2.0, 34.0)
	bell.unit_size = 7
	bell.finished.connect(func() -> void:
		if step == RINGING: bell.play())


func build_cell() -> void:
	var room := at(locations.J)
	inside.append(pendant(room + Vector3(0, 0, 1.4), .42, 6.0))
	var steel := scanned("rusty_metal_04", Color("#6e6a66"), 1.6, false)
	# Bars across the passage. The middle section slides.
	var line := at(Vector2i(15, 2)) + Vector3(0, 0, 1.45)
	for height in [.12, 1.45, 2.78]:
		for side in [-1, 1]:
			box(self, line + Vector3(side * 1.07, height, 0), Vector3(.84, .07, .07), steel)
	for side in [-1, 1]:
		for i in 6:
			bar(self, line + Vector3(side * (.70 + i * .15), 1.45, 0), steel)
		invisible(line + Vector3(side * 1.07, 1.45, 0), Vector3(.86, 2.9, .12))
	cell_gate = invisible(line + Vector3(0, 0, .09), Vector3(.01, .01, .01))
	var shape: BoxShape3D = cell_gate.get_child(0).shape
	shape.size = Vector3(1.4, 2.9, .10)
	cell_gate.get_child(0).position.y = 1.45
	for i in 9:
		bar(cell_gate, Vector3(-.64 + i * .16, 1.45, 0), steel)
	for height in [.14, 1.32, 2.74]:
		box(cell_gate, Vector3(0, height, 0), Vector3(1.40, .08, .06), steel)
	box(cell_gate, Vector3(.58, 1.18, .02), Vector3(.18, .26, .10), steel)
	gate_lock.position = line + Vector3(.45, 1.25, .30)
	add_child(gate_lock)
	prop(self, "painted_wooden_bench", room + Vector3(-1.12, 0, .4), 1.0, Color("#625a52")).rotation.y = PI * .5
	prop(self, "metal_trash_can", room + Vector3(1.6, 0, -1.0), .8, Color("#6c6b66"))
	# She stands in the corner with her back to you.
	cell_doll = preload("res://doll.gd").make("walk", .2)
	cell_doll.position = room + Vector3(.55, 0, -.95)
	cell_doll.rotation.y = PI - .18
	add_child(cell_doll)
	cell_key = Node3D.new()
	cell_key.position = room + Vector3(.1, .02, -.75)
	add_child(cell_key)
	key_ring(cell_key)
	cell_key.hide()


func bar(parent: Node3D, spot: Vector3, steel: Material) -> void:
	var item := MeshInstance3D.new()
	var rod := CylinderMesh.new()
	rod.top_radius = .019
	rod.bottom_radius = .019
	rod.height = 2.8
	rod.radial_segments = 12
	item.mesh = rod
	item.position = spot
	item.material_override = steel
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)


func key_ring(root: Node3D) -> void:
	var brass := scanned("rusty_metal_04", Color("#c9a765"), 6.0, false)
	var loop := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = .030
	torus.outer_radius = .036
	loop.mesh = torus
	loop.material_override = brass
	root.add_child(loop)
	for i in 3:
		var key := Node3D.new()
		key.rotation.y = .5 + i * .45
		root.add_child(key)
		box(key, Vector3(.075, 0, 0), Vector3(.075, .005, .008), brass)
		box(key, Vector3(.042, 0, 0), Vector3(.026, .005, .026), brass)
		for tooth in 2:
			box(key, Vector3(.095 + tooth * .012, 0, .008), Vector3(.006, .005, .012), brass)
	var glint := OmniLight3D.new()
	glint.position = Vector3(0, .35, .1)
	glint.light_color = Color("#e0b468")
	glint.light_energy = .7
	glint.omni_range = 1.5
	root.add_child(glint)


func build_back_door() -> void:
	var spot := at(locations.T) + Vector3(1.3, 0, 0)
	back_door = Node3D.new()
	back_door.position = spot + Vector3(0, 0, -.62)
	add_child(back_door)
	var paint := scanned("green_metal_rust", Color("#6d6a72"), .8)
	box(back_door, Vector3(0, 1.12, .62), Vector3(.07, 2.24, 1.24), paint, true)
	box(back_door, Vector3(-.06, 1.05, .62), Vector3(.05, .07, 1.0), worn(Color("#8a3a2c")))
	for side in [-1, 1]:
		box(self, spot + Vector3(0, 1.46, side * 1.12), Vector3(.26, 3.0, .98), architecture.wall, true)
	box(self, spot + Vector3(0, 2.62, 0), Vector3(.28, .74, 1.4), architecture.wall, true)
	plate("EXIT  /  YARD", spot + Vector3(-.18, 2.52, 0), -PI * .5, Color("#84b2a1"), Vector2(1.3, .24), 30)
	red = OmniLight3D.new()
	red.position = spot + Vector3(-.7, 2.3, 0)
	red.light_color = Color("#c33a2c")
	red.light_energy = 0.0
	red.omni_range = 5.0
	add_child(red)


func emitter(spot: Vector3, clip: String, volume: float, reach: float) -> AudioStreamPlayer3D:
	var source := AudioStreamPlayer3D.new()
	source.stream = load(SOUND + clip)
	source.position = spot
	source.volume_db = volume
	source.max_distance = reach
	source.unit_size = 3.0
	source.max_db = 0
	add_child(source)
	return source


func _process(delta: float) -> void:
	super(delta)
	clock += delta
	if fan_blades and step < DARK:
		fan_blades.rotate_y(delta * .9)
	if step < DARK and not inside.is_empty():
		var low := fmod(clock, 7.1) < .16 or fmod(clock, 11.3) < .10
		inside[0].light.light_energy = inside[0].power * (.25 if low else 1.0)
	visit_shop(delta)
	if step < DARK and not watcher:
		girl.tick(delta)
	elif girl.out and not girl.dead:
		girl.vanish(99)
	if step == LEAVING and not crossing.arrived:
		yard.tick(delta, game_node)


# --- What happens here -------------------------------------------------------

func arrive(game: Node) -> void:
	visitor = game.player
	game_node = game
	girl.game = game
	# Let the player hear the shop bell before the street closes in.
	# Keep the invulnerable patrol off the central road where it could shield the walker.
	game.spawn_creature(Vector2i(4, 8), [Vector2i(2, 9), Vector2i(2, 18), Vector2i(8, 19), Vector2i(2, 18)] as Array[Vector2i], 4, PI * .5)
	game.creatures[-1].ground = func(cell: Vector2i) -> bool: return cell.x < 11 and walkable(cell) and not indoors(cell)
	game.creatures[-1].active = true
	game.creatures[-1].show()


func wake_street(game: Node) -> void:
	for patrol in [[22,3,22,10,4],[24,12,20,18,2]]:
		var start := Vector2i(patrol[0],patrol[1])
		var path: Array[Vector2i] = [Vector2i(patrol[2],patrol[3]),start]
		game.spawn_creature(start,path,patrol[4])
		var hunter: Node3D = game.creatures[-1]
		hunter.ground = func(cell: Vector2i) -> bool: return cell.x >= 17 and walkable(cell) and not indoors(cell)
		hunter.street_doll = patrol[4] == 2
		if hunter.street_doll:
			hunter.shell.transform = Transform3D.IDENTITY
			hunter.animation.play("walk")
			hunter.animation.speed_scale = 1.0
		hunter.active = true
		hunter.show()
	crossing.encounter(game,Vector3(50.5,0,26.5))



func greet() -> void:
	end_omen()
	game_node.story.say(ARRIVAL)


func read(id: String, _game: Node) -> void:
	if id=="triage":
		crossing.read_register=true
		_game.story.say([["Two knocks. I answer once. Just like we used to." if crossing.has_keys else objective(), 4.5]])
	if id == "till" and not receipt:
		receipt = true
		if not watcher and watched == 0.0: stand_at_till()
		static_noise.play()
		wake_street(_game)
	if id == "desk": desk_checked = true
	if id == "manifest" or (id in ["till", "desk"] and step == ARRIVED):
		_game.story.say([[objective(), 5.]])
	check_call()


func objective() -> String:
	if crossing.arrived: return crossing.objective()
	if step == LEAVING: return "Escape through the armory. Find the ladder to the maintenance vent."
	if step == HUNTED: return "Unlock the back door past the front desk."
	if step == DARK: return "Find the keys on the cell floor."
	if step >= RINGING: return "Answer the police phone in the back office."
	if not receipt: return "Search the till inside the grocery west of the station road."
	if not relayed: return "Follow the static uphill. Check the west side of the stone fountain."
	return "Check the duty log at the police front desk."


func check_call() -> void:
	if desk_checked and relayed and step == ARRIVED:
		step = RINGING
		game_node.story.say([[objective(), 5.]])
		hiss.stop()
		get_tree().create_timer(1.6, false).timeout.connect(func() -> void:
			if is_inside_tree() and step == RINGING: bell.play())


func prompt(game: Node) -> String:
	if crossing.arrived:
		return crossing.prompt(game)
	if not relayed and game.aiming_at(relay):
		if not receipt: return "Larch Street Grocery is scratched into the casing. Check the till."
		return "[E]  Tap the radio once" if taps == 2 else "Listen to the radio"
	if step == LEAVING:
		return yard.prompt()
	if step == RINGING and game.aiming_at(payphone):
		return "[E]  Answer"
	if step == DARK and game.aiming_at(cell_key):
		return "[E]  Take keys"
	if step < LEAVING and game.aiming_at(door_handle()):
		return "[E]  Unlock" if step == HUNTED else "Locked"
	if step < DARK and game.aiming_at(gate_lock):
		return "Locked"
	return ""


func door_handle() -> Node3D:
	return back_door.get_child(1)


func interact(game: Node) -> bool:
	if crossing.arrived:
		return crossing.respond(game)
	if receipt and taps == 2 and not relayed and game.aiming_at(relay):
		relayed = true
		static_noise.stop()
		signal_click.play(.78)
		game.story.say([["Ines? It’s me.", 2.], ["I can barely hear you. Try the police phone.", 3.4], [objective(), 4.]])
		check_call()
		return true
	if step == LEAVING:
		return yard.interact()
	if step == RINGING and game.aiming_at(payphone):
		step = CALLING
		bell.stop()
		emitter(payphone.position, "unlock.wav", -6, 8).play()
		game.player.velocity = Vector3.ZERO
		var shots := []
		var focus := payphone.position + Vector3.UP*.21
		for i in CALL.size():
			var view := focus + Vector3(.99,.16,.28)
			var slide := Vector3(-.052, -.012, -.08)
			shots.append({"text":CALL[i][0],"time":CALL[i][1],"from":view + slide*i,
				"to":view + slide*(i+1),"look":focus,"look_to":focus,"light":.6})
		game.play_scene(shots, func() -> void:
			black_out(game)
			game.player.loadout.show()
			game.set_mode("play"))
		return true
	if step == DARK and game.aiming_at(cell_key):
		step = HUNTED
		cell_key.hide()
		emitter(cell_key.position, "keys.wav", 0, 8).play()
		game.story.say([["They’re at the front door. Use the yard door.", 3.0]])
		game.spawn_creature(Vector2i(13, 7), [Vector2i(13, 5), Vector2i(12, 4), Vector2i(15, 4)] as Array[Vector2i], 0, PI)
		var walker: Node3D = game.creatures[-1]
		walker.active = true
		walker.show()
		walker.lure(Vector2i(15, 3))
		return true
	if step == HUNTED and game.aiming_at(door_handle()):
		step = LEAVING
		emitter(back_door.position + Vector3.UP, "door.wav", 2, 14).play()
		for body in back_door.find_children("*", "StaticBody3D", true, false):
			body.collision_layer = 0
		create_tween().set_trans(Tween.TRANS_SINE).tween_property(back_door, "rotation:y", 1.5, .45)
		return true
	return false


# The shop bell rings for you. Look up from the till and she is behind the counter.
var visitor: Node3D


func visit_shop(delta: float) -> void:
	if not visitor:
		return
	var here := SHOP.has_point(cell_at(visitor.position))
	if here and not in_shop:
		shop_bell.play()
	in_shop = here
	if not watcher:
		return
	watched += delta
	if watched > 1.9:
		# One blink of the lights and the pavement is empty.
		var out := watched < 2.15
		for lamp in shop_lamps:
			lamp.light.light_energy = 0.0 if out else lamp.power
			lamp.tube.visible = not out
		watcher.visible = false
		if not out:
			watcher.queue_free()
			watcher = null


# The last shot of the opening scene up here. One blink and she is gone.
func show_omen() -> void:
	omen = preload("res://doll.gd").make("walk", .2)
	omen.position = Vector3(41, 0, 52)
	omen.rotation.y = .12
	add_child(omen)
	var glow := OmniLight3D.new()
	glow.position = Vector3(.5, 1.7, 1.0)
	glow.light_color = Color("#a9b6c4")
	glow.light_energy = 1.2
	glow.omni_range = 2.4
	omen.add_child(glow)
	get_tree().create_timer(3.7, false).timeout.connect(end_omen)


func end_omen() -> void:
	if omen:
		omen.queue_free()
		omen = null


func stand_at_till() -> void:
	watcher = Node3D.new()
	watcher.position = at(Vector2i(7, 12)) + Vector3(-4.22, .0, -3.35)
	add_child(watcher)
	watcher.add_child(preload("res://doll.gd").make("walk", .2))
	var glow := OmniLight3D.new()
	glow.position = Vector3(.5, 1.5, .55)
	glow.light_color = Color("#b9a68c")
	glow.light_energy = 1.1
	glow.omni_range = 2.0
	watcher.add_child(glow)


# The line goes dead and so do the lights. She is no longer in the cell.
func black_out(_game: Node) -> void:
	step = DARK
	_game.story.say([["The cell’s open. Get the yard keys.", 3.2]])
	for strip_light in inside:
		strip_light.light.light_energy = 0.0
		if strip_light.tube:
			strip_light.tube.material_override = material(Color("#2a2620"))
	red.light_energy = .9
	cell_doll.hide()
	cell_key.show()
	cell_gate.collision_layer = 0
	create_tween().tween_property(cell_gate, "position:x", cell_gate.position.x - 1.36, .7)
	emitter(cell_gate.position + Vector3.UP, "cell-open.wav", 6, 34).play()


# Introduce the real signal in the square before the imitation at the ward.
func listen_for_mara(delta: float) -> void:
	if visitor.position.distance_to(relay.position) > 4.:
		next_tap = 0.
		taps = 0
		return
	next_tap -= delta
	if next_tap > 0.: return
	if taps == 2: taps = 0
	signal_click.play(.78)
	taps += 1
	next_tap = .59 if taps == 1 else 5.
	game_node.story.say([["[Radio]  " + "Knock.  ".repeat(taps), 2.]])


func finished(_player: Node3D, delta := 0.) -> bool:
	if yard.state == yard.DONE and not crossing.arrived:
		crossing.cross(game_node)
	if receipt and not relayed and not crossing.arrived:
		listen_for_mara(delta)
	if crossing.arrived: crossing.advance(game_node,delta)
	return crossing.entered

# Batch small details by surface. Coordinates in a facade bay are relative to its outward normal.
var scraps := {}
var rng_larch := RandomNumberGenerator.new()
var finishes := {}

func detail(kind: String, p: Vector3, size: Vector3, b := Basis.IDENTITY) -> void:
	if not scraps.has(kind): scraps[kind] = []
	scraps[kind].append(Transform3D(b.scaled_local(size),p))

func rod(kind: String, a: Vector3, b: Vector3, width: float) -> void:
	var v := b-a
	detail(kind,(a+b)*.5,Vector3(width,v.length()+width*.3,width),Basis(Quaternion(Vector3.UP,v.normalized())))

func strand(a: Vector3,b: Vector3,sag: float) -> void:
	var prev := a
	for i in range(1,17):
		var t := i/16.0
		var point := a.lerp(b,t)-Vector3.UP*4*sag*t*(1-t)
		rod("iron",prev,point,.027)
		prev=point

func twig(a: Vector3, dir: Vector3, w: float, depth: int) -> void:
	var end := a+dir
	rod("bark",a,end,w)
	if depth==0: return
	var r := rng_larch
	twig(end,(dir.normalized()+Vector3(r.randf_range(-.34,.34),.07,r.randf_range(-.34,.34))).normalized()*dir.length()*.79,w*.72,depth-1)
	var spin := r.randf()*TAU
	twig(end,(dir.normalized()*.45+Vector3(cos(spin),r.randf_range(.04,.94),sin(spin))).normalized()*dir.length()*.68,w*.52,depth-1)

func bay(f: Transform3D, n: int, open: bool, height: float) -> void:
	var b := f.basis
	var r := rng_larch
	# Stained sandstone courses, drainpipes with cuffs and boarded windows.
	detail("stone",f*Vector3(0,3.1,.14),Vector3(3.19,.15,.38),b)
	if n%3==0:
		detail("iron",f*Vector3(1.38,height*.5,.34),Vector3(.13,height,.13),b)
		for j in 4:
			detail("rust",f*Vector3(1.38,.42+j*1.52,.34),Vector3(.18,.09,.18),b)
	if not open:
		detail("stone",f*Vector3(0,.27,.11),Vector3(3.19,.54,.27),b)
		if n%3!=1 and abs(f.origin.z-54.4)>.1:
			for i in 4:
				detail("wood", f*Vector3(r.randf_range(-.14,.14),.86+i*.4,.26+i*.047),Vector3(r.randf_range(1.8,2.55),.235,.046),b*Basis(Vector3.BACK,r.randf_range(-.26,.26)))
		if n%4==1 and abs(f.origin.z-54.4)>.1:
			for j in 3:
				var sheet_pos := f*Vector3(1.03+r.randf_range(-.12,.12),1+j*.41,.11+j*.008)
				detail("page",sheet_pos,Vector3(.39,.5,.005),b)
				for line in 7:
					detail("iron",sheet_pos+b*Vector3(0,.15-line*.05,.004),Vector3(.29,.016,.003),b)
	for j in range(1,int(height / 3)):
		var y := 3*j+.26
		if f.origin.distance_to(Vector3(22.4,0,33.6))<.01:
			grocery_window(f)
			continue
		if n%4 in [1,2]:
			detail("stone",f*Vector3(0,y,.58),Vector3(2.94,.17,1.17),b)
			for k in 15:
				detail("iron",f*Vector3(-1.36+k*.195,y+.54,1.1),Vector3(.037,1,.04),b)
			for dy in [.22,.97]:
				detail("iron",f*Vector3(0,y+dy,1.1),Vector3(2.85,.067,.07),b)
				for sx in [-1.4,1.4]:
					detail("iron",f*Vector3(sx,y+dy,.56),Vector3(.06,.07,1.14),b)
		if n%4==1 and n%3==0:
			for k in 2:
				var pos:=f*Vector3(-.52+k*.8,y+.59,1.16)
				detail("linen" if k else "blue",pos,Vector3(.75,.83,.035),b)
				for m in 3:
					detail("rust",pos+b*Vector3(0,-.31+m*.066,.023),Vector3(.74,.035,.01),b)
		if (n+j)%4==0:
			for k in 2:
				detail("wood",f*Vector3(0,y+.8,.21+k*.07),Vector3(1.89,.16,.054),b*Basis(Vector3.BACK,.5-k*.98))

# The projecting sill hides the lower body from pavement level.
func grocery_window(f: Transform3D) -> void:
	var b := f.basis
	var blind := ShaderMaterial.new()
	blind.shader=preload("res://window_blind.gdshader")
	blind.set_shader_parameter("dirt",load("res://assets/real/tex/concrete_pavement/Diffuse.jpg"))
	var pane := MeshInstance3D.new()
	pane.mesh=QuadMesh.new()
	pane.mesh.size=Vector2(1.72,1.35)
	pane.material_override=blind
	pane.transform=f.translated_local(Vector3(0,4.62,.31))
	outside.add_child(pane)
	pool(f*Vector3(.34,4.59,1.58),Color("#efd6ab"),.72,3.35)
	for side in [-1,1]:
		detail("wood",f*Vector3(side*.9,4.28,.59),Vector3(.1,2.26,1.18),b)
		detail("wood",f*Vector3(side*.84,4.62,1.18),Vector3(.09,1.42,.09),b)
		detail("iron",f*Vector3(side*.51,4.62,1.18),Vector3(.042,1.4,.08),b)
	detail("wood",f*Vector3(0,3.55,1.13),Vector3(1.78,.82,.13),b)
	for h in [3.15,3.96,5.32]:
		detail("stone",f*Vector3(0,h,.64),Vector3(2.07,.105,1.34),b)
	detail("wood",f*Vector3(0,5.12,1.18),Vector3(1.78,.049,.07),b)
	var doll := preload("res://doll.gd").make("walk",.24)
	doll.transform=Transform3D(b*Basis(Vector3.UP,-.48)*Basis.from_scale(Vector3.ONE*1.15),f*Vector3(-.14,3.21,.73))
	outside.add_child(doll)
	var shadow := material(Color("#151414"))
	for mesh in doll.find_children("*","MeshInstance3D",true,false):
		mesh.material_override=shadow

func pool(pos: Vector3, color: Color, strength: float, radius: float) -> void:
	var source := OmniLight3D.new()
	source.position=pos
	source.light_color=color
	source.light_energy=strength
	source.omni_range=radius
	source.light_cull_mask=MOONLIT
	outside.add_child(source)

func decay() -> void:
	var r := rng_larch
	var stone := scanned("concrete_pavement", Color("#837e70"),.6)
	var rust := scanned("rusty_metal_04",Color("#986851"),.57)
	var iron := scanned("green_metal_rust",Color("#494948"),.61)
	finishes={"green":material(Color("#58ae91"),.84),"iron":iron,"stone":stone,"rust":rust,"wood":scanned("dark_wooden_planks",Color("#bb9b73"),.63),"bark":scanned("dark_wooden_planks",Color("#423c36"),.52),"page":scanned("white_plaster_02",Color("#afa48b"),1.1),"amber":material(Color("#a78655"),.46),"red":material(Color("#aa2012"),1.3),"lamp":material(Color("#c5dadb"),1.3)}
	for p in [Vector3(55.8,RISE,39.7)]:
		twig(p,Vector3(.12,2.65,-.13),.42,8)
		invisible(p+Vector3.UP*1.4,Vector3(.44,2.8,.44))
	# Bent iron railings at the edge of the memorial garden.
	for z in [36.5,50.0]:
		for i in 18:
			var a := Vector3(47.8,0,z+i*.178)
			rod("iron",a,a+Vector3(.01,1.12,0),.034)
		for y in [.18,1.04]:
			detail("iron",Vector3(47.8,y,z+1.53),Vector3(.074,.073,3.2))
		invisible(Vector3(47.8,.53,z+1.53),Vector3(.1,1.06,3.2))
	# Timber poles and ceramic insulators on the residential lanes.
	for lane in [16.,70.4]:
		for side in [-1,1]:
			var x:float=lane+side*3.1
			for z in [6.4,16.]:
				var foot:=Vector3(x,0,z)
				detail("stone",foot+Vector3.UP*.26,Vector3(.26,.53,5.6))
				invisible(foot+Vector3.UP*.72,Vector3(.26,1.44,5.6))
				for end in [-2.8,2.8]:
					detail("stone",foot+Vector3(0,.78,end),Vector3(.38,1.56,.38))
					detail("linen",foot+Vector3(0,1.59,end),Vector3(.45,.08,.45))
				for i in 33:
					detail("iron",foot+Vector3(0,1.,i*.164-2.624),Vector3(.032,.94,.032))
				for y in [.65,1.36]:
					detail("linen",foot+Vector3(0,y,0),Vector3(.05,.05,5.44))
				if side==1:
					detail("lamp",foot+Vector3(0,1.8,2.8),Vector3(.17,.33,.17))
					pool(foot+Vector3(-.2,2.,2.8),Color("#fed5a4"),1.45,5.7)
		var last := Vector3.ZERO
		for z in [2.,14.,23.4,32.]:
			var foot := Vector3(lane-2.27,0,z)
			detail("bark",foot+Vector3.UP*3.48,Vector3(.18,6.96,.18))
			detail("wood",foot+Vector3.UP*6.53,Vector3(1.76,.11,.14))
			invisible(foot+Vector3.UP*1.6,Vector3(.2,3.2,.2))
			for k in [-.73,0.,.73]:
				var pin := Vector3(k,6.69,0)
				detail("linen",foot+pin,Vector3(.1,.24,.1))
				if last!=Vector3.ZERO: strand(last+pin,foot+pin,.38)
			last=foot
	# Overhead tram wires, broken connection trailing over the kerb.
	for z in [36.5,50.1,56.7]:
		var a := Vector3(48.45,0,z)
		rod("iron",a,a+Vector3.UP*7,.145)
		detail("iron",a+Vector3.UP*6.6,Vector3(.14,.14,2.4))
		for k in [-1,0,1]:
			strand(Vector3(33.58,5.88,z+k),a+Vector3(0,6.65,k),1.2+k*.24)
		invisible(a+Vector3.UP*2, Vector3(.2,4,.2))
	for k in [-.45,.45]:
		strand(Vector3(41.6+k,6.1,20.8),Vector3(41.6+k,6,65.6),.66)
	strand(Vector3(33.6,5.9,49),Vector3(36.2,.1,55),1.4)
	# Wall-mounted strip lamps lead to a row of condemned premises.
	for z in [36.8,46.4,54.4]:
		detail("iron",Vector3(34.56,4.2,z),Vector3(2.0,.085,.09))
		rod("iron",Vector3(33.6,3.4,z),Vector3(34.6,4.2,z),.07)
		detail("iron",Vector3(35.4,4.14,z),Vector3(.58,.14,1.22))
		detail("lamp",Vector3(35.4,4.04,z),Vector3(.46,.065,1.13))
		pool(Vector3(35.15,3.71,z),Color("#a3c8c8"),2.9,7)
	pool(Vector3(44,4.5,24),Color("#85a6aa"),2.3,10)
	pool(Vector3(47.1,2.9,59.7),Color("#c1d9cb"),2.6,6)
	plate("NORTH END  /  ROOMS",Vector3(34.06,2.79,54.4),PI*.5,Color("#dfcca4"),Vector2(4.92,.59),50,iron)
	plate("APOTEK",Vector3(34.1,2.78,38.4),PI*.5,Color("#c4cbc0"),Vector2(3.56,.63),54,iron)
	# Evacuation cordon pulled down beside a stalled car.
	for k in 3:
		var p := Vector3(45.06+k*1.42,.01,52.4+k*.62)
		prop(outside,"concrete_road_barrier_02",p,1.0,Color("#a59781")).rotation.y=-.41
		invisible(p+Vector3.UP*.43,Vector3(1.52,.86,.54)).rotation.y=-.41
		detail("red",p+Vector3.UP*1.04,Vector3(.12,.125,.12))
	pool(Vector3(45.1,1.28,53.0),Color("#ff3017"),1.5,3.6)
	for i in 4:
		var p := Vector3(34.3+r.randf(),.024,r.randf_range(50,51.3))
		contact(Vector3(p.x,.012,p.z),1.35,1.3)
		var bag := prop(outside,"trashbag",p,r.randf_range(.7,1.26),Color("#69665d"))
		bag.rotation.y=r.randf()*TAU
		for surface:MeshInstance3D in bag.find_children("*","MeshInstance3D",true,false):
			for idx in surface.mesh.get_surface_count():
				var skin := surface.get_active_material(idx) as StandardMaterial3D
				if skin:
					skin=skin.duplicate()
					skin.roughness=.84
					skin.metallic_specular=.13
					surface.set_surface_override_material(idx,skin)
	for i in 250:
		var z := r.randf_range(24,63)
		var x := r.randf_range(35,48)
		if i%2==0: x=36.92+r.randf_range(-.65,.65)+(9.4 if i%4==0 else 0.0)
		if not walkable(cell_at(Vector3(x,0,z))) or indoors(cell_at(Vector3(x,0,z))): continue
		var p := Vector3(x,.012 if lanes[roundi(z/CELL)][roundi(x/CELL)]!="," else -.01,z)
		var spin := Basis(Vector3.UP,r.randf()*TAU)
		if i%6==0:
			detail("page",p+Vector3.UP*.014,Vector3(.28,.005,.38),spin)
			for j in 6:
				detail("iron",p+spin*Vector3(0,.018,j*.042-.12),Vector3(.23,.002,.033 if j==0 else .009),spin)
		else:
			var s := r.randf_range(.015,.072)
			detail(["stone","rust","iron","wood"][i%4],p,Vector3(s,s*.44,s*1.64),spin*Basis(Vector3.RIGHT,r.randf_range(-.4,.4)))
	finishes["blue"]=scanned("blue_plaster_weathered",Color("#325789"),.4)
	finishes["linen"]=scanned("white_plaster_02",Color("#b7c1bc"),.74)
	finishes["wax"]=material(Color("#c78e65"))
	finishes["flame"]=material(Color("#ffbe6b"),2.8)
	finishes["reed"]=material(Color("#77603c"))
	finishes["stem"]=material(Color("#534d34"))
	finishes["glass"]=scanned("blue_plaster_weathered",Color("#50747b"),.46)
	finishes["soil"]=scanned("asphalt_02",Color("#423328"),.54)
	gardens()
	shopfronts()
	shadows()
	for kind in scraps:
		pour(BoxMesh.new(),finishes[kind],scraps[kind])
	scraps.clear()


var wall_shader: Shader
var stains := {}
func plaster(src: StandardMaterial3D) -> Material:
	if not src.albedo_texture: return src
	if stains.has(src): return stains[src]
	if not wall_shader:
		wall_shader=Shader.new()
		wall_shader.code="""
shader_type spatial;
uniform sampler2D skin:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D grime:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D exposed:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform vec3 tint:source_color;
varying vec3 wp;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
	vec2 v=vec2(wp.x+wp.z,-wp.y);
	float macro=texture(grime,v*.046).r;
	float d=texture(grime,v*.267+vec2(.06*macro,.13*macro)).r;
	float streak=texture(grime,v*vec2(.89,.088)).r;
	float g=texture(grime,v*.088).r;
	float base=1.-smoothstep(.2,2.4,wp.y);
	float damage=(1.-d)*.69+(1.-streak)*.31+(1.-g)*.19+(1.-macro)*.09+base*.12-.048;
	vec3 face=texture(skin,UV).rgb*tint;
	vec3 brick=texture(exposed,v*.43).rgb*vec3(.72,.67,.58);
	float spall=smoothstep(.94,.985,damage);
	ALBEDO=mix(face,brick,spall)*mix(vec3(1.19),vec3(.42,.46,.43),smoothstep(.74,.97,damage))*(.32+.68*smoothstep(.0,.96,wp.y));
	ROUGHNESS=.96;
}
"""
	var m:=ShaderMaterial.new()
	m.shader=wall_shader
	m.set_shader_parameter("tint",src.albedo_color)
	m.set_shader_parameter("skin",src.albedo_texture)
	m.set_shader_parameter("grime",load("res://assets/real/tex/rusty_metal_04/Diffuse.jpg"))
	m.set_shader_parameter("exposed",load("res://assets/real/tex/dark_brick_wall/Diffuse.jpg"))
	stains[src]=m
	return m

var smudges := []
func contact(p:Vector3,w:float,h:float,heading:=0.0) -> void:
	var orient := Basis(Vector3.UP,heading)*Basis(Vector3.RIGHT,-PI*.5)
	smudges.append(Transform3D(orient.scaled_local(Vector3(w,h,1)),p))

func shadows() -> void:
	var m := ShaderMaterial.new()
	m.shader=Shader.new()
	m.shader.code="""
shader_type spatial;
render_mode unshaded,depth_draw_never;
void fragment(){
	vec2 a=abs(UV*2.-1.);
	ALBEDO=vec3(.0003,.0004,.0005);
	ALPHA=.66*(1.-smoothstep(.14,1.,dot(a*a,a*a)));
}
"""
	pour(QuadMesh.new(),m,smudges)

func shopfronts() -> void:
	for z in [38.4,54.4]:
		detail("iron",Vector3(33.83,2.79,z),Vector3(.46,.51,3.54))
		for y in [2.4,2.24,2.08]:
			detail("rust",Vector3(33.91,y,z),Vector3(.15,.128,3.47))
	detail("iron",Vector3(34.56,3.85,40.5),Vector3(1.98,.12,.12))
	for k in [-.33,.33]:
		rod("iron",Vector3(35+k,3.85,40.5),Vector3(35+k,3.02,40.5),.04)
	for dim in [Vector3(.39,1.3,.19),Vector3(1.3,.39,.19)]:
		detail("iron",Vector3(35,3.05,40.5),dim)
		detail("green",Vector3(35,3.05,40.59),dim-Vector3(.12,.12,.12))
	pool(Vector3(34.73,3.07,40.92),Color("#5bdeb0"),1.7,3.65)
	for z in [35.2,38.4,41.6,44.8,51.2,54.4]:
		contact(Vector3(33.85,.012,z),2,4.7)
	detail("wood",Vector3(33.94,1.6,54.55),Vector3(.31,1.74,2.52))
	for z in [53.8,54.52,55.29]:
		var f:=Transform3D(Basis(Vector3.UP,PI*.5),Vector3(34.11,1.63,z))
		f.basis=f.basis*Basis(Vector3.BACK,sin(z*10)*.13)
		detail("page",f.origin,Vector3(.59,.83,.013),f.basis)
		var heading:=Label3D.new()
		heading.text="MISSING" if z<55 else "EVACUATE"
		heading.font=preload("res://assets/plex.ttf")
		heading.pixel_size=.0028
		heading.font_size=35
		heading.outline_size=0
		heading.modulate=Color("#351712")
		heading.shaded=true
		heading.transform=f.translated_local(Vector3(0,.31,.013))
		outside.add_child(heading)
		for j in 10:
			detail("iron",f*Vector3(0,-.32+j*.055,.01),Vector3(.48 if j<4 else .31,.018,.004),f.basis)


# Give the lobby a dedicated ledge and keep street supplies off the pavement.
func add_supply_stand(cell: Vector2i, color: Color) -> Node3D:
	var lobby := cell == Vector2i(11,5)
	if not lobby and indoors(cell):
		return super(cell,color)
	var facing := Vector3.FORWARD
	var pos := at(cell)+Vector3(.86,.95,1.21)
	if not lobby:
		facing = Vector3.LEFT if cell.x==23 else Vector3.RIGHT if cell.x==4 else Vector3.FORWARD
		pos = at(cell)-facing*1.21+Vector3.UP*.94
	var f := Transform3D(Basis(Vector3.UP,atan2(facing.x,facing.z)),pos)
	var parent := self if lobby else outside
	var finish := scanned("dark_wooden_planks",Color("#987655"),.84) if lobby else scanned("green_metal_rust",Color("#768180"),.7)
	var ledge := box(parent,pos,Vector3(.91,.065,.51),finish)
	ledge.basis=f.basis
	for x in [-.32,.32]:
		var bracket := box(parent,f*Vector3(x,-.16,-.06),Vector3(.05,.06,.42),finish)
		bracket.basis=f.basis*Basis(Vector3.RIGHT,-.58)
	if not lobby:
		# The deep imported porches sit behind the original shelf positions.
		if cell.y==20:
			for side in [-1,1]:
				box(parent,f*Vector3(.34*side,-.48,-.19),Vector3(.055,.91,.055),finish).basis=f.basis
		var back := box(parent,f*Vector3(0,.37,-.225),Vector3(.91,.72,.07),finish)
		back.basis=f.basis
		plate("FIRST AID" if color==Color.WHITE else "EMERGENCY",f*Vector3(0,.54,-.17),atan2(facing.x,facing.z),Color("#cfd6bb"),Vector2(.84,.19))
	var pickup := Node3D.new()
	pickup.position=f*Vector3(0,.063,.045)
	add_child(pickup)
	return pickup

# A perpendicular building closes each street beyond the physical perimeter.
func road_ends() -> void:
	for end in [[Vector2i(-2,7),Vector2i.LEFT,4,"FREIGHT DEPOT"],[Vector2i(30,7),Vector2i.RIGHT,4,"EAST TERMINAL"],[Vector2i(-2,18),Vector2i.LEFT,3,"WEST YARD"],[Vector2i(30,18),Vector2i.RIGHT,3,"TRAM DEPOT"],[Vector2i(4,-2),Vector2i.UP,3,"COLD STORE"],[Vector2i(21,-2),Vector2i.UP,3,"RAIL WORKS"]]:
		var side:Vector2i=end[1]
		var count:int=end[2]
		var step:=Vector2i(0,1) if side.x else Vector2i(1,0)
		for i in count:
			house(end[0]+step*i,side)
		var inward := -Vector3(side.x,0,side.y)
		var origin := at(end[0])+Vector3(step.x,0,step.y)*CELL*(count-1)*.5-inward*1.6
		var yaw := atan2(inward.x,inward.z)
		var f := Transform3D(Basis(Vector3.UP,yaw),origin)
		var span := CELL*count
		detail("stone",f*Vector3(0,1.98,.43),Vector3(span,4,.46),f.basis)
		detail("iron",f*Vector3(0,1.58,.72),Vector3(5.8,3.2,.16),f.basis)
		for j in 23:
			detail("rust",f*Vector3(0,.08+j*.132,.824),Vector3(5.74,.036,.048),f.basis)
		for x in [-3.1,3.1]:
			detail("stone",f*Vector3(x,1.8,.78),Vector3(.44,3.6,.59),f.basis)
			detail("amber",f*Vector3(x,2.95,1.1),Vector3(.24,.17,.12),f.basis)
		detail("iron",f*Vector3(0,4,.85),Vector3(span,.24,1.5),f.basis)
		plate(end[3],f*Vector3(0,3.5,.87),yaw,Color("#d4c6a9"),Vector2(5.4,.57))
		pool(f*Vector3(0,3.45,3.1),Color("#efba84"),3.5,8)
		var gate := 9.0 if side.x else 9.28
		for x in [-span*.36,span*.36]:
			detail("iron",f*Vector3(x,1.15,gate),Vector3(.13,2.3,.13),f.basis)
			detail("red",f*Vector3(x,2.35,gate),Vector3(.16,.19,.16),f.basis)
		detail("iron",f*Vector3(0,1.7,gate),Vector3(span*.74,.16,.12),f.basis)
		plate("ROAD CLOSED",f*Vector3(0,1.7,gate+.095),yaw,Color("#edcf9f"),Vector2(2.2,.43))
		pool(f*Vector3(0,2.8,gate+1.4),Color("#a1bfc5"),1.7,6)

func gardens() -> void:
	var r := RandomNumberGenerator.new()
	r.seed=1891
	# Paired sunken beds leave a north-south path and the east-west sightline open.
	for x in [49.6]:
		for z in [35.2,54.4]:
			var foot := Vector3(x,0,z)
			detail("soil",foot+Vector3.UP*.09,Vector3(4.7,.18,2.04))
			for signum in [-1,1]:
				detail("stone",foot+Vector3(0,.16,signum*1.08),Vector3(5.12,.32,.18))
				detail("stone",foot+Vector3(signum*2.44,.16,0),Vector3(.24,.32,2.05))
				twig(foot+Vector3(signum*1.63,.14,0),Vector3(r.randf_range(-.36,.36),2.52,.1),.35,7)
			for j in 57:
				var p := foot+Vector3(r.randf_range(-2.2,2.2),.16,r.randf_range(-.93,.93))
				for blade in 6:
					rod("reed" if blade%3==0 else "stem",p,p+Vector3(r.randf_range(-.23,.23),r.randf_range(.12,.56),r.randf_range(-.22,.22)),.012)
			invisible(foot+Vector3.UP*.41,Vector3(5.1,.82,2.32))
			for offset in [-1,0,1]: taken[cell_at(foot)+Vector2i(offset,0)]=true
			contact(foot+Vector3.UP*.013,11,3.7)
			var lamp := foot+Vector3(1.1,0,2.1 if z<44 else -2.1)
			detail("iron",lamp+Vector3.UP*2,Vector3(.11,4,.11))
			detail("iron",lamp+Vector3.UP*.47,Vector3(.24,.94,.24))
			detail("iron",lamp+Vector3.UP*3.94,Vector3(1.67,.1,.13))
			for s in [-.72,.72]:
				detail("iron",lamp+Vector3(s,3.82,0),Vector3(.46,.19,.46))
				detail("lamp",lamp+Vector3(s,3.68,0),Vector3(.34,.11,.34))
			invisible(lamp+Vector3.UP*2,Vector3(.22,4,.22))
			pool(lamp+Vector3.UP*3.45,Color("#a2c6c9"),3.8,9)
	var centre:=at(Vector2i(20,14))
	contact(centre+Vector3.UP*.014,6.2,5.6)
	for i in 16:
		var b:=Basis(Vector3.UP,i*TAU/16)
		detail("stone",centre+b*Vector3(0,.042,3.25),Vector3(1.27,.08,.42),b)
		detail("rust",centre+b*Vector3(0,.024,3.6),Vector3(1.4,.04,.12),b)
	for i in 26:
		var a:float=-1.24+i*.098+r.randf_range(-.012,.012)
		var p := centre+Vector3(a,0,1.81+r.randf_range(.0,.34))
		var h:=r.randf_range(.08,.2)
		detail("wax",p+Vector3.UP*h*.5,Vector3(.066,h,.066))
		if i%3: detail("flame",p+Vector3.UP*(h+.024),Vector3(.024,.05,.024))
	pool(centre+Vector3(.2,.52,1.66),Color("#ffa15a"),2.4,3.6)
	pool(centre+Vector3(-2.2,3.3,1.7),Color("#bdd8cf"),4.3,7.8)
	for i in 110:
		var pos:=Vector3(r.randf_range(53,75),RISE+.018,r.randf_range(37,52.6))
		if absf(pos.z-44.8)>6:
			detail("reed",pos,Vector3(.085,.012,.16),Basis(Vector3.UP,r.randf()*TAU))
	tram_stop()

func tram_stop() -> void:
	var c:=Vector3(74.6,RISE,40.5)
	for z in [-2.3,0,2.3]:
		var p:=c+Vector3(0,0,z)
		detail("iron",p+Vector3.UP*1.6,Vector3(.14,3.2,.14))
		rod("iron",p+Vector3(0,2.18,0),p+Vector3(-1.5,3.08,0),.09)
		detail("iron",p+Vector3(-.72,3.08,0),Vector3(3.47,.12,.1))
	for i in 2:
		var p:=c+Vector3(0,1.45,-1.15+i*2.3)
		detail("blue",p-Vector3.UP*.79,Vector3(.05,1.16,2.18))
		detail("glass",p+Vector3.UP*.56,Vector3(.05,1.54,2.18))
		for y in [-1.25,-.66,1.35]: detail("iron",p+Vector3(0,y,0),Vector3(.11,.07,2.24))
		if i==0:
			detail("lamp",p+Vector3(-1.13,1.51,0),Vector3(.14,.07,1.44))
			pool(p+Vector3(-1.12,1.36,0),Color("#a4cdd5"),2.5,5)
	detail("iron",c+Vector3(-.76,3.18,0),Vector3(3.66,.14,4.85))
	detail("blue",c+Vector3(-2.52,3.04,0),Vector3(.16,.35,4.85))
	plate("LARCH SQUARE    /    04",c+Vector3(-2.63,3.02,0),-PI*.5,Color("#d5d4ba"),Vector2(4.44,.46))
	plate("SERVICE SUSPENDED",c+Vector3(-.09,1.68,1.16),-PI*.5,Color("#eed7b3"),Vector2(1.94,.37))
	invisible(c+Vector3.UP*1.5,Vector3(.15,3,4.7))
	# Only the two benches occupy cell centres. The rear screen runs between columns.
	for i in [12,13]: taken[Vector2i(23,i)]=true
	for z in [1.12]:
		obstacle("painted_wooden_bench",c+Vector3(-.56,.01,z),-PI*.5,Vector3(1.6,.9,.56),Color("#897860"))
	contact(c+Vector3(-.45,.013,0),3.7,5)
	# Old route diagram under the canopy. Interchanges, departures and a torn notice.
	pool(c+Vector3(-3.42,3.54,.12),Color("#bbcebd"),1.45,4.7)
	var board := c+Vector3(-.1,1.58,-1.15)
	detail("iron",board,Vector3(.1,1.52,1.82))
	detail("page",board+Vector3(-.055,0,0),Vector3(.02,1.44,1.74))
	plate("04   /   LAST SERVICE",board+Vector3(-.09,.55,0),-PI*.5,Color("#dfdfc8"),Vector2(1.64,.24))
	for i in 7:
		var tick := board+Vector3(-.077,.25,-.68+.22*i)
		detail("rust",tick,Vector3(.012,.036,.22))
		detail("iron",tick+Vector3(-.012,0,0),Vector3(.014,.092,.075))
		for j in 6:
			detail("iron",tick+Vector3(0,-.24-.094*j,0),Vector3(.014,.019,.14))
	pool(board+Vector3(-.7,.58,0),Color("#b7cfc2"),.8,2.4)
	for i in 5:
		var notice := c+Vector3(-.057,1.12+.08*sin(i*2),.42+i*.36)
		var rot := Basis(Vector3.RIGHT,.16*sin(i*3.4))
		detail("page",notice,Vector3(.01,.43,.294),rot)
		for j in 6:
			detail("iron",notice+rot*Vector3(-.008,.145-j*.052,0),Vector3(.005,.028 if j==0 else .011,.21),rot)
	# Two posters have fallen loose under the seats.
	for j in 2:
		var sheet_pos:=c+Vector3(-1.23-j*.67,.016,1.65+j*.26)
		detail("page",sheet_pos,Vector3(.29,.006,.42),Basis(Vector3.UP,.27+j))


func window_batch(source: ArrayMesh, pane: int, places: Array) -> void:
	var frame := ArrayMesh.new()
	var glass := ArrayMesh.new()
	for i in source.get_surface_count():
		var target := glass if i == pane else frame
		target.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,source.surface_get_arrays(i))
		target.surface_set_material(target.get_surface_count()-1,source.surface_get_material(i))
	pour(frame,null,places)
	pour(glass,null,places)
	var batch: MultiMesh = outside.get_child(-1).multimesh
	for i in places.size():
		var pose: Transform3D = places[i]
		var bounds: AABB = Transform3D(Basis.from_scale(pose.basis.get_scale().abs()),Vector3.ZERO)*glass.get_aabb()
		pose.origin = pose * glass.get_aabb().get_center()
		pose.basis = pose.basis.orthonormalized()
		if pose.origin.y < 25:
			windows.append({"pose":pose,"half":bounds.size*.5,"batch":batch,"index":i,"recess":absf(glass.get_aabb().get_center().z)+.02})
