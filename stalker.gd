extends CharacterBody3D

const Station := preload("res://station.gd")
const VISUALS := ["res://assets/the-watcher.glb", "res://assets/the-crawler.glb"]
const VOICES := ["res://assets/monster-scream.ogg", "res://assets/crawler-scream.ogg"]

var station: Station
var route: Array[Vector2i] = []
var variant := 0
var active := false
var chasing := false
var suspicion := 0.0
var chase_time := 0.0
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
	shape.radius = 0.35
	shape.height = 1.65
	collider.shape = shape
	collider.position.y = 0.84
	add_child(collider)
	add_child(shell)
	var mesh_scene := load(VISUALS[variant]) as PackedScene
	if mesh_scene:
		var model := mesh_scene.instantiate() as Node3D
		shell.add_child(model)
		animation = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if animation:
			for clip in [&"walk", &"run"]:
				if animation.has_animation(clip):
					animation.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
			if animation.has_animation("walk"):
				animation.play("walk")
	waypoint = station.cell_at(position)
	voice.stream = load(VOICES[variant])
	voice.position.y = 1.35
	voice.unit_size = 8.0
	voice.max_distance = 31.0
	voice.volume_db = -6.0
	add_child(voice)


func hunt(player: CharacterBody3D, delta: float) -> void:
	if not active:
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


func scream(pitch: float) -> void:
	if voice.stream:
		voice.pitch_scale = pitch
		voice.play()


func sees(target: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(position + Vector3.UP * 1.03, target + Vector3.UP * 1.03, 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
