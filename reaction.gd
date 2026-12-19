extends SkeletonModifier3D

# Adds claw swings and flinches on top of whatever clip is playing, so they work
# on rigs that ship with nothing but walk and run.
const ARMS := [
	[],
	[["LeftArm","LeftForeArm","LeftHand"],["RightArm","RightForeArm","RightHand"]],
	[["joint14","LeftForeArm","joint12"],["joint14_2","RightForeArm","joint12_2"]],
	[["LeftArm","LeftForeArm","LeftHand"],["RightArm","RightForeArm","RightHand"]],
	[["LeftArm","LeftForeArm","LeftHand"],["RightArm","RightForeArm","RightHand"]],
]
const FLINCH_TIME := .52

var gait := 0.
var dropping := false
var lower := 0.
var legs := []
var hips := -1
var variant := 0
var body: Node3D
var contact_at := .3
var swing := -1.0
var lead := 0
var flinch := -1.0
var flinch_side := 1.0
var arms: Array = []
var spine := -1
var neck := -1
var jaw := -1


func setup(skeleton: Skeleton3D, shell: Node3D, kind: int) -> void:
	variant = kind
	body = shell
	for i in skeleton.get_bone_count():
		var title := skeleton.get_bone_name(i).trim_prefix("mixamorig_").to_lower()
		if title == "spine":
			spine = i
		elif title == "neck":
			neck = i
		elif title == "jaw":
			jaw = i
	for side: Array in ARMS[variant]:
		var chain: Array[int] = []
		for title: String in side:
			var id := skeleton.find_bone(title)
			chain.append(id if id >= 0 else skeleton.find_bone("mixamorig_" + title))
		arms.append(chain)
	if variant == 1:
		hips = skeleton.find_bone("mixamorig_Hips")
		for prefix in ["mixamorig_Left","mixamorig_Right"]:
			var leg := []
			for title in ["UpLeg","Leg","Foot","ToeBase"]:
				leg.append(skeleton.find_bone(prefix+title))
			legs.append(leg)
	skeleton.add_child(self)


func attack(seconds: float) -> void:
	contact_at = seconds
	swing = 0.0
	lead = 1 - lead


func recoil() -> void:
	swing = -1.0
	flinch = 0.0
	flinch_side = -flinch_side


func advance(delta: float) -> void:
	if swing >= 0:
		swing += delta
		if swing > contact_at + .46:
			swing = -1.0
	if flinch >= 0:
		flinch += delta
		if flinch > FLINCH_TIME:
			flinch = -1.0


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if not skeleton or not body:
		return
	if variant == 1:
		crawl(skeleton)
		if dropping:
			return
	elif variant == 4:
		var sway := sin(gait*.31)
		turn(skeleton,spine,Vector3(.12+.026*cos(gait*.62),sway*.17,.095*sway))
		turn(skeleton,neck,Vector3(-.07,-sway*.08,-sway*.06))
		for i in 2:
			var side := 1. if i==0 else -1.
			aim(skeleton, arms[i][0],arms[i][1],Vector3(.18*side,-1.,side*sin(gait*.31-.7)*.7),.68)
			aim(skeleton, arms[i][1],arms[i][2],Vector3(.10*side,-1.,.2+side*sin(gait*.31-1.28)*.55),.66)
	if swing >= 0 and not arms.is_empty():
		claw(skeleton)
	if flinch >= 0:
		# Thrown back at once, then a slower return.
		var jolt := smoothstep(0.0,.07,flinch) * (1.0 - smoothstep(.13,FLINCH_TIME,flinch))
		turn(skeleton, spine, Vector3(-.50,.42*flinch_side,.20*flinch_side) * jolt)
		turn(skeleton, neck, Vector3(-.42,.50*flinch_side,-.28*flinch_side) * jolt)


func crawl(s: Skeleton3D) -> void:
	var beat := gait*.89
	var origin := s.get_bone_global_pose(hips)
	origin.origin = s.to_local(body.to_global(Vector3(.042*sin(beat),.325+.016*cos(2*beat)-.21*lower,-.32)))
	s.set_bone_global_pose(hips,origin)
	turn(s,hips,Vector3(1.30+.24*lower,.07*sin(beat),.075*cos(beat)))
	turn(s,neck,Vector3(-1.07+.8*lower,.08*sin(beat),.13))
	for i in 2:
		var side := 1. if i==0 else -1.
		var reach := side*sin(beat)
		var lift := maxf(0,side*cos(beat))*(1.-lower)
		var leg: Array = legs[i]
		aim(s,leg[0],leg[1],Vector3(side*.53,-.85+lower*.64,.21-.58*reach),1.)
		aim(s,leg[1],leg[2],Vector3(side*.2,.04,-1.),1.)
		aim(s,leg[2],leg[3],Vector3(side*.15,-.19,-1.),1.)
		aim(s,arms[i][0],arms[i][1],Vector3(side*.51,-.82+.6*lower,-.18+.85*reach),1.)
		aim(s,arms[i][1],arms[i][2],Vector3(-.21*side,-.87+.55*lift+.72*lower,.52+.32*reach),1.)

func claw(skeleton: Skeleton3D) -> void:
	var raise := smoothstep(0.0, contact_at*.62, swing)
	var slash := smoothstep(contact_at*.66, contact_at*1.08, swing)
	var weight := raise * (1.0 - smoothstep(contact_at+.14, contact_at+.46, swing))
	var both := variant == 2
	var side := 1.0 if lead == 0 else -1.0
	var twist := 0.0 if both else lerpf(-.42,.50,slash) * -side
	turn(skeleton, spine, Vector3(lerpf(-.22,.36,slash), twist, 0) * weight)
	if jaw >= 0:
		turn(skeleton, jaw, Vector3(.55*weight,0,0))
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		var power := weight if both or i == lead else weight*.30
		var upper := Vector3(s*.55,.72,-.18).normalized().slerp(Vector3(s*(.16 if both else -.10),.02,1).normalized(), slash)
		var lower := Vector3(s*.12,.92,.30).normalized().slerp(Vector3(s*(-.25 if both else -.72),-.22,.80).normalized(), slash)
		aim(skeleton, arms[i][0], arms[i][1], upper, power)
		aim(skeleton, arms[i][1], arms[i][2], lower, power)


# Directions and turns are in the creature's own frame: +Z ahead, +Y up.
func frame(skeleton: Skeleton3D) -> Quaternion:
	return (skeleton.global_basis.orthonormalized().inverse() * body.global_basis.orthonormalized()).get_rotation_quaternion()


func turn(skeleton: Skeleton3D, bone: int, angles: Vector3) -> void:
	if bone < 0:
		return
	var space := frame(skeleton)
	var pose := skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(space * Quaternion.from_euler(angles) * space.inverse()) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)


func aim(skeleton: Skeleton3D, bone: int, child: int, direction: Vector3, weight: float) -> void:
	if bone < 0 or child < 0:
		return
	var pose := skeleton.get_bone_global_pose(bone)
	var now := (skeleton.get_bone_global_pose(child).origin - pose.origin).normalized()
	var wanted := (frame(skeleton) * direction).normalized()
	pose.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(now, wanted), weight)) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)
