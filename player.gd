extends CharacterBody3D

signal take_hit
# How hard the next blow lands.
var blow := 1

const Pocket := preload("res://pocket.gd")
const Loadout := preload("res://loadout.gd")
const FULL_CHARGE := 130.0
const HURT_SOUNDS := [
	preload("res://assets/player-hurt.ogg"), preload("res://assets/player-hurt-2.ogg")
]

var camera := Camera3D.new()
var torch := SpotLight3D.new()
var battery := FULL_CHARGE
var spares := 0
var medkits := 0
var pocket := Pocket.new()
var loadout := Loadout.new()
var stamina := 1.0
var torch_on := true
var concealed := false
var enabled := false
var flying := false
var sprinting := false
var exhausted := false
var flicker_timer := 0.0
var sputter := 1.0
var step_phase := 0.0
var damage := 0.0
var hurt_audio := AudioStreamPlayer.new()
var hurt_index := 0


func _ready() -> void:
	collision_layer = 2
	collision_mask = 13
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.30
	shape.height = 1.72
	collider.shape = shape
	collider.position.y = 0.87
	add_child(collider)
	camera.position.y = 1.57
	camera.fov = 77.0
	camera.near = 0.06
	add_child(camera)
	camera.add_child(torch)
	camera.add_child(pocket)
	loadout.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.add_child(loadout)
	hurt_audio.volume_db = -8.
	add_child(hurt_audio)
	torch.position = Vector3(-.2,-.11,0)
	torch.light_specular = .11
	torch.light_color = Color("#d5e0dc")
	torch.light_cull_mask = 1
	torch.light_energy = 2.45
	torch.spot_range = 17.0
	torch.spot_angle = 33.0
	torch.spot_angle_attenuation = 0.85
	torch.shadow_enabled = true
	torch.shadow_bias = .38
	torch.shadow_normal_bias = 1.0
	floor_snap_length = 0.18


func store_battery() -> bool:
	if spares >= Pocket.SPARE_SLOTS:
		return false
	spares += 1
	return true


func store_medkit() -> bool:
	if medkits >= Pocket.MED_SLOTS:
		return false
	medkits += 1
	return true


func replace_battery() -> void:
	if spares > 0 and battery < FULL_CHARGE - 0.5:
		spares -= 1
		battery = FULL_CHARGE


func play_hurt() -> void:
	hurt_audio.stream = HURT_SOUNDS[hurt_index]
	hurt_index = (hurt_index + 1) % HURT_SOUNDS.size()
	hurt_audio.pitch_scale = randf_range(.94,1.04)
	hurt_audio.play()


func look(relative: Vector2) -> void:
	rotate_y(-relative.x * 0.0024)
	camera.rotation.x = clampf(camera.rotation.x - relative.y * 0.0024, -1.26, 1.26)


func _process(delta: float) -> void:
	if not enabled:
		return
	# Sample both weapons once per rendered frame, independent of physics.
	loadout.advance(delta)
	loadout.carry(delta, self, camera)
	var wide := 80.0 if sprinting else 77.0
	camera.fov = lerpf(camera.fov,lerpf(wide,54.,smoothstep(0.,1.,loadout.aim)),1.-exp(-26.*delta))


func _physics_process(delta: float) -> void:
	if not enabled:
		return
	loadout.visible = not pocket.raised
	var movement := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	).normalized()
	sprinting = movement.length_squared() > 0.0 and loadout.aim < .1 and not exhausted and not pocket.raised and Input.is_physical_key_pressed(KEY_SHIFT)
	stamina = clampf(stamina + (-0.20 if sprinting else 0.24) * delta, 0.0, 1.0)
	if stamina <= 0.0:
		exhausted = true
	elif stamina >= 0.35:
		exhausted = false
	var direction := basis * Vector3(movement.x, 0, movement.y)
	var speed := 6.35 if sprinting else (3.35 if not pocket.raised else 2.15)
	# Keep diagonal starts consistent with forward movement. Brake promptly at clues.
	var planar := Vector2(velocity.x, velocity.z)
	var target := Vector2(direction.x, direction.z) * speed
	var acceleration := 38. if planar.dot(target) <= 0. else 30.
	planar = planar.move_toward(target, acceleration * delta)
	velocity.x = planar.x
	velocity.z = planar.y
	velocity.y = -1.0 if is_on_floor() else maxf(-14.,velocity.y-22.*delta)
	if flying:
		# Test runs only: straight where you look, through anything.
		velocity = Vector3.ZERO
		position += camera.global_basis * Vector3(movement.x, 0, movement.y) * (22.0 if sprinting else 8.0) * delta
		stamina = 1.0
	else:
		# Flat station and street. Never teleport into the top of a low prop.
		velocity.y = minf(velocity.y,0.)
		move_and_slide()
		if position.y < -1.0:
			position.y = 0.

	var horizontal := Vector2(get_real_velocity().x, get_real_velocity().z).length()
	step_phase += horizontal * delta * PI / (2.12 if sprinting else 1.86)
	var bob := -cos(step_phase * TAU / PI) * minf(horizontal*.003,.018)*(1.-loadout.aim)
	camera.position.y = lerpf(camera.position.y, 1.57 + bob, minf(delta * 16.0, 1.0))
	if torch_on:
		battery = maxf(battery - delta, 0.0)
	update_light(delta)
	var kick := pow(damage, 3.0)
	camera.h_offset = kick * .038 * sin(damage*52)
	camera.v_offset = kick * .026 * cos(damage*74)
	camera.rotation.z = kick * .062 * sin(damage*29) + loadout.pulse.y
	camera.v_offset += loadout.pulse.x
	damage = maxf(damage - delta * 0.7, 0.0)


func update_light(delta: float) -> void:
	torch.basis = Basis.looking_at(Vector3(0,0,-4)-torch.position)
	var remaining := clampf(battery/FULL_CHARGE,0,1)
	torch.visible = torch_on and remaining > 0.
	if not torch.visible or remaining >= .10:
		flicker_timer = 0
		sputter = 1
	else:
		flicker_timer -= delta
		if flicker_timer <= 0:
			if sputter < 1:
				sputter = 1
				flicker_timer = randf_range(.15,.55)+remaining*6
			else:
				sputter = randf_range(.06,.32)
				flicker_timer = randf_range(.065,.19)
	torch.light_energy = (.45+2*remaining) * sputter * (1-damage*.52) if torch.visible else 0.
