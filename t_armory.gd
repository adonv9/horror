extends SceneTree
# Direct yard entry. Pass -- early to shoot before crossing the trigger.
var g
var down := {}
var failures := 0
func _initialize(): run()
func key(code,on):
	if down.get(code,false)==on: return
	down[code]=on
	var e=InputEventKey.new(); e.physical_keycode=code; e.keycode=code; e.pressed=on; Input.parse_input_event(e)
func face(p):
	var d=p-g.player.camera.global_position
	g.player.rotation.y=atan2(-d.x,-d.z); g.player.camera.rotation=Vector3(atan2(d.y,Vector2(d.x,d.z).length()),0,0)

func run():
	change_scene_to_file("res://main.tscn")
	await process_frame
	await physics_frame
	g=current_scene
	g.finish_intro()
	g.enter_town({"pistol":true,"rounds":5,"reserve":28,"spares":1,"medkits":0,"battery":80.})
	var s=g.station
	s.step=s.LEAVING
	var y=s.yard
	g.player.position=y.origin+Vector3(1.7,0,0)
	await physics_frame
	await process_frame
	print("START ",y.state," vent ",y.wing.vent)
	if OS.get_cmdline_user_args().has("touch"):
		g.player.position=y.crowd[0].position+Vector3.RIGHT*.52
		await process_frame
		await physics_frame
		print("CONTACT ",g.mode)
		quit(0 if g.mode=="dead" else 1)
		return
	if OS.get_cmdline_user_args().has("locker"):
		var unit=y.wing.lockers[0]
		y.alert()
		g.player.position=unit.to_global(Vector3(0,0,1.37))
		face(unit.global_position+Vector3.UP*1.4)
		for frame in 3: await physics_frame
		print("GRIP ",g.locker==unit," ",unit.grip)
		if g.locker!=unit or not unit.grip:
			quit(1)
			return
		unit.move_door(1.56,g.player)
		key(KEY_W,true)
		for frame in 38: await physics_frame
		key(KEY_W,false)
		unit.move_door(0,g.player)
		for frame in 210: await physics_frame
		print("HIDDEN ",unit.hidden," ",g.player.concealed," ",g.mode," position ",unit.to_local(g.player.position))
		if not g.player.concealed or g.mode!="play":
			quit(1)
			return
		unit.move_door(1.56,g.player)
		for frame in 3: await physics_frame
		print("REVEALED ",not g.player.concealed)
		quit(0 if not g.player.concealed else 1)
		return
	if OS.get_cmdline_user_args().has("early"):
		var point=y.crowd[0].position+Vector3.UP
		face(point)
		g.strike(2)
		print("EARLY ",y.state," cries ",y.cries.filter(func(c): return c.playing).size())
		for frame in 55: await physics_frame
		print("CAUGHT ",g.mode)
		quit(0 if y.state==y.CHASE and g.mode=="dead" else 1)
		return
	for bay in y.wing.bays:
		for d in [Vector2i.RIGHT,Vector2i.DOWN]:
			if bay+d in y.wing.bays:
				var p=y.wing.position+y.wing.center(bay)+Vector3.UP
				if not y.clear(p,p+y.wing.center(bay+d)-y.wing.center(bay)):
					print("BLOCKED ",bay,d)
					failures+=1
	for point in [y.origin+Vector3(8.4,0,0)] + y.path:
		for frame in 640:
			if g.mode != "play" or g.player.position.distance_to(point) < .22: break
			key(KEY_SHIFT,y.state==y.CHASE)
			face(point+Vector3.UP*1.57)
			key(KEY_W,true)
			await physics_frame
			if OS.get_cmdline_user_args().has("slow") and y.state==y.CHASE:
				key(KEY_W,false)
				for f in 180: await physics_frame
		print("POS ",g.player.position," target ",point," guards ",y.incoming," girl ",y.crowd[0].position," mode ",g.mode)
	key(KEY_SHIFT,false)
	key(KEY_W,false)
	if y.near_ladder():
		key(KEY_E,true)
		await physics_frame
		key(KEY_E,false)
		key(KEY_W,true)
		for frame in 450:
			await physics_frame
			if g.mode!="play": break
		key(KEY_W,false)

	print("CLIMBER ",y.climber," ascent ",y.ascent)
	print("END ",g.mode," crawl ",y.crawl," reaching ",y.crowd.filter(func(c): return c.has_meta("reaching")).size())
	quit(0 if failures==0 and y.ascent>1. and g.mode=="play" and g.station.crossing.arrived and g.player.enabled and y.climb<0. and y.incoming==[true,true] and y.crowd.all(func(c): return c.has_meta("reaching")) else 1)
