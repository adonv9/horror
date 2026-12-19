extends Node3D

const Station := preload("res://station.gd")
const SPARE_SLOTS := 3
const STOWED := Vector3(0, -0.22, -0.23)
const RAISED := Vector3(0, -0.047, -0.23)

var raised := false
var phone := Node3D.new()
var supplies := Node3D.new()
var access_card := Node3D.new()
var spares: Array[Node3D] = []
var indicators: Array[MeshInstance3D] = []
var lit := finish(Color("#88b8a4"))
var unlit := finish(Color("#262e2e"))
var animation: Tween


func _ready() -> void:
	position = STOWED
	scale = Vector3.ONE * 0.74
	rotation = Vector3(-0.22, 0.12, -0.06)
	hide()
	add_child(phone)
	phone.position = Vector3(0.080, 0.032, 0)
	phone.scale = Vector3.ONE * 0.49
	phone.rotation.z = -0.14
	add_child(supplies)
	var case := finish(Color("#282c2e"))
	var bevel := finish(Color("#464b4b"))
	part(phone, Vector3.ZERO, Vector3(0.274, 0.175, 0.022), bevel)
	part(phone, Vector3(0, 0, 0.007), Vector3(0.269, 0.170, 0.013), case)
	part(phone, Vector3(0.102, 0.0, 0.015), Vector3(0.021, 0.146, 0.004), unlit)
	for i in 4:
		indicators.append(part(phone, Vector3(0.102, -0.029 + i * 0.017, 0.019), Vector3(0.011, 0.005, 0.003), unlit))

	var fabric := finish(Color("#262422"))
	var edge := finish(Color("#46382d"))
	part(supplies, Vector3(0, -0.003, -0.018), Vector3(0.302, 0.172, 0.021), fabric)
	part(supplies, Vector3(0, -0.084, -0.005), Vector3(0.300, 0.009, 0.009), edge)
	part(supplies, Vector3(-0.147, -0.005, -0.005), Vector3(0.007, 0.150, 0.009), edge)
	part(supplies, Vector3(0.147, -0.005, -0.005), Vector3(0.007, 0.150, 0.009), edge)
	supplies.add_child(access_card)
	access_card.position = Vector3(-0.088, 0.028, 0)
	access_card.rotation.z = 0.12
	part(access_card, Vector3.ZERO, Vector3(0.102, 0.067, 0.004), finish(Color("#8e836f")))
	part(access_card, Vector3(0, 0.017, 0.003), Vector3(0.1, 0.011, 0.002), finish(Color("#412e26")))
	part(access_card, Vector3(-0.025, -0.008, 0.004), Vector3(0.018, 0.014, 0.002), finish(Color("#9a652e")))
	var stamp := Label3D.new()
	stamp.text = "LARCH  /  ACCESS"
	stamp.font_size = 32
	stamp.pixel_size = 0.00015
	stamp.outline_size = 0
	stamp.modulate = Color("#302e27")
	stamp.position = Vector3(0, -0.022, 0.005)
	access_card.add_child(stamp)

	for i in SPARE_SLOTS:
		var pack := Node3D.new()
		pack.position = Vector3(-0.079 + i * 0.078, -0.048, 0)
		pack.rotation.z = 0.08 - i * 0.1
		supplies.add_child(pack)
		part(pack, Vector3.ZERO, Vector3(0.057, 0.029, 0.009), case)
		part(pack, Vector3(0, 0, 0.005), Vector3(0.038, 0.027, 0.003), finish(Color("#ae763d")))
		part(pack, Vector3(0.030, 0, 0), Vector3(0.006, 0.015, 0.006), bevel)
		spares.append(pack)


func toggle() -> void:
	raised = not raised
	if animation:
		animation.kill()
	animation = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if raised:
		show()
		animation.tween_property(self, "position", RAISED, 0.2)
	else:
		animation.tween_property(self, "position", STOWED, 0.17)
		animation.tween_callback(hide)


func sync(charge: float, count: int, card: bool) -> void:
	if not visible:
		return
	for i in indicators.size():
		indicators[i].material_override = lit if charge * indicators.size() > i else unlit
	access_card.visible = card
	for i in spares.size():
		spares[i].visible = i < count


static func finish(color: Color) -> StandardMaterial3D:
	var surface := Station.material(color)
	surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return surface


static func part(parent: Node3D, at: Vector3, size: Vector3, surface: Material) -> MeshInstance3D:
	var mesh := Station.box(parent, at, size, surface)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh
