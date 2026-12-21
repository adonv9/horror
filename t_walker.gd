extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	root.set_meta("cards_seen",true)
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await process_frame
	game.finish_intro()
	game.set_physics_process(false)
	game.player.set_physics_process(false)
	game.spawn_creature(Vector2i(2,1),[Vector2i(2,1),Vector2i(4,1)] as Array[Vector2i],0)
	var c = game.creatures[-1]
	c.show()
	c.active = true
	await physics_frame
	c.velocity = Vector3.RIGHT
	c.move_and_slide()
	for clip in ["walk","run"]:
		c.animation.play(clip,0)
		var contacts := 0
		for i in 200:
			c.animation.seek((i%100)*.01*c.animation.current_animation_length,true)
			c.walker_step(2.)
			if c.contact.playing:
				contacts += 1
				c.contact.stop()
		print(clip," steps in two loops ",contacts)
		assert(contacts == (4 if clip == "walk" else 8))
	c.velocity = Vector3.ZERO
	c.move_and_slide()
	for i in 100:
		c.animation.seek(i*.01*c.animation.current_animation_length,true)
		c.walker_step(2.)
		assert(not c.contact.playing)
	game.update_score(true,false,.1)
	c.contact.play()
	c.chasing = true
	assert(game.chase.playing and c.contact.playing)
	c.take_damage(30)
	assert(c.slain and not c.contact.playing and not game.chase.playing)
	for i in 110:
		await process_frame
		c.hunt(game.player,.016)
		assert(not c.contact.playing and not c.voice.playing and not c.callout.playing)
	for bone in ["foot.L","foot.R","head","hips"]:
		var height = c.rig.to_global(c.rig.get_bone_global_pose(c.rig.find_bone(bone)).origin).y-c.global_position.y
		assert(height > -.02 and height < .33)
	print("PASS stationary, death, pursuit audio and final pose")
	quit()
