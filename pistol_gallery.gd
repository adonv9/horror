extends Node3D

# Shared first-person player and F1 preview.
static var sound_set := 0
const SFX := [
	preload("res://reload_eject.res"), preload("res://reload_drop.res"),
	preload("res://reload_seat.res"), preload("res://reload_slide.res"),
	preload("res://brass_drop.res"), preload("res://dry_fire.res"),
	preload("res://assets/cransh/sfx/draw.wav"), preload("res://assets/cransh/sfx/holster.wav"),
	preload("res://assets/cransh/sfx/shot1.wav"), preload("res://assets/cransh/sfx/shot2.wav"),
	preload("res://assets/cransh/sfx/shot3.wav")
]
const DB := [-10,-12,-8,-9,-23,-13,-15,-16,-7,-7,-8]
const Effects := preload("res://pistol_fx.gd")
var fx: Effects
# Match the Cransh sight height at full zoom (54° world vs 77° hand lens).
const AIM_DIP := .0352
var sights := 0.
var last_frame: Transform3D
var casings: Array[float] = []
const NAMES := ["Talon full","Talon quick","Idle","Walk","Fire"]
# Idle and walk share the same two-handed grip. Loadout supplies footfall motion.
const CLIPS := ["Full","Quick","Idle","Idle","Fire"]
const CHECK_TIME := 1.02
var checking := false
const POSES := ["A   Low right","B   Low center","C   Relaxed","D   Original"]
var pose := 2
var gun: Node3D
var magazine: Node3D

static func placement(index: int) -> Transform3D:
	var offsets := [Vector3(.20,-.26,-.46),Vector3(.065,-.24,-.50),Vector3(.155,-.22,-.47),Vector3(0,-.16,-.48)]
	var angles := [Vector3(.05,.18,0),Vector3(.04,.06,0),Vector3(.045,.15,0),Vector3.ZERO]
	return Transform3D(Basis.from_euler(angles[index])*Basis(Vector3.UP,PI), offsets[index])

var actor: Node3D
var sleeves: Skeleton3D
var shoulder: int
var elbow: int
var saved_arm: Transform3D
var saved_elbow: Transform3D
var sleeve_adjusted := false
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
	actor = preload("res://talon.scn").instantiate()
	add_child(actor)
	sleeves = actor.get_node("Armature/Skeleton3D")
	shoulder = sleeves.find_bone("R_arm")
	elbow = sleeves.find_bone("R_elbow")
	gun = actor.get_node("Talon")
	magazine = gun.get_node("clip")
	player = actor.get_node("AnimationPlayer")
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for mesh: MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
		preload("res://station.gd").handheld(mesh)
		mesh.extra_cull_margin = 3
		for i in mesh.mesh.get_surface_count():
			var mat := mesh.get_active_material(i).duplicate() as BaseMaterial3D
			mat.use_z_clip_scale = true
			mat.z_clip_scale = .35
			mesh.set_surface_override_material(i,mat)
	fx = Effects.new()
	add_child(fx)
	for sound in SFX:
		var s := AudioStreamPlayer.new()
		s.stream = sound
		s.volume_db = DB[sources.size()]
		s.max_polyphony = 5
		add_child(s)
		sources.append(s)


func cue(id: int) -> void:
	sources[id].play()


func start(index: int, gear: Node3D) -> void:
	equipment = gear
	previous_visible = gear.visible
	gear.hide()
	play_clip(index)


func play_clip(index: int) -> void:
	which = index
	if not actor:
		build()
	actor.show()
	checking = false
	length = player.get_animation(CLIPS[index]).length
	events = []
	match index:
		0: events = [[.38,0],[.65,1],[1.16,2],[1.78,3]]
		1: events = [[.39,0],[.66,1],[1.17,2]]
	player.play(CLIPS[index])
	elapsed = 0.
	fired = 0
	align_hands()
	if index == 4:
		cue(8+sound_set)
		fx.ignite(last_frame)
		casings.append(.53)


func inspect() -> void:
	play_clip(1)
	checking = true
	length = CHECK_TIME*2
	events = [[.82,0],[1.22,2]]
	player.play("Inspect")
	align_hands()


func align_hands() -> void:
	if sleeve_adjusted:
		sleeves.set_bone_pose(shoulder,saved_arm)
		sleeves.set_bone_pose(elbow,saved_elbow)
		sleeve_adjusted = false
	var phase := clampf(elapsed/length,0.,1.)
	if which not in [2,3] or elapsed == 0.:
		player.seek(minf(phase,1.-phase)*length if checking else phase*length,true)
	var hip := placement(pose)
	if which in [0,1]:
		hip.origin += Vector3(-.055,.084,0)*smoothstep(0.,.26,phase)*(1.-smoothstep(.75,1.,phase))
	var aimed := Transform3D(Basis(Vector3.RIGHT,-AIM_DIP),Vector3.ZERO)*Transform3D(Basis(Vector3.UP,PI),Vector3(0,-.102,-.55))
	actor.transform = hip.interpolate_with(aimed,sights)
	if sights > 0.:
		# Swing only the upper sleeve down behind the camera. Preserve the
		# animated elbow transform so the wrist, grip and sights stay fixed.
		saved_arm = sleeves.get_bone_pose(shoulder)
		saved_elbow = sleeves.get_bone_pose(elbow)
		sleeve_adjusted = true
		var joint := sleeves.get_bone_global_pose(elbow)
		var upper := sleeves.get_bone_global_pose(shoulder)
		var axis := sleeves.transform.basis.orthonormalized().inverse()*Vector3.RIGHT
		var rotation := Basis(axis,-.56*sights)
		upper.origin = joint.origin+rotation*(upper.origin-joint.origin)
		upper.basis = rotation*upper.basis
		sleeves.set_bone_global_pose(shoulder,upper)
		sleeves.set_bone_global_pose(elbow,joint)
	# Convert the animated gun root from centimetres and local Y-forward.
	last_frame = actor.transform*gun.transform.orthonormalized()*Transform3D(Basis(Vector3.RIGHT,-PI/2),Vector3.ZERO)

func tick(delta: float) -> bool:
	elapsed += delta
	for i in range(casings.size()-1,-1,-1):
		casings[i] -= delta
		if casings[i]<=0:
			cue(4)
			casings.remove_at(i)
	align_hands()
	fx.update_effect(last_frame,delta)
	while fired < events.size() and elapsed >= events[fired][0]:
		sources[events[fired][1]].play()
		fired += 1
	return elapsed >= length+.45

# The sights use the same projection as the world.
func aim_direction(camera: Camera3D) -> Vector3:
	var dip := tan(AIM_DIP)
	return (camera.global_basis*Vector3(0,-dip*sights,-1)).normalized()


func locomotion(moving: bool) -> void:
	var target := 3 if moving and sights<.1 else 2
	if which == 4 and elapsed < length:
		return
	if which != target:
		play_clip(target)
	elif elapsed>=length:
		elapsed = 0.


func finish() -> void:
	fx.age = 2.
	fx.update_effect(last_frame,0.)
	casings.clear()
	player.stop()
	actor.hide()
	equipment.visible = previous_visible
	for s in sources: s.stop()
	which = -1

