extends Node3D

const Station := preload("res://station.gd")
const Phone := preload("res://phone.gd")
const Arm := preload("res://arm.gd")
const KNIFE := 1
const PISTOL := 2
const PHONE := 3
const MAGAZINE_SIZE := 6
const AMMO_PACK := 6
const WEAPON_POSE := Vector3(0.250, -0.205, -0.560)
const PHONE_POSE := Vector3(0.245, -0.165, -0.540)
# Hands are drawn with a narrower lens than the world, so they are not stretched.
const HAND_FOV := 50.0
var aim := 0.0
# Auto selects the complete animation for an empty pistol.
static var style := 0
static var shake_enabled := true
var duration := 0.0
var pulse := Vector2.ZERO
const BLADE_TURN := Vector3(0, Arm.HANDLE_TURN, 0)
var grip_twist := Quaternion.IDENTITY



var pending := KNIFE
var swapping := false
var selected := KNIFE
var has_pistol := false
var rounds := 0
var reserve := 0
var cooldown := 0.0
var reload_time := 0.0
var inspecting_mag := false
var hold_mag := false
var knife: Node3D
var pistol := preload("res://pistol_gallery.gd").new()
var held_phone: Node3D
var phone := Phone.new()
var lantern: Node3D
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
var side_torch := Phone.new()
var audio := AudioStreamPlayer.new()
var ambient_fill := OmniLight3D.new()
var edge_light := OmniLight3D.new()
var motion: Tween
static var thrust_style := 0
var blade_motion: Tween
const THRUSTS := ["Quick jab","Long reach","Low thrust"]
var rest := Vector3.ZERO
const WRIST := Vector3(-.32,-.35,.69)
const DURATIONS := [.45,.71,.60]
const CONTACT := [.39,.48,.43]
var contact_time := 0.
var torch_rest := Vector3.ZERO
var torch_pose := Quaternion.IDENTITY



func _ready() -> void:
	position = WEAPON_POSE
	scale = Vector3.ONE * 0.84
	add_child(hands)
	knife = Arm.new(false, "Grip")
	hands.add_child(knife)
	var blade := preload("res://assets/real/service_knife.scn").instantiate() as Node3D
	knife.grip.add_child(blade)
	var rest_basis := Basis.from_euler(WRIST)
	var blade_axis := Vector3(-.89,.41,-.10).normalized()
	var back := Vector3(.45,.94,.19).cross(blade_axis).normalized()
	var hold := Basis(blade_axis.cross(back),blade_axis,back)
	grip_twist = (rest_basis.inverse()*hold*knife.grip.basis.inverse()).get_rotation_quaternion()
	blade.rotation = BLADE_TURN
	var finish := ShaderMaterial.new()
	finish.shader = preload("res://blade.gdshader")
	blade.get_node("Steel").material_override = finish
	lantern = Arm.new(true, "Grip_Shaft")
	hands.add_child(lantern)
	lantern.grip.add_child(side_torch)
	side_torch.position.y = -.031
	# Overhand carry. Reverse the barrel in the fist so the lens still faces forward.
	side_torch.trail_loop()
	side_torch.rotation = Vector3(PI,2.1,0)
	aim_torch(lantern, Vector3(-1., -.78, .28))
	torch_pose = lantern.quaternion
	held_phone = Arm.new(false, "Grip_Shaft")
	hands.add_child(held_phone)
	held_phone.grip.add_child(phone)
	phone.position.y = -.031
	phone.trail_loop()
	phone.rotation = Vector3(PI,.29,0)
	aim_torch(held_phone, Vector3(1., -.78, .28))
	held_phone.hide()
	get_viewport().size_changed.connect(frame_hands)
	frame_hands()
	ambient_fill.position = Vector3(-0.218, 0.21, 0.27)
	ambient_fill.light_energy = 0.20
	ambient_fill.light_color = Color("#a3b8c5")
	ambient_fill.light_cull_mask = 2
	ambient_fill.omni_range = 1.15
	add_child(ambient_fill)
	# A low warm edge light separates the arms from the dark without lighting the room.
	edge_light.position = Vector3(.34,.20,.05)
	edge_light.light_energy = .10
	edge_light.light_color = Color("#d9c0a0")
	edge_light.light_cull_mask = 2
	edge_light.omni_range = .95
	add_child(edge_light)
	audio.volume_db = -16.0
	add_child(audio)
	narrow_lens()
	hands.add_child(pistol)
	# Cancel the legacy knife rig's rest offset, retaining swap and sway.
	pistol.transform = transform.affine_inverse()
	pistol.play_clip(2)
	pistol.hide()


# Turn the fist so the torch points ahead and the forearm leaves the frame.
func aim_torch(arm: Arm, forearm: Vector3) -> void:
	var ahead := Vector3(-.135 if arm.left else .16, .102 if arm.left else -.11, 1).normalized()
	var back := (forearm - ahead * forearm.dot(ahead)).normalized()
	arm.basis = Basis(ahead.cross(back), ahead, back) * arm.grip.basis.inverse()


func narrow_lens() -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var surface := mesh.get_active_material(i) as BaseMaterial3D
			if surface:
				# A view model must never change the projection of a world pickup.
				if not mesh.material_override:
					surface = surface.duplicate()
					mesh.set_surface_override_material(i,surface)
				surface.use_fov_override = true
				surface.fov_override = HAND_FOV
				# Keep outstretched hands from sinking into nearby walls.
				surface.use_z_clip_scale = true
				surface.z_clip_scale = .35
	for torch: Phone in [phone, side_torch]:
		for surface: StandardMaterial3D in [torch.bright, torch.dim, torch.low]:
			surface.use_fov_override = true
			surface.fov_override = HAND_FOV
			surface.use_z_clip_scale = true
			surface.z_clip_scale = .35


func frame_hands() -> void:
	var size := get_viewport().get_visible_rect().size
	var ratio := clampf(size.x/maxf(1,size.y),.85,2.4)
	# Offsets are relative to the camera's vertical FOV, for both square and wide windows.
	held_phone.position.x = (minf(.138*ratio,PHONE_POSE.x)-PHONE_POSE.x)/scale.x
	rest = Vector3((.067*ratio-WEAPON_POSE.x)/scale.x,.096,.345)
	torch_rest = Vector3((-.106*ratio-WEAPON_POSE.x)/scale.x,.380,.162)
	lantern.position = torch_rest
	if not blade_motion or not blade_motion.is_running():
		reset_grip()

func reset_grip() -> void:
	knife.position = rest
	knife.quaternion = Quaternion.from_euler(WRIST)*grip_twist
	lantern.position = torch_rest
	lantern.quaternion = torch_pose

func select(slot: int) -> void:
	if slot == PISTOL and not has_pistol:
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
	if selected==PISTOL: pistol.cue(7)
	motion = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	motion.tween_property(self,"position",Vector3(.24,-.66,-.46),.14)
	motion.parallel().tween_property(self,"rotation",Vector3(-.55,.14,.32),.14)
	motion.tween_callback(draw_item)

func cycle(direction: int) -> void:
	var slot := wrapi(pending+direction,1,4)
	if slot == PISTOL and not has_pistol:
		slot += direction
	select(slot)

func draw_item() -> void:
	selected = pending
	knife.visible = selected == KNIFE
	pistol.visible = selected == PISTOL
	held_phone.visible = selected == PHONE
	lantern.visible = selected == KNIFE
	if selected==PISTOL:
		pistol.play_clip(2)
		pistol.cue(6)
	else:
		play_sound(preload("res://assets/equipment-click.ogg"),-22,1.15)
	motion = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	motion.tween_property(self,"position",PHONE_POSE if selected == PHONE else WEAPON_POSE,.21)
	motion.parallel().tween_property(self,"rotation",Vector3.ZERO,.21)
	motion.tween_callback(finish_swap)

func finish_swap() -> void:
	swapping = false
	if pending != selected:
		var next := pending
		pending = selected
		select(next)

func collect_pistol() -> void:
	has_pistol = true
	rounds = MAGAZINE_SIZE
	select(PISTOL)


func collect_ammo() -> void:
	reserve += AMMO_PACK


func reload() -> void:
	if swapping or selected != PISTOL or reload_time > 0.0 or rounds >= MAGAZINE_SIZE or reserve == 0:
		return
	var full := style == 1 or (style == 0 and rounds == 0)
	pistol.play_clip(0 if full else 1)
	duration = pistol.length
	reload_time = duration


func check_mag() -> void:
	if selected != PISTOL or swapping or not has_pistol or reload_time > 0: return
	inspecting_mag=true
	hold_mag=true
	pistol.play_clip(1)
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
	if selected != PISTOL:
		return
	pistol.sights = smoothstep(0.,1.,aim)
	if reload_time<=0:
		pistol.locomotion(pace>.22)
	pistol.tick(minf(delta,maxf(0.,.77-pistol.elapsed)) if hold_mag else delta)
	if reload_time<=0:
		return
	reload_time = maxf(0.,duration-pistol.elapsed)
	var j := maxf(0.,pistol.elapsed-1.055)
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
	if swapping or selected == PHONE or cooldown > 0.0 or (selected == PISTOL and reload_time > 0.0):
		return 0
	if selected == KNIFE:
		cooldown = DURATIONS[thrust_style]
		contact_time = cooldown * CONTACT[thrust_style]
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


func update_phone(charge: float, light_on: bool) -> void:
	phone.set_charge(charge, light_on)
	side_torch.set_charge(charge, light_on)
	ambient_fill.light_energy = (.48 if light_on else .21) * (2.2 if RenderingServer.get_current_rendering_method() == "forward_plus" else 1.0)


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
	var sighting: bool = selected == PISTOL and not swapping and reload_time <= 0 and not body.pocket.raised and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	aim = move_toward(aim, 1. if sighting else 0., delta * 5.6)
	var blend := smoothstep(0.,1.,aim)
	place *= 1.-blend
	turn *= 1.-blend
	# The Cransh fire clip already supplies most of the recoil.
	place += .18*Vector3(0, kick * .035, kick * .115)
	turn += .18*Vector3(kick * .62, kick * .07 * kick_side, kick * .10 * kick_side)
	hands.position = place
	hands.rotation = turn


func play_sound(stream: AudioStream, volume: float, pitch: float) -> void:
	audio.stream = stream
	audio.volume_db = volume
	audio.pitch_scale = pitch
	audio.play()


# The game and the preview use the same normalized contact frame.
func slash() -> void:
	if blade_motion:
		blade_motion.kill()
	blade_motion = create_tween()
	blade_motion.tween_method(sweep.bind(thrust_style),0.,1.,DURATIONS[thrust_style])
	blade_motion.tween_callback(reset_grip)


func sweep(t: float, style: int) -> void:
	var hit: float = CONTACT[style]
	var prep: float = [.14,.27,.22][style]
	var release := hit+.055
	var pull := smoothstep(0.,prep,t)*(1.-smoothstep(prep,hit,t))
	var reach := smoothstep(prep,hit,t)*(1.-smoothstep(release,.84,t))
	var align := smoothstep(0.,prep+.05,t)*(1.-smoothstep(.72,1.,t))
	var ready: Vector3 = [Vector3(.012,.024,.01),Vector3(.058,.046,.026),Vector3(-.018,-.015,.008)][style]
	var end: Vector3 = [Vector3(.067,-.042,-.518),Vector3(.048,-.025,-.67),Vector3(.075,-.087,-.59)][style]
	var axis := Vector3(-end.x,-end.y,-.215).normalized()
	var start := Quaternion.from_euler(WRIST)*grip_twist
	var turn := Quaternion(start*knife.grip.basis.y,axis)
	var roll: float = [-.12,.28,-.48][style]
	knife.quaternion = Quaternion(axis,roll*align)*Quaternion.IDENTITY.slerp(turn,align)*start
	var extended := (end-WEAPON_POSE)/scale.x
	knife.position = rest.lerp(extended,reach)+ready*pull
	knife.position.y -= .025*smoothstep(release,.75,t)*(1.-smoothstep(.75,1.,t))
	lantern.position = torch_rest
	lantern.quaternion = torch_pose
