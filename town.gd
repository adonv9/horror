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
	"#_,_______________________,_#",
	"#_,_#.....####____________,_#",
	"#_,_#.....####____________,_#",
	"#_,_#.....####____________,_#",
	"#_,_####.#####____________,_#",
	"#_,_,,,,,,,,,,____________,_#",
	"#_,_##########____________,_#",
	"#_,_##########____________,_#",
	"#_,_______________________,_#",
	"#,,,,,,,,,,,,,,,,,,,,,,,,,,,#",
	"#_________________S_________#",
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
	preload("res://assets/real/cars/car_black.glb"),
	preload("res://assets/real/cars/car_blue.glb"),
	preload("res://assets/real/cars/car_beige.glb"),
]
const CALL := [
	["(Somebody breathing. A train, a long way off.)", 3.4],
	["Are you at the police station?  Don't answer.  It listens.", 4.0],
	["Every officer on shift went down to the platform.\nI counted them onto the train.", 4.4],
	["There was one doll left over.  I put her in your cell.", 3.8],
	["Do you hear the lock? Stay on the line.", 3.2],
]
const ARRIVAL := [
	["Larch Street.  Still 02:17.", 3.2],
	["The police station is across the square, on the far side of the road.", 4.2],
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
var batches := {}
var sheets := {}
var blocks := {}
var parts := {}
var hung: Array[Vector3] = []
var pipes: Array[Vector3] = []
var taken := {}
var girl: Node3D = preload("res://still.gd").new()
var yard: Node3D = preload("res://yard.gd").new()
var game_node: Node


func _init() -> void:
	stage = 3


func indoors(cell: Vector2i) -> bool:
	return walkable(cell) and not lanes[cell.y][cell.x] in [",", "_", "S"]


func _ready() -> void:
	lanes = TOWN_LANES
	add_child(outside)
	var sky := Environment.new()
	var clouds := PanoramaSkyMaterial.new()
	clouds.panorama = load("res://assets/real/sky/kloppenheim_02_puresky.hdr")
	clouds.energy_multiplier = .135
	sky.sky = Sky.new()
	sky.sky.sky_material = clouds
	sky.background_mode = Environment.BG_SKY
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color("#8797ad")
	sky.ambient_light_energy = .265
	sky.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	sky.fog_enabled = true
	sky.fog_light_color = Color("#1b242a")
	sky.fog_density = .016
	sky.fog_sky_affect = .6
	sky.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	Mood.air(sky, false)
	var world := WorldEnvironment.new()
	world.environment = sky
	add_child(world)
	# Moonlight only touches what is out of doors.
	var moon := DirectionalLight3D.new()
	moon.rotation = Vector3(-.85, .65, 0)
	moon.light_color = Color("#93a9c9")
	moon.light_energy = .81
	moon.light_cull_mask = MOONLIT
	moon.shadow_enabled = true
	moon.shadow_bias = .045
	moon.shadow_normal_bias = 1.05
	moon.directional_shadow_fade_start = .82
	moon.directional_shadow_max_distance = 70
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
	build_block()
	build_square()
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
	raise_towers()
	for item: GeometryInstance3D in outside.find_children("*", "GeometryInstance3D", true, false):
		item.layers |= MOONLIT
	add_child(dressing)
	for source: Light3D in find_children("*", "Light3D", true, false):
		if source is DirectionalLight3D:
			continue
		circuits.append([source, source.light_energy if source != red else .9, circuits.size() * 1.731])

var circuits := []

func surge() -> void:
	for row in circuits:
		var bulb: Light3D = row[0]
		if not is_instance_valid(bulb) or bulb.light_energy <= 0:
			continue
		var t: float = clock + row[2]
		var power := .71 + .14*sin(16*t) + .09*sin(39*t)
		if sin(t*2.7) + cos(7.6*t) > 1.18 or fmod(t,5.23) < .13:
			power *= .08
		bulb.light_energy = row[1] * power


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
				mesh.surface_set_material(i, sample.get_surface_override_material(i))
			dressed[look] = mesh
			sample.free()
		if key[1].begins_with("window_centered_"):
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
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if key[4] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(outside if key[4] else self).add_child(item)
	batches.clear()


func build_block() -> void:
	var asphalt := scanned("asphalt_02", Color("#53585a"), .34)
	var paving := scanned("concrete_pavement", Color("#868a8b"), .42)
	var setts := scanned("cobblestone_floor_04", Color("#85827c"), .30)
	var middle := at(Vector2i(14, 11))
	invisible(middle + Vector3.DOWN * .51, Vector3(150, 1, 130))
	# Small slabs, because each one can only be lit by a few lamps.
	for x in range(-9, 38, 3):
		for z in range(-9, 31, 3):
			box(outside, at(Vector2i(x, z)) + Vector3.DOWN * .15, Vector3(CELL * 3, .27, CELL * 3), asphalt)
	for z in lanes.size():
		for x in lanes[z].length():
			var cell := Vector2i(x, z)
			if not walkable(cell) or indoors(cell):
				continue
			if lanes[z][x] != ",":
				var square: bool = x >= 14 and x <= 25 and z >= 11 and z <= 17
				box(outside, at(cell) + Vector3.DOWN * .06, Vector3(CELL, .13, CELL), setts if square else paving)
				kerbs(cell)
			for side: Vector2i in MOVES:
				var next := cell + side
				if next.x < 1 and z in [7, 8, 9, 10, 18, 19, 20] or next.x > 27 and z in [7, 8, 9, 10, 18, 19, 20] or next.y < 1:
					continue
				if not walkable(next) or indoors(next):
					house(cell, side)
	# Where the map stops, the roads run on into the dark.
	for i in range(1, 6):
		for row in [[7, Vector2i.UP], [10, Vector2i.DOWN], [18, Vector2i.UP], [20, Vector2i.DOWN]]:
			house(Vector2i(1 - i, row[0]), row[1])
			house(Vector2i(27 + i, row[0]), row[1])
		for column in [[4, Vector2i.LEFT], [6, Vector2i.RIGHT], [21, Vector2i.LEFT], [23, Vector2i.RIGHT]]:
			house(Vector2i(column[0], 1 - i), column[1])
	for row in [7,8,9,10,18,19,20]:
		house(Vector2i(-4,row),Vector2i.LEFT)
		house(Vector2i(32,row),Vector2i.RIGHT)
	for col in [4,5,6,21,22,23]:
		house(Vector2i(col,-4),Vector2i.UP)
	# Continuous backing also hides the horizon at the joints between bays.
	for x in [-15,105]:
		block("brick",Vector3(x,10,44),Vector3(1,22,50))
	for x in [16,70.4]:
		block("brick",Vector3(x,10,-15),Vector3(11,22,1))
	road_paint()
	for end in [[.65,27.2,PI/2,0],[88.95,27.2,-PI/2,1],[.65,60.8,PI/2,2],[88.95,60.8,-PI/2,3],[16,.65,0,4],[70.4,.65,0,5]]:
		wreck(Vector3(end[0],0,end[1]),end[2],end[3])
	street_life()


func road(cell: Vector2i) -> bool:
	return walkable(cell) and lanes[cell.y][cell.x] == ","


# Cut stones along the road. Where two rows meet at a corner, one stops short.
func kerbs(cell: Vector2i) -> void:
	for side: Vector2i in MOVES:
		if not road(cell + side):
			continue
		var long := CELL
		var slide := 0.0
		if side.y:
			for way in [-1, 1]:
				if road(cell + Vector2i(way, 0)):
					long -= .13
					slide -= way * .065
		var turn := Basis(Vector3.UP, PI * .5 if side.x else 0.0)
		part_at("kerb", Transform3D(turn.scaled_local(Vector3(long / 3.0, 1, 1)), at(cell) + Vector3(side.x, 0, side.y) * 1.56 + Vector3(slide, 0, 0)))


# --- The parts made in Blender ------------------------------------------------

func part_at(part: String, place: Transform3D) -> void:
	var key := [part, Vector2i(floori(place.origin.x / 24.0), floori(place.origin.z / 24.0))]
	if not parts.has(key):
		parts[key] = []
	parts[key].append(place)


# A part on a house front. Sideways and up are in metres from its middle.
func fit(front: Transform3D, part: String, height := 0.0, sideways := 0.0, wide := CELL / 3.0, tall := 1.0) -> void:
	part_at(part, front * Transform3D(Basis.from_scale(Vector3(wide, tall, 1)), Vector3(sideways, height, 0)))


func flush_parts() -> void:
	var iron := material(Color("#1c1f20"))
	iron.roughness = .55
	iron.cull_mode = BaseMaterial3D.CULL_DISABLED
	var pane := material(Color("#0c0f10"))
	pane.roughness = .09
	pane.metallic_specular = .7
	var looks := {
		"soot black stone": scanned("worn_tile_floor", Color("#c6cac7"), .6),
		"stained plinth": scanned("white_plaster_02", Color("#8f938f"), .5),
		"stone trim": scanned("white_plaster_02", Color("#8d8d88"), .5),
		"kerb stone": scanned("granite_tile", Color("#c4c4c0"), .8),
		"rusty iron": scanned("rusty_metal_04", Color("#7a7876"), .8),
		"old boards": scanned("dark_wooden_planks", Color("#b9b3a6"), .6),
		"dark room": material(Color("#08090b")),
		"dirty shop glass": pane,
		"black iron": iron,
		"bulb": material(Color("#ffb164"), 4.0 if Mood.full() else 1.2),
	}
	looks["stained plinth"].set_shader_parameter("dirt", 1.4)
	var sodden := material(Color("#4c4b43"))
	sodden.cull_mode = BaseMaterial3D.CULL_DISABLED
	var kit := (load("res://assets/real/street_kit.scn") as PackedScene).instantiate()
	var dressed := {}
	for item: MeshInstance3D in kit.get_children():
		var mesh: ArrayMesh = item.mesh.duplicate()
		for i in mesh.get_surface_count():
			mesh.surface_set_material(i, sodden if item.name == "litter" else looks[mesh.surface_get_name(i)])
		dressed[str(item.name)] = mesh
	kit.free()
	for key: Array in parts:
		if key[0] == "arch":
			window_batch(dressed[key[0]],2,parts[key])
			continue
		pour(dressed[key[0]], null, parts[key])
		outside.get_child(-1).set_meta("part", key[0])
	parts.clear()


# A bare bulb under an iron shade. Only ever on a wall.
func shade_lamp(front: Transform3D, sideways := 0.0, height := 0.0) -> void:
	var spot := front * Vector3(sideways, 2.68 + height, .34)
	for other: Vector3 in hung:
		if other.distance_to(spot) < 14.0:
			return
	hung.append(spot)
	fit(front, "lamp", height, sideways, 1.0)
	var light := SpotLight3D.new()
	light.position = spot
	light.rotation = Vector3(-PI * .5, 0, 0)
	light.light_color = Color("#ffc27c")
	light.light_energy = 2.8 if Mood.full() else .85
	light.light_volumetric_fog_energy = 1.6
	light.light_specular = .5
	light.shadow_enabled = true
	light.distance_fade_shadow = 19.0
	light.spot_range = 7.5
	light.spot_angle = 74
	light.spot_angle_attenuation = .7
	light.spot_attenuation = 1.2
	light.distance_fade_enabled = true
	light.distance_fade_begin = 28
	light.distance_fade_length = 12
	outside.add_child(light)


# A drainpipe where one house meets the next, unless another is already there.
func drainpipe(front: Transform3D, sideways: float, top: float) -> void:
	var foot := front * Vector3(sideways, 0, .27)
	for other: Vector3 in pipes:
		if other.distance_to(foot) < .5:
			return
	pipes.append(foot)
	fit(front, "pipe_foot", 0.0, sideways + 1.34, 1.0)
	var run := top - .36
	var lengths := ceili(run / 3.0)
	for i in lengths:
		fit(front, "pipe", .36 + run * i / lengths, sideways + 1.34, 1.0, run / lengths / 3.0)


# Cables over the streets, rubbish at the walls, and sodden paper everywhere.
func street_life() -> void:
	for line in [[11.2, 1.5, 9.6, 0, 7.6], [11.2, 3.5, 9.6, 0, 8.4], [11.2, 5.5, 9.6, 0, 7.1], [65.6, 2.5, 9.6, 0, 7.8], [65.6, 4.5, 9.6, 0, 8.5], [1.6, 11.5, 9.6, 0, 7.4], [1.6, 13.5, 9.6, 0, 8.3], [1.6, 16.5, 9.6, 0, 7.0], [5.5, 46.4, 3.2, 1, 6.9], [7.5, 46.4, 3.2, 1, 7.7], [10.5, 46.4, 3.2, 1, 7.2], [6.5, 20.8, 12.8, 1, 8.2], [10.5, 20.8, 12.8, 1, 7.6], [8.5, 56.0, 9.6, 1, 7.9], [11.5, 56.0, 9.6, 1, 7.3]]:
		var across: bool = line[3] == 1
		var from := Vector3(line[0] * CELL, line[4], line[1]) if across else Vector3(line[0], line[4], line[1] * CELL)
		part_at("span", Transform3D(Basis(Vector3.UP, -PI * .5 if across else 0.0).scaled_local(Vector3(line[2], line[2] / 7.0, 1)), from))
	for gutter in [[4.8, 7.75], [11.3, 9.25], [23.8, 7.75], [26.2, 9.25], [3.7, 18.75], [18.5, 19.25]]:
		box(outside, Vector3(gutter[0] * CELL, -.010, gutter[1] * CELL), Vector3(.65, .012, .24), material(Color("#1b1e20")))
		for slot in 4:
			box(outside, Vector3(gutter[0] * CELL - .24 + slot * .16, -.002, gutter[1] * CELL), Vector3(.07, .006, .17), material(Color("#4b5050")))
	for pile in [["cardboard_box_01", 8.35, 6.66, .4, 1.3], ["cardboard_box_01", 8.62, 6.68, -.2, 1.0], ["plastic_crate_02", 18.35, 6.66, .6, 1.0], ["plastic_crate_02", 3.35, 10.36, .3, 1.0], ["cardboard_box_01", 12.35, 10.34, .5, 1.2], ["cardboard_box_01", 6.4, 17.66, -.4, 1.2], ["plastic_crate_02", 10.3, 17.66, .2, 1.0], ["cardboard_box_01", 14.3, 20.34, .2, 1.3], ["trashbag", 19.4, 6.68, .5, 1.1], ["trashbag", 19.62, 6.70, 2.0, 1.0], ["trashbag", 12.65, 17.68, 1.0, 1.1], ["trashbag", 4.3, 20.34, 2.2, 1.1], ["trashbag", 25.6, 6.68, 1.4, 1.1]]:
		var item := prop(outside, pile[0], Vector3(pile[1] * CELL, .006, pile[2] * CELL), pile[4], Color("#77746c") if pile[0] != "trashbag" else Color("#666666"))
		item.rotation.y = pile[3]
	var random := RandomNumberGenerator.new()
	random.seed = 34
	for i in 190:
		var cell := Vector2i(random.randi_range(1, 27), random.randi_range(1, 20))
		if not walkable(cell) or indoors(cell):
			continue
		var spot := at(cell) + Vector3(random.randf_range(-1.35, 1.35), -.014 if road(cell) else .006, random.randf_range(-1.35, 1.35))
		part_at("litter", Transform3D(Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * random.randf_range(.5, 1.5)), spot))


# One front, one cell wide. Neighbouring cells share a style so they read as a
# building rather than a row of tiles.
func house(cell: Vector2i, side: Vector2i) -> void:
	var normal := -Vector3(side.x, 0, side.y)
	var edge := at(cell) - normal * 1.6
	var run := cell.x if side.x == 0 else cell.y
	var police := side == Vector2i.UP and cell.y == 7 and cell.x >= 11 and cell.x <= 16
	var shop := side == Vector2i.DOWN and cell.y == 10 and cell.x >= 5 and cell.x <= 9
	var entrance := [cell, cell + side] in DOORWAYS
	var lot := posmod(floori((run + side.x * 2 + side.y) / 4.0) * 5 + (3 if side.y > 0 else 0) + side.x * 2 + (cell.y if side.y else cell.x), 7)
	if shop:
		lot = 1
	var kit: String = BRICK if police or lot in [1, 4, 6] else FLATS
	var tint: Color = [Color("#b9a173"), Color("#8f786c"), Color("#9aa49b"), Color("#82978a"), Color("#737675"), Color("#b0a488"), Color("#97867c")][lot]
	if police:
		tint = Color("#8b7466")
	# Continue the same modular window bays up to the roof.
	var floors := 4 if police else 3
	var storeys: int = 5 if police else [4, 7, 5, 8, 6, 4, 9][lot] + posmod(cell.x / 9 + cell.y / 7, 3)
	var pick := posmod(run * 7 + cell.y * 5 + side.y * 3 + side.x, 6)
	var way_up: bool = lanes[clampi(cell.y, 0, 21)][clampi(cell.x, 0, 28)] == "S"
	# Some houses stand on a stone arcade, which lifts everything above it.
	var place := posmod(run + side.x * 2 + side.y, 4)
	var arcade: bool = kit == FLATS and lot in [0, 3, 5] and not (side == Vector2i.DOWN and cell.y == 20 and cell.x in range(15, 19))
	var lift := .91 if arcade else 0.0
	var tall := floors * 3.0 + lift
	var open := entrance or shop
	var base := 3.06 if open else (3.9 if arcade else 0.0)
	block("dark", edge - normal * .42 + Vector3.UP * (tall + base) * .5, Vector3(CELL-.52, tall - base, .32) if side.x == 0 else Vector3(.32, tall - base, CELL-.52))
	if arcade:
		block("dark", edge - normal * .80 + Vector3.UP * 1.95, Vector3(CELL-.54, 3.9, .36) if side.x == 0 else Vector3(.36, 3.9, CELL-.54))
	tower(cell, side, edge, normal, tall, storeys, kit, tint, lot, lift)
	if not open:
		invisible(edge - normal * .2 + Vector3.UP * 2, Vector3(CELL, 4, .4) if side.x == 0 else Vector3(.4, 4, CELL))
	# Cover outside seams with a recessed stone corner pier.
	var tangent := Vector2i(-side.y,side.x)
	for signum in [-1,1]:
		var neighbor: Vector2i = cell + tangent*signum
		if not shop and walkable(neighbor) and walkable(neighbor+side) and not indoors(neighbor+side):
			var corner: Vector3 = edge + Vector3(tangent.x,0,tangent.y)*signum*(CELL*.5-.068)
			block("brick",corner+Vector3.UP*(storeys*1.5+lift*.5),Vector3(.27,storeys*3.+lift,.27))
	var front := Transform3D(Basis(Vector3.UP, atan2(normal.x, normal.z)), edge)
	var trim := Color("#6a655e") if kit == FLATS else Color("#8a8a86")
	if side == Vector2i.UP and cell.y == 7 and cell.x in [3,8,19,25]:
		var shop_names := {3:"KING’S  ELECTRIC",8:"RIALTO   CINEMA",19:"POST  OFFICE",25:"HART  &  SONS"}
		var paint := worn(Color("#663735") if cell.x in [8,19] else Color("#234740"))
		var y := 3.28 if arcade else 2.67
		enamel(outside,shop_names[cell.x],edge+Vector3(0,y,.31),0,Vector2(4.78,.52),Color("#ddd1ad"),paint)
		box(outside,edge+Vector3(0,y-.37,.68),Vector3(4.84,.12,1.44),paint).rotation.x=.075
		for i in 16:
			box(outside,edge+Vector3((i-7.5)*.30,y-.51,1.38),Vector3(.30,.18,.05),paint if i%2 else material(Color("#736654")))
	if shop:
		pass
	elif arcade:
		fit(front, "boards" if posmod(run * 5 + lot + cell.y, 7) in [2, 5] else "arch")
		fit(front, "string")
		fit(front, "wallcable", 3.62)
		if place == 1:
			shade_lamp(front, CELL * .5 * signf(front.basis.x.dot(Vector3(absi(side.y), 0, absi(side.x)))), .22)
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
			if posmod(run, 2):
				fit(front, "canopy", .16)
			else:
				shade_lamp(front)
		else:
			panel(front, kit, "wall_window_centered_medium_01", 0, tint)
			panel(front, kit, "window_centered_medium_01", 0, trim)
	elif pick in [1, 4]:
		panel(front, kit, "wall_door_centered_small_01", 0, tint)
		panel(front, kit, "door_centered_small_01", 0, trim)
		fit(front, "plinth_door")
		shade_lamp(front)
	else:
		fit(front, "plinth")
		panel(front, kit, "wall_window_centered_small_01", 0, tint)
		panel(front, kit, "window_centered_small_01", 0, trim)
	for level in range(1, floors):
		var width := "large" if police or (lot + level) % 3 == 0 else ("medium" if kit == BRICK else "small")
		var kind := "%s_0%d" % [width, 1 + (level + lot) % 2]
		panel(front, kit, "wall_window_centered_" + kind, level * 3.0 + lift, tint)
		panel(front, kit, "window_centered_" + kind, level * 3.0 + lift, trim)
		if level == 1 and not police and not shop and place in [1,2] and lot in [0,2,3,6]:
			balcony(front,3.0+lift)
	if kit == BRICK:
		panel(front, kit, "cornice01_standard_standard_01", 2.95, trim)
		panel(front, kit, "crown_standard_standard_01", storeys * 3.0 - .1, trim)
	else:
		if not arcade:
			panel(front, kit, "cornice_standard_standard_01", 2.9, tint)
		panel(front, kit, "crown_standard_standard_01", storeys * 3.0 + lift, trim)
	panel(front, kit, "cornice01_standard_standard_01" if kit == BRICK else "cornice_standard_standard_01", tall - .05, trim if kit == BRICK else tint)
	if place == 0 and not (police or open or way_up):
		drainpipe(front, -(CELL * .5 - .16) * signf(front.basis.x.dot(Vector3(absi(side.y), 0, absi(side.x)))), storeys * 3.0 + lift - .1)


# Recess the backing on every side so it cannot cover adjacent window bays.
func tower(cell: Vector2i, side: Vector2i, edge: Vector3, normal: Vector3, from: float, storeys: int, kit: String, tint: Color, lot: int, lift: float) -> void:
	var deep := 1
	for step in [2, 3]:
		var behind: Vector2i = cell + side * step
		if walkable(behind) and not indoors(behind) or behind.x in range(16, 20) and behind.y in range(3, 6):
			break
		deep = step
	var size := deep * CELL - .72
	var top := storeys * 3.0 + lift
	var middle := edge - normal * (size * .5 + .32) + Vector3.UP * (from + top) * .5
	block("brick", middle, Vector3(CELL-.02, top - from, size) if side.x == 0 else Vector3(size, top - from, CELL-.02))
	var turn := Basis(Vector3.UP, atan2(normal.x, normal.z))
	var front := Transform3D(turn, edge)
	var trim := Color("#6a655e") if kit == FLATS else Color("#8a8a86")
	for level in range(roundi((from - lift) / 3.0), storeys):
		var kind := ("medium" if kit == BRICK else "small") + "_0%d" % (1 + (level + lot) % 2)
		panel(front, kit, "wall_window_centered_" + kind, level * 3.0 + lift, tint)
		panel(front, kit, "window_centered_" + kind, level * 3.0 + lift, trim)


# A lamp behind a blind: dim, and dark where the moon would otherwise whiten it.
func glow(color: Color) -> StandardMaterial3D:
	var surface := material(color, .30)
	surface.albedo_color = color * .12
	return surface


func sheet(look: String, tint: Color, place: Transform3D) -> void:
	var key := [look, tint, Vector2i(floori(place.origin.x / 32.0), floori(place.origin.z / 32.0))]
	if not sheets.has(key):
		sheets[key] = []
	sheets[key].append(place)


func block(look: String, middle: Vector3, size: Vector3) -> void:
	var key := [look, Vector2i(floori(middle.x / 32.0), floori(middle.z / 32.0))]
	if not blocks.has(key):
		blocks[key] = []
	blocks[key].append(Transform3D(Basis.from_scale(size), middle))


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
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	outside.add_child(item)


func raise_towers() -> void:
	var storey := QuadMesh.new()
	storey.size = Vector2(CELL, 3)
	var paints := {}
	for key: Array in sheets:
		var look := [key[0], key[1]]
		if not paints.has(look):
			var paint: Material = glow(key[1]) if key[0] == "lit" else grimy(load("res://assets/real/facade/%s.jpg" % key[0]), null, null, key[1].lightened(.08))
			if key[0] != "lit":
				paint.set_shader_parameter("unwrapped", true)
				paint.set_shader_parameter("bumps", 0.0)
				paint.set_shader_parameter("fade", .55 if "flats" in key[0] else .65)
				paint.set_shader_parameter("dirt", 1.25)
			paints[look] = paint
		pour(storey, paints[look], sheets[key])
	var cube := BoxMesh.new()
	for key: Array in blocks:
		pour(cube, material(Color("#08090b")) if key[0] == "dark" else scanned("dark_brick_wall", Color("#6b625b"), .4), blocks[key])
	flush_parts()
	sheets.clear()
	blocks.clear()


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


func street_car(spot: Vector3, heading: float, index: int) -> void:
	var car := (STREET_CARS[index % STREET_CARS.size()] as PackedScene).instantiate() as Node3D
	outside.add_child(car)
	# The source sedans are 1.9 units long and centred at the origin.
	car.position = spot + Vector3.UP * ([.308,.2968,.3017][index % 3] * 2.42)
	car.rotation.y = heading
	car.scale = Vector3.ONE * 2.42
	for surface: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
		surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for i in surface.mesh.get_surface_count():
			var source := surface.mesh.surface_get_material(i) as StandardMaterial3D
			if source == null:
				continue
			var finish := source.duplicate() as StandardMaterial3D
			finish.albedo_color *= [Color("#5d5f5c"), Color("#565a5c"), Color("#4a4842")][index % 3]
			finish.roughness = maxf(finish.roughness, .45)
			finish.metallic = minf(finish.metallic, .25)
			surface.set_surface_override_material(i, finish)


func build_square() -> void:
	# A horse with nobody on it stands over the square.
	var heart := at(Vector2i(20, 14))
	var stone := scanned("granite_tile", Color("#8b8a86"), .7)
	for tier in [[2.9, .34, .17], [2.3, .30, .49], [1.5, 1.35, 1.31], [1.75, .16, 2.06]]:
		box(outside, heart + Vector3.UP * tier[2], Vector3(tier[0], tier[1], tier[0] * .72), stone)
	prop(outside, "horse_statue_01", heart + Vector3(0, 2.13, 0), 11.0, Color("#59635d")).rotation.y = 0.0
	invisible(heart + Vector3.UP * 1.2, Vector3(2.9, 2.4, 2.1))
	taken[Vector2i(20, 14)] = true
	plate("LARCH SQUARE\n1 8 9 1", heart + Vector3(0, 1.35, .56), 0.0, Color("#8f8b7c"), Vector2(1.0, .44), 24)
	for bench in [[17.4, 12.0, 0.0], [22.6, 12.0, 0.0], [17.4, 16.0, PI], [22.6, 16.0, PI]]:
		var place := Vector3(bench[0] * CELL, .03, bench[1] * CELL)
		obstacle("painted_wooden_bench", place, bench[2], Vector3(1.5, .9, .6), Color("#7b6e60"))
	# A pair of closed market stalls along the eastern edge of the plaza.
	for z in [39.5,50.1]:
		var stall := Node3D.new()
		outside.add_child(stall)
		stall.position = Vector3(77,.006,z)
		stall.rotation.y = -PI/2
		var wood := scanned("dark_wooden_planks",Color("#726257"),.75)
		var canvas := worn(Color("#753a31") if z<45 else Color("#30544a"))
		box(stall,Vector3(0,.46,0),Vector3(3.35,.92,1.48),wood,true)
		box(stall,Vector3(0,.94,0),Vector3(3.55,.09,1.62),architecture.pipe)
		for x in [-1.6,1.6]:
			for d in [-.67,.67]:
				box(stall,Vector3(x,1.55,d),Vector3(.07,1.29,.07),architecture.pipe)
		box(stall,Vector3(0,1.57,-.69),Vector3(3.24,1.28,.05),wood,true)
		for i in 14:
			var cloth: Material = canvas if i%2 else material(Color("#716958"))
			for side in [-1,1]:
				box(stall,Vector3((i-6.5)*.27,2.38,.54*side),Vector3(.27,.055,1.17),cloth).rotation.x=.38*side
				box(stall,Vector3((i-6.5)*.27,2.08,1.065*side),Vector3(.27,.21,.045),cloth)
		enamel(stall,"DAILY  PRESS" if z<45 else "FLOWER  MARKET",Vector3(0,1.73,-.64),0,Vector2(2.2,.35),Color("#dac8a0"))
		prop(stall,"plastic_crate_02",Vector3(-1,.985,0),1.0,Color("#72766b"))
		taken[cell_at(stall.position)] = true
	for i in 3:
		var step := 5.2 + i*.23
		for side in [-1,1]:
			box(outside,heart+Vector3(step*side,.007,0),Vector3(.12,.003,step*2),stone)
			box(outside,heart+Vector3(0,.007,step*side),Vector3(step*2,.003,.12),stone)
	# Nobody came back for the cars.
	var car_index := 0
	for car in [[9.6, 9.18, 0.04], [17.0, 7.84, -.03], [24.6, 9.2, .35], [3.1, 8.0, -.10], [7.4, 19.2, .03], [13.6, 18.82, -.05], [22.6, 19.3, .6]]:
		var spot := Vector3(car[0] * CELL, -.015, car[1] * CELL)
		street_car(spot, PI * .5 + car[2], car_index)
		car_index += 1
		invisible(spot + Vector3.UP * .7, Vector3(4.4, 1.4, 1.8)).rotation.y = car[2]
		for end in [-1.5, 0.0, 1.5]:
			taken[cell_at(spot + Vector3(end, 0, 0))] = true
	for side_car in [[5.15, 3.0, .05], [26.1, 13.0, -.06], [2.1, 13.4, .08]]:
		var spot := Vector3(side_car[0] * CELL, -.015, side_car[1] * CELL)
		street_car(spot, side_car[2], car_index)
		car_index += 1
		invisible(spot + Vector3.UP * .7, Vector3(1.8, 1.4, 4.4)).rotation.y = side_car[2]
		for end in [-1.5, 0.0, 1.5]:
			taken[cell_at(spot + Vector3(0, 0, end))] = true
	for bag in [[4.6, 14.66, 0], [4.85, 14.7, 1], [11.9, 14.68, 2], [12.15, 14.7, 0], [6.36, 2.1, 1], [9.2, 20.36, 2], [9.42, 20.3, 1], [23.35, 4.6, 0]]:
		prop(outside, "trashbag", Vector3(bag[0] * CELL, .03, bag[1] * CELL), 1.0, Color("#666666")).rotation.y = bag[2] * 2.0
	for cover in [[7.0, 8.8], [19.5, 9.2], [5.0, 5.4], [2.0, 16.6], [16.4, 19.1]]:
		prop(outside, "water_manhole_cover", Vector3(cover[0] * CELL, 0, cover[1] * CELL), 1.0)
	for cabinet in [[10.3, 10.34, PI], [17.4, 6.62, 0.0], [3.36, 16.2, -PI * .5]]:
		prop(outside, "utility_box_02", Vector3(cabinet[0] * CELL, .03, cabinet[1] * CELL), 1.0, Color("#7d8177")).rotation.y = cabinet[2]
	prop(outside, "hand_truck", Vector3(7.3 * CELL, .03, 14.72 * CELL), 1.0, Color("#837a70")).rotation.y = .3
	prop(outside, "metal_trash_can", Vector3(9.1 * CELL, .03, 14.68 * CELL), 1.0, Color("#74736e"))
	for escape in [[4.0, 4.5, PI * .5], [20.75, 16.0, 0.0]]:
		if escape[2] > 0:
			prop(outside, "modular_fire_escape", Vector3(3.5 * CELL + .95, 6.0, escape[1] * CELL), 1.0, Color("#5e5a55")).rotation.y = escape[2]
	# Where you came up. The shutter has come down behind you.
	var way_out := at(locations.S) + Vector3(0, .03, 1.46)
	for x in [-.56, .56]:
		stamp("rollershutter_door", "rollershutter_door", Transform3D(Basis(Vector3.UP, PI), way_out + Vector3(x, 0, 0)), Color("#8a837b"))
	plate("LARCH STREET  /  SERVICE", way_out + Vector3(0, 2.72, -.12), PI, Color("#a39d88"), Vector2(2.3, .28), 30)
	finger_post(Vector3(17.2 * CELL, 0, 18.15 * CELL), PI)
	finger_post(Vector3(14.2 * CELL, 0, 10.2 * CELL), PI)
	for cell in [Vector2i(2, 20), Vector2i(23, 2), Vector2i(8, 12), Vector2i(11, 5)]:
		add_battery(cell)
	# One up the side street and one in the station office. The shop has its own.
	for cell in [Vector2i(4, 2), Vector2i(13, 2)]:
		add_medkit(cell)


func finger_post(spot: Vector3, _turn: float) -> void:
	var iron := worn(Color("#3d423f"))
	box(outside, spot + Vector3.UP * 1.3, Vector3(.07, 2.6, .07), iron)
	plate("<  POLICE", spot + Vector3(0, 2.42, .05), 0.0, Color("#c3bda8"), Vector2(1.0, .20), 26)
	plate("<  GROCERY", spot + Vector3(0, 2.18, .05), 0.0, Color("#c3bda8"), Vector2(1.0, .20), 26)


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
	Mood.lamp(light, 1.9)
	strength = light.light_energy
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
	Mood.lamp(light, 2.2, false)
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
	var glass := material(Color(.46, .57, .58, .24))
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
	shop_lamps = [pendant(room + Vector3(.2, 0, .2), .75, 7.5)]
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
	add_note("till", till + Vector3(-.12, .973, .08), 0.0)
	notes.till.rotation.x = -PI*.5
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
	plate("LARCH   •   POLICE", door + Vector3(0, 2.90, .34), 0.0, Color("#ede3be"), Vector2(3.12, .46), 66)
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
	inside.append(pendant(lobby + Vector3(0, 0, 1.25), .78, 7.5))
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
	var bookcase := at(Vector2i(14,4)) + Vector3(0,0,-1.23)
	prop(self, "wooden_bookshelf_worn", bookcase, 1.0, Color("#8a7a66"))
	invisible(bookcase + Vector3.UP*.95, Vector3(1.35, 1.9, .55))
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
	add_note("desk", counter + Vector3(-.25, 1.101, .08), 0.0)
	notes.desk.rotation.x = -PI*.5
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
	surge()
	if step < DARK and not watcher:
		girl.tick(delta)
	elif girl.out and not girl.dead:
		girl.vanish(99)
	if step == LEAVING:
		yard.tick(delta, game_node)


# --- What happens here -------------------------------------------------------

func arrive(game: Node) -> void:
	visitor = game.player
	game_node = game
	girl.game = game
	# The tall one walks the streets. It cannot follow you indoors.
	game.spawn_creature(Vector2i(4, 8), [Vector2i(2, 9), Vector2i(12, 8), Vector2i(24, 9), Vector2i(22, 18), Vector2i(12, 19), Vector2i(2, 18)] as Array[Vector2i], 4, PI * .5)
	game.creatures[-1].ground = func(cell: Vector2i) -> bool: return walkable(cell) and not indoors(cell)
	game.creatures[-1].active = true
	game.creatures[-1].show()
	for patrol in [[2,18,2,10,4],[22,3,22,10,4],[6,9,13,9,2],[24,14,24,18,2],[11,19,4,19,2]]:
		var start := Vector2i(patrol[0],patrol[1])
		var path: Array[Vector2i] = [Vector2i(patrol[2],patrol[3]),start]
		game.spawn_creature(start,path,patrol[4])
		var hunter: Node3D = game.creatures[-1]
		hunter.ground = func(cell: Vector2i) -> bool: return walkable(cell) and not indoors(cell)
		hunter.street_doll = patrol[4] == 2
		if hunter.street_doll:
			hunter.shell.transform = Transform3D.IDENTITY
			hunter.animation.play("walk")
			hunter.animation.speed_scale = 1.0
		hunter.active = true
		hunter.show()


func greet() -> void:
	end_omen()
	game_node.story.say(ARRIVAL)


func read(id: String, _game: Node) -> void:
	if id == "till" and not watcher and watched == 0.0:
		stand_at_till()
	if id == "desk" and step == ARRIVED:
		step = RINGING
		hiss.stop()
		get_tree().create_timer(1.6, false).timeout.connect(func() -> void:
			if is_inside_tree() and step == RINGING: bell.play())


func prompt(game: Node) -> String:
	if step == LEAVING:
		return yard.prompt()
	if step == RINGING and game.aiming_at(payphone):
		return "[LMB]  Answer"
	if step == DARK and game.aiming_at(cell_key):
		return "[LMB]  Take keys"
	if step < LEAVING and game.aiming_at(door_handle()):
		return "[LMB]  Unlock" if step == HUNTED else "Locked"
	if step < DARK and game.aiming_at(gate_lock):
		return "Locked"
	return ""


func door_handle() -> Node3D:
	return back_door.get_child(1)


func interact(game: Node) -> bool:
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
		game.story.say([["Something has come in off the street.", 3.0]])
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
	omen.position = Vector3(56, 0, 52)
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


func finished(_player: Node3D) -> bool:
	return yard.state == yard.DONE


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


func balcony(front: Transform3D, y: float) -> void:
	var balcony_root := Node3D.new()
	outside.add_child(balcony_root)
	balcony_root.transform = front.translated_local(Vector3.UP*y)
	var iron := material(Color("#26292a"))
	box(balcony_root,Vector3(0,.07,.45),Vector3(2.82,.16,1.08),scanned("concrete_pavement",Color("#726d62"),.8))
	for side in [-1,1]:
		box(balcony_root,Vector3(1.31*side,.63,.48),Vector3(.045,.98,.045),iron)
		box(balcony_root,Vector3(1.31*side,1.12,.48),Vector3(.055,.055,.94),iron)
		box(balcony_root,Vector3(1.07*side,-.28,.4),Vector3(.09,.1,1.02),iron).rotation.x=-.63
	for y_bar in [.27,1.12]:
		box(balcony_root,Vector3(0,y_bar,.93),Vector3(2.69,.062,.06),iron)
	for i in 17:
		box(balcony_root,Vector3((i-8)*.164,.63,.93),Vector3(.03,.98,.035),iron)


func road_paint() -> void:
	var lime := scanned("concrete_pavement",Color("#c1bcaa"),1.9)
	var ochre := scanned("concrete_pavement",Color("#ae8635"),1.7)
	for x in [22.4,41.6,57.6]:
		for i in 8:
			box(outside,Vector3(x,-.011,24.61+i*.74),Vector3(2.32,.006,.37),lime)
		for side in [-1,1]:
			box(outside,Vector3(x+side*2,-.011,27.2+side*1.6),Vector3(.22,.006,2.84),lime)
	for x in range(5,87,4):
		if abs(x-22.4)>3 and abs(x-41.6)>3 and abs(x-57.6)>3:
			box(outside,Vector3(x,-.011,27.2),Vector3(1.9,.006,.105),lime)
	for run in [[24.23,3,11],[24.23,21,65],[24.23,76,87],[30.17,8,81],[59.43,9,80],[62.17,3,87]]:
		for d in [0,.16]:
			box(outside,Vector3((run[1]+run[2])*.5,-.011,run[0]+d),Vector3(run[2]-run[1],.006,.07),ochre)
	for x in [6.4,83.2,16,70.4]:
		var north: bool = x in [16,70.4]
		var start := 2.0 if north else 30.4
		var length := 22.0 if north else 28.8
		for side in [-1,1]:
			box(outside,Vector3(x+side*1.37,-.011,start+length*.5),Vector3(.09,.006,length),lime)
		box(outside,Vector3(x,-.011,23.5 if north else 30.9),Vector3(2.7,.006,.24),lime)


# Each closure sits across the lane, with the street continuing behind it.
func wreck(spot: Vector3, heading: float, index: int) -> void:
	var cross := Basis(Vector3.UP,heading)
	var broad := index<2
	if index in [1,2,4,5]:
		var radius := 6.4 if broad else 4.8
		var rng := RandomNumberGenerator.new()
		rng.seed = index*563
		var rubble := scanned("concrete_pavement", Color("#7d796e"), .58)
		var brick := scanned("dark_brick_wall",Color("#9a7967"),.5)
		var signum := 1. if index%2 else -1.
		# Broken sections of the corner building spill into the road behind a pile-up.
		var fall := Node3D.new()
		outside.add_child(fall)
		fall.position = spot
		fall.rotation.y = heading
		for i in 8:
			var x := signum*radius*((i+.5)*.25-1)
			var height: float = .38 + pow(i*.14,2)*3.9
			box(fall,Vector3(x,height*.5,-1.55),Vector3(radius*.25,height,2.4),brick,true).rotation.z = rng.randf_range(-.14,.14)
		for i in 60:
			var x := rng.randf_range(-radius+.45,radius-.45)
			var depth := rng.randf_range(-.35,.61)
			var size := rng.randf_range(.27,.94)
			box(fall,Vector3(x,size*.31,depth),Vector3(size,size*.85,size),brick if i%3 else rubble).rotation=Vector3(rng.randf(),rng.randf(),rng.randf())
		for j in 3:
			var slab := box(fall,Vector3(signum*(radius-1.6),.63+j*.45,.45),Vector3(3.2,.43,1.21),rubble,true)
			slab.rotation.z = signum*(.36+j*.12)
		var places := [[-radius+2.36,1.73,.26],[radius-2.9,4.0,-.84]] if broad else [[-2.25,1.88,.18],[2.12,2.64,-.47]]
		if index==4:
			places.pop_back()
		for place in places:
			var center := spot+cross*Vector3(signum*place[0],.004,place[1])
			var turn: float = heading+signum*place[2]
			street_car(center,turn+PI*.5,index+places.find(place))
			invisible(center+Vector3.UP*.7,Vector3(4.5,1.42,1.86)).rotation.y=turn
		invisible(spot+Vector3.UP*.48,Vector3(radius*2,.96,.8)).rotation.y=heading
		return
	var bus := Node3D.new()
	outside.add_child(bus)
	bus.position = spot + cross*Vector3(-1.72 if broad else 0,0,0)
	bus.rotation.y = heading + (.14 if index%2 else -.10)
	var body := worn([Color("#768384"),Color("#826d57"),Color("#708378")][index%3])
	var stripe := worn(Color("#713530") if index%2 else Color("#1e454b"))
	var rubber := material(Color("#151718"))
	var hub := worn(Color("#676a68"))
	var pane := material(Color("#18272e"))
	pane.roughness = .24
	box(bus,Vector3(0,.85,0),Vector3(9.43,1.09,2.32),body,true)
	box(bus,Vector3(0,2.08,0),Vector3(9.38,1.4,2.25),rubber,true)
	box(bus,Vector3(0,2.91,0),Vector3(9.48,.3,2.37),body)
	box(bus,Vector3(-1,3.14,0),Vector3(3.2,.19,1.52),hub)
	box(bus,Vector3(0,1.22,0),Vector3(9.49,.18,2.36),stripe)
	for side in [-1,1]:
		box(bus,Vector3(side*4.706,2,0),Vector3(.055,1.38,2.3),pane)
		box(bus,Vector3(side*4.74,.44,0),Vector3(.13,.21,2.39),rubber)
		for x in [-2.94,2.92]:
			for radius in [.47,.27]:
				var wheel := MeshInstance3D.new()
				var tyre := CylinderMesh.new()
				tyre.top_radius = radius
				tyre.bottom_radius = radius
				tyre.height = .24 if radius>.3 else .26
				wheel.mesh = tyre
				wheel.rotation.x = PI/2
				wheel.position = Vector3(x,.47,1.14*side)
				wheel.material_override = rubber if radius>.3 else hub
				bus.add_child(wheel)
	for i in 9:
		var x := (i-4)*1.04
		if i in [3,8]:
			box(bus,Vector3(x,1.56,1.18),Vector3(.99,2.48,.055),rubber)
			for dx in [-.23,.23]:
				glazing(bus,Vector3(x+dx,1.86,1.22),Vector3(.405,1.66,.018),pane)
		else:
			glazing(bus,Vector3(x,2.06,1.15),Vector3(.96,1.23,.024),pane)
			box(bus,Vector3(x,2.4,1.18),Vector3(.98,.04,.05),hub)
	enamel(bus,["04   LARCH SQUARE","11   CENTRAL","07   DEPOT"][index%3],Vector3(1.1,.84,1.19),0,Vector2(2.82,.46),Color("#d2c49f"),stripe)
	if broad:
		var nose := spot+cross*Vector3(4.62,.01,.5)
		street_car(nose,heading+.84,index)
		invisible(nose+Vector3.UP*.7,Vector3(1.85,1.46,4.52)).rotation.y=heading+.84
	# Close the gaps by the wheel arches, including the narrow sidewalk.
	invisible(spot+Vector3.UP,Vector3(12.8 if broad else 9.6,2,.56)).rotation.y=heading
