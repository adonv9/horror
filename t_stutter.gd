extends SceneTree
# Real-time play with vsync off: reports the worst frame around each event.
var g; var last:=0; var log=[]
func _initialize(): run()
func during(name,sec,each:=Callable()):
	var t=[]; var start=Time.get_ticks_usec(); last=start
	while Time.get_ticks_usec()-start<sec*1e6:
		if each.is_valid(): each.call()
		await process_frame; var n=Time.get_ticks_usec(); t.append((n-last)/1000.0); last=n
	var s=t.duplicate(); s.sort(); print("LAG %-22s worst %.1f ms  over 12ms: %d of %d"%[name,s[-1],t.filter(func(x): return x>12).size(),t.size()])
func tour(cells):
	var i=0; var n=cells.size()
	for c in cells:
		g.player.position=g.station.at(c); await during("walk %d,%d"%[c.x,c.y],.9,func(): g.player.rotation.y+=.02)
func run():
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); root.set_meta("cards_seen",true)
	g=load("res://main.tscn").instantiate(); root.add_child(g); current_scene=g; await physics_frame; if g.mode=="scene": g.cutscene.index=99; g.cutscene.finish(); g.player.camera.current=true
	g.finish_intro(); g.immunity=9999; g.player.set_physics_process(false)
	await during("first second",1.0); await tour([Vector2i(5,3),Vector2i(7,7),Vector2i(1,10),Vector2i(3,13),Vector2i(9,15),Vector2i(15,2)])
	var l=g.player.loadout; l.collect_pistol(); await during("draw pistol",.8); l.reserve=12
	l.cooldown=0; g.attack(); await during("first shot",.6); l.cooldown=0; g.attack(); await during("second shot",.6); l.reload(); await during("reload",1.5)
	g.player.position=g.station.at(Vector2i(9,15)); g.player.rotation=Vector3(0,-PI/2,0); g.station.restore_power(); await during("power on",2.5)
	for v in 5:
		g.spawn_creature(Vector2i(11,15),[Vector2i(11,15)] as Array[Vector2i],v); var c=g.creatures[-1]; c.active=true; c.show(); await during("monster %d appears"%v,.7)
		c.take_damage(1); await during("monster %d hit"%v,.6); c.take_damage(99); await during("monster %d dies"%v,.8)
	var a=Time.get_ticks_msec(); g.enter_town({"pistol":true,"rounds":6,"reserve":6,"spares":2,"battery":100.,"medkits":0}); print("LAG street load ",Time.get_ticks_msec()-a," ms"); g.immunity=9999; g.player.set_physics_process(false)
	await during("street first second",1.0); await tour([Vector2i(13,9),Vector2i(5,8),Vector2i(13,4),Vector2i(24,9)]); print("LAG vram ",int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576)," MB"); quit()
