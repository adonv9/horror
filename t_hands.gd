extends SceneTree
var reel:=false; var tick:=0; var saved:=0
# A sheet of the hands at key moments, lit a little brighter than the game.
var g; var sheet; var n:=0
func _initialize(): run()
func shot():
	await process_frame; await process_frame; await RenderingServer.frame_post_draw
	var im=root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(960,540,Image.INTERPOLATE_LANCZOS); sheet.blit_rect(im,Rect2i(0,0,960,540),Vector2i(n%3*960,n/3*540)); n+=1
func walk(sec,speed,turn):
	var l=g.player.loadout
	for i in int(sec*60):
		g.player.rotation.y+=turn/60.0; g.player.velocity=Vector3(speed,0,0); g.player.sprinting=speed>4; l.advance(1.0/60); l.carry(1.0/60,g.player,g.player.camera); await process_frame; await snap()
func snap():
	tick+=1
	if reel and tick%3==0:
		await RenderingServer.frame_post_draw
		var im=root.get_texture().get_image(); im.resize(720,405,Image.INTERPOLATE_LANCZOS); im.save_jpg("res://reel/%03d.jpg"%saved,.8); saved+=1
func run():
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED); root.set_meta("cards_seen",true); sheet=Image.create(2880,1620,false,Image.FORMAT_RGB8)
	g=load("res://main.tscn").instantiate(); root.add_child(g); current_scene=g; await physics_frame; g.finish_intro(); g.sheltered=true
	g.set_physics_process(false); g.player.set_physics_process(false); g.player.position=g.station.at(Vector2i(4,15)); g.player.rotation.y=-1.2; g.player.torch.show(); var l=g.player.loadout
	l.ambient_fill.light_energy=.34; await walk(.6,0,0); await shot(); l.slash(); await walk(.12,0,0); await shot(); l.collect_pistol(); l.reserve=12; await walk(.7,0,0); await shot()
	l.attack(); await walk(.05,0,0); await shot(); await walk(.6,0,0); await walk(.35,3.78,1.6); await shot(); await walk(.6,6.3,0); await shot()
	await walk(.6,0,0); l.reload(); await walk(.42,0,0); await shot(); await walk(.34,0,0); await shot(); await walk(.9,0,0); g.player.torch_on=false; g.player.update_light(0.); await walk(.7,0,0); await shot()
	sheet.save_png("res://hands.png")
	DirAccess.make_dir_recursive_absolute("res://reel"); l.select(2); await walk(.7,0,0); l.rounds=6; l.reserve=12; reel=true
	await walk(.8,0,0); await walk(1.3,3.78,.5); await walk(.5,3.78,-1.8); await walk(.4,0,0); l.attack(); await walk(.38,0,0); l.attack(); await walk(.38,0,0); l.attack(); await walk(.6,0,0); l.reload(); await walk(1.5,0,0); await walk(1.0,6.3,.3); await walk(.4,0,0)
	l.select(1); await walk(.6,0,0); for i in 3: l.cooldown=0; l.slash(); await walk(.6,0,0)
	print("frames ",saved); quit()
