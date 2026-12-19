extends RefCounted
# A still doll for scenes where she is seen but does not hunt.
const Stalker := preload("res://stalker.gd")

static func make(clip := "walk", moment := 0.0) -> Node3D:
	var model := (load(Stalker.VISUALS[Stalker.CEILING_ZOMBIE]) as PackedScene).instantiate() as Node3D
	Stalker.stain_doll(model)
	pose(model, clip, moment)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.extra_cull_margin = 2.0
	return model


static func pose(model: Node3D, clip: String, moment: float) -> void:
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player and player.has_animation(clip):
		player.play(clip)
		player.seek(moment, true)
		player.pause()


static func skeleton(model: Node3D) -> Skeleton3D:
	if not model.has_meta("rig"):
		model.set_meta("rig", model.find_child("*Skeleton*", true, false))
	return model.get_meta("rig")


# The skeleton's place within the model, whatever sits between them.
static func inside(model: Node3D) -> Transform3D:
	var place := Transform3D.IDENTITY
	var node: Node = skeleton(model)
	while node != model:
		place = (node as Node3D).transform * place
		node = node.get_parent()
	return place


# Point one bone at its child along a direction in the model's own frame.
static func aim(model: Node3D, bone: String, child: String, direction: Vector3) -> void:
	var rig := skeleton(model)
	var id := rig.find_bone(bone)
	var spot := rig.get_bone_global_pose(id)
	var now := (rig.get_bone_global_pose(rig.find_bone(child)).origin - spot.origin).normalized()
	var wanted := (inside(model).basis.orthonormalized().inverse() * direction).normalized()
	spot.basis = Basis(Quaternion(now, wanted)) * spot.basis
	rig.set_bone_global_pose(id, spot)


# Fold her onto a seat of this height. Call once, before placing her.
static func sit(model: Node3D, seat: float) -> void:
	for side in [["LeftUpLeg", "LeftLeg", "joint7", "joint14", "LeftForeArm", "joint12", 1.0], ["RightUpLeg", "RightLeg", "joint7_2", "joint14_2", "RightForeArm", "joint12_2", -1.0]]:
		var s: float = side[6]
		aim(model, side[0], side[1], Vector3(s * .16, -.06, 1))
		aim(model, side[1], side[2], Vector3(0, -1, .06))
		aim(model, side[3], side[4], Vector3(s * .26, -.95, .10))
		aim(model, side[4], side[5], Vector3(s * -.22, -.42, .86))
	var rig := skeleton(model)
	var hips := inside(model) * rig.get_bone_global_pose(rig.find_bone("Hips")).origin
	model.position.y = seat + .07 - hips.y


# Both arms out towards you.
static func reach(model: Node3D) -> void:
	for side in [["joint14", "LeftForeArm", "joint12", 1.0], ["joint14_2", "RightForeArm", "joint12_2", -1.0]]:
		var s: float = side[3]
		aim(model, side[0], side[1], Vector3(s * .32, .05, 1))
		aim(model, side[1], side[2], Vector3(s * -.10, .22, 1))


# Turn her head. Yaw is towards her left and pitch is down.
static func look(model: Node3D, yaw: float, pitch: float) -> void:
	var rig := skeleton(model)
	var neck := rig.find_bone("Neck")
	if not model.has_meta("neck"):
		model.set_meta("neck", rig.get_bone_global_pose(neck))
	var spot: Transform3D = model.get_meta("neck")
	var frame := inside(model).basis.orthonormalized()
	spot.basis = frame.inverse() * Basis.from_euler(Vector3(pitch, yaw, 0)) * frame * spot.basis
	rig.set_bone_global_pose(neck, spot)
	model.set_meta("gaze", Vector2(yaw, pitch))
