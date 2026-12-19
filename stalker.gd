extends CharacterBody3D

const Station := preload("res://station.gd")
const VISUALS := [
	"res://assets/the-watcher.glb", "res://assets/the-crawler.glb", "res://assets/ceiling-zombie.glb"
]
const VOICES := [
	"res://assets/monster-scream.ogg", "res://assets/crawler-scream.ogg", "res://assets/ceiling-scream.ogg"
]
const CEILING_ZOMBIE := 2
const CEILING_POSE := Vector3(0, 2.80, -0.46)
const CRAWL_SPEED := 1.65
const CRAWL_CHASE_START := 2.45
const CRAWL_CHASE_MAX := 4.85
const CHASE_ACCELERATION := 0.45

var station: Station
var route: Array[Vector2i] = []
var variant := 0
var active := false
var chasing := false
var suspicion := 0.0
var health := 3
var slain := false
var stagger := 0.0
var drop_elapsed := -1.0
var chase_time := 0.0
var chase_elapsed := 0.0
var scream_delay := 0.0
var attack_delay := 0.0
var patrol_index := 0
var last_known := Vector2i.ZERO
var waypoint := Vector2i.ZERO
var phase := 0.0
var shell := Node3D.new()
var animation: AnimationPlayer
var voice := AudioStreamPlayer3D.new()


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.30 if variant == CEILING_ZOMBIE else 0.35
	shape.height = 1.06 if variant == CEILING_ZOMBIE else 1.65
	collider.shape = shape
	collider.position.y = shape.height * 0.5 + 0.015
	add_child(collider)
	add_child(shell)
	var mesh_scene := load(VISUALS[variant]) as PackedScene
	if mesh_scene:
		var model := mesh_scene.instantiate() as Node3D
		shell.add_child(model)
		if variant == CEILING_ZOMBIE:
			use_vertex_colors(model)
		animation = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if animation:
			for clip in [&"walk", &"run", &"crawl"]:
				if animation.has_animation(clip):
					animation.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
			var initial_clip := "crawl" if variant == CEILING_ZOMBIE else "walk"
			if animation.has_animation(initial_clip):
				animation.play(initial_clip)
	if variant == CEILING_ZOMBIE:
		ceiling_pose()
	waypoint = station.cell_at(position)
	voice.stream = load(VOICES[variant])
	voice.position.y = 1.35
	voice.unit_size = 8.0
	voice.max_distance = 31.0
	voice.volume_db = -6.0
	add_child(voice)


func use_vertex_colors(model: Node3D) -> void:
	for child: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for index in child.mesh.get_surface_count():
			var surface := child.mesh.surface_get_material(index) as StandardMaterial3D
			if surface:
				surface.vertex_color_use_as_albedo = true


func hunt(player: CharacterBody3D, delta: float) -> void:
	if slain:
		return
	if stagger > 0.0:
		stagger = maxf(0.0, stagger - delta)
		return
	if not active:
		if variant == CEILING_ZOMBIE:
			patrol_ceiling(player, delta)
		return
	var current := station.cell_at(position)
	var target := station.cell_at(player.position)
	var distance := position.distance_to(player.position)
	var visible_to_monster := distance < 15.0 and sees(player.position)
	var hears_sprint: bool = player.sprinting and distance < 10.0 and (current - target).length() < 3.2
	var was_chasing := chasing
	attack_delay = maxf(0.0, attack_delay - delta)
	scream_delay -= delta
	if visible_to_monster or hears_sprint:
		last_known = target
		if chasing:
			chase_time = 5.2
		else:
			var detects_light: bool = player.torch.visible and visible_to_monster
			suspicion += delta * (2.65 if detects_light or distance < 5.2 else 1.40)
	else:
		suspicion = maxf(0.0, suspicion - delta)
		chase_time = maxf(0.0, chase_time - delta)

	if suspicion >= 1.0:
		chase_time = 5.2
		suspicion = 0.0
	chasing = chase_time > 0.0
	chase_elapsed = chase_elapsed + delta if chasing else 0.0
	if variant == CEILING_ZOMBIE and was_chasing and not chasing:
		active = false
		drop_elapsed = -1.0
		waypoint = current
		ceiling_pose()
		return
	if chasing and (not was_chasing or scream_delay <= 0.0):
		scream(0.88 if variant == 1 else 1.06)
		scream_delay = 4.1 + variant * 0.8

	if position.distance_to(station.at(waypoint)) < 0.20:
		if current == route[patrol_index]:
			patrol_index = (patrol_index + 1) % route.size()
		var destination := last_known if chasing else route[patrol_index]
		waypoint = station.next_cell(current, destination)
	var direction := station.at(waypoint) - position
	if chasing and visible_to_monster and current == target:
		waypoint = current
		direction = player.position - position
	direction.y = 0.0

	var speed := (4.72 + variant * 0.24) if chasing else (1.63 + variant * 0.32)
	if variant == CEILING_ZOMBIE and chasing:
		speed = minf(5.65, 4.05 + chase_elapsed * CHASE_ACCELERATION)
	if direction.length_squared() > 0.027:
		var heading := direction.normalized()
		rotation.y = lerp_angle(rotation.y, atan2(heading.x, heading.z), minf(delta * 12.0, 1.0))
		velocity = heading * minf(speed, direction.length() / delta)
		phase += delta * (15.5 if chasing else 6.7)
	else:
		velocity = Vector3.ZERO
	velocity.y = -4.0
	move_and_slide()
	shell.position.y = absf(sin(phase)) * (0.095 if chasing else 0.042)
	shell.rotation.z = sin(phase * 0.5) * (0.13 if chasing else 0.046)
	shell.rotation.x = (-0.19 if chasing else -0.02) + sin(phase) * 0.047
	if animation:
		var clip := "run" if chasing else "walk"
		if animation.has_animation(clip) and animation.current_animation != clip:
			animation.play(clip, 0.14)
		animation.speed_scale = 1.18 if chasing else 0.82
	if distance < 1.26 and attack_delay <= 0.0 and visible_to_monster:
		attack_delay = 0.95
		player.damage = 1.0
		player.take_hit.emit()
		scream(0.76)


func patrol_ceiling(player: CharacterBody3D, delta: float) -> void:
	if drop_elapsed >= 0.0:
		chase_elapsed += delta
		fall_from_ceiling(delta)
		return

	var player_offset := player.position - position
	var distance := player_offset.length()
	var facing := global_basis.z.dot(player_offset.normalized())
	var in_view := distance < 10.5 and (chasing or facing > 0.35 or distance < 2.25)
	var eye := global_position + Vector3.UP * 2.46 + global_basis.z * 0.35
	var ray := PhysicsRayQueryParameters3D.create(eye, player.camera.global_position, 1)
	var can_see := in_view and get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	var target := station.cell_at(player.position)
	if can_see:
		last_known = target
		chase_time = 5.2
		if not chasing:
			suspicion += delta
			if suspicion >= 0.32:
				suspicion = 0.0
				chasing = true
				voice.position.y = 2.33
				scream(0.94)
	else:
		suspicion = maxf(0.0, suspicion - delta * 2.0)
		chase_time = maxf(0.0, chase_time - delta)
		if chase_time <= 0.0:
			chasing = false
	chase_elapsed = chase_elapsed + delta if chasing else 0.0

	if chasing and can_see and (distance < 1.05 or (chase_elapsed >= 4.5 and distance < 2.15)):
		drop_elapsed = 0.0
		return

	var current := station.cell_at(position)
	if position.distance_to(station.at(waypoint)) < 0.20:
		if current == route[patrol_index]:
			patrol_index = (patrol_index + 1) % route.size()
		var destination := last_known if chasing else route[patrol_index]
		waypoint = station.next_cell(current, destination)
	var direction := station.at(waypoint) - position
	if chasing and can_see and current == target:
		direction = player_offset
	direction.y = 0.0
	var heading := direction.normalized()
	if direction.length_squared() > 0.0004:
		rotation.y = lerp_angle(rotation.y, atan2(heading.x, heading.z), minf(delta * 7.0, 1.0))
	var speed := ceiling_speed()
	velocity = heading * minf(speed, direction.length() / delta)
	velocity.y = -4.0
	move_and_slide()
	var pace := speed / CRAWL_SPEED
	phase += delta * 9.0 * pace
	shell.position.y = CEILING_POSE.y + 0.006 * sin(phase * 2.0)
	shell.rotation.z = sin(phase) * 0.025
	if animation:
		animation.speed_scale = 1.72 * pace


func ceiling_speed() -> float:
	if not chasing:
		return CRAWL_SPEED
	return minf(CRAWL_CHASE_MAX, CRAWL_CHASE_START + chase_elapsed * CHASE_ACCELERATION)


func ceiling_pose() -> void:
	shell.position = CEILING_POSE
	shell.rotation = Vector3(PI * 0.5, 0, 0)
	if animation and animation.has_animation("crawl"):
		animation.play("crawl")
		animation.speed_scale = 1.72


func fall_from_ceiling(delta: float) -> void:
	drop_elapsed += delta
	var progress := clampf(drop_elapsed / 0.44, 0.0, 1.0)
	shell.position = CEILING_POSE.lerp(Vector3.ZERO, progress * progress)
	shell.rotation.x = lerpf(PI * 0.5, 0.0, smoothstep(0.0, 1.0, progress))
	shell.rotation.z = lerpf(0.075, 0.0, progress)
	voice.position.y = lerpf(2.33, 1.35, progress)
	if progress >= 1.0:
		active = true
		chasing = true
		chase_time = 5.2
		scream_delay = 4.8
		attack_delay = 0.45
		waypoint = station.cell_at(position)


func hit_point() -> Vector3:
	if variant == CEILING_ZOMBIE and not active:
		return global_position + Vector3.UP * shell.position.y
	return global_position + Vector3.UP * (0.70 if variant == CEILING_ZOMBIE else 0.92)


func take_damage(amount: int) -> void:
	health -= amount
	stagger = 0.30
	if health > 0:
		return
	slain = true
	active = false
	chasing = false
	voice.stop()
	if animation:
		animation.pause()
	var collapse := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	collapse.tween_property(shell, "position", Vector3.ZERO, 0.36)
	collapse.tween_property(shell, "rotation", Vector3(0.08, 0, 1.55), 0.36)


func scream(pitch: float) -> void:
	if voice.stream:
		voice.pitch_scale = pitch
		voice.play()


func sees(target: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(position + Vector3.UP * 1.03, target + Vector3.UP * 1.03, 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
