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
	ok("Cransh on stool",current_scene.station.pistol_pickup.get_child(0).name=="Cransh")
	ok("Cransh inventory",current_scene.player.pocket.pistol.get_child(0).name=="Cransh")
	await press("Animation Room")
	var kit=current_scene.player.loadout
	for i in kit.THRUSTS.size():
		await press("Knife "+str(i+1)+"  "+kit.THRUSTS[i])
		for j in 35: await physics_frame
		ok("equipped "+str(i),kit.selected==kit.KNIFE and kit.thrust_style==i and kit.blade_motion!=null)
		for j in 50: await physics_frame
		ok("attack",kit.attack()==1)
		for j in 121:
			kit.sweep(j/120.,i)
			if not kit.knife.global_transform.is_finite(): bad+=1
		kit.sweep(kit.contact_time/kit.cooldown,i)
		var tip=kit.transform*kit.knife.transform*kit.knife.grip.transform*Vector3(0,.265,0)
		ok("tip centered and extended",Vector2(tip.x,tip.y).length()<.01 and tip.z<-.70)
		for j in 55: await physics_frame
		ok("returned",kit.knife.position.is_equal_approx(kit.rest))
	print("FAILED ",bad)
	quit(bad)
