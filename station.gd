extends Node3D

const CELL := 3.2
const WALL_THICKNESS := 0.25
const CONTROL_DEPTH := 0.17
const LANES := [
	"###################",
	"#S....#.....#....X#",
	"#.###.#.###.#.###.#",
	"#.#...#.#...#...#.#",
	"#.#.###.#.#####.#.#",
	"#.#.....#...#...#.#",
	"#.#####.###.#.###.#",
	"#.....#...#.#.....#",
	"###.#.###.#.#####.#",
	"#K..#.....#.....#.#",
	"#.#######.#####.#.#",
	"#...A...#...#B..#.#",
	"#.#####.###.#.###.#",
	"#.......T.........#",
	"###################",
]
const ANNEX_LANES := [
	"###############",
	"#S.P....#....X#",
	"###.###.#.###.#",
	"#...#...#C#...#",
	"#.###.###.#.#.#",
	"#..M#.....#.#.#",
	"###.#######.#.#",
	"#...#.......#.#",
	"#.#.#.#######.#",
	"#.#.....N.....#",
	"###############",
]
const WALL_SHADOW_INSET := 0.10
const MOVES := [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]

var stage := 1
var lanes := LANES
var locations := {}
var architecture := {}
var markers := {}
var gate: StaticBody3D
var batteries: Array[Node3D] = []
var pistol_pickup: Node3D
var ammo_pickups: Array[Node3D] = []


func _ready() -> void:
	lanes = LANES if stage == 1 else ANNEX_LANES
	var sky := Environment.new()
	sky.background_mode = Environment.BG_COLOR
	sky.background_color = Color("#060910")
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color("#8499b4")
	sky.ambient_light_energy = 0.095
	var world := WorldEnvironment.new()
	world.environment = sky
	add_child(world)

	var concrete := material(Color("#a3aeaf"))
	concrete.albedo_texture = preload("res://assets/station-concrete.jpg")
	concrete.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	concrete.uv1_scale = Vector3.ONE / 4.0
	concrete.uv1_triplanar = true
	concrete.uv1_world_triplanar = true
	architecture.wall = concrete
	architecture.floor = textured(Color("#3a4040"), Vector2(6, 6))
	architecture.ceiling = textured(Color("#272c2d"), Vector2(4, 4))
	architecture.trim = material(Color("#242a2c"))
	architecture.pipe = material(Color("#36383a"))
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
				box(self, spot + Vector3(0, 2.8, 0), Vector3(CELL, 0.11, 0.15), architecture.pipe)
				box(self, spot + Vector3(0, 2.67, -0.22), Vector3(CELL, 0.09, 0.10), architecture.pipe)
			if (x * 3 + z * 5) % 17 == 0:
				fixture(spot, Color("#7196ae"), 0.24)

	if stage == 1:
		add_station_objectives()
	else:
		add_annex_objectives()
	add_gate()
	add_street()


func add_station_objectives() -> void:
	make_sign("EXT.    NORTH STREET", at(locations.X) + Vector3(0, 2.38, -1.43), 0.0, Color("#84b2a1"))
	make_sign("LARCH STREET / LINE 04", at(locations.S) + Vector3(0, 2.36, -1.43), 0.0, Color("#9eb6b7"))
	make_sign("LOST PROPERTY", at(locations.K) + Vector3(0, 2.38, -1.43), 0.0, Color("#c0ab82"))
	make_sign("TRACTION POWER", at(locations.B) + Vector3(0, 2.38, -1.43), 0.0, Color("#c0ab82"))
	make_sign("02:17   •   NO SERVICE", at(Vector2i(1, 5)) + Vector3(-1.43, 2.31, 0), PI / 2.0, Color("#97a8a3"))
	make_sign("SERVICE ACCESS / 04", at(Vector2i(5, 1)) + Vector3(1.43, 2.31, 0), -PI / 2.0, Color("#91a09c"))
	fixture(at(locations.S), Color("#8598b5"), 0.53)
	fixture(at(Vector2i(5, 1)), Color("#983b35"), 0.39)
	fixture(at(locations.K), Color("#a07645"), 0.59)
	make_object("K", Color("#eaa653"), Vector3(0, 0.88, -0.65))
	make_wall_control("B", Color("#cc4134"), Vector2i.UP)
	make_wall_control("X", Color("#b9473d"), Vector2i.RIGHT, 0.45)
	for cell in [
		Vector2i(1, 4), Vector2i(3, 7), Vector2i(2, 9), Vector2i(3, 11),
		Vector2i(7, 13), Vector2i(12, 13), Vector2i(13, 11), Vector2i(16, 13),
		Vector2i(17, 8), Vector2i(17, 4), Vector2i(5, 5), Vector2i(11, 3),
	]:
		add_battery(cell)


func add_annex_objectives() -> void:
	make_sign("SERVICE ANNEX", at(locations.S) + Vector3(0, 2.36, -1.43), 0.0, Color("#9eb6b7"))
	make_sign("EQUIPMENT LOCKER", at(locations.P) + Vector3(0, 2.36, -1.43), 0.0, Color("#b8af98"))
	make_sign("EXIT / ALLEY", at(locations.X) + Vector3(0, 2.38, -1.43), 0.0, Color("#84b2a1"))
	make_wall_control("X", Color("#73bd8d"), Vector2i.RIGHT, 0.45)
	fixture(at(locations.S), Color("#8598b5"), 0.47)
	fixture(at(locations.X), Color("#73bd8d"), 0.67)
	pistol_pickup = add_supply_stand(locations.P, Color("#9bafbc"))
	var pistol := (load("res://assets/pistol.glb") as PackedScene).instantiate() as Node3D
	pistol.position.y = 0.035
	pistol.rotation = Vector3(0, PI * 0.19, PI * 0.5)
	pistol_pickup.add_child(pistol)
	for cell: Vector2i in [locations.M, locations.N]:
		var pickup := add_supply_stand(cell, Color("#a69d6e"))
		ammo_pickups.append(pickup)
		box(pickup, Vector3.ZERO, Vector3(0.19, 0.051, 0.13), material(Color("#59563b")))
		for index in 3:
			box(pickup, Vector3(-0.049 + index * 0.049, 0.028, 0), Vector3(0.018, 0.014, 0.082), material(Color("#b19a4f")))
	for cell in [Vector2i(7, 3), Vector2i(4, 9), Vector2i(11, 5)]:
		add_battery(cell)


func add_battery(cell: Vector2i) -> void:
	var pickup := add_supply_stand(cell, Color("#d9a25d"))
	batteries.append(pickup)
	box(pickup, Vector3.ZERO, Vector3(0.23, 0.053, 0.12), material(Color("#57534b")))
	box(pickup, Vector3(0, 0.028, 0), Vector3(0.15, 0.009, 0.10), material(Color("#c68d4d"), 0.30))


func add_supply_stand(cell: Vector2i, color: Color) -> Node3D:
	var pickup := Node3D.new()
	var wall_side := Vector2i.ZERO
	for side: Vector2i in MOVES:
		if has_wall(cell, side):
			wall_side = side
			break
	var shelf := at(cell) + Vector3(wall_side.x, 0, wall_side.y) * 1.18
	pickup.position = shelf + Vector3.UP * 0.79
	add_child(pickup)
	box(self, shelf + Vector3.UP * 0.72, Vector3(0.32, 0.08, 0.32), architecture.trim)
	box(self, shelf + Vector3.UP * 0.34, Vector3(0.16, 0.68, 0.16), architecture.trim)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 0.18, 0)
	lamp.light_color = color
	lamp.light_energy = 0.38
	lamp.omni_range = 1.65
	pickup.add_child(lamp)
	return pickup


func add_street() -> void:
	var exit := at(locations.X)
	var stone := material(Color("#222a33"))
	box(self, exit + Vector3(0, -0.16, -5.6), Vector3(13.0, 0.30, 8.1), architecture.floor, true)
	for side in [-1, 1]:
		box(self, exit + Vector3(side * 2.5, 0.8, -2.05), Vector3(1.68, 1.63, 2.4), stone, true)
	for index in range(-4, 5):
		var height := 4.0 + float(posmod(index * 17, 5))
		box(self, exit + Vector3(index * 3.1, height * 0.5, -12.0), Vector3(2.94, height, 3.0), stone)
		if index % 2 == 0:
			box(self, exit + Vector3(index * 3.1, 2.9, -10.47), Vector3(0.32, 0.47, 0.03), material(Color("#424857"), 0.30))
	var lamp := OmniLight3D.new()
	lamp.position = exit + Vector3(0, 3.9, -4.5)
	lamp.light_color = Color("#6289c2")
	lamp.light_energy = 0.72
	lamp.omni_range = 10.0
	add_child(lamp)


func has_wall(cell: Vector2i, offset: Vector2i) -> bool:
	return (
		walkable(cell)
		and not walkable(cell + offset)
		and not (lanes[cell.y][cell.x] == "X" and offset == Vector2i.UP)
	)


func add_wall_run(start: Vector2i, offset: Vector2i, tangent: Vector2i) -> void:
	var cells := 1
	while has_wall(start + tangent * cells, offset):
		cells += 1
	var length := CELL * cells
	var center := (at(start) + at(start + tangent * (cells - 1))) * 0.5
	center += Vector3(offset.x, 0, offset.y) * (CELL * 0.5)
	center.y = 1.43
	var size := Vector3(WALL_THICKNESS, 2.96, length) if offset.x else Vector3(length, 2.96, WALL_THICKNESS)
	var wall := box(self, center, size, architecture.wall, true)
	# Offset the caster into the solid wall so its lit face never competes with its own shadow depth.
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var caster := MeshInstance3D.new()
	caster.mesh = wall.mesh
	caster.position = Vector3(offset.x, 0, offset.y) * WALL_SHADOW_INSET
	caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	wall.add_child(caster)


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
	face.material_override = architecture.access_panel
	face.position.z = 0.041
	panel.add_child(face)


func fixture(spot: Vector3, color: Color, strength: float) -> void:
	box(self, spot + Vector3.UP * 2.83, Vector3(1.05, 0.12, 0.23), architecture.trim)
	box(self, spot + Vector3.UP * 2.755, Vector3(0.77, 0.035, 0.11), material(color, strength))
	var light := OmniLight3D.new()
	light.position = spot + Vector3.UP * 2.66
	light.light_color = color
	light.light_energy = strength
	light.omni_range = 5.2
	add_child(light)


func make_sign(caption: String, spot: Vector3, angle: float, color: Color) -> void:
	var panel := Node3D.new()
	panel.position = spot
	panel.rotation.y = angle
	add_child(panel)
	box(panel, Vector3.ZERO, Vector3(2.42, 0.32, 0.055), architecture.sign)
	var label := Label3D.new()
	label.position.z = 0.036
	label.font_size = 34
	label.pixel_size = 0.0039
	label.modulate = color
	label.no_depth_test = false
	label.outline_size = 0
	panel.add_child(label)
	label.text = caption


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
		box(marker, Vector3(0, -0.46, 0), Vector3(0.83, 0.86, 0.48), architecture.trim, true)
		box(marker, Vector3.ZERO, Vector3(0.28, 0.055, 0.18), material(color, 0.55))
	else:
		box(marker, Vector3.ZERO, Vector3(0.48, 0.64, CONTROL_DEPTH), architecture.trim)
		box(marker, Vector3(0, 0.16, 0.101), Vector3(0.16, 0.065, 0.022), material(color, 0.55))
		box(marker, Vector3(0, -0.08, 0.105), Vector3(0.09, 0.18, 0.035), architecture.pipe)
	var light := OmniLight3D.new()
	light.position = Vector3(0, 0.12, 0.28)
	light.light_color = color
	light.light_energy = 0.68
	light.omni_range = 2.1
	marker.add_child(light)
	return marker


func add_gate() -> void:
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


func at(cell: Vector2i) -> Vector3:
	return Vector3(cell.x * CELL, 0, cell.y * CELL)


func cell_at(spot: Vector3) -> Vector2i:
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
			if walkable(candidate) and not first.has(candidate):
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
