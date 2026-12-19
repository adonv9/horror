extends ColorRect


var elapsed := 0.0
var first_time := false
var speech := AudioStreamPlayer.new()
var visitor: Node3D
func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform float opening = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float lid = abs(p.y + 0.055*p.x) + 0.34*p.x*p.x;
	float edge = smoothstep(opening - 0.09,opening + 0.09,lid);
	COLOR = vec4(0.002,0.004,0.006,edge);
}
"""
	var ink := ShaderMaterial.new()
	ink.shader = shader
	material = ink
	add_child(speech)
	speech.stream = preload("res://assets/waking-breath.wav")
	speech.volume_db = -4
	# The opening scene plays once per launch. Retries go straight to waking up.
	if get_tree().root.has_meta("cards_seen"):
		wake()
	else:
		first_time = true
		get_tree().root.set_meta("cards_seen", true)

func wake() -> void:
	speech.play()

# She is already leaning round the door frame when your eyes first clear. She
# cocks her head at you, your eyes close, and then the doorway is empty. She is
# never seen to leave.
const PEEK_FROM := 2.35
const SHUT := 4.06
var rig: Skeleton3D
var neck := -1
var upright: Quaternion
var left := false

func peek(t: float, camera: Camera3D) -> void:
	if t < PEEK_FROM or left:
		return
	if t >= SHUT:
		left = true
		visitor.queue_free()
		visitor = null
		var claws := AudioStreamPlayer3D.new()
		claws.stream = preload("res://assets/real/sound/grit-2.wav")
		claws.volume_db = -3
		claws.position = Vector3(2.6, 2.6, 4.4)
		camera.get_parent().get_parent().add_child(claws)
		claws.finished.connect(claws.queue_free)
		claws.play()
		return
	if not visitor:
		visitor = Node3D.new()
		camera.get_parent().get_parent().add_child(visitor)
		var doll: Node3D = preload("res://doll.gd").make("walk", .2)
		visitor.add_child(doll)
		rig = doll.find_child("*Skeleton*", true, false)
		neck = rig.find_bone("Neck")
		upright = rig.get_bone_global_pose(neck).basis.get_rotation_quaternion()
		var glow := OmniLight3D.new()
		glow.position = Vector3(-.75, 1.35, .35)
		glow.light_color = Color("#a9b6c4")
		glow.light_energy = 1.5
		glow.omni_range = 1.9
		visitor.add_child(glow)
		visitor.position = Vector3(1.88, 0, 3.64)
		visitor.rotation = Vector3(.28, -PI * .5, 0)
	# A slow tilt, then one sharp jerk past where a neck should stop.
	var tilt := -.50 * smoothstep(2.9, 3.6, t) - .42 * smoothstep(3.62, 3.68, t)
	var body := rig.get_bone_global_pose(rig.get_bone_parent(neck)).basis.get_rotation_quaternion()
	rig.set_bone_pose_rotation(neck, (body.inverse() * Quaternion(Vector3.BACK, tilt) * upright).normalized())


func _exit_tree() -> void:
	if visitor and is_instance_valid(visitor):
		visitor.queue_free()


func advance(delta: float, camera: Camera3D) -> bool:
	elapsed += delta
	var t := elapsed
	peek(t,camera)
	var slit := .47*(smoothstep(.55,1.9,t)-smoothstep(1.9,2.24,t))
	slit += 1.65*smoothstep(2.28,5.75,t)
	# Shut completely, for long enough to lose her.
	slit *= 1.0-(smoothstep(3.88,4.0,t)-smoothstep(4.16,4.50,t))
	material.set_shader_parameter("opening",slit-.11)
	var rise := smoothstep(1.3,6.65,t)
	camera.position.y = lerpf(.33,1.57,rise)
	camera.rotation.z = (.58+.025*sin(4*t))*(1-rise)
	camera.rotation.x = (-.19+.13*sin(t*1.35))*(1-rise)
	return t >= 6.7
