extends Node3D

# Shared first-person player and F1 preview.
static var sound_set := 0
const SFX := ["eject","drop","seat","slide","case","empty","draw","holster","shot1","shot2","shot3"]
const DB := [-10,-12,-8,-9,-17,-10,-15,-16,-7,-7,-8]
const Effects := preload("res://pistol_fx.gd")
var fx: Effects
const AIM_DIP := .08
var sights := 0.
var sight_pose: Transform3D
var sight_target := Transform3D(Basis(Vector3.RIGHT,-AIM_DIP),Vector3.ZERO)*Transform3D(Basis(Vector3.UP,PI),Vector3(0,-.054,-.41))
var bind_body: Transform3D
var last_frame: Transform3D
var casings: Array[float] = []

const NAMES := ["Cransh full","Cransh quick","Idle","Walk","Fire"]
const CLIPS := ["Reload_full","Reload_easy","Idle","Walk","Fire"]
const Hand := preload("res://cransh_hand.gd")
var source: Skeleton3D
var body_id: int
var mag_id: int
var seated: Transform3D
var axis: Vector3
var arms: Array[Hand] = []
# First-person placement in camera space. Keep the entire skeleton together.
const POSES := ["A   Low right", "B   Low center", "C   Relaxed", "D   Original"]
const ANCHORS := [Vector3(.191,-.178,-.504), Vector3(.085,-.177,-.51), Vector3(.149,-.213,-.508)]
const TURN := [Vector3(.049,.135,0), Vector3(.033,.035,0), Vector3(-.052,.08,0)]
var pose := 2 # C, relaxed

static func placement(index: int, amount := 1.0) -> Transform3D:
	var original := Transform3D(Basis(Vector3.UP,PI),Vector3(.012,-.115,-.106))
	if index == 3:
		return original
	# Body bind transform measured at frame zero of Cransh Idle.
	var grip := Vector3(.057192,-.027054,-.511266)
	var base := Basis(Vector3(-.966674,-.241089,.086123),Vector3(-.239557,.970482,.027863),Vector3(-.090299,.006303,-.995895)).orthonormalized()
	var upright := Basis.from_euler(TURN[index])*Basis(Vector3.UP,PI)
	var correction := Basis.IDENTITY.slerp(upright*base.inverse(),amount)
	return Transform3D(correction,grip.lerp(ANCHORS[index],amount)-correction*grip)*original

var actor: Node3D
var player: AnimationPlayer
var which := -1
var elapsed := 0.
var length := 0.
var fired := 0
var events := []
var sources: Array[AudioStreamPlayer] = []
var previous_visible := true
var equipment: Node3D

func build() -> void:
	actor = (load("res://assets/cransh/scene.gltf") as PackedScene).instantiate()
	add_child(actor)
	source = actor.find_children("*","Skeleton3D",true,false)[0]
	body_id = source.find_bone("PBody_058")
	mag_id = source.find_bone("Pmag_061")
	player = actor.find_children("*","AnimationPlayer",true,false)[0]
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for mesh: MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
		if mesh.name == "Object_9":
			mesh.hide()
			continue
		preload("res://station.gd").handheld(mesh)
		mesh.extra_cull_margin = 3
		for i in mesh.mesh.get_surface_count():
			var original := mesh.get_active_material(i) as BaseMaterial3D
			if original:
				var mat := original.duplicate() as BaseMaterial3D
				mat.use_fov_override = true
				mat.fov_override = 77.
				mat.use_z_clip_scale = true
				mat.z_clip_scale = .35
				mesh.set_surface_override_material(i,mat)
	for left in [true,false]:
		arms.append(Hand.new(actor,source,left))
	var part := actor.find_child("Object_91",true,false) as MeshInstance3D
	bind_body = part.skin.get_bind_pose(body_id)
	fx = Effects.new()
	add_child(fx)
	for sound in SFX:
		var s := AudioStreamPlayer.new()
		s.stream = load("res://assets/cransh/sfx/"+sound+".wav")
		s.volume_db = DB[sources.size()]
		s.max_polyphony = 5
		add_child(s)
		sources.append(s)
	player.play("Armature|FPS_Pistol_Idle")
	player.advance(0)
	var idle := actor.global_transform.affine_inverse()*source.global_transform*source.get_bone_global_pose(body_id)*bind_body
	var to_actor := actor.global_transform.affine_inverse()*source.global_transform
	arms[1].follow(source,to_actor,placement(2).affine_inverse(),idle)
	arms[1].fit_grip(idle)
	sight_pose = sight_target*idle.affine_inverse()


func cue(id: int) -> void:
	sources[id].play()


func start(index: int, gear: Node3D) -> void:
	equipment = gear
	previous_visible = gear.visible
	gear.hide()
	play_clip(index)


func play_clip(index: int, blend := 0.) -> void:
	which = index
	if not actor:
		build()
	actor.show()
	var key: String = "Armature|FPS_Pistol_"+CLIPS[index]
	length = player.get_animation(key).length
	events = []
	match index:
		0: events = [[.09,0],[.64,1],[.986,2],[1.235,3]]
		1: events = [[.09,0],[.64,1],[.986,2]]
	player.play(key,blend)
	player.advance(0)
	if which in [0,1]:
		seated = source.get_bone_global_pose(body_id).affine_inverse()*source.get_bone_global_pose(mag_id)
		# The mesh slopes forward from its base in magazine-local space.
		axis = seated.basis*Vector3(0,1,.18).normalized()
	elapsed = 0.
	fired = 0
	align_hands()
	if index == 4:
		cue(8+sound_set)
		fx.ignite(last_frame)
		casings.append(.53)


# Retain the source reach and release. Align the new magazine below
# the grip before moving it along the well, in the moving pistol frame.
func guide_magazine() -> Transform3D:
	if which not in [0,1] or elapsed <= .71 or elapsed >= 1.15:
		return Transform3D.IDENTITY
	var original := source.get_bone_global_pose(mag_id)
	var goal := seated
	var depth := .166*(1.-smoothstep(.90,1.055,elapsed))
	goal.origin -= axis*depth
	var weight := smoothstep(.71,.895,elapsed)*(1.-smoothstep(1.10,1.15,elapsed))
	var guided := original.interpolate_with(source.get_bone_global_pose(body_id)*goal,weight)
	source.set_bone_global_pose(mag_id,guided)
	return guided*original.affine_inverse()


func align_hands() -> void:
	var to_actor := actor.global_transform.affine_inverse()*source.global_transform
	var body := to_actor*source.get_bone_global_pose(body_id)*bind_body
	# Cancel idle drift at the sights while preserving authored firing recoil.
	var aimed := sight_target*body.affine_inverse() if which in [2,3] else sight_pose
	actor.transform = placement(pose).interpolate_with(aimed,sights)
	if which in [0,1] and pose != 3:
		var phase := elapsed/length
		var lift := smoothstep(.015,.26,phase)-smoothstep(.72,.99,phase)
		actor.position += Vector3(-.038,.106,0)*lift
	last_frame = actor.transform*body
	var correction := guide_magazine()
	for hand in arms:
		var frame := to_actor*correction if hand.arm.left else to_actor
		hand.follow(source,frame,actor.transform.affine_inverse(),body)


func tick(delta: float) -> bool:
	elapsed += delta
	for i in range(casings.size()-1,-1,-1):
		casings[i] -= delta
		if casings[i]<=0:
			cue(4)
			casings.remove_at(i)
	player.advance(delta)
	align_hands()
	fx.update_effect(last_frame,delta)
	while fired < events.size() and elapsed >= events[fired][0]:
		sources[events[fired][1]].play()
		fired += 1
	return elapsed >= length+.45

# The hand lens is fixed while the world camera zooms. Match the ray
# to the lowered sight line in screen space as the zoom settles.
func aim_direction(camera: Camera3D) -> Vector3:
	var dip := tan(AIM_DIP)*tan(deg_to_rad(camera.fov)*.5)/tan(deg_to_rad(77.)*.5)
	return (camera.global_basis*Vector3(0,-dip*sights,-1)).normalized()


func locomotion(moving: bool) -> void:
	var target := 3 if moving and sights<.1 else 2
	if which == 4 and elapsed < length:
		return
	if which != target:
		play_clip(target,.12 if which in [2,3] else 0.)
	elif elapsed>=length:
		play_clip(target)


func finish() -> void:
	fx.age = 2.
	fx.update_effect(last_frame,0.)
	casings.clear()
	player.stop()
	actor.hide()
	equipment.visible = previous_visible
	for s in sources: s.stop()
	which = -1

