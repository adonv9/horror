extends Node3D

const Station := preload("res://station.gd")


const KNIFE := 1
const PISTOL := 2 # Talon
const CRANSH := 3
const MAGAZINE_SIZE := 6
const AMMO_PACK := 6
const WEAPON_POSE := Vector3(0.250, -0.205, -0.560)
var aim := 0.0
# Auto selects the complete animation for an empty pistol.
static var style := 0
static var shake_enabled := true
var duration := 0.0
var pulse := Vector2.ZERO
var blade_player: AnimationPlayer
var blade: MeshInstance3D
var pending := KNIFE
var swapping := false
var selected := KNIFE
var has_pistol := false
var has_cransh := false
var talon_rounds := 0
var cransh_rounds := 0
var rounds: int:
	get: return cransh_rounds if selected==CRANSH else talon_rounds
	set(value):
		if selected==CRANSH: cransh_rounds=value
		else: talon_rounds=value
var reserve := 0
var cooldown := 0.0
var reload_time := 0.0
var inspecting_mag := false
var hold_mag := false
var knife: Node3D
var talon := preload("res://pistol_gallery.gd").new()
var cransh := preload("res://cransh_gallery.gd").new()
var pistol = talon
var hands := Node3D.new()

# Springs that make the hands lag, bob and kick instead of sitting still.
var lag := Vector2.ZERO
var lag_speed := Vector2.ZERO
var kick := 0.0
var kick_speed := 0.0
var kick_side := 0.0
# How far the shot still has to push your view up.
var climb := 0.0
var last_look := Vector2.ZERO
var walk := 0.0
var pace := 0.0
var hurry := 0.0
var breath := 0.0
var audio := AudioStreamPlayer.new()
var ambient_fill := OmniLight3D.new()
var edge_light := OmniLight3D.new()
var motion: Tween
# Original FBX frames 41-61, 61-81 and 104-125, in source order.
const ATTACKS := ["Slash", "Backhand", "Thrust"]
const HIT_FRAMES := [6, 6, 5]
var next_attack := 0
var contact_time := 0.


func _ready() -> void:
	position = WEAPON_POSE
	scale = Vector3.ONE * 0.84
	add_child(hands)
	knife = preload("res://knife_fps.scn").instantiate()
	hands.add_child(knife)
	blade_player = knife.get_node("AnimationPlayer")
	blade_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	blade = knife.get_node("R_wrist_Goal/knife")
	for mesh: MeshInstance3D in knife.find_children("*","MeshInstance3D",true,false):
		Station.handheld(mesh)
		mesh.extra_cull_margin = 3
		for i in mesh.mesh.get_surface_count():
			var mat := mesh.get_active_material(i).duplicate() as BaseMaterial3D
			mat.use_z_clip_scale = true
			mat.z_clip_scale = .35
			mesh.set_surface_override_material(i,mat)
	knife.transform = transform.affine_inverse()*Transform3D(Basis(Vector3.UP,PI),Vector3(.107,-.293,-.216))
	blade_player.play("Idle")
	blade_player.advance(0.)
	ambient_fill.position = Vector3(-0.218, 0.21, 0.27)
	ambient_fill.light_energy = .09
	ambient_fill.light_color = Color("#a3b8c5")
	ambient_fill.light_cull_mask = 2
	ambient_fill.omni_range = 1.15
	add_child(ambient_fill)
	# A low warm edge light separates the arms from the dark without lighting the room.
	edge_light.position = Vector3(.34,.20,.05)
	edge_light.light_energy = .037
	edge_light.light_color = Color("#d9c0a0")
	edge_light.light_cull_mask = 2
	edge_light.omni_range = .95
	add_child(edge_light)
	audio.volume_db = -16.0
	add_child(audio)
	for gun in [talon,cransh]:
		hands.add_child(gun)
		gun.transform = transform.affine_inverse()
		gun.play_clip(2)
		gun.hide()


func owns(slot: int) -> bool:
	return slot==KNIFE or (slot==PISTOL and has_pistol) or (slot==CRANSH and has_cransh)


func holding_pistol() -> bool:
	return selected==PISTOL or selected==CRANSH


func select(slot: int) -> void:
	if not owns(slot):
		return
	if slot == pending:
		return
	pending = slot
	if swapping:
		return
	swapping = true
	cancel_reload()
	if motion:
		motion.kill()
	if holding_pistol(): pistol.cue(7)
	motion = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	motion.tween_property(self,"position",Vector3(.24,-.66,-.46),.14)
	motion.parallel().tween_property(self,"rotation",Vector3(-.55,.14,.32),.14)
	motion.tween_callback(draw_item)

func cycle(direction: int) -> void:
	var slot := pending
	for i in 3:
		slot = wrapi(slot+direction,KNIFE,CRANSH+1)
		if owns(slot):
			select(slot)
			return


func draw_item() -> void:
	selected = pending
	knife.visible = selected == KNIFE
	talon.visible = selected == PISTOL
	cransh.visible = selected == CRANSH
	pistol = cransh if selected==CRANSH else talon
	aim = 0.
	if holding_pistol():
		pistol.sights = 0.
		pistol.play_clip(2)
		pistol.cue(6)
	else:
		play_sound(preload("res://assets/equipment-click.ogg"),-22,1.15)
	motion = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	motion.tween_property(self,"position",WEAPON_POSE,.21)
	motion.parallel().tween_property(self,"rotation",Vector3.ZERO,.21)
	motion.tween_callback(finish_swap)

func finish_swap() -> void:
	swapping = false
	if pending != selected:
		var next := pending
		pending = selected
		select(next)

func collect_pistol(slot := PISTOL) -> void:
	if not owns(slot):
		if slot==CRANSH:
			has_cransh = true
			cransh_rounds = MAGAZINE_SIZE
		else:
			has_pistol = true
			talon_rounds = MAGAZINE_SIZE
	select(slot)


func collect_ammo() -> void:
	reserve += AMMO_PACK


func reload() -> void:
	if swapping or not holding_pistol() or reload_time > 0.0 or rounds >= MAGAZINE_SIZE or reserve == 0:
		return
	var full := style == 1 or (style == 0 and rounds == 0)
	pistol.play_clip(0 if full else 1)
	duration = pistol.length
	reload_time = duration


func check_mag() -> void:
	if not holding_pistol() or swapping or reload_time > 0: return
	inspecting_mag=true
	hold_mag=true
	pistol.inspect()
	duration=pistol.length
	reload_time=duration


func cancel_reload() -> void:
	inspecting_mag=false
	hold_mag=false
	if reload_time>0:
		for i in 4: pistol.sources[i].stop()
		pistol.play_clip(2)
	reload_time = 0.
	pulse = Vector2.ZERO


func advance(delta: float) -> void:
	cooldown = maxf(0.0,cooldown-delta)
	if selected == KNIFE or blade_player.current_animation != "Idle":
		blade_player.advance(delta)
	if not holding_pistol():
		return
	pistol.sights = smoothstep(0.,1.,aim)
	if reload_time<=0:
		pistol.locomotion(pace>.22)
	pistol.tick(minf(delta,maxf(0.,pistol.CHECK_TIME-pistol.elapsed)) if hold_mag else delta)
	if reload_time<=0:
		return
	reload_time = maxf(0.,duration-pistol.elapsed)
	var seat := (.98 if inspecting_mag else .986) if selected==CRANSH else (1.22 if inspecting_mag else 1.16)
	var j := maxf(0.,pistol.elapsed-seat)
	pulse = Vector2(.002,.006)*exp(-17*j)*sin(j*68) if shake_enabled else Vector2.ZERO
	if reload_time<=0:
		pulse = Vector2.ZERO
		if inspecting_mag:
			inspecting_mag=false
			return
		var loaded := mini(MAGAZINE_SIZE-rounds,reserve)
		reserve -= loaded
		rounds += loaded


func attack() -> int:
	if swapping or cooldown > 0.0 or (holding_pistol() and reload_time > 0.0):
		return 0
	if selected == KNIFE:
		slash()
		return 1

	cooldown = 0.31
	if rounds == 0:
		pistol.cue(5)
		return 0
	rounds -= 1
	kick_speed += 12.0
	climb += .020
	pistol.play_clip(4)
	kick_side = randf_range(-1,1)
	return 3


func update_fill(light_on: bool) -> void:
	ambient_fill.light_energy = (.215 if light_on else .068)


# The hands trail behind your turns, swing with your steps and breathe when idle.
func carry(delta: float, body: CharacterBody3D, camera: Camera3D) -> void:
	delta = minf(delta, .033)
	var look := Vector2(body.global_rotation.y, camera.rotation.x)
	var turned := Vector2(wrapf(look.x - last_look.x, -PI, PI), look.y - last_look.y)
	last_look = look
	lag_speed += (-lag * 130.0 - lag_speed * 17.0) * delta - turned.limit_length(.12) * 1.5
	lag += lag_speed * delta
	lag = lag.limit_length(.11)
	kick_speed += (-kick * 210.0 - kick_speed * 19.0) * delta
	kick += kick_speed * delta
	var push := minf(climb, delta * .35)
	climb -= push
	camera.rotation.x = minf(camera.rotation.x + push, 1.35)
	var speed := Vector2(body.velocity.x, body.velocity.z).length()
	pace = lerpf(pace, clampf(speed / 3.78, 0, 1.6), minf(delta * 9.0, 1))
	hurry = lerpf(hurry, 1.0 if body.sprinting and speed > 4.0 else 0.0, minf(delta * 7.0, 1))
	walk += speed * delta * 2.0
	breath += delta
	var idle := 1.0 - minf(pace, 1)
	var place := Vector3(sin(walk) * .0125 * pace, -absf(cos(walk)) * .0125 * pace + sin(breath * 1.7) * .0032 * idle, sin(walk * 2) * .003 * pace)
	var turn := Vector3(sin(walk * 2) * .010 * pace + sin(breath * 1.7 + .6) * .007 * idle, sin(walk) * .022 * pace, -sin(walk) * .020 * pace)
	place += Vector3(lag.x * .42, lag.y * -.36, 0)
	turn += Vector3(lag.y * .9, lag.x * .95, lag.x * -.75)
	# Running drops the hands and turns them across you.
	place += Vector3(-.035, -.060, .030) * hurry
	turn += Vector3(-.16, .34, .16) * hurry
	var sighting: bool = holding_pistol() and not swapping and reload_time <= 0 and not body.pocket.raised and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	aim = move_toward(aim, 1. if sighting else 0., delta * 5.6)
	var blend := smoothstep(0.,1.,aim)
	place *= 1.-blend
	turn *= 1.-blend
	# The Talon fire clip already supplies most of the recoil.
	place += .18*Vector3(0, kick * .035, kick * .115)
	turn += .18*Vector3(kick * .62, kick * .07 * kick_side, kick * .10 * kick_side)
	hands.position = place
	hands.rotation = turn


func play_sound(stream: AudioStream, volume: float, pitch: float) -> void:
	audio.stream = stream
	audio.volume_db = volume
	audio.pitch_scale = pitch
	audio.play()


# Play the imported clips directly with no procedural wrist or root motion.
func slash() -> void:
	play_knife(ATTACKS[next_attack])
	cooldown = blade_player.current_animation_length
	contact_time = HIT_FRAMES[next_attack] / 30.
	next_attack = (next_attack + 1) % ATTACKS.size()


func play_knife(clip: String) -> void:
	blade_player.clear_queue()
	blade_player.play(clip)
	blade_player.advance(0.)
	blade_player.queue("Idle")
