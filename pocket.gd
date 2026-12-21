extends Node3D

# The inventory: a canvas tool roll. Point at an item and click to use it.
const Station := preload("res://station.gd")
const Phone := preload("res://phone.gd")
const SPARE_SLOTS := 3
const MED_SLOTS := 2
# The roll runs further right than left, so it sits off centre.
const MIDDLE := .068
const STOWED := Vector3(-MIDDLE, -.42, -.36)
const RAISED := Vector3(-MIDDLE, -.030, -.36)
const INSPECT := Vector3(MIDDLE, .02, .145)

var raised := false
var phone := Phone.new()
var access_card := Node3D.new()
var knife := Node3D.new()
var pistol := Node3D.new()
var cransh := Node3D.new()
var cransh_rounds := 0
var ammo := Node3D.new()
var spares: Array[Node3D] = []
var medkits: Array[Node3D] = []
var hurt := false
var items: Array[Dictionary] = []
var hovered := ""
var inspecting := false
var rounds := 0
var reserve := 0
var charge_level := 1.0
var animation: Tween
var glow := OmniLight3D.new()


func _ready() -> void:
	position = STOWED
	rotation = Vector3(-.30, 0, 0)
	hide()
	var canvas := cloth(Color("#8c5d40"))
	var webbing := cloth(Color("#46301f"))
	part(self, Vector3(MIDDLE, 0, -.012), Vector3(.706, .300, .010), canvas)
	for y in [-.147, .147]:
		part(self, Vector3(MIDDLE, y, -.006), Vector3(.708, .011, .008), webbing)
	for x in [-.281, .417]:
		part(self, Vector3(x, 0, -.006), Vector3(.011, .300, .008), webbing)

	add_item("torch", phone, Vector3(-.232, 0, .018), Vector3(.034, .118, .03))
	for y in [-.080, .048]:
		part(self, Vector3(-.232, y, .008), Vector3(.078, .014, .026), webbing)

	var rig := preload("res://knife_fps.scn").instantiate()
	var blade := MeshInstance3D.new()
	blade.mesh = rig.get_node("R_wrist_Goal/knife").mesh
	rig.free()
	blade.rotation = Vector3(PI*.5,0,0)
	blade.rotate_y(PI*.5)
	blade.scale = Vector3.ONE * .006
	blade.position.y = -.059
	knife.add_child(blade)
	add_item("knife", knife, Vector3(-.152, 0, .006), Vector3(.026, .125, .02))
	part(self, Vector3(-.152, -.060, .004), Vector3(.048, .014, .034), webbing)

	var gun := preload("res://pistol_prop.gd").make(true)
	pistol.add_child(gun)
	gun.scale *= .72
	gun.position.x *= .72
	add_item("pistol", pistol, Vector3(.008, .092, .014), Vector3(.092, .042, .02))
	var other := preload("res://cransh_prop.gd").make(true)
	other.scale *= .72
	other.position *= .72
	cransh.add_child(other)
	add_item("cransh",cransh,Vector3(.008,.002,.014),Vector3(.092,.042,.02))
	cransh.hide()
	pistol.hide()

	add_item("card", access_card, Vector3(.198, .078, .001), Vector3(.066, .042, .01))
	access_card.rotation.z = -.05
	build_card()

	for i in SPARE_SLOTS:
		var pack := Station.cells()
		pack.rotation.z = PI * .5 + [.05, -.04, .07][i]
		for mesh: MeshInstance3D in pack.find_children("*", "MeshInstance3D", true, false):
			Station.handheld(mesh)
		var holder := Node3D.new()
		holder.add_child(pack)
		add_item("battery", holder, Vector3(-.072 + i * .080, -.078, .014), Vector3(.036, .036, .02))
		spares.append(holder)
	part(self, Vector3(.008, -.078, .021), Vector3(.246, .014, .034), webbing)

	var crate := (preload("res://assets/real/ammo_box/ammo_box.gltf") as PackedScene).instantiate() as Node3D
	Station.weather(crate, Color("#a8a290"), .4)
	crate.scale = Vector3.ONE * .36
	crate.rotation.y = PI * .5
	crate.position = Vector3(0, -.028, .016)
	ammo.add_child(crate)
	add_item("ammo", ammo, Vector3(.205, -.078, 0), Vector3(.052, .038, .03))
	ammo.hide()


	for i in MED_SLOTS:
		var kit := Station.medkit(2)
		kit.basis = (Basis(Vector3.RIGHT, PI * .5) * Basis(Vector3.UP, PI + [.03, -.04][i])).scaled(Vector3.ONE * .215)
		kit.position.y = -.002
		var pouch := Node3D.new()
		pouch.add_child(kit)
		add_item("medkit", pouch, Vector3(.345, .070 - i * .142, -.004), Vector3(.060, .046, .03))
		medkits.append(pouch)
		pouch.hide()
		part(self, Vector3(.345, .026 - i * .142, .004), Vector3(.126, .012, .030), webbing)

	var light := OmniLight3D.new()
	light.position = Vector3(-.16, .22, .28)
	light.light_color = Color("#d9d2bd")
	light.light_energy = .48
	light.omni_range = .95
	light.light_cull_mask = 2
	add_child(light)
	# A small light follows the item under the cursor.
	glow.light_color = Color("#ffe2b0")
	glow.light_energy = .55
	glow.omni_range = .17
	glow.light_cull_mask = 2
	glow.hide()
	add_child(glow)


func add_item(id: String, node: Node3D, at: Vector3, extent: Vector3) -> void:
	node.position = at
	add_child(node)
	items.append({"id": id, "node": node, "home": at, "extent": extent, "lift": 0.0})


func build_card() -> void:
	var ink := Station.material(Color("#122429"))
	part(access_card, Vector3.ZERO, Vector3(.128, .080, .003), Station.gear(Color("#b4aa8a"), 0.0, .55))
	part(access_card, Vector3(0, .029, .002), Vector3(.127, .018, .001), Station.gear(Color("#8a3c18"), 0.0, .55))
	part(access_card, Vector3(-.042, -.002, .002), Vector3(.028, .034, .001), ink)
	for i in 22:
		part(access_card, Vector3(-.016 + i * .003, -.029, .002), Vector3(.0007 + (i % 3) * .0005, .012, .001), ink)
	for line in [["LARCH    /    04", 0.0, .029, 36], ["MAINTENANCE", .016, .008, 36], ["ACCESS   0217", .016, -.007, 36], ["I. MARR", -.042, -.026, 22]]:
		var label := Label3D.new()
		label.text = line[0]
		label.font = preload("res://assets/plex.ttf")
		label.position = Vector3(line[1], line[2], .0035)
		label.font_size = line[3]
		label.pixel_size = .00026
		label.outline_size = 0
		label.modulate = Color("#b8b4a6") if line[2] > .02 else Color("#142328")
		access_card.add_child(label)


func _process(delta: float) -> void:
	if not visible:
		return
	hovered = pick(get_viewport().get_mouse_position()) if raised and not inspecting else ""
	var lit := false
	for item in items:
		var over: bool = item.id == hovered and item.node.visible and (item.id != "battery" or item.node == last_shown(spares)) and (item.id != "medkit" or item.node == last_shown(medkits))
		item.lift = move_toward(item.lift, 1.0 if over else 0.0, delta * 8.0)
		if item.id == "card" and inspecting:
			continue
		item.node.position = item.home + Vector3(0, .004, .022) * smoothstep(0.0, 1.0, item.lift)
		item.node.scale = Vector3.ONE * (1.0 + .07 * item.lift)
		if over:
			lit = true
			glow.position = item.home + Vector3(0, .02, .085)
	glow.visible = lit


func last_shown(row: Array[Node3D]) -> Node3D:
	for i in range(row.size() - 1, -1, -1):
		if row[i].visible:
			return row[i]
	return null


# Compare the cursor with each item's outline on screen.
func pick(point: Vector2) -> String:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return ""
	for item in items:
		if not item.node.visible:
			continue
		var bounds := Rect2(camera.unproject_position(to_global(item.home)), Vector2.ZERO)
		for x in [-1, 1]:
			for y in [-1, 1]:
				bounds = bounds.expand(camera.unproject_position(to_global(item.home + item.extent * Vector3(x, y, 1))))
		if bounds.has_point(point):
			return item.id
	return ""


func caption() -> String:
	if inspecting:
		return "[LMB]  Put back"
	match hovered:
		"torch":
			return "[F]  Toggle light      %d%% charge" % ceili(charge_level * 100)
		"knife":
			return "[LMB]  Hold knife"
		"pistol":
			return "[LMB]  Hold Talon      %d loaded, %d spare" % [rounds, reserve]
		"cransh":
			return "[LMB]  Hold Cransh      %d loaded, %d spare" % [cransh_rounds,reserve]
		"ammo":
			return "Ammunition      %d rounds" % reserve
		"card":
			return "[LMB]  Look at pass"
		"battery":
			if charge_level >= .998: return "Spare battery      torch is full"
			return "[LMB]  Fit battery"
		"medkit":
			return "[LMB]  Use medkit" if hurt else "Medkit      you are not hurt"
	return "[Tab]  Close"


func inspect(open: bool) -> void:
	inspecting = open
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(access_card, "position", INSPECT if open else Vector3(.198, .078, .001), .22)
	tween.tween_property(access_card, "rotation:z", 0.0 if open else -.05, .22)


func toggle() -> void:
	raised = not raised
	if inspecting:
		inspect(false)
	if animation:
		animation.kill()
	animation = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if raised:
		show()
		animation.tween_property(self, "position", RAISED, 0.24)
	else:
		animation.tween_property(self, "position", STOWED, 0.19)
		animation.tween_callback(hide)


func sync(charge: float, count: int, card: bool, lit := false) -> void:
	if not visible:
		return
	charge_level = charge
	phone.set_charge(charge, lit)
	access_card.visible = card
	for i in spares.size():
		spares[i].visible = i < count


func sync_medkits(count: int, wounded: bool) -> void:
	hurt = wounded
	for i in medkits.size():
		medkits[i].visible = i < count


func sync_gear(has_pistol: bool, loaded: int, spare_rounds: int, second := false, second_loaded := 0) -> void:
	cransh.visible = second
	cransh_rounds = second_loaded
	rounds = loaded
	reserve = spare_rounds
	pistol.visible = has_pistol
	ammo.visible = spare_rounds > 0


static func cloth(color: Color) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_texture = preload("res://assets/real/denim/Diffuse.jpg")
	surface.albedo_color = color
	surface.normal_enabled = true
	surface.normal_texture = preload("res://assets/real/denim/nor_gl.jpg")
	surface.normal_scale = 2.2
	surface.metallic_specular = .08
	surface.roughness = .95
	surface.uv1_triplanar = true
	surface.uv1_scale = Vector3.ONE * 11.0
	return surface


static func part(parent: Node3D, at: Vector3, size: Vector3, surface: Material) -> MeshInstance3D:
	var mesh := Station.box(parent, at, size, surface)
	Station.handheld(mesh)
	return mesh
