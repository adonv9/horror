extends "res://station.gd"

# A real walkable grid keeps F1 spawning and creature pathfinding intact.
func _ready() -> void:
	stage = 2
	locations.S = Vector2i(2, 5)
	lanes = []
	add_child(dressing) # No station clutter on the empty grid.
	lanes = [".....",".....",".....",".....",".....",".....","....."]
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = .23
	world.environment = env
	add_child(world)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-53, -32, 0)
	key.light_energy = .68
	add_child(key)

	var shell := Node3D.new()
	add_child(shell)
	shell.position = at(Vector2i(2, 3))
	var wall := matte("96989a")
	var floor_mat := matte("707275")
	var trim := matte("47494c")
	var line := matte("87898c")
	var panel := matte("ffffff")
	panel.emission_enabled = true
	panel.emission = Color.WHITE
	box(shell, Vector3(0,-.1,0), Vector3(16,.2,22.4), floor_mat, true)
	box(shell, Vector3(0,5.1,0), Vector3(16,.2,22.4), wall, true)
	for side in [-1,1]:
		box(shell, Vector3(8.1*side,2.5,0), Vector3(.2,5,22.4), wall, true)
		box(shell, Vector3(0,2.5,11.3*side), Vector3(16,5,.2), wall, true)
		box(shell, Vector3(7.99*side,.11,0), Vector3(.02,.22,22.4), trim)
		box(shell, Vector3(0,.11,11.19*side), Vector3(15.96,.22,.02), trim)
		for z in range(-8,9,4):
			box(shell, Vector3(3.6*side,4.96,z), Vector3(2.6,.08,.56), panel)
		for h in range(1,5):
			box(shell, Vector3(7.986*side,h,0), Vector3(.026,.02,22.36), line)
			for i in range(-4,5):
				box(shell, Vector3(7.98*side,h,i*2), Vector3(.04,.04,.32), trim)
	for x in range(-7,8):
		box(shell, Vector3(x,.001,0), Vector3(.012,.002,22.4), line)
	for z in range(-11,12):
		box(shell, Vector3(0,.001,z), Vector3(16,.002,.012), line)

func matte(tint: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(tint)
	m.roughness = 1.0
	return m
