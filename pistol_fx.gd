extends Node3D

# Local +Z follows the animated barrel. Additive uneven rays surround a hot core.
var light := OmniLight3D.new()
var flame := Node3D.new()
var smoke: MeshInstance3D
var shell := MeshInstance3D.new()
var age := 2.
var start := Transform3D.IDENTITY
var drift := Vector3.ZERO

func sprite(parent: Node3D, size: Vector2, paint: StandardMaterial3D) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	m.mesh = q
	m.material_override = paint
	m.layers = 2
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m

func _ready() -> void:
	add_child(flame)
	flame.hide()
	var fire := StandardMaterial3D.new()
	fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fire.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fire.cull_mode = BaseMaterial3D.CULL_DISABLED
	fire.use_fov_override = true
	fire.fov_override = 77.
	fire.use_z_clip_scale = true
	fire.z_clip_scale = .35
	var tex := GradientTexture2D.new()
	tex.width = 128
	tex.height = 128
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(.5,.5)
	tex.fill_to = Vector2(1,.5)
	tex.gradient = Gradient.new()
	tex.gradient.offsets = PackedFloat32Array([0,.25,.58,1])
	tex.gradient.colors = PackedColorArray([Color(1,1,.85),Color(1,.76,.22,.94),Color(1,.27,.014,.61),Color(1,.1,0,0)])
	fire.albedo_texture = tex
	sprite(flame,Vector2(.126,.126),fire)
	for i in 7:
		var plane := sprite(flame,Vector2(.025+i*.004,.12+.026*(i%4)),fire)
		plane.rotation = Vector3(1.05+i*.13,0,i*TAU/7)
		plane.position = plane.basis.y*.051
		var ray := sprite(flame,Vector2(.014,.064+.022*(i%3)),fire)
		ray.rotation.z = i*TAU/7
		ray.position = ray.basis.y*.035
	light.light_color = Color("#ffb565")
	light.light_cull_mask = 3
	light.omni_range = 5.
	flame.add_child(light)
	var haze := fire.duplicate() as StandardMaterial3D
	haze.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	haze.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	haze.albedo_texture = preload("res://assets/mist.png")
	haze.albedo_color = Color(.62,.61,.58,.35)
	smoke = sprite(self,Vector2(.09,.09),haze)
	smoke.hide()
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color("#ab8645")
	brass.metallic = .48
	brass.use_fov_override = true
	brass.fov_override = 77.
	var tube := CylinderMesh.new()
	tube.top_radius = .0045
	tube.bottom_radius = .0048
	tube.height = .019
	shell.mesh = tube
	shell.material_override = brass
	shell.layers = 2
	shell.hide()
	add_child(shell)

func ignite(frame: Transform3D) -> void:
	age = 0.
	start = frame
	drift = Vector3(randf_range(.85,1.15),1.25,.25)
	flame.rotation.z = randf()*TAU
	flame.scale = Vector3.ONE*randf_range(.88,1.18)
	update_effect(frame,0.)

func update_effect(frame: Transform3D, delta: float) -> void:
	age += delta
	flame.visible = age<.06
	smoke.visible = age<.46
	shell.visible = age<.57
	if flame.visible:
		flame.position = frame*Vector3(0,.033,.122)
		light.light_energy = 2.8*(1.-age/.06)
	if smoke.visible:
		smoke.position = start*Vector3(0,.033,.135)+Vector3(-.03,.22,-.13)*age
		smoke.scale = Vector3.ONE*(.45+age*2.7)
		smoke.transparency = age/.46
	if shell.visible:
		shell.position = start*Vector3(-.016,.031,-.018)+drift*age+Vector3.DOWN*4.9*age*age
		shell.rotation = Vector3(18,9,24)*age
