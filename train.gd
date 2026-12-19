extends Node3D
# The last service: three carriages, the front one with an empty cab.
# Local z = 0 is the side facing the platform, +x is the way it was travelling.
const Station := preload("res://station.gd")
const WIDE := 2.5
const FLOOR := 0.0
const SILL := .80
const EAVE := 2.28
const RAIL := -.93
# Roof outline from the platform side to the far side.
const ROOF := [Vector2(0, EAVE), Vector2(.07, 2.49), Vector2(.26, 2.66), Vector2(.62, 2.78), Vector2(1.25, 2.83), Vector2(1.88, 2.78), Vector2(2.24, 2.66), Vector2(2.43, 2.49), Vector2(WIDE, EAVE)]
const RIDERS := [[[0, "g_slumped"], [1, "c_sideways"], [3, "b_thrown"], [5, "q_slumped"]], [[0, "k_slumped"], [1, "j_thrown"], [3, "f_sideways"], [5, "d_folded"], [6, "e_slumped"]], [[1, "p_thrown"], [2, "m_folded"], [4, "l_sideways"], [5, "h_thrown"]]]

var rooms: Node3D
var batches := {}
var body: ShaderMaterial
var skin: ShaderMaterial
var red: Material
var dark: Material
var black: Material
var metal: Material
var lining: Material
var cushion: Material
var glass: StandardMaterial3D


func build(west: float, east: float) -> void:
	body = Station.worn(Color("#8d8e86"))
	skin = body.duplicate()
	skin.shader = preload("res://grime_thin.gdshader")
	red = Station.worn(Color("#7c2a22"))
	dark = Station.worn(Color("#2c2e2d"))
	black = Station.material(Color("#0b0c0c"))
	metal = Station.worn(Color("#77766f"))
	lining = Station.worn(Color("#6f705f"))
	cushion = Station.scanned("dark_wooden_planks", Color("#54302b"), 1.2)
	glass = Station.material(Color(.45, .52, .50, .13))
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = .12
	var nose := east - 4.4
	var front := nose - 12.8
	var middle := front - .5 - 12.8
	carriage(west + .02, middle - .5, 7, [1, 5], 0)
	coupling(middle - .5)
	carriage(middle, front - .5, 8, [2, 5], 1)
	coupling(front - .5)
	carriage(front, nose - 2.4, 6, [0, 3], 2)
	cab(nose - 2.4, nose)
	track(west - 24, east + 24)
	flush()


# --- Shapes ------------------------------------------------------------------

func block(at: Vector3, size: Vector3, surface: Material, turn := Vector3.ZERO) -> void:
	if not batches.has(surface):
		batches[surface] = []
	batches[surface].append(Transform3D(Basis.from_euler(turn) * Basis.from_scale(size), at))


# Box given by its lowest and highest corner.
func span(low: Vector3, high: Vector3, surface: Material) -> void:
	block((low + high) * .5, high - low, surface)


func flush() -> void:
	for surface: Material in batches:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = BoxMesh.new()
		many.instance_count = batches[surface].size()
		for i in many.instance_count:
			many.set_instance_transform(i, batches[surface][i])
		var item := MultiMeshInstance3D.new()
		item.multimesh = many
		item.material_override = surface
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(item)
	batches.clear()


func show_mesh(mesh: Mesh, at: Vector3, surface: Material) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = surface
	item.position = at
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(item)
	return item


func quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3) -> void:
	tool.set_normal(normal)
	var corners := [a, b, c, a, c, d] if (b - a).cross(c - a).dot(normal) < 0 else [a, c, b, a, d, c]
	for corner: Vector3 in corners:
		tool.add_vertex(corner)


# A pressed metal panel with one round-cornered window, `deep` thick.
# Origin at the lower left; the window is given inside that.
var pressed := {}
func panel(size: Vector2, window: Rect2, deep := .07, cut := .11) -> ArrayMesh:
	var key := [size, window, deep]
	if pressed.has(key):
		return pressed[key]
	var l := window.position.x
	var r := window.end.x
	var b := window.position.y
	var t := window.end.y
	var hole := [Vector2(l + cut, b), Vector2(r - cut, b), Vector2(r, b + cut), Vector2(r, t - cut), Vector2(r - cut, t), Vector2(l + cut, t), Vector2(l, t - cut), Vector2(l, b + cut)]
	var rim := [Vector2(l + cut, 0), Vector2(r - cut, 0), Vector2(size.x, b + cut), Vector2(size.x, t - cut), Vector2(r - cut, size.y), Vector2(l + cut, size.y), Vector2(0, t - cut), Vector2(0, b + cut)]
	var corner := {1: Vector2(size.x, 0), 3: Vector2(size.x, size.y), 5: Vector2(0, size.y), 7: Vector2.ZERO}
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var j := (i + 1) % 8
		for face in [[0.0, Vector3.FORWARD], [deep, Vector3.BACK]]:
			var z: float = face[0]
			var lift := func(p: Vector2) -> Vector3: return Vector3(p.x, p.y, z)
			quad(tool, lift.call(hole[i]), lift.call(hole[j]), lift.call(rim[j]), lift.call(rim[i]), face[1])
			if corner.has(i):
				quad(tool, lift.call(rim[i]), lift.call(rim[j]), lift.call(corner[i]), lift.call(corner[i]), face[1])
		var along: Vector2 = hole[j] - hole[i]
		quad(tool, Vector3(hole[i].x, hole[i].y, 0), Vector3(hole[j].x, hole[j].y, 0), Vector3(hole[j].x, hole[j].y, deep), Vector3(hole[i].x, hole[i].y, deep), Vector3(-along.y, along.x, 0).normalized())
	pressed[key] = tool.commit()
	return pressed[key]


# Skin stretched between two outlines at x0 and x1 (points are z, y).
func loft(x0: float, x1: float, from: Array, to: Array) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in from.size() - 1:
		var a := Vector3(x0, from[i].y, from[i].x)
		var b := Vector3(x1, to[i].y, to[i].x)
		var c := Vector3(x1, to[i + 1].y, to[i + 1].x)
		var d := Vector3(x0, from[i + 1].y, from[i + 1].x)
		var normal := (b - a).cross(d - a).normalized()
		var outward := Vector3(0, (a.y + d.y) * .5 - 1.3, (a.z + d.z) * .5 - WIDE * .5)
		quad(tool, a, b, c, d, normal if normal.dot(outward) > 0 else -normal)
	show_mesh(tool.commit(), Vector3.ZERO, skin)


func cap(x: float, outline: Array, normal: Vector3) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hub := Vector3(x, 1.2, WIDE * .5)
	for i in outline.size():
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[(i + 1) % outline.size()]
		quad(tool, hub, Vector3(x, a.y, a.x), Vector3(x, b.y, b.x), Vector3(x, b.y, b.x), normal)
	show_mesh(tool.commit(), Vector3.ZERO, skin)


func outline() -> Array:
	return [Vector2(0, -.14)] + ROOF + [Vector2(WIDE, -.14)]


# --- Carriages ---------------------------------------------------------------

func carriage(x0: float, x1: float, bays: int, doors: Array, index: int) -> void:
	var w := (x1 - x0) / bays
	var pane := Rect2(.16, .15, w - .32, 1.02)
	var shell := panel(Vector2(w, EAVE - SILL), pane)
	for i in bays:
		var x := x0 + i * w
		if i in doors:
			span(Vector3(x, -.14, 0), Vector3(x + w, .02, .07), dark)
			span(Vector3(x, 2.10, 0), Vector3(x + w, EAVE, .07), body)
			var leaf := w * .5 - .012
			var ajar := .16 if index == 1 and i == 5 else 0.0
			var slab := panel(Vector2(leaf, 2.07), Rect2(.13, 1.08, leaf - .26, .80), .045, .09)
			for half in 2:
				var left := x + half * (w * .5 + .012) + (ajar if half else 0.0)
				# The right leaf of a door left ajar has slid behind its neighbour.
				var back := .072 if half and ajar > 0 else .015
				show_mesh(slab, Vector3(left, .025, back), red)
				rooms.station.glazing(self, Vector3(left + leaf * .5, 1.505, back + .05), Vector3(leaf - .20, .86, .005), glass, .45)
				if not ajar:
					block(Vector3(left + (leaf - .06 if half == 0 else .06), .92, .008), Vector3(.025, .26, .012), metal)
			if not ajar:
				block(Vector3(x + w * .5, 1.06, .03), Vector3(.018, 2.06, .03), black)
			# Door light and step.
			block(Vector3(x + w * .5, 2.19, -.012), Vector3(.12, .05, .022), Station.kits.get("door_lamp", lamp_paint()))
			block(Vector3(x + w * .5, -.03, -.05), Vector3(w - .1, .03, .098), metal)
			for side in [.05, w - .05]:
				pole(Vector3(x + side, 0, 1.70))
		else:
			span(Vector3(x, -.14, 0), Vector3(x + w, SILL, .07), body)
			span(Vector3(x, .50, -.012), Vector3(x + w, .64, -.001), red)
			show_mesh(shell, Vector3(x, SILL, 0), body)
			rooms.station.glazing(self, Vector3(x + w * .5, SILL + .66, .076), Vector3(w - .24, 1.10, .006), glass, .45)
		# Far side: the same windows, with nothing outside but tunnel.
		span(Vector3(x, .02, 2.43), Vector3(x + w, SILL, 2.49), lining)
		show_mesh(shell, Vector3(x, SILL, 2.42), lining)
		rooms.station.glazing(self, Vector3(x + w * .5, SILL + .66, 2.4965), Vector3(w - .24, 1.10, .006), glass, .45)
		# Seat, cushions and an arm rest between every two places.
		span(Vector3(x + .03, .02, 1.94), Vector3(x + w - .03, .325, 2.40), lining)
		for half in 2:
			span(Vector3(x + .04 + half * w * .5, .33, 1.86), Vector3(x + w * .5 - .04 + half * w * .5, .40, 2.40), cushion)
	span(Vector3(x0, -.14, .075), Vector3(x1, .018, 2.42), dark)
	# Gutter, roof, vents and the rail with its straps.
	span(Vector3(x0, EAVE - .03, -.03), Vector3(x1, EAVE + .01, -.002), dark)
	loft(x0, x1, ROOF, ROOF)
	for x: float in [x0, x1]:
		cap(x, outline(), Vector3.LEFT if x == x0 else Vector3.RIGHT)
	span(Vector3(x0 + .1, 2.02, 1.50), Vector3(x1 - .1, 2.045, 1.525), metal)
	var straps := int((x1 - x0 - .6) / .55)
	for i in straps:
		var x := x0 + .4 + i * .55
		var tip := sin(i * 4.1) * .12
		block(Vector3(x + tip * .09, 1.93, 1.5125), Vector3(.022, .17, .012), black, Vector3(0, 0, tip))
		for edge in [-.045, .045]:
			block(Vector3(x + tip * .25 + edge, 1.80, 1.5125), Vector3(.012, .09, .012), metal)
		for y in [1.845, 1.755]:
			block(Vector3(x + tip * .25, y, 1.5125), Vector3(.10, .012, .012), metal)
	number(x0 + w * (.5 if not 0 in doors else 1.5), ["0215", "0216", "0217"][index])
	for x: float in [x0 + 1.9, x1 - 1.9] if index < 2 else [x0 + 1.9, x1 + .5]:
		bogie(x)
	span(Vector3(x0 + .1, -.34, .75), Vector3(x1 - .1, -.145, 1.75), black)
	for i in 3:
		var x := lerpf(x0 + 3.6, x1 - 4.4, i / 2.0)
		span(Vector3(x, -.62, .30), Vector3(x + .9, -.145, .70), dark)
	# The dead, one to a bay, facing the platform.
	var random := RandomNumberGenerator.new()
	random.seed = 217 + index
	for rider: Array in RIDERS[index]:
		var x: float = x0 + w * (rider[0] + .5) + random.randf_range(-.08, .08)
		rooms.riders.append(rooms.dead_person(Vector3(x, .403, position.z + 2.0), PI + random.randf_range(-.12, .12), rider[1], .0205))
		if random.randf() < .6:
			rooms.stain("smear", Vector3(x, SILL + .66, position.z + 2.412), Vector3(0, PI, random.randf_range(-.5, .5)), Vector2(.75, .95))
	for i in bays:
		if not i in doors and random.randf() < .35:
			rooms.stain("smear", Vector3(x0 + w * (i + .5), SILL + .62, position.z + .086), Vector3(0, PI, random.randf_range(-.35, .35)), Vector2(.5, .75))
	for part in 2:
		var x := lerpf(x0, x1, .27 + .46 * part)
		var tube := show_mesh(BoxMesh.new(), Vector3(x, 2.70, 1.1), Station.material(Color("#23231f")))
		tube.mesh.size = Vector3(1.4, .04, .10)
		rooms.tubes.append(tube)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3((x0 + x1) * .5, 2.3, position.z + .9)
	lamp.light_color = Color("#d8c99b")
	lamp.light_energy = 0
	lamp.omni_range = 8.0
	Station.Mood.lamp(lamp, 1.0)
	rooms.add_child(lamp)
	rooms.coach_lamps.append(lamp)


func lamp_paint() -> Material:
	Station.kits["door_lamp"] = Station.material(Color("#8a4a1c"), .5)
	return Station.kits["door_lamp"]


func pole(at: Vector3) -> void:
	block(at + Vector3.UP * 1.36, Vector3(.03, 2.66, .03), metal)


func number(x: float, words: String) -> void:
	Station.letters(self, words, Vector3(x, .28, -.004), PI, Vector2(.62, .17), Color("#2b2c2a"), .006)


func bogie(x: float) -> void:
	for z in [.42, 2.08]:
		span(Vector3(x - 1.05, -.68, z - .04), Vector3(x + 1.05, -.50, z + .04), dark)
	for end in [-.72, .72]:
		for z in [.53, 1.97]:
			wheel(Vector3(x + end, RAIL + .36, z), .36, .09)
		wheel(Vector3(x + end, RAIL + .36, 1.25), .05, 1.34)


func wheel(at: Vector3, radius: float, thick: float) -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = thick
	disc.radial_segments = 14
	disc.rings = 1
	show_mesh(disc, at, dark).rotation.x = PI * .5


# The gap between two carriages: folded bellows and a coupler.
func coupling(x: float) -> void:
	for i in 5:
		var swell := .05 if i % 2 else 0.0
		span(Vector3(x + .012 + i * .096, .06 - swell * .5, .72 - swell), Vector3(x + .104 + i * .096, 2.06 + swell, 1.78 + swell), black if i % 2 else dark)
	span(Vector3(x + .01, -.60, 1.12), Vector3(x + .49, -.40, 1.38), metal)
	for z in [.50, 2.0]:
		block(Vector3(x + .25, -.28, z), Vector3(.47, .04, .04), black)


# --- The driver's cab --------------------------------------------------------

func cab(x0: float, x1: float) -> void:
	var bend := x1 - .6
	var w := bend - x0
	# Side: a crew door and one window.
	span(Vector3(x0, -.14, 0), Vector3(bend, SILL, .07), body)
	span(Vector3(x0, .50, -.012), Vector3(bend, .64, -.001), red)
	show_mesh(panel(Vector2(w, EAVE - SILL), Rect2(.75, .2, w - .95, .95)), Vector3(x0, SILL, 0), body)
	rooms.station.glazing(self, Vector3(x0 + .75 + (w - .95) * .5, SILL + .675, .076), Vector3(w - .87, 1.03, .006), glass, .45)
	for edge in [.10, .66]:
		block(Vector3(x0 + edge, 1.06, -.0155), Vector3(.018, 2.1, .006), black)
	block(Vector3(x0 + .60, 1.0, -.03), Vector3(.02, .5, .02), metal)
	span(Vector3(x0, -.14, .075), Vector3(bend, .018, 2.42), dark)
	span(Vector3(x0, .02, 2.43), Vector3(bend, EAVE, 2.49), dark)
	span(Vector3(x0, EAVE - .03, -.03), Vector3(bend, EAVE + .01, -.002), dark)
	loft(x0, bend, ROOF, ROOF)
	var whole := outline()
	var tight := []
	for p: Vector2 in whole:
		tight.append(Vector2(WIDE * .5 + (p.x - WIDE * .5) * .86, p.y - maxf(0, p.y - SILL) * .09))
	loft(bend, x1, whole, tight)
	cap(x1, tight, Vector3.RIGHT)
	# Face: red apron, two windscreens, a lit destination box and four lamps.
	var mid := WIDE * .5
	span(Vector3(x1 + .002, -.10, mid - 1.02), Vector3(x1 + .012, .78, mid + 1.02), red)
	for side in [-1, 1]:
		block(Vector3(x1 + .006, 1.48, mid + side * .56), Vector3(.008, .98, .78), dark)
		rooms.station.glazing(self,Vector3(x1+.016,1.48,mid+side*.56),Vector3(.66,.86,.010),screen(),0.,PI*.5)
		block(Vector3(x1 + .030, 1.30, mid + side * .50), Vector3(.008, .52, .016), black, Vector3(side * .5, 0, 0))
		for lamp in [[.80, .085, Color("#f3d9a0"), 1.5], [.54, .06, Color("#a5301f"), .7]]:
			for layer in [[lamp[1] + .025, .016, dark, .021], [lamp[1], .012, Station.material(lamp[2], lamp[3]), .036]]:
				var disc := CylinderMesh.new()
				disc.top_radius = layer[0]
				disc.bottom_radius = layer[0]
				disc.height = layer[1]
				disc.radial_segments = 12
				show_mesh(disc, Vector3(x1 + layer[3], .50, mid + side * lamp[0]), layer[2]).rotation.z = PI * .5
	for edge in [-.15, .15]:
		block(Vector3(x1 + .006, 1.46, mid + edge), Vector3(.008, 1.30, .018), black)
	block(Vector3(x1 + .010, 2.20, mid), Vector3(.016, .24, 1.36), black)
	Station.letters(self, "NOT IN SERVICE", Vector3(x1 + .020, 2.20, mid), PI * .5, Vector2(1.2, .14), Color("#e0a24a"), .004).material_override = Station.material(Color("#d8953c"), .9)
	Station.letters(self, "0217", Vector3(x1 + .014, .22, mid), PI * .5, Vector2(.5, .17), Color("#c9c2a8"), .006)
	# Buffer beam, coupler and hoses.
	span(Vector3(x1 - .35, -.34, .30), Vector3(x1 + .10, -.16, 2.20), dark)
	span(Vector3(x1 + .105, -.60, mid - .13), Vector3(x1 + .50, -.36, mid + .13), metal)
	for side in [-.45, .45]:
		block(Vector3(x1 + .13, -.46, mid + side), Vector3(.04, .34, .04), black)
	var beam := SpotLight3D.new()
	beam.position = Vector3(x1 + .10, .52, mid)
	beam.rotation = Vector3(-.05, -PI * .5, 0)
	beam.light_color = Color("#f0d49a")
	beam.light_energy = 6.0 if Station.Mood.full() else 2.2
	beam.spot_range = 9
	beam.spot_angle = 48
	add_child(beam)
	# Spill from the lamps, so the front can be seen at all.
	var spill := OmniLight3D.new()
	spill.position = Vector3(x1 + 1.1, .9, .7)
	spill.light_color = Color("#e2bd82")
	spill.light_energy = 2.2 if Station.Mood.full() else .55
	spill.omni_range = 4.0
	add_child(spill)


func screen() -> Material:
	if not Station.kits.has("cab_glass"):
		var surface := Station.material(Color("#0d1214"))
		surface.roughness = .12
		Station.kits["cab_glass"] = surface
	return Station.kits["cab_glass"]


func track(west: float, east: float) -> void:
	for z in [.53, 1.97]:
		span(Vector3(west + .01, RAIL - .07, z - .035), Vector3(east - .01, RAIL, z + .035), metal)
	span(Vector3(west + .01, RAIL - .07, 2.26), Vector3(east - .01, RAIL + .06, 2.32), metal)
	var count := int((east - west) / .7)
	for i in count:
		span(Vector3(west + .2 + i * .7, -1.049, .15), Vector3(west + .44 + i * .7, RAIL - .071, 2.42), dark)
	# The tunnel the train was heading for.
	for z in [-.40, 2.60]:
		span(Vector3(east - .30, -1.04, z), Vector3(east - .001, 2.62, z + .20), lining)
	span(Vector3(east - .30, 2.625, -.40), Vector3(east - .001, 2.90, 2.80), lining)
