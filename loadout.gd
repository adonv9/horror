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
# Both hands on the pistol, turned a little into the screen.
const AIM := Vector3(.114, .31, -.045)
var aim := 0.0
var fetch: Tween
var shot := AudioStreamPlayer.new()
const FIST := Vector3(-.0165, -.006, -.078)
const GUN_TURN := Vector3(.20, PI * .5 - .10, 0)
const GUN_AT := Vector3(0, .004, -.030)
const SUPPORT_FIST := Vector3(-.040, -.004, -.080)
const SUPPORT := Vector3(-.026, -.031, .005)
const SUPPORT_TURN := Vector3(.16, -.58, .06)
const BLADE_SIZE := 1.25
const BLADE_AT := Vector3(0, .062, 0)
const BLADE_TURN := Vector3(0, PI * .5, 0)
const RELOAD := 1.25
const SLIDE_BACK := Vector3(-.026, 0, 0)

var pending := KNIFE
var swapping := false
var selected := KNIFE
var has_pistol := false
var rounds := 0
var reserve := 0
var cooldown := 0.0
var reload_time := 0.0
var knife: Node3D
var pistol: Arm
var held_phone: Node3D
var phone := Phone.new()
var lantern: Node3D
var support: Arm
var reload_mag: MeshInstance3D
var hands := Node3D.new()
var slide: Node3D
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
var flash := OmniLight3D.new()
var blaze := Node3D.new()
var smoke: MeshInstance3D
var casing: MeshInstance3D
var ambient_fill := OmniLight3D.new()
var edge_light := OmniLight3D.new()
var motion: Tween
var swing := 0
var blade_motion: Tween
var motions: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/wrist_paths.json"))
var rest := Vector3.ZERO
const WRIST := Vector3(-.11,-.39,.50)



func _ready() -> void:
	position = WEAPON_POSE
	scale = Vector3.ONE * 0.84
	add_child(hands)
	shot.stream = preload("res://assets/pistol-shot.ogg")
	shot.volume_db = -2
	shot.max_polyphony = 5
	add_child(shot)
	knife = Arm.new(false, "Grip")
	hands.add_child(knife)
	var blade := equip(knife, preload("res://assets/real/fish_knife/fish_knife.gltf"), Color("#a8a096"), .55)
	blade.position = BLADE_AT
	blade.rotation = BLADE_TURN
	blade.scale = Vector3.ONE * BLADE_SIZE
	lantern = Arm.new(true, "Grip_Shaft")
	hands.add_child(lantern)
	lantern.grip.add_child(side_torch)
	side_torch.position.y = .035
	side_torch.rotation.y = .48
	aim_torch(lantern, Vector3(-.94, -.44, .44))
	get_viewport().size_changed.connect(frame_hands)
	frame_hands()
	pistol = Arm.new(false, "Pistol")
	hands.add_child(pistol)
	pistol.position = Vector3(-.035, .078, .115)
	pistol.scale = Vector3.ONE * 1.12
	pistol.rotation = AIM
	support = Arm.new(true, "Support")
	pistol.add_child(support)
	support.position = SUPPORT
	support.rotation = SUPPORT_TURN
	var gun := equip(pistol, preload("res://assets/real/service_pistol/service_pistol.gltf"), Color("#55534f"), .4)
	gun.reparent(pistol, false)
	Station.strip_pistol(gun)
	var spare := gun.find_child("service_pistol_magazine_loaded", true, false) as MeshInstance3D
	if spare:
		reload_mag = MeshInstance3D.new()
		reload_mag.mesh = spare.mesh
		reload_mag.scale = Vector3.ONE * .4
		reload_mag.position = Vector3(0, -.018, 0)
		reload_mag.hide()
		support.grip.add_child(reload_mag)
		Station.handheld(reload_mag)
	gun.rotation = GUN_TURN
	gun.position = GUN_AT
	slide = gun.find_child("*slide*", true, false) as Node3D
	build_fire(gun)
	pistol.hide()
	held_phone = Arm.new(false, "Grip_Shaft")
	hands.add_child(held_phone)
	held_phone.grip.add_child(phone)
	phone.position.y = .012
	phone.rotation.y = .75
	aim_torch(held_phone, Vector3(.62, -.62, .48))
	held_phone.hide()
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
	flash.position = Vector3(-0.028, 0.072, -0.18)
	flash.light_color = Color("#ffc18c")
	flash.light_energy = 4.5
	flash.omni_range = 11.0
	flash.light_cull_mask = 1
	flash.hide()
	add_child(flash)
	audio.volume_db = -16.0
	add_child(audio)
	narrow_lens()


# Muzzle fire, smoke and the spent case, all riding on the gun.
func build_fire(gun: Node3D) -> void:
	var glow := GradientTexture2D.new()
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(.5, .5)
	glow.fill_to = Vector2(.5, 0)
	glow.width = 64
	glow.height = 64
	glow.gradient = Gradient.new()
	glow.gradient.offsets = PackedFloat32Array([0, .25, 1])
	glow.gradient.colors = PackedColorArray([Color(1, .95, .8), Color(1, .55, .18, .75), Color(1, .25, .05, 0)])
	var fire_paint := StandardMaterial3D.new()
	fire_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire_paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fire_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fire_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	fire_paint.albedo_texture = glow
	gun.add_child(blaze)
	blaze.position = Vector3(.178, .062, 0)
	for turn in [Vector3(0, PI * .5, 0), Vector3.ZERO, Vector3(PI * .5, 0, 0)]:
		var sheet := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(.11, .11) if turn.y else Vector2(.20, .05)
		sheet.mesh = quad
		sheet.material_override = fire_paint
		sheet.rotation = turn
		sheet.position.x = 0.0 if turn.y else .07
		blaze.add_child(sheet)
		Station.handheld(sheet)
	blaze.hide()
	smoke = MeshInstance3D.new()
	var puff := QuadMesh.new()
	puff.size = Vector2(.10, .10)
	smoke.mesh = puff
	var haze := fire_paint.duplicate() as StandardMaterial3D
	haze.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	haze.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	haze.billboard_keep_scale = true
	haze.albedo_texture = preload("res://assets/mist.png")
	haze.albedo_color = Color(.62, .61, .58, .55)
	smoke.material_override = haze
	gun.add_child(smoke)
	Station.handheld(smoke)
	smoke.hide()
	casing = MeshInstance3D.new()
	var shell := CylinderMesh.new()
	shell.top_radius = .0045
	shell.bottom_radius = .0048
	shell.height = .019
	shell.radial_segments = 10
	casing.mesh = shell
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color("#7d5f2c")
	brass.metallic = .5
	brass.roughness = .35
	casing.material_override = brass
	gun.add_child(casing)
	Station.handheld(casing)
	casing.hide()


func fire() -> void:
	blaze.rotation.x = randf() * TAU
	blaze.scale = Vector3.ONE * randf_range(.8, 1.25)
	blaze.show()
	get_tree().create_timer(.07).timeout.connect(blaze.hide)
	smoke.position = Vector3(.185, .064, 0)
	smoke.scale = Vector3.ONE * .6
	smoke.transparency = .2
	smoke.show()
	var drift := create_tween().set_parallel()
	drift.tween_property(smoke, "position", Vector3(.23, .15, randf_range(-.03, .03)), .7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	drift.tween_property(smoke, "scale", Vector3.ONE * 2.4, .7)
	drift.tween_property(smoke, "transparency", 1.0, .7)
	drift.chain().tween_callback(smoke.hide)
	# The case jumps out to the right, spins and drops.
	casing.show()
	var start := Vector3(.015, .078, .012)
	var spin := Vector3(randf_range(6, 12), randf_range(-9, 9), randf_range(6, 12))
	var side := randf_range(.8, 1.15)
	var toss := create_tween()
	toss.tween_method(func(t: float) -> void:
		casing.position = start + Vector3(-.25 * t, 1.15 * t - 4.2 * t * t, side * t)
		casing.rotation = spin * t * 2.5, 0.0, .55, .55)
	toss.tween_callback(casing.hide)


func equip(arm: Arm, scene: PackedScene, tint: Color, metal: float) -> Node3D:
	var prop := scene.instantiate() as Node3D
	arm.grip.add_child(prop)
	Station.weather(prop, tint, metal)
	return prop


# Turn the fist so the torch points ahead and the forearm leaves the frame.
func aim_torch(arm: Arm, forearm: Vector3) -> void:
	var ahead := Vector3( .235 if arm.left else -.16, .11, -1).normalized()
	var back := (forearm - ahead * forearm.dot(ahead)).normalized()
	arm.basis = Basis(ahead.cross(back), ahead, back) * arm.grip.basis.inverse()


func narrow_lens() -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var surface := mesh.get_active_material(i) as BaseMaterial3D
			if surface:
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
	rest = Vector3((.168*ratio-WEAPON_POSE.x)/scale.x,.020,-.095)
	lantern.position = Vector3((-.195*ratio-WEAPON_POSE.x)/scale.x,-.012,-.165)
	if not blade_motion or not blade_motion.is_running():
		reset_grip()

func reset_grip() -> void:
	knife.position = rest
	knife.rotation = WRIST

func select(slot: int) -> void:
	if slot == PISTOL and not has_pistol:
		return
	if slot == pending:
		return
	pending = slot
	if swapping:
		return
	swapping = true
	if fetch and fetch.is_valid():
		fetch.kill()
	support.position = SUPPORT
	support.rotation = SUPPORT_TURN
	support.open = 0
	if reload_mag:
		reload_mag.hide()
	reload_time = 0.0
	if motion:
		motion.kill()
	flash.hide()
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
	reload_time = RELOAD
	support.show()
	# Tip the gun over while the other hand fetches a magazine and pushes it home.
	if motion:
		motion.kill()
	motion = create_tween().set_trans(Tween.TRANS_SINE)
	motion.tween_property(self, "rotation", Vector3(.34, .10, -.42), .24)
	motion.parallel().tween_property(self, "position", WEAPON_POSE + Vector3(-.02, .012, .03), .24)
	motion.tween_interval(.52)
	motion.tween_property(self, "position", WEAPON_POSE + Vector3(-.02, .030, .03), .06)
	motion.tween_property(self, "rotation", Vector3.ZERO, .26)
	motion.parallel().tween_property(self, "position", WEAPON_POSE, .26)
	fetch = create_tween().set_trans(Tween.TRANS_SINE)
	fetch.tween_property(support, "position", Vector3(-.10, -.30, .06), .30).set_ease(Tween.EASE_IN)
	fetch.parallel().tween_property(support, "open", .82, .22)
	fetch.parallel().tween_property(support, "rotation", SUPPORT_TURN + Vector3(-.5, .2, .3), .30)
	if reload_mag:
		fetch.tween_callback(reload_mag.show)
	fetch.tween_interval(.14)
	fetch.tween_property(support, "position", Vector3(-.012, -.115, .012), .26).set_ease(Tween.EASE_OUT)
	fetch.tween_property(support, "position", Vector3(-.012, -.080, .006), .06)
	fetch.tween_callback(play_sound.bind(preload("res://assets/equipment-click.ogg"), -15.0, 1.1))
	if reload_mag:
		fetch.tween_callback(reload_mag.hide)
	fetch.tween_property(support, "position", SUPPORT, .24)
	fetch.parallel().tween_property(support, "open", 0.0, .24)
	fetch.parallel().tween_property(support, "rotation", SUPPORT_TURN, .24)
	play_sound(preload("res://assets/equipment-click.ogg"), -18.0, 0.89)


func advance(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - delta)
	if reload_time <= 0.0:
		return
	reload_time = maxf(0.0, reload_time - delta)
	if reload_time <= 0.0:
		var loaded := mini(MAGAZINE_SIZE - rounds, reserve)
		reserve -= loaded
		rounds += loaded


func attack() -> int:
	if swapping or selected == PHONE or cooldown > 0.0 or (selected == PISTOL and reload_time > 0.0):
		return 0
	if selected == KNIFE:
		cooldown = .53
		slash()
		return 1

	cooldown = 0.31
	if rounds == 0:
		play_sound(preload("res://assets/equipment-click.ogg"), -21.0, 1.19)
		return 0
	rounds -= 1
	kick_speed += 12.0
	climb += .020
	fire()
	pistol.squeeze = 1.0
	kick_side = randf_range(-1, 1)
	if slide:
		var rack := create_tween()
		var home: Vector3 = slide.get_meta("home", slide.position)
		slide.set_meta("home", home)
		rack.tween_property(slide, "position", home + SLIDE_BACK, .035)
		rack.tween_property(slide, "position", home, .075)
	shot.play()
	flash.show()
	get_tree().create_timer(0.046).timeout.connect(flash.hide)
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
	# Align the notch with the camera axis using the slide's local sight height.
	var straight := Basis(Vector3.UP,PI/2) * Basis.from_euler(GUN_TURN).inverse()
	pistol.quaternion = Quaternion.from_euler(AIM).slerp(straight.get_rotation_quaternion(),blend)
	var center := (Vector3(0,0,-.415)-WEAPON_POSE)/scale.x - (straight*GUN_AT + Vector3(0,.077,0))*1.12
	pistol.position = Vector3(-.065,.038,.045).lerp(center,blend)
	place *= 1.-blend
	turn *= 1.-blend
	place += Vector3(0, kick * .035, kick * .115)
	turn += Vector3(kick * .62, kick * .07 * kick_side, kick * .10 * kick_side)
	hands.position = place
	hands.rotation = turn


func play_sound(stream: AudioStream, volume: float, pitch: float) -> void:
	audio.stream = stream
	audio.volume_db = volume
	audio.pitch_scale = pitch
	audio.play()


# Auto-clamped Blender curves sampled at 120 Hz, interpolated at display rate.
func slash() -> void:
	if blade_motion:
		blade_motion.kill()
	var style := swing
	swing = (swing+1)%motions.size()
	blade_motion = create_tween()
	blade_motion.tween_method(sweep.bind(style),0.,1.,.53)
	blade_motion.tween_callback(reset_grip)

func sweep(t: float, style: int) -> void:
	var keys: Array = motions[style]
	var frame := t*(keys.size()-1)
	var i := mini(floori(frame),keys.size()-2)
	var a: Array = keys[i]
	var b: Array = keys[i+1]
	var offset := Arm.vec(a).lerp(Arm.vec(b),frame-i)
	offset.x *= clampf((rest.x + WEAPON_POSE.x/scale.x)/.355,.5,1.22)
	knife.position = rest + offset
	var q := Quaternion.from_euler(Vector3(a[3],a[4],a[5]))
	knife.quaternion = q.slerp(Quaternion.from_euler(Vector3(b[3],b[4],b[5])),frame-i)
