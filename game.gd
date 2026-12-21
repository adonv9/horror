extends Node3D

const Station := preload("res://station.gd")
const Player := preload("res://player.gd")
const Stalker := preload("res://stalker.gd")
const Town := preload("res://town.gd")
const Debug := preload("res://debug.gd")

var station := Station.new()
var player := Player.new()
var creatures: Array[Stalker] = []
var ambience := AudioStreamPlayer.new()
var wind := AudioStreamPlayer.new()
var sound_rng := RandomNumberGenerator.new()
var last_sole := -1
var underscore := AudioStreamPlayer.new()
var chase := AudioStreamPlayer.new()
var steps := AudioStreamPlayer.new()
var mode := "play"
var has_card := false
var powered := false
var counted := false
var released := false
var gate_open := false
const FULL_HEALTH := 5
const MEDKIT_HEALS := 3
const DRESSING_TIME := 1.1
var health := FULL_HEALTH
var dressing_left := 0.0
var immunity := 0.0
var wounds := preload("res://wounds.gd").new()
var pickup_sound := AudioStreamPlayer.new()
var locker := preload("res://locker.gd").new()
var hint := Label.new()
const Sound := preload("res://soundtrack.gd")
var boots: Array[AudioStream] = []
var waking := preload("res://waking.gd").new()
var cutscene := preload("res://cutscene.gd").new()
var brightness := preload("res://brightness.gd").new()
var nursery := preload("res://nursery.gd").new()
var sheltered := true
var story := preload("res://story.gd").new()
var knife_delay := 0.0
var last_footstep := 0
var pause_menu := preload("res://pause_menu.gd").new()
var attack_requested := false
var interaction_requested := false


var street_cache: SubViewport
var prepared_town: Station

func prepare_street() -> void:
	street_cache = SubViewport.new()
	street_cache.own_world_3d = true
	street_cache.render_target_update_mode = SubViewport.UPDATE_DISABLED
	street_cache.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(street_cache)
	prepared_town = Town.new()
	street_cache.add_child(prepared_town)

func _ready() -> void:
	get_viewport().msaa_3d = Viewport.MSAA_4X
	add_child(pause_menu)
	add_child(station)
	player.position = station.at(station.locations.S)
	player.rotation.y = -PI / 2.0
	add_child(player)
	player.take_hit.connect(on_hit)
	player.position = Vector3(-2.87,0,3.2)
	player.loadout.hide()
	player.torch.hide()

	ambience.stream = load("res://assets/station-ambience.ogg")
	ambience.volume_db = -16.0
	if ambience.stream:
		ambience.stream.loop = true
	add_child(ambience)
	var outside := preload("res://assets/real/sound/wind.wav")
	outside.loop_mode = AudioStreamWAV.LOOP_FORWARD
	outside.loop_end = roundi(outside.get_length()*outside.mix_rate)
	wind.stream = outside
	wind.volume_db = -60.
	add_child(wind)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(wounds)
	var hud := preload("res://combat_hud.gd").new()
	hud.game=self
	layer.add_child(hud)
	pickup_sound.stream = preload("res://assets/real/sound/pickup.wav")
	pickup_sound.volume_db = -8
	add_child(pickup_sound)
	locker.position = station.at(locker.CELL)+Vector3(0,0,-.26)
	add_child(locker)
	layer.add_child(hint)
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.offset_left = -300
	hint.offset_right = 300
	hint.offset_top = -95
	hint.offset_bottom = -60
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_override("font",preload("res://assets/plex.ttf"))
	hint.add_theme_font_size_override("font_size",13)
	hint.add_theme_color_override("font_color",Color("#c1c6be"))
	hint.add_theme_constant_override("outline_size",3)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 6:
		boots.append(load("res://assets/sole%d%d.ogg" % [Sound.FOOT,i]))
	steps.stream = boots[0]
	steps.max_polyphony = 2
	sound_rng.randomize()
	for track in Sound.PURSUITS + [Sound.DREAD,Sound.WIRE,Sound.UNDERTOW]:
		track.loop = true
	chase.volume_db = -42.
	add_child(chase)
	add_child(underscore)
	underscore.volume_db = -48.
	steps.volume_db = -19.0
	add_child(steps)
	layer.add_child(story)
	layer.add_child(waking)
	layer.add_child(cutscene)
	layer.add_child(brightness)
	nursery.game = self
	add_child(nursery)
	brightness.apply(station)
	set_mode("wake")
	if not get_tree().root.has_meta("checkpoint"):
		prepare_street()
		warm_up([Vector2i(1, 1), Vector2i(5, 3), Vector2i(7, 7), Vector2i(1, 10), Vector2i(3, 13), Vector2i(4, 16), Vector2i(12, 16), Vector2i(15, 2), Vector2i(17, 9)])
	if OS.is_debug_build():
		var tools := Debug.new()
		tools.game = self
		add_child(tools)
	ambience.play()
	waking.advance(0,player.camera)
	if get_tree().root.has_meta("checkpoint"):
		finish_intro()
		enter_town(get_tree().root.get_meta("checkpoint"))
	elif waking.first_time:
		waking.hide()
		play_scene(story.intro(station), func() -> void:
			waking.show()
			waking.wake()
			set_mode("wake"))


func play_scene(shots: Array, after: Callable) -> void:
	if player.pocket.raised:
		toggle_pocket()
	player.loadout.hide()
	player.torch.hide()
	wounds.hide()
	set_mode("scene")
	cutscene.play(self, shots, func() -> void:
		wounds.show()
		player.camera.current = true
		after.call())


func finish_intro() -> void:
	waking.speech.stop()
	waking.queue_free()
	player.camera.position.y = 1.57
	player.camera.rotation = Vector3.ZERO
	player.loadout.show()
	set_mode("play")

func spawn_station_creatures() -> void:
	spawn_creature(station.locations.A, [Vector2i(1, 11), Vector2i(5, 9), Vector2i(7, 11)], 0)
	spawn_creature(station.locations.T, [Vector2i(9, 13), Vector2i(13, 11), Vector2i(17, 7)], 1)


# Swap the whole level and put the player at its start.
func change_level(next: Station) -> void:
	knife_delay = 0
	sheltered = false
	if locker:
		locker.queue_free()
	locker = null
	player.concealed = false
	hint.text = ""
	for creature in creatures:
		remove_child(creature)
		creature.queue_free()
	creatures.clear()
	remove_child(station)
	station.queue_free()
	station = next
	add_child(station)
	brightness.apply(station)
	player.position = station.at(station.locations.S)
	player.rotation.y = -PI * 0.5
	player.camera.rotation = Vector3.ZERO
	player.velocity = Vector3.ZERO
	if player.pocket.raised:
		toggle_pocket()
	powered = false
	counted = false
	released = false
	gate_open = false


func warm_up(cells: Array) -> void:
	var spots := []
	for cell: Vector2i in cells:
		spots.append(station.at(cell))
	preload("res://warm.gd").level(self, spots)


# Dying in the street or the police station restarts from here.
func enter_town(saved := {}) -> void:
	var first := saved.is_empty()
	var offset := player.position-station.at(station.locations.X) if first else Vector3.ZERO
	var facing := player.rotation
	var look := player.camera.rotation
	var movement := player.velocity
	if prepared_town:
		street_cache.remove_child(prepared_town)
		change_level(prepared_town)
		prepared_town = null
		street_cache.queue_free()
	else:
		change_level(Town.new())
	var kit := player.loadout
	if saved.is_empty():
		saved = {"pistol": kit.has_pistol, "rounds": kit.talon_rounds, "cransh": kit.has_cransh, "cransh_rounds": kit.cransh_rounds, "reserve": kit.reserve, "spares": player.spares, "medkits": player.medkits, "battery": maxf(player.battery, Player.FULL_CHARGE * .4)}
		get_tree().root.set_meta("checkpoint", saved)
	else:
		has_card = true
		kit.has_pistol = saved.pistol
		kit.talon_rounds = saved.rounds
		kit.has_cransh = saved.get("cransh",false)
		kit.cransh_rounds = saved.get("cransh_rounds",0)
		kit.reserve = saved.reserve
		player.spares = saved.spares
		player.medkits = saved.get("medkits", 0)
	player.battery = saved.battery
	health = FULL_HEALTH
	dressing_left = 0.0
	wounds.hp = health
	wounds.queue_redraw()
	# Keep the train rumble running across the gate. Wind is a separate layer.
	if not saved.get("ward",false): wind.play()
	player.velocity = Vector3.ZERO
	player.rotation.y = 0
	station.arrive(self)
	if first:
		player.position += offset+Vector3.BACK*(station.PASSAGE_LENGTH+3.2)
		player.rotation = facing
		player.camera.rotation = look
		player.velocity = movement
	player.reset_physics_interpolation()
	player.loadout.show()
	set_mode("play")
	if saved.get("ward",false):
		station.crossing.enter_ward(self)
	else:
		station.greet()


func spawn_creature(cell: Vector2i, route: Array[Vector2i], variant: int, facing := 0.0) -> void:
	var creature := Stalker.new()
	creature.station = station
	creature.route = route
	creature.variant = variant
	if variant == 0:
		creature.walker_died.connect(on_walker_died)
	creature.position = station.at(cell)
	creature.rotation.y = facing
	if variant != Stalker.CEILING_ZOMBIE:
		creature.hide()
	add_child(creature)
	creatures.append(creature)


var reload_press := -1.0

func _unhandled_input(event: InputEvent) -> void:
	if mode=="play" and station.stage==3 and station.yard.climb>=0.:
		if event is InputEventMouseMotion: player.look(event.screen_relative)
		if event is InputEventKey and event.pressed and event.physical_keycode==KEY_ESCAPE: pause_menu.open()
		return
	if event is InputEventKey and event.physical_keycode==KEY_R and not event.pressed:
		if reload_press>=0 and mode=="play" and not player.pocket.raised:
			player.loadout.reload()
		reload_press=-1.
		player.loadout.hold_mag=false
		return
	if brightness.handle(event, station):
		return
	if mode == "scene":
		if event is InputEventKey and event.pressed and event.physical_keycode in [KEY_SPACE,KEY_ENTER,KEY_ESCAPE]:
			cutscene.stop()
		return
	if mode == "wake":
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_SPACE,KEY_ENTER]:
			finish_intro()
		return
	if mode == "read":
		var clicked: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
		var pressed: bool = event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_E,KEY_ENTER,KEY_SPACE,KEY_ESCAPE]
		if clicked or pressed:
			story.close_note()
			set_mode("play")
		return
	if mode == "play" and event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if player.pocket.raised:
			toggle_pocket()
		player.loadout.cycle(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
		return
	if event is InputEventMouseMotion and mode == "play" and not player.pocket.raised:
		if locker and locker.dragging:
			locker.move_door(locker.angle + event.screen_relative.x*locker.drag_sign*.009,player)
			return
		player.look(event.screen_relative)
	if locker and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed:
			locker.dragging = false
		elif mode == "play" and locker.grip and not player.pocket.raised:
			locker.drag_sign = locker.open_sign(player.camera)
			locker.dragging = true
			return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if mode == "play":
			if player.pocket.raised:
				use_item()
			else:
				attack_requested = true
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_ENTER:
		match mode:
			"pause":
				set_mode("play")
			"dead", "won":
				get_tree().reload_current_scene()
	if event.physical_keycode == KEY_ESCAPE and mode == "play" and player.pocket.raised:
		toggle_pocket()
		return
	if event.physical_keycode == KEY_ESCAPE and mode == "play":
		pause_menu.open()
		return
	if mode != "play":
		return
	if player.pocket.raised and event.physical_keycode in [KEY_1,KEY_2,KEY_3]:
		toggle_pocket()
	match event.physical_keycode:
		KEY_F:
			player.torch_on = not player.torch_on
			player.loadout.play_sound(preload("res://assets/equipment-click.ogg"),-16,1.3 if player.torch_on else 1.1)
		KEY_TAB, KEY_I:
			toggle_pocket()
		KEY_E:
			if not player.pocket.raised:
				interaction_requested = true
		KEY_R:
			if player.loadout.holding_pistol() and not player.pocket.raised:
				if player.loadout.reload_time<=0: reload_press=0.
		KEY_B:
			recharge()
		KEY_H:
			use_medkit()
		KEY_1:
			player.loadout.select(Player.Loadout.KNIFE)
		KEY_2:
			player.loadout.select(Player.Loadout.PISTOL)
		KEY_3:
			player.loadout.select(Player.Loadout.CRANSH)
		KEY_G:
			player.loadout.reload()


func toggle_pocket() -> void:
	player.pocket.toggle()
	update_cursor()


# Looking around needs the cursor captured. The inventory needs it free.
func update_cursor() -> void:
	var looking := mode in ["read", "scene"] or (mode == "play" and not player.pocket.raised)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if looking else (Input.MOUSE_MODE_CONFINED if mode == "play" else Input.MOUSE_MODE_VISIBLE)


func use_item() -> void:
	if player.pocket.inspecting:
		player.pocket.inspect(false)
		return
	var slots := {"knife": Player.Loadout.KNIFE, "pistol": Player.Loadout.PISTOL, "cransh": Player.Loadout.CRANSH}
	var id := player.pocket.hovered
	if slots.has(id):
		player.loadout.select(slots[id])
		toggle_pocket()
	elif id == "card":
		player.pocket.inspect(true)
	elif id == "battery":
		recharge()
	elif id == "medkit" and can_heal():
		use_medkit()
		toggle_pocket()


func can_heal() -> bool:
	return player.medkits > 0 and health < FULL_HEALTH and dressing_left <= 0


# The kit is spent at once. The health comes when the dressing is on.
func use_medkit() -> void:
	if not can_heal():
		return
	player.medkits -= 1
	dressing_left = DRESSING_TIME
	pickup_sound.stream = preload("res://assets/real/sound/medkit.wav")
	pickup_sound.play()


func dress_wound(delta: float) -> void:
	if dressing_left <= 0:
		return
	dressing_left -= delta
	if dressing_left <= 0:
		health = mini(FULL_HEALTH, health + MEDKIT_HEALS)
		wounds.hp = health
		wounds.queue_redraw()


func recharge() -> void:
	if not can_charge():
		return
	player.replace_battery()
	pickup_sound.stream = preload("res://assets/real/sound/battery-in.wav")
	pickup_sound.play()

func can_charge() -> bool:
	return player.battery < Player.FULL_CHARGE-.5 and player.spares > 0

func objective() -> String:
	if station.stage == 3:
		return station.objective()
	if not has_card: return "Find Ines’s pass in the mess room."
	if not powered: return "Reset the breaker on Platform 04."
	if not counted: return "Platform 04 • Check the list on the wall at the opposite end from the breaker."
	if not released: return "Ticket hall • Sign the release at the barred window."
	return "Take the north gate to Larch Street."


func prompt() -> String:
	if player.pocket.raised:
		var label := player.pocket.caption()
		return objective() if label == "[Tab]  Close" else label
	if locker and (locker.grip or locker.dragging):
		var direction := locker.drag_sign if locker.dragging else locker.open_sign(player.camera)
		var opening := locker.angle < .84
		var right := (direction > 0) == opening
		return "[Hold LMB]  Drag %s to %s" % ["right" if right else "left","open" if opening else "close"]
	if station.stage == 1:
		if not has_card and aiming_at(station.markers.K):
			return "[E]  Take maintenance pass"
		if has_card and not powered and aiming_at(station.markers.B):
			return "[E]  Reset breaker"
	if station.stage == 3:
		var line: String = station.prompt(self)
		if line:
			return line
	for id in station.notes:
		if aiming_at(station.notes[id]):
			if id == "roll": return "[E]  Check passenger list" if powered else "No train yet. Reset the breaker."
			if id == "release": return "[E]  Sign gate release" if counted else objective()
			return "[E]  Read note"
	if powered and not gate_open and aiming_at(station.markers.X):
		return "[E]  Open gate" if released else objective()
	var slot := pistol_target()
	if slot: return "[E]  Take Cransh pistol" if slot==Player.Loadout.CRANSH else "[E]  Take Talon pistol"
	for pack in station.ammo_pickups:
		if pack.visible and aiming_at(pack):
			return "[E]  Take ammunition"
	for kit in station.medkits:
		if kit.visible and aiming_at(kit):
			return "[E]  Take medkit" if player.medkits < Player.Pocket.MED_SLOTS else "No room for another medkit"
	if player.spares < Player.Pocket.SPARE_SLOTS:
		for pack in station.batteries:
			if pack.visible and aiming_at(pack):
				return "[E]  Take battery"
	if dressing_left > 0:
		return "Dressing wound"
	if health <= 2 and can_heal():
		return "[H]  Use medkit"
	if can_charge() and player.battery < Player.FULL_CHARGE*.15:
		return "[B]  Fit spare battery"
	if player.torch_on and player.battery <= 0:
		return "Battery dead"
	return ""

func _physics_process(delta: float) -> void:
	if mode!="play" or player.pocket.raised or not player.loadout.holding_pistol() or not Input.is_physical_key_pressed(KEY_R):
		player.loadout.hold_mag=false
		if mode!="play" or player.pocket.raised or not player.loadout.holding_pistol(): reload_press=-1.
	if reload_press>=0:
		reload_press+=delta
		if reload_press>=.34:
			reload_press=-1.
			player.loadout.check_mag()
	if mode == "scene":
		cutscene.advance(delta)
		return
	if mode == "wake":
		if waking.advance(delta,player.camera):
			finish_intro()
		return
	if mode != "play":
		return
	for pickup: Node3D in [station.pistol_pickup,station.cransh_pickup]:
		if not pickup or not pickup.visible: continue
		# Only hide the model. The marker stays available for interaction tests.
		var gun := pickup.get_child(0) as Node3D
		var eye := player.camera.global_position
		var sight := PhysicsRayQueryParameters3D.create(eye,gun.global_position,5)
		gun.visible = get_world_3d().direct_space_state.intersect_ray(sight).is_empty()
	if sheltered and player.position.x > 1.76:
		sheltered = false
		spawn_station_creatures()
	immunity = maxf(0, immunity-delta)
	dress_wound(delta)
	wounds.tick(delta)
	station.dressing.tick(delta,player)
	if station.stage==3 and station.step==station.LEAVING and not station.crossing.arrived:
		locker = station.yard.closest_locker(player,locker)
		if not locker: player.concealed = false
	if locker:
		locker.update(player,creatures,delta)
		player.concealed = locker.hidden
	if knife_delay > 0:
		knife_delay -= delta
		if knife_delay <= 0 and not player.pocket.raised and player.loadout.selected == Player.Loadout.KNIFE and not player.loadout.swapping:
			strike(1)
	if interaction_requested:
		interaction_requested = false
		if not player.pocket.raised:
			interact()
		if mode != "play":
			return
	if attack_requested:
		attack_requested = false
		if not player.pocket.raised:
			attack()
	hint.text = prompt()
	if gate_open and station.stage < 3 and player.position.z < station.at(station.locations.X).z - 5.2:
		enter_town.call_deferred()
		return
	if station.stage == 3 and station.finished(player,delta):
		get_tree().root.remove_meta("checkpoint")
		set_mode("won")
		story.finish(station.crossing.ward.ending())
		return
	if station.stage==3 and station.crossing.answer_time>0.: return
	if station.stage==3 and station.crossing.ward and station.crossing.ward.phase==station.crossing.ward.SAFE: return
	if not Debug.on.calm:
		nursery.tick(delta)
	var danger := false
	var pursued := false
	for creature in creatures:
		if Debug.on.calm:
			break
		if locker and locker.handle(creature,delta):
			continue
		creature.hunt(player, delta)
		if creature.variant == 0 and creature.chasing and not creature.slain:
			pursued = true
		if creature.variant == Stalker.CEILING_ZOMBIE and creature.chasing and not creature.active and not creature.slain:
			station.break_near(creature.shell.global_position)
		if creature.chasing and creature.position.distance_to(player.position) < 7:
			danger = true
		if mode != "play":
			return
	# Pull room tone back during a pursuit so the player can locate the threat.
	update_ambience(delta, danger)
	var finale: bool = station.stage == 3 and station.yard.state == station.yard.CHASE
	var release: bool = station.stage == 3 and station.step == station.DARK
	update_underscore(release or finale, pursued, delta)
	update_score(pursued, finale, delta)
	var footstep := floori(player.step_phase / PI)
	if footstep != last_footstep:
		last_footstep = footstep
		var choice := sound_rng.randi_range(0, boots.size()-2)
		if choice >= last_sole and last_sole >= 0:
			choice += 1
		last_sole = choice
		steps.stream = boots[choice]
		steps.volume_db = (-10.0 if player.sprinting else -14.0) + sound_rng.randf_range(-1.,1.)
		steps.pitch_scale = sound_rng.randf_range(.976,1.025) * (1.055 if player.sprinting else 1.)
		steps.play()


func update_ambience(delta: float, danger: bool) -> void:
	var outdoors := false
	var hospital := false
	if station.stage == 3:
		var crossing = station.crossing
		hospital = crossing.ward != null or (crossing.arrived and crossing.in_reception(player))
		outdoors = not hospital and (crossing.arrived or (player.position.z<66. and not station.indoors(station.cell_at(player.position))))
	var level := -16.
	if outdoors: level = -19.
	if hospital: level = -14.
	if danger: level -= 6.
	ambience.volume_db = move_toward(ambience.volume_db,level,delta*6.)
	if wind.playing:
		var exposure := (-21. if danger else -16.) if outdoors else -44.
		wind.volume_db = move_toward(wind.volume_db,exposure,delta*15.)
		if hospital and station.crossing.ward and wind.volume_db <= -44.: wind.stop()


func update_underscore(event: bool, walker: bool, delta: float) -> void:
	var cue: AudioStream = Sound.WIRE if event else Sound.UNDERTOW
	if underscore.stream != cue or not underscore.playing:
		underscore.stream = cue
		underscore.volume_db = -24. if event else -42.
		underscore.play()
	var target := -15. if event else (-41. if walker else -27.)
	if event and chase.stream == Sound.DREAD and chase.playing and chase.get_playback_position() < .75:
		target = -26.
	underscore.volume_db = move_toward(underscore.volume_db,target,delta*18.)


func on_walker_died() -> void:
	if chase.stream not in Sound.PURSUITS:
		return
	for other in creatures:
		if other.variant == 0 and other.chasing and not other.slain:
			return
	chase.stop()


func update_score(pursued: bool, finale: bool, delta: float) -> void:
	# A brief break in line of sight keeps the same cue until the fade ends.
	if finale and (chase.stream != Sound.DREAD or not chase.playing):
		chase.stream = Sound.DREAD
		chase.volume_db = -20.
		chase.play()
	elif pursued and not finale and (not chase.playing or chase.stream == Sound.DREAD):
		chase.stream = Sound.PURSUITS[sound_rng.randi_range(0,1)]
		chase.volume_db = -39.
		chase.play()
	var playing_score := finale or pursued
	var target := -14. if pursued else -48.
	if finale:
		# Lead with the sting, then clear space for Wire and the four voices.
		target = -17. if chase.get_playback_position() < .75 else -44.
	chase.volume_db = move_toward(chase.volume_db,target,delta*(61. if playing_score else 20.))
	if not playing_score and chase.volume_db <= -47.:
		chase.stop()


func _process(_delta: float) -> void:
	var charge := player.battery / Player.FULL_CHARGE
	player.pocket.sync(charge, player.spares, has_card, player.torch.visible)
	player.pocket.sync_medkits(player.medkits, health < FULL_HEALTH)
	player.pocket.sync_gear(player.loadout.has_pistol, player.loadout.talon_rounds, player.loadout.reserve, player.loadout.has_cransh, player.loadout.cransh_rounds)
	player.loadout.update_fill(player.torch.visible)


func interact() -> bool:
	if station.stage == 1 and not has_card and aiming_at(station.markers.K):
		has_card = true
		station.markers.K.hide()
		station.rooms.took_pass()
		story.say([[objective() + "   [Tab]  Check lead", 5.]])
		wake_creature(0)
		return true
	if station.stage == 1 and has_card and not powered and aiming_at(station.markers.B):
		powered = true
		station.restore_power()
		story.say([["The train’s here. I need the passenger list.", 3.4], [objective(), 5.]])
		# Something got off the train at the other end.
		spawn_creature(Vector2i(4, 16), [Vector2i(4, 16), Vector2i(13, 16), Vector2i(13, 15), Vector2i(4, 15)], Stalker.CRAWLER, PI * .5)
		creatures[-1].ground = func(cell: Vector2i) -> bool: return cell.y >= 15
		creatures[-1].active = true
		creatures[-1].show()
		creatures[-1].lure(Vector2i(11, 16))
		return true
	if station.stage == 3 and station.interact(self):
		return true
	for id in station.notes:
		if aiming_at(station.notes[id]):
			if id == "roll":
				if not powered: return true
				if not counted: wake_creature(1)
				counted = true
			if id == "release":
				if not counted: return true
				released = true
			if id in ["roll", "release"]: story.say([[objective(), 5.]])
			story.open(id)
			set_mode("read")
			if station.stage == 3:
				station.read(id, self)
			return true
	if powered and not gate_open and aiming_at(station.markers.X):
		if not released: return true
		gate_open = true
		station.open_gate()
		story.say([["Larch Street. Check the grocery.",3.4]])
		return true
	var slot := pistol_target()
	if slot:
		player.loadout.collect_pistol(slot)
		var pickup := station.cransh_pickup if slot==Player.Loadout.CRANSH else station.pistol_pickup
		pickup.hide()
		return true
	for pickup in station.ammo_pickups:
		if pickup.visible and aiming_at(pickup):
			player.loadout.collect_ammo()
			pickup.hide()
			return true
	for pickup in station.medkits:
		if pickup.visible and aiming_at(pickup):
			if not player.store_medkit():
				return false
			pickup.hide()
			pickup_sound.stream = preload("res://assets/real/sound/pickup.wav")
			pickup_sound.play()
			return true
	for pickup in station.batteries:
		if pickup.visible and aiming_at(pickup):
			if not player.store_battery():
				return false
			pickup.hide()
			pickup_sound.stream = preload("res://assets/real/sound/pickup.wav")
			pickup_sound.play()
			return true
	return false


func attack() -> void:
	var damage := player.loadout.attack()
	if damage == 1:
		knife_delay = player.loadout.contact_time
	elif damage > 1:
		for enemy in creatures:
			if enemy.visible and enemy.position.distance_to(player.position)<42.:
				enemy.lure(station.cell_at(player.position))
		strike(damage)

func strike(damage: int) -> void:
	var eye := player.camera.global_position
	var forward := -player.camera.global_basis.z
	if damage > 1:
		forward = player.loadout.pistol.aim_direction(player.camera)
	var reach := 2.05 if damage == 1 else 24.0
	var radius := 0.62 if damage == 1 else 0.39
	var target: Stalker
	for creature in creatures:
		if creature.slain or not creature.visible:
			continue
		var point := creature.hit_point()
		var depth := (point - eye).dot(forward)
		if depth <= 0.0 or depth > reach:
			continue
		var aim := eye + forward * depth
		var height_tolerance := 0.55 if creature.active else 0.30
		point.y += clampf(aim.y - point.y, -height_tolerance, height_tolerance)
		if point.distance_to(aim) > radius:
			continue
		var ray := PhysicsRayQueryParameters3D.create(eye, point, 5)
		if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			continue
		target = creature
		reach = depth
	if station.strike_window(eye, forward, reach):
		return
	if damage > 1 and station.stage == 3 and station.step == station.LEAVING and not station.crossing.arrived and station.yard.struck(eye, forward, reach, self):
		return
	if not target and station.stage == 3 and station.girl.struck(eye, forward, damage):
		return
	if target:
		target.take_damage(damage)
		station.splash(target.hit_point(),forward)
	elif damage > 1:
		chip(eye, forward)


# A round that missed knocks dust out of whatever it hit and leaves a hole.
func chip(eye: Vector3, forward: Vector3) -> void:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + forward * 40, 1))
	if hit.is_empty():
		return
	var normal: Vector3 = hit.normal
	var spot: Vector3 = hit.position
	for dusty in [false, true]:
		var mark := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * (.34 if dusty else .055)
		mark.mesh = quad
		var paint := StandardMaterial3D.new()
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var blot := GradientTexture2D.new()
		blot.width = 32
		blot.height = 32
		blot.fill = GradientTexture2D.FILL_RADIAL
		blot.fill_from = Vector2(.5, .5)
		blot.fill_to = Vector2(.5, 0)
		blot.gradient = Gradient.new()
		blot.gradient.offsets = PackedFloat32Array([0, .5, 1])
		blot.gradient.colors = PackedColorArray([Color(.5, .48, .44, .6), Color(.45, .43, .4, .3), Color(.4, .4, .4, 0)] if dusty else [Color(.01, .01, .01), Color(.05, .05, .045, .95), Color(.3, .29, .27, 0)])
		paint.albedo_texture = blot
		if dusty:
			paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			paint.billboard_keep_scale = true
		mark.material_override = paint
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		station.add_child(mark)
		mark.global_position = spot + normal * (.10 if dusty else .006)
		if not dusty:
			mark.look_at(spot - normal, Vector3.RIGHT if absf(normal.y) > .9 else Vector3.UP)
		var fade := mark.create_tween()
		if dusty:
			fade.tween_property(mark, "scale", Vector3.ONE * 2.6, .5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
			fade.parallel().tween_property(mark, "transparency", 1.0, .5)
		else:
			fade.tween_interval(25.0)
		fade.tween_callback(mark.queue_free)


func pistol_target() -> int:
	var slot := 0
	var closest := -1.
	for pickup: Node3D in [station.pistol_pickup,station.cransh_pickup]:
		if not pickup or not pickup.visible or not aiming_at(pickup): continue
		var alignment := player.camera.global_position.direction_to(pickup.global_position).dot(-player.camera.global_basis.z)
		if alignment>closest:
			closest = alignment
			slot = Player.Loadout.PISTOL if pickup==station.pistol_pickup else Player.Loadout.CRANSH
	return slot


func aiming_at(marker: Node3D) -> bool:
	var eye := player.camera.global_position
	var offset := marker.global_position - eye
	if offset.length() >= 2.15 or offset.normalized().dot(-player.camera.global_basis.z) < 0.91:
		return false
	var ray := PhysicsRayQueryParameters3D.create(eye, marker.global_position, 5)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func wake_creature(index: int) -> void:
	var creature := creatures[index]
	creature.active = true
	creature.show()
	creature.scream(1.02 - index * 0.19)


func on_hit() -> void:
	if mode != "play":
		return
	if immunity > 0 or Debug.on.safe:
		return
	immunity = 1.08
	health = maxi(0, health - player.blow)
	wounds.hp = health
	wounds.hurt = 1
	wounds.queue_redraw()
	player.damage = 1
	player.play_hurt()
	if health > 0:
		return
	set_mode("dead")
	player.torch.hide()
	var fall := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(player.camera, "position:y", 0.28, 0.88)
	fall.tween_property(player.camera, "rotation:z", 1.33, 0.91)
	fall.chain().tween_property(player.camera,"position:y",.35,.11)
	fall.chain().tween_property(player.camera,"position:y",.24,.19)


func set_mode(value: String) -> void:
	if locker:
		locker.dragging = false
	hint.visible = value == "play"
	mode = value
	story.paused = mode != "play"
	station.set_process(mode in ["play", "scene"])
	station.dressing.pause_effects(mode != "play")
	wounds.pulse.stream_paused = mode != "play"
	player.enabled = mode == "play" and not (station.stage == 3 and station.yard.climb >= 0.)
	for gun in [player.loadout.talon,player.loadout.cransh]:
		for sound in gun.sources: sound.stream_paused = not player.enabled
	underscore.stream_paused = mode != "play"
	chase.stream_paused = mode != "play"
	if mode in ["dead","won","transition"]:
		underscore.stop()
		chase.stop()
	var tween := player.loadout.motion
	if tween and tween.is_valid():
		if player.enabled:
			tween.play()
		else:
			tween.pause()
	interaction_requested = false
	attack_requested = false
	if player.enabled and not ambience.playing:
		ambience.play()
	if mode in ["dead", "won"]:
		ambience.stop()
		wind.stop()
		player.pocket.hide()
		player.loadout.hide()
	ambience.stream_paused = mode == "pause"
	wind.stream_paused = mode == "pause"
	update_cursor()
	for creature in creatures:
		creature.voice.stream_paused = mode in ["pause","read"]
		creature.pause_presence(mode in ["pause","read"])
		if mode in ["dead", "won"]:
			creature.voice.stop()
			creature.stop_presence()
