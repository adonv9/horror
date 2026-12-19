extends SceneTree
# Every monster against every corner of the first room.
var hits := 0
func _initialize(): run()
func run():
	root.set_meta("cards_seen",true)
	var g=load("res://main.tscn").instantiate(); root.add_child(g); current_scene=g; await physics_frame
	g.finish_intro(); g.set_physics_process(false); g.player.set_physics_process(false); g.sheltered=false
	g.player.take_hit.connect(func(): hits+=1)
	var bad:=0
	for variant in 3:
		for spot in [Vector3(-1.3,0,3.2),Vector3(-3.6,0,2.2),Vector3(-3.6,0,5.0),Vector3(.9,0,4.6),Vector3(1.1,0,1.9)]:
			g.player.concealed=false; g.player.position=Vector3(-1.3,0,3.2)
			g.spawn_creature(Vector2i(2,1),[Vector2i(1,1),Vector2i(3,1)] as Array[Vector2i],variant,-PI/2)
			var c=g.creatures[-1]; c.show(); c.position=g.station.at(Vector2i(2,1)); c.waypoint=Vector2i(2,1); c.rotation.y=-PI/2
			if variant!=2: c.active=true
			hits=0; var t:=0.0
			while t<20 and hits==0:
				if c.chasing: g.player.position=spot
				c.hunt(g.player,1.0/60); await physics_frame; t+=1.0/60
			var reached=hits>0; var at=c.position
			# Then lose you: they must find their own way back out.
			g.player.concealed=true; g.player.position=Vector3(40,0,40); var u:=0.0
			while u<40 and not (c.position.x>2.4 and not c.chasing and (variant!=2 or not c.active)):
				c.hunt(g.player,1.0/60); await physics_frame; u+=1.0/60
			var out=u<40
			if not reached or not out: bad+=1
			print("monster ",variant," spot ",spot," reached ",reached," %.1fs at "%t,at.snapped(Vector3.ONE*.1)," left again ",out," %.1fs"%u)
			g.creatures.erase(c); c.queue_free(); await physics_frame
	print("FAILED ",bad," of 15"); quit()
