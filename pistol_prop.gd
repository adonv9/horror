extends RefCounted

static func make(in_pocket: bool) -> Node3D:
	var rig := preload("res://talon.scn").instantiate()
	var display := rig.get_node("Talon") as Node3D
	rig.remove_child(display)
	rig.free()
	for mesh: MeshInstance3D in display.find_children("*","MeshInstance3D",true,false):
		mesh.layers = 2 if in_pocket else 1
	var angle := Vector3(0,PI*.5,0) if in_pocket else Vector3(0,PI*.32,PI*.5)
	display.basis = Basis.from_euler(angle)*Basis(Vector3.RIGHT,PI*.5)
	display.scale = Vector3.ONE*(.005 if in_pocket else .008)
	display.position = Vector3(-.044,0,0) if in_pocket else Vector3(0,-.00847,0)
	return display
