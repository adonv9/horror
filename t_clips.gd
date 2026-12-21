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
	await press("Imported clips  >")
	var d=tools()
	var g=d.gallery
	ok("C selected",g.pose==2 and d.pose_buttons[2].button_pressed)
	await press("Play Cransh")
	var seen=[]
	for j in 650:
		if g.which<0:break
		if not seen.has(g.which):seen.append(g.which)
		await process_frame
	ok("C playlist",seen==[2,3,4,0,1] and g.which<0 and d.menu.visible)
	for k in g.POSES.size():
		await press(g.POSES[k])
		ok("hold "+str(k),g.pose==k and g.which==2 and g.actor.transform.is_equal_approx(g.placement(k)))
		await key(KEY_F1)
		await press("01  Cransh full")
		ok("reload "+str(k),g.which==0 and g.pose==k)
		await key(KEY_F1)
	for i in g.CLIPS.size():
		await press("%02d  %s"%[i+1,g.NAMES[i]])
		ok("active "+str(i),g.which==i and g.actor.is_visible_in_tree() and not current_scene.player.loadout.visible and current_scene.player.camera.current)
		for j in 340:
			if g.which<0:break
			await process_frame
		ok("return "+str(i),g.which<0 and d.menu.visible and current_scene.player.loadout.visible and g.fired==g.events.size())
	await press("<  Back")
	await key(KEY_F1)
	ok("resume",current_scene.mode=="play")
	print("FAILED ",bad)
	quit(bad)

