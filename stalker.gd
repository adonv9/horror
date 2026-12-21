extends CharacterBody3D

signal walker_died

const Sound := preload("res://soundtrack.gd")
const HOWLS := [preload("res://assets/howl0.ogg"),preload("res://assets/howl1.ogg"),preload("res://assets/howl2.ogg")]
var street_doll := false
var callout := AudioStreamPlayer3D.new()
const Station := preload("res://station.gd")
const VISUALS := [
	"res://assets/the-watcher.glb", "res://assets/the-crawler.glb", "res://assets/demon-doll.scn",
	"res://assets/the-baby.glb", "res://assets/the-tall-one.glb"
]
const VOICES := [
	"res://assets/roar.ogg", "res://assets/crawler-scream.ogg", "res://assets/shriek1.ogg",
	"res://assets/real/sound/baby-cry.wav", "res://assets/monster-scream.ogg"
]
const CRAWLER := 1
const CEILING_ZOMBIE := 2
const BABY := 3
const TALL := 4
const CEILING_POSE := Vector3(0, 2.80, -0.46)
const CRAWL_SPEED := 1.65
const CRAWL_CHASE_START := 2.45
const CRAWL_CHASE_MAX := 4.85
const CHASE_ACCELERATION := 0.45
const CUE_RANGE := 11.0
const Reaction := preload("res://reaction.gd")
# Seconds from the start of a swing until it lands.
const WINDUP := [.30,.27,.27,.25,.78]
const GIGGLE_RANGE := 13.0
const GRIT := [preload("res://assets/real/sound/grit-1.wav"), preload("res://assets/real/sound/grit-2.wav"), preload("res://assets/real/sound/grit-3.wav")]
const WET := [preload("res://assets/real/sound/wet-1.wav"), preload("res://assets/real/sound/wet-2.wav"), preload("res://assets/real/sound/wet-3.wav")]
const HURT := [preload("res://assets/real/sound/walker-hurt.wav"), preload("res://assets/real/sound/crawler-hurt.wav"), null, preload("res://assets/real/sound/baby-hurt.wav"), preload("res://assets/real/sound/walker-hurt.wav")]
const WHISPERS := [preload("res://assets/hush0.ogg"), preload("res://assets/hush1.ogg"), preload("res://assets/hush2.ogg")]
const LAST_CRY := [preload("res://assets/lastcry0.ogg"), preload("res://assets/lastcry1.ogg"), preload("res://assets/lastcry2.ogg")]
const LUNGE := [preload("res://assets/snap0.ogg"), preload("res://assets/snap1.ogg"), preload("res://assets/snap2.ogg")]
const DOLL_HURT := [preload("res://assets/bite0.ogg"),preload("res://assets/bite1.ogg"),preload("res://assets/bite2.ogg")]
const STRIKE := [preload("res://assets/real/sound/walker-strike.wav"), preload("res://assets/real/sound/crawler-strike.wav"), LUNGE[Sound.DOLL], preload("res://assets/real/sound/baby-strike.wav"), preload("res://assets/real/sound/walker-strike.wav")]
const SHRIEKS := [preload("res://assets/shriek0.ogg"),preload("res://assets/shriek1.ogg"),preload("res://assets/shriek2.ogg")]
# After a knife hit interrupts an enemy, further cuts cannot interrupt it for this long.
const KNIFE_POISE := 4.0
const FULL := [10,7,5,3,15]
# How close each has to be to hit you, and where it stops to swing.
const REACH := [1.26,1.26,1.26,1.10,2.0]
const HALT := [1.14,.96,.96,.80,1.5]


var station: Station
var route: Array[Vector2i] = []
var variant := 0
var active := false
var chasing := false
var suspicion := 0.0
var windup := 0.0
var left_hook := false
var health := 6
var contact := AudioStreamPlayer3D.new()
var impact := AudioStreamPlayer3D.new()
var stride := 0.0
var reaction: Reaction
var murmur := 1.4
var giggle: AudioStreamPlayer3D
var giggle_delay := 4.0
var collapse: Tween
var rig: Skeleton3D
var slain := false
var gait_clip := ""
var last_cycle := -1.0
var recoil_motion: Tween
var stagger := 0.0
var poise := 0.0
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
var breath: AudioStreamPlayer3D
var dust: CPUParticles3D
var breath_delay := 0.0
# The baby: whether it only watches, how long it has been watched, and if it got away.
var shy := false
var stared := 0.0
var bolted := 0.0
var gone := false
var den := Vector2i.ZERO
# The tall one never leaves these cells. Empty means anywhere.
var ground := Callable()


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = [.35,.35,.30,.24,.40][variant]
	shape.height = [1.65,.78,1.06,1.02,2.5][variant]
	collider.shape = shape
	collider.position.y = shape.height * 0.5 + 0.015
	add_child(collider)
	add_child(shell)
	var mesh_scene := load(VISUALS[variant]) as PackedScene
	if mesh_scene:
		var model := mesh_scene.instantiate() as Node3D
		shell.add_child(model)
		if variant == TALL:
			shell.scale = Vector3.ONE*1.35
		for surface in model.find_children("*","MeshInstance3D",true,false):
			# Imported bind-pose bounds miss the running lean and ceiling transitions.
			surface.extra_cull_margin = 2.4
		if variant == CEILING_ZOMBIE:
			stain_doll(model)
		rig = model.find_child("*Skeleton*",true,false) as Skeleton3D
		animation = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if rig:
			reaction = Reaction.new()
			reaction.setup(rig, shell, variant)
		if animation:
			for clip in [&"walk", &"run", &"crawl", &"stare"]:
				if animation.has_animation(clip):
					animation.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
			var initial_clip := "crawl" if variant == CEILING_ZOMBIE else "walk"
			if animation.has_animation(initial_clip):
				animation.play(initial_clip)
	if variant == CEILING_ZOMBIE:
		ceiling_pose()
	waypoint = station.cell_at(position)
	voice.stream = load(VOICES[variant])
	voice.position.y = [1.35,1.35,1.35,.9,2.5][variant]
	health = FULL[variant]
	voice.unit_size = 2.8
	voice.max_db = -7.
	for source in [contact,impact]:
		add_child(source)
		source.unit_size = 2.2
		source.max_db = -5
	contact.max_distance = 8.5 if variant == CEILING_ZOMBIE else 11.0
	contact.stream = GRIT[0] if variant == CEILING_ZOMBIE else WET[0]
	contact.volume_db = -10
	if variant == CEILING_ZOMBIE:
		contact.max_db = -8
		contact.unit_size = 3.1
		impact.max_db = -7
	impact.max_distance = 28
	impact.stream = preload("res://assets/impact.wav")
	voice.max_distance = 30.0 if variant == TALL else 18.0
	voice.volume_db = -3.0 if variant in [0,2] else -6.0
	add_child(voice)
	if variant in [BABY,TALL,0]:
		var huge := variant == TALL
		voice.unit_size = 12. if huge else (8.5 if variant == 0 else 6.)
		voice.max_distance = 66 if huge else (49 if variant == 0 else 31)
		voice.max_db = -6.
		contact.unit_size = 8. if huge else 4.
		contact.volume_db = -8. if huge else -11.
		contact.max_db = -8
		contact.max_distance = 40 if huge else 19
		if variant == 0:
			add_child(callout)
			callout.stream = HOWLS[Sound.WALKER]
			callout.unit_size = 12
			callout.max_distance = 55
			callout.max_db = -8
			callout.position.y = 1.65
	if variant == CEILING_ZOMBIE:
		add_ceiling_dust()
		giggle = AudioStreamPlayer3D.new()
		giggle.stream = WHISPERS[Sound.DOLL]
		giggle.unit_size = 5.0
		giggle.max_distance = 22.0
		giggle.volume_db = -5.0
		add_child(giggle)
	else:
		breath = AudioStreamPlayer3D.new()
		breath.stream = preload("res://assets/creature-breath.ogg")
		breath.position.y = 1.17
		breath.unit_size = 3.8
		breath.max_distance = CUE_RANGE
		breath.max_db = -10.0
		add_child(breath)


func add_ceiling_dust() -> void:
	dust = CPUParticles3D.new()
	dust.emitting = false
	dust.amount = 18
	dust.lifetime = 0.72
	dust.position.y = 2.85
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(0.39, 0.026, 0.47)
	dust.direction = Vector3.DOWN
	dust.gravity = Vector3(0, -2.4, 0)
	dust.spread = 32.0
	dust.initial_velocity_min = 0.09
	dust.initial_velocity_max = 0.24
	dust.scale_amount_min = 0.42
	dust.scale_amount_max = 1.25
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fleck := BoxMesh.new()
	fleck.size = Vector3(0.010, 0.006, 0.009)
	fleck.material = Station.material(Color("#a89d8a"))
	dust.mesh = fleck
	add_child(dust)


# Shoe plants measured on the walker rig. Walk has one stride per loop,
# run has two. Account for wraparound without replaying on clip changes.
func walker_step(distance: float) -> void:
	var clip := animation.current_animation if animation else &""
	if slain or not active or stagger > 0 or clip not in [&"walk",&"run"] or not animation.is_playing():
		gait_clip = ""
		return
	var cycle := animation.current_animation_position / animation.current_animation_length
	var prev := last_cycle
	last_cycle = cycle
	if gait_clip != clip:
		gait_clip = clip
		return
	if distance >= contact.max_distance or Vector2(get_real_velocity().x,get_real_velocity().z).length_squared()<.04:
		return
	var beats := [0.12,0.36,0.62,0.86] if clip==&"run" else [.10,.60]
	for i in beats.size():
		var marker:float = beats[i]
		if (prev<marker and marker<=cycle) or (prev>cycle and (prev<marker or marker<=cycle)):
			var bone := rig.find_bone("foot.R" if i%2==0 else "foot.L")
			contact.position=to_local(rig.to_global(rig.get_bone_global_pose(bone).origin))
			contact.position.y=.075
			contact.pitch_scale=randf_range(.89,1.04) if chasing else randf_range(.8,.92)
			contact.stream=WET.pick_random()
			contact.play()
			return


func update_presence(player: CharacterBody3D, delta: float) -> void:
	var distance := global_position.distance_to(player.global_position)
	if dust:
		contact.volume_db = lerpf(-8.,-16.0,smoothstep(2.4,8.5,distance))
	if variant == TALL and not chasing:
		murmur -= delta
		if murmur <= 0 and not voice.playing:
			scream(.59)
			murmur = randf_range(6.,9.)
	if variant == BABY:
		voice.position.y = .9
		murmur -= delta
		# You hear it crying somewhere before you find it.
		if murmur <= 0 and not chasing and bolted <= 0 and not voice.playing:
			voice.volume_db = 0.
			scream(randf_range(.90,1.0))
			murmur = randf_range(5.5,8.0)
	if active or dust:
		if variant != 0: contact.position.y = 2.56 if dust and not active else .15
		voice.position.y = 2.35 if dust and not active else (.81 if dust else [1.35,1.35,1.35,.9,2.5][variant])
		if variant != 0: stride += Vector2(get_real_velocity().x,get_real_velocity().z).length()*delta
		if variant != 0 and stride > [1.56,1.56,1.04,.62,.95][variant]:
			stride = 0
			if distance < contact.max_distance and stagger <= 0:
				contact.pitch_scale = randf_range(.79,1.08) if dust else (randf_range(1.15,1.45) if variant == BABY else (randf_range(.40,.50) if variant == TALL else randf_range(.61,.82)))
				contact.stream = (GRIT if dust else WET).pick_random()
				contact.play()
	if dust:
		voice.volume_db = lerpf(-6.,-14.,smoothstep(1.7,11.0,distance))
		voice.unit_size = 3.9
		murmur -= delta
		giggle_delay -= delta
		# She only whispers while she is close by and you cannot see her.
		if giggle_delay <= 0 and distance < GIGGLE_RANGE and not chasing and not voice.playing and not seen_by(player):
			giggle.position.y = voice.position.y
			giggle.pitch_scale = randf_range(.93,1.06)
			giggle.play()
			giggle_delay = randf_range(13.0,24.0)
			murmur = maxf(murmur,giggle.stream.get_length()+2.0)
		if murmur <= 0 and distance < 18 and not voice.playing and not giggle.playing:
			scream(randf_range(.82,1.05), WHISPERS.pick_random())
			murmur = randf_range(5.5,9.5)
		dust.emitting = distance < 10.0 and not active and drop_elapsed < 0.0
	elif breath and active:
		breath_delay = maxf(0.0, breath_delay - delta)
		if distance <= CUE_RANGE and breath_delay <= 0.0 and not voice.playing:
			var audible := sees(player.position)
			breath.volume_db = -13.0 if audible else -21.0
			breath.pitch_scale = [randf_range(.74, .86), randf_range(.92, 1.04), 1.0, randf_range(1.5, 1.7), randf_range(.48, .56)][variant]
			breath.play()
			breath_delay = randf_range(1.7, 2.65) if chasing else randf_range(2.4, 3.7)


func pause_presence(paused: bool) -> void:
	if slain and variant==0 and animation:
		animation.active=not paused
	if variant == 0: callout.stream_paused = paused
	contact.stream_paused = paused
	impact.stream_paused = paused
	if giggle:
		giggle.stream_paused = paused
	if collapse and collapse.is_valid():
		if paused:
			collapse.pause()
		else:
			collapse.play()
	if breath:
		breath.stream_paused = paused
	if dust and paused:
		dust.emitting = false


func stop_presence() -> void:
	if variant == 0: callout.stop()
	contact.stop()
	if giggle:
		giggle.stop()
	if breath:
		breath.stop()
	if dust:
		dust.emitting = false


static func stain_doll(model: Node3D) -> void:
	# Preserve the original vertex paint and the dress's cutout shader.
	for part in ["Scraps","Rags"]:
		var fabric := model.find_child(part,true,false) as MeshInstance3D
		if fabric:
			var cloth := fabric.get_active_material(0) as ShaderMaterial
			cloth.set_shader_parameter("tint",Color("#673f34"))
			cloth.set_shader_parameter("stain",Color("#35100e"))
	var skin := model.find_child("Body",true,false) as MeshInstance3D
	if skin:
		var base := skin.get_active_material(0) as StandardMaterial3D
		if base:
			base.vertex_color_use_as_albedo = true
			base.roughness = .87

func hunt(player: CharacterBody3D, delta: float) -> void:
	if slain:
		return
	if not visible or not is_inside_tree():
		return
	if active:
		# Grounded enemies block the player's capsule. Airborne dolls use a floor proxy only.
		collision_layer = 8
		collision_mask = 7
	else:
		collision_layer = 0
		collision_mask = 1
	update_presence(player, delta)
	if reaction:
		reaction.advance(delta)
	poise = maxf(0.0, poise - delta)
	if stagger > 0.0:
		attack_delay = maxf(0.0, attack_delay - delta)
		stagger = maxf(0.0, stagger - delta)
		return
	if not active:
		if variant == CEILING_ZOMBIE:
			patrol_ceiling(player, delta)
		return
	if variant == BABY and shy:
		keep_away(player, delta)
		return
	var current := station.cell_at(position)
	var target := station.cell_at(player.position)
	var distance := position.distance_to(player.position)
	var visible_to_monster: bool = not player.concealed and distance < (26.0 if variant == TALL else 15.0) and sees(player.position)
	var hears_sprint: bool = not player.concealed and player.sprinting and distance < 10.0 and (current - target).length() < 3.2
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
	# She climbs again when she loses you, but only where the ceiling leads on.
	if variant == CEILING_ZOMBIE and not street_doll and not chasing and not station.in_first_room(current):
		active = false
		collision_layer = 0
		collision_mask = 1
		drop_elapsed = -1.0
		waypoint = current
		ceiling_pose()
		return
	if chasing and (not was_chasing or scream_delay <= 0.0):
		voice.volume_db = -3.0
		if variant == 0:
			callout.pitch_scale = randf_range(.85,1.01)
			callout.play()
		else:
			scream([1.06,.88,1.06,1.12,.58][variant])
		scream_delay = [3.5,4.9,3.8,3.8,6.0][variant]

	if position.distance_to(station.at(waypoint)) < 0.20:
		if current == route[patrol_index]:
			patrol_index = (patrol_index + 1) % route.size()
		var destination := last_known if chasing else route[patrol_index]
		waypoint = station.next_cell(current, destination)
		if ground.is_valid() and not ground.call(waypoint):
			waypoint = current
	var direction := station.at(waypoint) - position
	var close_in: bool = visible_to_monster and (current == target or distance < 2.3) and not (ground.is_valid() and not ground.call(target))
	if chasing and close_in:
		waypoint = current
		direction = player.position - position
	direction.y = 0.0

	var speed := (4.72 + variant * 0.24) if chasing else (1.63 + variant * 0.32)
	if variant == 0 and chasing:
		var burst := smoothstep(.16,.42,fmod(chase_elapsed,1.21))
		speed = lerpf(2.15,6.64,burst)
	if variant == BABY:
		speed = 4.05 if chasing else .72
	elif variant == TALL:
		speed = 1.85 if chasing else .85
	if variant == CEILING_ZOMBIE and chasing:
		speed = minf(5.65, 4.05 + chase_elapsed * CHASE_ACCELERATION)
	if direction.length_squared() > 0.027:
		var heading := direction.normalized()
		rotation.y = lerp_angle(rotation.y, atan2(heading.x, heading.z), minf(delta * (3.0 if variant == TALL else 12.0), 1.0))
		var travel := direction.length()
		if chasing and close_in:
			travel = maxf(0,travel-HALT[variant])
		velocity = heading * minf(speed, travel / delta)
		phase += delta * (15.5 if chasing else 6.7)
	else:
		velocity = Vector3.ZERO
	velocity.y = -4.0
	move_and_slide()
	shell.position.y = absf(sin(phase)) * (0.095 if chasing else 0.042)
	shell.rotation.z = sin(phase * 0.5) * (0.13 if chasing else 0.046)
	shell.rotation.x = (-0.19 if chasing else -0.02) + sin(phase) * 0.047
	shell.position.x = 0
	shell.rotation.y = 0
	if variant == 1 or variant >= BABY:
		# Their own clips already carry the weight.
		shell.position = Vector3.ZERO
		shell.rotation = Vector3.ZERO
	if reaction:
		reaction.gait = phase
	if variant == 0 and chasing:
		# Ease the overextended run back as the head approaches the near plane.
		var lean := smoothstep(1.35,3.8,distance)
		var twist := tanh(sin(phase*.56)*3.5)*lerpf(.18,1.,lean)
		shell.rotation.x = lerpf(-.18,.33+.095*cos(phase),lean)
		shell.rotation.z = .19*twist
		shell.rotation.y = -.24*twist
		shell.position.x = .12*twist
		shell.position.y = .043*absf(sin(phase))*lean

	var gap := global_position.distance_to(player.global_position)
	if variant == 0: walker_step(gap)
	var can_hit: bool = visible_to_monster and shell.visible and shell.position.y < .45 and gap < REACH[variant] and sees(player.position)
	if windup > 0:
		windup = maxf(0, windup-delta)
		if windup == 0 and can_hit:
			land_blow(player)
	elif can_hit and attack_delay <= 0:
		left_hook = not left_hook
		windup = WINDUP[variant]
		attack_delay = 2.6 if variant == TALL else 1.32
		if variant != 0 and reaction:
			reaction.attack(windup)
	if animation:
		var clip := "run" if chasing else "walk"
		var swing := variant == 0 and attack_delay > .49 and gap < 2.1
		if swing:
			clip = "attack1_l" if left_hook else "attack1_r"
			shell.rotation.x = -.105
		if animation.has_animation(clip) and animation.current_animation != clip:
			animation.play(clip, .095 if swing else .14)
		if variant >= BABY:
			var going := Vector2(velocity.x, velocity.z).length()
			animation.speed_scale = maxf(.22, going / ([2.1, 1.05] if chasing else [.60, .52])[variant - BABY])
			return
		animation.speed_scale = 1.93 if swing else ((speed*.31 if variant == 0 else 1.18) if chasing else .82)

# Stand and stare until you come close or look too long, then run and be gone.
func keep_away(player: CharacterBody3D, delta: float) -> void:
	var current := station.cell_at(position)
	var you := station.cell_at(player.position)
	var gap := player.position - position
	gap.y = 0
	var watched := seen_by(player)
	if bolted <= 0:
		velocity = Vector3.DOWN * 4
		move_and_slide()
		if gap.length() < 13:
			rotation.y = lerp_angle(rotation.y, atan2(gap.x, gap.z), minf(delta * 3, 1))
		if animation and animation.current_animation != "stare":
			animation.play("stare", .2)
			animation.speed_scale = 1
		if watched and gap.length() < 12:
			stared += delta
		if stared > 2.4 or gap.length() < 3.2:
			bolted = .01
			voice.volume_db = -3
			scream(1.15, STRIKE[BABY])
			den = current
			var best := -INF
			for z in station.lanes.size():
				for x in station.lanes[z].length():
					var cell := Vector2i(x, z)
					if not station.walkable(cell) or (cell - current).length() > 9:
						continue
					# Away from you, and not past you.
					var score := Vector2(cell - you).length() - Vector2(cell - current).length() * .6
					if station.next_cell(current, cell) != station.next_cell(current, you) and score > best:
						best = score
						den = cell
			waypoint = station.next_cell(current, den)
		return
	bolted += delta
	# Out of sight, or past the reach of your light.
	if (bolted > 1.1 and not watched) or gap.length() > 17 or bolted > 14:
		gone = true
		active = false
		hide()
		stop_presence()
		return
	if position.distance_to(station.at(waypoint)) < .3:
		waypoint = station.next_cell(current, den)
	var way := station.at(waypoint) - position
	way.y = 0
	velocity = way.normalized() * minf(5.0, way.length() / delta) + Vector3.DOWN * 4
	if way.length() > .1:
		rotation.y = lerp_angle(rotation.y, atan2(way.x, way.z), minf(delta * 12, 1))
	move_and_slide()
	if current == den and way.length() < .3:
		# Cornered, so it turns on you.
		shy = false
		chase_time = 5.2
		last_known = you
	if animation:
		if animation.current_animation != "run":
			animation.play("run", .12)
		animation.speed_scale = 2.2


# Run to a loud noise. The chase lapses if nobody is in sight on arrival.
func lure(cell: Vector2i) -> void:
	if slain:
		return
	last_known = cell
	chase_time = 16.0


func land_blow(player:CharacterBody3D) -> void:
	player.blow = 2 if variant == TALL else 1
	player.take_hit.emit()
	player.blow = 1
	if not voice.playing:
		scream(randf_range(.88,1.0), STRIKE[variant])


func patrol_ceiling(player: CharacterBody3D, delta: float) -> void:
	if drop_elapsed >= 0.0:
		chase_elapsed += delta
		fall_from_ceiling(delta)
		return

	var player_offset := player.position - position
	var distance := player_offset.length()
	var facing := global_basis.z.dot(player_offset.normalized())
	var in_view: bool = not player.concealed and distance < 10.5 and (chasing or facing > 0.35 or distance < 2.25)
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
	# The first room's door frame is lower than the ceiling, so she comes down.
	if chasing and station.in_first_room(waypoint):
		drop_elapsed = 0.0
		return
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
	return global_position + Vector3.UP * [.92,.53,.70,.72,1.55][variant]


func take_damage(amount: int) -> void:
	if slain:
		return
	# Knife cuts are silent. Only bullets thud.
	if amount > 1:
		impact.stream = preload("res://assets/real/sound/hit.wav")
		impact.volume_db = -3
		impact.position.y = hit_point().y - global_position.y
		impact.pitch_scale = randf_range(.8,1.15)
		impact.play()
	if variant == TALL:
		if not voice.playing:
			scream(.56)
		return
	health -= amount
	if reaction:
		reaction.recoil()
	# A knife does not slow the tall one down.
	if amount > 1 or (poise <= 0.0 and variant != TALL):
		windup = 0.0
		stagger = .14 if variant == TALL else (.38 if variant == 0 else .30)
		if animation and animation.has_animation("hurt_l"):
			# This rig has its own hurt clips, so leave out the added flinch.
			if reaction:
				reaction.flinch = -1.0
			animation.play(["hurt_l","hurt_r","hurt_head"].pick_random(), .05)
			animation.speed_scale = 1.9
		if amount == 1:
			poise = .50 if variant == 0 else KNIFE_POISE
	if health > 0:
		scream(randf_range(.92,1.08), DOLL_HURT.pick_random() if variant == CEILING_ZOMBIE else HURT[variant])
		if recoil_motion and recoil_motion.is_valid(): recoil_motion.kill()
		recoil_motion = create_tween()
		recoil_motion.tween_property(shell,"rotation:z",.24 if health%2 else -.24,.065)
		recoil_motion.tween_property(shell,"rotation:z",0.0,.16)
		return
	slain = true
	velocity=Vector3.ZERO
	windup=0.
	if recoil_motion and recoil_motion.is_valid(): recoil_motion.kill()
	if reaction:
		if variant == 1:
			reaction.dropping = true
		else:
			reaction.active = false
	collision_layer = 0
	active = false
	chasing = false
	voice.stop()
	stop_presence()
	if variant == 0:
		walker_died.emit()
	if variant == 0 and animation and animation.has_animation("dead2"):
		# This clip contains the complete root descent and knee fold.
		# Remove procedural chase lean; never tip the animated skeleton again.
		animation.speed_scale=1.
		animation.play("dead2",.105)
		collapse=create_tween().set_parallel(true)
		collapse.tween_property(shell,"position",Vector3.ZERO,.14)
		collapse.tween_property(shell,"quaternion",Quaternion.IDENTITY,.14)
		collapse.tween_callback(land).set_delay(.58)
		return
	if animation:
		animation.pause()
	voice.stream = LAST_CRY[Sound.DOLL] if variant == 2 else load(VOICES[variant])
	voice.pitch_scale = [0.81,.85,1.,.80,.45][variant]
	voice.play()
	if variant == BABY:
		var initial := []
		for i in rig.get_bone_count():
			initial.append(rig.get_bone_pose_rotation(i))
		collapse = create_tween()
		collapse.tween_method(fold.bind(initial),0.,1.45,1.45)
		return
	collapse = create_tween().set_trans(Tween.TRANS_QUAD)
	if shell.position.y > .45:
		pose(Vector3(0,.15,0), Vector3(1.48,.13,.35), .44)
	elif variant in [0, TALL]:
		pose(Vector3(0,.04,-.09),Vector3(-.21,.06,-.12),.19)
		pose(Vector3(0,-.4,.09),Vector3(.34,.08,-.14),.37)
		pose(Vector3(0,.16,.22),Vector3(1.52,.05,-.09),.38)
	elif variant == 1:
		collapse.tween_method(func(t:float) -> void: reaction.lower = t,0.,1.,.57)
		collapse.tween_callback(land)
		return
	else:
		pose(Vector3(0,.04,0),Vector3(.25,0,.18),.18)
		pose(Vector3(0,.11,0),Vector3(-1.51,.19,.15),.41)
	collapse.tween_callback(land)
	collapse.tween_property(shell,"position:y",.23 if variant != 2 else .16,.09).set_ease(Tween.EASE_OUT)
	collapse.tween_property(shell,"position:y",.145 if variant != 2 else .09,.17)
	collapse.tween_property(shell,"rotation:y",shell.rotation.y-.12,.36)

var folded := false

func fold(t: float, initial: Array) -> void:
	var sink := smoothstep(.08,.51,t)
	var fall := smoothstep(.4,.96,t)
	var relax := smoothstep(.82,1.42,t)
	var tremor := sin(t*39.)*(1.-relax)
	shell.position = Vector3(0, -.32*sink*(1.-fall)+.18*fall+.03*absf(tremor),.46*fall)
	shell.rotation = Vector3(-PI*.5*fall+.14*sink*(1.-fall),.06*tremor,.09*tremor)
	for i in rig.get_bone_count():
		var bone := rig.get_bone_name(i)
		var side := 1. if bone.begins_with("Left") else -1.
		var e := Vector3.ZERO
		match bone:
			"Head": e = Vector3(.35*(1.-relax),.43*relax+.16*tremor,.18*tremor)
			"Spine": e.x = -.3*sink*(1.-relax)
			"LeftUpLeg","RightUpLeg": e = Vector3(-1.04*sink*(1.-relax),0,.19*side)
			"LeftLeg","RightLeg": e.x = 1.95*sink*(1.-relax)
			"RightArm","LeftArm": e.z = side*(.41+.36*(1.-relax))+.13*tremor
			"RightForeArm","LeftForeArm": e.x = -.92*(1.-relax)
		var rest := rig.get_bone_rest(i).basis.get_rotation_quaternion()
		rig.set_bone_pose_rotation(i,initial[i].slerp(rest*Quaternion.from_euler(e),smoothstep(.0,.32,t)))
	if t >= .94 and not folded:
		folded = true
		land()

func pose(offset: Vector3, angles: Vector3, duration: float) -> void:
	collapse.tween_property(shell,"position",offset,duration).set_ease(Tween.EASE_IN)
	collapse.parallel().tween_property(shell,"rotation",angles,duration).set_ease(Tween.EASE_IN)
	if not rig:
		return
	for i in rig.get_bone_count():
		var bone := rig.get_bone_name(i).to_lower()
		var bend := 0.0
		if bone.ends_with("neck"):
			bend = .47
		elif bone.ends_with("spine"):
			bend = .38 if offset.y < 0 else .09
		elif "shin." in bone or (bone.ends_with("leg") and not "upleg" in bone):
			bend = 1.24 if offset.y < 0 else .36
		elif "forearm" in bone:
			bend = -.54
		if bend != 0:
			var target := rig.get_bone_rest(i).basis.get_rotation_quaternion()*Quaternion(Vector3.RIGHT,bend)
			var origin := [Quaternion.IDENTITY]
			collapse.parallel().tween_method(rotate_bone.bind(i,origin,target),0.0,1.0,duration)

func rotate_bone(value: float, index: int, origin: Array, target: Quaternion) -> void:
	if origin.size() == 1:
		origin.append(rig.get_bone_pose_rotation(index))
	rig.set_bone_pose_rotation(index,origin[1].slerp(target,value))

func land() -> void:
	impact.position.y = .14
	impact.stream = preload("res://assets/real/sound/body.wav")
	impact.pitch_scale = [.87,.87,1.3,1.45,.60][variant]
	impact.play()

func scream(pitch: float, clip: AudioStream = null) -> void:
	if not slain:
		voice.stream = clip if clip else (SHRIEKS[Sound.DOLL] if variant == CEILING_ZOMBIE else load(VOICES[variant]))
	if variant in [BABY,TALL,0]:
		voice.volume_db = -6.
	if voice.stream:
		voice.pitch_scale = pitch
		voice.play()


func seen_by(player: CharacterBody3D) -> bool:
	var camera: Camera3D = player.camera
	var body := hit_point()
	if not camera.is_position_in_frustum(body):
		return false
	var ray := PhysicsRayQueryParameters3D.create(camera.global_position, body, 5)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func sees(target: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(position + Vector3.UP * 1.03, target + Vector3.UP * 1.03, 5)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
