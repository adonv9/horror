extends Node3D

# The torch. Y points out of the lens, and the charge lights face +Z.
const Station := preload("res://station.gd")

var bars: Array[MeshInstance3D] = []
var bright := glow(Color("#8fd0a0"))
var dim := glow(Color("#14201a"))
var low := glow(Color("#d8853a"))
var lens := glow(Color("#f3ead0"))
var lens_mesh: MeshInstance3D
var body: Node3D


func _ready() -> void:
	body = (preload("res://assets/real/small_plastic_torch/small_plastic_torch.gltf") as PackedScene).instantiate() as Node3D
	body.rotation = Vector3(-PI * .5, 0, 0)
	var turn := Node3D.new()
	turn.rotation.y = PI
	add_child(turn)
	turn.add_child(body)
	Station.weather(body, Color("#5a5040"), .1)
	var plate := Station.box(self, Vector3(0, -.048, .0195), Vector3(.017, .050, .004), Station.material(Color("#101211")))
	Station.handheld(plate)
	for i in 4:
		var bar := Station.box(self, Vector3(0, -.066 + i * .012, .0222), Vector3(.011, .0075, .0015), dim)
		Station.handheld(bar)
		bars.append(bar)
	lens_mesh = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = .018
	disc.bottom_radius = .018
	disc.height = .001
	lens_mesh.mesh = disc
	lens_mesh.position.y = .1125
	lens_mesh.material_override = lens
	Station.handheld(lens_mesh)
	add_child(lens_mesh)
	lens_mesh.hide()


func set_charge(charge: float, lit := false) -> void:
	for i in bars.size():
		bars[i].material_override = (low if charge <= .25 else bright) if charge * bars.size() > i else dim
	lens_mesh.visible = lit


func glow(color: Color) -> StandardMaterial3D:
	var surface := Station.material(color)
	surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return surface

# Swing the loose lanyard back about its eyelet for the two-item pose.
# Keep the original pickup mesh untouched.
func trail_loop() -> void:
	for m: MeshInstance3D in body.find_children("*","MeshInstance3D",true,false):
		var local := global_transform.affine_inverse()*m.global_transform
		var mesh := ArrayMesh.new()
		for j in m.mesh.get_surface_count():
			var a := m.mesh.surface_get_arrays(j)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var pivot := Vector3(-.024,-.074,0)
			var turn := Basis(Vector3.RIGHT,PI)
			for i in v.size():
				var p := local*v[i]
				if p.x<-.021 and p.y>-.074 and p.y<.012:
					v[i] = local.affine_inverse()*(pivot+turn*(p-pivot))
					normals[i] = local.basis.inverse()*turn*local.basis*normals[i]
			a[Mesh.ARRAY_VERTEX] = v
			a[Mesh.ARRAY_NORMAL] = normals
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
			mesh.surface_set_material(j,m.mesh.surface_get_material(j))
		m.mesh = mesh
