extends SceneTree

var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ",label)

func _initialize():
	change_scene_to_file("res://main.tscn")
	await process_frame
	await physics_frame
	var g=current_scene
	g.finish_intro()
	g.set_physics_process(false)
	g.player.set_physics_process(false)
	g.player.concealed=false
	var cell=Vector2i(2,1)
	var start=g.station.at(cell)
	g.player.position=start+Vector3(-1.25,0,0)
	for variant in 5:
		g.spawn_creature(cell,[cell,Vector2i(3,1)] as Array[Vector2i],variant)
		var c=g.creatures.back()
		c.show()
		c.active=true
		c.chasing=false
		c.chase_time=0.
		c.scream_delay=5.
		c.shy=true
		c.position=start+Vector3(.88,0,0)
		c.shell.position=Vector3.ZERO
		c.attack_delay=.4
		c.windup=.2
		await physics_frame
		c.hunt(g.player,1./60.)
		check(c.chasing,"first frame detection "+str(variant))
		# Give the one-shot variant enough health to exercise a nonfatal hit.
		c.health=10
		for hit in 3:
			var before=c.position.x
			var windup=c.windup
			c.take_damage(3)
			check(c.voice.playing and c.impact.playing,"hit sounds "+str(variant))
			check(c.windup==windup and c.stagger==0,"attack continuity "+str(variant))
			if c.reaction: check(c.reaction.flinch<0,"no flinch "+str(variant))
			c.hunt(g.player,1./60.)
			check(c.chasing and c.position.x<before and c.windup>0 and c.windup<windup,"charge "+str(variant))
			await physics_frame
		check(c.health==(10 if variant==4 else 1),"damage "+str(variant))
		c.take_damage(3)
		check(c.slain==(variant!=4),"death "+str(variant))
		g.creatures.erase(c)
		c.queue_free()
		await physics_frame
	print("FAILED ",failures)
	quit(failures)
