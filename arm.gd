extends Node3D

# A real, rigged arm in a glove and a knitted sleeve. The node's origin sits in
# the closed fist, and `grip` has its Y axis running through it toward the thumb.
const Station := preload("res://station.gd")
const DIR := "res://assets/real/arm/"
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
	mesh.set_surface_override_material(0, cloth("glove", Color("#959386"), 11.0, .93, .53))
	mesh.set_surface_override_material(1, cloth("rib", Color("#69635a"), 1.0, 1.6, .7, true))
	add_child(grip)
	var hold: Dictionary = grips.get(pose, {})
	if hold:
		skeleton.position = -mirror(vec(hold.at))
		grip.basis = Basis.from_euler(vec(hold.turn) * (Vector3(1, -1, -1) if left else Vector3.ONE))
	flex()


func mirror(point: Vector3) -> Vector3:
	return Vector3(-point.x, point.y, point.z) if left else point


func cloth(kind: String, tint: Color, tiles: float, depth: float, flatten: float, along := false) -> ShaderMaterial:
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://assets/real/arm/cloth.gdshader")
	for map in ["diff", "nor", "rough"]:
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
	if pose == "Pistol":
		# Keep the middle knuckle outside the frame. Only the tip curls inward.
		var first := skeleton.find_bone("f_index_01")
		var joint := skeleton.get_bone_global_pose(first)
		joint.origin = -skeleton.position + Vector3(.027,.027,-.036)
		skeleton.set_bone_global_pose(first,joint)
		point_finger(first, skeleton.find_bone("f_index_02"), Vector3(.08,-.05,-1.))
		point_finger(skeleton.find_bone("f_index_02"),skeleton.find_bone("f_index_03"),Vector3(-.11-.12*squeeze,.03,-1.))
	shown = Vector2(open, squeeze)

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
	var wrist := camera.to_local(skeleton.global_position)
	var elbow := Vector3(wrist.x * .65 + (-.17 if left else .17), -.52, wrist.z * .45 + .02)
	var aim := (skeleton.global_basis.orthonormalized().inverse() * (camera.global_basis * (elbow - wrist))).normalized()
	var bend := Vector3.BACK.angle_to(aim)
	if bend > 1.49:
		aim = Vector3.BACK.slerp(aim, 1.49 / bend)
	skeleton.set_bone_pose_rotation(forearm, Quaternion(Vector3.BACK, aim))
	var extension := clampf((elbow-wrist).length()/.42,1.,1.35)
	skeleton.set_bone_pose_scale(forearm,Vector3(1.,1.,extension))
