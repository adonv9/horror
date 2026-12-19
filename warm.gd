extends RefCounted
# Draws a level once, unseen, from a few places. The graphics driver prepares
# each surface and texture the first time it appears, and that froze the game.

static func level(game: Node3D, spots: Array) -> void:
	if DisplayServer.get_name() == "headless" or "llvmpipe" in RenderingServer.get_video_adapter_name().to_lower():
		return
	var view := SubViewport.new()
	view.size = Vector2i(96, 96)
	view.world_3d = game.get_world_3d()
	view.msaa_3d = game.get_viewport().msaa_3d
	var eye := Camera3D.new()
	eye.fov = 100
	eye.far = 200
	game.add_child(view)
	view.add_child(eye)
	eye.current = true
	var hidden: Array[Node3D] = []
	for item: Node3D in game.find_children("*", "Node3D", true, false):
		item.force_update_transform()
		if not item.visible and (item is GeometryInstance3D or item is Light3D or item.get_child_count() > 0):
			hidden.append(item)
	for pass_over in 2:
		# The second time round, everything that starts hidden is in the picture.
		if pass_over == 1:
			for item in hidden:
				item.show()
		for spot: Vector3 in spots:
			for turn in 4:
				eye.global_position = spot + Vector3.UP * 1.6
				eye.rotation = Vector3(0, turn * PI * .5, 0)
				eye.force_update_transform()
				view.render_target_update_mode = SubViewport.UPDATE_ONCE
				RenderingServer.force_draw(false)
	for item in hidden:
		item.hide()
	view.free()
