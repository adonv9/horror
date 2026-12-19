extends SceneTree
# Pictures from the same places as the Blender ones, in play lighting with the torch on.
var g; var eye
func _initialize(): run()
func snap(n,from,to,lens):
	eye.fov=rad_to_deg(2*atan(10.125/lens)); eye.look_at_from_position(from,to); eye.current=true
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw; root.get_texture().get_image().save_jpg("res://pic_%s.jpg"%n,.9); print("PIC ",n)
func torch():
	var l=SpotLight3D.new(); eye.add_child(l); l.position=Vector3(.12,-.22,0); l.spot_range=15; l.spot_angle=36; l.light_energy=2.4; l.light_color=Color(1,.92,.78)
func run():
	var only=OS.get_cmdline_user_args(); g=load("res://main.tscn").instantiate(); root.add_child(g); current_scene=g; await physics_frame
	if g.mode=="scene": g.cutscene.index=99; g.cutscene.finish()
	g.finish_intro(); g.immunity=9999; g.player.set_physics_process(false); eye=Camera3D.new(); g.add_child(eye); torch(); g.player.torch.hide(); g.player.loadout.hide()
	for c in g.creatures: c.process_mode=Node.PROCESS_MODE_DISABLED; c.hide()
	if only.is_empty() or only.has("in"):
		g.station.restore_power(); await create_timer(1.6).timeout
		for k in [["platform",Vector3(12.6,1.62,48.6),Vector3(38,1.15,52.4),19],["nose",Vector3(47.6,1.6,50),Vector3(42.5,1,54.4),20],["close",Vector3(14.9,1.35,53.6),Vector3(13.1,.85,55.3),24],["mess",Vector3(9.9,1.6,31.3),Vector3(7.6,.6,33.7),20],["tickets",Vector3(45.9,1.6,6.2),Vector3(44.7,1.35,10.6),22],["corridor",Vector3(2.6,1.6,22.4),Vector3(14,1.35,22.4),20],["hall",Vector3(55.2,1.62,4.2),Vector3(45.5,1.5,7.4),18],["rider",Vector3(22.75,1.5,53.55),Vector3(20.2,.8,55.35),19]]: await snap(k[0],k[1],k[2],k[3])
	if only.is_empty() or only.has("out"):
		g.enter_town({"pistol":true,"rounds":6,"reserve":6,"spares":2,"battery":100.,"medkits":0}); g.immunity=9999; g.player.set_physics_process(false); g.player.loadout.hide(); g.player.torch.hide()
		for c in g.creatures: c.process_mode=Node.PROCESS_MODE_DISABLED; c.hide()
		await create_timer(1.0).timeout; var s=g.station
		for k in [["lobby",Vector3(44.6,1.62,17.4),Vector3(38,1.2,11.5),18],["cell",Vector3(48.2,1.6,8.6),Vector3(47.9,.8,2.4),20],["till",Vector3(21.8,1.6,39.6),Vector3(17.4,1.15,36),20],["road",s.at(Vector2i(20,7))+Vector3(0,1.6,0),s.at(Vector2i(5,8))+Vector3(0,3,0),16],["square",s.at(Vector2i(18,18))+Vector3(0,1.6,0),s.at(Vector2i(13,8))+Vector3(0,5,0),16],["shopfront",s.at(Vector2i(9,9))+Vector3(0,1.6,0),s.at(Vector2i(6,10))+Vector3(0,1.8,1.6),18],["north",s.at(Vector2i(5,7))+Vector3(.6,1.6,0),s.at(Vector2i(5,1))+Vector3(0,2.8,0),18],["alley",s.at(Vector2i(13,15))+Vector3(0,1.6,0),s.at(Vector2i(4,15))+Vector3(0,2,0),18],["west",s.at(Vector2i(2,9))+Vector3(0,1.6,0),s.at(Vector2i(2,18))+Vector3(0,2.6,0),18],["south",s.at(Vector2i(16,20))+Vector3(0,1.6,0),s.at(Vector2i(4,18))+Vector3(0,2.6,0),18],["police",s.at(Vector2i(16,10))+Vector3(0,1.6,0),s.at(Vector2i(12,6))+Vector3(0,2.6,0),18]]: await snap(k[0],k[1],k[2],k[3])
	quit()
