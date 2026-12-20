extends RefCounted

# The three rigid, textured surfaces share a local frame in the glTF.
# Build once without skin data so neither display copy needs a skeleton.
static var surfaces: Array[ArrayMesh] = []

static func make(in_pocket: bool) -> Node3D:
	if surfaces.is_empty():
		var rig := preload("res://assets/cransh/scene.gltf").instantiate()
		for name in ["Object_91","Object_93","Object_95"]:
			var part := rig.find_child(name,true,false) as MeshInstance3D
			var mesh := ArrayMesh.new()
			for i in part.mesh.get_surface_count():
				var data := part.mesh.surface_get_arrays(i)
				data[Mesh.ARRAY_BONES] = null
				data[Mesh.ARRAY_WEIGHTS] = null
				for attr in range(Mesh.ARRAY_CUSTOM0,Mesh.ARRAY_CUSTOM3+1):
					data[attr] = null
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
				mesh.surface_set_material(i,part.get_active_material(i))
			surfaces.append(mesh)
		rig.free()
	var display := Node3D.new()
	display.name = "Cransh"
	for surface in surfaces:
		var obj := MeshInstance3D.new()
		obj.mesh = surface
		obj.layers = 2 if in_pocket else 1
		display.add_child(obj)
	if in_pocket:
		display.rotation.y = PI*.5
		display.scale = Vector3.ONE*.74
		display.position = Vector3(-.007,.026,.004)
	else:
		display.rotation = Vector3(0,PI*.32,PI*.5)
		# Stool surface 0.76273 m, stand origin 0.79 m, leftmost face -0.02149 m.
		display.position.y = -.00578
	return display
