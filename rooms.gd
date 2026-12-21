extends Node3D

# The three places in the station worth remembering: the platform where the last
# service came in, the mess room by the pass, and the ticket hall by the gate.
const Doll := preload("res://doll.gd")
const DEAD := "res://assets/real/dead/"
const CELL := 3.2
const EDGE := 16.5 * CELL
const WEST := 2.5 * CELL
const EAST := 15.5 * CELL
const SOUND := "res://assets/real/sound/"

var station: Node3D
var riders: Array[Node3D] = []
var flesh := {}
var guests: Array[Node3D] = []
var coach_lamps: Array[OmniLight3D] = []
var tubes: Array[MeshInstance3D] = []
var clerk: Node3D
var booth_lamp: OmniLight3D
const Station := preload("res://station.gd")
const BEFORE := ["LINE 04", "LAST SERVICE  00:40", "DELAYED"]
const AFTER := ["LINE 04", "LAST SERVICE  02:17", "NOW BOARDING"]
var board: Node3D
var board_ink: MeshInstance3D
var powered := false
var since := 0.0
var card_gone := false
var laugh := AudioStreamPlayer3D.new()
var bell := AudioStreamPlayer3D.new()


# Someone who never got off: seated at `at`, facing +Z before the turn.
func dead_person(at: Vector3, turn: float, who: String, pool := .012) -> Node3D:
	var body := MeshInstance3D.new()
	body.mesh = load(DEAD + who + ".res")
	var key := who[0]
	if not flesh.has(key):
		var surface := StandardMaterial3D.new()
		surface.albedo_texture = load(DEAD + key + ".jpg")
		surface.roughness_texture = load(DEAD + key + "_rough.jpg")
		surface.normal_enabled = true
		surface.normal_texture = load(DEAD + key + "_cloth.jpg")
		surface.metallic_specular = .35
		surface.albedo_color = Color("#cfd0cc")
		flesh[key] = surface
	body.material_override = flesh[key]
	body.position = at
	body.rotation.y = turn
	add_child(body)
	if pool > 0:
		stain("pool", Vector3(at.x, pool, at.z) + Basis.from_euler(Vector3(0, turn, 0)) * Vector3(.05, 0, .42), Vector3(-PI * .5, at.x * 3.0, 0), Vector2(1.15, .95))
	return body


# Blood on a surface: a pool for floors, a clawed smear for walls.
func stain(kind: String, at: Vector3, turn: Vector3, size: Vector2) -> MeshInstance3D:
	if not flesh.has(kind):
		var surface := StandardMaterial3D.new()
		surface.albedo_texture = load(DEAD + kind + ".png")
		surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		surface.roughness = .32 if kind == "pool" else .7
		surface.cull_mode = BaseMaterial3D.CULL_DISABLED
		flesh[kind] = surface
	var mark := MeshInstance3D.new()
	var sheet := QuadMesh.new()
	sheet.size = size
	mark.mesh = sheet
	mark.material_override = flesh[kind]
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.position = at
	mark.rotation = turn
	add_child(mark)
	return mark


func _ready() -> void:
	station = get_parent()
	build_platform()
	build_mess()
	build_hall()
	dress()
	for source: AudioStreamPlayer3D in [laugh, bell]:
		source.max_distance = 45
		source.unit_size = 6
		add_child(source)
	laugh.stream = preload("res://assets/hush0.ogg")
	bell.stream = load(SOUND + "cell-open.wav")
	bell.position = Vector3(11 * CELL, 1.2, EDGE + 1)


func part(at: Vector3, size: Vector3, surface: Material, solid := false) -> MeshInstance3D:
	return station.box(self, at, size, surface, solid)


# Something to bump into that is never drawn.
func solid(at: Vector3, size: Vector3) -> void:
	var block := part(at, size, station.architecture.trim, true)
	block.mesh = null
	for child in block.get_children():
		if child is MeshInstance3D:
			child.free()


func text(words: String, at: Vector3, turn: float, room: Vector2, color: Color) -> void:
	Station.letters(self, words, at, turn, room, color)


# --- The flip-letter departure board -----------------------------------------

const FLAPS := 19
const FLAP := Vector2(.146, .205)
var glyphs := {}

func build_board(at: Vector3, turn: float) -> void:
	board = Node3D.new()
	board.position = at
	board.rotation.y = turn
	add_child(board)
	var leaf := BoxMesh.new()
	leaf.size = Vector3(FLAP.x - .012, FLAP.y * .5 - .008, .012)
	var leaves := MultiMesh.new()
	leaves.transform_format = MultiMesh.TRANSFORM_3D
	leaves.mesh = leaf
	leaves.instance_count = FLAPS * 6
	for i in FLAPS * 3:
		var spot := flap_at(i)
		for half in 2:
			# Old flaps never hang quite straight.
			var lean := Basis.from_euler(Vector3((.05 if half else -.05) + sin(i * 5.3 + half) * .03, 0, sin(i * 3.1) * .006))
			leaves.set_instance_transform(i * 2 + half, Transform3D(lean, spot + Vector3(0, FLAP.y * (.25 if half else -.25), 0)))
	var rows := MultiMeshInstance3D.new()
	rows.multimesh = leaves
	rows.material_override = station.worn(Color("#24282a"))
	rows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	board.add_child(rows)
	var glow := OmniLight3D.new()
	glow.position = Vector3(0, .35, .75)
	glow.light_color = Color("#e6c48c")
	glow.light_energy = .42
	glow.omni_range = 2.3
	board.add_child(glow)
	print_board(BEFORE)


func flap_at(index: int) -> Vector3:
	return Vector3((index % FLAPS - (FLAPS - 1) * .5) * FLAP.x, (1 - index / FLAPS) * (FLAP.y + .018), .008)


# One mesh for the whole board, with each letter centred on its own flap.
func print_board(rows: Array) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in FLAPS * 3:
		var row: String = rows[i / FLAPS]
		var mark := row[i % FLAPS] if i % FLAPS < row.length() else " "
		if mark == " ":
			continue
		if not glyphs.has(mark):
			var shape := TextMesh.new()
			shape.font = preload("res://assets/real/font/BarlowCondensed-SemiBold.ttf")
			shape.font_size = 64
			shape.pixel_size = .00335
			shape.curve_step = 4.0
			shape.depth = .004
			shape.text = mark
			var flat := ArrayMesh.new()
			flat.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, shape.get_mesh_arrays())
			glyphs[mark] = [flat, shape.get_aabb().get_center()]
		var middle: Vector3 = glyphs[mark][1]
		# Every letter sits on the same baseline; only its width is centred.
		tool.append_from(glyphs[mark][0], 0, Transform3D(Basis.IDENTITY, flap_at(i) + Vector3(-middle.x, 0 if mark != ":" else -middle.y, .011)))
	if not board_ink:
		board_ink = MeshInstance3D.new()
		board_ink.material_override = station.material(Color("#d8c692"))
		board_ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		board.add_child(board_ink)
		var crease := StandardMaterial3D.new()
		crease.albedo_color = Color("#0b0c0c")
		for line in 3:
			station.box(board, Vector3(0, (1 - line) * (FLAP.y + .018), .0235), Vector3(FLAPS * FLAP.x, .005, .002), crease)
	board_ink.mesh = tool.commit()


func flip_board(rows: Array) -> void:
	var turning := create_tween()
	for step in 10:
		turning.tween_callback(func() -> void:
			var mixed := []
			for row: String in rows:
				var line := ""
				for i in row.length():
					line += row[i] if row[i] == " " or step * 2 > i * .8 + 2 else "ABDEHKLNORSTV0247"[randi() % 17]
				mixed.append(line)
			print_board(mixed))
		turning.tween_interval(.07)
	turning.tween_callback(print_board.bind(rows))


# Wall covering to shoulder height on every wall of a block of cells.
func clad(area: Rect2i, surface: Material, height: float) -> void:
	for x in range(area.position.x, area.end.x):
		for z in range(area.position.y, area.end.y):
			var cell := Vector2i(x, z)
			for side: Vector2i in station.MOVES:
				if not station.has_wall(cell, side):
					continue
				var face: Vector3 = station.at(cell) + Vector3(side.x, 0, side.y) * 1.468
				part(face + Vector3.UP * height * .5, Vector3(.02, height, CELL) if side.x else Vector3(CELL, height, .02), surface)
				part(face + Vector3.UP * height, Vector3(.045, .05, CELL) if side.x else Vector3(CELL, .05, .045), station.architecture.trim)


func pave(area: Rect2i, surface: Material) -> void:
	var size := Vector2(area.size) * CELL
	var middle := (Vector2(area.position) + Vector2(area.size) * .5 - Vector2(.5, .5)) * CELL
	part(Vector3(middle.x, -.005, middle.y), Vector3(size.x - .25, .012, size.y - .25), surface)


# --- Platform and train ------------------------------------------------------

func build_platform() -> void:
	var long := EAST - WEST
	var mid := (EAST + WEST) * .5
	pave(Rect2i(3, 15, 13, 2), station.scanned("granite_tile", Color("#6d6f6c"), .6))
	clad(Rect2i(3, 15, 13, 2), station.scanned("long_white_tiles", Color("#75817a"), .8), 1.75)
	part(Vector3(mid, .004, EDGE - .62), Vector3(long, .006, .16), station.scanned("concrete_pavement", Color("#a8862e"), 1.0))
	part(Vector3(mid, -.52, EDGE - .06), Vector3(long, 1.04, .12), station.architecture.wall)
	var tunnel: Material = station.material(Color("#0a0c0d"))
	# Continue both tracks through service tunnels beyond the stopping point.
	part(Vector3(mid, -1.15, EDGE + 1.6), Vector3(long+48, .2, 3.4), tunnel)
	part(Vector3(mid, 3.02, EDGE + 1.6), Vector3(long+48, .2, 3.4), tunnel)
	part(Vector3(mid, 1, EDGE + 3.25), Vector3(long+48, 4.2, .1), tunnel)
	for side in [-1,1]:
		var mouth: float = WEST if side < 0 else EAST
		part(Vector3(mouth+side*24,1,EDGE+1.6),Vector3(.1,4.2,3.4),tunnel)
		part(Vector3(mouth+side*12,1,EDGE-.44),Vector3(24,4.2,.16),tunnel)
		part(Vector3(mouth+side*12,-.1,EDGE-.03),Vector3(24,.2,.77),station.architecture.trim)
		part(Vector3(mouth+side*12,.86,EDGE+.31),Vector3(24,.04,.04),station.architecture.pipe)
		for j in 12:
			var x: float = mouth + side*(j*2+.1)
			part(Vector3(x,.43,EDGE+.31),Vector3(.05,.86,.05),station.architecture.pipe)
			part(Vector3(x,2.77,EDGE+1.44),Vector3(.16,.29,3.55),station.architecture.trim)
			part(Vector3(x,.82,EDGE+3.1),Vector3(.16,3.8,.18),station.architecture.trim)
			if j%3==1:
				part(Vector3(x,1.8,EDGE+2.99),Vector3(.58,.08,.04),station.material(Color("#859a94"),.65))
	solid(Vector3(mid, 1.4, EDGE + .24), Vector3(long, 3.2, .3))
	station.make_sign("PLATFORM 04", station.at(Vector2i(5, 13)) + Vector3(0, 2.38, 1.43), PI, Color("#c9bd92"))
	station.make_sign("PLATFORM 04  /  TRACTION POWER", station.at(Vector2i(10, 13)) + Vector3(0, 2.38, 1.43), PI, Color("#c9bd92"))
	station.make_sign("LARCH STREET", station.at(Vector2i(6, 15)) + Vector3(0, 2.2, -1.43), 0.0, Color("#b9c4bd"))
	for x in [5, 12]:
		station.fixture(station.at(Vector2i(x, 15)), Color("#8fa3ad"), .26)
	for x: float in [7.5, 10.5]:
		station.prop(self, "painted_wooden_bench", Vector3(x * CELL, 0, 15 * CELL - 1.12), 1.0, Color("#6c6357"))
	station.prop(self, "metal_trash_can", Vector3(6.4 * CELL, 0, 15 * CELL - 1.1), .85, Color("#6b6c69"))
	station.dressing_pages.append(Vector3(10.4 * CELL, 0, 15.7 * CELL))
	build_train()
	station.add_note("roll", Vector3(9.6, 1.4, 46.64), 0.)
	station.fixture(Vector3(9.6, 0, 48.), Color("#edc68b"), .42)


func build_train() -> void:
	var train: Node3D = preload("res://train.gd").new()
	train.rooms = self
	train.position.z = EDGE + .42
	add_child(train)
	train.build(WEST, EAST)


# --- Mess room ---------------------------------------------------------------

func build_mess() -> void:
	var area := Rect2i(1, 9, 3, 3)
	pave(area, station.scanned("old_linoleum_flooring_01", Color("#75695a"), .5))
	clad(area, station.scanned("blue_plaster_weathered", Color("#66706b"), .5), 1.3)
	# Obstacles stand on cell corners, clear of the lines creatures walk along.
	var middle := Vector3(2.5 * CELL, 0, 10.5 * CELL)
	var wood := Color("#7d6b57")
	for z in [-.33, .33]:
		station.prop(self, "WoodenTable_01", middle + Vector3(0, 0, z), 1.0, wood)
	solid(middle + Vector3.UP * .3, Vector3(1.8, .6, 1.3))
	var seats := [[Vector3(-.42, 0, -1.08), -PI * .5], [Vector3(.42, 0, -1.08), PI * .5], [Vector3(-.42, 0, 1.08), -PI * .5], [Vector3(.55, 0, 1.22), PI - .7]]
	for i in 4:
		station.prop(self, "SchoolChair_01", middle + seats[i][0], .86, Color("#756a5b")).rotation.y = seats[i][1]
	var diners := ["n_chair", "h_chair", "d_chair"]
	for i in 3:
		var spot: Vector3 = middle + seats[i][0]
		guests.append(dead_person(Vector3(spot.x, .464, spot.z), seats[i][1], diners[i]))
	stain("smear", middle + Vector3(-.2, .557, .05), Vector3(-PI * .5, .5, 0), Vector2(.7, .9))
	station.prop(self, "vintage_electric_kettle", middle + Vector3(-.05, .55, .02), .9, Color("#8b8578")).rotation.y = .7
	for place: Vector3 in [Vector3(-.48, .55, -.42), Vector3(.48, .55, -.42), Vector3(-.48, .55, .42), Vector3(.48, .55, .42)]:
		var plate := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = .11
		disc.bottom_radius = .08
		disc.height = .016
		plate.mesh = disc
		plate.material_override = station.material(Color("#8d897c"))
		plate.position = middle + place + Vector3.UP * .009
		add_child(plate)
		station.piece(self, "russian_food_cans_01", "can_cond", middle + place + Vector3(.2, .065, .05), Color("#8f877a"))
	station.fixture(middle, Color("#c79a63"), .28)
	station.prop(self, "wooden_bookshelf_worn", Vector3(3 * CELL + 1.14, 0, 10 * CELL), .95, Color("#6f6353")).rotation.y = -PI * .5
	station.prop(self, "vintage_microwave", Vector3(3 * CELL + 1.12, .0, 9.35 * CELL), 1.0, Color("#7c776c")).rotation.y = -PI * .5
	station.prop(self, "standing_chalkboard_01", Vector3(2.1 * CELL, 0, 11 * CELL + 1.0), .95, Color("#6f6a60")).rotation.y = PI - .25


func took_pass() -> void:
	card_gone = true


# --- Ticket hall -------------------------------------------------------------

func build_hall() -> void:
	var area := Rect2i(13, 1, 5, 3)
	pave(area, station.scanned("floor_tiles_06", Color("#7d796f"), .45))
	clad(area, station.scanned("long_white_tiles", Color("#7d7a63"), .8), 1.5)
	var stone: Material = station.scanned("granite_tile", Color("#6f6a62"), .7)
	for x: float in [14.5, 16.5]:
		for z: float in [1.5, 2.5]:
			var foot := Vector3(x * CELL, 0, z * CELL)
			part(foot+Vector3.UP*1.46,Vector3(.6,2.92,.6),station.architecture.wall,true)
			part(foot+Vector3.UP*.77,Vector3(.63,1.54,.63),station.scanned("long_white_tiles",Color("#7d7a63"),.8))
			for band in [[.1,.2,.68],[1.54,.065,.66],[2.67,.1,.69],[2.82,.20,.82]]:
				part(foot+Vector3.UP*band[0],Vector3(band[2],band[1],band[2]),station.architecture.trim)
			for dx in [-.31,.31]:
				for dz in [-.31,.31]:
					part(foot+Vector3(dx,1.4,dz),Vector3(.035,2.5,.035),stone)
	var seats: Node3D = station.prop(self, "painted_wooden_bench", Vector3(14.1 * CELL, 0, CELL - 1.14), 1.0, Color("#6c6357"))
	seats.rotation.y = 0
	for x: float in [14.55, 15.0]:
		station.prop(self, "painted_wooden_bench", Vector3(x * CELL, 0, CELL - 1.14), 1.0, Color("#6c6357"))
	# Train times, hung across the middle of the hall.
	var hang := Vector3(15.5 * CELL, 2.42, 2 * CELL)
	part(hang, Vector3(.14, .74, 3.0), station.architecture.sign)
	for z in [-1.2, 1.2]:
		part(hang + Vector3(0, .42, z), Vector3(.03, .2, .03), station.architecture.pipe)
	build_board(hang + Vector3(-.075, 0, 0), -PI * .5)
	Station.enamel(self, "<  PLATFORM 04", hang + Vector3(.08, 0, 0), PI * .5, Vector2(2.9, .6), Color("#cfd0bd"))
	# Leave room for a seated clerk behind the service window.
	var office := Vector3(14 * CELL, 0, 3 * CELL + .62)
	var boards: Material = station.scanned("dark_wooden_planks", Color("#5b4a3c"), .8)
	part(office + Vector3(0, .47, -.25), Vector3(2.5, .94, .31), boards)
	part(office + Vector3(0, .97, -.25), Vector3(2.64, .06, .48), station.architecture.trim)
	part(office + Vector3(0, 2.62, .2), Vector3(2.5, .60, 1.26), boards)
	part(office + Vector3(0, 1.16, .86), Vector3(2.5, 2.32, .02), station.material(Color("#15140f")))
	for x in [-1.2, 1.2]:
		part(office + Vector3(x, 1.16, .2), Vector3(.1, 2.32, 1.26), boards)
	for i in 9:
		var bottom := 1.48 if i in [3, 4, 5] else 1.
		part(office + Vector3(-1.0 + i * .25, (bottom + 2.32) * .5, -.34), Vector3(.018, 2.32 - bottom, .018), station.architecture.pipe)
	part(office + Vector3(0, 1.48, -.34), Vector3(1., .024, .024), station.architecture.pipe)
	solid(office + Vector3(0, 1.45, .2), Vector3(2.5, 2.9, 1.26))
	text("TICKETS", office + Vector3(0, 2.62, -.435), PI, Vector2(1.5, .26), Color("#c7b27a"))
	clerk = Node3D.new()
	add_child(clerk)
	station.prop(self, "SchoolChair_01", office + Vector3(0, 0, .46), .86, Color("#756a5b")).rotation.y = PI
	dead_person(office + Vector3(0, .464, .46), PI, "h_chair", -1.0).reparent(clerk)
	stain("pool", office + Vector3(.05, 1.004, -.24), Vector3(-PI * .5, 0, 0), Vector2(.76, .42)).reparent(clerk)
	stain("smear", office + Vector3(.15, .55, -.41), Vector3(0, PI, 0), Vector2(.34, .72)).reparent(clerk)
	station.add_note("release", office + Vector3(.74, 1.22, -.46), PI)
	clerk.hide()
	booth_lamp = OmniLight3D.new()
	booth_lamp.position = office + Vector3(.1, 2.15, -.22)
	booth_lamp.light_color = Color("#dba85f")
	booth_lamp.light_energy = 0
	booth_lamp.omni_range = 2.4
	station.Mood.lamp(booth_lamp, 1.0)
	add_child(booth_lamp)
	station.fixture(station.at(Vector2i(15, 2)), Color("#94a5a0"), .24)


# Wires along the tops of the walls. Both ends turn into the wall.
func wiring(look: Material) -> void:
	# The cast ribs project to z=46.62. Carry the conduit on saddles clear of their faces.
	for i in range(3,15):
		var x := (i+.5)*CELL
		var foot := Vector3(x,0,46.56)
		part(foot+Vector3(0,.84,.034),Vector3(.442,1.68,.125),station.scanned("long_white_tiles",Color("#78837a"),.8))
		for y in [.11,1.72,2.76]:
			part(foot+Vector3.UP*y,Vector3(.49,.12,.24),station.architecture.trim)
		part(foot+Vector3(0,2.54,.095),Vector3(.085,.18,.07),station.architecture.pipe)
	for line in [[2.585, .020], [2.535, .014], [2.50, .011]]:
		wire(Vector3(2.5 * CELL - .05, line[0], 46.71), Vector3(15.5 * CELL + .05, line[0], 46.71), line[1], Vector3.ZERO, look)
	for z in range(1, 14):
		for dz in [-1, 1]:
			var x := 1
			while x < 18:
				var side := Vector2i(0, dz)
				if not station.has_wall(Vector2i(x, z), side):
					x += 1
					continue
				var first := x
				while station.has_wall(Vector2i(x, z), side):
					x += 1
				# The ticket office fills that stretch of wall.
				if x - first < 2 or (first * 5 + z * 3 + dz) % 3 == 0 or (z == 3 and dz == 1 and first >= 13):
					continue
				for line in [[2.625, .018], [2.588, .013]]:
					var face: float = z * CELL + dz * (1.475 - .018 - line[1])
					wire(Vector3((first - .5) * CELL + .20, line[0], face), Vector3((x - .5) * CELL - .20, line[0], face), line[1], Vector3(0, 0, dz * .10), look)


func wire(from: Vector3, to: Vector3, thick: float, inward: Vector3, look: Material) -> void:
	var points: Array[Vector3] = []
	if inward:
		points.append(from + inward)
	var bays := maxi(1, roundi(from.distance_to(to) / 1.6))
	for i in bays * 4 + 1:
		points.append(from.lerp(to, i / (bays * 4.0)) + Vector3.DOWN * (.015 * sin(PI * (i % 4) / 4.0)))
	if inward:
		points.append(to + inward)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in points.size():
		var ahead := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var flat := ahead.cross(Vector3.UP).normalized()
		var up := flat.cross(ahead)
		for k in 6:
			var out := flat * cos(k * TAU / 6) + up * sin(k * TAU / 6)
			tool.set_normal(out)
			tool.add_vertex(points[i] + out * thick)
	for i in points.size() - 1:
		for k in 6:
			var a := i * 6 + k
			var b := i * 6 + (k + 1) % 6
			for corner in [a, b, a + 6, b, b + 6, a + 6]:
				tool.add_index(corner)
	var item := MeshInstance3D.new()
	item.mesh = tool.commit()
	var surface := look.duplicate() as BaseMaterial3D
	surface.cull_mode = BaseMaterial3D.CULL_DISABLED
	item.material_override = surface
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.set_meta("ends", [points[0], points[-1]])
	item.add_to_group("wires")
	add_child(item)


# Wall tiles, ribs, wiring, fallen plaster and paper, made in Blender.
func dress() -> void:
	var looks := {
		"raw": station.scanned("concrete_pavement", Color("#83867f"), .5),
		"tile": station.scanned("long_white_tiles", Color("#78837a"), .8),
		"plaster": station.scanned("white_plaster_02", Color("#8d8472"), .6),
		"grit": station.scanned("white_plaster_02", Color("#6d695f"), 1.4),
		"cable": station.material(Color("#141516")),
	}
	var sheets := [Color("#59554a"), Color("#4a463a"), Color("#656159"), Color("#3d3a33")]
	var all := (load("res://assets/real/station_dress.scn") as PackedScene).instantiate()
	add_child(all)
	for item: MeshInstance3D in all.get_children():
		var kind: String = item.get_meta("kind")
		if kind == "cable":
			item.free()
			continue
		if kind.begins_with("paper"):
			if not looks.has(kind):
				looks[kind] = station.material(sheets[kind.hash() % 4])
				looks[kind].cull_mode = BaseMaterial3D.CULL_DISABLED
			item.material_override = looks[kind]
		else:
			item.material_override = looks[kind]
	wiring(looks.cable)
	# Somebody was pulled across the platform to the open door.
	for k in 9:
		stain("smear", Vector3(27.6 + k * .28, .012 + k * .0004, 49.0 + k * .42), Vector3(-PI * .5, .55 + sin(k * 2.3) * .2, 0), Vector2(.55, 1.0))
	stain("pool", Vector3(27.2, .0118, 48.6), Vector3(-PI * .5, .4, 0), Vector2(1.5, 1.2))
	for mark in [[30.0, 1.15, .1], [36.4, 1.0, -.3], [15.4, 1.2, .2]]:
		stain("smear", Vector3(mark[0], mark[1], 46.552), Vector3(0, 0, mark[2]), Vector2(.55, .95))


# --- What happens here -------------------------------------------------------

func power_up() -> void:
	powered = true
	since = 0
	bell.play()
	clerk.show()
	flip_board(AFTER)


func tick(delta: float, player: Node3D) -> void:
	if not powered:
		return
	var before := since
	since += delta
	if before < 2.6 and since >= 2.6:
		laugh.position = Vector3(clampf(player.global_position.x - 5, WEST, EAST), 1.2, EDGE + 2)
		laugh.play()
	var lit := (since > .7 and since < .85) or (since > 1.15 and fmod(since, 6.7) > .14 and (since < 9 or fmod(since, 2.9) > .07))
	for lamp in coach_lamps:
		lamp.light_energy = (2.4 if lit else 0.0) * (2.4 if station.Mood.full() else 1.0)
	for i in tubes.size():
		tubes[i].material_override = station.material(Color("#e8dcb0"), 1.5) if lit and not tubes[i].get_meta("lit", false) else (station.material(Color("#23231f")) if not lit and tubes[i].get_meta("lit", false) else tubes[i].material_override)
		tubes[i].set_meta("lit", lit)
	booth_lamp.light_energy = (2.6 if station.Mood.full() else .9) * (1.0 if fmod(since, 4.3) > .12 else .1)
