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
	ok("Talon on stool",current_scene.station.pistol_pickup.get_child(0).name=="Talon")
	ok("Talon inventory",current_scene.player.pocket.pistol.get_child(0).name=="Talon")
	await press("Animation Room")
	var kit=current_scene.player.loadout
	for i in kit.THRUSTS.size():
		await press("Knife "+str(i+1)+"  "+kit.THRUSTS[i])
		for j in 21: await physics_frame
		ok("equipped "+str(i),kit.selected==kit.KNIFE and kit.thrust_style==i and kit.blade_player.current_animation==kit.THRUSTS[i])
		for j in 50: await physics_frame
		ok("attack",kit.attack()==1)
		var pose=kit.knife.transform
		var frames=[21,20,20][i]
		ok("source duration",is_equal_approx(kit.cooldown,frames/30.))
		ok("source clip",kit.blade_player.current_animation==kit.THRUSTS[i])
		for j in frames*2-1:
			await physics_frame
			if not kit.knife.transform.is_equal_approx(pose) or not kit.blade.global_transform.is_finite(): bad+=1
		ok("original speed",absf(kit.blade_player.current_animation_position-(frames*2-1)/60.)<.018)
		for j in 5: await physics_frame
		ok("returned",kit.blade_player.current_animation=="Idle")
	print("FAILED ",bad)
	quit(bad)
