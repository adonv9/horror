extends SceneTree
# Rows: each creature swinging at you, then taking a knife cut.
func _initialize(): run()
func run():
	root.set_meta("cards_seen",true)
	var g=load("res://main.tscn").instantiate(); root.add_child(g); current_scene=g; await process_frame
	g.finish_intro(); g.set_physics_process(false); g.set_process(false); g.player.set_physics_process(false); g.sheltered=false
	for layer in g.find_children("*","CanvasLayer",true,false): layer.hide()
	g.player.loadout.hide()
	var at: Vector3=g.station.at(Vector2i(2,1)); g.player.position=at+Vector3(-1.15,0,0)
	var eye:=Camera3D.new(); root.add_child(eye); eye.fov=50; eye.current=true
	eye.look_at_from_position(at+Vector3(-2.3,1.5,.8),at+Vector3(0,1.12,0))
	var lamp:=OmniLight3D.new(); root.add_child(lamp); lamp.position=at+Vector3(-1.6,2.0,.5); lamp.light_energy=1.6; lamp.omni_range=6
	var sheet:=Image.create(6*300,9*300,false,Image.FORMAT_RGB8)
	for v in 3:
		g.spawn_creature(Vector2i(2,1),[Vector2i(2,1),Vector2i(4,1)] as Array[Vector2i],v,-PI/2)
		var c=g.creatures[-1]; c.show(); c.position=at; c.rotation.y=-PI/2; c.active=true; c.chasing=true; c.chase_time=99; c.attack_delay=0
		if v==2: c.shell.position=Vector3.ZERO; c.shell.rotation=Vector3.ZERO; c.animation.play("walk")
		for row in 3:
			if row>=1:
				for i in 60: c.attack_delay=9; c.hunt(g.player,1.0/60); await process_frame
				c.poise=0.0 if row==1 else 9.0
				g.strike(1) if false else c.take_damage(1)
			else:
				c.attack_delay=0
			var t:=0.0; var n:=0
			for stop in ([.02,.12,.2,.28,.36,.6] if row==0 else [.02,.08,.14,.22,.34,.5]):
				while t<stop: c.hunt(g.player,1.0/60); t+=1.0/60; await process_frame
				await RenderingServer.frame_post_draw
				var im=root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
				im=im.get_region(Rect2i(378,0,972,972)); im.resize(300,300,Image.INTERPOLATE_LANCZOS)
				sheet.blit_rect(im,Rect2i(0,0,300,300),Vector2i(n*300,(v*3+row)*300)); n+=1
		g.creatures.erase(c); c.queue_free(); await process_frame
	sheet.save_png("res://hit.png"); quit()
