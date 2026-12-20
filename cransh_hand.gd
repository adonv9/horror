extends RefCounted

# Map the authored wrist and five finger chains to our mirrored player arm.
const Arm := preload("res://arm.gd")
const SCALE := 1.24
var arm: Arm
var wrist: int
var fingers: Array[int] = []
var joints: Array[int] = []
var side: float

func _init(actor: Node3D, source: Skeleton3D, left: bool) -> void:
	side = -1. if left else 1.
	wrist = source.find_bone("Hand_L_016" if left else "Hand_R_038")
	arm = Arm.new(left, "Retarget")
	actor.add_child(arm)
	arm.set_process(false)
	var mesh := arm.skeleton.get_child(0) as MeshInstance3D
	for i in 2:
		mesh.get_surface_override_material(i).set_shader_parameter("lens",77.)
	# Four finger chains have a palm helper before the first knuckle.
	for helper in source.get_bone_children(wrist):
		fingers.append(source.get_bone_children(helper)[0] if fingers.size()<4 else helper)
	for prefix in ["f_index","f_middle","f_ring","f_pinky","thumb"]:
		joints.append(arm.skeleton.find_bone(prefix+"_01"))


func follow(source: Skeleton3D, to_actor: Transform3D, camera_to_actor: Transform3D, gun: Transform3D) -> void:
	var sk := arm.skeleton
	var points := PackedVector3Array()
	for finger in fingers:
		for i in 4:
			points.append(to_actor*source.get_bone_global_pose(finger+i).origin)
	# Locate the shorter game palm from the knuckles instead of stretching
	# the fingers to compensate for the different wrist pivot.
	var back := (to_actor*source.get_bone_global_pose(wrist).origin-points[4]).normalized()
	var across := (points[0]-points[12]).normalized()
	var x := across.cross(back).normalized()
	var palm := Basis(x,back.cross(x),back)
	# Seat the heel behind the grip and cup the outer palm around its side.
	# Keep the fingertip targets in the original rig's space.
	var heel := points[4]+back*.126
	if not arm.left:
		# Keep the wrist behind the backstrap through all reload rotations.
		heel = gun*Vector3(.007,-.058,-.15)
	arm.transform = Transform3D(palm.scaled(Vector3.ONE*SCALE),heel)
	if not arm.left:
		for i in 4:
			var bone := sk.find_bone("palm_"+Arm.FINGERS[i])
			var rest := sk.get_bone_rest(bone).origin
			# Pull the ring and pinky pads around the outside of the grip.
			var offset := arm.transform.basis.inverse()*gun.basis.x*float([0.,0.,-.009,-.024][i])
			sk.set_bone_pose_position(bone,rest+offset+Vector3(.003-i*.005,-.001*i,.004+i*.002))
		# Seat the thumb pad against the side of the frame below the slide.
		points[16] = gun*Vector3(.020,-.039,-.104)
		points[17] = gun*Vector3(.033,-.021,-.078)
		points[18] = gun*Vector3(.032,-.013,-.043)
		points[19] = gun*Vector3(.026,-.013,-.011)
	var inv := arm.transform.affine_inverse()
	for f in 5:
		var turn := Basis.IDENTITY
		for i in 3:
			var id := joints[f]+i
			var index := f*4+i
			var local := inv*points[index]
			var axis := (inv*points[index+1]-local).normalized()
			var rest := sk.get_bone_global_rest(id).origin
			var dir := sk.get_bone_global_rest(id+1).origin-rest if i<2 else rest-sk.get_bone_global_rest(id-1).origin
			turn = Basis(Quaternion((turn*dir).normalized(),axis))*turn
			sk.set_bone_global_pose(id,Transform3D(turn,local))
	# Keep the sleeve running down and behind the camera even when the
	# support hand comes up close. It shares the player's wrist binding.
	var elbow := camera_to_actor*Vector3(side*.29,-.48,.10)
	var aim := (inv*elbow).normalized()
	sk.set_bone_pose_rotation(arm.forearm,Quaternion(Vector3.BACK,aim))


# Fit the right palm once in the neutral grip. Bake the small displacement
# back through the weighted skin transform so the mesh stays rigged.
func fit_grip(gun: Transform3D) -> void:
	arm.fit_surface(gun.affine_inverse()*arm.transform,outside_grip,false)


static func outside_grip(p: Vector3) -> Vector3:
	# Rounded backstrap slopes toward the magazine base.
	if p.y > .012 or p.y < -.125 or absf(p.x)>.027: return p
	var slope := clampf(-p.y,0.,.11)*.29
	var center := -.031-slope
	var lower := smoothstep(.042,.083,-p.y)
	var width := .021+.004*lower
	var radius := .035+.006*lower
	var u := p.x/width
	var v := (p.z-center)/radius
	var r := pow(pow(absf(u),4.)+pow(absf(v),4.),.25)
	if r>=1.: return p
	# Bias deeply buried palm vertices toward the back instead of pushing
	# neighboring vertices in opposite directions near the grip axis.
	var d := Vector2(u,v)
	if v < .38:
		d.y -= .65*(1.-smoothstep(.0,1.,r))*(1.-smoothstep(.0,.38,v))
	var norm := pow(pow(absf(d.x),4.)+pow(absf(d.y),4.),.25)
	var target := p
	if norm>.001:
		target.x = width*d.x/norm
		target.z = center+radius*d.y/norm
	else:
		target.z = center-radius
	return p.lerp(target,smoothstep(-.125,-.115,p.y)*(1.-smoothstep(-.002,.012,p.y)))

