extends SceneTree
# Plays the whole game with real key presses and clicks, fighting back when attacked.
var g
var down := {}
var saves := 0
var hits := 0
var swings := 0.0
func _initialize(): run()
func key(code,on):
	if down.get(code,false)==on: return
	down[code]=on
	var e=InputEventKey.new(); e.physical_keycode=code; e.keycode=code; e.pressed=on; Input.parse_input_event(e)
func click(at=Vector2(400,300)):
	if g.mode == "read" and OS.get_cmdline_user_args().has("story"):
		var words = g.story.page.text.replace("\n"," ").split(" ", false).size()
		print("READ ", words, " words")
		await wait(words / 3.)
	for on in [true,false]:
		var e=InputEventMouseButton.new(); e.button_index=MOUSE_BUTTON_LEFT; e.pressed=on; e.position=at; e.global_position=at; Input.parse_input_event(e); await physics_frame
func face(p):
	var d=p-g.player.camera.global_position
	g.player.rotation.y=atan2(-d.x,-d.z); g.player.camera.rotation=Vector3(atan2(d.y,Vector2(d.x,d.z).length()),0,0)
func threat():
	for c in g.creatures:
		if c.variant != 4 and not c.slain and c.visible and c.active and c.shell.position.y<1 and c.position.distance_to(g.player.position)<(1.86 if c.get_script()==preload("res://decraniated.gd") else 2.5): return c.hit_point()
	if g.station.stage==3 and g.station.girl.out and not g.station.girl.dead and g.station.girl.position.distance_to(g.player.position)<1.7: return g.station.girl.position+Vector3.UP*.95
	return null
func care():
	if g.health<=2 and g.mode=="play": saves+=1; g.health=5; g.wounds.hp=5
func step():
	care(); await physics_frame
func go(cell,limit=45.0,offset=Vector3.ZERO):
	var t=0.0; var stage=g.station.stage
	while t<limit and g.mode=="play" and g.station.stage==stage:
		var s=g.station; t+=1.0/60; swings-=1.0/60
		var foe=threat()
		if foe!=null:
			key(KEY_W,false); face(foe)
			if swings<=0: swings=.35; await click()
			await step(); continue
		var here=s.cell_at(g.player.position); var goal=s.at(cell)+offset
		var next=goal if here==cell else s.at(s.next_cell(here,cell))
		var flat=next-g.player.position; flat.y=0
		if here==cell and flat.length()<.25: break
		face(next+Vector3.UP*1.57); key(KEY_W,true); await step()
	key(KEY_W,false); await step()
	print("  at ",g.station.cell_at(g.player.position)," wanted ",cell," %.1fs %s hp=%d saves=%d"%[t,g.mode,g.health,saves])
func wait(sec):
	for i in int(sec*60): await step()
# Stand in front of a thing until its prompt shows, then click it.
func use(what,want):
	for i in 600:
		if g.mode!="play": break
		var foe=threat(); face(foe if foe!=null else what.global_position); await step(); await step()
		if foe!=null: await click(); await wait(.35); continue
		if g.hint.text and (want=="" or want in g.hint.text): key(KEY_E,true); await step(); key(KEY_E,false); await step(); print("USED ",want); return
	print("FAILED no prompt ",want," got '",g.hint.text,"' mode ",g.mode)
func skip(next):
	print("SCENE ",g.mode," shots ",g.cutscene.shots.size()); await wait(2); key(KEY_SPACE,true); await step(); key(KEY_SPACE,false)
	for i in 120:
		if g.mode==next: break
		await step()
	print("SKIPPED to ",g.mode," hand shown ",g.player.loadout.visible)
func leave():
	var stage=g.station.stage; var x=g.station.locations.X
	await go(x); await use(g.station.markers.X,"Open gate"); await wait(1.5)
	g.player.rotation.y=0.; key(KEY_W,true)
	for i in 480:
		await step()
		if g.station.stage!=stage and g.player.position.z<64.4:break
	key(KEY_W,false); await step(); print("STAGE ",stage," -> ",g.station.stage," ",g.mode)
func run():
	for a in OS.get_cmdline_user_args():
		if a.is_valid_int(): seed(int(a))
	if OS.get_cmdline_user_args().has("ward"):
		root.set_meta("checkpoint",{"ward":true,"pistol":true,"rounds":6,"reserve":12,"medkits":1,"spares":2,"battery":130.})
	g=load("res://main.tscn").instantiate(); root.add_child(g); current_scene=g; await physics_frame
	if OS.get_cmdline_user_args().has("ward"):
		await rescue(g.station.crossing.ward)
		quit(0 if g.mode=="won" else 1)
		return
	if OS.get_cmdline_user_args().has("story"):
		while g.mode in ["scene","wake"]: await step()
	else:
		await skip("wake"); await wait(1); key(KEY_SPACE,true); await step(); key(KEY_SPACE,false)
	await wait(.5); print("mode ",g.mode)
	var l=g.station.locations
	await go(l.K,70); await use(g.station.markers.K,"pass")
	await go(Vector2i(3,13),70); await use(g.station.pistol_pickup,"pistol"); key(KEY_1,true); await step(); key(KEY_1,false)
	await go(l.B,90); await use(g.station.markers.B,"breaker"); assert(g.creatures[-1].variant==g.Stalker.CRAWLER); print("TRAIN lit ",g.station.rooms.powered); await wait(3)
	await go(Vector2i(3,15)); await use(g.station.notes.roll,"passenger"); await click()
	await go(Vector2i(14,3),70,Vector3(.74,0,-1.)); await use(g.station.notes.release,"release"); await click()
	print("EXIT ",Engine.get_physics_frames()/60.)
	await leave(); print("STREET ",Engine.get_physics_frames()/60.); var s=g.station; l=s.locations; print("crawler in street ",g.creatures.size())
	print("LEADS ",s.notes.till.position," ",s.relay.position)
	await go(Vector2i(8,15)); await go(Vector2i(8,13)); await go(Vector2i(6,12),30,Vector3(-1.,0,-.8)); await use(s.notes.till,"note"); await click()
	await go(Vector2i(8,13)); await go(Vector2i(8,15)); await go(Vector2i(13,14)); await go(Vector2i(19,14),35); await use(s.relay,"Tap the radio")
	print("POLICE ", Engine.get_physics_frames()/60.)
	if OS.get_cmdline_user_args().has("direct"):
		await go(Vector2i(13,14))
	else:
		await go(Vector2i(20,12)); await go(Vector2i(20,9))
	await go(Vector2i(13,9),70); await go(Vector2i(13,5)); await go(Vector2i(13,5),5,Vector3(-.2,0,-1.5)); await use(s.notes.desk,"note"); await click(); await wait(2)
	await go(l.O,40,Vector3(-.3,0,0)); await use(s.payphone,"") ; await wait(21); print("step ",s.step," girl out ",s.girl.out)
	await go(l.J,40,Vector3(.1,0,.2)); await use(s.cell_key,"key"); await go(l.T,30,Vector3(-.2,0,0)); await use(s.door_handle(),"")
	var before=saves; g.player.rotation.y=-PI/2; await go(l.T,3,Vector3(3.4,0,0)); print("YARD state ",s.yard.state," creatures ",g.creatures.size()," mode ",g.mode)
	var y = s.yard
	for point in [y.origin+Vector3(8.4,0,0)] + y.path:
		for frame in 640:
			if g.mode != "play" or s.crossing.arrived or g.player.position.distance_to(point) < .22: break
			key(KEY_SHIFT,y.state==y.CHASE)
			face(point+Vector3.UP*1.57)
			key(KEY_W,true)
			await step()
			if OS.get_cmdline_user_args().has("slow") and y.state==y.CHASE:
				key(KEY_W,false)
				await wait(3)
	key(KEY_SHIFT,false)
	key(KEY_W,false)
	if y.near_ladder():
		key(KEY_E,true)
		await physics_frame
		key(KEY_E,false)
		key(KEY_W,true)
		for frame in 450:
			await physics_frame
			if s.crossing.arrived or g.mode!="play": break
		key(KEY_W,false)
	if s.crossing.arrived:
		print("BRIDGE ",g.player.position," ",Engine.get_physics_frames()/60., " KEYS ", s.crossing.ward_keys.position)
		key(KEY_W,true)
		g.player.rotation.y=0.
		for frame in 5200:
			await step()
			if g.player.position.z < -204.1:break
		key(KEY_W,false)
		var target = s.crossing.ward_keys.position
		for point in [Vector3(0,0,target.z),target+Vector3.RIGHT,Vector3(0,0,target.z),Vector3(0,0,-247)]:
			for i in 1200:
				var off=point-g.player.position
				off.y=0
				if off.length()<.1:break
				face(point+Vector3.UP*1.57)
				key(KEY_W,true)
				await step()
			key(KEY_W,false)
			await step()
			print("AT ",g.player.position)
			if point.x<0:await use(s.crossing.ward_keys,"observation")

		key(KEY_W,false)
		print("HOSPITAL ",g.player.position)
		for point in [Vector3(.3,0,-249.25),Vector3(1.49,0,-249.25),Vector3(1.49,0,-252.5)]:
			for i in 200:
				var off=point-g.player.position
				off.y=0
				if off.length()<.09:break
				face(point+Vector3.UP*1.57)
				key(KEY_W,true)
				await step()
			key(KEY_W,false)
			await step()
			if not s.crossing.read_register:
				await use(s.notes.triage,"register")
				await click()
		await wait(2.5)
		print("DECOY ",s.crossing.heard," knocks")
		await wait(5.8)
		print("SIGNAL ",s.crossing.heard," knocks at ",g.player.position)
		key(KEY_E,true)
		await step()
		key(KEY_E,false)
		await wait(8.5)
		assert(s.crossing.lift_ready and not s.crossing.ward)
		for point in [Vector3(1.49,0,-254.8),Vector3(3.2,0,-254.8)]:
			for i in 150:
				if g.player.position.distance_to(point)<.14: break
				face(point+Vector3.UP*1.57)
				key(KEY_W,true)
				await step()
			key(KEY_W,false)
			await step()
		await use(s.crossing.ward_light,"staff lift")
		if not s.crossing.ward:
			print("FAILED lift ",g.player.position)
			quit(1)
			return
		await rescue(s.crossing.ward)
	key(KEY_W,false); print("TIME ",Engine.get_physics_frames()/60.); print("END ",g.mode," hp ",g.health," health assists ",saves," checkpoint left ",root.has_meta("checkpoint"))
	await wait(5); quit()

func walk_ward(w,x,z):
	var target = w.ORIGIN+Vector3(x,0,z)
	for i in 950:
		if g.mode!="play":break
		var foe=threat()
		if foe!=null:
			key(KEY_W,false)
			face(foe)
			if i%20==0:await click()
		else:
			if g.player.position.distance_to(target)<.18:break
			face(target+Vector3.UP*1.57)
			key(KEY_W,true)
		await step()
	key(KEY_W,false)
	await step()
	if g.player.position.distance_to(target)>.55:
		print("FAILED WALK ",g.player.position-w.ORIGIN," target ",x," ",z)
		quit(1)
		return

func hold_ward(marker,seconds):
	face(marker.global_position)
	await wait(.12)
	print("Holding ",g.hint.text)
	key(KEY_E,true)
	await wait(seconds)
	key(KEY_E,false)
	await step()

func rescue(w):
	var start=Engine.get_physics_frames()
	print("B1 START room ",w.bay," ",g.mode)
	var initial_saves=saves
	assert(g.ambience.playing and not g.ambience.stream_paused)
	assert(g.creatures.size() >= 3)
	for patrol in g.creatures:
		assert(patrol.active and patrol.visible and not patrol.slain)
	await walk_ward(w,0,-8)
	await use(w.panels.call_box,"Answer Ines")
	await walk_ward(w,0,-14)
	await hold_ward(w.panels.cart,1.9)
	await walk_ward(w,-7.6,-14)
	await walk_ward(w,-7.6,-17.6)
	await use(w.panels.receiver,"Unplug")
	await walk_ward(w,-7.6,-14)
	await walk_ward(w,0,-14)
	await walk_ward(w,0,-4)
	await walk_ward(w,16.3,-4)
	for i in 3:
		await walk_ward(w,16.3,w.BAYS[i]-.97)
		await use(w.panels[str(i)],"Connect tester")
		await wait(2.35)
		print("BELL ",i," ",w.beats)
		if w.beats==2:
			await use(w.panels[str(i)],"Answer once")
			break
		if OS.get_cmdline_user_args().has("wrong") and w.answered.is_empty():
			await use(w.panels[str(i)],"Answer once")
	await walk_ward(w,16.3,-24)
	await walk_ward(w,0,-24)
	await walk_ward(w,0,-14)
	await walk_ward(w,10.9,-14)
	await walk_ward(w,10.9,-18.48)
	await use(w.panels.seat2,"Search belongings")
	await walk_ward(w,10.9,-14)
	await walk_ward(w,0,-14)
	await walk_ward(w,0,-24)
	await walk_ward(w,15.6,-24)
	await walk_ward(w,15.6,-34)
	await walk_ward(w,w.RACKS[w.cold],-34)
	await walk_ward(w,w.RACKS[w.cold],-37.3)
	await use(w.panels["cold"+str(w.cold)],"Open drawer")
	await wait(15.)
	await walk_ward(w,w.RACKS[w.cold],-34)
	await walk_ward(w,15.6,-34)
	await walk_ward(w,15.6,-44)
	await walk_ward(w,0,-44)
	await walk_ward(w,0,-34)
	await walk_ward(w,-7.55,-34)
	await walk_ward(w,-7.55,-40.)
	await hold_ward(w.panels.valve,3.55)
	await walk_ward(w,-7.55,-34)
	await walk_ward(w,0,-34)
	await walk_ward(w,0,-46.4)
	await use(w.panels.meet,"hatch")
	await wait(1)
	if OS.get_cmdline_user_args().has("lie"):
		key(KEY_Q,true)
		await wait(.2)
		key(KEY_Q,false)
	else:
		await use(w.panels.meet,"Tell her")
	for z in [-42,-36,-30,-24,-18,-12,-6,-2]:
		await walk_ward(w,0,z)
		await wait(.32)
	await wait(1.)
	await walk_ward(w,1.51,-1.5)
	await use(w.panels.lift,"Call ambulance")
	await wait(1.4)
	await walk_ward(w,0,-1.4)
	await walk_ward(w,0,1.1)
	await wait(6)
	assert(w.honest != OS.get_cmdline_user_args().has("lie"))
	assert(w.finished and g.mode=="won")
	print("B1 TIME ",(Engine.get_physics_frames()-start)/60.," phase ",w.phase," ",g.mode," hospital health assists ",saves-initial_saves)
