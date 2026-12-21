extends SceneTree
func _initialize():
	run.call_deferred()
func shot(pic):
	await create_timer(.35).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://pic_"+pic+".png"))
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_process_unhandled_input(false)
	await process_frame
	print("START ",g.station.stage," ",g.mode)
	await create_timer(2.4).timeout
	await shot("Opening")
	g.cutscene.finish()
	g.finish_intro()
	g.gate_open=true
	g.player.position=g.station.at(g.station.locations.X)+Vector3.FORWARD*5.4
	g.player.set_physics_process(false)
	await physics_frame
	await physics_frame
	await process_frame
	print("GATE ",g.station.stage, g.mode)
	if g.station.stage!=3 or g.mode!="play" or absf(g.player.position.z-77.8)>.05:
		quit(1)
		return
	await physics_frame
	var q=PhysicsRayQueryParameters3D.create(Vector3(41.6,.7,63.9),Vector3(41.6,.7,20),1,[g.player.get_rid()])
	if g.station.locations.S!=Vector2i(13,20) or not g.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		push_error("Street spawn or police approach changed")
		quit(1)
		return
	print("STREET ",g.player.position,g.player.rotation)
	g.player.set_physics_process(false)
	g.set_physics_process(false)
	g.story.lines.clear()
	g.story.speech.text=""

	# Walk both ways on every grade. A single horizontal ray would hit the hillside.
	for approach in [[Vector3(45,0,44.8),Vector3.RIGHT],[Vector3(64,0,29),Vector3.BACK],[Vector3(64,0,60.6),Vector3.FORWARD]]:
		g.player.position=approach[0]
		for direction in [1,-1]:
			for tick in 156:
				await physics_frame
				g.player.velocity=approach[1]*direction*3.78+Vector3.DOWN
				g.player.move_and_slide()
			var expected=g.station.RISE if direction==1 else 0.
			if not g.player.is_on_floor() or absf(g.player.position.y-expected)>.05:
				push_error("Square approach blocked at "+str(g.player.position))
				quit(1)
				return
	var world=g.get_world_3d().direct_space_state
	for pair in [[Vector3(53,1.97,47.4),Vector3(72,1.97,47.4)],[Vector3(61,1.97,37),Vector3(61,1.97,52)]]:
		var test=PhysicsRayQueryParameters3D.create(pair[0],pair[1],1,[g.player.get_rid()])
		if not world.intersect_ray(test).is_empty():
			push_error("Square crossing blocked")
			quit(1)
			return
	print("BATTERY ",g.station.batteries[-1].position)
	g.player.loadout.hide()
	for view in [
		["Square",Vector3(54,1.42,46),Vector3(71,3.7,43)],
		["Memorial",Vector3(60.2,1.42,50.7),Vector3(64,2.4,44.8)],
		["Tram",Vector3(69,1.42,40),Vector3(74,3,40.5)],
		["Terminus",Vector3(73,0,27.2),Vector3(94,2,27.2)],
		["LobbySeats",Vector3(36.8,0,14.4),Vector3(34.93,.82,16.3)],
		["SquareNorth",Vector3(64,0,29),Vector3(64,3.8,45)],
		["West",Vector3(14,0,60.8),Vector3(0,1.5,60.8)],
		["Ramp",Vector3(16,0,15),Vector3(16,1.6,0)],
	]:
		g.player.position=view[1]
		g.player.camera.look_at(view[2])
		g.player.reset_physics_interpolation()
		g.player.torch.visible=view[0]=="LobbySeats"
		await shot(view[0])
	print("LARCH PASS")
	quit()
