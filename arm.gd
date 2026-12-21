extends Node3D

# A rigged hand and a knitted sleeve. The node's origin sits in
# the closed fist, and `grip` has its Y axis running through it toward the thumb.
const Station := preload("res://station.gd")
const DIR := "res://assets/real/arm/"
const HANDLE_TURN := .90
const FINGERS := ["index", "middle", "ring", "pinky"]
static var rig: Dictionary
static var grips: Dictionary

var left := false
var pose := "Grip"
var grip := Node3D.new()
var skeleton := Skeleton3D.new()
var forearm := 0
# 0 is a closed hand, 1 an open one.
var open := 0.0
# How far the trigger finger is pressed.
var squeeze := 0.0
var shown := Vector2(-1, -1)
var relax := 0.0


func _init(hand_is_left := false, pose_name := "Grip") -> void:
	left = hand_is_left
	pose = pose_name


static func data(file: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DIR + file)) as Dictionary


static func vec(list: Array) -> Vector3:
	return Vector3(list[0], list[1], list[2])


func _ready() -> void:
	if rig.is_empty():
		rig = data("rig.json")
	if grips.is_empty() and FileAccess.file_exists(DIR + "grips.json"):
		grips = data("grips.json")
	var at := {}
	for bone: Dictionary in rig.bones:
		var i := skeleton.add_bone(bone.n)
		at[bone.n] = vec(bone.at)
		var parent: String = bone.p
		if parent:
			skeleton.set_bone_parent(i, skeleton.find_bone(parent))
		var rest: Vector3 = at[bone.n] - (at[parent] if parent else Vector3.ZERO)
		skeleton.set_bone_rest(i, Transform3D(Basis.IDENTITY, mirror(rest)))
	skeleton.reset_bone_poses()
	forearm = skeleton.find_bone("forearm")
	add_child(skeleton)
	var mesh := MeshInstance3D.new()
	mesh.mesh = load(DIR + "arm_%s.res" % ("L" if left else "R"))
	var skin := Skin.new()
	for i in skeleton.get_bone_count():
		skin.add_bind(i, skeleton.get_bone_global_rest(i).affine_inverse())
	mesh.skin = skin
	skeleton.add_child(mesh)
	mesh.skeleton = NodePath("..")
	mesh.extra_cull_margin = 1.0
	Station.handheld(mesh)
	mesh.set_surface_override_material(0, cloth("", Color("#bd907c"), 1., 0., 0.))
	mesh.set_surface_override_material(1, cloth("rib", Color("#69635a"), 1.0, 1.6, .7, true))
	add_child(grip)
	var hold: Dictionary = grips.get(pose, {})
	if hold:
		skeleton.position = -mirror(vec(hold.at))
		grip.basis = Basis.from_euler(vec(hold.turn) * (Vector3(1, -1, -1) if left else Vector3.ONE))
	flex()
	if pose == "Grip" or pose == "Grip_Shaft":
		fit_surface(grip.transform.affine_inverse()*skeleton.transform,outside_handle,true)


func mirror(point: Vector3) -> Vector3:
	return Vector3(-point.x, point.y, point.z) if left else point


func cloth(kind: String, tint: Color, tiles: float, depth: float, flatten: float, along := false) -> ShaderMaterial:
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://assets/real/arm/cloth.gdshader")
	for map in (["diff", "nor", "rough"] if along else []):
		surface.set_shader_parameter(map, load(DIR + "%s_%s.jpg" % [kind, map]))
	surface.set_shader_parameter("tint", tint)
	surface.set_shader_parameter("tiles", tiles)
	surface.set_shader_parameter("depth", depth)
	surface.set_shader_parameter("flatten", flatten)
	surface.set_shader_parameter("use_uv", along)
	return surface


func flex() -> void:
	var hold: Dictionary = grips.get(pose, {})
	if not hold:
		return
	for bone: String in hold.bones:
		var q: Array = hold.bones[bone]
		var turn := Quaternion(q[0], q[1], q[2], q[3])
		if open > 0.0:
			turn = turn.slerp(Quaternion.IDENTITY, open * .8)
		if bone.begins_with("f_index") and squeeze > 0.0 and hold.has("pull"):
			var p: Array = hold.pull[bone]
			turn = turn.slerp(Quaternion(p[0], p[1], p[2], p[3]), squeeze)
		if left:
			turn = Quaternion(turn.x, -turn.y, -turn.z, turn.w)
		skeleton.set_bone_pose_rotation(skeleton.find_bone(bone), turn)
	if pose == "Grip" or pose == "Grip_Shaft":
		wrap_handle()
	if pose == "Pistol":
		var thumb := skeleton.find_bone("thumb_01")
		var base := skeleton.get_bone_global_pose(thumb)
		base.origin = -skeleton.position+Vector3(.020,.028,.038)
		skeleton.set_bone_global_pose(thumb,base)
		point_finger(thumb,skeleton.find_bone("thumb_02"),Vector3(-1.,.34,-.64))
		point_finger(skeleton.find_bone("thumb_02"),skeleton.find_bone("thumb_03"),Vector3(-.72,.06,-1.))
		# Keep the middle knuckle outside the frame. Only the tip curls inward.
		var first := skeleton.find_bone("f_index_01")
		var joint := skeleton.get_bone_global_pose(first)
		joint.origin = -skeleton.position + Vector3(.023,.026,-.028)
		skeleton.set_bone_global_pose(first,joint)
		point_finger(first, skeleton.find_bone("f_index_02"), Vector3(.12,.12,-1.))
		point_finger(skeleton.find_bone("f_index_02"),skeleton.find_bone("f_index_03"),Vector3(-.25-.19*squeeze,-.03,-1.))
	shown = Vector2(open, squeeze)

# Joint centers in millimeters, relative to the handle axis. The torch
# has a round barrel and the wooden handle narrows toward the blade.
func wrap_handle() -> void:
	var torch := pose == "Grip_Shaft"
	skeleton.position = -mirror(vec(grips[pose].at))-grip.basis.y*(-.009 if torch else .011)
	var chains := [
		[Vector3(32,32,-13), Vector3(14,32,-34), Vector3(-11,32,-32)],
		[Vector3(34,7,-10), Vector3(12,7,-35), Vector3(-15,7,-31)],
		[Vector3(34,-17,-6), Vector3(14,-17,-32), Vector3(-11,-17,-32)],
		[Vector3(31,-38,0), Vector3(18,-39,-28), Vector3(-3,-39,-34)],
		[Vector3(30,27,42), Vector3(3,43,33), Vector3(-23,46,15)]
	] if torch else [
		[Vector3(23,30,-12), Vector3(4,30,-30), Vector3(-19,30,-19)],
		[Vector3(24,6,-13), Vector3(1,6,-32), Vector3(-21,6,-15)],
		[Vector3(24,-17,-10), Vector3(3,-17,-32), Vector3(-20,-17,-17)],
		[Vector3(23,-38,-4), Vector3(6,-38,-26), Vector3(-14,-38,-23)],
		[Vector3(26,23,39), Vector3(0,37,29), Vector3(-26,24,8)]
	]
	for finger in 5:
		var first := skeleton.find_bone("thumb_01" if finger==4 else "f_"+FINGERS[finger]+"_01")
		var points: Array = chains[finger]
		for j in 3:
			var id := first+j
			var joint := skeleton.get_bone_global_pose(id)
			var dir := skeleton.get_bone_rest(id+1 if j<2 else id).origin
			var target := Vector3(-.06,0.,1.)
			if j<2: target = points[j+1]-points[j]
			elif finger==4: target = Vector3(.06,-.48,-1.) if torch else Vector3(-.32,-.54,-1.)
			elif finger==3: target = Vector3(-.72,0.,1.)
			elif torch and finger<3: target = Vector3(-.88,0.,1.)
			var axis := grip.basis*mirror(target.normalized())
			joint.origin = grip.basis*mirror(points[j])*.001-skeleton.position
			if not torch: joint.origin += grip.basis.y*.012
			joint.basis = Basis(Quaternion((joint.basis*dir).normalized(),axis))*joint.basis
			skeleton.set_bone_global_pose(id,joint)


func point_finger(a: int,b: int,axis: Vector3) -> void:
	var joint := skeleton.get_bone_global_pose(a)
	var old := skeleton.get_bone_global_pose(b).origin-joint.origin
	joint.basis = Basis(Quaternion(old.normalized(),axis.normalized()))*joint.basis
	skeleton.set_bone_global_pose(a,joint)


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera or not is_visible_in_tree():
		return
	squeeze = move_toward(squeeze, 0.0, delta * 7.0)
	if shown != Vector2(open, squeeze):
		flex()
	# Aim the forearm at an elbow that follows the hand, staying below the frame.
	var wrist := camera.to_local(skeleton.to_global(skeleton.get_bone_global_rest(forearm).origin))
	var elbow := Vector3(wrist.x * .65 + (-.17 if left else .17), -.52, wrist.z * .45 + .02)
	if pose == "Pistol":
		elbow = Vector3(wrist.x+.18,-.34,.075)
	elif pose == "Support":
		elbow = Vector3(wrist.x-.22,-.38,.04)
	elif pose == "Grip_Shaft":
		elbow = Vector3(wrist.x+(-.24 if left else .24),-.36,-.105)
	elif pose == "Grip":
		elbow = Vector3(.41,-.39,-.07)
	var aim := (skeleton.global_basis.orthonormalized().inverse() * (camera.global_basis * (elbow - wrist))).normalized()
	var bend := Vector3.BACK.angle_to(aim)
	var limit := .99 if pose=="Grip" else (.73 if pose=="Grip_Shaft" else 1.94)
	if bend > limit:
		aim = Vector3.BACK.slerp(aim, limit / bend)
	skeleton.set_bone_pose_rotation(forearm, Quaternion(Vector3.BACK, aim))
	var extension := clampf((elbow-wrist).length()/.43,1.,1.72)
	skeleton.set_bone_pose_scale(forearm,Vector3(1.,1.,extension))


func outside_handle(p: Vector3) -> Vector3:
	var torch := pose == "Grip_Shaft"
	# Both grips are round. The rear grip rings stand proud of the core.
	var radius := .0213 if torch else lerpf(.0165,.0205,1.-smoothstep(-.017,-.009,p.y))
	var r := Vector2(p.x,p.z).length()/radius
	if r>=1. or r<.001: return p
	return Vector3(p.x/r,p.y,p.z/r)


func fit_surface(frame: Transform3D,fit: Callable,soften: bool) -> void:
	var sk := skeleton
	var mesh := sk.get_child(0) as MeshInstance3D
	var skin := mesh.skin
	var transforms: Array[Transform3D] = []
	for i in skin.get_bind_count():
		transforms.append(frame*sk.get_bone_global_pose(skin.get_bind_bone(i))*skin.get_bind_pose(i))
	var result := ArrayMesh.new()
	var a := mesh.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var stride := weights.size()/vertices.size()
	var matrices: Array[Transform3D] = []
	for i in vertices.size():
		var matrix := Transform3D(Basis(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO),Vector3.ZERO)
		for j in stride:
			var idx := stride*i+j
			if weights[idx] == 0.: continue
			var t := transforms[bones[idx]]
			matrix.basis.x += t.basis.x*weights[idx]
			matrix.basis.y += t.basis.y*weights[idx]
			matrix.basis.z += t.basis.z*weights[idx]
			matrix.origin += t.origin*weights[idx]
		matrices.append(matrix)
		vertices[i] = matrix*vertices[i]
	if soften:
		# Relax the fine raised glove folds only on the hand surface.
		var triangles: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for step in 7:
			var totals := PackedVector3Array()
			totals.resize(vertices.size())
			var counts := PackedInt32Array()
			counts.resize(vertices.size())
			for j in range(0,triangles.size(),3):
				var center := (vertices[triangles[j]]+vertices[triangles[j+1]]+vertices[triangles[j+2]])/3.
				for k in 3:
					var id := triangles[j+k]
					totals[id] += center
					counts[id] += 1
			for i in vertices.size():
				if counts[i]>0:
					vertices[i] = vertices[i].lerp(totals[i]/counts[i],.78)
	for i in vertices.size():
		vertices[i] = matrices[i].affine_inverse() * (fit.call(vertices[i]) as Vector3)
	a[Mesh.ARRAY_VERTEX] = vertices
	# Smooth the reshaped palm using the original winding of each face.
	var ids: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var sums := PackedVector3Array()
	sums.resize(vertices.size())
	for i in range(0,ids.size(),3):
		var x := ids[i]
		var y := ids[i+1]
		var z := ids[i+2]
		var face := (vertices[z]-vertices[x]).cross(vertices[y]-vertices[x])
		if face.dot(normals[x]+normals[y]+normals[z]) < 0.: face = -face
		sums[x] += face
		sums[y] += face
		sums[z] += face
	for i in sums.size():
		if sums[i].length_squared()>0.: normals[i] = sums[i].normalized()
	a[Mesh.ARRAY_NORMAL] = normals
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},mesh.mesh.surface_get_format(0))
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,mesh.mesh.surface_get_arrays(1),[],{},mesh.mesh.surface_get_format(1))
	mesh.mesh = result


