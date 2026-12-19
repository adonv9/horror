extends Node3D

const KNIFE := 1
const PISTOL := 2
const MAGAZINE_SIZE := 6
const AMMO_PACK := 6
const POSE := Vector3(0.17, -0.145, -0.23)

var selected := KNIFE
var has_pistol := false
var rounds := 0
var reserve := 0
var cooldown := 0.0
var reload_time := 0.0
var knife: Node3D
var pistol: Node3D
var audio := AudioStreamPlayer.new()
var flash := OmniLight3D.new()
var motion: Tween


func _ready() -> void:
	position = POSE
	scale = Vector3.ONE * 0.72
	knife = add_prop(preload("res://assets/knife.glb"))
	knife.rotation_degrees = Vector3(22, 53, -11)
	pistol = add_prop(preload("res://assets/pistol.glb"))
	pistol.hide()
	var reflection := OmniLight3D.new()
	reflection.position = Vector3(-0.15, 0.25, 0.32)
	reflection.light_energy = 0.22
	reflection.light_color = Color("#b5c5ce")
	reflection.light_cull_mask = 2
	reflection.omni_range = 1.1
	add_child(reflection)
	flash.position = Vector3(0, 0.03, -0.20)
	flash.light_color = Color("#ffc18c")
	flash.light_energy = 1.65
	flash.omni_range = 5.0
	flash.light_cull_mask = 1
	flash.hide()
	add_child(flash)
	audio.volume_db = -16.0
	add_child(audio)


func add_prop(scene: PackedScene) -> Node3D:
	var prop := scene.instantiate() as Node3D
	add_child(prop)
	for mesh: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.layers = 2
	return prop


func select(slot: int) -> void:
	if slot == PISTOL and not has_pistol:
		return
	if selected == slot:
		return
	selected = slot
	knife.visible = selected == KNIFE
	pistol.visible = selected == PISTOL
	if motion:
		motion.kill()
	position = POSE
	rotation = Vector3.ZERO
	flash.hide()


func collect_pistol() -> void:
	has_pistol = true
	rounds = MAGAZINE_SIZE
	select(PISTOL)


func collect_ammo() -> void:
	reserve += AMMO_PACK


func reload() -> void:
	if selected != PISTOL or reload_time > 0.0 or rounds >= MAGAZINE_SIZE or reserve == 0:
		return
	reload_time = 0.83
	tip(Vector3(0.46, 0.02, -0.24), Vector3(0.02, -0.072, 0.025), 0.35)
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
	if cooldown > 0.0 or (selected == PISTOL and reload_time > 0.0):
		return 0
	if selected == KNIFE:
		cooldown = 0.47
		tip(Vector3(-0.21, -0.58, -0.61), Vector3(-0.105, 0.032, -0.018), 0.10)
		play_sound(preload("res://assets/equipment-click.ogg"), -31.0, 1.36)
		return 1

	cooldown = 0.31
	if rounds == 0:
		play_sound(preload("res://assets/equipment-click.ogg"), -21.0, 1.19)
		return 0
	rounds -= 1
	tip(Vector3(0.23, 0, 0.025), Vector3(0, 0.014, 0.045), 0.042)
	play_sound(preload("res://assets/pistol-shot.ogg"), -12.0, 1.0)
	flash.show()
	get_tree().create_timer(0.046).timeout.connect(flash.hide)
	return 2


func tip(angles: Vector3, offset: Vector3, out_time: float) -> void:
	if motion:
		motion.kill()
	motion = create_tween().set_trans(Tween.TRANS_SINE)
	motion.tween_property(self, "rotation", angles, out_time)
	motion.parallel().tween_property(self, "position", POSE + offset, out_time)
	motion.tween_property(self, "rotation", Vector3.ZERO, 0.19)
	motion.parallel().tween_property(self, "position", POSE, 0.19)


func play_sound(stream: AudioStream, volume: float, pitch: float) -> void:
	audio.stream = stream
	audio.volume_db = volume
	audio.pitch_scale = pitch
	audio.play()
