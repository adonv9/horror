extends CharacterBody3D

signal take_hit

var camera := Camera3D.new()
var torch := SpotLight3D.new()
var battery := 84.0
var stamina := 1.0
var torch_on := true
var map_open := false
var enabled := false
var sprinting := false
var exhausted := false
var step_phase := 0.0
var damage := 0.0


func _ready() -> void:
	collision_layer = 2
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
	torch.position = Vector3(0.13, -0.07, 0)
	torch.light_color = Color("#d5e0dc")
	torch.light_energy = 2.45
	torch.spot_range = 17.0
	torch.spot_angle = 33.0
	torch.spot_angle_attenuation = 0.85
	torch.shadow_enabled = true
	floor_snap_length = 0.18




func look(relative: Vector2) -> void:
	rotate_y(-relative.x * 0.0024)
	camera.rotation.x = clampf(camera.rotation.x - relative.y * 0.0024, -1.26, 1.26)


func _physics_process(delta: float) -> void:
	if not enabled:
		return
	var movement := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	).normalized()
	sprinting = movement.length_squared() > 0.0 and not exhausted and not map_open and Input.is_physical_key_pressed(KEY_SHIFT)
	stamina = clampf(stamina + (-0.20 if sprinting else 0.24) * delta, 0.0, 1.0)
	if stamina <= 0.0:
		exhausted = true
	elif stamina >= 0.35:
		exhausted = false
	var direction := basis * Vector3(movement.x, 0, movement.y)
	var speed := 6.35 if sprinting else (2.15 if map_open else 3.78)
	velocity.x = move_toward(velocity.x, direction.x * speed, 30.0 * delta)
	velocity.z = move_toward(velocity.z, direction.z * speed, 30.0 * delta)
	velocity.y = -4.0
	move_and_slide()

	var horizontal := Vector2(get_real_velocity().x, get_real_velocity().z).length()
	step_phase += horizontal * delta * 4.2
	var bob := sin(step_phase) * minf(horizontal * 0.007, 0.044)
	camera.position.y = lerpf(camera.position.y, 1.57 + bob, minf(delta * 16.0, 1.0))
	camera.fov = lerpf(camera.fov, 82.0 if sprinting else 77.0, delta * 5.0)
	if torch_on:
		battery = maxf(battery - delta, 0.0)
	torch.visible = torch_on and battery > 0.0
	torch.light_energy = 1.38 + 1.07 * clampf(battery / 12.0, 0.0, 1.0)
	damage = maxf(damage - delta * 0.7, 0.0)
