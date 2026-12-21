extends SceneTree
# Presses every button in the F1 menu with real key and mouse events.
var bad:=0
func _initialize(): run()
func tools(): 
	for c in current_scene.get_children():
		if c is CanvasLayer and c.has_method("jump"): return c
func key(k):
	for on in [true,false]:
		var e=InputEventKey.new(); e.physical_keycode=k; e.keycode=k; e.pressed=on; Input.parse_input_event(e); await process_frame
func ok(n,v):
	if not v: bad+=1
	print("OK   " if v else "FAIL ",n)
func press(words):
	if not tools().back.visible: await key(KEY_F1)
	await process_frame; await process_frame
	var b=tools().find_child(words.validate_node_name(),true,false); var at=root.get_final_transform()*b.get_global_rect().get_center()
	for on in [true,false]:
		var e=InputEventMouseButton.new(); e.button_index=MOUSE_BUTTON_LEFT; e.pressed=on; e.position=at; e.global_position=at; Input.parse_input_event(e); await process_frame
	for i in 12: await physics_frame
func run():
	change_scene_to_file("res://main.tscn"); await process_frame; await process_frame; await physics_frame
	await key(KEY_F1); ok("F1 opens during the intro",tools().back.visible); ok("fits the window",tools().back.get_child(0).get_rect().end.y<root.get_visible_rect().size.y)
	await key(KEY_F1); ok("F1 closes",not tools().back.visible)
	await press("Animation Room")
	ok("studio",current_scene.station.stage==2 and current_scene.player.loadout.has_pistol and current_scene.creatures.is_empty())
	await press("Watcher")
	ok("studio spawn",current_scene.creatures.size()==1)
	await press("Animation Room")
	ok("studio reset",current_scene.creatures.is_empty())
	await press("Platform"); var g=current_scene; ok("Platform "+str(g.station.cell_at(g.player.position)),g.mode=="play" and g.station.cell_at(g.player.position)==Vector2i(9,15))
	await press("Can't die"); await key(KEY_F1); g.on_hit(); ok("cannot be hurt",g.health==5)
	await press("Give everything"); ok("gear",g.player.loadout.has_pistol and g.player.medkits>0 and g.mode=="play")
	await press("Turn on the power"); ok("power",g.station.rooms.powered)
	for n in ["Watcher","Crawler","Doll","Baby","Tall one"]:
		var c=g.creatures.size(); await press(n); ok("spawn "+n,g.creatures.size()==c+1 and g.creatures[-1].visible and g.mode=="play")
	await press("Monsters off"); await key(KEY_F1); await physics_frame; ok("monsters hidden",g.creatures.all(func(c): return not c.visible))
	await press("Monsters off"); await key(KEY_F1); await physics_frame; ok("monsters back",g.creatures[-1].visible)
	await press("Fly through walls"); await key(KEY_F1); var p=g.player.position; var e=InputEventKey.new(); e.physical_keycode=KEY_W; e.pressed=true; Input.parse_input_event(e); g.player.rotation.y=0; g.player.camera.rotation.x=.4
	for i in 60: await physics_frame
	var r=e.duplicate(); r.pressed=false; Input.parse_input_event(r); ok("flies %.1f m"%p.distance_to(g.player.position),g.player.position.y>1 and p.distance_to(g.player.position)>5); await press("Fly through walls"); await key(KEY_F1)
	for i in 10: await physics_frame
	ok("lands again",absf(g.player.position.y)<.3)
	for q in [["Street",Vector2i(13,20)],["Police station",Vector2i(13,7)],["Grocery",Vector2i(7,10)],["Back yard door",Vector2i(16,4)]]:
		await press(q[0]); g=current_scene; ok(q[0]+" "+str(g.station.cell_at(g.player.position)),g.mode=="play" and g.station.stage==3 and g.station.cell_at(g.player.position)==q[1])
	ok("yard door unlocks",g.station.step==g.station.HUNTED)
	ok("yard without firearms",not g.player.loadout.has_pistol and not g.player.loadout.has_cransh)
	await press("Show speed"); await key(KEY_F1); await process_frame; ok("speed shown: "+tools().readout.text,tools().readout.visible)
	await press("Platform"); for i in 10: await physics_frame
	g=current_scene; ok("back down to the platform",g.mode=="play" and g.station.stage==1 and g.station.cell_at(g.player.position)==Vector2i(9,15))
	await press("Can't die"); await key(KEY_F1); g.immunity=0; g.health=1; g.on_hit(); ok("can die again, mode %s health %d"%[g.mode,g.health],g.mode=="dead"); await press("Street"); for i in 10: await physics_frame
	g=current_scene; ok("jump after dying",g.mode=="play" and g.station.stage==3)
	await press("Hospital B1"); await physics_frame
	g=current_scene; ok("ward jump",g.station.crossing.ward!=null and g.player.position.z < -390)
	g.immunity=0; g.health=1; g.on_hit()
	await key(KEY_ENTER)
	for i in 12: await physics_frame
	g=current_scene; ok("ward restart",g.mode=="play" and g.station.stage==3 and g.station.crossing.ward!=null and g.player.position.z < -390)
	await press("Start"); for i in 5: await physics_frame
	g=current_scene; ok("start over, mode "+g.mode,g.station.stage==1 and g.mode in ["wake","scene"]); print("FAILED ",bad); quit()

