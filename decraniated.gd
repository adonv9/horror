extends "res://stalker.gd"

# Mixamo Zombie Attack (swipe) reaches the centre at source frame 33.
const SWIPE_TIME := 32.0 / 30.0
const RUN_SPEED := 2.476 / (25. / 30.)
var home: Vector3
var patrol_axis: Vector3
var swiping := false
var struck := false
var foot_travel := 0.
var boot := 0
const SOLES := [preload("res://assets/sole10.ogg"),preload("res://assets/sole11.ogg")]

func _ready() -> void:
	active = true
	health = 5
	home = position
	patrol_axis = basis.z
	collision_layer = 0
	collision_mask = 1
	floor_snap_length = .32
	var body := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.65
	capsule.radius = .29
	body.shape = capsule
	body.position.y = .825
	add_child(body)
	add_child(shell)
	var model := preload("res://decran.scn").instantiate()
	shell.add_child(model)
	model.scale = Vector3.ONE * 100.
	animation = model.get_node("AnimationPlayer")
	animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	animation.play("Walk")
	animation.advance(0.)
	for source in [voice,contact,impact,callout]:
		add_child(source)
		source.position.y = 1.24
		source.max_distance = 15.
	voice.volume_db = -10.
	contact.volume_db = -8.
	contact.unit_size = 3.2
	contact.position.y = .12
	impact.stream = HURT[0]

func hunt(player: CharacterBody3D, delta: float) -> void:
	if slain: return
	var offset := player.position - position
	var distance := offset.length()
	var seen: bool = not player.concealed and distance < (20. if chasing else 14.) and sees(player.position)
	chasing = seen
	offset.y = 0.
	murmur -= delta
	if murmur <= 0. and seen and not voice.playing:
		murmur = 5.
		voice.stream = WHISPERS[0]
		voice.play()
	if not swiping and seen and distance < 1.22:
		swiping = true
		struck = false
		rotation.y = atan2(offset.x,offset.z)
		animation.play("Attack",.12)
	if swiping:
		velocity = Vector3.ZERO
		animation.advance(delta)
		if not struck and animation.current_animation_position >= SWIPE_TIME:
			struck = true
			if seen and distance <= 1.5 and basis.z.dot(offset.normalized()) > .55:
				land_blow(player)
		swiping = animation.is_playing()
		return
	var direction := offset if seen else home + patrol_axis * 3. - position
	direction.y = 0.
	if not seen and direction.length() < .25:
		patrol_axis *= -1.
	direction = direction.normalized()
	rotation.y = lerp_angle(rotation.y,atan2(direction.x,direction.z),minf(1.,delta*9.))
	var clip := "Run" if seen else "Walk"
	if animation.current_animation != clip:
		animation.play(clip,.15)
	animation.advance(delta)
	velocity = basis.z * (RUN_SPEED if seen else .68)
	velocity.y = -1.
	move_and_slide()
	if is_on_floor():
		var moved := get_position_delta()
		foot_travel += Vector2(moved.x,moved.z).length()
		var spacing := .98 if seen else .58
		if foot_travel>=spacing:
			foot_travel-=spacing
			boot=1-boot
			contact.stream=SOLES[boot]
			contact.pitch_scale=.82 if seen else .72
			contact.play()
	if not seen and is_on_wall():
		patrol_axis *= -1.
		home = position

func hit_point() -> Vector3:
	return position+Vector3.UP*1.14

func take_damage(amount: int) -> void:
	if slain: return
	health -= amount
	impact.play()
	if health <= 0:
		slain = true
		contact.stop()
		voice.stop()
		active = false
		chasing = false
		swiping = false
		velocity = Vector3.ZERO
		# Match the floor under the body, including the bridge ramps.
		if is_on_floor():
			var up := basis.inverse() * get_floor_normal()
			shell.basis = Basis(Quaternion(Vector3.UP,up))
		collision_mask = 0
		voice.stop()
		contact.stop()
		animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
		animation.play("Death",.12)

