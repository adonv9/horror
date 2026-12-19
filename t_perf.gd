extends SceneTree
# Frame time at the heaviest spots, run alone with vsync off.
var g
func _initialize(): run()
func spot(name,p,look):
	g.player.position=Vector3(p.x,0,p.z); g.player.camera.look_at_from_position(Vector3(p.x,1.57,p.z),look)
	for i in 40: await process_frame
	var t=[]
	for i in 240:
		var a=Time.get_ticks_usec(); await process_frame; t.append((Time.get_ticks_usec()-a)/1000.0)
	t.sort(); print("PERF %s median %.1f ms, slow 1%% %.1f ms, draws %d, ktris %d, vram %d MB"%[name,t[120],t[237],Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)/1000,Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576])
func run():
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); root.set_meta("cards_seen",true)
	var t0=Time.get_ticks_msec(); g=load("res://main.tscn").instantiate(); root.add_child(g); current_scene=g; await physics_frame
	print("PERF load ",Time.get_ticks_msec()-t0," ms"); g.finish_intro(); g.player.set_physics_process(false); g.sheltered=true; var k=3.2
	for c in g.creatures: c.active=false
	await spot("start",Vector3(k,0,k),Vector3(k,1,3*k)); await spot("hall",Vector3(13.2*k,0,2*k),Vector3(17*k,1.5,2*k)); await spot("mess",Vector3(k,0,9*k),Vector3(2.5*k,.6,10.5*k))
	g.station.restore_power(); await spot("platform lit",Vector3(3.5*k,0,15*k),Vector3(15*k,1.2,16.8*k))
	t0=Time.get_ticks_msec(); g.enter_town({"pistol":true,"rounds":6,"reserve":6,"spares":2,"battery":100.,"medkits":0}); g.player.set_physics_process(false); g.immunity=9999
	print("PERF town load ",Time.get_ticks_msec()-t0," ms"); await spot("street",Vector3(50,0,29),Vector3(20,1,27)); quit()
