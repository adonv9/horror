extends RefCounted

# Keep the Talon skin and bind poses. Drive its bones with Cransh joint
# locations in actor space, including the corrected magazine-hand path.
var rig: Skeleton3D
var neutral: Array[Transform3D] = []
var fingers := [16,3,12,8,20]
var targets: Array[Transform3D] = []
var starts: Array[int] = []

func _init(actor: Node3D, source: Skeleton3D) -> void:
	var model := preload("res://talon.scn").instantiate()
	actor.add_child(model)
	var player := model.get_node("AnimationPlayer") as AnimationPlayer
	player.play("Idle")
	player.advance(0.)
	player.free()
	model.get_node("Talon").free()
	rig = model.find_children("*","Skeleton3D",true,false)[0]
	var frame := actor.global_transform.affine_inverse()*rig.global_transform
	for i in rig.get_bone_count():
		neutral.append(frame*rig.get_bone_global_pose(i))
	targets = neutral.duplicate()
	for side in ["L","R"]:
		var wrist := source.find_bone("Hand_L_016" if side=="L" else "Hand_R_038")
		for helper in source.get_bone_children(wrist):
			starts.append(source.get_bone_children(helper)[0] if starts.size()%5<4 else helper)
	for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		preload("res://station.gd").handheld(mesh)
		mesh.extra_cull_margin = 3.
		for i in mesh.mesh.get_surface_count():
			var mat := mesh.get_active_material(i).duplicate() as BaseMaterial3D
			mat.use_fov_override = true
			mat.fov_override = 77.
			mat.use_z_clip_scale = true
			mat.z_clip_scale = .35
			mesh.set_surface_override_material(i,mat)

static func palm(w: Vector3,index: Vector3,pinky: Vector3) -> Basis:
	var across := (index-pinky).normalized()
	var normal := across.cross((index+pinky)*.5-w).normalized()
	return Basis(across,normal.cross(across),normal)

func point(i: int, j: int, a: Vector3, b: Vector3, turn: Basis) -> void:
	var from := turn*(neutral[j].origin-neutral[i].origin)
	var to := b-a
	var rot := Basis(Quaternion(from.normalized(),to.normalized()))*turn
	targets[i] = Transform3D(rot*neutral[i].basis*clampf(to.length()/from.length(),.85,1.42),a)

func follow(actor: Node3D, source: Skeleton3D, frame: Transform3D, correction: Transform3D) -> void:
	for hand in 2:
		var base := hand*24
		var m := frame*correction if hand==0 else frame
		var joints := PackedVector3Array()
		for finger in 5:
			for k in 4:
				joints.append(m*source.get_bone_global_pose(starts[hand*5+finger]+k).origin)
		var wrist := m*source.get_bone_global_pose(19 if hand==0 else 47).origin
		var old := neutral[base+2].origin
		var turn := palm(wrist,joints[0],joints[12])*palm(old,neutral[base+16].origin,neutral[base+8].origin).inverse()
		var ratio := clampf(wrist.distance_to(joints[4])/old.distance_to(neutral[base+3].origin),1.,1.35)
		for id in [base+2,base+7]:
			targets[id] = Transform3D(turn*neutral[id].basis*ratio,wrist+turn*(neutral[id].origin-old)*ratio)
		for f in 5:
			var first: int = base+fingers[f]
			for k in 3:
				point(first+k,first+k+1,joints[4*f+k],joints[4*f+k+1],turn)
			targets[first+3] = Transform3D(targets[first+2].basis,joints[4*f+3])
		# Keep the cuffs below the near plane during the withdrawal.
		var camera := actor.transform.affine_inverse()
		var elbow := camera*Vector3(-.34 if hand==0 else .34,-.46,.06)
		var shoulder := camera*Vector3(-.32 if hand==0 else .32,-.35,.35)
		point(base+1,base+2,elbow,wrist,turn)
		point(base,base+1,shoulder,elbow,turn)
	var local := rig.global_transform.affine_inverse()*actor.global_transform
	for i in targets.size():
		rig.set_bone_global_pose(i,local*targets[i])
