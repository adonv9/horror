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
	for on in [true,false]:
		var e=InputEventMouseButton.new(); e.button_index=MOUSE_BUTTON_LEFT; e.pressed=on; e.position=at; e.global_position=at; Input.parse_input_event(e); await physics_frame
func face(p):
	var d=p-g.player.camera.global_position
	g.player.rotation.y=atan2(-d.x,-d.z); g.player.camera.rotation=Vector3(atan2(d.y,Vector2(d.x,d.z).length()),0,0)
func threat():
	for c in g.creatures:
		if not c.slain and c.visible and c.active and c.shell.position.y<1 and c.position.distance_to(g.player.position)<2.5: return c.hit_point()
	if g.station.stage==3 and g.station.girl.out and not g.station.girl.dead and g.station.girl.position.distance_to(g.player.position)<1.7: return g.station.girl.position+Vector3.UP*.95
	return null
func care():
	if g.health<=1 and g.mode=="play": saves+=1; g.health=5; g.wounds.hp=5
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
		if g.hint.text and (want=="" or want in g.hint.text): await click(); await step(); print("USED ",want); return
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
	await go(x,6,Vector3(0,0,-2.4)); await step(); print("STAGE ",stage," -> ",g.station.stage," ",g.mode)
func run():
	for a in OS.get_cmdline_user_args():
		if a.is_valid_int(): seed(int(a))
	g=load("res://main.tscn").instantiate(); root.add_child(g); current_scene=g; await physics_frame
	await skip("wake"); await wait(1); key(KEY_SPACE,true); await step(); key(KEY_SPACE,false); await wait(.5); print("mode ",g.mode)
	var l=g.station.locations
	await go(l.K,70); await use(g.station.markers.K,"pass")
	await go(Vector2i(3,13),70); await use(g.station.pistol_pickup,"pistol"); key(KEY_1,true); await step(); key(KEY_1,false)
	await go(l.B,90); await use(g.station.markers.B,"breaker"); print("TRAIN lit ",g.station.rooms.powered); await wait(3)
	await leave(); await skip("play"); var s=g.station; l=s.locations; print("crawler in street ",g.creatures.size())
	await go(Vector2i(13,9),70); await go(Vector2i(13,5)); await go(Vector2i(13,5),5,Vector3(-.2,0,-1.5)); await use(s.notes.desk,"note"); await click(); await wait(2)
	await go(l.O,40,Vector3(-.3,0,0)); await use(s.payphone,"") ; await wait(21); print("step ",s.step," girl out ",s.girl.out)
	await go(l.J,40,Vector3(.1,0,.2)); await use(s.cell_key,"key"); await go(l.T,30,Vector3(-.2,0,0)); await use(s.door_handle(),"")
	var before=saves; g.player.rotation.y=-PI/2; await go(l.T,3,Vector3(3.4,0,0)); print("YARD state ",s.yard.state," creatures ",g.creatures.size()," mode ",g.mode)
	for i in 1500:
		if s.yard.state==s.yard.WAITING: break
		await step()
	if OS.get_cmdline_user_args().has("slow"): await wait(11); print("too slow: hp ",g.health," ",g.mode)
	for i in 400:
		if s.yard.state>=s.yard.TURNING: break
		face(s.yard.girl.global_position+Vector3.UP*.9); await step(); await step()
		if g.hint.text: await click()
	print("TURNED state ",s.yard.state," hint '",g.hint.text,"'"); await wait(6)
	var y=s.yard; face(y.origin+Vector3(9,1.5,0))
	for i in 900:
		if g.mode!="play": break
		var me=g.player.position; var aim=y.origin+Vector3(13,1.57,0)
		if absf(me.z-y.girl.position.z)<.7 and me.x<y.girl.position.x and y.girl.position.x-me.x<1.6: aim=me+Vector3(.6,1.57,1.2 if me.z>=y.girl.position.z else -1.2)
		face(aim); key(KEY_W,true); await step()
	key(KEY_W,false); print("END ",g.mode," hp ",g.health," would have died ",saves," card ",g.story.ENDING.substr(0,5)," checkpoint left ",root.has_meta("checkpoint"))
	await wait(5); quit()
